--[[----------------------------------------------------------------------------
PresetFilter.lua
Search over the preset tree for the export dialog. Pure: no Lightroom import.
Case-insensitive plain-text match (no Lua patterns) on the preset name or its
folder name; a prefix is simply a match at position 1.
------------------------------------------------------------------------------]]

local PresetFilter = {}

--- Normalizes the user's query: trimmed, lower case. '' means no filter.
function PresetFilter.normalize( text )
	if type( text ) ~= 'string' then return '' end
	return ( text:gsub( '^%s+', '' ):gsub( '%s+$', '' ) ):lower()
end

local function contains( haystack, needle )
	return type( haystack ) == 'string' and haystack:lower():find( needle, 1, true ) ~= nil
end

--- Returns the presets matching the query, in tree order.
-- @param tree array of { name, presets = array of { uuid, name, folder } }
-- @param query raw user text
-- @return array of presets (empty when the query is empty)
function PresetFilter.matches( tree, query )
	local needle = PresetFilter.normalize( query )
	local result = {}
	if needle == '' then return result end
	for _, folder in ipairs( tree or {} ) do
		local folderMatch = contains( folder.name, needle )
		for _, preset in ipairs( folder.presets or {} ) do
			if folderMatch or contains( preset.name, needle ) then
				result[ #result + 1 ] = preset
			end
		end
	end
	return result
end

return PresetFilter
