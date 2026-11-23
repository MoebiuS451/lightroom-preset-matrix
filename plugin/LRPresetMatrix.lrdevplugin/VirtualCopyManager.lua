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
  - each work copy gets a develop snapshot "PM base" (its starting state,
    inherited from the source, masks and crop included);
  - catalog writes run inside withWriteAccessDo. Develop changes take effect
    when the write block ends (SDK 16.0, applyDevelopSettings), so reset,
    preset and kept corrections each get their own block, in that order.
Must run inside a Lightroom task.
------------------------------------------------------------------------------]]

local LrApplication = import 'LrApplication'

local CorrectionFilter = require 'CorrectionFilter'
local PresetLibrary = require 'PresetLibrary'
local VirtualCopyPlan = require 'VirtualCopyPlan'

local VirtualCopyManager = {}
VirtualCopyManager.__index = VirtualCopyManager

local WRITE_TIMEOUT = { timeout = 30 }

--- @param catalog LrCatalog
-- @param logger Logger
-- @param keepCategories array of CorrectionFilter category ids
function VirtualCopyManager.new( catalog, logger, keepCategories )
	return setmetatable( {
		catalog = catalog,
		logger = logger,
		keepCategories = keepCategories or {},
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

		if #newCopies > 0 then
			write( self, 'LR Preset Matrix: work copies', function()
				for _, copy in ipairs( newCopies ) do
					-- the Copy Name passed to createVirtualCopies is not documented as kept:
					-- set it explicitly, it is what the user filters on
					copy:setRawMetadata( 'copyName', VirtualCopyPlan.WORK_COPY_NAME )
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
			local entry = { copy = copy, snapshotId = snapshotId, kept = {}, keptKeys = {} }
			if #self.keepCategories > 0 then
				entry.kept, entry.keptKeys = CorrectionFilter.pick( copy:getDevelopSettings(), self.keepCategories )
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
	local preset = developPreset( self, job.preset_uuid )
	local copy = entry.copy

	write( self, 'LR Preset Matrix: reset', function()
		copy:applyDevelopSnapshot( entry.snapshotId )
	end )
	write( self, 'LR Preset Matrix: preset', function()
		-- job.amount is nil for a preset without native Amount: Lightroom applies it at 100
		copy:applyDevelopPreset( preset, nil, job.amount, false )
	end )
	if #entry.keptKeys > 0 then
		write( self, 'LR Preset Matrix: kept corrections', function()
			copy:applyDevelopSettings( entry.kept, 'LR Preset Matrix: kept corrections' )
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
