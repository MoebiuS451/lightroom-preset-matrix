--[[----------------------------------------------------------------------------
PresetLibrary.lua
Lists user-selectable Develop presets grouped by their Lightroom preset folder
(LrApplication.developPresetFolders). Read-only. Plug-in private presets
("Plugin Develop Presets", see LrApplication.addDevelopPresetForPlugin) are
not selectable.
------------------------------------------------------------------------------]]

local LrApplication = import 'LrApplication'
local LrFileUtils = import 'LrFileUtils'
local LrTasks = import 'LrTasks'

local PresetGroups = require 'PresetGroups'
local PresetStrength = require 'PresetStrength'

local PresetLibrary = {}

local PLUGIN_PRIVATE_FOLDER = 'plugin develop presets'

local function isPluginPrivate( folderName, folderPath )
	local name = type( folderName ) == 'string' and folderName:lower() or ''
	local path = type( folderPath ) == 'string' and folderPath:lower() or ''
	return name == PLUGIN_PRIVATE_FOLDER or path:find( PLUGIN_PRIVATE_FOLDER, 1, true ) ~= nil
end

--- Protected call usable inside a Lightroom task: standard pcall refuses a
-- yield ("Yielding is not allowed within a C or metamethod call") and most
-- catalog/metadata calls may yield. Outside a task (dialog callbacks), plain
-- pcall is used.
function PresetLibrary.protectedCall( fn, ... )
	if LrTasks.canYield() then
		return LrTasks.pcall( fn, ... )
	end
	return pcall( fn, ... )
end

local function safeCall( fn, ... )
	local ok, result = PresetLibrary.protectedCall( fn, ... )
	if ok then return result end
	return nil
end

--- Returns the folder tree.
-- @return array of { name, path, presets = array of { uuid, name, path, folder } },
--         and an error message when Lightroom refused the call
function PresetLibrary.list()
	local ok, folders = PresetLibrary.protectedCall( LrApplication.developPresetFolders )
	if not ok or type( folders ) ~= 'table' then
		return {}, 'cannot list Develop preset folders: ' .. tostring( folders )
	end
	local result = {}
	for _, folder in ipairs( folders ) do
		local folderName = safeCall( folder.getName, folder ) or '?'
		local folderPath = safeCall( folder.getPath, folder )
		if not isPluginPrivate( folderName, folderPath ) then
			local entry = { name = folderName, path = folderPath, presets = {} }
			for _, preset in ipairs( safeCall( folder.getDevelopPresets, folder ) or {} ) do
				local uuid = safeCall( preset.getUuid, preset )
				if uuid then
					entry.presets[ #entry.presets + 1 ] = {
						uuid = uuid,
						name = safeCall( preset.getName, preset ) or uuid,
						path = safeCall( preset.getFile, preset ),
						folder = folderName,
					}
				end
			end
			if #entry.presets > 0 then
				result[ #result + 1 ] = entry
			end
		end
	end
	return result
end

--- Index { [uuid] = preset } for a folder tree.
function PresetLibrary.index( tree )
	local byUuid = {}
	for _, folder in ipairs( tree ) do
		for _, preset in ipairs( folder.presets ) do
			byUuid[ preset.uuid ] = preset
		end
	end
	return byUuid
end

--- Fills amountSupported / amountReason and aiMasks / adaptive (cached on the
-- preset record).
function PresetLibrary.detectAmount( preset )
	if preset.amountSupported == nil then
		preset.amountSupported, preset.amountReason =
			PresetStrength.detect( preset.path, LrFileUtils.readFile, PresetLibrary.protectedCall )
	end
	PresetLibrary.analyzeFile( preset )
	return preset.amountSupported, preset.amountReason
end

--- Fills aiMasks / adaptive and groups / partial / groupsText from the preset
-- file, read once (cached on the preset record). Unreadable file: not adaptive,
-- not flagged partial.
function PresetLibrary.analyzeFile( preset )
	if preset.adaptive ~= nil then return end
	local ok, text = false, nil
	if type( preset.path ) == 'string' and preset.path ~= '' then
		ok, text = PresetLibrary.protectedCall( LrFileUtils.readFile, preset.path )
	end
	if not ok or type( text ) ~= 'string' then text = nil end
	preset.aiMasks = text and PresetStrength.countAIEdits( text ) or 0   -- AI masks + Lens Blur
	preset.adaptive = preset.aiMasks > 0
	local groups, partial = PresetGroups.analyze( text )
	preset.groups = groups or {}
	preset.partial = partial == true
	preset.groupsText = PresetGroups.describe( groups, partial )
end

--- Property key of the checkbox bound to a preset.
function PresetLibrary.checkboxKey( uuid )
	return 'pm_preset_' .. ( tostring( uuid ):gsub( '[^%w]', '_' ) )
end

return PresetLibrary
