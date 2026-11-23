local T = require 'testlib'
local CF = require 'CorrectionFilter'

-- Enabled categories
T.eq( #CF.enabledCategories( { pm_preserveCorrections = false, pm_keepDenoise = true } ), 0, 'master switch off' )
local cats = CF.enabledCategories( { pm_preserveCorrections = true, pm_keepDenoise = true, pm_keepCrop = true } )
T.eq( #cats, 2, 'two categories' )
T.eq( cats[ 1 ], 'denoise', 'category order (1)' )
T.eq( cats[ 2 ], 'crop', 'category order (2)' )

local base = {
	Exposure2012 = 0.5, Contrast2012 = 10,
	LuminanceSmoothing = 20, ColorNoiseReduction = 25, ColorNoiseReductionDetail = 50,
	AutoLateralCA = 1, DefringePurpleAmount = 2,
	LensProfileEnable = 1, LensManualDistortionAmount = 3, VignetteAmount = -5,
	UprightVersion = 6, PerspectiveVertical = 4,
	CropAngle = 1.5, CropTop = 0.1, CropLeft = 0.05, HasCrop = true,
	MaskGroupBasedCorrections = { {} },
}

local kept, keys = CF.pick( base, { 'denoise' } )
T.eq( #keys, 3, 'denoise keys' )
T.eq( kept.LuminanceSmoothing, 20, 'luminance kept' )
T.eq( kept.Exposure2012, nil, 'tone not kept' )

kept, keys = CF.pick( base, { 'geometry' } )
T.eq( #keys, 3, 'geometry keys' )
T.eq( kept.CropAngle, 1.5, 'straightening is geometry' )
T.eq( kept.CropTop, nil, 'crop rectangle is not geometry' )

kept, keys = CF.pick( base, { 'crop' } )
T.eq( #keys, 4, 'crop keys, angle included' )
T.eq( kept.HasCrop, true, 'HasCrop kept' )

kept, keys = CF.pick( base, { 'chromatic_aberration', 'lens', 'ai' } )
T.eq( #keys, 6, 'CA, lens and AI keys' )
T.ok( kept.MaskGroupBasedCorrections ~= nil, 'masks kept with AI' )
T.eq( kept.UprightVersion, nil, 'geometry not kept' )

kept, keys = CF.pick( base, {} )
T.eq( #keys, 0, 'nothing selected' )
kept, keys = CF.pick( nil, { 'crop' } )
T.eq( #keys, 0, 'no base settings' )

return T.report( 'test_correction_filter' )
