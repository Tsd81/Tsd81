-- Rules, island shape, packets and saves.
-- lune run tests/rules.luau
local H = require("./harness")
local luau = require("@lune/luau")
local check = H.check
local env = H.environment({})
local RS = H.place:GetService("ReplicatedStorage")
local Config, Island, Logic, Packet = env.require(RS.Shared.Config), env.require(RS.Shared.Island), env.require(RS.Shared.Logic), env.require(RS.Shared.Packet)
local Sim = env.require(H.place:GetService("ServerScriptService").Server.Sim)

for _, item in H.place:GetDescendants() do
	if item:IsA("LuaSourceContainer") then
		local ok, problem = pcall(luau.compile, item.Source)
		check("compiles " .. item.Name, ok, problem)
	end
end

local seed = 1
local function random()
	seed = seed * 16807 % 2147483647
	return seed / 2147483647
end

-- Island
check("lighthouse stands on level ground", math.abs(Island.height(Island.Lighthouse.x + 9, Island.Lighthouse.z) - Island.Lighthouse.h) < 0.01)
check("cottage stands on level ground", math.abs(Island.height(Island.Cottage.x + 12, Island.Cottage.z + 9) - Island.Cottage.h) < 0.01)
check("generator is reachable", not Island.blocked(Island.Generator.x, Island.Generator.z, 2))
check("dock starts at the shore", math.abs(Island.height(Island.Dock.x, Island.Dock.z) - 2.5) < 1.5, Island.height(Island.Dock.x, Island.Dock.z))
for _, path in Island.Paths do
	local worst = 0
	for step = 0, 40 do
		local t = step / 40
		worst = math.max(worst, Island.slope(path[1] + (path[3] - path[1]) * t, path[2] + (path[4] - path[2]) * t))
	end
	check("path can be walked", worst < 1.2, worst)
end

-- Packets
local yaw, list = Packet.read(Packet.write(271.5, { { id = 7, kind = 3, x = -101.25, z = 88.5, hp = 30, maxHp = 60, lit = true, hitting = false } }))
check("packet keeps its content", math.abs(yaw - 271.5) < 0.02 and list[1].id == 7 and list[1].kind == 3 and list[1].x == -101.25 and list[1].z == 88.5 and list[1].lit and not list[1].hitting and math.abs(list[1].hp - 0.5) < 0.01)
check("largest packet stays under 900 bytes", 3 + 8 * Config.MaxAlive < 900)

-- Saves and roles
local profile = Logic.newProfile()
check("cannot buy without shells", not Logic.chooseClass(profile, "medic") and profile.class == "keeper")
profile.shells = 260
check("buys a role once", Logic.chooseClass(profile, "medic") and profile.shells == 10 and Logic.chooseClass(profile, "keeper") and Logic.chooseClass(profile, "medic") and profile.shells == 10)
check("unknown role is refused", not Logic.chooseClass(profile, "hacker") and not Logic.chooseClass(profile, nil))
local repaired = Logic.repair({ shells = "many", class = "gunner", owned = {} })
check("broken save is repaired", repaired.shells == 0 and repaired.class == "keeper" and repaired.owned.keeper)

-- Basic actions
local state = Sim.new(random)
local a = Sim.addPlayer(state, 1, "keeper")
local function firstItem(kind)
	for id, item in state.items do
		if item.kind == kind then
			return id
		end
	end
	return nil
end
for _, item in state.items do
	check("item lies on dry land", Island.height(item.x, item.z) > 0.3, item.kind .. " " .. Island.height(item.x, item.z))
end
check("bag has a limit", Sim.pickup(state, 1, firstItem("oil")) and Sim.pickup(state, 1, firstItem("oil")) and not Sim.pickup(state, 1, firstItem("oil")) and Sim.pickup(state, 1, firstItem("wood")) and not Sim.pickup(state, 1, firstItem("wood")))
check("same item cannot be taken twice", not Sim.pickup(state, 1, 999999))
state.fuel = 20
check("loading fuel", Sim.loadFuel(state, 1) and state.fuel == 20 + 25 * 2 + 8 and a.oil == 0 and a.wood == 0, state.fuel)
check("empty hands load nothing", not Sim.loadFuel(state, 1))
a.oil, state.fuel = 2, 90
Sim.loadFuel(state, 1)
check("a full tank does not eat spare fuel", state.fuel == 100 and a.oil == 1, state.fuel)
a.oil = 0
check("upgrade needs scrap", not Sim.upgrade(state, "lens"))
state.scrap = 4
check("upgrade is paid", Sim.upgrade(state, "lens") and state.scrap == 0 and state.upgrades.lens == 1)
check("unknown upgrade is refused", not Sim.upgrade(state, "nope") and not Sim.upgrade(state, nil))

