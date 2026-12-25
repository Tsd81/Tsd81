-- The rules: no Instances and no yielding, so everything here can be tested outside Studio.
local Config = require(script.Parent.Config)
local Logic = {}

local vehicles, upgrades, tricks = {}, {}, {}
for _, item in Config.Vehicles do
	vehicles[item.key] = item
end
for _, item in Config.Upgrades do
	upgrades[item.key] = item
end
for _, item in Config.Tricks do
	tricks[item.key] = item
end
Logic.vehicles, Logic.upgrades, Logic.tricks = vehicles, upgrades, tricks

local function find(list, key)
	for _, item in list do
		if item.key == key then
			return item
		end
	end
	return nil
end
Logic.find = find

local function whole(value, high)
	return if type(value) == "number" and value == value then math.clamp(math.floor(value), 0, high) else 0
end

-- Saved data -------------------------------------------------------------------------
function Logic.newVehicle()
	return { up = {}, light = "off", lights = {}, paint = {}, paints = {}, tire = "stock", tires = {} }
end

function Logic.newProfile()
	return {
		version = 1,
		cash = 0,
		earned = 0,
		best = 0, -- best combo in dollars
		vehicles = { [Config.Starter] = Logic.newVehicle() },
		current = Config.Starter,
		codes = {},
		receipts = {},
		level = "easy", -- police difficulty
		assist = true,
		helmet = "open",
		outfit = "hoodie",
		goggles = "none",
		gear = {}, -- bought helmets and clothes, as helmet_key, outfit_key, goggles_key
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
	data.cash, data.earned, data.best = whole(data.cash, 1e12), whole(data.earned, 1e12), whole(data.best, 1e12)
	for key, own in data.vehicles do
		if type(own) ~= "table" then
			own = Logic.newVehicle()
			data.vehicles[key] = own
		end
		for field, value in Logic.newVehicle() do
			if type(own[field]) ~= type(value) then
				own[field] = value
			end
		end
		for _, upgrade in Config.Upgrades do
			own.up[upgrade.key] = whole(own.up[upgrade.key], upgrade.max)
		end
		if not find(Config.Lights, own.light) then
			own.light = "off"
		end
		if not find(Config.TireTypes, own.tire) then
			own.tire = "stock"
		end
	end
	if not data.vehicles[Config.Starter] then
		data.vehicles[Config.Starter] = Logic.newVehicle()
	end
	if not vehicles[data.current] or not data.vehicles[data.current] then
		data.current = Config.Starter
	end
	if not find(Config.Helmets, data.helmet) then
		data.helmet = "none"
	end
	if not find(Config.Outfits, data.outfit) then
		data.outfit = "own"
	end
	if not find(Config.Goggles, data.goggles) then
		data.goggles = "none"
	end
	if not find(Config.Police.Levels, data.level) then
		data.level = "easy"
	end
	return data
end

local function pay(profile, price)
	if profile.cash < price then
		return false
	end
	profile.cash -= price
	return true
end

function Logic.earn(profile, amount)
	profile.cash += amount
	profile.earned += amount
end

-- Shops --------------------------------------------------------------------------------
function Logic.buyVehicle(profile, key)
	local item = vehicles[key]
	if not item then
		return false, "Unknown vehicle"
	elseif profile.vehicles[key] then
		return false, "You already own this"
	elseif not pay(profile, item.price) then
		return false, "Not enough cash"
	end
	profile.vehicles[key] = Logic.newVehicle()
	profile.current = key
	return true, item.name .. " is yours!"
end

function Logic.upgradeCost(vehicleKey, upgradeKey, level)
	local item, upgrade = vehicles[vehicleKey], upgrades[upgradeKey]
	local base = math.max(upgrade.minCost, item.price * upgrade.share)
	return math.floor(base * Config.UpgradeCostGrowth ^ level / 10 + 0.5) * 10
end

function Logic.levelOf(own, key)
	return own.up[key] or 0
end

function Logic.buyUpgrade(profile, key)
	local own, upgrade = profile.vehicles[profile.current], upgrades[key]
	if not upgrade then
		return false, "Unknown upgrade"
	end
	local level = Logic.levelOf(own, key)
	if level >= upgrade.max then
		return false, "Already at the maximum"
	elseif not pay(profile, Logic.upgradeCost(profile.current, key, level)) then
		return false, "Not enough cash"
	end
	own.up[key] = level + 1
	return true, upgrade.name .. " is now level " .. level + 1
end

function Logic.chooseLight(profile, key, vip)
	local own, light = profile.vehicles[profile.current], find(Config.Lights, key)
	if not light then
		return false, "Unknown light"
	end
	if light.price > 0 and not own.lights[key] and not (vip and key == "gold") then
		if not pay(profile, light.price) then
			return false, "Not enough cash"
		end
		own.lights[key] = true
	end
	own.light = key
	return true, light.name .. " is on"
end

function Logic.choosePaint(profile, part, key)
	local own, paint = profile.vehicles[profile.current], find(Config.Paints, key)
	local zone = find(Config.PaintParts, part)
	if not paint or not zone then
		return false, "Unknown color"
	end
	local bought = part .. "_" .. key
	if paint.price > 0 and not own.paints[bought] then
		if not pay(profile, paint.price) then
			return false, "Not enough cash"
		end
		own.paints[bought] = true
	end
	own.paint[part] = key
	return true, zone.name .. ": " .. paint.name
end

function Logic.chooseTire(profile, key)
	local own, tire = profile.vehicles[profile.current], find(Config.TireTypes, key)
	if not tire then
		return false, "Unknown tires"
	elseif vehicles[profile.current].kind == "Scooter" and key ~= "stock" then
		return false, "The scooter only has its own tires"
	end
	if tire.price > 0 and not own.tires[key] then
		if not pay(profile, tire.price) then
			return false, "Not enough cash"
		end
		own.tires[key] = true
	end
	own.tire = key
	return true, tire.name .. " fitted"
end

local gearLists = { helmet = Config.Helmets, outfit = Config.Outfits, goggles = Config.Goggles }
function Logic.chooseGear(profile, kind, key)
	local list = gearLists[kind]
	local item = list and find(list, key)
	if not item then
		return false, "Unknown item"
	end
	local bought = kind .. "_" .. key
	if item.price > 0 and not profile.gear[bought] then
		if not pay(profile, item.price) then
			return false, "Not enough cash"
		end
		profile.gear[bought] = true
	end
	profile[kind] = key
	return true, "Wearing: " .. item.name
end

function Logic.cleanCode(text)
	if type(text) ~= "string" or #text > 60 then
		return ""
	end
	return (string.upper(text):gsub("[^%w]", ""))
end

function Logic.redeem(profile, text)
	local code = Logic.cleanCode(text)
	local cash = Config.Codes[code]
	if not cash then
		return false, "This code does not exist"
	elseif profile.codes[code] then
		return false, "You already used this code"
	end
	profile.codes[code] = true
	profile.cash += cash
	return true, "Code accepted: +$" .. Logic.commas(cash)
end

function Logic.commas(value)
	local text = tostring(math.floor(value))
	local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (result:gsub("^,", ""))
end

-- What a vehicle can do, with its upgrades ------------------------------------------------
-- extra: { boost = pass owned, tire = tire type, dirt = riding on dirt, scrape = angle of the model }
function Logic.stats(key, up, extra)
	extra = extra or {}
	local item = vehicles[key] or vehicles[Config.Starter]
	up = up or {}
	local function level(name)
		return up[name] or 0
	end
	local wanted = item.speed * (1 + Config.SpeedPerMotor * level("motor") + Config.SpeedPerBattery * level("battery") + Config.SpeedPerController * level("controller"))
	local speed = math.min(wanted, Config.MaxSpeed)
	-- Factory tires fit what the vehicle was made for
	local tire = find(Config.TireTypes, extra.tire or "stock") or Config.TireTypes[1]
	local street = item.shape == "street" or item.shape == "sport" or item.shape == "supermoto"
	local road, dirt = tire.road or (if street then 1.12 else 1), tire.dirt or (if street then 0.65 else 1.1)
	local W = Config.Wheelie
	return {
		scrape = math.clamp(extra.scrape or W.Scrape, W.ScrapeMin, W.ScrapeMax),
		speed = speed,
		accel = item.accel * (1 + Config.AccelPerController * level("controller")) * (1 + Config.AccelOverMax * (wanted / speed - 1)),
		brake = 1 + Config.BrakePerLevel * level("brakes"),
		grip = item.grip * (1 + Config.GripPerLevel * level("tires")) * (if extra.dirt then dirt else road),
		balance = item.balance * (1 + Config.BalancePerLevel * level("suspension")),
		boost = (Config.BoostSeconds + Config.BoostPerBattery * level("battery")) * (if extra.boost then 2 else 1),
		recharge = Config.BoostRecharge * (1 - 0.08 * level("battery")),
	}
end

-- Combo: the server feeds it with what the bike is doing right now ---------------------------
function Logic.newCombo()
	return { money = 0, mult = 1, moves = 0, idle = 0, active = {}, time = 0, last = "" }
end

-- doing: set of moves (Wheelie, Scrape, Stoppie, Drift, Lean, Air, or a trick key).
-- Returns a finished amount to pay out, or nil.
function Logic.comboStep(combo, doing, dt)
	local rate, any = 0, false
	for name in doing do
		local move = tricks[name]
		local value = if move then move.pay * (if doing.Wheelie then Config.WheelieTrickBonus else 1) else Config.Pay[name]
		if value then
			any = true
			rate += value
			if not combo.active[name] then
				combo.active[name] = true
				Logic.comboMove(combo, if move then move.name else name)
			end
		end
	end
	for name in combo.active do
		if not doing[name] then
			combo.active[name] = nil
		end
	end
	if any then
		combo.idle = 0
		combo.time += dt
		combo.money = math.min(Config.Combo.MaxPay, combo.money + math.min(rate * combo.mult, Config.Combo.MaxPerSecond) * dt)
	elseif combo.moves > 0 then
		combo.idle += dt
		if combo.idle >= Config.Combo.Window then
			return Logic.comboEnd(combo)
		end
	end
	return nil
end

function Logic.comboMove(combo, name)
	combo.moves += 1
	combo.last = name
	combo.idle = 0
	-- Repeating the same move does not raise the multiplier
	combo.seen = combo.seen or {}
	if not combo.seen[name] then
		combo.seen[name] = true
		if combo.moves > 1 then
			combo.mult = math.min(Config.Combo.Max, combo.mult + Config.Combo.Step)
		end
	end
end

function Logic.comboBonus(combo, name, amount)
	Logic.comboMove(combo, name)
	combo.money = math.min(Config.Combo.MaxPay, combo.money + amount * combo.mult)
end

function Logic.comboEnd(combo)
	local money = math.floor(combo.money)
	combo.money, combo.mult, combo.moves, combo.idle, combo.time, combo.last = 0, 1, 0, 0, 0, ""
	table.clear(combo.active)
	combo.seen = nil
	return money
end

-- One step of the balance on the rear wheel. Angles in degrees; returns angle and turning speed.
-- throttle, brake: 0..1. pull: -1..1, the rider's weight (1 = back). hard: extra difficulty, 1 = normal.
function Logic.balance(angle, turn, throttle, brake, pull, kmh, stats, hard, assist, dt)
	local W = Config.Wheelie
	local ease = stats.balance / (hard or 1)
	local lean = angle - W.Balance
	local fall = W.Gravity / math.sqrt(ease)
	local force = fall * lean
	-- Engine lift gets weaker near the top speed and with a slow motor
	local power = math.clamp(0.8 + stats.accel * 0.12, 0.8, 1.2) * (1 - 0.35 * math.clamp(kmh / stats.speed, 0, 1))
	force += W.Throttle * power * throttle
	force -= W.Brake * brake
	force += 60 * pull
	local scrape = stats.scrape or W.Scrape
	if angle > scrape then
		force -= 5 * (angle - scrape) -- the fender on the road carries some of the weight
	end
	if assist and angle > 20 and brake < 0.1 then
		-- Help for new riders: the bike looks for the balance point by itself, but not strongly
		local target = W.Balance + (if throttle > 0.5 then 9 else -3)
		force += (target - angle) * fall * 1.5 - W.Throttle * power * throttle * 0.72
	end
	if kmh < W.MinSpeed then
		force -= 160
	end
	turn += (force - turn * W.Damping) * dt
	turn = math.clamp(turn, -260, 200)
	return angle + turn * dt, turn
end

-- Police rules -------------------------------------------------------------------------------
function Logic.policeLevel(key)
	return find(Config.Police.Levels, key) or Config.Police.Levels[1]
end

-- chase: { stars, seen, hidden, bust }. Returns "up", "down", "escaped", "busted" or nil.
function Logic.chaseStep(chase, visible, close, kmh, maxStars, dt)
	local P = Config.Police
	if visible then
		chase.hidden = 0
		chase.seen += dt
		if chase.seen >= P.StarUp and chase.stars < maxStars then
			chase.seen = 0
			chase.stars += 1
			return "up"
		end
	else
		chase.hidden += dt
		if chase.hidden >= P.StarDown then
			chase.hidden = 0
			chase.seen = 0
			chase.stars -= 1
			chase.top = math.max(chase.top or 0, chase.stars + 1)
			return if chase.stars <= 0 then "escaped" else "down"
		end
	end
	if close and kmh < P.BustSpeed then
		chase.bust += dt
		if chase.bust >= P.BustSeconds then
			return "busted"
		end
	else
		chase.bust = math.max(0, chase.bust - dt * 1.5)
	end
	return nil
end

function Logic.fine(cash, stars)
	return math.min(math.floor(cash * Config.Police.FineShare), Config.Police.FineMax[math.clamp(stars, 1, 5)])
end

return Logic
