-- Drives the real riding code on a made-up road: speed, curb, wall, ramp, wheelie, trick, car. lune run tests/ride.luau
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local L = require("./load")
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL", name, detail) end
end
local function signal()
	local list = {}
	return { Connect = function(_, f) table.insert(list, f) end, fire = function(...) for _, f in list do f(...) end end }
end

-- The world: ground height by place, one wall
local world = { height = function() return 0 end, wall = nil }
local function normalAt(x, z)
	local e = 0.05
	local dx = (world.height(x + e, z) - world.height(x - e, z)) / (2 * e)
	local dz = (world.height(x, z + e) - world.height(x, z - e)) / (2 * e)
	return V.new(-dx, 1, -dz).Unit
end
local camera = { FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720), CFrame = C.new() }
local workspace = { CurrentCamera = camera }
function workspace:Raycast(from, way)
	if math.abs(way.X) + math.abs(way.Z) < 0.001 then
		local y = world.height(from.X, from.Z)
		if from.Y >= y and from.Y + way.Y <= y then
			return { Position = V.new(from.X, y, from.Z), Normal = normalAt(from.X, from.Z) }
		end
	elseif world.wall and from.Z > world.wall and from.Z + way.Z <= world.wall then
		local part = (from.Z - world.wall) / -way.Z
		return { Position = from + way * part, Normal = V.new(0, 0, 1) }
	end
	return nil
end
local keys = {}
local uis = { InputBegan = signal(), InputEnded = signal(), InputChanged = signal(), GamepadDisconnected = signal() }
function uis:GetFocusedTextBox() return nil end
function uis:IsKeyDown(code) return keys[code.Name] == true end
function uis:IsMouseButtonPressed() return false end
local root = { AssemblyLinearVelocity = V.zero, AssemblyAngularVelocity = V.zero, Position = V.zero }
local character = {}
function character:FindFirstChild(name) return if name == "HumanoidRootPart" then root elseif name == "Head" then { Position = V.new(0, 5, 0) } else nil end
function character:FindFirstChildOfClass() return { ChangeState = function() end } end
function character:GetDescendants() return {} end
local scenery = { cars = {} }
local shared = setmetatable({}, { __index = function(_, k) return "shared/" .. k end })
local services = { UserInputService = uis, GuiService = { MenuIsOpen = false }, Players = { LocalPlayer = { Character = character } }, ReplicatedStorage = { Shared = shared } }
local bikes = {}
local V3 = {}
function bikes.info(key)
	V3[key] = V3[key] or {}
	if not next(V3[key]) then
		for k, v in L.load("Meshes/" .. key .. "/init") do V3[key][k] = if type(v) == "table" then V.new(v[1], v[2], v[3]) else v end
	end
	return V3[key]
end
local env = setmetatable({
	game = { GetService = function(_, name) return services[name] end }, workspace = workspace,
	script = { Parent = { Scenery = "Scenery" } },
	RaycastParams = { new = function() return {} end },
	require = function(item)
		if item == "Scenery" then return scenery end
		if item == "shared/Bikes" then return bikes end
		return L.load(string.sub(item, 8))
	end,
	math = math, table = table, string = string, os = os, task = require("@lune/task"), print = print, warn = print, error = error,
	pairs = pairs, ipairs = ipairs, next = next, type = type, typeof = roblox.typeof or typeof, tostring = tostring, tonumber = tonumber,
	setmetatable = setmetatable, pcall = pcall, select = select, assert = assert,
	Vector3 = V, Vector2 = roblox.Vector2, CFrame = C, Color3 = roblox.Color3, Enum = Enum, Instance = roblox.Instance,
}, { __index = roblox })
local source = fs.readFile("src/client/Ride.luau")
local Ride = luau.load(luau.compile(source), { debugName = "Ride", environment = env })()
Ride.connect()
local Logic, Config = L.load("Logic"), L.load("Config")
local sent = {}
Ride.send = function(name, value) table.insert(sent, { name, value }) end
local function got(name, value)
	for _, item in sent do if item[1] == name and (value == nil or item[2] == value) then return true end end
	return false
end

