local T = require 'testlib'
local VCP = require 'VirtualCopyPlan'

-- Names
T.eq( VCP.WORK_COPY_NAME, 'temp-export', 'work copy name' )
T.eq( VCP.jobLabel( 'JC_Vivid', 50 ), 'JC_Vivid w050', 'job label, 3 digits' )
T.eq( VCP.jobLabel( 'X', nil ), 'X w100', 'job label, default strength' )
T.ok( VCP.isWorkCopy( true, 'temp-export' ), 'leftover work copy detected' )
T.ok( not VCP.isWorkCopy( false, 'temp-export' ), 'master never a work copy' )
T.ok( not VCP.isWorkCopy( true, 'Couleur' ), "user's own copy is not a work copy" )

-- Sources: one per photo, job order, original files mode ignored
local function job( photo, preset, strength )
	return { photo_id = photo, preset_name = preset, strength = strength }
end
local jobs = {
	job( 1, 'A', 100 ), job( 1, 'B', 100 ), job( 1, 'A', 200 ),
	job( 2, 'A', 100 ), job( 2, 'B', 200 ), { photo_id = 3 },
}
local src = VCP.sources( jobs )
T.eq( #src, 2, 'one source per photo, no preset ignored' )
T.eq( src[ 1 ], 1, 'job order (1)' )
T.eq( src[ 2 ], 2, 'job order (2)' )

-- Batches: independent photos in one batch
local selfMaster = function( id ) return id end
local b = VCP.batches( { 1, 2, 3 }, selfMaster )
T.eq( #b, 1, 'independent sources: one batch' )
T.eq( #b[ 1 ], 3, 'three sources in the batch' )
T.eq( b[ 1 ].masters, nil, 'internal field removed' )

-- Original 10, its virtual copies 11 and 13, independent 12
local masters = { [ 10 ] = 10, [ 11 ] = 10, [ 12 ] = 12, [ 13 ] = 10 }
b = VCP.batches( { 10, 11, 12, 13 }, function( id ) return masters[ id ] end )
T.eq( #b, 3, 'shared master split into three batches' )
T.eq( #b[ 1 ], 2, 'first batch: 10 and 12' )
T.eq( b[ 2 ][ 1 ].photoId, 11, 'second batch: first virtual copy source' )
T.eq( b[ 3 ][ 1 ].photoId, 13, 'third batch: second virtual copy source' )

-- Matching
local items = { { photoId = 1, masterId = 1 }, { photoId = 2, masterId = 2 } }
local map, errors = VCP.match( items, { { id = 902, masterId = 2 }, { id = 901, masterId = 1 } } )
T.eq( map[ 1 ], 901, 'copy matched by master (1)' )
T.eq( map[ 2 ], 902, 'copy matched by master (2)' )
T.eq( #errors, 0, 'no error' )
map, errors = VCP.match( items, { { id = 901, masterId = 1 } } )
T.eq( map[ 2 ], nil, 'missing copy not matched' )
T.eq( #errors, 2, 'missing copy and count mismatch reported' )

-- Work copy check before removal
T.eq( #VCP.checkWorkCopies( {
	{ id = 901, isVirtualCopy = true, copyName = 'temp-export' },
	{ id = 902, isVirtualCopy = true, copyName = 'temp-export' },
}, { 1, 2 } ), 0, 'clean work copies' )
local problems = VCP.checkWorkCopies( {
	{ id = 1, isVirtualCopy = false },                        -- source (master)
	{ id = 50, isVirtualCopy = false },                       -- other master
	{ id = 902, isVirtualCopy = true, copyName = 'Renamed' }, -- ours, renamed
}, { 1, 2 } )
T.eq( #problems, 3, 'three problems' )
T.ok( problems[ 1 ]:find( 'Source photo', 1, true ), 'source flagged' )
T.ok( problems[ 2 ]:find( 'Master photo', 1, true ), 'master flagged' )
T.ok( problems[ 3 ]:find( 'Unexpected copy name', 1, true ), 'renamed copy flagged' )

return T.report( 'test_virtual_copy_plan' )
