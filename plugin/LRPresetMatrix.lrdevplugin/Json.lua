--[[----------------------------------------------------------------------------
Json.lua
Minimal JSON encoder for manifests and JSONL reports. Pure Lua 5.1.
Arrays are tables with consecutive integer keys from 1; other tables are
objects with keys sorted for deterministic output.
------------------------------------------------------------------------------]]

local Json = {}

local ESCAPES = {
	[ '"' ] = '\\"', [ '\\' ] = '\\\\', [ '\b' ] = '\\b', [ '\f' ] = '\\f',
	[ '\n' ] = '\\n', [ '\r' ] = '\\r', [ '\t' ] = '\\t',
}

local function escapeString( s )
	return '"' .. s:gsub( '[%c"\\]', function( c )
		return ESCAPES[ c ] or string.format( '\\u%04x', c:byte() )
	end ) .. '"'
end

local function isArray( t )
	local n = 0
	for _ in pairs( t ) do n = n + 1 end
	for i = 1, n do
		if t[ i ] == nil then return false end
	end
	return true, n
end

local encodeValue

local function encodeTable( t, indent, level )
	local array, n = isArray( t )
	local nl, pad, padIn = '', '', ''
	if indent then
		nl = '\n'
		pad = string.rep( indent, level )
		padIn = string.rep( indent, level + 1 )
	end
	local parts = {}
	if array then
		if n == 0 then return '[]' end
		for i = 1, n do
			parts[ i ] = padIn .. encodeValue( t[ i ], indent, level + 1 )
		end
		return '[' .. nl .. table.concat( parts, ',' .. nl ) .. nl .. pad .. ']'
	end
	local keys = {}
	for k in pairs( t ) do keys[ #keys + 1 ] = tostring( k ) end
	table.sort( keys )
	local sep = indent and ': ' or ':'
	for i, k in ipairs( keys ) do
		local v = t[ k ]
		if v == nil then v = t[ tonumber( k ) ] end
		parts[ i ] = padIn .. escapeString( k ) .. sep .. encodeValue( v, indent, level + 1 )
	end
	return '{' .. nl .. table.concat( parts, ',' .. nl ) .. nl .. pad .. '}'
end

encodeValue = function( v, indent, level )
	local t = type( v )
	if t == 'nil' then
		return 'null'
	elseif t == 'boolean' then
		return v and 'true' or 'false'
	elseif t == 'number' then
		if v ~= v or v == math.huge or v == -math.huge then return 'null' end
		if v % 1 == 0 and math.abs( v ) < 1e15 then
			return string.format( '%d', v )
		end
		return string.format( '%.14g', v )
	elseif t == 'string' then
		return escapeString( v )
	elseif t == 'table' then
		return encodeTable( v, indent, level )
	end
	return escapeString( tostring( v ) )
end

--- Encodes a value. @param pretty boolean, two-space indentation when true
function Json.encode( value, pretty )
	return encodeValue( value, pretty and '  ' or nil, 0 )
end

return Json