local hull, profile
local function start(key, up)
	table.clear(sent); table.clear(keys); table.clear(scenery.cars)
	world.height, world.wall = function() return 0 end, nil
	profile = Logic.newProfile()
	profile.vehicles[key] = Logic.newVehicle()
	profile.current, profile.passes = key, {}
	for _, u in Config.Upgrades do profile.vehicles[key].up[u.key] = if up then u.max else 0 end
	local r = math.max(bikes.info(key).rearRadius, 1.1)
	hull = { Parent = true, Align = {}, Size = V.new(r * 2, r * 2, r * 2), CFrame = C.new(0, r, 0), AssemblyLinearVelocity = V.zero, GetAttribute = function() return key end }
	setmetatable(hull, { __index = function(_, k) if k == "Position" then return hull.CFrame.Position end end })
	Ride.refresh(profile)
	Ride.done()
	Ride.start(hull, hull.CFrame)
end
local function tap(name) uis.InputBegan.fire({ KeyCode = Enum.KeyCode[name], UserInputType = Enum.UserInputType.Keyboard }, false) end
local low, high = 0, 0
local function run(seconds, each)
	low, high = math.huge, -math.huge
	for i = 1, math.floor(seconds * 60) do
		if each then each(i / 60) end
		Ride.step(1 / 60)
		Ride.look(1 / 60)
		local v = hull.AssemblyLinearVelocity - V.new(0, 90 / 60, 0)
		hull.AssemblyLinearVelocity = v
		local p = hull.Position + v / 60
		local r = hull.Size.Y / 2
		local floor = world.height(p.X, p.Z) + r
		if p.Y < floor then p = V.new(p.X, floor, p.Z); hull.AssemblyLinearVelocity = V.new(v.X, math.max(v.Y, 0), v.Z) end
		hull.CFrame = C.new(p)
		low, high = math.min(low, p.Y - floor), math.max(high, p.Y - floor)
		check("numbers stay real", p.X == p.X and p.Y == p.Y and p.Z == p.Z)
	end
end

for _, item in Config.Vehicles do
	start(item.key)
	keys.W = true
	run(25)
	check(item.key .. " reaches its real speed", Ride.kmh > item.speed * 0.93 and Ride.kmh < item.speed * 1.03, Ride.kmh .. " of " .. item.speed)
	check(item.key .. " stays on the road", high < 0.3, high)
	start(item.key, true)
	keys.W = true
	run(30)
	local goal = math.min(300, item.speed * 2)
	check(item.key .. " with all upgrades", Ride.kmh > goal * 0.93 and Ride.kmh < goal * 1.03, Ride.kmh .. " of " .. goal)
	keys.W, keys.S = false, true
	run(8)
	check(item.key .. " brakes to a stop", Ride.kmh < 14, Ride.kmh)
end

start("spark")
keys.W = true
world.height = function(_, z) return if z < -60 then 0.5 else 0 end
run(6)
check("rides up a curb", hull.Position.Z < -90 and not got("crash"), hull.Position.Z)

start("varg")
keys.W = true
world.wall = -300
run(8)
check("fast into a wall is a crash", got("crash", "wall"))
start("varg")
world.wall = -9
keys.W = true
run(3)
check("slowly into a wall is a stop", not got("crash") and hull.Position.Z > world.wall, hull.Position.Z)
keys.W, keys.S = false, true
run(2)
check("and it can roll back", hull.Position.Z > -2, hull.Position.Z)

start("yz250")
keys.W = true
world.height = function(_, z) return if z < -120 and z > -150 then (-120 - z) * 0.45 else 0 end
run(6)
check("a ramp makes the bike fly", high > 4, high)
check("and it lands well", not got("crash"), sent[1] and sent[1][2])

