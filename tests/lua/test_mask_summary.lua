local T = require 'testlib'
local M = require 'MaskSummary'

local s, c, m, d = M.summarize( nil )
T.eq( s, 'no MaskGroupBasedCorrections', 'nil settings' )
T.eq( c + m + d, 0, 'nil settings counts' )

s, c, m, d = M.summarize( { MaskGroupBasedCorrections = {} } )
T.eq( c, 0, 'empty list: no correction' )
T.eq( s, 'corrections=0 masks=0 with digest=0 ', 'empty list summary' )

local settings = { MaskGroupBasedCorrections = {
	{ CorrectionMasks = { { What = 'Mask/Image', MaskSubType = 2 } } },
	{ CorrectionMasks = { { What = 'Mask/Image', MaskSubType = 1, MaskDigest = 'ABC' }, { What = 'Mask/Brush' } } },
} }
s, c, m, d = M.summarize( settings )
T.eq( c, 2, 'two corrections' )
T.eq( m, 3, 'three masks' )
T.eq( d, 1, 'one mask with digest' )
T.eq( s, 'corrections=2 masks=3 with digest=1 c1[Mask/Image/2 no-digest] c2[Mask/Image/1 digest:MaskDigest, Mask/Brush/- no-digest]', 'summary text' )

s, c, m, d = M.summarize( { MaskGroupBasedCorrections = { { CorrectionMasks = { { What = 'Mask/Image', MaskDigest = '' } } } } } )
T.eq( d, 0, 'empty digest does not count' )

s, c, m = M.summarize( { MaskGroupBasedCorrections = { { Other = 1 }, 'junk' } } )
T.eq( c, 2, 'corrections without masks still counted' )
T.eq( m, 0, 'no masks in malformed corrections' )

T.eq( table.concat( M.firstMaskKeys( settings ), ',' ), 'MaskSubType,What', 'first mask keys sorted' )
T.eq( #M.firstMaskKeys( {} ), 0, 'no keys without masks' )

return T.report( 'test_mask_summary' )
