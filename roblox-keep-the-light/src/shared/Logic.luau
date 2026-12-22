-- Saved profile rules: no Instances and no yielding, so they can be tested outside Studio.
local Config = require(script.Parent.Config)
local Logic = {}

function Logic.newStock()
	return { flares = 0, breath = 0, crate = 0, anchor = 0 }
end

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
		run = {}, -- the saved day: see Logic.savedRun
		color = "amber", -- colour of the light while this player holds the wheel
		stock = Logic.newStock(), -- bought supplies that have not been used yet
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
	for key in Logic.newStock() do
		local amount = data.stock[key]
		data.stock[key] = if type(amount) == "number" and amount == amount then math.clamp(math.floor(amount), 0, 1e6) else 0
	end
	data.owned.keeper = true
	if not Logic.findClass(data.class) or not data.owned[data.class] then
		data.class = "keeper"
	end
	return data
end

local function count(value, high)
	return if type(value) == "number" and value == value then math.clamp(math.floor(value), 0, high) else 0
end

local function repairDay(data)
	if type(data) ~= "table" or type(data.night) ~= "number" then
		return nil
	end
	local result = { night = math.max(1, count(data.night, Config.Nights)), fuel = count(data.fuel, 1000), scrap = count(data.scrap, 100000), upgrades = {}, taken = {} }
	local upgrades = if type(data.upgrades) == "table" then data.upgrades else {}
	local taken = if type(data.taken) == "table" then data.taken else {}
	for _, upgrade in Config.Upgrades do
		result.upgrades[upgrade.key] = count(upgrades[upgrade.key], #upgrade.costs)
	end
	for _, card in Config.Cards do
		result.taken[card.key] = count(taken[card.key], card.max or 1000)
	end
	return result
end

-- The run this player can continue, checked field by field, or nil
function Logic.savedRun(profile)
	local day = repairDay(profile.run.day)
	if not day then
		return nil
	end
	day.checkpoint = repairDay(profile.run.checkpoint)
	return day
end

function Logic.findClass(key)
	for _, class in Config.Classes do
		if class.key == key then
			return class
		end
	end
	return nil
end

-- Adds what a product promises. One place for real purchases and Studio tests.
function Logic.give(profile, product)
	if product.give == "shells" then
		profile.shells += product.amount
	else
		profile.stock[product.give] += product.amount
	end
end

-- Buys the colour if needed and turns it on. allColors: the player has the pass.
function Logic.chooseColor(profile, key, allColors)
	for _, color in Config.LampColors do
		if color.key == key then
			local owned = "color_" .. key
			if color.cost > 0 and not allColors and not profile.owned[owned] then
				if profile.shells < color.cost then
					return false, "Not enough Shells"
				end
				profile.shells -= color.cost
				profile.owned[owned] = true
			end
			profile.color = key
			return true, color.name .. " burns while you hold the wheel"
		end
	end
	return false, "Unknown colour"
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
	local shells = Config.ShellsBase + Config.ShellsPerNight * math.min(night, Config.ShellNights) + Config.ShellsPerKill * kills
	return if won then shells + Config.ShellsForWin else shells
end

return Logic
