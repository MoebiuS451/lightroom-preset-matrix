--[[----------------------------------------------------------------------------
Logger.lua
Session log written to a plain text file in the log directory chosen by the
user (default: Documents\Lightroom Preset Proof\logs). Also mirrors to LrLogger when
verbose logging is enabled. No network, no telemetry.
------------------------------------------------------------------------------]]

local LrDate = import 'LrDate'
local LrFileUtils = import 'LrFileUtils'
local LrLogger = import 'LrLogger'
local LrPathUtils = import 'LrPathUtils'

local Logger = {}
Logger.__index = Logger

--- Default folder for logs, manifests and reports.
function Logger.defaultDirectory()
	local documents = LrPathUtils.getStandardFilePath( 'documents' )
	return LrPathUtils.child( LrPathUtils.child( documents, 'Lightroom Preset Proof' ), 'logs' )
end

--- Opens a session logger.
-- @param dir log folder ('' or nil = default)
-- @param verbose boolean, also logs debug lines and mirrors to LrLogger
-- @return logger, or nil and an error message
function Logger.open( dir, verbose )
	if type( dir ) ~= 'string' or dir == '' then
		dir = Logger.defaultDirectory()
	end
	if not LrFileUtils.exists( dir ) then
		local ok = LrFileUtils.createAllDirectories( dir )
		if not ok and not LrFileUtils.exists( dir ) then
			return nil, 'cannot create log folder: ' .. dir
		end
	end
	local stamp = LrDate.timeToUserFormat( LrDate.currentTime(), '%Y%m%d-%H%M%S' )
	local self = setmetatable( {
		dir = dir,
		stamp = stamp,
		verbose = verbose == true,
		path = LrPathUtils.child( dir, 'preset-proof-' .. stamp .. '.log' ),
	}, Logger )
	if self.verbose then
		self.sdkLogger = LrLogger( 'LightroomPresetProof' )
		self.sdkLogger:enable( 'logfile' )
	end
	self:info( 'Log opened: ' .. self.path )
	return self
end

--- Returns a sibling file path sharing this session's timestamp.
function Logger:sessionFile( suffix )
	return LrPathUtils.child( self.dir, 'preset-proof-' .. self.stamp .. suffix )
end

function Logger:write( level, message )
	if level == 'DEBUG' and not self.verbose then return end
	local line = string.format( '%s [%s] %s',
		LrDate.timeToUserFormat( LrDate.currentTime(), '%Y-%m-%d %H:%M:%S' ), level, tostring( message ) )
	-- a sync client (OneDrive) may hold the file for a moment: retry, and
	-- mirror to Lightroom's own log when the line cannot be written
	local f
	for _ = 1, 5 do
		f = io.open( self.path, 'a' )
		if f then break end
	end
	if f then
		f:write( line, '\n' )
		f:close()
	else
		self.lost = ( self.lost or 0 ) + 1
		if not self.sdkLogger then
			self.sdkLogger = LrLogger( 'LightroomPresetProof' )
			self.sdkLogger:enable( 'logfile' )
		end
	end
	if self.sdkLogger then
		self.sdkLogger:info( line )
	end
end

function Logger:info( message ) self:write( 'INFO', message ) end
function Logger:warn( message ) self:write( 'WARN', message ) end
function Logger:error( message ) self:write( 'ERROR', message ) end
function Logger:debug( message ) self:write( 'DEBUG', message ) end

--- Writes a whole text file (manifest, report). @return true or nil, error
function Logger.writeFile( path, text )
	local f, err = io.open( path, 'w' )
	if not f then return nil, err end
	f:write( text )
	f:close()
	return true
end

return Logger
