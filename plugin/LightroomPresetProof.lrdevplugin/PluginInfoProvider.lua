--[[----------------------------------------------------------------------------
PluginInfoProvider.lua
"About" section shown in the Plug-in Manager when the plug-in is selected.
------------------------------------------------------------------------------]]

local LrView = import 'LrView'

local About = require 'About'

return {
	sectionsForTopOfDialog = function( f, _ )
		return {
			{
				title = LOC '$$$/PresetProof/About/Title=About Lightroom Preset Proof',
				f:column {
					spacing = f:label_spacing(),
					f:static_text { title = 'Lightroom Preset Proof ' .. About.VERSION, font = '<system/bold>' },
					f:static_text { title = LOC( '$$$/PresetProof/About/Author=Author: ^1', About.AUTHOR ) },
					f:static_text { title = LOC '$$$/PresetProof/About/Privacy=No telemetry, no network call, no upload of photos or presets.' },
				},
			},
		}
	end,
}