-- Lamp
local b = Sim.addPlayer(state, 2, "medic")
check("one keeper at the wheel", Sim.takeLamp(state, 1) and not Sim.takeLamp(state, 2))
Sim.aim(state, 2, 90)
check("only the operator aims", state.aim == state.yaw)
Sim.aim(state, 1, 0 / 0)
Sim.aim(state, 1, "x")
check("bad aim values are ignored", state.aim == state.yaw)
Sim.aim(state, 1, 90)
for _ = 1, 60 do Sim.step(state, 0.1) end
check("the lamp turns to the aim", math.abs(state.yaw - 90) < 0.1, state.yaw)
state.phase, state.time, state.fuel = "night", 50, 90
local target = { id = 5, kind = 1, x = Island.Lighthouse.x + 80, z = Island.Lighthouse.z, hp = 60, maxHp = 60, cool = 0 }
state.creatures = { target }
state.toSpawn = 0
for _ = 1, 12 do Sim.step(state, 0.1) end
check("the beam burns creatures", #state.creatures == 0 and state.kills == 1)
state.fuel, state.creatures = 0, { { id = 6, kind = 1, x = Island.Lighthouse.x + 80, z = Island.Lighthouse.z, hp = 60, maxHp = 60, cool = 0 } }
Sim.step(state, 0.1)
check("a dark lamp burns nothing", state.creatures[1].hp == 60)

-- Going down and helping up
state.fuel, state.creatures = 90, {}
b.x, b.z, b.y = 40, 0, Island.height(40, 0)
Sim.goDown(state, 1)
check("falling leaves the wheel", a.down and state.operator == nil and not a.windLeft)
check("the medic heals fully", Sim.revive(state, 1, 2) and a.hp == Config.Health and not a.down)
check("nobody revives themselves while down", (function() Sim.goDown(state, 2) return not Sim.revive(state, 2, 2) end)())
Sim.goDown(state, 1)
Sim.step(state, 0.1)
check("the run ends when everyone is down", state.phase == "over")
state.time = 0.05
Sim.step(state, 0.1)
check("a new run starts clean", state.phase == "day" and state.night == 1 and not a.down and not b.down and state.upgrades.lens == 0 and state.kills == 0)
Sim.removePlayer(state, 2)
state.phase, state.time, state.fuel, state.toSpawn = "night", 60, 90, 0
Sim.goDown(state, 1)
for _ = 1, 90 do Sim.step(state, 0.1) end
check("a lone keeper gets one second wind", state.phase == "night" and not a.down)
Sim.goDown(state, 1)
Sim.step(state, 0.1)
check("but only one", state.phase == "over")
Sim.reset(state)
state.phase, state.time, state.fuel, state.toSpawn = "night", 80, 0, 0
for _ = 1, 10 * Config.DarkLimit + 5 do Sim.step(state, 0.1) end
check("too long in the dark ends the run", state.phase == "over")

-- Special nights and dawn cards
local function night(key)
	Sim.reset(state)
	state.event, state.night, state.time, state.fuel = key, 5, 0.05, 100
	Sim.step(state, 0.1)
	state.toSpawn, state.events = 0, {}
end
local function kinds()
	local found = {}
	for _, creature in state.creatures do found[creature.kind] = (found[creature.kind] or 0) + 1 end
	return found
end
local function pass(seconds)
	for _ = 1, seconds * 10 do
		state.fuel, a.hp = 100, 100
		Sim.step(state, 0.1)
	end
end
a.x, a.z = Island.Lighthouse.x + 7, Island.Lighthouse.z
a.y = Island.GalleryHeight
night("giant")
pass(16)
check("the giant comes from the sea", kinds()[6] == 1)
Sim.takeLamp(state, 1)
local scrap = state.scrap
for _ = 1, 400 do
	local giant = state.creatures[1]
	if giant then Sim.aim(state, 1, math.deg(math.atan2(giant.x - Island.Lighthouse.x, giant.z - Island.Lighthouse.z))) end
	pass(0.1)
end
check("one keeper can burn the giant in 40 seconds", #state.creatures == 0 and state.scrap == scrap + Config.GiantReward.scrap)
night("siren")
state.fuel = 100
Config.BeamDamage = 0
pass(35)
Sim.takeLamp(state, 1)
local singing = 0
for _, creature in state.creatures do if creature.singing then singing += 1 end end
check("sirens stop at the waterline and sing", singing >= 2 and Island.height(state.creatures[1].x, state.creatures[1].z) < 4, singing)
Config.BeamDamage = 70
night("leak")
pass(21)
check("the tank leaks", state.leaking)
local fast = Sim.drain(state)
check("a leak burns fuel until patched", Sim.patch(state, 1) and Sim.drain(state) < fast and not Sim.patch(state, 1))
night("castaway")
pass(11)
check("a castaway calls", state.castaway ~= nil and Island.height(state.castaway.x, state.castaway.z) > 1)
check("take the hand once", Sim.guide(state, 1) and not Sim.guide(state, 1))
scrap = state.scrap
for _ = 1, 300 do
	local dx, dz = Island.Door.x - a.x, Island.Door.z - a.z
	if state.castaway then
		if (state.castaway.x - a.x) ^ 2 + (state.castaway.z - a.z) ^ 2 > 64 then a.x, a.z = state.castaway.x, state.castaway.z
		else
			local d = math.max(1, math.sqrt(dx * dx + dz * dz))
			a.x += dx / d * math.min(1, d)
			a.z += dz / d * math.min(1, d)
		end
	end
	pass(0.1)
end
check("the castaway is saved at the cottage", state.castaway == nil and state.scrap == scrap + Config.CastawayReward.scrap)
Sim.reset(state)
Sim.offerCards(state)
check("three different cards", #state.cards == 3 and state.cards[1] ~= state.cards[2] and state.cards[2] ~= state.cards[3] and state.cards[1] ~= state.cards[3])
state.cards[2] = Config.Cards[7]
check("bad votes are refused", not Sim.vote(state, 1, 4) and not Sim.vote(state, 1, 1.5) and not Sim.vote(state, 1, {}) and not Sim.vote(state, 9, 1))
Sim.vote(state, 1, 2)
Sim.step(state, 0.1)
check("the voted card works", state.cards == nil and Sim.bagSize(a) == Config.BagSize + 1)
for _, card in Config.Cards do Sim.takeCard(state, card) end
Sim.reset(state)
check("cards end with the run", Sim.bagSize(a) == Config.BagSize and state.mods.crowd == 1)
local seen = {}
for number = 1, 10 do
	seen[state.event] = (seen[state.event] or 0) + 1
	check("event exists", Config.Events[state.event] ~= nil)
	state.phase, state.time, state.toSpawn, state.fuel, state.creatures, state.schedule = "night", 0.05, 0, 100, {}, {}
	Sim.step(state, 0.1)
end
check("nights do not repeat before all came up", seen.swarm and seen.fog and seen.leak and seen.siren and seen.shades and seen.giant == 2)

-- A hundred days: chapters, checkpoints and the save
check("ten chapters fill the hundred days", #Config.Chapters * Config.ChapterLength == Config.Nights and Sim.chapter(1) == 1 and Sim.chapter(10) == 1 and Sim.chapter(11) == 2 and Sim.chapter(100) == 10)
for number = 2, 100 do
	check("nights never get easier by level", Sim.level(number) > Sim.level(number - 1))
	check("no night floods the sea", Sim.nightCount(number, 5) < 400)
end
local function skipNight()
	state.phase, state.time, state.toSpawn, state.fuel, state.creatures, state.schedule = "night", 0.05, 0, 100, {}, {}
	Sim.step(state, 0.1)
end
Sim.reset(state)
for _ = 1, 13 do skipNight() Sim.vote(state, 1, 1) Sim.step(state, 0.1) end
check("day 14 with a checkpoint on day 11", state.night == 14 and state.checkpoint.night == 11)
state.scrap = 500
Sim.upgrade(state, "lens")
local saved = Logic.repair({ run = { day = Sim.snapshot(state), checkpoint = state.checkpoint } })
local restored = Logic.savedRun(saved)
check("a save can be continued", restored.night == 14 and restored.checkpoint.night == 11 and restored.upgrades.lens == state.upgrades.lens)
local mods, taken = table.clone(state.mods), state.taken
Sim.reset(state, restored)
local same = true
for key, value in mods do same = same and math.abs(value - state.mods[key]) < 1e-6 end
check("cards survive the save", state.night == 14 and same and state.cards ~= nil)
state.phase, state.fuel, state.darkFor, state.toSpawn, state.time = "night", 0, 99, 0, 50
Sim.step(state, 0.1)
check("a lost night ends the run", state.phase == "over")
state.time = 0.01
Sim.step(state, 0.1)
check("and returns to the checkpoint", state.night == 11 and state.phase == "day" and state.checkpoint.night == 11)
check("broken saves are cleaned", Logic.savedRun(Logic.repair({ run = { day = { night = 1e9, scrap = -5, upgrades = { lens = 99 }, taken = { beam = 0 / 0, hack = 5 } } } })).night == 100 and Logic.savedRun(Logic.repair({ run = { day = "x" } })) == nil)
state.night = 100
skipNight()
check("a hundred nights win the game", state.phase == "won")
state.time = 0.01
Sim.step(state, 0.1)
check("after the rescue a new watch begins", state.night == 1 and state.phase == "day")
for _ = 1, 200 do
	Sim.offerCards(state)
	check("there are always three cards", #state.cards == 3)
	Sim.takeCard(state, state.cards[1])
end
for _, card in Config.Cards do check("card limits hold", state.taken[card.key] <= (card.max or 1e9)) end

-- Bought supplies
local stock = { flares = 1, breath = 2, crate = 2, anchor = 1 }
local shopState = Sim.new(random)
local buyer = Sim.addPlayer(shopState, 1, "keeper", nil, stock)
buyer.pocket = 2
check("the backpack adds two", Sim.bagSize(buyer) == Config.BagSize + 2)
check("no breath while standing", not Sim.breathe(shopState, 1) and stock.breath == 2)
check("a crate fills the tank", Sim.openCrate(shopState, 1) and shopState.fuel == Sim.tankSize(shopState) and shopState.scrap == Config.CrateScrap)
shopState.fuel = 10
check("one crate a day", not Sim.openCrate(shopState, 1) and stock.crate == 1)
shopState.night = 2
shopState.fuel = Sim.tankSize(shopState)
check("a crate is not wasted on a full tank", not Sim.openCrate(shopState, 1) and stock.crate == 1)
check("no anchor without a loss", not Sim.dropAnchor(shopState, 1) and stock.anchor == 1)
Sim.reset(shopState, { night = 27, fuel = 60, scrap = 9, upgrades = { lens = 2, tank = 1, winch = 0 }, taken = {}, checkpoint = { night = 21, fuel = 50, scrap = 1, upgrades = { lens = 1, tank = 0, winch = 0 }, taken = {} } })
local function lose()
	shopState.phase, shopState.fuel, shopState.darkFor, shopState.time, shopState.creatures = "night", 0, 99, 50, {}
	Sim.step(shopState, 0.1)
	shopState.time = 0.01
	Sim.step(shopState, 0.1)
end
lose()
check("a loss still goes back to day 21", shopState.night == 21 and shopState.lost.night == 27)
check("the anchor returns to day 27", Sim.dropAnchor(shopState, 1) and shopState.night == 27 and shopState.scrap == 9 and shopState.upgrades.lens == 2 and shopState.checkpoint.night == 21 and stock.anchor == 0)
stock.anchor = 1
lose()
check("a second loss can be anchored too", shopState.night == 21 and shopState.lost ~= nil)
shopState.time = 0
Sim.step(shopState, 0.1)
check("until dark", shopState.phase == "night" and shopState.lost == nil and not Sim.dropAnchor(shopState, 1) and stock.anchor == 1)
Sim.goDown(shopState, 1)
Sim.breathe(shopState, 1)
check("second breath", not buyer.down and buyer.hp == Config.Health and stock.breath == 1)
buyer.windUsed = true
Sim.goDown(shopState, 1)
Sim.step(shopState, 0.1)
check("the last breath saves the night by itself", shopState.phase == "night" and not buyer.down and stock.breath == 0)
buyer.windUsed = true
Sim.goDown(shopState, 1)
Sim.step(shopState, 0.1)
check("without one the night is lost", shopState.phase == "over")

-- What is sold
local keys = {}
for _, items in { Config.Passes, Config.Products } do
	for _, item in items do
		check("item is complete: " .. item.key, not keys[item.key] and item.price >= 1 and #item.info <= 52 and #item.name <= 50, #item.info)
		keys[item.key] = true
	end
end
local wallet = Logic.repair({ shells = 500, stock = { breath = -3, flares = 0 / 0, crate = 2.5 } })
check("broken supplies are cleaned", wallet.stock.breath == 0 and wallet.stock.flares == 0 and wallet.stock.crate == 2 and wallet.stock.anchor == 0)
for _, product in Config.Products do
	local before = wallet.shells + (wallet.stock[product.give] or 0)
	Logic.give(wallet, product)
	check("product gives what it says: " .. product.key, wallet.shells + (wallet.stock[product.give] or 0) == before + product.amount)
end
wallet.shells = 450
check("a colour costs shells once", Logic.chooseColor(wallet, "ice") and wallet.shells == 50 and Logic.chooseColor(wallet, "amber") and Logic.chooseColor(wallet, "ice") and wallet.shells == 50)
check("no colour without shells", not Logic.chooseColor(wallet, "crimson") and wallet.color == "ice")
check("the pass opens every colour", Logic.chooseColor(wallet, "crimson", true) and wallet.shells == 50)

H.finish()
