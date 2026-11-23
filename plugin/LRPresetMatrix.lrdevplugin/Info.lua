--[[----------------------------------------------------------------------------
Info.lua
LR Preset Matrix Export: photo x Develop preset x strength export.
Author: Olivier BERTHIER Msc
------------------------------------------------------------------------------]]

return {
	LrSdkVersion = 16.0,
	LrSdkMinimumVersion = 15.3, -- photo:applyDevelopPreset presetAmount (SDK 15.3)
	LrToolkitIdentifier = 'fr.apex.lightroom.presetmatrix',
	LrPluginName = LOC '$$$/PresetMatrix/PluginName=LR Preset Matrix Export',

	LrExportServiceProvider = {
		title = LOC '$$$/PresetMatrix/ServiceTitle=Preset Matrix',
		file = 'ExportServiceProvider.lua',
	},

	LrPluginInfoProvider = 'PluginInfoProvider.lua',

	VERSION = { major = 0, minor = 1, revision = 3, build = 11 },
}
