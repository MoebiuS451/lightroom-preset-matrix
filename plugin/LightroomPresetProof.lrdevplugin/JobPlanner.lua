--[[----------------------------------------------------------------------------
JobPlanner.lua
Builds the exact job matrix photo x preset x strength before any rendering.
Pure: no Lightroom import. Input is plain data collected by the engine.

Order follows the spec example: photo, then strength, then preset.
A preset without native Amount support yields a single w100 job per photo,
whatever strengths are selected (spec rules 10 and 11).
------------------------------------------------------------------------------]]

local FilenameBuilder = require 'FilenameBuilder'
local PresetStrength = require 'PresetStrength'

local JobPlanner = {}

JobPlanner.LONG_EDGES = { 1920, 2000, 3000, 3840 }
JobPlanner.DEFAULT_LONG_EDGE = 1920
JobPlanner.MAX_PATH = 259            -- Windows MAX_PATH minus terminator
JobPlanner.DNG_WARNING_THRESHOLD = 20 -- renditions; DNG files are large
JobPlanner.REFERENCE_NAME = 'Origin (starting point, no preset)'

local function contains( list, value )
	for _, v in ipairs( list ) do
		if v == value then return true end
	end
	return false
end

local function joinPath( dir, leaf, sep )
	sep = sep or '\\'
	if dir:sub( -1 ) == '\\' or dir:sub( -1 ) == '/' then
		return dir .. leaf
	end
	return dir .. sep .. leaf
end

