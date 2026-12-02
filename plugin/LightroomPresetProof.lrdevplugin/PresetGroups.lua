--[[----------------------------------------------------------------------------
PresetGroups.lua
Rendering groups set by a Develop preset, read from its .xmp file, and whether
the preset is "partial". Pure: no Lightroom import, Lua 5.1.

A preset only holds the groups ticked when it was created (Lightroom's "New
Develop Preset" dialog). A preset is partial when it sets no Treatment &
Profile, no Basic and no Auto Settings value: everything it leaves out comes
from the starting point, which matters when presets are added on top of the
photo's own edit. Structure groups (Lens Corrections, Transform, Remove...)
are not looked at: almost no preset sets them.

Keys are matched as XMP attributes (crs:Key="...") or elements (<crs:Key>),
"crs:" directly before the key, so local mask settings (crs:LocalExposure2012)
never count as global ones.
------------------------------------------------------------------------------]]

local PresetGroups = {}

-- Lightroom group names (New Develop Preset dialog). Each pattern follows "crs:".
PresetGroups.GROUPS = {
	{ id = 'auto', label = 'Auto Settings', core = true,
		keys = { 'AutoTone', 'AutoExposure', 'AutoContrast', 'AutoBrightness', 'AutoShadows' } },
	{ id = 'treatment', label = 'Treatment & Profile', core = true,
		keys = { 'ConvertToGrayscale', 'CameraProfile', 'Look' } },
	{ id = 'basic', label = 'Basic', core = true,
		keys = { 'WhiteBalance', 'Temperature', 'Tint', 'IncrementalTemperature', 'IncrementalTint',
			'Exposure2012', 'Contrast2012', 'Highlights2012', 'Shadows2012', 'Whites2012', 'Blacks2012',
			'Texture', 'Clarity2012', 'Dehaze', 'Vibrance', 'Saturation' } },
	{ id = 'curve', label = 'Curve',
		keys = { 'ToneCurvePV2012%a*', 'ToneCurveName2012', 'ParametricShadows', 'ParametricDarks',
			'ParametricLights', 'ParametricHighlights' } },
	{ id = 'mixer', label = 'Color Mixer',
		keys = { 'HueAdjustment%a+', 'SaturationAdjustment%a+', 'LuminanceAdjustment%a+', 'GrayMixer%a+', 'PointColors' } },
	{ id = 'grading', label = 'Color Grading',
		keys = { 'ColorGrade%a+', 'SplitToning%a+' } },
	{ id = 'detail', label = 'Detail',
		keys = { 'Sharpness', 'SharpenRadius', 'SharpenDetail', 'SharpenEdgeMasking', 'LuminanceSmoothing',
			'ColorNoiseReduction' } },
	{ id = 'effects', label = 'Effects',
		keys = { 'PostCropVignetteAmount', 'GrainAmount', 'GlowAmount' } },
	{ id = 'calibration', label = 'Calibration',
		keys = { 'ShadowTint', 'RedHue', 'RedSaturation', 'GreenHue', 'GreenSaturation', 'BlueHue', 'BlueSaturation' } },
	{ id = 'masking', label = 'Masking',
		keys = { 'MaskGroupBasedCorrections' } },
	{ id = 'lens_blur', label = 'Lens Blur',
		keys = { 'LensBlur' } },
}

local function hasKey( text, key )
	-- attribute form crs:Key="..." or element form <crs:Key> / <crs:Key ...>
	return text:find( 'crs:' .. key .. '%s*=' ) ~= nil or text:find( '<crs:' .. key .. '[%s>]' ) ~= nil
end

--- Rendering groups set by a preset file.
-- @param text preset file text (.xmp)
-- @return array of group labels in GROUPS order, partial (boolean), or nil, nil without text
function PresetGroups.analyze( text )
	if type( text ) ~= 'string' then return nil, nil end
	local labels, core = {}, false
	for _, group in ipairs( PresetGroups.GROUPS ) do
		for _, key in ipairs( group.keys ) do
			if hasKey( text, key ) then
				labels[ #labels + 1 ] = group.label
				if group.core then core = true end
				break
			end
		end
	end
	return labels, not core
end

--- Text shown on a preset's tooltip.
function PresetGroups.describe( labels, partial )
	if not labels then return '' end
	local set = #labels > 0 and table.concat( labels, ', ' ) or '-'
	if partial then
		return 'Partial preset. Sets: ' .. set .. '. The rest comes from the starting point.'
	end
	return 'Sets: ' .. set .. '.'
end

return PresetGroups
