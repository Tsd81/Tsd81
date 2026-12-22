-- The rules of a run: nights, fuel, the beam, creatures, items, players going down.
-- Plain tables only. Main.server feeds in player positions and acts on state.events.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)

local Sim = {}

local function event(state, kind, data)
	data = data or {}
	data.type = kind
	table.insert(state.events, data)
end

local function angleDifference(a, b)
	return (a - b + 180) % 360 - 180
end
Sim.angleDifference = angleDifference

local function weight(player)
	return player.wood * Config.Weight.wood + player.oil * Config.Weight.oil + player.scrap * Config.Weight.scrap
end
Sim.weight = weight

function Sim.bagSize(player)
	return Config.BagSize + (if player.class == "runner" then 1 else 0)
end

function Sim.speed(player)
	if player.down or player.operating then
		return 0
	end
	return Config.WalkSpeed + (if player.class == "runner" then 3 else 0) - weight(player) * Config.CarrySlow
end

function Sim.tankSize(state)
	return Config.TankSize + Config.TankStep * state.upgrades.tank
end

function Sim.isStorm(night)
	return Config.StormNights[night] == true
end

function Sim.drain(state)
	local drain = Config.FuelDrain * (1 + Config.DrainGrowth * (state.night - 1))
	return if Sim.isStorm(state.night) then drain * Config.StormDrain else drain
end

local function count(map)
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

function Sim.nightCount(night, players)
	local total = (Config.BaseCount + Config.CountPerNight * night) * (1 + Config.CountPerPlayer * (players - 1))
	return math.floor(if Sim.isStorm(night) then total * Config.StormCount else total)
end

local function resetPlayer(player)
	player.wood, player.oil, player.scrap = 0, 0, 0
	player.flares = Config.StartFlares
	player.hp, player.down, player.operating = Config.Health, false, false
	player.battery, player.flash = 100, false
	player.sinceHit, player.windLeft, player.windUsed = 99, nil, false
end

function Sim.new(random)
	local state = { random = random, players = {}, events = {}, nextId = 0 }
	Sim.reset(state)
	return state
end

local function newId(state)
	state.nextId = state.nextId % 60000 + 1
	return state.nextId
end

local ITEM_KINDS = { "wood", "oil", "scrap" }

function Sim.spawnItems(state)
	local scale = 1 + Config.ItemsPerPlayer * math.max(0, count(state.players) - 1)
	local have = { wood = 0, oil = 0, scrap = 0 }
	for _, item in state.items do
		have[item.kind] += 1
	end
	for _, kind in ITEM_KINDS do
		for _ = have[kind] + 1, math.floor(Config.Items[kind] * scale + 0.5) do
			local x, z
			for _ = 1, 20 do
				if kind == "wood" or state.random() < 0.35 then
					-- Tideline of the south-east beaches
					x, z = Island.shore(math.rad(-25 + 140 * state.random()), 1.2 + 2 * state.random())
				else
					local site = if state.random() < 0.6 then Island.Wreck else Island.Dock
					local angle, distance = state.random() * math.pi * 2, 8 + 18 * state.random()
					x, z = site.x + math.cos(angle) * distance, site.z + math.sin(angle) * distance
				end
				if Island.height(x, z) > 0.6 and Island.slope(x, z) < 0.9 and not Island.blocked(x, z, 2) then
					break
				end
				x, z = Island.shore(math.rad(20 + 60 * state.random()), 2)
			end
			local item = { id = newId(state), kind = kind, x = x, z = z }
			state.items[item.id] = item
			event(state, "item", { item = item })
		end
	end
end

function Sim.reset(state)
	for id in state.items or {} do
		event(state, "itemGone", { id = id })
	end
	state.phase, state.night, state.time = "day", 1, Config.FirstDay
	state.fuel, state.scrap, state.darkFor = Config.StartFuel, 0, 0
	state.upgrades = { lens = 0, tank = 0, winch = 0 }
	state.yaw, state.aim = 0, nil
	state.creatures, state.items, state.flares = {}, {}, {}
	state.toSpawn, state.spawnIn, state.kills, state.nightKills = 0, 0, 0, 0
	for _, player in state.players do
		resetPlayer(player)
		event(state, "revived", { id = player.id })
	end
	Sim.spawnItems(state)
	event(state, "phase", { phase = "day" })
end

function Sim.addPlayer(state, id, class)
	if next(state.players) == nil then
		Sim.reset(state)
	end
	local player = { id = id, class = class or "keeper", x = 0, y = 0, z = 0, lx = 0, lz = 1 }
	resetPlayer(player)
	state.players[id] = player
	return player
