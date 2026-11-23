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

-- adaptive presets: AI masks (crs:What="Mask/Image"), as in LrC 16.0 Adaptive presets
T.eq( PS.countAIMasks( '<rdf:li crs:What="Correction"><crs:CorrectionMasks><rdf:li crs:What="Mask/Image" crs:MaskSubType="2"/>' ), 1, 'sky preset: 1 AI mask' )
T.eq( PS.countAIMasks( 'crs:What="Mask/Image" x crs:What="Mask/Image" y <crs:What>Mask/Image</crs:What>' ), 3, 'attribute and element forms' )
T.eq( PS.countAIMasks( '<rdf:li crs:What="Mask/Paint"/><rdf:li crs:What="Mask/Gradient"/>' ), 0, 'brush and gradient masks are not AI' )
T.eq( PS.countAIMasks( '<rdf:Description crs:ConvertToGrayscale="True">' ), 0, 'classic preset' )
T.eq( PS.countAIMasks( nil ), 0, 'nil text' )

-- Lens Blur (Adaptive - Blur Background): AI edit without Mask/Image
T.eq( PS.countAIEdits( '<crs:LensBlur rdf:parseType="Resource"><crs:Active>true</crs:Active>' ), 1, 'lens blur element' )
T.eq( PS.countAIEdits( '<rdf:Description crs:LensBlur="x">' ), 1, 'lens blur attribute' )
T.eq( PS.countAIEdits( 'crs:What="Mask/Image" <crs:LensBlur>' ), 2, 'mask plus lens blur' )
T.eq( PS.countAIEdits( '<crs:LensBlurAmount>' ), 0, 'other key starting with LensBlur' )
T.eq( PS.countAIEdits( '<rdf:Description crs:ConvertToGrayscale="True">' ), 0, 'classic preset' )
-- Adobe Adaptive profile referenced by a preset; the preset's own name (element) is ignored
T.eq( PS.countAIEdits( '<crs:Look crs:Name="Adobe Adaptive Color">' ), 1, 'adaptive profile (look)' )
T.eq( PS.countAIEdits( 'crs:CameraProfile="Adaptive B&amp;W"' ), 1, 'adaptive profile (camera profile)' )
T.eq( PS.countAIEdits( '<crs:Name><rdf:Alt><rdf:li xml:lang="x-default">My Adaptive look</rdf:li>' ), 0, 'preset name with Adaptive' )
T.eq( PS.countAIEdits( '<crs:Look crs:Name="Adobe Color">' ), 0, 'classic profile' )

return T.report( 'test_strength_validation' )
