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
	return Config.BagSize + player.mods.bag + player.pocket + (if player.class == "runner" then 1 else 0)
end

function Sim.speed(player)
	if player.down or player.operating then
		return 0
	end
	return Config.WalkSpeed + player.mods.speed + (if player.class == "runner" then 3 else 0) - weight(player) * Config.CarrySlow
end

function Sim.tankSize(state)
	return Config.TankSize + Config.TankStep * state.upgrades.tank
end

function Sim.isStorm(night)
	return night > 1 and night % Config.StormEvery == 0 or night % Config.GiantEvery == 0
end

-- How hard a night is. The first ten nights climb quickly, the next ninety slowly.
function Sim.level(night)
	return math.min(night, 10) + math.max(0, night - 10) * Config.LateLevel
end

function Sim.chapter(night)
	return math.clamp((night - 1) // Config.ChapterLength + 1, 1, #Config.Chapters)
end

function Sim.drain(state)
	local drain = Config.FuelDrain * (1 + Config.DrainGrowth * (Sim.level(state.night) - 1)) * state.mods.drain
	if state.leaking then
		drain *= Config.LeakDrain
	end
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
	local level = Sim.level(night)
	local waves = math.min(level, Config.CountLevels) + math.max(0, level - Config.CountLevels) * Config.LateCount
	local total = (Config.BaseCount + Config.CountPerNight * waves) * (1 + Config.CountPerPlayer * (players - 1))
	if players == 1 then
		total *= Config.SoloCount
	end
	return math.floor(if Sim.isStorm(night) then total * Config.StormCount else total)
end

local function resetPlayer(state, player)
	player.mods = state.mods
	player.wood, player.oil, player.scrap = 0, 0, 0
	player.flares = Config.StartFlares
	player.hp, player.down, player.operating = Config.Health, false, false
	player.battery, player.flash = 100, false
	player.sinceHit, player.windLeft, player.windUsed = 99, nil, false
end

-- Tonight's surprise: fixed on some nights, otherwise one that has not come up yet
local function chooseEvent(state)
	local fixed = Config.FixedEvents[state.night] or (state.night % Config.GiantEvery == 0 and "giant")
	if fixed then
		state.usedEvents[fixed] = true
		return fixed
	end
	local options, fresh = {}, {}
	for key, info in Config.Events do
		if info.random then
			table.insert(options, key)
			if not state.usedEvents[key] then
				table.insert(fresh, key)
			end
		end
	end
	if #fresh == 0 then -- all of them came up: start again
		fresh = options
		state.usedEvents = {}
	end
	local pool = fresh
	table.sort(pool)
	local key = pool[math.min(#pool, 1 + math.floor(state.random() * #pool))]
	state.usedEvents[key] = true
	return key
end

function Sim.offerCards(state)
	local pool, cards = {}, {}
	for _, card in Config.Cards do
		if (state.taken[card.key] or 0) < (card.max or math.huge) then
			table.insert(pool, card)
		end
	end
	for _ = 1, 3 do
		table.insert(cards, table.remove(pool, math.min(#pool, 1 + math.floor(state.random() * #pool))))
	end
	state.cards, state.votes, state.cardTime = cards, {}, Config.CardTime
end

function Sim.vote(state, id, choice)
	if state.cards and state.players[id] and (choice == 1 or choice == 2 or choice == 3) then
		state.votes[id] = choice
		return true
	end
	return false
end

function Sim.applyCard(state, card)
	state.mods[card.mod] = if card.add then state.mods[card.mod] + card.add else state.mods[card.mod] * card.times
	if card.mod2 then
		state.mods[card.mod2] *= card.times2
	end
end

function Sim.takeCard(state, card)
	state.taken[card.key] = (state.taken[card.key] or 0) + 1
	if card.mod then
		Sim.applyCard(state, card)
	elseif card.key == "scrap" then
		state.scrap += 10
	elseif card.key == "oil" then
		state.fuel = math.min(Sim.tankSize(state), state.fuel + 50)
	elseif card.key == "flares" then
		for _, player in state.players do
			player.flares = math.min(Config.MaxFlares, player.flares + 2)
		end
	end
	event(state, "card", { name = card.name, info = card.info })
end

function Sim.countVotes(state)
	local votes = { 0, 0, 0 }
	for id, choice in state.votes do
		if state.players[id] then
			votes[choice] += 1
		end
	end
	return votes
end

local function stepCards(state, dt)
	if not state.cards then
		return
	end
	state.cardTime -= dt
	local votes = Sim.countVotes(state)
	if state.cardTime > 0 and votes[1] + votes[2] + votes[3] < count(state.players) then
		return
	end
	local most, tied = math.max(votes[1], votes[2], votes[3]), {}
	for index = 1, 3 do
		if votes[index] == most then
			table.insert(tied, state.cards[index])
		end
	end
	state.cards = nil
	Sim.takeCard(state, tied[math.min(#tied, 1 + math.floor(state.random() * #tied))])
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

-- What is kept between visits: the day, the workbench, the cards and the stores
function Sim.snapshot(state)
	return {
		night = state.night,
		fuel = math.floor(state.fuel),
		scrap = state.scrap,
		upgrades = table.clone(state.upgrades),
		taken = table.clone(state.taken),
	}
end

-- Starts a run: from day 1, or from a saved day
function Sim.reset(state, saved)
	for id in state.items or {} do
		event(state, "itemGone", { id = id })
	end
	state.phase, state.night, state.time = "day", 1, Config.FirstDay
	state.taken = {}
	state.fuel, state.scrap, state.darkFor = Config.StartFuel, 0, 0
	state.upgrades = { lens = 0, tank = 0, winch = 0 }
	state.yaw, state.aim = 0, nil
	state.creatures, state.items, state.flares = {}, {}, {}
	state.toSpawn, state.spawnIn, state.kills, state.nightKills = 0, 0, 0, 0
	state.mods = { beam = 1, width = 0, speed = 0, bag = 0, armor = 1, drain = 1, battery = 1, crowd = 1, shells = 1 }
	state.cards, state.votes, state.cardTime = nil, {}, 0
	state.usedEvents, state.schedule, state.leaking, state.castaway = {}, {}, false, nil
	state.lost, state.crateDay = nil, nil
	if saved then
		state.night, state.scrap = saved.night, saved.scrap
		state.upgrades = table.clone(saved.upgrades)
		state.taken = table.clone(saved.taken)
		for _, card in Config.Cards do
			for _ = 1, if card.mod then state.taken[card.key] or 0 else 0 do
				Sim.applyCard(state, card)
			end
		end
		state.fuel = math.max(Config.StartFuel, math.min(saved.fuel, Sim.tankSize(state)))
	end
	state.checkpoint = if saved and saved.checkpoint then saved.checkpoint else Sim.snapshot(state)
	state.dawn = Sim.snapshot(state)
	state.event = chooseEvent(state)
	for _, player in state.players do
		resetPlayer(state, player)
		event(state, "revived", { id = player.id })
	end
	if saved and saved.night > 1 then
		Sim.offerCards(state) -- the save is made before the dawn vote
	end
	Sim.spawnItems(state)
	event(state, "phase", { phase = "day" })
end

-- stock: bought supplies. It is the table from the player's save, so using one is saved too.
function Sim.addPlayer(state, id, class, saved, stock)
	if next(state.players) == nil then
		Sim.reset(state, saved)
	end
	local player = { id = id, class = class or "keeper", x = 0, y = 0, z = 0, lx = 0, lz = 1, pocket = 0, stock = stock or { flares = 0, breath = 0, crate = 0, anchor = 0 } }
	resetPlayer(state, player)
	state.players[id] = player
	return player
end

function Sim.removePlayer(state, id)
	if state.operator == id then
		Sim.leaveLamp(state, id)
	end
	state.players[id] = nil
	state.votes[id] = nil
	if state.castaway and state.castaway.with == id then
		state.castaway.with = nil
	end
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
	if not player or player.down or player.operating or player.flares + player.stock.flares < 1 then
		return false
	end
	if player.flares > 0 then
		player.flares -= 1
	else
		player.stock.flares -= 1
	end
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

-- Supplies: each one is taken only when it really does something
function Sim.breathe(state, id)
	local player = state.players[id]
	if not player or not player.down or player.stock.breath < 1 then
		return false, "Keep it for when you fall"
	end
	player.stock.breath -= 1
	Sim.revive(state, id)
	player.hp = Config.Health
	event(state, "breath", { id = id })
	return true
end

function Sim.openCrate(state, id)
	local player = state.players[id]
	if not player or player.stock.crate < 1 or player.down or (state.phase ~= "day" and state.phase ~= "night") then
		return false, "You cannot open it now"
	elseif state.crateDay == state.night then
		return false, "The crew already opened a crate today"
	elseif state.fuel >= Sim.tankSize(state) - 1 then
		return false, "The tank is full. Keep the crate for later"
	end
	player.stock.crate -= 1
	state.crateDay = state.night
	state.fuel = Sim.tankSize(state)
	state.scrap += Config.CrateScrap
	event(state, "crate", { id = id })
	return true
end

-- After a loss the crew wakes at the checkpoint. Until dark, an Anchor takes it back to the day it lost.
function Sim.dropAnchor(state, id)
	local player = state.players[id]
	if not player or player.stock.anchor < 1 then
		return false
	elseif not state.lost or state.phase ~= "day" then
		return false, "Use it on the morning after a lost night"
	end
	player.stock.anchor -= 1
	local saved = state.lost
	saved.checkpoint = state.checkpoint
	Sim.reset(state, saved)
	event(state, "anchor", { id = id })
	event(state, "dawn")
	return true
end

function Sim.patch(state, id)
	local player = state.players[id]
	if state.leaking and player and not player.down then
		state.leaking = false
		event(state, "patched", { id = id })
		return true
	end
	return false
end

function Sim.guide(state, id)
	local player = state.players[id]
	if state.castaway and player and not player.down and not state.castaway.with then
		state.castaway.with = id
		return true
	end
	return false
end

-- Simulation ---------------------------------------------------------------
local function hurtCreature(state, creature, amount)
	creature.hp -= amount
	if creature.hp <= 0 and not creature.dead then
		creature.dead = true
		state.kills += 1
		state.nightKills += 1
		event(state, "burned", { x = creature.x, z = creature.z, kind = creature.kind })
		if Config.Creatures[creature.kind].boss then
			state.scrap += Config.GiantReward.scrap
			event(state, "giantDown")
		end
	end
end

local function spawnCreature(state, forced)
	local tonight = Config.Events[state.event]
	local kind = forced or tonight.only or 1
	for index = #Config.Creatures, 2, -1 do
		local option = Config.Creatures[index]
		if not forced and not tonight.only and state.night >= option.from and state.random() < option.share then
			kind = index
			break
		end
	end
	local chapter = Config.Chapters[Sim.chapter(state.night)]
	local common = chapter.more
	if common and not forced and not tonight.only and state.random() < (chapter.share or Config.ChapterShare) then
		kind = common
	end
	local info = Config.Creatures[kind]
	local angle = state.random() * math.pi * 2
	if info.boss then
		angle = math.rad(20 + 50 * state.random()) -- the beaches, where everybody sees it
	elseif info.sings then
		angle = math.rad(-25 + 140 * state.random())
	end
	local x, z = Island.shore(angle, if info.boss then -12 else -5)
	local hp = info.hp * (if forced then 1 else tonight.hp or 1) * (1 + Config.HealthGrowth * (Sim.level(state.night) - 1)) * (1 + Config.HealthPerPlayer * math.max(0, count(state.players) - 1))
	table.insert(state.creatures, { id = newId(state), kind = kind, x = x, z = z, hp = hp, maxHp = hp, cool = 0 })
end

local function startNight(state)
	state.phase, state.time, state.darkFor, state.nightKills = "night", Config.NightLength, 0, 0
	state.lost = nil
	local tonight = Config.Events[state.event]
	state.toSpawn = math.max(1, math.floor(Sim.nightCount(state.night, math.max(1, count(state.players))) * (tonight.count or 1) * state.mods.crowd))
	state.schedule, state.leaking, state.castaway = {}, false, nil
	if state.event == "siren" then
		for _, at in Config.SirenTimes do
			table.insert(state.schedule, { at = at, kind = 4 })
		end
	elseif state.event == "giant" then
		table.insert(state.schedule, { at = Config.GiantTime, kind = 6 })
	elseif state.event == "castaway" then
		table.insert(state.schedule, { at = Config.CastawayTime, castaway = true })
	elseif state.event == "leak" then
		for _, at in Config.LeakTimes do
			table.insert(state.schedule, { at = at, leak = true })
		end
	end
	state.spawnEvery = Config.NightLength * 0.75 / state.toSpawn
	state.spawnIn = 2
	event(state, "phase", { phase = "night", storm = Sim.isStorm(state.night), event = state.event })
end

local function finish(state, won, reason)
	state.phase, state.time = if won then "won" else "over", Config.EndScreen
	if state.operator then
		Sim.leaveLamp(state, state.operator)
	end
	state.creatures, state.toSpawn = {}, 0
	state.schedule, state.leaking, state.castaway, state.cards = {}, false, nil, nil
	event(state, "finished", {
		won = won,
		reason = reason,
		nights = if won then Config.Nights else state.night - 1,
		kills = state.kills,
		back = if won then 1 else state.checkpoint.night,
	})
end

local function endNight(state)
	event(state, "survived", { night = state.night, kills = state.nightKills, won = state.night >= Config.Nights, bonus = state.mods.shells })
	for _, creature in state.creatures do
		event(state, "burned", { x = creature.x, z = creature.z, kind = creature.kind })
	end
	state.creatures, state.toSpawn = {}, 0
	if state.castaway then
		event(state, "castawayLost")
	end
	state.schedule, state.leaking, state.castaway = {}, false, nil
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
	state.event = chooseEvent(state)
	if state.night % Config.ChapterLength == 1 then
		state.checkpoint = Sim.snapshot(state)
		event(state, "chapter", { number = Sim.chapter(state.night) })
	end
	state.dawn = Sim.snapshot(state)
	event(state, "dawn")
	Sim.offerCards(state)
	Sim.spawnItems(state)
	event(state, "phase", { phase = "day" })
end

local function stepBeam(state, dt)
	if state.aim then
		local speed = Config.BeamTurn + Config.WinchStep * state.upgrades.winch
		local pull = 1
		for _, creature in state.creatures do
			if creature.singing then
				pull *= Config.SirenPull
			end
		end
		speed *= math.max(Config.SirenLimit, pull)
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
	local half = Config.BeamHalfWidth + Config.LensWidth * math.min(3, state.upgrades.lens) + state.mods.width + math.deg(math.atan(1.5 * Config.Creatures[creature.kind].scale / distance))
	return math.abs(angleDifference(math.deg(math.atan2(dx, dz)), state.yaw)) <= half
end
Sim.inBeam = inBeam

local function findTarget(state, creature)
	local best, bestDistance = nil, if Config.Creatures[creature.kind].boss then Config.BossSight else Config.Sight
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
		local damage = Config.BeamDamage * state.mods.beam * (1 + Config.LensDamage * state.upgrades.lens)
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
					if not info.boss then
						speed *= Config.FlashSlow
					end
					hurtCreature(state, creature, Config.FlashDamage * dt)
				end
			end
		end
	end
	if creature.dead then
		return
	end

	if info.sings and Island.height(creature.x, creature.z) > 0.8 then
		creature.singing, creature.hitting = true, true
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
				player.hp -= info.damage * state.mods.armor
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

local function stepSchedule(state)
	for index = #state.schedule, 1, -1 do
		local entry = state.schedule[index]
		if state.time <= entry.at then
			table.remove(state.schedule, index)
			if entry.kind then
				spawnCreature(state, entry.kind)
				event(state, "arrived", { kind = entry.kind })
			elseif entry.leak then
				state.leaking = true
				event(state, "leak")
			else
				local x, z = Island.shore(math.rad(15 + 70 * state.random()), 2.5)
				state.castaway = { id = newId(state), kind = 7, x = x, z = z, hp = 1, maxHp = 1 }
				event(state, "castaway")
			end
		end
	end
end

-- The castaway walks behind whoever took their hand
local function stepCastaway(state, dt)
	local castaway = state.castaway
	if not castaway then
		return
	end
	local guide = castaway.with and state.players[castaway.with]
	if not guide or guide.down then
		castaway.with = nil
		return
	end
	local dx, dz = guide.x - castaway.x, guide.z - castaway.z
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance > 5 then
		local step = math.min(Config.Creatures[7].speed * dt, distance - 5)
		castaway.x += dx / distance * step
		castaway.z += dz / distance * step
	end
	if (castaway.x - Island.Door.x) ^ 2 + (castaway.z - Island.Door.z) ^ 2 < 14 ^ 2 then
		state.castaway = nil
		state.scrap += Config.CastawayReward.scrap
		event(state, "castawaySaved", { by = guide.id })
	end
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
			player.battery = math.max(0, player.battery - Config.BatteryDrain * state.mods.battery * dt)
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
		stepCards(state, dt)
		if state.time <= 0 then
			startNight(state)
		end
	elseif state.phase == "night" then
		state.fuel = math.max(0, state.fuel - Sim.drain(state) * dt)
		local lampLit = state.fuel > 0
		state.darkFor = if lampLit then 0 else state.darkFor + dt

		stepSchedule(state)
		stepCastaway(state, dt)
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
			-- Nobody is left to help: a saved Second Breath works by itself
			for id in state.players do
				standing = standing or Sim.breathe(state, id)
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
		local back = if state.phase == "won" then nil else state.checkpoint
		local lost = if back and state.dawn.night > back.night then state.dawn else nil
		Sim.reset(state, back)
		state.lost = lost
	end
end

function Sim.lampLit(state)
	return state.fuel > 0
end

return Sim
