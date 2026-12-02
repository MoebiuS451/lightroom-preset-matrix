--[[----------------------------------------------------------------------------
FilenameBuilder.lua
Pure functions that build output file names. No Lightroom import: unit-testable
with any Lua 5.1 interpreter.

Patterns (spec, "Filename rules"):
  JPEG long edge : <basename>-<preset>-w<NNN>-<longEdge>.jpg
  JPEG native    : <basename>-<preset>-w<NNN>-native.jpg
  DNG            : <basename>-<preset>-w<NNN>.dng
  Original       : <basename>-original.<source extension>
------------------------------------------------------------------------------]]

local FilenameBuilder = {}

-- Prefix of the preset part for adaptive (AI) presets, Olivier's choice (2026-11-23):
-- <basename>-Adaptive-<preset>-w<NNN>...
FilenameBuilder.ADAPTIVE_PREFIX = 'Adaptive'

-- Reference render of the starting point (no preset), Olivier 2026-12-02:
-- <basename>-Adaptive-0-Origin..., "0" sorts before the adaptive preset names.
FilenameBuilder.REFERENCE_PART = 'Adaptive-0-Origin'

-- Characters Windows forbids in file names, plus control characters.
local ILLEGAL_PATTERN = '[<>:"/\\|%?%*%c]'

local RESERVED_NAMES = {
	CON = true, PRN = true, AUX = true, NUL = true,
	COM1 = true, COM2 = true, COM3 = true, COM4 = true, COM5 = true,
	COM6 = true, COM7 = true, COM8 = true, COM9 = true,
	LPT1 = true, LPT2 = true, LPT3 = true, LPT4 = true, LPT5 = true,
	LPT6 = true, LPT7 = true, LPT8 = true, LPT9 = true,
}

--- Replaces characters that are illegal in Windows file names.
-- @param part string to sanitize
-- @param replaceSpaces boolean, true to turn spaces into underscores
-- @return sanitized string, or nil and an error message
function FilenameBuilder.sanitize( part, replaceSpaces )
	if type( part ) ~= 'string' then
		return nil, 'name part is not a string'
	end
	local s = ( part:gsub( ILLEGAL_PATTERN, '_' ) )
	if replaceSpaces then
		s = ( s:gsub( ' ', '_' ) )
	end
	s = ( s:gsub( '^%s+', '' ) )
	s = ( s:gsub( '[%. ]+$', '' ) ) -- Windows strips trailing dots and spaces
	if s == '' then
		return nil, 'name part is empty after sanitization: "' .. part .. '"'
	end
	local stem = ( s:match( '^([^%.]*)' ) or s ):upper()
	if RESERVED_NAMES[ stem ] then
		s = '_' .. s
	end
	return s
end

--- Formats a strength as three digits: 50 -> "w050".
function FilenameBuilder.formatStrength( strength )
	if type( strength ) ~= 'number' or strength < 0 or strength > 999 or strength % 1 ~= 0 then
		return nil, 'invalid strength: ' .. tostring( strength )
	end
	return string.format( 'w%03d', strength )
end

--- Builds one output file name.
-- @param args table:
--   basename         (string) source file name without extension
--   presetName       (string) required unless outputFormat == 'ORIGINAL'
--   strength         (number) required unless outputFormat == 'ORIGINAL'
--   outputFormat     'JPEG' | 'DNG' | 'ORIGINAL'
--   sizingMode       'longEdge' | 'native' (JPEG only)
--   longEdge         (number) requested long edge (JPEG longEdge only)
--   renderedAtNative (boolean) JPEG longEdge downgraded to native (no upscaling)
--   sourceExtension  (string) source extension, for ORIGINAL
--   replaceSpaces    (boolean)
--   adaptive         (boolean) adaptive preset: "Adaptive-" before the preset name
--   reference        (boolean) starting point without preset: no preset name nor strength
-- @return file name, or nil and an error message
function FilenameBuilder.build( args )
	if type( args ) ~= 'table' then
		return nil, 'missing arguments'
	end
	local base, err = FilenameBuilder.sanitize( args.basename, args.replaceSpaces )
	if not base then return nil, err end

	if args.outputFormat == 'ORIGINAL' then
		local ext = args.sourceExtension
		if type( ext ) ~= 'string' or ext == '' then
			return nil, 'missing source extension for original export'
		end
		ext = ( ext:gsub( '^%.', '' ) ):lower()
		return base .. '-original.' .. ext
	end

	local stem
	if args.reference then
		-- starting point without preset, sorted first among the adaptive files
		stem = base .. '-' .. FilenameBuilder.REFERENCE_PART
	else
		local preset
		preset, err = FilenameBuilder.sanitize( args.presetName, args.replaceSpaces )
		if not preset then return nil, err end
		local strength
		strength, err = FilenameBuilder.formatStrength( args.strength )
		if not strength then return nil, err end

		-- adaptive presets (AI) are grouped together when files are sorted by name
		if args.adaptive then
			preset = FilenameBuilder.ADAPTIVE_PREFIX .. '-' .. preset
		end
		stem = base .. '-' .. preset .. '-' .. strength
	end

	if args.outputFormat == 'DNG' then
		return stem .. '.dng'
	elseif args.outputFormat == 'JPEG' then
		if args.sizingMode == 'native' or args.renderedAtNative then
			return stem .. '-native.jpg'
		elseif args.sizingMode == 'longEdge' then
			if type( args.longEdge ) ~= 'number' then
				return nil, 'missing long edge'
			end
			return stem .. '-' .. tostring( args.longEdge ) .. '.jpg'
		end
		return nil, 'invalid sizing mode: ' .. tostring( args.sizingMode )
	end
	return nil, 'invalid output format: ' .. tostring( args.outputFormat )
end

--- Splits "C:\x\A.dng" into "A", "dng". Pure string work, both separators.
function FilenameBuilder.splitLeaf( path )
	if type( path ) ~= 'string' then return nil, nil end
	local leaf = path:match( '([^/\\]+)$' ) or path
	local stem, ext = leaf:match( '^(.*)%.([^%.]+)$' )
	if not stem or stem == '' then
		return leaf, ''
	end
	return stem, ext
end

return FilenameBuilder
