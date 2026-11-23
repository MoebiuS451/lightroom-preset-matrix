local T = require 'testlib'
local Json = require 'Json'

T.eq( Json.encode( { b = 1, a = 'x"y' } ), '{"a":"x\\"y","b":1}', 'object sorted, escaped' )
T.eq( Json.encode( { 1, 2, 3 } ), '[1,2,3]', 'array' )
T.eq( Json.encode( {} ), '[]', 'empty table as array' )
T.eq( Json.encode( { path = 'C:\\x' } ), '{"path":"C:\\\\x"}', 'backslash' )
T.eq( Json.encode( 0.5 ), '0.5', 'float' )

return T.report( 'test_json' )
