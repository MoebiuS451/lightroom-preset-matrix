--[[----------------------------------------------------------------------------
PresetProofDialog.lua
Export dialog sections: presets, strengths, output format, JPEG settings and
sizing, DNG settings, destination and collisions, advanced options.
Nothing here writes to the catalog.
------------------------------------------------------------------------------]]

local LrDialogs = import 'LrDialogs'
local LrView = import 'LrView'

local OutputSettings = require 'OutputSettings'
local PresetFilter = require 'PresetFilter'
local PresetLibrary = require 'PresetLibrary'

local bind = LrView.bind
local share = LrView.share

local PresetProofDialog = {}

-- Preset tree loaded in startDialog, reused by the sections builder.
local state = { tree = {}, index = {}, loadError = nil }

local function sizingChoiceFrom( props )
	if props.pm_sizingMode == 'native' then return 'native' end
	return tostring( props.pm_longEdge or 1920 )
end

local function selectedPresets( props )
	local list = {}
	for _, folder in ipairs( state.tree ) do
		for _, preset in ipairs( folder.presets ) do
			if props[ PresetLibrary.checkboxKey( preset.uuid ) ] then
				list[ #list + 1 ] = preset
			end
		end
	end
	return list
end

local function updateStatus( props )
	local presets = selectedPresets( props )
	local uuids, unsupported = {}, 0
	for _, preset in ipairs( presets ) do
		uuids[ #uuids + 1 ] = preset.uuid
		if not PresetLibrary.detectAmount( preset ) then
			unsupported = unsupported + 1
		end
	end
	props.pm_selectedPresetUuids = table.concat( uuids, ',' )

	-- Strengths other than 100 are useless when no selected preset supports Amount.
	props.pm_strengthsEnabled = ( #presets == 0 ) or ( unsupported < #presets )

	if #presets == 0 then
		props.pm_presetStatus = LOC '$$$/PresetProof/Dialog/NoPreset=No preset selected.'
	elseif unsupported == 0 then
		props.pm_presetStatus = LOC( '$$$/PresetProof/Dialog/PresetCount=^1 preset(s) selected.', #presets )
	else
		props.pm_presetStatus = LOC( '$$$/PresetProof/Dialog/PresetCountUnsupported=^1 preset(s) selected, ^2 without native Amount: only w100 is exported for those.', #presets, unsupported )
	end

	local message
	local strengths = OutputSettings.selectedStrengths( props )
	local exportOriginal = props.pm_format == 'DNG' and props.pm_dngExportOriginal
	if state.loadError then
		message = state.loadError
	elseif not exportOriginal and #presets == 0 then
		message = LOC '$$$/PresetProof/Dialog/Error/NoPreset=Select at least one Develop preset.'
	elseif not exportOriginal and #strengths == 0 then
		message = LOC '$$$/PresetProof/Dialog/Error/NoStrength=Select at least one strength.'
	else
		local errors = OutputSettings.validate( props )
		message = errors[ 1 ]
	end
	props.LR_cantExportBecause = message
end

local function syncSizing( props )
	local choice = props.pm_sizingChoice
	if choice == 'native' then
		props.pm_sizingMode = 'native'
	else
		props.pm_sizingMode = 'longEdge'
		props.pm_longEdge = tonumber( choice ) or 1920
	end
end

-- Search results ---------------------------------------------------------------
-- LrView keeps the layout space of hidden views, so filtering the full tree
-- would leave gaps. Matches are shown instead in a fixed pool of result rows,
-- overlaid on the tree, whose titles and values are bound dynamically.

local RESULT_SLOTS = 40

local function slotKey( kind, i ) return 'pm_res_' .. kind .. '_' .. i end

local function refreshResults( props )
	local matches = PresetFilter.matches( state.tree, props.pm_presetFilter )
	state.matches = matches
	state.slotOf = {}
	state.syncing = true
	for i = 1, RESULT_SLOTS do
		local preset = matches[ i ]
		if preset then
			state.slotOf[ preset.uuid ] = i
			props[ slotKey( 'title', i ) ] = preset.name .. '   (' .. tostring( preset.folder ) .. ')'
			props[ slotKey( 'value', i ) ] = props[ PresetLibrary.checkboxKey( preset.uuid ) ] == true
			props[ slotKey( 'visible', i ) ] = true
		else
			props[ slotKey( 'title', i ) ] = ''
			props[ slotKey( 'value', i ) ] = false
			props[ slotKey( 'visible', i ) ] = false
		end
	end
	state.syncing = false

	local query = PresetFilter.normalize( props.pm_presetFilter )
	props.pm_filterActive = query ~= ''
	if query == '' then
		props.pm_filterStatus = ''
	elseif #matches == 0 then
		props.pm_filterStatus = LOC '$$$/PresetProof/Dialog/NoMatch=No matching preset.'
	elseif #matches > RESULT_SLOTS then
		props.pm_filterStatus = LOC( '$$$/PresetProof/Dialog/MatchesTruncated=^1 matches, first ^2 shown: refine the search. "Select matches" applies to all ^1.', #matches, RESULT_SLOTS )
	else
		props.pm_filterStatus = LOC( '$$$/PresetProof/Dialog/Matches=^1 match(es).', #matches )
	end
end

local function setMatches( props, value )
	for _, preset in ipairs( state.matches or {} ) do
		props[ PresetLibrary.checkboxKey( preset.uuid ) ] = value
	end
end

function PresetProofDialog.startDialog( props )
	local tree, err = PresetLibrary.list()
	state.tree = tree
	state.index = PresetLibrary.index( tree )
	state.loadError = err
	state.matches = {}
	state.slotOf = {}

	local selected = {}
	for _, uuid in ipairs( OutputSettings.parseUuidList( props.pm_selectedPresetUuids ) ) do
		selected[ uuid ] = true
	end
	local observer = function() updateStatus( props ) end
	for _, folder in ipairs( tree ) do
		for _, preset in ipairs( folder.presets ) do
			local key = PresetLibrary.checkboxKey( preset.uuid )
			props[ key ] = selected[ preset.uuid ] == true
			props:addObserver( key, function()
				local slot = state.slotOf[ preset.uuid ]
				if slot and not state.syncing then
					state.syncing = true
					props[ slotKey( 'value', slot ) ] = props[ key ] == true
					state.syncing = false
				end
				updateStatus( props )
			end )
		end
	end

	-- Search field and result rows (transient, not saved with the export preset).
	props.pm_presetFilter = ''
	for i = 1, RESULT_SLOTS do
		props:addObserver( slotKey( 'value', i ), function()
			if state.syncing then return end
			local preset = state.matches[ i ]
			if preset then
				props[ PresetLibrary.checkboxKey( preset.uuid ) ] = props[ slotKey( 'value', i ) ] == true
			end
		end )
	end
	props:addObserver( 'pm_presetFilter', function() refreshResults( props ) end )
	refreshResults( props )

	props.pm_sizingChoice = sizingChoiceFrom( props )
	props:addObserver( 'pm_sizingChoice', function() syncSizing( props ) updateStatus( props ) end )

	for _, field in ipairs( OutputSettings.FIELDS ) do
		if field.key ~= 'pm_selectedPresetUuids' then
			props:addObserver( field.key, observer )
		end
	end
	updateStatus( props )
end

local function setFolder( props, folder, value )
	for _, preset in ipairs( folder.presets ) do
		props[ PresetLibrary.checkboxKey( preset.uuid ) ] = value
	end
end

local function setAll( props, value )
	for _, folder in ipairs( state.tree ) do
		setFolder( props, folder, value )
	end
end

local function presetSection( f, props )
	local folderViews = {}
	for _, folder in ipairs( state.tree ) do
		local rows = {
			f:row {
				f:static_text { title = folder.name, font = '<system/bold>', fill_horizontal = 1 },
				f:push_button {
					title = LOC '$$$/PresetProof/Dialog/All=All',
					size = 'mini',
					action = function() setFolder( props, folder, true ) end,
				},
				f:push_button {
					title = LOC '$$$/PresetProof/Dialog/None=None',
					size = 'mini',
					action = function() setFolder( props, folder, false ) end,
				},
			},
		}
		for _, preset in ipairs( folder.presets ) do
			rows[ #rows + 1 ] = f:checkbox {
				title = preset.name,
				value = bind( PresetLibrary.checkboxKey( preset.uuid ) ),
			}
		end
		rows.spacing = f:label_spacing()
		folderViews[ #folderViews + 1 ] = f:column( rows )
	end
	if #folderViews == 0 then
		folderViews[ 1 ] = f:static_text {
			title = state.loadError or LOC '$$$/PresetProof/Dialog/NoPresetFound=No Develop preset found.',
		}
	end
	folderViews.spacing = f:control_spacing()

	local resultRows = { spacing = f:label_spacing() }
	for i = 1, RESULT_SLOTS do
		resultRows[ #resultRows + 1 ] = f:checkbox {
			title = bind( slotKey( 'title', i ) ),
			value = bind( slotKey( 'value', i ) ),
			visible = bind( slotKey( 'visible', i ) ),
			fill_horizontal = 1,
		}
	end

	local notFiltering = bind { key = 'pm_filterActive', transform = function( v ) return not v end }

	return {
		title = LOC '$$$/PresetProof/Dialog/Presets=Develop presets',
		synopsis = bind 'pm_presetStatus',
		f:row {
			f:static_text { title = LOC '$$$/PresetProof/Dialog/Search=Search:' },
			f:edit_field {
				value = bind 'pm_presetFilter',
				immediate = true,
				width_in_chars = 24,
				tooltip = LOC '$$$/PresetProof/Dialog/SearchTip=Part of a preset or folder name, case-insensitive',
			},
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/ClearSearch=Clear',
				enabled = bind 'pm_filterActive',
				action = function() props.pm_presetFilter = '' end,
			},
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/SelectMatches=Select matches',
				enabled = bind 'pm_filterActive',
				action = function() setMatches( props, true ) end,
			},
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/ClearMatches=Clear matches',
				enabled = bind 'pm_filterActive',
				action = function() setMatches( props, false ) end,
			},
		},
		f:static_text {
			title = bind 'pm_filterStatus',
			visible = bind 'pm_filterActive',
			fill_horizontal = 1,
		},
		f:row {
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/SelectAll=Select all',
				action = function() setAll( props, true ) end,
			},
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/ClearAll=Clear all',
				action = function() setAll( props, false ) end,
			},
			f:static_text { title = bind 'pm_presetStatus', fill_horizontal = 1 },
		},
		f:column {
			place = 'overlapping',
			f:scrolled_view {
				width = 560,
				height = 280,
				horizontal_scroller = false,
				visible = notFiltering,
				f:column( folderViews ),
			},
			f:scrolled_view {
				width = 560,
				height = 280,
				horizontal_scroller = false,
				visible = bind 'pm_filterActive',
				f:column( resultRows ),
			},
		},
	}
end

local function isJpeg( value ) return value == 'JPEG' end
local function isDng( value ) return value == 'DNG' end

local function outputSection( f, props )
	local strengthBoxes = { spacing = f:control_spacing() }
	for _, entry in ipairs( OutputSettings.STRENGTH_KEYS ) do
		strengthBoxes[ #strengthBoxes + 1 ] = f:checkbox {
			title = tostring( entry.strength ),
			value = bind( entry.key ),
			enabled = ( entry.strength == 100 ) and true or bind 'pm_strengthsEnabled',
		}
	end

	local sizingRadios = {
		f:radio_button {
			title = LOC '$$$/PresetProof/Dialog/Native=Native resolution',
			value = bind 'pm_sizingChoice',
			checked_value = 'native',
		},
	}
	for _, edge in ipairs( { 1920, 2000, 3000, 3840 } ) do
		sizingRadios[ #sizingRadios + 1 ] = f:radio_button {
			title = LOC( '$$$/PresetProof/Dialog/LongEdge=Long edge ^1 px', edge ),
			value = bind 'pm_sizingChoice',
			checked_value = tostring( edge ),
		}
	end

	local label = function( text )
		return f:static_text { title = text, alignment = 'right', width = share 'pm_labelWidth' }
	end

	return {
		title = LOC '$$$/PresetProof/Dialog/Output=Strengths and output',
		synopsis = bind 'pm_format',
		f:row {
			label( LOC '$$$/PresetProof/Dialog/Strengths=Strengths:' ),
			f:row( strengthBoxes ),
		},
		f:row {
			f:spacer { width = share 'pm_labelWidth' },
			f:static_text {
				title = LOC '$$$/PresetProof/Dialog/StrengthHelp=Native Amount (50 to 200). Presets without Amount support are exported at w100 only.',
				size = 'small', fill_horizontal = 1, height_in_lines = 2, width_in_chars = 60,
			},
		},
		f:row {
			label( LOC '$$$/PresetProof/Dialog/Format=Format:' ),
			f:popup_menu {
				value = bind 'pm_format',
				items = {
					{ title = 'JPEG', value = 'JPEG' },
					{ title = LOC '$$$/PresetProof/Dialog/DngNative=DNG (native resolution)', value = 'DNG' },
				},
			},
		},
		-- JPEG settings
		f:row {
			visible = bind { key = 'pm_format', transform = isJpeg },
			label( LOC '$$$/PresetProof/Dialog/Quality=Quality:' ),
			f:slider { value = bind 'pm_jpegQuality', min = 0, max = 100, integral = true, width = 160 },
			f:edit_field { value = bind 'pm_jpegQuality', min = 0, max = 100, precision = 0, width_in_digits = 4 },
		},
		f:row {
			visible = bind { key = 'pm_format', transform = isJpeg },
			label( LOC '$$$/PresetProof/Dialog/ColorSpace=Color space:' ),
			f:popup_menu {
				value = bind 'pm_colorSpace',
				items = {
					{ title = 'sRGB', value = 'sRGB' },
					{ title = 'Adobe RGB (1998)', value = 'AdobeRGB' },
					{ title = 'ProPhoto RGB', value = 'ProPhotoRGB' },
				},
			},
			f:static_text { title = LOC '$$$/PresetProof/Dialog/BitDepth=8 bits/component (JPEG)' },
		},
		f:row {
			visible = bind { key = 'pm_format', transform = isJpeg },
			label( LOC '$$$/PresetProof/Dialog/Sharpening=Output sharpening:' ),
			f:popup_menu {
				value = bind 'pm_sharpening',
				items = {
					{ title = LOC '$$$/PresetProof/Dialog/Sharp/None=None', value = 'none' },
					{ title = LOC '$$$/PresetProof/Dialog/Sharp/Low=Low (screen)', value = 'low' },
					{ title = LOC '$$$/PresetProof/Dialog/Sharp/Standard=Standard (screen)', value = 'standard' },
					{ title = LOC '$$$/PresetProof/Dialog/Sharp/High=High (screen)', value = 'high' },
				},
			},
		},
		f:row {
			visible = bind { key = 'pm_format', transform = isJpeg },
			label( LOC '$$$/PresetProof/Dialog/Sizing=Size:' ),
			f:column( sizingRadios ),
			f:checkbox {
				title = LOC '$$$/PresetProof/Dialog/AllowUpscaling=Allow upscaling',
				value = bind 'pm_allowUpscaling',
			},
		},
		-- DNG settings
		f:row {
			visible = bind { key = 'pm_format', transform = isDng },
			f:spacer { width = share 'pm_labelWidth' },
			f:column {
				f:static_text {
					title = LOC '$$$/PresetProof/Dialog/DngHelp=Native pixel dimensions, preset and Amount applied. No resizing, quality, color space or sharpening.',
					width_in_chars = 60, height_in_lines = 2,
				},
				f:checkbox {
					title = LOC '$$$/PresetProof/Dialog/DngOriginal=Export original, no edits (no preset, no strength)',
					value = bind 'pm_dngExportOriginal',
				},
			},
		},
		f:row {
			label( LOC '$$$/PresetProof/Dialog/Metadata=Metadata:' ),
			f:popup_menu {
				value = bind 'pm_metadata',
				items = {
					{ title = LOC '$$$/PresetProof/Dialog/Meta/Minimal=Minimal (copyright, no location)', value = 'minimal' },
					{ title = LOC '$$$/PresetProof/Dialog/Meta/Copyright=Copyright only', value = 'copyright' },
					{ title = LOC '$$$/PresetProof/Dialog/Meta/All=All metadata', value = 'all' },
				},
			},
		},
	}
end

local function destinationSection( f, props )
	local label = function( text )
		return f:static_text { title = text, alignment = 'right', width = share 'pm_labelWidth' }
	end
	return {
		title = LOC '$$$/PresetProof/Dialog/Destination=Destination',
		synopsis = bind 'pm_destination',
		f:row {
			label( LOC '$$$/PresetProof/Dialog/Folder=Folder:' ),
			f:edit_field { value = bind 'pm_destination', fill_horizontal = 1, width_in_chars = 40, immediate = true },
			f:push_button {
				title = LOC '$$$/PresetProof/Dialog/Choose=Choose...',
				action = function()
					local result = LrDialogs.runOpenPanel {
						title = LOC '$$$/PresetProof/Dialog/ChooseTitle=Destination folder',
						canChooseFiles = false,
						canChooseDirectories = true,
						canCreateDirectories = true,
						allowsMultipleSelection = false,
					}
					if result and result[ 1 ] then
						props.pm_destination = result[ 1 ]
					end
				end,
			},
		},
		f:row {
			f:spacer { width = share 'pm_labelWidth' },
			f:checkbox {
				title = LOC '$$$/PresetProof/Dialog/DatedSubfolder=Dated subfolder (YYYY-MM-DD_PresetProof)',
				value = bind 'pm_datedSubfolder',
			},
		},
		f:row {
			label( LOC '$$$/PresetProof/Dialog/Collisions=Existing files:' ),
			f:popup_menu {
				value = bind 'pm_collisionPolicy',
				items = {
					{ title = LOC '$$$/PresetProof/Dialog/Coll/Ask=Ask for each collision', value = 'ask' },
					{ title = LOC '$$$/PresetProof/Dialog/Coll/Overwrite=Overwrite', value = 'overwrite' },
					{ title = LOC '$$$/PresetProof/Dialog/Coll/Skip=Skip', value = 'skip' },
					{ title = LOC '$$$/PresetProof/Dialog/Coll/Suffix=Add incremental suffix', value = 'suffix' },
				},
			},
		},
		f:row {
			f:spacer { width = share 'pm_labelWidth' },
			f:checkbox {
				title = LOC '$$$/PresetProof/Dialog/ReplaceSpaces=Replace spaces with underscores in file names',
				value = bind 'pm_replaceSpaces',
			},
		},
	}
end

local function advancedSection( f, props )
	return {
		title = LOC '$$$/PresetProof/Dialog/Advanced=Advanced',
		f:checkbox {
			title = LOC '$$$/PresetProof/Dialog/FlatBase=Start every preset from Lightroom defaults (flat base, ignores the photo\'s own edit)',
			value = bind 'pm_flatBase',
		},
		f:checkbox {
			title = LOC '$$$/PresetProof/Dialog/Preserve=Preserve selected technical corrections',
			value = bind 'pm_preserveCorrections',
		},
		f:row {
			f:spacer { width = 20 },
			f:column {
				enabled = bind 'pm_preserveCorrections',
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepDenoise=Denoise / noise reduction', value = bind 'pm_keepDenoise', enabled = bind 'pm_preserveCorrections' },
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepCA=Chromatic aberration', value = bind 'pm_keepChromaticAberration', enabled = bind 'pm_preserveCorrections' },
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepAI=AI corrections (when accessible through the SDK)', value = bind 'pm_keepAI', enabled = bind 'pm_preserveCorrections' },
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepLens=Lens corrections', value = bind 'pm_keepLens', enabled = bind 'pm_preserveCorrections' },
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepGeometry=Geometry (Upright, Transform, straightening)', value = bind 'pm_keepGeometry', enabled = bind 'pm_preserveCorrections' },
				f:checkbox { title = LOC '$$$/PresetProof/Dialog/KeepCrop=Crop', value = bind 'pm_keepCrop', enabled = bind 'pm_preserveCorrections' },
			},
		},
		f:row {
			f:static_text { title = LOC '$$$/PresetProof/Dialog/LogDir=Log folder:' },
			f:edit_field { value = bind 'pm_logDir', fill_horizontal = 1, width_in_chars = 36 },
		},
		f:static_text {
			title = LOC '$$$/PresetProof/Dialog/LogDirHelp=Empty: Documents\\Lightroom Preset Proof\\logs',
			size = 'small',
		},
		f:checkbox {
			title = LOC '$$$/PresetProof/Dialog/Verbose=Verbose logging',
			value = bind 'pm_verbose',
		},
	}
end

function PresetProofDialog.sectionsForTopOfDialog( f, props )
	return {
		presetSection( f, props ),
		outputSection( f, props ),
		destinationSection( f, props ),
		advancedSection( f, props ),
	}
end

--- Selected preset records (with Amount detection) for the engine.
function PresetProofDialog.resolveSelectedPresets( props )
	if #state.tree == 0 then
		local tree = PresetLibrary.list()
		state.tree = tree
		state.index = PresetLibrary.index( tree )
	end
	local result, missing = {}, {}
	for _, uuid in ipairs( OutputSettings.parseUuidList( props.pm_selectedPresetUuids ) ) do
		local preset = state.index[ uuid ]
		if preset then
			PresetLibrary.detectAmount( preset )
			result[ #result + 1 ] = preset
		else
			missing[ #missing + 1 ] = uuid
		end
	end
	return result, missing
end

return PresetProofDialog