end

function Sim.removePlayer(state, id)
	if state.operator == id then
		Sim.leaveLamp(state, id)
	end
	state.players[id] = nil
end

-- Actions ------------------------------------------------------------------
function Sim.pickup(state, id, itemId)
	local player, item = state.players[id], state.items[itemId]
	if not player or not item or player.down or player.operating then
		return false
	end
	if weight(player) + Config.Weight[item.kind] > Sim.bagSize(player) then
		return false, "Your bag is full"
	end
	state.items[itemId] = nil
	player[item.kind] += 1
	event(state, "itemGone", { id = itemId, by = id })
	return true
end

function Sim.loadFuel(state, id)
	local player = state.players[id]
	if not player or player.down then
		return false
	end
	if player.wood + player.oil == 0 then
		return false, "Bring driftwood or oil from the beach"
	end
	local tank = Sim.tankSize(state)
	if state.fuel >= tank - 1 then
		return false, "The tank is full"
	end
	local bonus = if player.class == "stoker" then 1.3 else 1
	-- Load piece by piece, so nothing is wasted on a full tank
	while player.oil + player.wood > 0 and state.fuel < tank - 1 do
		local kind = if player.oil > 0 then "oil" else "wood"
		player[kind] -= 1
		state.fuel = math.min(tank, state.fuel + Config.Fuel[kind] * bonus)
	end
	event(state, "fuelled", { id = id })
	return true
end

function Sim.storeScrap(state, id)
	local player = state.players[id]
	if player and not player.down and player.scrap > 0 then
		state.scrap += player.scrap
		player.scrap = 0
		return true
	end
	return false
end

function Sim.upgrade(state, key)
	for _, upgrade in Config.Upgrades do
		if upgrade.key == key then
			local cost = upgrade.costs[state.upgrades[key] + 1]
			if not cost then
				return false, "Already at the top level"
			elseif state.scrap < cost then
				return false, "Not enough scrap"
			end
			state.scrap -= cost
			state.upgrades[key] += 1
			return true, upgrade.name .. " installed"
		end
	end
	return false
end

function Sim.buyFlare(state, id)
	local player = state.players[id]
	if not player or player.down then
		return false
	elseif player.flares >= Config.MaxFlares then
		return false, "You cannot carry more flares"
	elseif state.scrap < Config.FlareCost then
		return false, "Not enough scrap"
	end
	state.scrap -= Config.FlareCost
	player.flares += 1
	return true, "Flare ready"
end

function Sim.throwFlare(state, id)
	local player = state.players[id]
	if not player or player.down or player.operating or player.flares < 1 then
		return false
	end
	player.flares -= 1
	local x, z = player.x + player.lx * 16, player.z + player.lz * 16
	table.insert(state.flares, { x = x, z = z, left = Config.FlareTime })
	event(state, "flare", { x = x, z = z, id = id })
	return true
end

function Sim.takeLamp(state, id)
	local player = state.players[id]
	if not player or player.down then
		return false
	elseif state.operator and state.operator ~= id then
		return false, "Somebody is already at the lamp"
	end
	state.operator, player.operating, state.aim = id, true, state.yaw
	return true
end

function Sim.leaveLamp(state, id)
	if state.operator == id then
		state.operator, state.aim = nil, nil
		if state.players[id] then
			state.players[id].operating = false
		end
	end
end

function Sim.aim(state, id, yaw)
	if state.operator == id and type(yaw) == "number" and yaw == yaw and math.abs(yaw) < 1e6 then
		state.aim = yaw % 360
	end
end

function Sim.revive(state, id, by)
	local player, helper = state.players[id], state.players[by]
	if not player or not player.down or (by and (not helper or helper.down)) then
		return false
	end
	player.down, player.windLeft, player.sinceHit = false, nil, 0
	player.hp = if helper and helper.class == "medic" then Config.Health else Config.Health * 0.5
	event(state, "revived", { id = id, by = by })
	return true
end

function Sim.goDown(state, id)
	local player = state.players[id]
	if not player or player.down then
		return
	end
	Sim.leaveLamp(state, id)
	player.down, player.hp, player.flash = true, 0, false
	if count(state.players) == 1 and not player.windUsed then
		player.windUsed, player.windLeft = true, Config.SecondWind
	end
	event(state, "down", { id = id, wind = player.windLeft ~= nil })
end

