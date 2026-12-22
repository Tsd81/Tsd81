-- Runs the real server script against stand-ins: building the world, joining, prompts,
-- requests, purchases, saving. Also exports the parts for tests/preview.
-- lune run tests/server.luau
local H = require("./harness")
local fs = require("@lune/fs")
local task = require("@lune/task")
local roblox = H.roblox
local check = H.check
local RS = H.place:GetService("ReplicatedStorage")
local Workspace = H.place:GetService("Workspace")

for _, spec in {
	{ "ProximityPrompt", "Triggered" }, { "RemoteEvent", "OnServerEvent" }, { "Humanoid", "Died" },
	{ "Players", "PlayerAdded" }, { "Players", "PlayerRemoving" },
} do
	roblox.implementProperty(spec[1], spec[2], function(item)
		return (H.event(item, spec[2]))
	end)
end
local sent = {}
for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
	roblox.implementMethod(class, "FireClient", function(item, player, ...)
		table.insert(sent, { event = item.Name, player = player, args = { ... } })
	end)
	roblox.implementMethod(class, "FireAllClients", function(item, ...)
		table.insert(sent, { event = item.Name, args = { ... } })
	end)
end
roblox.implementMethod("Instance", "WaitForChild", function(item, name)
	return item:FindFirstChild(name)
end)
roblox.implementMethod("Model", "PivotTo", function(model, target)
	model.HumanoidRootPart.CFrame = target
end)
local writes, balls = 0, {}
roblox.implementMethod("Terrain", "Clear", function() end)
roblox.implementMethod("Terrain", "FillBlock", function() end)
roblox.implementMethod("Terrain", "FillBall", function(_, center, radius)
	table.insert(balls, { center.X, center.Y, center.Z, radius })
end)
roblox.implementMethod("Terrain", "WriteVoxelChannels", function(_, region, resolution, channels)
	writes += 1
	local size = region.Size / resolution
	local solid = channels.SolidMaterial
	check("terrain slice has the right size", #solid == size.X and #solid[1] == size.Y and #solid[1][1] == size.Z, tostring(size))
end)
local online = {}
roblox.implementMethod("Players", "GetPlayers", function() return {} end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, id) return online[id] end)
local database = {}
local prompted, analytics = {}, {}
local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for k, v in value do result[k] = copy(v) end
	return result
end
local owned = {}
local Marketplace = {
	PromptGamePassPurchaseFinished = H.signal(),
	UserOwnsGamePassAsync = function(_, _, id) return owned[id] == true end,
	PromptProductPurchase = function(_, _, id) table.insert(prompted, id) end,
	PromptGamePassPurchase = function(_, _, id) table.insert(prompted, id) end,
}
local loops = {}
local env = H.environment({
	MarketplaceService = Marketplace,
	DataStoreService = { GetDataStore = function() return { UpdateAsync = function(_, key, change)
		local result = change(copy(database[key]))
		if result ~= nil then database[key] = copy(result) end
		return copy(result)
	end } end },
	RunService = { IsStudio = function() return false end },
	AnalyticsService = { LogOnboardingFunnelStepEvent = function(_, _, step) table.insert(analytics, step) end },
}, {
	Random = { new = function() return { NextNumber = function() return math.random() end } end },
	warn = function(...) check("no warnings", false, table.concat({ ... }, " ")) end,
	task = { spawn = function(handler, ...)
		local thread = coroutine.create(handler)
		local ok, problem = coroutine.resume(thread, ...)
		check("background task runs", ok, problem)
		table.insert(loops, thread)
	end, wait = function(seconds) return coroutine.yield(seconds) end },
})
local Config = env.require(RS.Shared.Config)
local PRODUCT = {}
for index, product in Config.Products do PRODUCT[product.key] = product end
PRODUCT.shells200.id, PRODUCT.breath.id, PRODUCT.flares3.id = 555, 556, 557
for index, pass in Config.Passes do pass.id = 700 + index end
local script = H.place:GetService("ServerScriptService").Server.Main
env.run(script)
local mainLoop
for _, thread in loops do
	if coroutine.status(thread) == "suspended" and not mainLoop then mainLoop = thread end
