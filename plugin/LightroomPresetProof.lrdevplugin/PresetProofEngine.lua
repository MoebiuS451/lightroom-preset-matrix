--[[----------------------------------------------------------------------------
PresetProofEngine.lua
Runs inside processRenderedPhotos:
  - skips Lightroom's own renditions of the selected photos (the plug-in
    renders its own matrix through work copies);
  - collects photo data, resolves presets, plans the exact matrix;
  - shows the preflight summary and writes the job manifest;
  - creates one work copy per source photo, Copy Name "temp-export"
    (VirtualCopyManager), then restores the user's selection;
  - for each job, sequentially: reset the copy, apply the preset at its
    Amount, re-apply the kept corrections, render, move to the final name
    (JobRenderer).
The "original files, no edits" mode is planned but not rendered yet.
------------------------------------------------------------------------------]]

local LrApplication = import 'LrApplication'
local LrDate = import 'LrDate'
local LrDialogs = import 'LrDialogs'
local LrFileUtils = import 'LrFileUtils'
local LrFunctionContext = import 'LrFunctionContext'
local LrPathUtils = import 'LrPathUtils'
local LrProgressScope = import 'LrProgressScope'
local LrTasks = import 'LrTasks'

local About = require 'About'
local CorrectionFilter = require 'CorrectionFilter'
local FilenameBuilder = require 'FilenameBuilder'
local JobPlanner = require 'JobPlanner'
local JobRenderer = require 'JobRenderer'
local Json = require 'Json'
local Logger = require 'Logger'
local OutputSettings = require 'OutputSettings'
local PresetProofDialog = require 'PresetProofDialog'
local VirtualCopyManager = require 'VirtualCopyManager'
local VirtualCopyPlan = require 'VirtualCopyPlan'

local PresetProofEngine = {}

PresetProofEngine.VERSION = About.VERSION

local COLLISION_LABELS = {
	ask = 'Ask for each collision',
	overwrite = 'Overwrite',
	skip = 'Skip',
	suffix = 'Add incremental suffix',
}

local START_LABELS = {
	neutral = 'neutral rendering, structure kept',
	own = 'the photo\'s current edit (presets added on top)',
	defaults = 'Lightroom defaults (everything reset, crop included)',
}

local function collectPhoto( photo )
	local path = photo:getRawMetadata( 'path' )
	local basename, extension = FilenameBuilder.splitLeaf( path )
	local dims = photo:getRawMetadata( 'dimensions' )
	return {
		id = photo.localIdentifier,
		path = path,
		basename = basename,
		extension = extension,
		width = type( dims ) == 'table' and dims.width or nil,
		height = type( dims ) == 'table' and dims.height or nil,
		isVirtualCopy = photo:getRawMetadata( 'isVirtualCopy' ) == true,
		copyName = photo:getFormattedMetadata( 'copyName' ),
	}
end

local function finalDestination( props )
	local dest = props.pm_destination
	if props.pm_datedSubfolder then
		local day = LrDate.timeToUserFormat( LrDate.currentTime(), '%Y-%m-%d' )
		dest = LrPathUtils.child( dest, day .. '_PresetProof' )
	end
	return dest
end