-- Simulation ---------------------------------------------------------------
local function hurtCreature(state, creature, amount)
	creature.hp -= amount
	if creature.hp <= 0 and not creature.dead then
		creature.dead = true
		state.kills += 1
		state.nightKills += 1
		event(state, "burned", { x = creature.x, z = creature.z, kind = creature.kind })
	end
end

local function spawnCreature(state)
	local kind = 1
	for index = #Config.Creatures, 2, -1 do
		local option = Config.Creatures[index]
		if state.night >= option.from and state.random() < option.share then
			kind = index
			break
		end
	end
	local info = Config.Creatures[kind]
	local angle = state.random() * math.pi * 2
	local x, z = Island.shore(angle, -5)
	local hp = info.hp * (1 + Config.HealthGrowth * (state.night - 1)) * (1 + Config.HealthPerPlayer * math.max(0, count(state.players) - 1))
	table.insert(state.creatures, { id = newId(state), kind = kind, x = x, z = z, hp = hp, maxHp = hp, cool = 0 })
end

local function startNight(state)
	state.phase, state.time, state.darkFor, state.nightKills = "night", Config.NightLength, 0, 0
	state.toSpawn = Sim.nightCount(state.night, math.max(1, count(state.players)))
	state.spawnEvery = Config.NightLength * 0.75 / state.toSpawn
	state.spawnIn = 2
	event(state, "phase", { phase = "night", storm = Sim.isStorm(state.night) })
end

local function finish(state, won, reason)
	state.phase, state.time = if won then "won" else "over", Config.EndScreen
	if state.operator then
		Sim.leaveLamp(state, state.operator)
	end
	state.creatures, state.toSpawn = {}, 0
	event(state, "finished", {
		won = won,
		reason = reason,
		nights = if won then Config.Nights else state.night - 1,
		kills = state.kills,
	})
end

local function endNight(state)
	event(state, "survived", { night = state.night, kills = state.nightKills, won = state.night >= Config.Nights })
	for _, creature in state.creatures do
		event(state, "burned", { x = creature.x, z = creature.z, kind = creature.kind })
	end
	state.creatures, state.toSpawn = {}, 0
	for id, player in state.players do
		if player.down then
			Sim.revive(state, id)
		end
	end
	if state.night >= Config.Nights then
		finish(state, true, "The ship followed your light home")
		return
	end
	state.night += 1
	state.phase, state.time = "day", Config.DayLength
	Sim.spawnItems(state)
	event(state, "phase", { phase = "day" })
end

local function stepBeam(state, dt)
	if state.aim then
		local speed = Config.BeamTurn + Config.WinchStep * state.upgrades.winch
		local turn = angleDifference(state.aim, state.yaw)
		state.yaw = (state.yaw + math.clamp(turn, -speed * dt, speed * dt)) % 360
	else
		state.yaw = (state.yaw + Config.BeamSweep * dt) % 360
	end
end

-- Yaw 0 looks along +Z, yaw 90 along +X
local function inBeam(state, creature)
	local dx, dz = creature.x - Island.Lighthouse.x, creature.z - Island.Lighthouse.z
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance < Config.BeamMinRange or distance > Config.BeamMaxRange then
		return false
	end
	local half = Config.BeamHalfWidth + Config.LensWidth * state.upgrades.lens + math.deg(math.atan(1.5 / distance))
	return math.abs(angleDifference(math.deg(math.atan2(dx, dz)), state.yaw)) <= half
end
Sim.inBeam = inBeam

local function findTarget(state, creature, ground)
	local best, bestDistance = nil, Config.Sight
	for _, player in state.players do
		-- Players high up in the tower are out of reach
		if not player.down and player.y < Island.height(player.x, player.z) + 14 then
			local dx, dz = player.x - creature.x, player.z - creature.z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		end
	end
	return best, bestDistance
end

