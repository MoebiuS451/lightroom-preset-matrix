--[[----------------------------------------------------------------------------
OutputSettings.lua
Plug-in property keys, their defaults, and the mapping from user choices to
Lightroom export settings (LR_* keys documented in the Lightroom Classic SDK
Guide, "Lightroom Classic built-in property keys"). Pure: no Lightroom import.
------------------------------------------------------------------------------]]

local OutputSettings = {}

-- Keys persisted between sessions through exportPresetFields.
OutputSettings.FIELDS = {
	{ key = 'pm_selectedPresetUuids', default = '' },   -- comma-separated UUIDs
	{ key = 'pm_s50', default = false },
	{ key = 'pm_s100', default = true },
	{ key = 'pm_s150', default = false },
	{ key = 'pm_s200', default = false },
	{ key = 'pm_format', default = 'JPEG' },            -- 'JPEG' | 'DNG'
	{ key = 'pm_sizingMode', default = 'longEdge' },    -- 'longEdge' | 'native'
	{ key = 'pm_longEdge', default = 1920 },
	{ key = 'pm_allowUpscaling', default = false },
	{ key = 'pm_jpegQuality', default = 100 },
	{ key = 'pm_colorSpace', default = 'sRGB' },
	{ key = 'pm_sharpening', default = 'standard' },    -- none | low | standard | high
	{ key = 'pm_metadata', default = 'minimal' },       -- minimal | copyright | all
	{ key = 'pm_dngExportOriginal', default = false },
	{ key = 'pm_destination', default = '' },
	{ key = 'pm_datedSubfolder', default = false },
	{ key = 'pm_collisionPolicy', default = 'ask' },    -- ask | overwrite | skip | suffix
	{ key = 'pm_replaceSpaces', default = false },
	{ key = 'pm_startMode', default = 'neutral' },      -- neutral | own | defaults (CorrectionFilter)
	{ key = 'pm_keepDenoiseAI', default = true },        -- kept in neutral mode (CorrectionFilter.CATEGORIES)
	{ key = 'pm_keepLens', default = true },
	{ key = 'pm_keepTransform', default = true },
	{ key = 'pm_keepCrop', default = true },             -- crop rectangle, aspect, straightening
	{ key = 'pm_keepRemove', default = true },
	{ key = 'pm_keepHDR', default = true },
	{ key = 'pm_exportReference', default = true },      -- starting point render with adaptive presets
	{ key = 'pm_logDir', default = '' },                -- '' = default log folder
	{ key = 'pm_verbose', default = false },
}

OutputSettings.STRENGTH_KEYS = {
	{ strength = 50, key = 'pm_s50' },
	{ strength = 100, key = 'pm_s100' },
	{ strength = 150, key = 'pm_s150' },
	{ strength = 200, key = 'pm_s200' },
}

OutputSettings.COLOR_SPACES = { 'sRGB', 'AdobeRGB', 'ProPhotoRGB' }
OutputSettings.SHARPENING = { none = 0, low = 1, standard = 2, high = 3 }
OutputSettings.COLLISION_POLICIES = { ask = true, overwrite = true, skip = true, suffix = true }

-- "minimal" is an interpretation of the spec: Lightroom's narrowest option
-- (copyright only) plus location removal.
OutputSettings.METADATA = {
	minimal = { option = 'copyrightOnly', removeLocation = true },
	copyright = { option = 'copyrightOnly', removeLocation = false },
	all = { option = 'all', removeLocation = false },
}

-- Highest DNG compatibility value documented in the SDK guide (Camera Raw 5.4+).
OutputSettings.DNG_COMPATIBILITY = 84148224

