--[[----------------------------------------------------------------------------
MaskSummary.lua
One-line summary of the masks in a develop settings table
(photo:getDevelopSettings), to see in the log whether an AI update filled the
adaptive masks of a preset. Pure: no Lightroom import, Lua 5.1.

The structure of MaskGroupBasedCorrections is not documented by the SDK: the
summary reads it defensively (corrections, then their CorrectionMasks), and
reports the mask type (What, MaskSubType) and every key whose name contains
"Digest" (assumed to be set once Lightroom has computed the mask).
------------------------------------------------------------------------------]]

local MaskSummary = {}

local function sortedKeys( t )
	local keys = {}
	for k in pairs( t ) do keys[ #keys + 1 ] = tostring( k ) end
	table.sort( keys )
	return keys
end

local function field( t, name )
	local v = t[ name ]
	if v == nil then return nil end
	return tostring( v )
end

--- Summarises the masks of a develop settings table.
-- @param settings table returned by getDevelopSettings (or nil)
-- @return summary string, number of corrections, number of masks, number of masks with a digest
function MaskSummary.summarize( settings )
	local groups = type( settings ) == 'table' and settings.MaskGroupBasedCorrections or nil
	if type( groups ) ~= 'table' then
		return 'no MaskGroupBasedCorrections', 0, 0, 0
	end
	local nCorr, nMasks, nDigest = 0, 0, 0
	local parts = {}
	for _, corr in ipairs( groups ) do
		nCorr = nCorr + 1
		local masks = type( corr ) == 'table' and corr.CorrectionMasks or nil
		local items = {}
		if type( masks ) == 'table' then
			for _, mask in ipairs( masks ) do
				if type( mask ) == 'table' then
					nMasks = nMasks + 1
					local digests = {}
					for _, k in ipairs( sortedKeys( mask ) ) do
						if k:find( 'Digest' ) and mask[ k ] ~= nil and mask[ k ] ~= '' then
							digests[ #digests + 1 ] = k
						end
					end
					if #digests > 0 then nDigest = nDigest + 1 end
					items[ #items + 1 ] = string.format( '%s/%s%s',
						field( mask, 'What' ) or '?',
						field( mask, 'MaskSubType' ) or '-',
						#digests > 0 and ( ' digest:' .. table.concat( digests, '+' ) ) or ' no-digest' )
				end
			end
		end
		parts[ #parts + 1 ] = string.format( 'c%d[%s]', nCorr, table.concat( items, ', ' ) )
	end
	return string.format( 'corrections=%d masks=%d with digest=%d %s',
		nCorr, nMasks, nDigest, table.concat( parts, ' ' ) ), nCorr, nMasks, nDigest
end

--- Keys of the first mask found, for the one-off structure dump.
-- @return sorted array of key names (empty when there is no mask)
function MaskSummary.firstMaskKeys( settings )
	local groups = type( settings ) == 'table' and settings.MaskGroupBasedCorrections or nil
	if type( groups ) ~= 'table' then return {} end
	for _, corr in ipairs( groups ) do
		local masks = type( corr ) == 'table' and corr.CorrectionMasks or nil
		if type( masks ) == 'table' and type( masks[ 1 ] ) == 'table' then
			return sortedKeys( masks[ 1 ] )
		end
	end
	return {}
end

return MaskSummary
