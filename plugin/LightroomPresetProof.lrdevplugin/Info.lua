--[[----------------------------------------------------------------------------
Info.lua
Lightroom Preset Proof: photo x Develop preset x strength export.
Author: Olivier BERTHIER Msc
------------------------------------------------------------------------------]]

return {
	LrSdkVersion = 16.0,
	LrSdkMinimumVersion = 15.3, -- photo:applyDevelopPreset presetAmount (SDK 15.3)
	LrToolkitIdentifier = 'fr.apex.lightroom.presetproof',
	LrPluginName = LOC '$$$/PresetProof/PluginName=MoebiuS Preset Proof',

	LrExportServiceProvider = {
		title = LOC '$$$/PresetProof/ServiceTitle=MoebiuS Preset Proof',
		file = 'ExportServiceProvider.lua',
	},

	LrPluginInfoProvider = 'PluginInfoProvider.lua',

	VERSION = { major = 0, minor = 1, revision = 3, build = 16 },
}
