local T = require 'testlib'
local CF = require 'CorrectionFilter'

local function join( t ) return table.concat( t, ',' ) end

-- Start modes
T.eq( CF.startMode( {} ), 'neutral', 'default mode' )
T.eq( CF.startMode( { pm_startMode = 'bogus' } ), 'neutral', 'unknown mode' )
T.eq( CF.startMode( { pm_startMode = 'own' } ), 'own', 'own mode' )
T.eq( CF.flatBase( {} ), true, 'neutral starts flat' )
T.eq( CF.flatBase( { pm_startMode = 'defaults' } ), true, 'defaults start flat' )
T.eq( CF.flatBase( { pm_startMode = 'own' } ), false, 'own edit is not flat' )

-- Kept categories
T.eq( join( CF.enabledCategories( {} ) ), 'denoise_ai,lens,transform,crop,remove,hdr,process', 'neutral: all ticked by default' )
T.eq( join( CF.enabledCategories( { pm_keepCrop = false, pm_keepHDR = false } ) ), 'denoise_ai,lens,transform,remove,process', 'neutral: unticked left out' )
T.eq( join( CF.enabledCategories( { pm_startMode = 'own', pm_keepCrop = false } ) ), 'denoise_ai,lens,transform,crop,remove,hdr,process', 'own: everything kept' )
T.eq( #CF.enabledCategories( { pm_startMode = 'defaults' } ), 0, 'defaults: nothing kept' )

local base = {
	Exposure2012 = 0.5, Contrast2012 = 10, ProcessVersion = '15.4',
	LuminanceSmoothing = 20, ColorNoiseReduction = 25,
	EnhanceDenoiseAlreadyApplied = true, EnhanceDenoiseLumAmount = 50,
	AutoLateralCA = 1, DefringePurpleAmount = 2,
	LensProfileEnable = 1, LensManualDistortionAmount = 3, VignetteAmount = -5, VignetteMidpoint = 50,
	PostCropVignetteAmount = -20,
	UprightVersion = 6, PerspectiveVertical = 4,
	CropAngle = 1.5, CropTop = 0.1, CropLeft = 0.05, HasCrop = true,
	RetouchAreas = { {} }, RetouchInfo = 'x',
	HDREditMode = 1, SDRBrightness = 10,
	MaskGroupBasedCorrections = { {} },
}

local kept, keys = CF.pick( base, { 'denoise_ai' } )
T.eq( #keys, 2, 'AI denoise keys' )
T.eq( kept.LuminanceSmoothing, nil, 'classic noise reduction is rendering' )

kept, keys = CF.pick( base, { 'lens' } )
T.eq( #keys, 6, 'lens keys' )
T.eq( kept.VignetteAmount, -5, 'manual (lens) vignetting kept' )
T.eq( kept.PostCropVignetteAmount, nil, 'post-crop vignetting is an effect' )

kept, keys = CF.pick( base, { 'transform' } )
T.eq( #keys, 2, 'transform keys' )
T.eq( kept.CropAngle, nil, 'straightening goes with the crop' )

kept, keys = CF.pick( base, { 'crop' } )
T.eq( #keys, 4, 'crop keys, angle included' )

kept, keys = CF.pick( base, { 'remove' } )
T.eq( #keys, 2, 'retouch keys' )

kept, keys = CF.pick( base, { 'hdr' } )
T.eq( #keys, 2, 'HDR and SDR keys' )

kept, keys = CF.pick( base, { 'process' } )
T.eq( join( keys ), 'ProcessVersion', 'process version' )

kept, keys = CF.pick( base, CF.enabledCategories( { pm_startMode = 'own' } ) )
T.eq( kept.MaskGroupBasedCorrections, nil, 'masks never re-applied over the preset' )
T.eq( kept.Exposure2012, nil, 'tone never re-applied over the preset' )

kept, keys = CF.pick( base, {} )
T.eq( #keys, 0, 'nothing selected' )
kept, keys = CF.pick( nil, { 'crop' } )
T.eq( #keys, 0, 'no base settings' )

return T.report( 'test_correction_filter' )
