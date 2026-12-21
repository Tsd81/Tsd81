-- Runs the built place file outside Studio with small stand-ins for Roblox services.
-- lune run tests/run.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local process = require("@lune/process")

local place = roblox.deserializePlace(fs.readFile("BerryHogs.rbxlx"))
local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. "  " .. tostring(detail or ""))
	end
end

-- Stand-ins ---------------------------------------------------------------
local function signal()
	local handlers = {}
	return {
		Connect = function(_, handler) table.insert(handlers, handler) end,
		fire = function(...) for _, handler in handlers do task.spawn(handler, ...) end end,
	}
end
local database, storeWorks = {}, true
local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for k, v in value do result[k] = copy(v) end
	return result
end
local store = {
	UpdateAsync = function(_, key, change)
		if not storeWorks then error("store is down") end
		local result = change(copy(database[key]))
		if result ~= nil then database[key] = copy(result) end
		return copy(result)
	end,
}
local prompts, sent, analytics, closing = {}, {}, {}, nil
local ownedPasses, restrictedUsers = {}, {}
local online = {}
local Players = place:GetService("Players")
local playerAdded, playerRemoving = signal(), signal()
roblox.implementProperty("Players", "PlayerAdded", function() return playerAdded end)
roblox.implementProperty("Players", "PlayerRemoving", function() return playerRemoving end)
roblox.implementMethod("Players", "GetPlayers", function() return {} end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, id) return online[id] end)
local kicked = {}
local characterAdded = signal()
roblox.implementProperty("Player", "CharacterAdded", function() return characterAdded end)
roblox.implementMethod("Model", "PivotTo", function(model, target) model.HumanoidRootPart.Position = target.Position end)
roblox.implementMethod("Instance", "WaitForChild", function(item, name) return item:FindFirstChild(name) end)
roblox.implementMethod("Player", "Kick", function(p, reason) kicked[p.Name] = reason end)
local Marketplace = {
	PromptGamePassPurchaseFinished = signal(),
	UserOwnsGamePassAsync = function(_, userId, id) return ownedPasses[userId .. ":" .. id] == true end,
	PromptProductPurchase = function(_, _, id) table.insert(prompts, id) end,
	PromptGamePassPurchase = function(_, _, id) table.insert(prompts, id) end,
}
local fakes = {
	Players = Players,
	MarketplaceService = Marketplace,
	DataStoreService = { GetDataStore = function() return store end },
	RunService = { IsStudio = function() return false end },
	PolicyService = { GetPolicyInfoForPlayerAsync = function(_, p) return { ArePaidRandomItemsRestricted = restrictedUsers[p.UserId] == true } end },
	AnalyticsService = {
		LogOnboardingFunnelStepEvent = function(_, _, step) table.insert(analytics, "step" .. step) end,
		LogCustomEvent = function(_, _, name) table.insert(analytics, name) end,
	},
}
roblox.implementMethod("RemoteEvent", "FireClient", function(event, player, ...)
	table.insert(sent, { event = event.Name, player = player, args = { ... } })
end)
task.delay(40, function()
	print("Tests took too long or stopped with an error")
	process.exit(1)
end)
local onInvoke
roblox.implementProperty("RemoteFunction", "OnServerInvoke", function() return onInvoke end, function(_, key, value)
	onInvoke = value or key
end)
local gameFake = setmetatable({ JobId = "server-1" }, {
	__index = function(_, key)
		if key == "GetService" then
			return function(_, name) return fakes[name] or place:GetService(name) end
		elseif key == "BindToClose" then
			return function(_, handler) closing = handler end
		end
		return place[key]
	end,
})

local loaded = {}
local environment
local function run(instance)
	local bytecode = luau.compile(instance.Source)
	return luau.load(bytecode, { debugName = instance.Name, environment = environment(instance) })()
end
local function requireInstance(instance)
	local name = instance:GetFullName()
	if loaded[name] == nil then loaded[name] = run(instance) end
	return loaded[name]
