local T = require 'testlib'
local PF = require 'PresetFilter'

local tree = {
	{ name = 'JC Looks', presets = {
		{ uuid = '1', name = 'JC_Natural', folder = 'JC Looks' },
		{ uuid = '2', name = 'JC_Vivid', folder = 'JC Looks' },
	} },
	{ name = 'Adaptive: Portrait', presets = {
		{ uuid = '3', name = 'Brighten Face', folder = 'Adaptive: Portrait' },
		{ uuid = '4', name = 'Vivid Skin (50%)', folder = 'Adaptive: Portrait' },
	} },
}

T.eq( #PF.matches( tree, '' ), 0, 'empty query' )
T.eq( #PF.matches( tree, '   ' ), 0, 'blank query' )
T.eq( #PF.matches( tree, 'jc_' ), 2, 'prefix, case-insensitive' )
T.eq( #PF.matches( tree, 'vivid' ), 2, 'substring across folders' )
T.eq( PF.matches( tree, 'vivid' )[ 2 ].uuid, '4', 'tree order kept' )
T.eq( #PF.matches( tree, 'adaptive' ), 2, 'folder name matches its presets' )
T.eq( #PF.matches( tree, '(50%)' ), 1, 'pattern characters taken literally' )
T.eq( #PF.matches( tree, 'zzz' ), 0, 'no match' )
T.eq( PF.normalize( '  Jc_ ' ), 'jc_', 'normalize' )

return T.report( 'test_preset_filter' )
