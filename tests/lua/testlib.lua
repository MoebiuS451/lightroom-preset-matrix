-- Minimal test helper, Lua 5.1. Run from the repository root:
--   lua tests/lua/run_all.lua
local T = { passed = 0, failed = 0 }

function T.eq( actual, expected, label )
	if actual == expected then
		T.passed = T.passed + 1
	else
		T.failed = T.failed + 1
		print( string.format( 'FAIL %s: expected %s, got %s', label, tostring( expected ), tostring( actual ) ) )
	end
end

function T.ok( value, label ) T.eq( not not value, true, label ) end

function T.report( name )
	print( string.format( '%s: %d passed, %d failed', name, T.passed, T.failed ) )
	return T.failed == 0
end

return T
