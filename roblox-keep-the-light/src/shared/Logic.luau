-- Saved profile rules: no Instances and no yielding, so they can be tested outside Studio.
local Config = require(script.Parent.Config)
local Logic = {}

function Logic.newProfile()
	return {
		version = 1,
		shells = 0,
		best = 0, -- most nights survived in one run
		wins = 0,
		class = "keeper",
		owned = { keeper = true },
		pages = {}, -- string keys, so the save stays a plain dictionary
		receipts = {},
	}
end

function Logic.repair(data)
	local fresh = Logic.newProfile()
	if type(data) ~= "table" then
		return fresh
	end
	for key, value in fresh do
		if type(data[key]) ~= type(value) then
			data[key] = value
		end
	end
	data.owned.keeper = true
	if not Logic.findClass(data.class) or not data.owned[data.class] then
		data.class = "keeper"
	end
	return data
end

function Logic.findClass(key)
	for _, class in Config.Classes do
		if class.key == key then
			return class
		end
	end
	return nil
end

-- Buys the role if needed and puts it on. Returns success and a short message.
function Logic.chooseClass(profile, key)
	local class = Logic.findClass(key)
	if not class then
		return false, "Unknown role"
	end
	if not profile.owned[key] then
		if profile.shells < class.cost then
			return false, "Not enough Shells"
		end
		profile.shells -= class.cost
		profile.owned[key] = true
	end
	profile.class = key
	return true, "You are now a " .. class.name
end

function Logic.nightReward(night, kills, won)
	local shells = Config.ShellsBase + Config.ShellsPerNight * night + Config.ShellsPerKill * kills
	return if won then shells + Config.ShellsForWin else shells
end

return Logic
