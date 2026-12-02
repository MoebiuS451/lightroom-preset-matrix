local T = require 'testlib'
local JP = require 'JobPlanner'

local photos = {
	{ id = 1, path = 'D:\\P\\A.dng', basename = 'A', extension = 'dng', width = 6000, height = 4000 },
	{ id = 2, path = 'D:\\P\\B.dng', basename = 'B', extension = 'dng', width = 6000, height = 4000 },
}
local presets = {
	{ uuid = 'u1', name = 'JC_Natural', amountSupported = true },
	{ uuid = 'u2', name = 'JC_Vivid', amountSupported = true },
	{ uuid = 'u3', name = 'JC_Rembrandt', amountSupported = true },
}

-- Spec example: 2 photos x 3 presets x 2 strengths, JPEG 1920
local plan = JP.plan { photos = photos, presets = presets, strengths = { 200, 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 1920, destination = 'E:\\out' } }
T.eq( #plan.errors, 0, 'no errors' )
T.eq( #plan.jobs, 12, '12 jobs' )
local expected = {
	'A-JC_Natural-w100-1920.jpg', 'A-JC_Vivid-w100-1920.jpg', 'A-JC_Rembrandt-w100-1920.jpg',
	'A-JC_Natural-w200-1920.jpg', 'A-JC_Vivid-w200-1920.jpg', 'A-JC_Rembrandt-w200-1920.jpg',
	'B-JC_Natural-w100-1920.jpg', 'B-JC_Vivid-w100-1920.jpg', 'B-JC_Rembrandt-w100-1920.jpg',
	'B-JC_Natural-w200-1920.jpg', 'B-JC_Vivid-w200-1920.jpg', 'B-JC_Rembrandt-w200-1920.jpg',
}
for i, name in ipairs( expected ) do
	T.eq( plan.jobs[ i ] and plan.jobs[ i ].filename, name, 'order ' .. i )
end
T.eq( plan.jobs[ 1 ].output_path, 'E:\\out\\A-JC_Natural-w100-1920.jpg', 'output path' )
T.eq( plan.jobs[ 4 ].amount, 200, 'amount 200' )

-- Unsupported Amount: one w100 job per photo, no duplicates
presets[ 2 ].amountSupported = false
plan = JP.plan { photos = photos, presets = presets, strengths = { 50, 200 },
	options = { outputFormat = 'DNG', destination = 'E:\\out' } }
T.eq( #plan.jobs, 10, 'unsupported preset -> single w100 per photo' )
T.eq( plan.jobs[ 2 ].filename, 'A-JC_Vivid-w100.dng', 'w100 for unsupported' )
T.eq( plan.jobs[ 2 ].amount, nil, 'no amount for unsupported' )
T.eq( #plan.warnings, 1, 'one unsupported warning' )
presets[ 2 ].amountSupported = true

-- Reference render: one per photo, first, only with an adaptive preset selected
local adaptivePresets = { { uuid = 'u9', name = 'Blue Drama', amountSupported = true, adaptive = true }, presets[ 1 ] }
plan = JP.plan { photos = photos, presets = adaptivePresets, strengths = { 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'native', destination = 'E:\\out', reference = true } }
T.eq( #plan.jobs, 6, 'reference: one extra job per photo' )
T.eq( plan.jobs[ 1 ].filename, 'A-Adaptive-0-Origin-native.jpg', 'reference first' )
T.eq( plan.jobs[ 1 ].reference, true, 'reference flag' )
T.eq( plan.jobs[ 1 ].preset_uuid, nil, 'reference has no preset' )
T.eq( plan.jobs[ 4 ].filename, 'B-Adaptive-0-Origin-native.jpg', 'reference of photo B' )
plan = JP.plan { photos = photos, presets = presets, strengths = { 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'native', destination = 'E:\\out', reference = true } }
T.eq( #plan.jobs, 6, 'no adaptive preset: no reference' )
plan = JP.plan { photos = photos, presets = adaptivePresets, strengths = { 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'native', destination = 'E:\\out', reference = false } }
T.eq( #plan.jobs, 4, 'reference off' )

-- No upscaling: small source rendered at native, -native suffix
local small = { { id = 3, path = 'C.dng', basename = 'C', extension = 'dng', width = 3000, height = 2000 } }
plan = JP.plan { photos = small, presets = { presets[ 1 ] }, strengths = { 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 3840, destination = 'E:\\out' } }
T.eq( plan.jobs[ 1 ].filename, 'C-JC_Natural-w100-native.jpg', 'no upscale name' )
T.eq( plan.jobs[ 1 ].long_edge_actual, 3000, 'actual long edge' )
plan = JP.plan { photos = small, presets = { presets[ 1 ] }, strengths = { 100 },
	options = { outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 3840, allowUpscaling = true, destination = 'E:\\out' } }
T.eq( plan.jobs[ 1 ].filename, 'C-JC_Natural-w100-3840.jpg', 'upscale allowed name' )

-- Original, no edits
plan = JP.plan { photos = photos, presets = {}, strengths = {},
	options = { outputFormat = 'DNG', exportOriginal = true, destination = 'E:\\out' } }
T.eq( #plan.jobs, 2, 'original: one per photo' )
T.eq( plan.jobs[ 1 ].filename, 'A-original.dng', 'original name' )

-- Rejections
plan = JP.plan { photos = {}, presets = presets, strengths = { 100 }, options = { outputFormat = 'JPEG', sizingMode = 'native', destination = 'E:\\out' } }
T.ok( #plan.errors > 0, 'no photo rejected' )
plan = JP.plan { photos = photos, presets = presets, strengths = { 75 }, options = { outputFormat = 'JPEG', sizingMode = 'native', destination = 'E:\\out' } }
T.ok( #plan.errors > 0, 'invalid strength rejected' )
plan = JP.plan { photos = photos, presets = presets, strengths = { 100 }, options = { outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 1000, destination = 'E:\\out' } }
T.ok( #plan.errors > 0, 'invalid long edge rejected' )
local dupPhotos = { photos[ 1 ], { id = 9, path = 'F:\\other\\A.dng', basename = 'A', extension = 'dng', width = 6000, height = 4000 } }
plan = JP.plan { photos = dupPhotos, presets = { presets[ 1 ] }, strengths = { 100 }, options = { outputFormat = 'DNG', destination = 'E:\\out' } }
T.ok( #plan.errors > 0, 'duplicate output name rejected' )

return T.report( 'test_job_planner' )