local function bulletList( lines, max )
	local out = {}
	for i, line in ipairs( lines ) do
		if max and i > max then
			out[ #out + 1 ] = string.format( '... and %d more (see log).', #lines - max )
			break
		end
		out[ #out + 1 ] = '- ' .. line
	end
	return table.concat( out, '\n' )
end

local function summaryText( plan, props, existingCount )
	local s = plan.summary
	local lines = {
		string.format( 'Photos: %d', s.photo_count ),
		string.format( 'Presets: %d', s.preset_count ),
		string.format( 'Strengths: %s', #s.strengths > 0 and table.concat( s.strengths, ', ' ) or '-' ),
	}
	if s.output_format == 'JPEG' then
		lines[ #lines + 1 ] = string.format( 'Format: JPEG, %s, quality %s, %s',
			s.sizing_mode == 'native' and 'native resolution' or ( 'long edge ' .. tostring( s.long_edge ) .. ' px' ),
			tostring( props.pm_jpegQuality ), tostring( props.pm_colorSpace ) )
	else
		lines[ #lines + 1 ] = 'Format: ' .. ( s.output_format == 'ORIGINAL' and 'original files, no edits' or 'DNG, native resolution' )
	end
	lines[ #lines + 1 ] = string.format( 'Total renditions: %d', s.rendition_count )
	local kept = CorrectionFilter.enabledCategories( props )
	lines[ #lines + 1 ] = string.format( 'Starting point: %s%s', START_LABELS[ CorrectionFilter.startMode( props ) ],
		#kept > 0 and ( ', kept from the photo: ' .. table.concat( kept, ', ' ) ) or '' )
	lines[ #lines + 1 ] = 'Destination: ' .. tostring( s.destination )
	lines[ #lines + 1 ] = 'Existing files: ' .. ( COLLISION_LABELS[ props.pm_collisionPolicy ] or '?' )
		.. string.format( ' (%d already present)', existingCount )
	if s.output_format ~= 'ORIGINAL' then
		lines[ #lines + 1 ] = string.format(
			'Catalog: %d temporary virtual copies (one per photo), Copy Name "%s"',
			s.photo_count, VirtualCopyPlan.WORK_COPY_NAME )
	end
	return table.concat( lines, '\n' )
end

local run

--- Entry point. Lightroom's own export ends at once: its renditions are not
-- used (photos removed from the session; exportContext:renditions() would
-- start rendering, after which skipRender() is refused). The matrix then
-- runs in a task of its own, so that its LrExportSession calls are never
-- nested inside this export (a nested session stalled and failed in test).
-- Only one matrix runs at a time.
function PresetProofEngine.processRenderedPhotos( functionContext, exportContext )
	local session = exportContext.exportSession
	local photos, photosById = {}, {}
	for photo in session:photosToExport() do
		photos[ #photos + 1 ] = photo
		photosById[ photo.localIdentifier ] = photo
	end
	for _, photo in ipairs( photos ) do
		session:removePhoto( photo )
	end

	if PresetProofEngine.running then
		LrDialogs.message( 'Lightroom Preset Proof',
			'A matrix export is already running. Wait for its end or cancel it (progress bar, top left).', 'warning' )
		return
	end

	-- plain copy of the settings: the property table belongs to the export dialog
	local props = {}
	for _, field in ipairs( OutputSettings.FIELDS ) do
		props[ field.key ] = exportContext.propertyTable[ field.key ]
	end

	PresetProofEngine.running = true
	LrTasks.startAsyncTask( function()
		LrFunctionContext.callWithContext( 'Lightroom Preset Proof', function( context )
			context:addCleanupHandler( function() PresetProofEngine.running = false end )
			local shared = {}
			local progress = LrProgressScope { title = 'Lightroom Preset Proof', functionContext = context }
			local ok, err = LrTasks.pcall( run, props, photos, photosById, progress, shared )
			if not ok then
				if shared.logger then
					shared.logger:error( 'Unexpected error at stage "' .. tostring( shared.stage ) .. '": ' .. tostring( err ) )
				end
				LrDialogs.message( 'Lightroom Preset Proof',
					string.format( 'Unexpected error at stage "%s":\n%s', tostring( shared.stage ), tostring( err ) ), 'critical' )
			end
		end )
	end )
end

run = function( props, photos, photosById, progress, shared )
	local logger, logErr = Logger.open( props.pm_logDir, props.pm_verbose )
	if not logger then
		LrDialogs.message( 'Lightroom Preset Proof', 'Cannot open the log: ' .. tostring( logErr ), 'critical' )
		return
	end
	logger:info( 'Lightroom Preset Proof ' .. PresetProofEngine.VERSION .. ', matrix export' )
	shared.logger = logger
	local function stage( name )
		shared.stage = name
		logger:info( 'Stage: ' .. name )
	end
	stage( 'read photos' )

	local photoData, unreadable = {}, {}
	for _, photo in ipairs( photos ) do
		local ok, data = LrTasks.pcall( collectPhoto, photo )
		if ok then
			photoData[ #photoData + 1 ] = data
		else
			unreadable[ #unreadable + 1 ] = tostring( data )
			logger:error( 'Cannot read photo metadata: ' .. tostring( data ) )
		end
	end
	logger:info( string.format( 'Photos in export: %d, readable: %d', #photos, #photoData ) )
	if #unreadable > 0 then
		local message = string.format( '%d of %d photo(s) could not be read: %s',
			#unreadable, #photos, unreadable[ 1 ] )
		logger:error( message )
		LrDialogs.message( LOC '$$$/PresetProof/Engine/Rejected=Export rejected', message, 'critical' )
		return
	end
	stage( 'check leftover work copies' )
	local leftovers = 0
	for _, data in ipairs( photoData ) do
		if VirtualCopyPlan.isWorkCopy( data.isVirtualCopy, data.copyName ) then
			leftovers = leftovers + 1
		end
	end
	if leftovers > 0 then
		local message = string.format( '%d selected photo(s) are work copies of a previous export (Copy Name "%s"). '
			.. 'Deselect them, or remove them: Library Filter, Kind = virtual copies, Text: Copy Name contains "%s", '
			.. 'then Photo > Remove Photos.', leftovers, VirtualCopyPlan.WORK_COPY_NAME, VirtualCopyPlan.WORK_COPY_NAME )
		logger:error( message )
		LrDialogs.message( LOC '$$$/PresetProof/Engine/Rejected=Export rejected', message, 'critical' )
		return
	end

	stage( 'resolve presets' )
	local presets, missing = PresetProofDialog.resolveSelectedPresets( props )
	logger:info( string.format( 'Presets selected: %d, missing: %d', #presets, #missing ) )
	local adaptiveNames = {}
	for _, p in ipairs( presets ) do
		if p.adaptive then
			adaptiveNames[ #adaptiveNames + 1 ] = string.format( '%s (%d AI edit%s)', p.name, p.aiMasks, p.aiMasks > 1 and 's' or '' )
		end
	end
	logger:info( string.format( 'Adaptive presets (AI masks or Lens Blur, AI update before render): %d%s', #adaptiveNames,
		#adaptiveNames > 0 and ( ' - ' .. table.concat( adaptiveNames, ', ' ) ) or '' ) )
	stage( 'plan' )
	local plan = JobPlanner.plan {
		photos = photoData,
		presets = presets,
		strengths = OutputSettings.selectedStrengths( props ),
		options = {
			outputFormat = props.pm_format,
			exportOriginal = props.pm_dngExportOriginal,
			sizingMode = props.pm_sizingMode,
			longEdge = tonumber( props.pm_longEdge ),
			allowUpscaling = props.pm_allowUpscaling,
			replaceSpaces = props.pm_replaceSpaces,
			destination = finalDestination( props ),
			reference = props.pm_exportReference ~= false,
		},
	}
	for _, uuid in ipairs( missing ) do
		table.insert( plan.warnings, 1, 'Preset no longer available, ignored: ' .. uuid )
	end
	-- partial presets (PresetGroups): no Treatment & Profile, Basic nor Auto Settings
	local partialNames = {}
	for _, p in ipairs( presets ) do
		if p.partial then
			partialNames[ #partialNames + 1 ] = string.format( '%s (%s)', p.name,
				#p.groups > 0 and table.concat( p.groups, ', ' ) or 'no rendering group' )
		end
	end
	logger:info( string.format( 'Partial presets (no profile nor Basic setting, the rest comes from the starting point): %d%s',
		#partialNames, #partialNames > 0 and ( ' - ' .. table.concat( partialNames, '; ' ) ) or '' ) )
	if #partialNames > 0 and CorrectionFilter.startMode( props ) == 'own' then
		plan.warnings[ #plan.warnings + 1 ] = string.format(
			'%d partial preset(s) are added on top of the photo\'s current edit: %s', #partialNames,
			table.concat( partialNames, '; ' ) )
	end
	for _, e in ipairs( OutputSettings.validate( props ) ) do
		plan.errors[ #plan.errors + 1 ] = e
	end

	for _, w in ipairs( plan.warnings ) do logger:warn( w ) end
	if #plan.errors > 0 then
		for _, e in ipairs( plan.errors ) do logger:error( e ) end
		LrDialogs.message( LOC '$$$/PresetProof/Engine/Rejected=Export rejected',
			bulletList( plan.errors, 12 ), 'critical' )
		return
	end

	stage( 'preflight' )
	local existing = 0
	for _, job in ipairs( plan.jobs ) do
		if LrFileUtils.exists( job.output_path ) then
			job.existing_file = true
			existing = existing + 1
		end
	end

	local info = summaryText( plan, props, existing )
	if #plan.warnings > 0 then
		info = info .. '\n\nWarnings:\n' .. bulletList( plan.warnings, 8 )
	end
	-- No confirmation dialog: the Export button already is one, and a dialog
	-- opened from this task may stay hidden behind Lightroom (seen in test).
	logger:info( 'Preflight:\n' .. info )

	-- "Ask" is settled once for every existing file.
	local policy = props.pm_collisionPolicy
	if policy == 'ask' then
		if existing == 0 then
			policy = 'skip' -- nothing to ask; a file appearing meanwhile is kept
		else
			local choice = LrDialogs.confirm(
				string.format( '%d output file(s) already exist.', existing ),
				'Replace them (the old files go to the recycle bin) or keep them and skip those renditions?',
				'Replace', 'Cancel', 'Skip' )
			if choice == 'ok' then
				policy = 'overwrite'
			elseif choice == 'other' then
				policy = 'skip'
			else
				logger:info( 'Canceled by the user at the collision question.' )
				return
			end
		end
	end
	logger:info( 'Collision policy applied: ' .. policy )

	local manifestPath = logger:sessionFile( '-manifest.json' )
	local manifest = {
		tool = 'Lightroom Preset Proof',
		version = PresetProofEngine.VERSION,
		author = About.AUTHOR,
		created = LrDate.timeToW3CDate( LrDate.currentTime() ),
		summary = plan.summary,
		settings = {
			jpeg_quality = props.pm_jpegQuality,
			color_space = props.pm_colorSpace,
			sharpening = props.pm_sharpening,
			metadata_policy = props.pm_metadata,
			collision_policy = props.pm_collisionPolicy,
			replace_spaces = props.pm_replaceSpaces == true,
			start_mode = CorrectionFilter.startMode( props ),
			kept_from_photo = CorrectionFilter.enabledCategories( props ),
		},
		warnings = plan.warnings,
		jobs = plan.jobs,
	}
	local ok, writeErr = Logger.writeFile( manifestPath, Json.encode( manifest, true ) )
	if not ok then
		logger:error( 'Cannot write manifest: ' .. tostring( writeErr ) )
		LrDialogs.message( 'Lightroom Preset Proof', 'Cannot write the job manifest: ' .. tostring( writeErr ), 'critical' )
		return
	end
	logger:info( 'Manifest written: ' .. manifestPath )

	if plan.summary.output_format == 'ORIGINAL' then
		LrDialogs.message( LOC '$$$/PresetProof/Engine/PlanOnly=Job planned, nothing rendered',
			string.format( '%d file(s) planned. Manifest:\n%s\n\nCopying original files is not implemented yet.',
				plan.summary.rendition_count, manifestPath ),
			'info' )
		return
	end

	-- One work copy per source photo; for each job: reset, preset, kept
	-- corrections, render, move.
	local keepCategories = CorrectionFilter.enabledCategories( props )
	local manager = VirtualCopyManager.new( LrApplication.activeCatalog(), logger, keepCategories,
		CorrectionFilter.flatBase( props ) )
	local renderer = JobRenderer.new( props, plan.summary.destination, policy, logger )
	local sourceIds = VirtualCopyPlan.sources( plan.jobs )
	local total = plan.summary.rendition_count
	progress:setCaption( LOC( '$$$/PresetProof/Engine/Jobs=Exporting ^1 rendition(s)', total ) )
	local consecutiveFailures = 0
	local MAX_CONSECUTIVE_FAILURES = 3

	local errors, counts = {}, { done = 0, skipped = 0, failed = 0 }
	stage( 'work copies' )
	local opened, openErr = renderer:open()
	if not opened then
		errors[ #errors + 1 ] = openErr
	else
		manager:captureSelection()
		local ok, err = LrTasks.pcall( function()
			for _, e in ipairs( manager:createWorkCopies( sourceIds, photosById ) ) do
				errors[ #errors + 1 ] = e
			end
		end )
		manager:restoreSelection()
		if not ok then
			errors[ #errors + 1 ] = tostring( err )
		end
	end

	if #errors == 0 then
		stage( 'render' )
		local startTime = LrDate.currentTime()
		for n, job in ipairs( plan.jobs ) do
			if progress and progress:isCanceled() then
				errors[ #errors + 1 ] = string.format( 'Canceled after %d of %d renditions.', n - 1, total )
				break
			end
			local label = job.reference and job.preset_name or VirtualCopyPlan.jobLabel( job.preset_name, job.strength )
			if progress then
				progress:setCaption( string.format( '%d/%d %s', n, total, label ) )
				progress:setPortionComplete( n - 1, total )
			end
			local jobOk, status, detail = LrTasks.pcall( function()
				local copy = manager:prepareJob( job )
				return renderer:render( job, copy )
			end )
			if not jobOk then
				status, detail = nil, status
			end
			if status == 'done' or status == 'skipped' then consecutiveFailures = 0 end
			if status == 'done' then
				job.status = 'done'
				job.final_path = detail
				counts.done = counts.done + 1
				logger:info( string.format( '[%d/%d] %s -> %s', n, total, label, tostring( detail ) ) )
			elseif status == 'skipped' then
				job.status = 'skipped'
				counts.skipped = counts.skipped + 1
				logger:info( string.format( '[%d/%d] %s skipped, file exists: %s', n, total, label, tostring( detail ) ) )
			else
				job.status = 'failed'
				job.error = tostring( detail )
				counts.failed = counts.failed + 1
				errors[ #errors + 1 ] = string.format( '%s: %s', tostring( job.filename ), tostring( detail ) )
				logger:error( string.format( '[%d/%d] %s failed: %s', n, total, label, tostring( detail ) ) )
				if not jobOk then break end -- catalog or preset error: stop, the next jobs would fail the same way
				consecutiveFailures = consecutiveFailures + 1
				if consecutiveFailures >= MAX_CONSECUTIVE_FAILURES then
					errors[ #errors + 1 ] = string.format( 'Stopped after %d failed renditions in a row.', consecutiveFailures )
					break
				end
			end
		end
		if progress then progress:setPortionComplete( total, total ) end
		logger:info( string.format( 'Renditions: %d done, %d skipped, %d failed, %d s',
			counts.done, counts.skipped, counts.failed, math.floor( LrDate.currentTime() - startTime ) ) )
	end
	for _, e in ipairs( errors ) do logger:error( e ) end
	if opened then renderer:close() end

	local checkOk, problems = LrTasks.pcall( manager.checkWorkCopies, manager, sourceIds )
	if not checkOk then problems = { 'Work copy check failed: ' .. tostring( problems ) } end
	for _, p in ipairs( problems ) do logger:warn( 'Before removal: ' .. p ) end
	logger:info( #problems == 0 and 'Work copy check: only "temp-export" virtual copies, safe to remove.'
		or string.format( 'Work copy check: %d problem(s), do not remove blindly.', #problems ) )

	manifest.work_copies = {
		copy_name = VirtualCopyPlan.WORK_COPY_NAME,
		count = manager.count,
		kept_corrections = keepCategories,
		removal_check = problems,
	}
	manifest.collision_policy_applied = policy
	manifest.result = { done = counts.done, skipped = counts.skipped, failed = counts.failed, errors = errors }
	local rewritten, rewriteErr = Logger.writeFile( manifestPath, Json.encode( manifest, true ) )
	if not rewritten then
		logger:error( 'Cannot update manifest: ' .. tostring( rewriteErr ) )
	end

	local removal = manager.count == 0 and '' or string.format(
		'\n\n%d work copies to remove: Library Filter, Kind = virtual copies, Text: Copy Name contains "%s", '
		.. 'select all, Photo > Remove Photos.%s',
		manager.count, VirtualCopyPlan.WORK_COPY_NAME,
		#problems == 0 and '' or ( '\nCheck first:\n' .. bulletList( problems, 6 ) ) )
	local body = string.format( '%d done, %d skipped, %d failed.\nDestination: %s%s',
		counts.done, counts.skipped, counts.failed, tostring( plan.summary.destination ), removal )
	if #errors > 0 then
		LrDialogs.message( LOC '$$$/PresetProof/Engine/Failed=Export finished with errors',
			body .. '\n\n' .. bulletList( errors, 6 ) .. '\n\nLog and manifest:\n' .. manifestPath, 'critical' )
		return
	end
	LrDialogs.message( LOC '$$$/PresetProof/Engine/Done=Export finished',
		body .. '\n\nManifest:\n' .. manifestPath, 'info' )
end

return PresetProofEngine