local function normalizeStrengths( strengths, errors )
	local seen, result = {}, {}
	for _, s in ipairs( strengths or {} ) do
		if not contains( PresetStrength.ALLOWED, s ) then
			errors[ #errors + 1 ] = 'Invalid strength: ' .. tostring( s )
		elseif not seen[ s ] then
			seen[ s ] = true
			result[ #result + 1 ] = s
		end
	end
	table.sort( result )
	return result
end

--- Plans the job.
-- @param input table:
--   photos  : array of { id, path, basename, extension, width, height, isVirtualCopy }
--   presets : array of { uuid, name, path, folder, amountSupported, amountReason }
--   strengths : array of numbers (50, 100, 150, 200)
--   options : {
--     outputFormat   'JPEG' | 'DNG'
--     exportOriginal boolean (DNG only: original file, no edits, no preset)
--     sizingMode     'longEdge' | 'native' (JPEG)
--     longEdge       number (JPEG longEdge)
--     allowUpscaling boolean
--     replaceSpaces  boolean
--     reference      boolean: with at least one adaptive preset, one render per
--                    photo of the starting point without preset (job.reference)
--     destination    final folder (already includes the dated subfolder)
--     pathSeparator  optional, default '\'
--   }
-- @return plan { jobs, warnings, errors, summary }; errors non-empty = reject
function JobPlanner.plan( input )
	local jobs, warnings, errors = {}, {}, {}
	input = input or {}
	local photos = input.photos or {}
	local presets = input.presets or {}
	local opts = input.options or {}

	-- Validation ---------------------------------------------------------
	if #photos == 0 then
		errors[ #errors + 1 ] = 'No photo selected.'
	end
	if type( opts.destination ) ~= 'string' or opts.destination == '' then
		errors[ #errors + 1 ] = 'No destination folder.'
	end
	local format = opts.outputFormat
	if format ~= 'JPEG' and format ~= 'DNG' then
		errors[ #errors + 1 ] = 'Invalid output format: ' .. tostring( format )
	end
	local exportOriginal = ( format == 'DNG' and opts.exportOriginal == true )

	local strengths = normalizeStrengths( input.strengths, errors )
	if not exportOriginal then
		if #presets == 0 then
			errors[ #errors + 1 ] = 'No Develop preset selected.'
		end
		if #strengths == 0 then
			errors[ #errors + 1 ] = 'No strength selected.'
		end
	end

	local sizingMode, longEdge = nil, nil
	if format == 'JPEG' then
		sizingMode = opts.sizingMode
		if sizingMode == 'longEdge' then
			longEdge = opts.longEdge
			if not contains( JobPlanner.LONG_EDGES, longEdge ) then
				errors[ #errors + 1 ] = 'Invalid long edge: ' .. tostring( longEdge )
			end
		elseif sizingMode ~= 'native' then
			errors[ #errors + 1 ] = 'Invalid JPEG sizing mode: ' .. tostring( sizingMode )
		end
	end

	if #errors > 0 then
		return { jobs = jobs, warnings = warnings, errors = errors, summary = {} }
	end

	-- Preset warnings (once per preset) --------------------------------------
	local unsupportedCount = 0
	if not exportOriginal then
		for _, preset in ipairs( presets ) do
			if not preset.amountSupported then
				unsupportedCount = unsupportedCount + 1
				warnings[ #warnings + 1 ] = string.format(
					'Strength not supported: "%s" (%s). Only w100 is exported.',
					tostring( preset.name ), tostring( preset.amountReason or 'no native Amount' ) )
			end
		end
	end

	-- Matrix --------------------------------------------------------------------
	local function addJob( photo, preset, strength, reference )
		local job = {
			index = #jobs + 1,
			photo_id = photo.id,
			source_path = photo.path,
			is_virtual_copy_source = photo.isVirtualCopy == true,
			output_format = exportOriginal and 'ORIGINAL' or format,
			status = 'planned',
		}
		if reference then
			-- starting point rendered without preset, to compare the adaptive renders with
			job.reference = true
			preset = { name = JobPlanner.REFERENCE_NAME, amountSupported = false }
		end
		local sourceLongEdge = nil
		if type( photo.width ) == 'number' and type( photo.height ) == 'number' then
			sourceLongEdge = math.max( photo.width, photo.height )
		end

		if exportOriginal then
			job.output_extension = ( photo.extension or '' ):lower()
			job.sizing_mode = 'native'
			job.native_resolution = true
			job.resize_applied = false
			job.long_edge_actual = sourceLongEdge
		else
			job.preset_uuid = preset.uuid
			job.preset_name = preset.name
			job.preset_path = preset.path
			job.preset_folder = preset.folder
			job.amount_supported = preset.amountSupported == true
			job.adaptive = preset.adaptive == true     -- AI masks: needs an AI update before render
			job.strength = strength
			job.amount = job.amount_supported and PresetStrength.toAmount( strength ) or nil
			job.output_extension = ( format == 'DNG' ) and 'dng' or 'jpg'
			if format == 'DNG' or sizingMode == 'native' then
				job.sizing_mode = 'native'
				job.native_resolution = true
				job.resize_applied = false
				job.long_edge_actual = sourceLongEdge
			else
				job.sizing_mode = 'longEdge'
				job.long_edge_requested = longEdge
				if sourceLongEdge and sourceLongEdge < longEdge and not opts.allowUpscaling then
					job.native_resolution = true
					job.resize_applied = false
					job.long_edge_actual = sourceLongEdge
					job.rendered_at_native = true
				else
					job.native_resolution = false
					job.resize_applied = true
					job.long_edge_actual = longEdge
					if not sourceLongEdge then
						job.dimension_unknown = true
					end
				end
			end
		end

		local name, err = FilenameBuilder.build {
			basename = photo.basename,
			presetName = job.preset_name,
			strength = job.strength,
			outputFormat = job.output_format,
			sizingMode = job.sizing_mode,
			longEdge = job.long_edge_requested,
			renderedAtNative = job.rendered_at_native,
			sourceExtension = photo.extension,
			replaceSpaces = opts.replaceSpaces,
			adaptive = job.adaptive,
			reference = job.reference,
		}
		if not name then
			errors[ #errors + 1 ] = string.format( 'Cannot name output for %s: %s',
				tostring( photo.path ), tostring( err ) )
			return
		end
		job.filename = name
		job.output_path = joinPath( opts.destination, name, opts.pathSeparator )
		jobs[ #jobs + 1 ] = job
	end

	local anyAdaptive = false
	for _, preset in ipairs( presets ) do
		if preset.adaptive then anyAdaptive = true end
	end
	local withReference = opts.reference == true and anyAdaptive and not exportOriginal

	local unknownDims = 0
	for _, photo in ipairs( photos ) do
		if exportOriginal then
			addJob( photo, nil, nil )
		else
			if withReference then
				addJob( photo, nil, PresetStrength.DEFAULT, true )
			end
			local emitted = {}
			for _, s in ipairs( strengths ) do
				for _, preset in ipairs( presets ) do
					local effective = preset.amountSupported and s or PresetStrength.DEFAULT
					local key = tostring( preset.uuid ) .. '#' .. effective
					if not emitted[ key ] then
						emitted[ key ] = true
						addJob( photo, preset, effective )
					end
				end
			end
		end
		if type( photo.width ) ~= 'number' or type( photo.height ) ~= 'number' then
			unknownDims = unknownDims + 1
		end
	end

	-- Collisions inside the job and path length ---------------------------------
	local byPath = {}
	for _, job in ipairs( jobs ) do
		local key = job.output_path:lower() -- NTFS is case-insensitive
		if byPath[ key ] then
			errors[ #errors + 1 ] = string.format(
				'Two jobs produce the same file "%s" (%s and %s). Rename a preset or a source file.',
				job.filename, tostring( byPath[ key ].source_path ), tostring( job.source_path ) )
		else
			byPath[ key ] = job
		end
		if #job.output_path > JobPlanner.MAX_PATH then
			errors[ #errors + 1 ] = 'Output path too long: ' .. job.output_path
		end
	end

	if format == 'JPEG' and sizingMode == 'longEdge' and unknownDims > 0 then
		warnings[ #warnings + 1 ] = string.format(
			'%d photo(s) with unknown dimensions: long edge kept as requested, Lightroom prevents enlargement unless upscaling is allowed.',
			unknownDims )
	end
	if format == 'DNG' and #jobs >= JobPlanner.DNG_WARNING_THRESHOLD then
		warnings[ #warnings + 1 ] = string.format(
			'%d DNG renditions planned: DNG files are large, check free disk space.', #jobs )
	end

	local summary = {
		photo_count = #photos,
		preset_count = exportOriginal and 0 or #presets,
		strength_count = exportOriginal and 0 or #strengths,
		strengths = strengths,
		output_format = exportOriginal and 'ORIGINAL' or format,
		sizing_mode = sizingMode or 'native',
		long_edge = longEdge,
		allow_upscaling = opts.allowUpscaling == true,
		rendition_count = #jobs,
		unsupported_amount_presets = unsupportedCount,
		destination = opts.destination,
	}
	return { jobs = jobs, warnings = warnings, errors = errors, summary = summary }
end

return JobPlanner
