--[[----------------------------------------------------------------------------
VirtualCopyPlan.lua
Pure helpers for the work copies (no Lightroom import, Lua 5.1):
  - Copy Name of every work copy ("temp-export") and the develop snapshot
    that stores its starting state;
  - grouping of source photos into createVirtualCopies batches;
  - checks on the work copies before the user removes them.

One work copy per source photo, used by every job of that photo: the copy is
reset to its "PM base" snapshot before each job. Every work copy keeps the
same Copy Name, so the user finds them all with the Library Filter
(Kind = virtual copies, Text: Copy Name contains "temp-export") and removes
them with Photo > Remove Photos; removing a virtual copy never removes its
master. No collection: removing a photo from a collection leaves it in the
catalog, and the SDK has no call to remove a photo from the catalog.

catalog:createVirtualCopies() copies every selected photo and returns the new
copies in no documented order; each copy is matched back to its source through
its master photo, so a batch never holds two sources sharing the same master
(an original and one of its virtual copies, or two virtual copies of the same
original).
------------------------------------------------------------------------------]]

local VirtualCopyPlan = {}

VirtualCopyPlan.WORK_COPY_NAME = 'temp-export'
VirtualCopyPlan.BASE_SNAPSHOT = 'PM base'

--- Label of a job in the progress bar and the log: "<preset> w<NNN>".
function VirtualCopyPlan.jobLabel( presetName, strength )
	local n = tonumber( strength ) or 100
	return string.format( '%s w%03d', tostring( presetName ), n )
end

--- True when a photo is a work copy left by a previous export.
-- @param isVirtualCopy boolean
-- @param copyName string or nil
function VirtualCopyPlan.isWorkCopy( isVirtualCopy, copyName )
	return isVirtualCopy == true and copyName == VirtualCopyPlan.WORK_COPY_NAME
end

--- Source photos that need a work copy, in job order, without duplicates.
-- Jobs without preset_name (original files mode) need none.
function VirtualCopyPlan.sources( jobs )
	local result, seen = {}, {}
	for _, job in ipairs( jobs ) do
		if job.preset_name and not seen[ job.photo_id ] then
			seen[ job.photo_id ] = true
			result[ #result + 1 ] = job.photo_id
		end
	end
	return result
end

--- Groups source photos into creation batches.
-- @param sourceIds array of photo ids (VirtualCopyPlan.sources)
-- @param masterOf function( photoId ) -> master identifier (own id for a master)
-- @return array of batches, each an array of { photoId, masterId };
--         a batch never repeats a masterId
function VirtualCopyPlan.batches( sourceIds, masterOf )
	local result = {}
	for _, photoId in ipairs( sourceIds ) do
		local masterId = masterOf( photoId )
		local target
		for _, batch in ipairs( result ) do
			if not batch.masters[ masterId ] then
				target = batch
				break
			end
		end
		if not target then
			target = { masters = {} }
			result[ #result + 1 ] = target
		end
		target.masters[ masterId ] = true
		target[ #target + 1 ] = { photoId = photoId, masterId = masterId }
	end
	for _, batch in ipairs( result ) do
		batch.masters = nil
	end
	return result
end

--- Matches the copies returned for a batch to its sources.
-- @param items batch items ({ photoId, masterId })
-- @param copies array of { id, masterId } describing the new copies
-- @return map photoId -> copy id, and an array of error strings
function VirtualCopyPlan.match( items, copies )
	local byMaster, errors = {}, {}
	for _, copy in ipairs( copies ) do
		if byMaster[ copy.masterId ] then
			errors[ #errors + 1 ] = 'Two new copies share master ' .. tostring( copy.masterId )
		end
		byMaster[ copy.masterId ] = copy.id
	end
	local result = {}
	for _, item in ipairs( items ) do
		local id = byMaster[ item.masterId ]
		if id then
			result[ item.photoId ] = id
		else
			errors[ #errors + 1 ] = 'No virtual copy created for photo ' .. tostring( item.photoId )
		end
	end
	if #copies ~= #items then
		errors[ #errors + 1 ] = string.format( 'Expected %d virtual copies, Lightroom created %d', #items, #copies )
	end
	return result, errors
end

--- Checks the work copies before the user removes them: each must be a
-- virtual copy named "temp-export", never a source photo.
-- @param members array of { id, isVirtualCopy, copyName }
-- @param sourceIds array of source photo ids
-- @return array of problem strings (empty = safe to remove)
function VirtualCopyPlan.checkWorkCopies( members, sourceIds )
	local sources, problems = {}, {}
	for _, id in ipairs( sourceIds ) do sources[ id ] = true end
	for _, m in ipairs( members ) do
		local label = string.format( 'photo %s (%s)', tostring( m.id ), tostring( m.copyName or 'no copy name' ) )
		if sources[ m.id ] then
			problems[ #problems + 1 ] = 'Source photo among the work copies: ' .. label
		elseif not m.isVirtualCopy then
			problems[ #problems + 1 ] = 'Master photo among the work copies: ' .. label
		elseif m.copyName ~= VirtualCopyPlan.WORK_COPY_NAME then
			problems[ #problems + 1 ] = 'Unexpected copy name: ' .. label
		end
	end
	return problems
end

return VirtualCopyPlan
