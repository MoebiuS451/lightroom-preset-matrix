--[[----------------------------------------------------------------------------
VirtualCopyManager.lua
One temporary work copy per source photo, then, for each job, on that copy:
reset to its starting state, apply the preset at the requested Amount,
re-apply the corrections the user keeps.

  - every work copy has the Copy Name "temp-export" (no collection, no
    renaming per job): the user finds them with the Library Filter and removes
    them with Photo > Remove Photos. The SDK has no call to remove a photo
    from the catalog;
  - catalog:createVirtualCopies( copyName ) works on the current selection and
    replaces it: the selection changes once per creation batch (usually once
    per export), then the user's selection is restored;
  - each work copy gets a develop snapshot "PM base": by default (flat base)
    Lightroom's defaults plus the kept corrections; otherwise its starting
    state, inherited from the source, masks and crop included;
  - catalog writes run inside withWriteAccessDo. Develop changes take effect
    when the write block ends (SDK 16.0, applyDevelopSettings), so reset,
    preset and kept corrections each get their own block, in that order.
Must run inside a Lightroom task.
------------------------------------------------------------------------------]]

local LrApplication = import 'LrApplication'
local LrApplicationView = import 'LrApplicationView'
local LrDevelopController = import 'LrDevelopController'
local LrDate = import 'LrDate'
local LrTasks = import 'LrTasks'

local CorrectionFilter = require 'CorrectionFilter'
local Json = require 'Json'
local MaskSummary = require 'MaskSummary'
local PresetLibrary = require 'PresetLibrary'
local VirtualCopyPlan = require 'VirtualCopyPlan'

local VirtualCopyManager = {}
VirtualCopyManager.__index = VirtualCopyManager

local WRITE_TIMEOUT = { timeout = 30 }
-- build 13: polling of the masks when the AI update returns them unchanged
local AI_POLL_STEP = 0.5
local AI_POLL_MAX = 10

--- @param catalog LrCatalog
-- @param logger Logger
-- @param keepCategories array of CorrectionFilter category ids
-- @param flatBase true: "PM base" = Lightroom defaults + kept corrections,
--   instead of the source's own edit (adaptive presets then compute on a neutral image)
function VirtualCopyManager.new( catalog, logger, keepCategories, flatBase )
	return setmetatable( {
		catalog = catalog,
		logger = logger,
		keepCategories = keepCategories or {},
		flatBase = flatBase == true,
		work = {},       -- [source photo id] = { copy, snapshotId, kept, keptKeys }
		copies = {},     -- array of work copies (LrPhoto)
		presets = {},    -- [uuid] = LrDevelopPreset
		count = 0,
	}, VirtualCopyManager )
end

--- Master identifier of a photo (its own id when it is not a virtual copy).
function VirtualCopyManager.masterId( photo )
	if photo:getRawMetadata( 'isVirtualCopy' ) then
		local master = photo:getRawMetadata( 'masterPhoto' )
		if master then return master.localIdentifier end
	end
	return photo.localIdentifier
end

local function write( self, actionName, fn )
	local status = self.catalog:withWriteAccessDo( actionName, fn, WRITE_TIMEOUT )
	if status ~= 'executed' then
		error( string.format( 'catalog write "%s" not executed (%s)', actionName, tostring( status ) ), 0 )
	end
end

--- Remembers the user's selection (active photo + selected photos).
function VirtualCopyManager:captureSelection()
	local active = self.catalog:getTargetPhoto()
	self.savedActive = active
	self.savedOthers = active and self.catalog:getTargetPhotos() or nil
end

--- Restores the selection captured by captureSelection. Never throws.
function VirtualCopyManager:restoreSelection()
	if not self.savedActive then
		self.logger:warn( 'No selection to restore (nothing was selected before the job).' )
		return
	end
	local ok, err = PresetLibrary.protectedCall( function()
		self.catalog:setSelectedPhotos( self.savedActive, self.savedOthers or {} )
	end )
	if not ok then
		self.logger:warn( 'Cannot restore the selection: ' .. tostring( err ) )
	end
end

local function selectExactly( self, photos )
	self.catalog:setSelectedPhotos( photos[ 1 ], photos )
	local selected = self.catalog:getTargetPhotos()
	local wanted = {}
	for _, p in ipairs( photos ) do wanted[ p.localIdentifier ] = true end
	local count = 0
	for _, p in ipairs( selected ) do
		if not wanted[ p.localIdentifier ] then
			return false
		end
		count = count + 1
	end
	return count == #photos
