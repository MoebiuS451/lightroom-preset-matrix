local T = require 'testlib'
local FB = require 'FilenameBuilder'

-- Spec examples
T.eq( FB.build { basename = 'A', presetName = 'JC_Natural', strength = 100, outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 1920 }, 'A-JC_Natural-w100-1920.jpg', 'jpeg long edge' )
T.eq( FB.build { basename = 'A', presetName = 'JC_Vivid', strength = 200, outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 3840 }, 'A-JC_Vivid-w200-3840.jpg', 'jpeg 3840' )
T.eq( FB.build { basename = 'A', presetName = 'JC_Natural', strength = 100, outputFormat = 'JPEG', sizingMode = 'native' }, 'A-JC_Natural-w100-native.jpg', 'jpeg native' )
T.eq( FB.build { basename = 'A', presetName = 'JC_Vivid', strength = 200, outputFormat = 'DNG' }, 'A-JC_Vivid-w200.dng', 'dng' )
T.eq( FB.build { basename = 'A', presetName = 'P', strength = 100, outputFormat = 'JPEG', sizingMode = 'longEdge', longEdge = 3840, renderedAtNative = true }, 'A-P-w100-native.jpg', 'no upscaling -> native' )
T.eq( FB.build { basename = 'A', outputFormat = 'ORIGINAL', sourceExtension = 'DNG' }, 'A-original.dng', 'original' )

-- Strength formatting
T.eq( FB.formatStrength( 50 ), 'w050', 'w050' )
T.eq( FB.formatStrength( 200 ), 'w200', 'w200' )
T.eq( FB.formatStrength( 12.5 ), nil, 'fractional strength rejected' )

-- Sanitization
T.eq( FB.sanitize( 'B&W: Hard/Soft?' ), 'B&W_ Hard_Soft_', 'illegal chars' )
T.eq( FB.sanitize( 'My Preset' ), 'My Preset', 'spaces kept by default' )
T.eq( FB.sanitize( 'My Preset', true ), 'My_Preset', 'spaces replaced' )
T.eq( FB.sanitize( 'name. ' ), 'name', 'trailing dot and space' )
T.eq( FB.sanitize( 'CON' ), '_CON', 'reserved name' )
T.eq( FB.sanitize( '...' ), nil, 'empty after sanitization' )

-- splitLeaf
local stem, ext = FB.splitLeaf( 'D:\\Photos\\2026\\A.dng' )
T.eq( stem, 'A', 'leaf stem' )
T.eq( ext, 'dng', 'leaf ext' )
stem, ext = FB.splitLeaf( 'C:/x/my.photo.DNG' )
T.eq( stem, 'my.photo', 'dotted stem' )
T.eq( ext, 'DNG', 'ext case kept' )

return T.report( 'test_filename_builder' )
