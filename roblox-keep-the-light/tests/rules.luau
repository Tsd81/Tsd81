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

H.finish()
