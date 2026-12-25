-- Loads and saves player data. A lock stops two servers from writing the same save.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Logic = require(ReplicatedStorage.Shared.Logic)
local Config = require(ReplicatedStorage.Shared.Config)

local Profiles = {}

local LOCK_SECONDS = 180 -- autosave renews the lock every 60 seconds
local serverId = if game.JobId ~= "" then game.JobId else "studio"
local saving = {}
local released = {} -- players who left: a late save must not take the lock again
local memoryOnly = false

local ok, store = pcall(function()
	return DataStoreService:GetDataStore(Config.StoreName)
end)
if not ok then
	store = nil
end

local function key(userId)
	return "player_" .. userId
end

-- Returns the profile, or nil when it cannot be loaded safely.
function Profiles.load(userId)
	released[userId] = nil
	for attempt = 1, 5 do
		local locked = false
		local success, result = pcall(function()
			return store:UpdateAsync(key(userId), function(saved)
				locked = false
				saved = saved or {}
				local lock = saved.lock
				if lock and lock.server ~= serverId and os.time() - lock.time < LOCK_SECONDS then
					locked = true
					return nil
				end
				saved.data = Logic.repair(saved.data)
				saved.lock = { server = serverId, time = os.time() }
				return saved
			end)
		end)
		if success and result and not locked then
			return result.data
		end
		if not success and RunService:IsStudio() then
			-- Unpublished place or API access is off: play with a temporary save.
			memoryOnly = true
			warn("[Wheelie Outlaws] Saving is off in this Studio session: " .. tostring(result))
			return Logic.newProfile()
		end
		if attempt < 5 then
			task.wait(attempt * 2)
		end
	end
	return nil
end

-- Returns true only when the data has really been written.
function Profiles.save(userId, profile, release)
	if memoryOnly then
		return true
	end
	while saving[userId] do
		task.wait(0.1)
	end
	if released[userId] and not release then
		return false
	end
	saving[userId] = true
	released[userId] = release
	local written = false
	for attempt = 1, 3 do
		local lost = false
		local success, result = pcall(function()
			return store:UpdateAsync(key(userId), function(saved)
				lost = false
				if saved and saved.lock and saved.lock.server ~= serverId then
					lost = true -- another server owns this save now
					return nil
				end
				return {
					data = profile,
					lock = if release then nil else { server = serverId, time = os.time() },
				}
			end)
		end)
		if success and result and not lost then
			written = true
			break
		end
		if lost then
			break
		end
		task.wait(attempt)
	end
	saving[userId] = nil
	return written
end

return Profiles