end
local function step(times)
	for _ = 1, times or 1 do
		local ok, problem = coroutine.resume(mainLoop, 0.1)
		check("main loop runs", ok, problem)
	end
end
local island = Workspace.Island
local run = RS.Run
local Island = env.require(RS.Shared.Island)
check("terrain was written", writes > 0)

-- A player joins
local Players = H.place:GetService("Players")
local function join(id, name)
	local attributes = {}
	local player = { Name = name, DisplayName = name, UserId = id, Parent = Players, CharacterAdded = H.signal() }
	function player:SetAttribute(key, value) attributes[key] = value end
	function player:GetAttribute(key) return attributes[key] end
	function player:Kick(reason) check("nobody is kicked", false, reason) end
	-- A spare folder stands in for the real character
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = roblox.CFrame.new(20, Island.height(20, 20) + 3, 20)
	root.Parent = character
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = character
	character.Parent = Workspace
	player.Character = character
	return player, character, root, humanoid
end
local ana, body, root, humanoid = join(11, "Ana")
online[11] = ana
H.event(Players, "PlayerAdded").fire(ana)
step(2)
check("player got a torch", root:FindFirstChild("Torch") ~= nil)
check("state is published", run:GetAttribute("Phase") == "day" and run:GetAttribute("Fuel") == Config.StartFuel, run:GetAttribute("Fuel"))
check("walk speed is set", math.abs(humanoid.WalkSpeed - Config.WalkSpeed) < 0.01 or humanoid.WalkSpeed == Config.WalkSpeed, humanoid.WalkSpeed)
local itemsFolder = island.Items
check("items exist in the world", #itemsFolder:GetChildren() == Config.Items.wood + Config.Items.oil + Config.Items.scrap, #itemsFolder:GetChildren())

local function trigger(item, player)
	H.event(item, "Triggered").fire(player)
end
local function moveTo(position)
	root.CFrame = roblox.CFrame.new(position)
end
local function find(name)
	return island:FindFirstChild(name, true)
end
-- Pick up fuel, first from too far away
local wood
for _, holder in itemsFolder:GetChildren() do
	if holder.PrimaryPart:FindFirstChild("Pick").ObjectText == "Driftwood" then wood = holder break end
end
local pick = wood.PrimaryPart.Pick
moveTo(roblox.Vector3.new(-150, 40, -150))
trigger(pick, ana)
step()
check("cannot pick up from far away", ana:GetAttribute("wood") == 0)
moveTo(wood.PrimaryPart.CFrame.Position)
trigger(pick, ana)
step()
check("picks up driftwood", ana:GetAttribute("wood") == 1)
moveTo(find("Hopper").CFrame.Position + roblox.Vector3.new(3, 0, 0))
local before = run:GetAttribute("Fuel")
trigger(find("Load"), ana)
step()
check("fuel reaches the lamp", run:GetAttribute("Fuel") == before + Config.Fuel.wood and ana:GetAttribute("wood") == 0)

-- Climb, take the wheel, aim
moveTo(find("Door").CFrame.Position)
trigger(find("Climb"), ana)
check("climbing leads to the gallery", math.abs(root.CFrame.Position.Y - Island.GalleryHeight - 3) < 0.5, root.CFrame.Position.Y)
local flat = roblox.Vector3.new(root.CFrame.Position.X - Island.Lighthouse.x, 0, root.CFrame.Position.Z - Island.Lighthouse.z).Magnitude
check("and stands between rail and glass", flat > 6.5 and flat < 11, flat)
check("the wheel is within reach", (find("Console").CFrame.Position - root.CFrame.Position).Magnitude < 9, (find("Console").CFrame.Position - root.CFrame.Position).Magnitude)
trigger(find("TakeLamp"), ana)
local action = H.event(RS.Remotes.Action, "OnServerEvent")
action.fire(ana, "aim", 123)
step(60)
check("operator is published", run:GetAttribute("Operator") == 11 and humanoid.WalkSpeed == 0)
action.fire(ana, "leaveLamp")
step()
check("leaving the wheel", run:GetAttribute("Operator") == 0 and humanoid.WalkSpeed > 0)
moveTo(find("Hatch").CFrame.Position + roblox.Vector3.new(0, 3, 0))
trigger(find("ClimbDown"), ana)
check("climbing down lands on the ground", root.CFrame.Position.Y < Island.Lighthouse.h + 5)

-- Bad requests must not break anything
for _, bad in { "nope", 5, "upgrade", "class", "aim", "buy", "flare", "flash" } do
	action.fire(ana, bad, {})
	action.fire(ana, bad, nil)
end
action.fire(ana, "class", "medic")
step()
check("cannot take an unpaid role", ana:GetAttribute("class") == "keeper")

-- Purchase: rewarded once even if Roblox repeats the receipt
local grant = Marketplace.ProcessReceipt
local receipt = { PlayerId = 11, ProductId = 555, PurchaseId = "p1" }
check("purchase is granted", grant(receipt) == roblox.Enum.ProductPurchaseDecision.PurchaseGranted)
grant(receipt)
check("shells are given once and saved", database.player_11.data.shells == 200, database.player_11.data.shells)
check("unknown product is not granted", grant({ PlayerId = 11, ProductId = 1, PurchaseId = "p2" }) ~= roblox.Enum.ProductPurchaseDecision.PurchaseGranted)
action.fire(ana, "class", "stoker")
step()
check("buys a role with shells", ana:GetAttribute("class") == "stoker")
action.fire(ana, "buy", "shells200")
action.fire(ana, "buy", "shells1000")
check("shop opens only finished products", #prompted == 1 and prompted[1] == 555)
task.wait(1.1) -- a new second for the request limit
local carried = ana:GetAttribute("carriedFlares")
grant({ PlayerId = 11, ProductId = 557, PurchaseId = "p3" })
step()
check("bought flares are added", ana:GetAttribute("flares") == carried + 3 and database.player_11.data.stock.flares == 3)
for _ = 0, carried do action.fire(ana, "flare") end
step()
check("carried flares go first", ana:GetAttribute("flares") == 2 and ana:GetAttribute("carriedFlares") == 0)
-- A client can fake the event, so the pass is checked with Roblox
Marketplace.PromptGamePassPurchaseFinished.fire(ana, 702, false)
owned[702] = true
Marketplace.PromptGamePassPurchaseFinished.fire(ana, 702, true)
step()
check("the backpack pass works at once", ana:GetAttribute("pocket") == 2)
action.fire(ana, "color", "ice")
step()
owned[703] = true
Marketplace.PromptGamePassPurchaseFinished.fire(ana, 703, true)
action.fire(ana, "color", "ice")
action.fire(ana, "color", { 1 })
action.fire(ana, "use", "stock") action.fire(ana, "use", {}) action.fire(ana, "use", "anchor")

-- Second player, going down and being helped
local boris, body2, root2 = join(22, "Boris")
online[22] = boris
H.event(Players, "PlayerAdded").fire(boris)
step()
moveTo(roblox.Vector3.new(30, Island.height(30, 30) + 3, 30))
root2.CFrame = root.CFrame * roblox.CFrame.new(4, 0, 0)
local guard = 0
while run:GetAttribute("Phase") == "day" and guard < 2000 do guard += 1 step() end
check("night comes", run:GetAttribute("Phase") == "night")
H.event(humanoid, "Died").fire()
step()
check("a fallen player shows a sign", ana:GetAttribute("down") == true and root:FindFirstChild("Revive") ~= nil)
trigger(root.Revive, ana)
step()
check("cannot help yourself", ana:GetAttribute("down") == true)
trigger(root.Revive, boris)
step()
check("a friend helps up", ana:GetAttribute("down") == false and root:FindFirstChild("Revive") == nil)
H.event(humanoid, "Died").fire()
step()
grant({ PlayerId = 11, ProductId = 556, PurchaseId = "p4" })
step()
check("a bought breath works at once", ana:GetAttribute("down") == false and database.player_11.data.stock.breath == 0)
task.wait(1.1)
moveTo(find("Console").CFrame.Position)
trigger(find("TakeLamp"), ana)
step()
check("the light takes the keeper's colour", run:GetAttribute("LampColor") == "ice", run:GetAttribute("LampColor"))
action.fire(ana, "leaveLamp")
moveTo(roblox.Vector3.new(30, Island.height(30, 30) + 3, 30))
step()
check("and gives it back", run:GetAttribute("LampColor") == "amber")
local snapshots, monsters = 0, 0
sent = {}
step(200)
local Packet = env.require(RS.Shared.Packet)
for _, message in sent do
	if message.event == "Snapshot" then
		snapshots += 1
		local _, list = Packet.read(message.args[1])
		monsters = math.max(monsters, #list)
	end
end
check("creatures are sent to players", snapshots == 200 and monsters > 0, monsters)
moveTo(roblox.Vector3.new(400, 0, 0))
step()
check("nobody swims away", root.CFrame.Position.Magnitude < 100)

-- Leaving saves and frees the lock
H.event(Players, "PlayerRemoving").fire(ana)
check("leaving saves and unlocks", database.player_11.lock == nil and database.player_11.data.class == "stoker")
H.event(Players, "PlayerRemoving").fire(boris)
step(5)
-- The saved day comes back
database.player_11.data.run = { day = { night = 23, fuel = 80, scrap = 7, upgrades = { lens = 2 }, taken = { beam = 1 } }, checkpoint = { night = 21, scrap = 3 } }
H.event(Players, "PlayerAdded").fire(ana)
step()
check("the first keeper brings the saved day", run:GetAttribute("Night") == 23 and run:GetAttribute("Chapter") == 3 and run:GetAttribute("Upgrade_lens") == 2, run:GetAttribute("Night"))
H.event(Players, "PlayerAdded").fire(boris)
step()
action.fire(ana, "restart") action.fire(ana, "restart")
step()
check("a crew cannot be reset by one keeper", run:GetAttribute("Night") == 23)
guard = 0
while run:GetAttribute("Night") == 23 and guard < 4000 do
	guard += 1
	ana:SetAttribute("x", 1)
	step()
	if run:GetAttribute("Phase") == "over" then break end
end
H.event(Players, "PlayerRemoving").fire(ana)
local kept = database.player_11.data.run.day.night
check("the save follows the run", kept == 24 or kept == 21, kept)
H.event(Players, "PlayerRemoving").fire(boris)
H.event(Players, "PlayerAdded").fire(ana)
step()
check("the run continues after leaving", run:GetAttribute("Night") == kept, run:GetAttribute("Night"))
action.fire(ana, "restart")
step()
check("starting over asks first", run:GetAttribute("Night") == kept)
action.fire(ana, "restart")
step()
check("then starts from day 1", run:GetAttribute("Night") == 1)
H.event(Players, "PlayerRemoving").fire(ana)

local count = 0
local parts = {}
for _, item in island:GetDescendants() do
	if item:IsA("BasePart") then
		count += 1
		if item.Transparency < 1 then
			local c = item.CFrame
			local light = item:FindFirstChildWhichIsA("PointLight")
			table.insert(parts, {
				s = { item.Size.X, item.Size.Y, item.Size.Z }, m = { c:GetComponents() }, c = { item.Color.R, item.Color.G, item.Color.B },
				k = item.Shape.Name, t = item.Transparency, n = item.Material.Name, l = if light then { light.Range, light.Brightness, light.Color.R, light.Color.G, light.Color.B } else nil,
			})
		end
		local p = item.CFrame.Position
		check("part has a real position", p.X == p.X and p.Y == p.Y and p.Z == p.Z and math.abs(p.X) < 400, item:GetFullName())
	end
end
print("parts in the world: " .. count)
check("the world stays light enough for phones", count < 2500, count)

local grid = {}
for iz = 0, 212 do
	for ix = 0, 212 do
		local x, z = -212 + ix * 2, -212 + iz * 2
		local h = Island.height(x, z)
		table.insert(grid, { math.floor(h * 100) / 100, Island.material(x, z, h) })
	end
end
-- Creature poses for the preview
local creatures = {}
fs.writeFile("/tmp/ktl-world.json", require("@lune/serde").encode("json", { parts = parts, grid = grid, balls = balls, creatures = creatures }))
H.finish()