end
local SPEED = 10 -- game time runs faster than real time
local fastTask = {
	spawn = task.spawn,
	wait = function(seconds) return task.wait((seconds or 0) / SPEED) * SPEED end,
}
local FakeRandom = { new = function()
	return { NextInteger = function(_, low, high) return math.random(low, high) end }
end }
function environment(instance)
	local env = {
		game = gameFake, workspace = place:GetService("Workspace"), script = instance,
		require = requireInstance, task = fastTask, Random = FakeRandom,
		warn = function(...) print("WARN", ...) failed += 1 end,
	}
	for _, name in { "Instance", "Vector3", "Vector2", "CFrame", "Color3", "Enum", "UDim2", "UDim",
		"ColorSequence", "NumberSequence", "NumberRange" } do
		env[name] = roblox[name]
	end
	return env
end

math.randomseed(7)
local ReplicatedStorage = place:GetService("ReplicatedStorage")
local Config = requireInstance(ReplicatedStorage.Shared.Config)
local Logic = requireInstance(ReplicatedStorage.Shared.Logic)

-- Every script must at least compile, the client included --------------------
for _, item in place:GetDescendants() do
	if item:IsA("LuaSourceContainer") then
		local ok, problem = pcall(luau.compile, item.Source)
		check("compiles: " .. item.Name, ok, problem)
	end
end