end

-- Keys logged before/after the reset, to check it in the log.
local TRACE_KEYS = { 'ConvertToGrayscale', 'ProcessVersion', 'CameraProfile', 'Exposure2012', 'Contrast2012',
	'Saturation', 'Temperature', 'Tint' }

local function trace( settings )
	local parts = {}
	for _, k in ipairs( TRACE_KEYS ) do
		parts[ #parts + 1 ] = k .. '=' .. tostring( settings and settings[ k ] )
	end
	return table.concat( parts, ' ' )
end

local function sameTrace( a, b )
	for _, k in ipairs( TRACE_KEYS ) do
		if a[ k ] ~= b[ k ] then return false end
	end
	return true
end

--- Waits (max 2 s) until the copy's settings match the expected trace keys.
local function waitForState( copy, expected )
	if not expected then return true end
	local waited = 0
	while not sameTrace( copy:getDevelopSettings(), expected ) do
		if waited >= 2 then return false end
		LrTasks.sleep( 0.1 ); waited = waited + 0.1
	end
	return true
end

--- Puts a work copy back to "PM base" and checks it.
-- Build 7 test (2026-11-23): applyDevelopSnapshot inside withWriteAccessDo
-- left the copy unchanged (still B&W after "Ansel", even after a retry); runs
-- before that only looked right when the next preset set the treatment itself.
-- Methods, in order, the first one that worked being tried first next time:
--   snapshot      applyDevelopSnapshot outside a write block (the SDK does not
--                 ask for one)
--   snapshot+gate the same inside withWriteAccessDo
--   settings      applyDevelopSettings with the full settings table read at
--                 "PM base" time
-- Keys the preset added and the base does not have are logged (masks...): a
-- table without a key cannot clear it.
local RESET_METHODS = { 'snapshot', 'snapshot+gate', 'settings' }

local function applyReset( self, entry, method )
	local copy = entry.copy
	if method == 'snapshot' then
		local ok, err = LrTasks.pcall( function() copy:applyDevelopSnapshot( entry.snapshotId ) end )
		if not ok then
			self.logger:warn( 'Reset "snapshot" refused: ' .. tostring( err ) )
			return false
		end
	elseif method == 'snapshot+gate' then
		write( self, 'Lightroom Preset Proof: reset', function()
			copy:applyDevelopSnapshot( entry.snapshotId )
		end )
	else
		-- the base table plus an empty list for every list the previous preset
		-- added (MaskGroupBasedCorrections...): a missing key is left untouched
		-- (build 8: masks piled up from one adaptive job to the next)
		local settings = {}
		for k, v in pairs( entry.baseSettings ) do settings[ k ] = v end
		for k, v in pairs( copy:getDevelopSettings() ) do
			if entry.baseSettings[ k ] == nil and type( v ) == 'table' then settings[ k ] = {} end
		end
		write( self, 'Lightroom Preset Proof: reset (settings)', function()
			copy:applyDevelopSettings( settings, 'Lightroom Preset Proof: reset' )
		end )
	end
	return waitForState( copy, entry.baseTrace )
end

-- A list left by the previous preset counts as cleared when empty.
local function leftoverKeys( current, base )
	local extra = {}
	for k, v in pairs( current ) do
		if base[ k ] == nil and not ( type( v ) == 'table' and next( v ) == nil ) then
			extra[ #extra + 1 ] = k
		end
	end
	table.sort( extra )
	return extra
end

local function resetToBase( self, entry, job )
	local copy = entry.copy
	local order = {}
	if self.resetMethod then order[ 1 ] = self.resetMethod end
	for _, m in ipairs( RESET_METHODS ) do
		if m ~= self.resetMethod then order[ #order + 1 ] = m end
	end
	for _, method in ipairs( order ) do
		if applyReset( self, entry, method ) then
			if self.resetMethod ~= method then
				self.logger:info( string.format( 'Reset method that works: "%s" (job %s)', method, tostring( job.filename ) ) )
				self.resetMethod = method
			end
			-- keys added by the previous preset and still there (GrainSeed is a
			-- random seed, harmless; masks must not stay)
			local extra = leftoverKeys( copy:getDevelopSettings(), entry.baseSettings )
			local masks = false
			for _, k in ipairs( extra ) do
				if k:find( 'Correction', 1, true ) or k:find( 'Mask', 1, true ) or k:find( 'LensBlur', 1, true ) then masks = true end
			end
			if masks then
				error( 'masks of the previous preset still on the work copy after reset: ' .. table.concat( extra, ', ' ), 0 )
			elseif #extra > 0 then
				self.logger:info( '  keys not in the base after reset: ' .. table.concat( extra, ', ' ) )
			end
			return method
		end
		self.logger:warn( string.format( 'Reset "%s" not visible after 2 s: %s', method, trace( copy:getDevelopSettings() ) ) )
	end
	error( 'work copy not back to "PM base" (snapshot, snapshot in write block, base settings all failed): '
		.. trace( copy:getDevelopSettings() ), 0 )
end

--- Resets each copy to Lightroom's defaults (Develop > Reset). The SDK has
-- no reset on LrPhoto: LrDevelopController.resetAllDevelopAdjustments acts on
-- the photo shown in Develop, so each copy is selected there in turn. Raw
-- defaults (Preferences > Presets > Raw Defaults) apply: a default preset set
-- there becomes the base. The previous module is restored.
local function resetToDefaults( self, copies )
	local previousModule = LrApplicationView.getCurrentModuleName()
	local ok, err = LrTasks.pcall( function()
		LrApplicationView.switchToModule( 'develop' )
		for _, copy in ipairs( copies ) do
			self.catalog:setSelectedPhotos( copy, { copy } )
			local waited = 0
			while self.catalog:getTargetPhoto() ~= copy and waited < 5 do
				LrTasks.sleep( 0.1 ); waited = waited + 0.1
			end
			if self.catalog:getTargetPhoto() ~= copy then
				error( 'work copy not shown in Develop, cannot reset it', 0 )
			end
			LrTasks.sleep( 0.3 ) -- let Develop load the photo
			local before = copy:getDevelopSettings()
			LrDevelopController.resetAllDevelopAdjustments()
			local after = copy:getDevelopSettings()
			waited = 0
			while sameTrace( before, after ) and waited < 3 do
				LrTasks.sleep( 0.2 ); waited = waited + 0.2
				after = copy:getDevelopSettings()
			end
			self.logger:info( string.format( 'Flat base, copy %s: before [%s] after [%s]',
				tostring( copy.localIdentifier ), trace( before ), trace( after ) ) )
		end
	end )
	if previousModule and previousModule ~= 'develop' then
		LrApplicationView.switchToModule( previousModule )
	end
	if not ok then
		error( 'flat base: ' .. tostring( err ), 0 )
	end
end

local function findSnapshotId( photo, name )
	for _, snap in ipairs( photo:getDevelopSnapshots() or {} ) do
		if snap.name == name then return snap.snapshotID end
	end
	return nil
end

--- Creates one work copy per source photo, named "temp-export", and stores
-- its starting state in a "PM base" snapshot.
-- @param sourceIds array of source photo ids (VirtualCopyPlan.sources)
-- @param photosById { [localIdentifier] = LrPhoto } export sources
-- @return array of error strings (empty on success)
function VirtualCopyManager:createWorkCopies( sourceIds, photosById )
	local batches = VirtualCopyPlan.batches( sourceIds, function( photoId )
		return VirtualCopyManager.masterId( photosById[ photoId ] )
	end )
	self.logger:info( string.format( 'Work copies to create: %d in %d batch(es), copy name "%s"',
		#sourceIds, #batches, VirtualCopyPlan.WORK_COPY_NAME ) )

	for b, batch in ipairs( batches ) do
		local sources = {}
		for _, item in ipairs( batch ) do
			sources[ #sources + 1 ] = photosById[ item.photoId ]
		end
		if not selectExactly( self, sources ) then
			return { 'Cannot select the source photos: they must be visible in the current grid '
				.. '(check the library filter and the active folder or collection).' }
		end

		local newCopies = self.catalog:createVirtualCopies( VirtualCopyPlan.WORK_COPY_NAME ) or {}
		local described, copyById = {}, {}
		for _, copy in ipairs( newCopies ) do
			self.copies[ #self.copies + 1 ] = copy
			copyById[ copy.localIdentifier ] = copy
			described[ #described + 1 ] = { id = copy.localIdentifier, masterId = VirtualCopyManager.masterId( copy ) }
		end
		self.count = self.count + #newCopies
		local byPhoto, errors = VirtualCopyPlan.match( batch, described )

		-- kept corrections are read from the inherited (source) settings, before any reset
		local keptById = {}
		if #self.keepCategories > 0 then
			for _, copy in ipairs( newCopies ) do
				local kept, keys = CorrectionFilter.pick( copy:getDevelopSettings(), self.keepCategories )
				keptById[ copy.localIdentifier ] = { kept = kept, keys = keys }
			end
		end

		if #newCopies > 0 then
			write( self, 'Lightroom Preset Proof: work copies', function()
				for _, copy in ipairs( newCopies ) do
					-- the Copy Name passed to createVirtualCopies is not documented as kept:
					-- set it explicitly, it is what the user filters on
					copy:setRawMetadata( 'copyName', VirtualCopyPlan.WORK_COPY_NAME )
				end
			end )
			if self.flatBase then
				resetToDefaults( self, newCopies )
				-- kept corrections go into the base too: adaptive presets then see the
				-- denoised / cropped / straightened image
				write( self, 'Lightroom Preset Proof: flat base corrections', function()
					for _, copy in ipairs( newCopies ) do
						local k = keptById[ copy.localIdentifier ]
						if k and #k.keys > 0 then
							copy:applyDevelopSettings( k.kept, 'Lightroom Preset Proof: kept corrections' )
						end
					end
				end )
			end
			write( self, 'Lightroom Preset Proof: base snapshot', function()
				for _, copy in ipairs( newCopies ) do
					copy:createDevelopSnapshot( VirtualCopyPlan.BASE_SNAPSHOT, true )
				end
			end )
		end
		for photoId, copyId in pairs( byPhoto ) do
			local copy = copyById[ copyId ]
			local snapshotId = findSnapshotId( copy, VirtualCopyPlan.BASE_SNAPSHOT )
			if not snapshotId then
				errors[ #errors + 1 ] = 'Snapshot "' .. VirtualCopyPlan.BASE_SNAPSHOT
					.. '" not found on the work copy of photo ' .. tostring( photoId )
			end
			local baseSettings = copy:getDevelopSettings()
			local entry = { copy = copy, snapshotId = snapshotId, kept = {}, keptKeys = {},
				baseSettings = baseSettings, baseTrace = baseSettings }
			self.logger:info( string.format( 'Photo %s: "PM base" = %s', tostring( photoId ), trace( entry.baseTrace ) ) )
			local k = keptById[ copyId ]
			if k then
				entry.kept, entry.keptKeys = k.kept, k.keys
				self.logger:info( string.format( 'Photo %s: corrections kept (%s): %s', tostring( photoId ),
					table.concat( self.keepCategories, ', ' ),
					#entry.keptKeys > 0 and table.concat( entry.keptKeys, ', ' ) or 'no matching setting' ) )
			end
			self.work[ photoId ] = entry
		end
		if #errors > 0 then
			return errors
		end
		self.logger:debug( string.format( 'Batch %d/%d: %d work copies', b, #batches, #newCopies ) )
	end
	self.logger:info( string.format( 'Work copies created: %d', self.count ) )
	return {}
end

local function developPreset( self, uuid )
	local preset = self.presets[ uuid ]
	if not preset then
		preset = LrApplication.developPresetByUuid( uuid )
		if not preset then
			error( 'Develop preset not found: ' .. tostring( uuid ), 0 )
		end
		self.presets[ uuid ] = preset
	end
	return preset
end

--- Prepares the work copy of a job: reset to "PM base", preset at the job's
-- Amount, then the kept corrections.
-- @return the work copy (LrPhoto)
function VirtualCopyManager:prepareJob( job )
	local entry = self.work[ job.photo_id ]
	if not entry or not entry.snapshotId then
		error( 'no work copy for photo ' .. tostring( job.photo_id ), 0 )
	end
	local copy = entry.copy

	-- 1. back to "PM base", checked (resetToBase).
	resetToBase( self, entry, job )
	-- reference render: the starting point itself, no preset
	if job.reference then
		self.logger:info( '  reference (starting point, no preset): ' .. trace( copy:getDevelopSettings() ) )
		job.virtual_copy_id = copy.localIdentifier
		job.kept_settings = entry.keptKeys
		return copy
	end
	local preset = developPreset( self, job.preset_uuid )
	-- 2. preset alone (job.amount nil = preset without native Amount, applied at 100)
	write( self, 'Lightroom Preset Proof: preset', function()
		copy:applyDevelopPreset( preset, nil, job.amount, false )
	end )
	-- 3. AI update in its own step, once the preset is committed: adaptive masks
	-- are recomputed on this job's image, and the render does not stop on
	-- "AI Updates Recommended". Short pause: race reported between
	-- applyDevelopPreset and updateAISettings (Adobe forums, LrC 15.3).
	-- Only for adaptive presets (AI masks in the preset file, PresetStrength.countAIMasks).
	if job.adaptive then
		-- build 13, diagnosis: adaptive renders identical to the source on HYPERION
		-- (LrC 16.0). Masks are logged before and after the AI update; when the
		-- update returns with the masks unchanged, they are polled for a while in
		-- case Lightroom computes them after the call returns.
		local before = copy:getDevelopSettings()
		local beforeJson = Json.encode( before.MaskGroupBasedCorrections )
		self.logger:info( '  masks after preset: ' .. ( MaskSummary.summarize( before ) ) )
		if not self.maskDumped then
			self.maskDumped = true
			self.logger:info( '  first mask keys: ' .. table.concat( MaskSummary.firstMaskKeys( before ), ', ' ) )
			self.logger:info( '  MaskGroupBasedCorrections after preset (JSON): ' .. beforeJson )
		end
		LrTasks.sleep( 0.2 )
		local t0 = LrDate.currentTime()
		write( self, 'Lightroom Preset Proof: AI update', function()
			copy:updateAISettings()
		end )
		local elapsed = LrDate.currentTime() - t0
		local after = copy:getDevelopSettings()
		local afterJson = Json.encode( after.MaskGroupBasedCorrections )
		local waited = 0
		while afterJson == beforeJson and waited < AI_POLL_MAX do
			LrTasks.sleep( AI_POLL_STEP )
			waited = waited + AI_POLL_STEP
			after = copy:getDevelopSettings()
			afterJson = Json.encode( after.MaskGroupBasedCorrections )
		end
		local summary, _, nMasks, nDigest = MaskSummary.summarize( after )
		self.logger:info( string.format( '  masks after AI update (call %.1f s, waited %.1f s): %s',
			elapsed, waited, summary ) )
		if afterJson == beforeJson then
			self.logger:warn( string.format( '  AI update changed nothing in the masks after %.1f s (%s)',
				elapsed + waited, job.filename or '?' ) )
		elseif nMasks > 0 and nDigest == 0 then
			self.logger:warn( '  masks changed but none has a digest: content not confirmed' )
		end
		if not self.maskDumpedAfter then
			self.maskDumpedAfter = true
			self.logger:info( '  MaskGroupBasedCorrections after AI update (JSON): ' .. afterJson )
		end
	end
	-- one line per job while the reset is being validated (B&W leak, build 5)
	self.logger:info( string.format( '  after preset%s: %s', job.adaptive and ' + AI update' or '',
		trace( copy:getDevelopSettings() ) ) )
	if #entry.keptKeys > 0 then
		write( self, 'Lightroom Preset Proof: kept corrections', function()
			copy:applyDevelopSettings( entry.kept, 'Lightroom Preset Proof: kept corrections' )
		end )
	end
	job.virtual_copy_id = copy.localIdentifier
	job.kept_settings = entry.keptKeys
	return copy
end

--- Checks the work copies before the user removes them.
-- @return array of problem strings (VirtualCopyPlan.checkWorkCopies)
function VirtualCopyManager:checkWorkCopies( sourceIds )
	local members = {}
	for _, photo in ipairs( self.copies ) do
		members[ #members + 1 ] = {
			id = photo.localIdentifier,
			isVirtualCopy = photo:getRawMetadata( 'isVirtualCopy' ) == true,
			copyName = photo:getFormattedMetadata( 'copyName' ),
		}
	end
	return VirtualCopyPlan.checkWorkCopies( members, sourceIds )
end

return VirtualCopyManager
