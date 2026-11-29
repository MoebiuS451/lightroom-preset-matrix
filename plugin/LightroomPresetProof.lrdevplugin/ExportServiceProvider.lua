--[[----------------------------------------------------------------------------
ExportServiceProvider.lua
Export service definition (SDK - Export service provider). Lightroom's own
dialog sections are hidden: format, sizing, sharpening, metadata, naming and
destination are driven by the plug-in, per job, through LrExportSession.
------------------------------------------------------------------------------]]

local OutputSettings = require 'OutputSettings'
local PresetProofDialog = require 'PresetProofDialog'
local PresetProofEngine = require 'PresetProofEngine'

return {
	hideSections = {
		'exportLocation', 'fileNaming', 'fileSettings', 'imageSettings',
		'outputSharpening', 'metadata', 'watermarking', 'video',
	},
	allowFileFormats = { 'JPEG', 'DNG', 'ORIGINAL' },
	canExportVideo = false,
	exportPresetFields = OutputSettings.FIELDS,

	startDialog = PresetProofDialog.startDialog,
	sectionsForTopOfDialog = PresetProofDialog.sectionsForTopOfDialog,
	processRenderedPhotos = PresetProofEngine.processRenderedPhotos,
}