-- Rules -----------------------------------------------------------------------
do
	local total = 0
	for _, rarity in Config.Rarities do total += rarity.weight end
	check("weights sum to 1000", total == 1000, total)
	for _, lucky in { false, true } do
		local sum, shown = 0, 0
		for _, chance in Logic.odds(lucky) do
			sum += chance
			shown += math.round(chance * 10000)
		end
		check("odds sum to 100%", math.abs(sum - 100) < 1e-9 and shown == 1000000, sum .. " " .. shown)
		local counts, rolls = {}, 300000
		for _ = 1, rolls do
			local r = Logic.rollRarity(math.random, lucky)
			counts[r] = (counts[r] or 0) + 1
		end
		for index, chance in Logic.odds(lucky) do
			local expected = chance / 100 * rolls
			check("real rolls match shown odds " .. index, math.abs((counts[index] or 0) - expected) < 5 * math.sqrt(expected) + 1, counts[index])
		end
	end

	local p = Logic.newProfile()
	check("two eggs affordable at start", Logic.hatch(p, math.random) ~= nil and Logic.hatch(p, math.random) ~= nil)
	check("third egg is refused without coins", Logic.hatch(p, math.random) == nil and p.coins == 0)

	p.units = {}
	for _ = 1, 3 do table.insert(p.units, { rarity = 2, level = 1 }) end
	check("one merge, one result", Logic.mergeAll(p) == 1 and #p.units == 1 and p.units[1].level == 2)
	p.units = {}
	for _ = 1, 9 do table.insert(p.units, { rarity = 1, level = 1 }) end
	check("merges chain", Logic.mergeAll(p) == 4 and #p.units == 1 and p.units[1].level == 3)
	p.units = {}
	for _ = 1, 3 do table.insert(p.units, { rarity = 1, level = Config.MaxLevel }) end
	check("max level does not merge", Logic.mergeAll(p) == 0 and #p.units == 3)

	p.units = {}
	for _ = 1, Config.MaxUnits do table.insert(p.units, { rarity = 1, level = 1 }) end
	p.coins = 1e6
	check("full plot refuses eggs", Logic.hatch(p, math.random) == nil and #p.units == Config.MaxUnits and p.coins == 1e6)
	check("full plot refuses a code", Logic.redeem(p, "BERRY") == nil and p.code == "")
	Logic.releaseWeakest(p)
	check("code works in any case", Logic.redeem(p, " berry ") == "BERRY")
	Logic.releaseWeakest(p)
	check("second code is refused", Logic.redeem(p, "SECRET") == nil)

	check("rebirth", Logic.rebirth(p) and #p.units == 1 and p.coins == Config.StartCoins and p.rebirths == 1)
	check("rebirth without coins is refused", not Logic.rebirth(p) and p.rebirths == 1)
	check("last hog cannot be released", Logic.releaseWeakest(p) == nil and #p.units == 1)
	check("after rebirth the player can earn", Logic.unitValue(p.units[1]) > 0)

	for day = 0, 10 do
		local seen = {}
		for _, skin in Logic.dailySkins(20000 + day) do
			check("daily skins are different", not seen[skin] and Config.Skins[skin] ~= nil)
			seen[skin] = true
		end
	end
	check("damaged save is repaired", #Logic.repair({ coins = "x", units = {} }).units == 1)
end

-- Balance: a player who sells every 20 seconds and buys what they can afford -----
do
	local times = {}
	for _ = 1, 300 do
		local p, seconds = Logic.newProfile(), 0
		while p.coins < Logic.rebirthCost(p) and seconds < 7200 do
			seconds += 20
			for _, unit in p.units do
				p.bag += Logic.unitValue(unit) * 20 / Config.DropInterval
				p.bagCount += 1
			end
			Logic.sell(p, false)
			while p.coins < Logic.rebirthCost(p) do
				if #p.units >= Config.MaxUnits and Logic.mergeAll(p) == 0 then Logic.releaseWeakest(p) end
				-- Stop buying once saving is clearly faster.
				if Logic.eggCost(p) > Logic.rebirthCost(p) * 0.12 or not Logic.hatch(p, math.random) then break end
				Logic.mergeAll(p)
			end
		end
		table.insert(times, seconds / 60)
	end
	table.sort(times)
	print(string.format("First rebirth, minutes: fast 10%% %.1f, median %.1f, slow 10%% %.1f", times[30], times[150], times[270]))
	check("first rebirth takes 4-7 minutes", times[150] >= 4 and times[150] <= 7, times[150])
	check("no player is stuck", times[300] < 20, times[300])
end

-- Real server script ------------------------------------------------------------
Config.Products[1].id, Config.Products[4].id, Config.Products[6].id, Config.Passes[2].id = 101, 104, 106, 202
local serverFolder = place:GetService("ServerScriptService").Server
run(serverFolder.Main)
local world = place:GetService("Workspace").World
check("six plots", #world.Plots:GetChildren() == 6)
for i, a in world.Plots:GetChildren() do
	for j, b in world.Plots:GetChildren() do
		if i < j then
			check("plots do not overlap", (a.Floor.CFrame.Position - b.Floor.CFrame.Position).Magnitude > 36 * math.sqrt(2))
		end
	end
	check("plot is on the island", a.Floor.CFrame.Position.Magnitude + 26 < 100)
	check("plot sign is visible", a.Floor.Sign.Label.Text ~= "")
end

local function join(id)
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Position = roblox.Vector3.new(500, 3, 500)
	root.Parent = character
	character.Parent = place:GetService("Workspace")
	local player = roblox.Instance.new("Player")
	player.Name = "Tester" .. id
	player.DisplayName = player.Name
	player.UserId = id
	player.Character = character
	online[id] = player
	player.Parent = Players
	playerAdded.fire(player)
	fastTask.wait(1)
	return player, root
end
local function leave(player)
	playerRemoving.fire(player)
	fastTask.wait(1)
	online[tonumber(string.sub(player.Name, 7))] = nil
	player.Parent = nil
end
local function act(player, ...)
	task.wait(0.16) -- the server limits how fast requests may come
	return onInvoke(player, ...)
end
local function lastState(player)
	for i = #sent, 1, -1 do
		if sent[i].event == "State" and sent[i].player == player then return sent[i].args[1] end
	end
	return nil
end
local function buy(id, productId, purchaseId)
	return Marketplace.ProcessReceipt({ PlayerId = id, ProductId = productId, PurchaseId = purchaseId })
end
local GRANTED = roblox.Enum.ProductPurchaseDecision.PurchaseGranted
local plot1 = world.Plots.Plot1

local a, rootA = join(1)
check("new player gets a state", lastState(a) ~= nil and lastState(a).coins == 25)
check("player is moved to the plot", (rootA.Position - plot1.Floor.CFrame.Position).Magnitude < 25, rootA.Position)
check("one starter hog stands on the plot", #plot1.Hogs:GetChildren() == 1)
local stand = plot1.Hogs:GetChildren()[1].Stand
check("hog stands above the floor", stand.CFrame.Position.Y > plot1.Floor.CFrame.Position.Y + 0.5, stand.CFrame.Position)
check("leaderstats exist", a:FindFirstChild("leaderstats") ~= nil)

-- berry -> pick up -> sell
rootA.Position = roblox.Vector3.new(300, 3, 300)
fastTask.wait(5)
local berries = plot1.Berries:GetChildren()
check("berries drop", #berries >= 1, #berries)
rootA.Position = berries[1].CFrame.Position
fastTask.wait(0.6)
check("berry is picked up", lastState(a).bagCount >= 1, lastState(a).bagCount)
local carried = lastState(a).bagValue
rootA.Position = roblox.Vector3.new(0, 3, 17)
fastTask.wait(0.6)
check("ring pays coins once", lastState(a).coins == 25 + carried and lastState(a).bagCount == 0, lastState(a).coins)

-- hatch
check("hatch works", act(a, "Hatch") == true)
check("fast repeat is refused", onInvoke(a, "Hatch") == false)
check("two hogs on the plot", #plot1.Hogs:GetChildren() == 2)

-- bad requests
check("unknown action", act(a, "GiveCoins", 1e9) == false)
check("bad code type", act(a, "Code", { 1 }) == false)
check("foreign skin", act(a, "EquipSkin", "Lava") == false)
check("bad skin type", act(a, "EquipSkin", 5) == false)
check("item without ID is not sold", act(a, "Buy", "Coins2500") == false and #prompts == 0)
check("item with ID opens the purchase", act(a, "Buy", "Coins500") == true and prompts[1] == 101)

-- purchases
fastTask.wait(0.5)
local before = lastState(a).coins
check("purchase is granted", buy(1, 101, "r1") == GRANTED)
check("the same receipt does not pay twice", buy(1, 101, "r1") == GRANTED)
fastTask.wait(0.6)
check("exactly 500 coins added", lastState(a).coins == before + 500, lastState(a).coins - before)
check("purchase is saved at once", database.player_1.data.receipts[1] == "r1")
check("unknown product is not confirmed", buy(1, 999, "r2") ~= GRANTED)
check("absent player is not confirmed", buy(77, 101, "r3") ~= GRANTED)
storeWorks = false
check("no confirmation while saving fails", buy(1, 104, "r4") ~= GRANTED)
storeWorks = true
check("retry is confirmed", buy(1, 104, "r4") == GRANTED)
fastTask.wait(0.6)
check("luck given once", lastState(a).luck > 850 and lastState(a).luck <= 900, lastState(a).luck)
check("skin purchase", buy(1, 106, "r5") == GRANTED)
fastTask.wait(0.5)
check("skin is worn", lastState(a).skin == "Cyber")
check("owned skin is not sold again", act(a, "Buy", "SkinCyber") == false)

check("code", act(a, "Code", "golden") == true and table.find(analytics, "Code_GOLDEN") ~= nil)

-- auto-collect pass bought during play
Marketplace.PromptGamePassPurchaseFinished.fire(a, 202, true)
rootA.Position = roblox.Vector3.new(300, 3, 300)
fastTask.wait(5)
check("auto-collect works from anywhere", lastState(a).bagCount > 0 and #plot1.Berries:GetChildren() == 0)

-- falling into the water
rootA.Position = roblox.Vector3.new(150, -20, 0)
fastTask.wait(0.6)
check("player is returned from the water", rootA.Position.Y > 0)

-- restricted region
restrictedUsers[2] = true
local b = join(2)
check("second player gets another plot", lastState(b).plot == 2)
check("restricted: no coins for sale", act(b, "Buy", "Coins500") == false and act(b, "Buy", "Luck") == false)
check("restricted: skins are for sale", act(b, "Buy", "SkinCyber") == true)

-- save, leave, return
fastTask.wait(0.5)
local coins, eggs = lastState(a).coins, lastState(a).totalEggs
leave(a)
check("plot is freed", #plot1.Hogs:GetChildren() == 0 and plot1.Floor.Sign.Label.Text == "Free plot")
check("lock is released", database.player_1.lock == nil)
local a2 = join(1)
check("progress returns", lastState(a2).coins >= coins and lastState(a2).totalEggs == eggs and lastState(a2).units == 3, lastState(a2).units)

-- a save that is open on another server must not be loaded
database.player_3 = { data = Logic.newProfile(), lock = { server = "server-2", time = os.time() } }
local c = join(3)
fastTask.wait(24)
check("save locked elsewhere: kicked, not overwritten", kicked[c.Name] ~= nil and database.player_3.lock.server == "server-2")

-- all plots taken
for id = 11, 14 do join(id) end
local extra = join(15)
check("seventh player is refused politely", kicked[extra.Name] ~= nil)

closing()
check("shutdown saves everyone", database.player_1.lock == nil and database.player_14.lock == nil)

print(passed .. " passed, " .. failed .. " failed")
process.exit(if failed == 0 then 0 else 1)
