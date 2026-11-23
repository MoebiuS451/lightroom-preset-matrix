--[[----------------------------------------------------------------------------
CorrectionFilter.lua
Selects, in a develop settings table (photo:getDevelopSettings), the values of
the technical corrections the user wants to keep when a preset is applied.
Pure: no Lightroom import, Lua 5.1.

The work copy starts from the source settings (snapshot "PM base"); the
preset then overwrites whatever it contains. Re-applying the selected base
values after the preset (photo:applyDevelopSettings) keeps those corrections.

Keys are matched by Lua patterns on the names Lightroom actually returns, so
keys added by later versions of Camera Raw are caught when they follow the
same naming. The develop settings API is experimental (SDK warning): the key
lists below are hypotheses checked against the SDK 16.0 reference and must be
confirmed on real photos (the log lists every key kept).
------------------------------------------------------------------------------]]

local CorrectionFilter = {}

CorrectionFilter.CATEGORIES = {
	{
		id = 'denoise', prop = 'pm_keepDenoise',
		patterns = { '^LuminanceSmoothing$', '^LuminanceNoiseReduction', '^ColorNoiseReduction', 'Denoise' },
	},
	{
		id = 'chromatic_aberration', prop = 'pm_keepChromaticAberration',
		patterns = { '^AutoLateralCA$', '^ChromaticAberration', '^Defringe' },
	},
	{
		id = 'ai', prop = 'pm_keepAI',
		patterns = { '^MaskGroupBasedCorrections$', '^LensBlur' },
	},
	{
		id = 'lens', prop = 'pm_keepLens',
		patterns = { '^EnableLensCorrections$', '^LensProfile', '^LensManual', '^VignetteAmount$', '^VignetteMidpoint$' },
	},
	{
		id = 'geometry', prop = 'pm_keepGeometry',
		patterns = { '^Upright', '^Perspective', '^EnableTransform$', '^CropAngle$' },
	},
	{
		-- the crop rectangle is expressed relative to the straightening angle:
		-- keeping the crop keeps CropAngle too
		id = 'crop', prop = 'pm_keepCrop',
		patterns = { '^Crop', '^HasCrop$' },
	},
}

--- Categories enabled in a property table.
-- @return array of category ids (empty when preservation is off)
function CorrectionFilter.enabledCategories( props )
	local result = {}
	if not props.pm_preserveCorrections then return result end
	for _, cat in ipairs( CorrectionFilter.CATEGORIES ) do
		if props[ cat.prop ] then result[ #result + 1 ] = cat.id end
	end
	return result
end

--- Picks the base values to re-apply after the preset.
-- @param base develop settings table of the starting state
-- @param categoryIds array of category ids
-- @return settings table (possibly empty), sorted array of the kept keys
function CorrectionFilter.pick( base, categoryIds )
	local patterns = {}
	for _, id in ipairs( categoryIds or {} ) do
		for _, cat in ipairs( CorrectionFilter.CATEGORIES ) do
			if cat.id == id then
				for _, p in ipairs( cat.patterns ) do patterns[ #patterns + 1 ] = p end
			end
		end
	end
	local kept, keys = {}, {}
	if #patterns == 0 or type( base ) ~= 'table' then return kept, keys end
	for key, value in pairs( base ) do
		if type( key ) == 'string' then
			for _, p in ipairs( patterns ) do
				if key:find( p ) then
					kept[ key ] = value
					keys[ #keys + 1 ] = key
					break
				end
			end
		end
	end
	table.sort( keys )
	return kept, keys
end

return CorrectionFilter
