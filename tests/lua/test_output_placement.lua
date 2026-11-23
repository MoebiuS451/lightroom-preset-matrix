local T = require 'testlib'
local OP = require 'OutputPlacement'

local function existsIn( set )
	return function( path ) return set[ path ] == true end
end

local stem, ext = OP.splitExtension( 'C:\\out\\a.b-P-w100-1920.jpg' )
T.eq( stem, 'C:\\out\\a.b-P-w100-1920', 'stem keeps inner dots' )
T.eq( ext, '.jpg', 'extension' )
stem, ext = OP.splitExtension( 'C:\\out.d\\noext' )
T.eq( stem, 'C:\\out.d\\noext', 'no extension, dot in folder ignored' )
T.eq( ext, '', 'empty extension' )

local p = 'C:\\out\\A-P-w100.jpg'
local action, final = OP.resolve( p, 'skip', existsIn {} )
T.eq( action, 'write', 'free path written' )
T.eq( final, p, 'same path' )

action = OP.resolve( p, 'skip', existsIn { [ p ] = true } )
T.eq( action, 'skip', 'existing skipped' )
action = OP.resolve( p, 'overwrite', existsIn { [ p ] = true } )
T.eq( action, 'replace', 'existing replaced' )

action, final = OP.resolve( p, 'suffix', existsIn { [ p ] = true, [ 'C:\\out\\A-P-w100-2.jpg' ] = true } )
T.eq( action, 'write', 'suffix writes' )
T.eq( final, 'C:\\out\\A-P-w100-3.jpg', 'first free suffix' )

action, final = OP.resolve( p, 'ask', existsIn { [ p ] = true } )
T.eq( action, nil, 'ask never reaches resolve' )
T.ok( final:find( 'invalid', 1, true ), 'error message' )

return T.report( 'test_output_placement' )
