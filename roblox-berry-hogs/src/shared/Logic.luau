-- Pure game rules: no Instances and no yielding, so they can be tested outside Studio.
local Config = require(script.Parent.Config)
local Logic = {}

function Logic.starterUnits()
	return { { rarity = 1, level = 1 } }
end

function Logic.newProfile()
	return {
		version = 1,
		coins = Config.StartCoins,
		bag = 0,
		bagCount = 0,
		units = Logic.starterUnits(),
		eggs = 0, -- since the last rebirth, drives the price
		totalEggs = 0,
		rebirths = 0,
		luck = 0,
		skins = {},
		skin = "",
		code = "",
		receipts = {},
		sold = false,
	}
end

-- Fills fields that are missing from older saves.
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
	if #data.units == 0 then
		data.units = Logic.starterUnits()
	end
	return data
end

function Logic.unitValue(unit)
	return Config.Rarities[unit.rarity].value * Config.LevelPower ^ (unit.level - 1)
end

function Logic.eggCost(profile)
	local costs = Config.EggCosts
	local index = profile.eggs + 1
	if index <= #costs then
		return costs[index]
	end
	return math.floor(costs[#costs] * Config.EggGrowth ^ (index - #costs))
end

function Logic.rebirthCost(profile)
	return math.floor(Config.RebirthCost * Config.RebirthGrowth ^ profile.rebirths)
end

function Logic.multiplier(profile, doubleCash)
	return (1 + profile.rebirths) * (if doubleCash then 2 else 1)
end

-- Exact chance of each rarity in percent. With luck the better of two rolls counts.
function Logic.odds(lucky)
	local result, below = {}, 0
	for index, rarity in Config.Rarities do
		local upTo = below + rarity.weight
		if lucky then
			result[index] = (upTo * upTo - below * below) / 10000
		else
			result[index] = rarity.weight / 10
		end
		below = upTo
	end
	return result
end

local function rollOnce(random)
	local roll = random(1, 1000)
	for index, rarity in Config.Rarities do
		roll -= rarity.weight
		if roll <= 0 then
			return index
		end
	end
	return 1
end

function Logic.rollRarity(random, lucky)
	local rarity = rollOnce(random)
	if lucky then
		rarity = math.max(rarity, rollOnce(random))
	end
	return rarity
end

function Logic.collect(profile, value)
	profile.bag += value
	profile.bagCount += 1
end

function Logic.sell(profile, doubleCash)
	if profile.bagCount == 0 then
		return 0
	end
	local earned = math.floor(profile.bag * Logic.multiplier(profile, doubleCash))
	profile.coins += earned
	profile.bag, profile.bagCount, profile.sold = 0, 0, true
	return earned
end

function Logic.hatch(profile, random)
	if #profile.units >= Config.MaxUnits then
		return nil, "Your plot is full. Merge or release a hog first!"
	end
	local cost = Logic.eggCost(profile)
	if profile.coins < cost then
		return nil, "You need " .. (cost - profile.coins) .. " more coins"
	end
	profile.coins -= cost
	profile.eggs += 1
	profile.totalEggs += 1
	local unit = { rarity = Logic.rollRarity(random, profile.luck > 0), level = 1 }
	table.insert(profile.units, unit)
	return unit
end

local function findMerge(units)
	local groups = {}
	for index, unit in units do
		if unit.level < Config.MaxLevel then
			local key = unit.rarity .. ":" .. unit.level
			local group = groups[key] or {}
			groups[key] = group
			table.insert(group, index)
			if #group == Config.MergeCount then
				return group
			end
		end
	end
	return nil
end

function Logic.canMerge(profile)
	return findMerge(profile.units) ~= nil
end

-- Merges every available group, including merges that new hogs make possible.
function Logic.mergeAll(profile)
	local merges = 0
	local group = findMerge(profile.units)
	while group do
		local source = profile.units[group[1]]
		local merged = { rarity = source.rarity, level = source.level + 1 }
		for i = #group, 1, -1 do
			table.remove(profile.units, group[i])
		end
		table.insert(profile.units, merged)
		merges += 1
		group = findMerge(profile.units)
	end
	return merges
end

function Logic.releaseWeakest(profile)
	if #profile.units <= 1 then
		return nil, "You need at least one hog"
	end
	local weakest = 1
	for index, unit in profile.units do
		if Logic.unitValue(unit) < Logic.unitValue(profile.units[weakest]) then
			weakest = index
		end
	end
	return table.remove(profile.units, weakest)
end

function Logic.rebirth(profile, free)
	local cost = Logic.rebirthCost(profile)
	if not free and profile.coins < cost then
		return false, "You need " .. (cost - profile.coins) .. " more coins"
	end
	profile.rebirths += 1
	profile.coins = Config.StartCoins
	profile.bag, profile.bagCount, profile.eggs = 0, 0, 0
	profile.units = Logic.starterUnits()
	return true
end

function Logic.redeem(profile, code)
	code = string.upper((string.gsub(code, "%s", "")))
	if not Config.Codes[code] then
		return nil, "This code does not exist"
	end
	if profile.code ~= "" then
		return nil, "You already used a welcome code"
	end
	if #profile.units >= Config.MaxUnits then
		return nil, "Free a spot on your plot first"
	end
	profile.code = code
	profile.coins += Config.CodeCoins
	table.insert(profile.units, { rarity = Config.CodeRarity, level = 1 })
	return code
end

function Logic.applyProduct(profile, product)
	if product.coins then
		profile.coins += product.coins
	elseif product.luck then
		profile.luck += product.luck
	elseif product.rebirth then
		Logic.rebirth(profile, true)
	elseif product.skin then
		profile.skins[product.skin] = true
		profile.skin = product.skin
	end
end

-- The same skins for everyone on a given UTC day.
function Logic.dailySkins(day)
	local all = {}
	for _, product in Config.Products do
		if product.skin then
			table.insert(all, product.skin)
		end
	end
	local today = {}
	for i = 0, Config.DailySkinCount - 1 do
		table.insert(today, all[(day + i) % #all + 1])
	end
	return today
end

return Logic