--- Reads the selected strengths from a property table.
function OutputSettings.selectedStrengths( props )
	local result = {}
	for _, entry in ipairs( OutputSettings.STRENGTH_KEYS ) do
		if props[ entry.key ] then result[ #result + 1 ] = entry.strength end
	end
	return result
end

--- Splits the persisted UUID list.
function OutputSettings.parseUuidList( text )
	local list = {}
	if type( text ) ~= 'string' then return list end
	for uuid in text:gmatch( '[^,]+' ) do
		list[ #list + 1 ] = uuid
	end
	return list
end

--- Validates user choices that do not depend on photos or presets.
-- @return array of error messages (empty when valid)
function OutputSettings.validate( props )
	local errors = {}
	if props.pm_format == 'JPEG' then
		local q = tonumber( props.pm_jpegQuality )
		if not q or q < 0 or q > 100 then
			errors[ #errors + 1 ] = 'JPEG quality must be between 0 and 100.'
		end
		local okSpace = false
		for _, cs in ipairs( OutputSettings.COLOR_SPACES ) do
			if cs == props.pm_colorSpace then okSpace = true end
		end
		if not okSpace then
			errors[ #errors + 1 ] = 'Invalid color space: ' .. tostring( props.pm_colorSpace )
		end
		if OutputSettings.SHARPENING[ props.pm_sharpening ] == nil then
			errors[ #errors + 1 ] = 'Invalid sharpening: ' .. tostring( props.pm_sharpening )
		end
	elseif props.pm_format ~= 'DNG' then
		errors[ #errors + 1 ] = 'Invalid output format: ' .. tostring( props.pm_format )
	end
	if not OutputSettings.METADATA[ props.pm_metadata ] then
		errors[ #errors + 1 ] = 'Invalid metadata policy: ' .. tostring( props.pm_metadata )
	end
	if not OutputSettings.COLLISION_POLICIES[ props.pm_collisionPolicy ] then
		errors[ #errors + 1 ] = 'Invalid collision policy: ' .. tostring( props.pm_collisionPolicy )
	end
	if type( props.pm_destination ) ~= 'string' or props.pm_destination == '' then
		errors[ #errors + 1 ] = 'Choose a destination folder.'
	end
	return errors
end

--- Builds the LrExportSession settings for one job, rendered into stagingDir.
-- Final naming and moving are done by the engine, not by Lightroom.
-- @param job planned job (JobPlanner)
-- @param props plug-in property table
-- @param stagingDir absolute staging folder
-- @param stagingStem file name without extension inside the staging folder
function OutputSettings.toExportSettings( job, props, stagingDir, stagingStem )
	local meta = OutputSettings.METADATA[ props.pm_metadata ] or OutputSettings.METADATA.minimal
	local s = {
		LR_export_destinationType = 'specificFolder',
		LR_export_destinationPathPrefix = stagingDir,
		LR_export_useSubfolder = false,
		LR_collisionHandling = 'overwrite', -- staging only; final collisions handled by the engine
		LR_reimportExportedPhoto = false,
		LR_renamingTokensOn = true,
		LR_tokens = '{{custom_token}}',
		LR_tokenCustomString = stagingStem,
		LR_extensionCase = 'lowercase',
		LR_useWatermark = false,
		LR_embeddedMetadataOption = meta.option,
		LR_removeLocationMetadata = meta.removeLocation,
		LR_size_doConstrain = false,
		LR_outputSharpeningOn = false,
	}
	if job.output_format == 'ORIGINAL' then
		s.LR_format = 'ORIGINAL'
	elseif job.output_format == 'DNG' then
		s.LR_format = 'DNG'
		s.LR_DNG_previewSize = 'medium'
		s.LR_DNG_compatability = OutputSettings.DNG_COMPATIBILITY -- SDK spelling
		s.LR_DNG_conversionMethod = 'preserveRAW'
		s.LR_DNG_embedRAW = false
	else
		s.LR_format = 'JPEG'
		s.LR_jpeg_quality = ( tonumber( props.pm_jpegQuality ) or 100 ) / 100
		s.LR_jpeg_useLimitSize = false
		s.LR_export_colorSpace = props.pm_colorSpace or 'sRGB'
		s.LR_export_bitDepth = 8
		s.LR_size_resolution = 240
		s.LR_size_resolutionUnits = 'inch'
		if job.sizing_mode == 'longEdge' and job.resize_applied then
			s.LR_size_doConstrain = true
			s.LR_size_resizeType = 'longEdge'
			s.LR_size_units = 'pixels'
			s.LR_size_maxHeight = job.long_edge_requested
			s.LR_size_maxWidth = job.long_edge_requested
			s.LR_size_doNotEnlarge = not props.pm_allowUpscaling
		end
		local level = OutputSettings.SHARPENING[ props.pm_sharpening ] or 2
		if level > 0 then
			s.LR_outputSharpeningOn = true
			s.LR_outputSharpeningMedia = 'screen'
			s.LR_outputSharpeningLevel = level
		end
	end
	return s
end

return OutputSettings
