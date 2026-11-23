--[[----------------------------------------------------------------------------
PresetStrength.lua
Detects whether a Develop preset supports Lightroom's native Amount control.

The SDK (16.0) exposes no method for this on LrDevelopPreset. Detection reads,
read-only, the preset file returned by preset:getFile() and looks for the
crs:SupportsAmount / crs:SupportsAmount2 attribute written by Lightroom in
.xmp presets. Missing or false means "not supported": only w100 is exported.

parseSupportsAmount() is pure; detect() touches the file system through the
injected reader so that it stays testable.
------------------------------------------------------------------------------]]

local PresetStrength = {}

PresetStrength.ALLOWED = { 50, 100, 150, 200 }
PresetStrength.DEFAULT = 100

local function isTrue( value )
	return type( value ) == 'string' and value:lower():match( '^%s*true%s*$' ) ~= nil
end

--- Parses preset file text.
-- @return true, false, or nil when no SupportsAmount marker is present
function PresetStrength.parseSupportsAmount( text )
	if type( text ) ~= 'string' then return nil end
	local found = false
	local supported = false
	local patterns = {
		'crs:SupportsAmount2?%s*=%s*"([^"]*)"',   -- XMP attribute form
		'<crs:SupportsAmount2?>%s*([^<]*)<',       -- XMP element form
		'SupportsAmount2?%s*=%s*([%a]+)',          -- legacy .lrtemplate Lua table
	}
	for _, pattern in ipairs( patterns ) do
		for value in text:gmatch( pattern ) do
			found = true
			if isTrue( value ) then supported = true end
		end
	end
	if not found then return nil end
	return supported
end

--- Maps a user strength to the native Amount value (identity, spec "Preset strength").
function PresetStrength.toAmount( strength )
	for _, allowed in ipairs( PresetStrength.ALLOWED ) do
		if strength == allowed then return allowed end
	end
	return nil, 'unsupported strength: ' .. tostring( strength )
end

--- Detects Amount support for a preset file.
-- @param path preset file path (preset:getFile())
-- @param readFile function(path) -> text; LrFileUtils.readFile in Lightroom
-- @param protectedCall optional pcall replacement (LrTasks.pcall inside a task)
-- @return supported (boolean), reason (string)
function PresetStrength.detect( path, readFile, protectedCall )
	if type( path ) ~= 'string' or path == '' then
		return false, 'preset file path unavailable'
	end
	local ok, text = ( protectedCall or pcall )( readFile, path )
	if not ok or type( text ) ~= 'string' then
		return false, 'preset file unreadable: ' .. tostring( text )
	end
	local supported = PresetStrength.parseSupportsAmount( text )
	if supported == nil then
		return false, 'no SupportsAmount marker in preset file'
	elseif supported == false then
		return false, 'preset declares SupportsAmount = false'
	end
	return true, 'preset declares SupportsAmount = true'
end

return PresetStrength
