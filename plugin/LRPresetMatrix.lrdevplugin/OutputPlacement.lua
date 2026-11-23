--[[----------------------------------------------------------------------------
OutputPlacement.lua
Final path of a rendered file under the collision policy. Pure: no Lightroom
import, Lua 5.1. The "ask" policy is settled once at preflight (overwrite or
skip for every existing file), so it never reaches resolve().
------------------------------------------------------------------------------]]

local OutputPlacement = {}

OutputPlacement.MAX_SUFFIX = 999

--- Splits "C:\dir\name.ext" into "C:\dir\name" and ".ext" (ext may be '').
function OutputPlacement.splitExtension( path )
	local stem, ext = path:match( '^(.-)(%.[^%.\\/]*)$' )
	if not stem then return path, '' end
	return stem, ext
end

--- Decides where a rendered file goes.
-- @param path planned output path
-- @param policy 'overwrite' | 'skip' | 'suffix'
-- @param exists function( path ) -> boolean
-- @return action ('write' | 'replace' | 'skip'), final path, or nil + error
function OutputPlacement.resolve( path, policy, exists )
	if not exists( path ) then
		return 'write', path
	end
	if policy == 'overwrite' then
		return 'replace', path
	elseif policy == 'skip' then
		return 'skip', path
	elseif policy == 'suffix' then
		local stem, ext = OutputPlacement.splitExtension( path )
		for n = 2, OutputPlacement.MAX_SUFFIX do
			local candidate = string.format( '%s-%d%s', stem, n, ext )
			if not exists( candidate ) then
				return 'write', candidate
			end
		end
		return nil, 'no free suffix up to ' .. OutputPlacement.MAX_SUFFIX .. ' for ' .. path
	end
	return nil, 'invalid collision policy: ' .. tostring( policy )
end

return OutputPlacement
