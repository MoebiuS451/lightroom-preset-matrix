--[[----------------------------------------------------------------------------
JobRenderer.lua
Renders one job: an LrExportSession on the prepared work copy, into a staging
folder inside the destination (same volume, so the final move is a rename),
then moves the file to its final name under the collision policy. An existing
file replaced by the "overwrite" policy goes to the recycle bin, never deleted.
Must run inside a Lightroom task.
------------------------------------------------------------------------------]]

local LrExportSession = import 'LrExportSession'
local LrFileUtils = import 'LrFileUtils'
local LrPathUtils = import 'LrPathUtils'

local Json = require 'Json'
local OutputPlacement = require 'OutputPlacement'
local OutputSettings = require 'OutputSettings'

local JobRenderer = {}
JobRenderer.__index = JobRenderer

JobRenderer.STAGING_FOLDER = '.pm-staging'

--- @param props plug-in property table
-- @param destination final folder
-- @param policy 'overwrite' | 'skip' | 'suffix' ("ask" settled at preflight)
-- @param logger Logger (its stamp names this run's own staging subfolder, so
--        two runs never share a staging file)
function JobRenderer.new( props, destination, policy, logger )
	local root = LrPathUtils.child( destination, JobRenderer.STAGING_FOLDER )
	return setmetatable( {
		props = props,
		destination = destination,
		stagingRoot = root,
		staging = LrPathUtils.child( root, logger.stamp or 'run' ),
		policy = policy,
		logger = logger,
	}, JobRenderer )
end

--- Creates the destination and staging folders.
-- @return true, or nil + error
function JobRenderer:open()
	LrFileUtils.createAllDirectories( self.staging )
	if not LrFileUtils.exists( self.staging ) then
		return nil, 'cannot create the staging folder ' .. self.staging
	end
	return true
end

local function deleteIfEmpty( self, folder )
	if not LrFileUtils.exists( folder ) then return end
	for _ in LrFileUtils.directoryEntries( folder ) do
		self.logger:warn( 'Staging folder not empty, left in place: ' .. folder )
		return
	end
	LrFileUtils.delete( folder )
end

--- Removes this run's staging folder, then the staging root, when empty
-- (never a file of the user).
function JobRenderer:close()
	deleteIfEmpty( self, self.staging )
	if LrFileUtils.exists( self.stagingRoot ) then
		for _ in LrFileUtils.directoryEntries( self.stagingRoot ) do return end -- another run's folder
		LrFileUtils.delete( self.stagingRoot )
	end
end

--- Renders a job on its prepared work copy.
-- @return status ('done' | 'skipped'), final path; or nil + error
function JobRenderer:render( job, copy )
	local action, finalPath = OutputPlacement.resolve( job.output_path, self.policy, LrFileUtils.exists )
	if not action then
		return nil, finalPath
	end
	if action == 'skip' then
		return 'skipped', finalPath
	end

	local stem = string.format( 'pm-%05d', job.index )
	local settings = OutputSettings.toExportSettings( job, self.props, self.staging, stem )
	local session = LrExportSession {
		photosToExport = { copy },
		exportSettings = settings,
	}
	session:doExportOnCurrentTask()
	local rendered, failure
	for _, rendition in session:renditions() do
		local ok, pathOrMessage = rendition:waitForRender()
		if ok then
			rendered = pathOrMessage
		else
			failure = pathOrMessage
		end
	end
	if not rendered then
		if not self.settingsLogged then
			self.settingsLogged = true
			self.logger:error( 'Export settings of the failed rendition: ' .. Json.encode( settings ) )
		end
		return nil, 'render failed: ' .. tostring( failure or 'no rendition' )
	end

	if action == 'replace' then
		local trashed, trashErr = LrFileUtils.moveToTrash( finalPath )
		if not trashed then
			LrFileUtils.delete( rendered )
			return nil, 'cannot move the existing file to the recycle bin: ' .. tostring( trashErr )
		end
	end
	local moved, moveErr = LrFileUtils.move( rendered, finalPath )
	if not moved then
		return nil, string.format( 'cannot move %s to %s: %s', rendered, finalPath, tostring( moveErr ) )
	end
	return 'done', finalPath
end

return JobRenderer
