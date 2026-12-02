local T = require 'testlib'
local PG = require 'PresetGroups'

local function join( t ) return table.concat( t or {}, ',' ) end

local full = [[<rdf:Description crs:ProcessVersion="15.4" crs:WhiteBalance="As Shot" crs:Exposure2012="+0.30"
 crs:Contrast2012="+10" crs:SaturationAdjustmentRed="-5" crs:GrainAmount="20" crs:ConvertToGrayscale="False">
 <crs:Look crs:Name="Adobe Color"/>]]
local labels, partial = PG.analyze( full )
T.eq( join( labels ), 'Treatment & Profile,Basic,Color Mixer,Effects', 'full preset groups' )
T.eq( partial, false, 'full preset is not partial' )

local sky = [[<rdf:Description crs:ProcessVersion="15.4" crs:SupportsAmount2="True">
 <crs:MaskGroupBasedCorrections><rdf:Seq><rdf:li crs:What="Correction" crs:LocalExposure2012="0.2"
 crs:LocalSaturation="0.1"><crs:CorrectionMasks><rdf:li crs:What="Mask/Image" crs:MaskSubType="2"/>]]
labels, partial = PG.analyze( sky )
T.eq( join( labels ), 'Masking', 'adaptive sky: masking only' )
T.eq( partial, true, 'local settings do not count as Basic' )

labels, partial = PG.analyze( '<x crs:PostCropVignetteAmount="-20" crs:ColorGradeMidtoneHue="30"/>' )
T.eq( join( labels ), 'Color Grading,Effects', 'grading and effects' )
T.eq( partial, true, 'effects-only preset is partial' )

labels, partial = PG.analyze( '<x crs:AutoTone="True"/>' )
T.eq( partial, false, 'Auto Settings is not partial' )

labels, partial = PG.analyze( '<x crs:SaturationAdjustmentRed="5"/>' )
T.eq( join( labels ), 'Color Mixer', 'mixer key is not Basic Saturation' )
T.eq( partial, true, 'mixer only is partial' )

labels, partial = PG.analyze( '<crs:Saturation>10</crs:Saturation>' )
T.eq( partial, false, 'element form counts' )

labels, partial = PG.analyze( nil )
T.eq( labels, nil, 'no text' )
T.eq( PG.describe( nil, nil ), '', 'no description without text' )
T.eq( PG.describe( { 'Effects' }, true ), 'Partial preset. Sets: Effects. The rest comes from the starting point.', 'partial text' )
T.eq( PG.describe( { 'Basic' }, false ), 'Sets: Basic.', 'full text' )

return T.report( 'test_preset_groups' )
