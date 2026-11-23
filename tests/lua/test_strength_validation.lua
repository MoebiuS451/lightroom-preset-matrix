local T = require 'testlib'
local PS = require 'PresetStrength'

T.eq( PS.parseSupportsAmount( '<rdf:Description crs:SupportsAmount="True" crs:SupportsAmount2="True">' ), true, 'attribute true' )
T.eq( PS.parseSupportsAmount( '<rdf:Description crs:SupportsAmount="False">' ), false, 'attribute false' )
T.eq( PS.parseSupportsAmount( '<crs:SupportsAmount2>True</crs:SupportsAmount2>' ), true, 'element form' )
T.eq( PS.parseSupportsAmount( '<rdf:Description crs:Exposure2012="+0.50">' ), nil, 'no marker' )
T.eq( PS.parseSupportsAmount( nil ), nil, 'nil text' )

T.eq( PS.toAmount( 150 ), 150, 'amount 150' )
T.eq( PS.toAmount( 75 ), nil, 'amount 75 rejected' )

local ok, reason = PS.detect( 'x.xmp', function() return 'crs:SupportsAmount2="True"' end )
T.eq( ok, true, 'detect true' )
ok, reason = PS.detect( 'x.xmp', function() error( 'locked' ) end )
T.eq( ok, false, 'detect unreadable' )
T.ok( reason:find( 'unreadable', 1, true ), 'unreadable reason' )
local used = false
ok = PS.detect( 'x.xmp', function() return 'crs:SupportsAmount="True"' end,
	function( fn, ... ) used = true return pcall( fn, ... ) end )
T.eq( ok, true, 'detect with injected protected call' )
T.eq( used, true, 'injected protected call used' )
ok = PS.detect( nil, function() return '' end )
T.eq( ok, false, 'detect no path' )

return T.report( 'test_strength_validation' )