for _, item in Config.Vehicles do
	start(item.key)
	keys.W = true
	run(3)
	tap("LeftControl")
	local best, air, top = 0, 0, 0
	run(8, function()
		local s = Ride.mine and Ride.mine.state
		if s then
			keys.W = s.pitch < 60 -- on and off the gas, nothing else
			best = math.max(best, s.pitch)
			if s.pitch > 22 then air += 1 / 60 end
		end
	end)
	check(item.key .. " wheelie stays up after one press", best > 45 and air > 6.5 and not got("crash"), best .. " " .. air)
	tap("One")
	run(0.5)
	check(item.key .. " one press starts a trick", got("trick", "onehand") and Ride.trick == "onehand")
	run(1.5, function() keys.W = Ride.mine ~= nil and Ride.mine.state.pitch < 58 end)
	check(item.key .. " and it goes on", Ride.trick == "onehand")
	tap("Four")
	run(0.1)
	check(item.key .. " another key changes it", got("trick", "legout") and Ride.trick == "legout")
	tap("Four")
	run(0.1)
	check(item.key .. " the same key stops it", got("trick", "") and Ride.trick == "")
	local state = Ride.mine.state
	local from, fastest, last, seconds = state.pitch, 0, state.pitch, 0
	tap("LeftControl")
	keys.W = true
	run(3, function()
		if state.pitch > 0 then seconds += 1 / 60 end
		fastest = math.max(fastest, last - state.pitch); last = state.pitch
	end)
	check(item.key .. " Ctrl again brings the front down", state.pitch == 0 and not Ride.lifted and not got("crash"), state.pitch)
	check(item.key .. " smoothly", seconds > 0.35 and seconds < 1.8 and fastest * 60 < 155, seconds .. " s, fastest " .. fastest * 60)
	tap("LeftShift")
	run(1)
	check(item.key .. " Shift works too", state.pitch > 20, state.pitch)
	-- Turning on the rear wheel: leans over, a wide arc
	run(2, function() keys.W = state.pitch < 55 end)
	local yaw, tilt = state.yaw, 0
	keys.D = true
	run(2, function() keys.W = state.pitch < 55; tilt = math.max(tilt, math.abs(state.roll)) end)
	keys.D = false
	local turned = math.deg(yaw - state.yaw)
	check(item.key .. " turns right in a wheelie", turned > 5 and turned < 120 and state.pitch > 15, turned .. " degrees, pitch " .. state.pitch)
	if not bikes.info(item.key).track then check(item.key .. " by leaning", tilt > 25 and tilt < 42, tilt) end
end
start("xxx")
keys.W = true
run(3)
tap("RightControl")
run(16)
check("too much gas on the fender goes over backwards", got("crash", "loop"))
start("xxx")
keys.W = true
run(3)
tap("LeftControl")
run(1.5)
keys.W, keys.S = false, true
run(1.2)
check("the rear brake brings it down", Ride.mine.state.pitch < 9, Ride.mine.state.pitch)
-- A high wheelie tips to the side as one piece: the front wheel goes out over the road, not round its own axis
do
	local M = L.load("Motion")
	local s = M.new(0.7)
	s.pitch, s.roll = 60, 35
	local body = M.body(s, V.yAxis)
	local side = M.frame(s, V.yAxis).RightVector
	check("the front goes out to the side in a leaning wheelie", body.LookVector:Dot(side) > 0.45, body.LookVector:Dot(side))
	local pitch, roll, ahead = M.read(body)
	check("height and lean are read back right", math.abs(pitch - 60) < 0.5 and math.abs(roll - 35) < 0.5, pitch .. " " .. roll)
	check("so is the direction", ahead:Dot(V.new(-math.sin(0.7), 0, -math.cos(0.7))) > 0.999)
end
local seen = {}
Ride.seen = function(name) table.insert(seen, name) end
for _ = 1, 5 do Ride.view(); run(0.2) end
check("the camera button goes round all views", #seen == 5 and seen[5] == "NORMAL" and table.find(seen, "FIRST PERSON") ~= nil, table.concat(seen, ","))
Ride.arrest(1 / 60, 0.5)
check("the arrest camera takes over", Ride.slow == true)

start("mt07")
keys.W = true
run(4)
keys.W, keys.Q = false, true
run(0.6)
check("stoppie lifts the rear wheel", Ride.mine and Ride.mine.state.pitch < -20 and hull.Position.Y > hull.Size.Y / 2 + 1, hull.Position.Y)

start("falcon")
keys.W = true
scenery.cars[1] = { x = 0, z = -200, dx = 0, dz = 1, speed = 30 }
run(8)
check("a car in the way is a crash", got("crash", "car"))
start("falcon")
scenery.cars[1] = { x = 0, z = -6, dx = 1, dz = 0, speed = 30 }
run(1)
check("a standing bike is only pushed", not got("crash"))

start("grom")
keys.W = true
run(3)
keys.D = true
run(2)
check("D turns right", hull.Position.X > 5, hull.Position.X)
Ride.stop()
print(passed .. " checks passed, " .. failed .. " failed")
require("@lune/process").exit(if failed > 0 then 1 else 0)
