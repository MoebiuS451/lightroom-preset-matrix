--[[----------------------------------------------------------------------------
CorrectionFilter.lua
Starting point of each preset and the photo settings kept under it.
Pure: no Lightroom import, Lua 5.1.

Three start modes (property pm_startMode):
  neutral   (default) Lightroom defaults for the rendering (profile, Basic,
            Curve, Color Mixer, Color Grading, Detail, Effects, Calibration,
            masks, Lens Blur), with the photo's structure kept: the categories
            below whose checkbox is ticked, plus the Process Version;
  own       the photo's own edit, everything kept; the preset is added on top;
  defaults  Lightroom defaults for everything (Develop > Reset), crop included.

The kept values are read from the source photo, put into the base and
re-applied after each preset (photo:applyDevelopSettings), so that a preset
holding a Transform or a crop cannot change them.

Category names follow Lightroom's "New Develop Preset" dialog. Keys are matched
by Lua patterns on the names Lightroom returns (getDevelopSettings); the
develop settings API is experimental (SDK warning): the lists are hypotheses
checked against the SDK 16.0 reference, and the log lists every key kept.
------------------------------------------------------------------------------]]

local CorrectionFilter = {}

CorrectionFilter.MODES = { neutral = true, own = true, defaults = true }
CorrectionFilter.DEFAULT_MODE = 'neutral'

CorrectionFilter.CATEGORIES = {
	{
		-- Detail: Denoise, Raw Details, Super Resolution (AI enhancements; the
		-- classic Luminance / Color Noise Reduction are rendering, not kept)
		id = 'denoise_ai', prop = 'pm_keepDenoiseAI',
		patterns = { '^Enhance', 'Denoise', 'SuperResolution', 'RawDetail' },
	},
	{
		-- Lens Corrections: chromatic aberration, profile, manual distortion and
		-- manual (lens) vignetting
		id = 'lens', prop = 'pm_keepLens',
		patterns = { '^AutoLateralCA$', '^ChromaticAberration', '^Defringe', '^EnableLensCorrections$',
			'^LensProfile', '^LensManual', '^VignetteAmount$', '^VignetteMidpoint$' },
	},
	{
		-- Transform: Upright Mode, Upright Transforms, Manual Transform
		id = 'transform', prop = 'pm_keepTransform',
		patterns = { '^Upright', '^Perspective', '^EnableTransform$' },
	},
	{
		-- crop rectangle, aspect and straightening angle (not part of a preset)
		id = 'crop', prop = 'pm_keepCrop',
		patterns = { '^Crop', '^HasCrop$' },
	},
	{
		-- Remove: Reflections, People, Blemishes, Dust (spot and generative
		-- remove are stored as retouch areas)
		id = 'remove', prop = 'pm_keepRemove',
		patterns = { '^Retouch', 'Reflection' },
	},
	{
		-- High Dynamic Range: HDR Mode, SDR Settings
		id = 'hdr', prop = 'pm_keepHDR',
		patterns = { '^HDR', '^SDR' },
	},
	{
		-- always kept in neutral and own modes, no checkbox: an old preset must
		-- not take the photo back to an older process version
		id = 'process', always = true,
		patterns = { '^ProcessVersion$' },
	},
}

--- Start mode of a property table (unknown or missing value: neutral).
function CorrectionFilter.startMode( props )
	local mode = props and props.pm_startMode
	if CorrectionFilter.MODES[ mode ] then return mode end
	return CorrectionFilter.DEFAULT_MODE
end

--- True when the work copy starts from Lightroom defaults (neutral, defaults).
function CorrectionFilter.flatBase( props )
	return CorrectionFilter.startMode( props ) ~= 'own'
end

--- Categories kept from the photo for a property table.
-- @return array of category ids, in CATEGORIES order
function CorrectionFilter.enabledCategories( props )
	local mode = CorrectionFilter.startMode( props )
	local result = {}
	if mode == 'defaults' then return result end
	for _, cat in ipairs( CorrectionFilter.CATEGORIES ) do
		if mode == 'own' or cat.always or props[ cat.prop ] ~= false then
			result[ #result + 1 ] = cat.id
		end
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