local function stepCreature(state, creature, dt, lampLit)
	local info = Config.Creatures[creature.kind]
	local speed = info.speed * (if lampLit then 1 else Config.DarkSpeed)
	creature.lit, creature.hitting = false, false

	if lampLit and inBeam(state, creature) then
		local operator = state.operator and state.players[state.operator]
		local damage = Config.BeamDamage * (1 + Config.LensDamage * state.upgrades.lens)
		if operator and operator.class == "gunner" then
			damage *= 1.25
		end
		creature.lit = true
		speed *= 0.5
		hurtCreature(state, creature, damage * dt)
	end
	for _, flare in state.flares do
		if (flare.x - creature.x) ^ 2 + (flare.z - creature.z) ^ 2 < Config.FlareRadius ^ 2 then
			creature.lit = true
			speed *= 0.5
			hurtCreature(state, creature, Config.FlareDamage * dt)
		end
	end
	for _, player in state.players do
		if player.flash and not player.down then
			local dx, dz = creature.x - player.x, creature.z - player.z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < Config.FlashRange then
				local dot = if distance < 1 then 1 else (dx * player.lx + dz * player.lz) / distance
				if dot > math.cos(math.rad(Config.FlashAngle)) then
					creature.lit = true
					speed *= Config.FlashSlow
					hurtCreature(state, creature, Config.FlashDamage * dt)
				end
			end
		end
	end
	if creature.dead then
		return
	end

	local player, distance = findTarget(state, creature)
	local reach = 4 * info.scale + 1
	local tx, tz
	if player then
		tx, tz = player.x, player.z
	else
		tx, tz = Island.Generator.x, Island.Generator.z
		distance = math.sqrt((tx - creature.x) ^ 2 + (tz - creature.z) ^ 2)
		reach += 3
	end
	creature.cool = math.max(0, creature.cool - dt)
	if distance <= reach then
		creature.hitting = true
		if creature.cool <= 0 then
			creature.cool = Config.HitTime
			if player then
				player.hp -= info.damage
				player.sinceHit = 0
				event(state, "hit", { id = player.id, damage = info.damage })
				if player.hp <= 0 then
					Sim.goDown(state, player.id)
				end
			elseif state.fuel > 0 then
				state.fuel = math.max(0, state.fuel - Config.FuelPerHit * info.scale)
				event(state, "generatorHit")
			end
		end
		return
	end
	local step = math.min(speed * dt, distance)
	local dx, dz = (tx - creature.x) / distance, (tz - creature.z) / distance
	-- Slide around buildings, and never freeze inside one
	if Island.blocked(creature.x + dx * 2, creature.z + dz * 2, 1) and not Island.blocked(tx, tz, 1) then
		local side = if creature.id % 2 == 0 then 1 else -1
		dx, dz = dx * 0.25 - dz * side, dz * 0.25 + dx * side
	end
	creature.x += dx * step
	creature.z += dz * step
end

function Sim.step(state, dt)
	if next(state.players) == nil then
		return
	end
	stepBeam(state, dt)
	state.time -= dt

	for index = #state.flares, 1, -1 do
		state.flares[index].left -= dt
		if state.flares[index].left <= 0 then
			table.remove(state.flares, index)
		end
	end

	for id, player in state.players do
		if player.flash then
			player.battery = math.max(0, player.battery - Config.BatteryDrain * dt)
			if player.battery == 0 then
				player.flash = false
			end
		else
			player.battery = math.min(100, player.battery + Config.BatteryCharge * dt)
		end
		player.sinceHit += dt
		if not player.down and player.sinceHit > Config.RegenDelay then
			player.hp = math.min(Config.Health, player.hp + Config.Regen * dt)
		end
		if player.windLeft then
			player.windLeft -= dt
			if player.windLeft <= 0 then
				Sim.revive(state, id)
				player.sinceHit = 0
			end
		end
	end

	if state.phase == "day" then
		if state.time <= 0 then
			startNight(state)
		end
	elseif state.phase == "night" then
		state.fuel = math.max(0, state.fuel - Sim.drain(state) * dt)
		local lampLit = state.fuel > 0
		state.darkFor = if lampLit then 0 else state.darkFor + dt

		state.spawnIn -= dt
		if state.toSpawn > 0 and state.spawnIn <= 0 and #state.creatures < Config.MaxAlive then
			state.spawnIn = state.spawnEvery
			state.toSpawn -= 1
			spawnCreature(state)
		end
		for _, creature in state.creatures do
			stepCreature(state, creature, dt, lampLit)
		end
		for index = #state.creatures, 1, -1 do
			if state.creatures[index].dead then
				table.remove(state.creatures, index)
			end
		end

		local standing = false
		for _, player in state.players do
			if not player.down or player.windLeft then
				standing = true
			end
		end
		if not standing then
			finish(state, false, "Every keeper fell")
		elseif state.darkFor >= Config.DarkLimit then
			finish(state, false, "The light went out")
		elseif state.time <= 0 then
			endNight(state)
		end
	elseif state.time <= 0 then
		Sim.reset(state)
	end
end

function Sim.lampLit(state)
	return state.fuel > 0
end

return Sim
