-- Runs the real server against stand-ins: world, joining, riding for money, shops, codes, police, saving, Robux.
-- lune run tests/server.luau
local H = require("./harness")
local roblox, check = H.roblox, H.check
local V, C, A = roblox.Vector3, roblox.CFrame, roblox.CFrame.Angles
local RS, Workspace = H.place:GetService("ReplicatedStorage"), H.place:GetService("Workspace")

roblox.implementProperty("RemoteEvent", "OnServerEvent", function(item) return H.event(item, "OnServerEvent") end)
roblox.implementProperty("Humanoid", "Died", function(item) return H.event(item, "Died") end)
roblox.implementProperty("Instance", "DescendantAdded", function(item) return H.event(item, "DescendantAdded") end)
H.keep("BasePart", "AssemblyLinearVelocity", V.zero)
H.keep("BasePart", "CollisionGroup", "Default")
H.keep("Humanoid", "PlatformStand", false)
H.keep("Humanoid", "Health", 100)
local sent = {}
local classes = { "RemoteEvent", "UnreliableRemoteEvent" }
for _, class in classes do
	roblox.implementMethod(class, "FireClient", function(item, player, ...) table.insert(sent, { event = item.Name, player = player, args = { ... } }) end)
	roblox.implementMethod(class, "FireAllClients", function(item, ...) table.insert(sent, { event = item.Name, args = { ... } }) end)
end
roblox.implementMethod("Instance", "WaitForChild", function(item, name) return item:FindFirstChild(name) end)
roblox.implementMethod("Humanoid", "ChangeState", function() end)
roblox.implementMethod("BasePart", "SetNetworkOwner", function() end)
local voxels = 0
roblox.implementMethod("Terrain", "WriteVoxels", function(_, region, cell, materials, fill)
	voxels += 1
	local size = region.Size / cell
	check("terrain slice has the right size", #materials == size.X and #fill[1] == size.Y and #fill[1][1] == size.Z, tostring(size))
end)

-- Time and waiting threads
local now = 1000
local waiting = {}
local function start(handler, ...)
	local thread = if type(handler) == "thread" then handler else coroutine.create(handler)
	local ok, wait = coroutine.resume(thread, ...)
	check("background work runs", ok, wait)
	if ok and coroutine.status(thread) == "suspended" then table.insert(waiting, { thread = thread, at = now + (tonumber(wait) or 0) }) end
	return thread
end
local fakeTask = { spawn = start, wait = function(s) coroutine.yield(s or 0.03); return s or 0.03 end }
function fakeTask.delay(seconds, handler, ...)
	local args = { ... }
	table.insert(waiting, { thread = coroutine.create(function() handler(table.unpack(args)) end), at = now + seconds })
end
local function due()
	for index = #waiting, 1, -1 do
		local item = waiting[index]
		if item and item.at <= now then
			table.remove(waiting, index)
			start(item.thread)
		end
	end
end
local heartbeat = H.signal()
local fakeOs = setmetatable({ clock = function() return now end, time = function() return math.floor(now) + 1700000000 end }, { __index = os })
local ground = { hit = true, slope = 0 }
local marks = {}
local space = setmetatable({}, { __index = function(_, key)
	if key == "SetAttribute" then return function(_, name, value) marks[name] = value end end
	if key == "GetAttribute" then return function(_, name) return marks[name] end end
	if key == "Raycast" then
		return function(_, from, way)
			if ground.hit and from.Y >= 0 and from.Y + way.Y <= 0 then
				return { Position = V.new(from.X, 0, from.Z), Normal = V.yAxis }
			end
			return nil
		end
	elseif key == "GetServerTimeNow" then
		return function() return now end
	elseif key == "Terrain" then
		return Workspace.Terrain
	end
	return Workspace[key]
end })
local database, broken = {}, false
local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for k, v in value do result[k] = copy(v) end
	return result
end
local owned, online, players = {}, {}, H.place:GetService("Players")
local Market = { PromptGamePassPurchaseFinished = H.signal(), UserOwnsGamePassAsync = function(_, _, id) return owned[id] == true end }
local People = setmetatable({ PlayerAdded = H.signal(), PlayerRemoving = H.signal(), GetPlayers = function() return {} end, GetPlayerByUserId = function(_, id) return online[id] end }, { __index = players })
local groups = {}
local env = H.environment({
	Workspace = space, Players = People, MarketplaceService = Market,
	PhysicsService = { RegisterCollisionGroup = function(_, name) groups[name] = true end, CollisionGroupSetCollidable = function(_, a, b) check("collision groups exist", (groups[a] or a == "Default") and (groups[b] or b == "Default")) end },
	RunService = { Heartbeat = heartbeat, IsStudio = function() return false end },
	AnalyticsService = { LogOnboardingFunnelStepEvent = function() end },
	AssetService = {}, EncodingService = {},
	CollectionService = { AddTag = function() end },
	DataStoreService = { GetDataStore = function() return { UpdateAsync = function(_, key, change)
		if broken then error("the store is down") end
		local result = change(copy(database[key]))
		if result ~= nil then database[key] = copy(result) end
		return copy(result)
	end } end },
}, {
	task = fakeTask, os = fakeOs,
	warn = function(...) check("no warnings", false, table.concat({ ... }, " ")) end,
	RaycastParams = { new = function() return {} end },
	Random = { new = function() return { NextNumber = function(_, a, b) a, b = a or 0, b or 1; return a + math.random() * (b - a) end, NextInteger = function(_, a, b) return math.random(a, b) end } end },
}, {
	-- Parts must be children of the real workspace, not of the stand-in
	Main = function(s) return (s:gsub("bikesFolder%.Parent = workspace", "bikesFolder.Parent = game.Workspace"):gsub("stats%.Parent = player", "player.folder = stats")) end,
	World = function(s) return (s:gsub("city%.Parent = workspace", "city.Parent = game.Workspace")) end,
})
local Config = env.require(RS.Shared.Config)
for index, product in Config.Products do product.id = 500 + index end
for index, pass in Config.Passes do pass.id = 700 + index end
start(function() env.run(H.place:GetService("ServerScriptService").Server.Main) end)
for _ = 1, 100 do now += 1; due() end
local Logic, CityMap = env.require(RS.Shared.Logic), env.require(RS.Shared.CityMap)
local Police = env.require(H.place:GetService("ServerScriptService").Server.Police)
local remotes = RS:FindFirstChild("Remotes")
check("the server finished starting", remotes ~= nil)
check("hills were written", voxels > 0)
check("the city is there", #Workspace.City:GetDescendants() > 1000, #Workspace.City:GetDescendants())
print("parts in the city", #Workspace.City:GetDescendants())

local function join(id, name)
	local attributes = {}
	local player = { Name = name, UserId = id, Parent = players, CharacterAdded = H.signal(), HasAppearanceLoaded = function() return true end }
	function player:SetAttribute(key, value) attributes[key] = value end
	function player:GetAttribute(key) return attributes[key] end
	function player:FindFirstChild() return player.folder end
	function player:Kick(reason) player.kicked = reason end
	function player:LoadCharacter() player.CharacterAdded.fire(player.Character) end
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name, root.CFrame, root.Parent = "HumanoidRootPart", C.new(0, 3, 0), character
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = character
	character.Parent = Workspace
	player.Character = character
	online[id] = player
	return player, root
end
local ana, root = join(11, "Ana")
start(function() People.PlayerAdded.fire(ana) end)
local function last(event, kind, player)
	for index = #sent, 1, -1 do
		local item = sent[index]
		if item.event == event and (not player or item.player == player) and (kind == nil or item.args[1] == kind) then return item.args end
	end
	return nil
end
local action = H.event(remotes.Action, "OnServerEvent")
local function ask(player, ...)
	now += 0.5
	table.clear(sent)
	action.fire(player, ...)
end
local function profile() return last("Profile", nil, ana)[1] end
local bikes = Workspace.Bikes
local function hull() return bikes:FindFirstChild("Hull11") end
check("the player starts on foot", hull() == nil and last("Effect", "walk", ana) ~= nil and last("Effect", "ride", ana) == nil)
check("in front of the dealership on foot", math.abs(root.CFrame.Position.X - CityMap.Spawn.x) < 60 and math.abs(root.CFrame.Position.Z - CityMap.Spawn.z) < 5, tostring(root.CFrame.Position))
local cashAtStart = profile().cash
ask(ana, "choose", Config.Starter)
check("the menu takes out the starter bike", hull() and hull():GetAttribute("Key") == Config.Starter and hull():GetAttribute("Riding") == true)
check("in front of the dealership", hull() and math.abs(hull().CFrame.Position.X - CityMap.Spawn.x) < 60 and math.abs(hull().CFrame.Position.Z - CityMap.Spawn.z) < 5, hull() and tostring(hull().CFrame.Position))
check("starts with no money", cashAtStart == 0, cashAtStart)
check("the client is told to ride", last("Effect", "ride", ana) ~= nil)

-- Codes
local total = 0
local jackpot = "MARTINISTHEBEST"
check("ten million", Config.Codes[jackpot] == 10000000 and Config.Codes.RESPECT == 100000 and Config.Codes.CLAUDEISTHEBEST == 50000)
for code, cash in Config.Codes do
	if code == jackpot then continue end -- at the end: with so much money the shop checks mean nothing
	ask(ana, "code", string.lower(code))
	total += cash
	check("code " .. code, profile().cash == total, profile().cash)
	ask(ana, "code", code)
	check("code only once " .. code, profile().cash == total and last("Notice")[1] == "warn", profile().cash)
end
ask(ana, "code", "Claude is  the best")
check("spaces do not cheat a code", last("Notice")[1] == "warn")
ask(ana, "code", "NOPE")
check("a wrong code says so", last("Notice")[1] == "warn")
check("cash is on the board", ana.folder.Cash.Value == total)

-- Shops
ask(ana, "buy", "varg")
check("buys a bike", profile().current == "varg" and profile().cash == total - Logic.vehicles.varg.price and hull():GetAttribute("Key") == "varg", profile().cash)
ask(ana, "buy", "varg")
check("not twice", last("Notice")[1] == "warn")
ask(ana, "buy", "r1")
check("not without money", last("Notice")[1] == "warn" and profile().current == "varg")
local money = profile().cash
hull().CFrame = C.new(CityMap.Service.x, 1.2, CityMap.Service.z + 30)
ask(ana, "upgrade", "motor")
check("upgrades", profile().vehicles.varg.up.motor == 1 and profile().cash == money - Logic.upgradeCost("varg", "motor", 0), profile().cash)
ask(ana, "paint", "frame", "lime")
check("paints the frame", string.find(hull():GetAttribute("Paint"), "lime") ~= nil, hull():GetAttribute("Paint"))
ask(ana, "tire", "street")
check("fits supermoto tires", hull():GetAttribute("Tire") == "street")
ask(ana, "light", "blue")
check("fits a light", hull():GetAttribute("Light") == "blue")
ask(ana, "gear", "helmet", "full")
check("wears a helmet", ana:GetAttribute("Helmet") == "full")
for _, junk in { { "buy", 5 }, { "buy" }, { "upgrade", {} }, { "paint", "frame" }, { "paint", "x", "y" }, { "gear", "cash", "x" }, { "level", "god" }, { "trick", "fly" }, { "nothing" }, { 7 }, { "code", string.rep("A", 500) }, { "assist", "yes" }, { "choose", "r1" } } do
	money = ana.folder.Cash.Value
	ask(ana, table.unpack(junk))
	check("junk changes nothing: " .. tostring(junk[1]), ana.folder.Cash.Value == money and hull():GetAttribute("Key") == "varg")
end
-- Too far from the shop
hull().CFrame = C.new(0, 1.2, 700)
ask(ana, "buy", "grom")
check("no buying from far away", last("Notice", "good") == nil)
ask(ana, "upgrade", "motor")
check("no upgrades from far away", last("Notice")[1] == "warn")

-- Riding: the bike moves along a road and does things
local at = V.new(0, 0, 0)
local function ride(seconds, pose, kmh, each)
	table.clear(sent)
	for index = 1, math.floor(seconds * 10) do
		now += 0.1
		local h = hull()
		local frame = C.new(h.CFrame.Position) * pose
		local flat = V.new(frame.LookVector.X, 0, frame.LookVector.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else V.new(0, 0, -1)
		h.AssemblyLinearVelocity = flat * kmh * 0.8
		h.CFrame = frame
		if each then each(index) end
		heartbeat.fire(0.1)
		due()
	end
end
local level, wheelie = C.new(), A(math.rad(55), 0, 0)
ask(ana, "level", "easy")
local function words() for i = #sent, 1, -1 do if sent[i].event == "Combo" and sent[i].args[4] ~= "" then return sent[i].args[4] end end return "" end
local function earned(pose, kmh, seconds)
	hull().CFrame = C.new(0, 1.2, 700)
	local before = ana.folder.Cash.Value
	ride(seconds, pose, kmh)
	local what = words()
	ask(ana, "trick", "")
	ride(12, level, 20)
	return ana.folder.Cash.Value - before, what
end
-- Patrols would disturb the money checks
local realStep = Police.step
Police.step = function() return {} end
local got, what = earned(wheelie, 60, 10)
check("a wheelie pays", what == "Wheelie" and math.abs(got - Config.Pay.Wheelie * 9.7) < 8, got .. " " .. what)
local scrape = math.rad(Logic.stats("varg", {}, { scrape = env.require(RS.Shared.Bikes).info("varg").scrape }).scrape + 2)
got, what = earned(A(scrape, 0, 0), 60, 10)
check("scraping pays more", string.find(what, "Fender Scrape") and got > 250, got .. " " .. what)
got, what = earned(level, 60, 10)
check("plain riding pays nothing", got == 0, got .. " " .. what)
ask(ana, "trick", "superman")
got, what = earned(wheelie, 60, 10)
check("a trick in a wheelie", string.find(what, "Superman") ~= nil and got > 350, got .. " " .. what)
got, what = earned(wheelie, 900, 10)
check("impossible speed pays nothing much", got < 80, got)
ask(ana, "trick", "")
hull().CFrame = C.new(0, 1.2, 700)
ride(6, wheelie, 60)
money = ana.folder.Cash.Value
ask(ana, "crash", "loop")
check("a crash loses the combo", ana.folder.Cash.Value == money and last("Effect", "crash")[5] > 30, last("Effect", "crash")[5])
check("the bike lies down", hull():GetAttribute("Down") == true and hull():GetAttribute("Riding") == false)
for _ = 1, 30 do now += 0.1; heartbeat.fire(0.1); due() end
check("and the rider is back on it", hull():GetAttribute("Down") == false and hull():GetAttribute("Riding") == true)
ask(ana, "mount")
check("gets off", hull():GetAttribute("Riding") == false)
ask(ana, "mount")
check("gets on again", hull():GetAttribute("Riding") == true)

-- Police
Police.step = realStep
local function chase(levelKey, seconds, kmh, stay)
	hull().CFrame = C.new(0, 1.2, 0)
	ask(ana, "level", levelKey)
	check("level " .. levelKey, profile().level == levelKey)
	local most, cars, helis, caught = 0, 0, 0, false
	local x, z, i, j = 0, 0, 3, 3
	hull().CFrame = C.new(0, 1.2, 0)
	for _ = 1, seconds * 10 do
		now += 0.1
		local h = hull()
		-- Circles in front of the police, so they always see it
		local unit = Police.units[1]
		local px, pz = 0, 0
		if stay then px, pz = 0, 0 else
			local a = now * 0.6
			px, pz = math.cos(a) * 20, math.sin(a) * 20
		end
		h.CFrame = C.new(px, 1.2, pz) * wheelie
		h.AssemblyLinearVelocity = V.new(0, 0, -kmh * 0.8)
		if most == 0 and unit then unit.x, unit.z = px + 40, pz end
		heartbeat.fire(0.1)
		due()
		local stars = last("Police", nil, ana)[2]
		most = math.max(most, stars)
		local c, l = 0, 0
		for _, u in Police.units do if u.mode == "chase" then if u.kind == "car" then c += 1 elseif u.kind == "heli" then l += 1 end end end
		cars, helis = math.max(cars, c), math.max(helis, l)
		if last("Effect", "busted") then caught = true; break end
		if #sent > 400 then table.clear(sent) end
	end
	return most, cars, helis, caught
end
local function calm()
	for _, item in Police.units do if item.target then Police.release(item.target) break end end
	table.clear(Police.units)
end
for index, item in Config.Police.Levels do
	local most, cars, helis, caught = chase(item.key, 160, 90)
	check(item.key .. " reaches its stars and no more", most == item.maxStars, most)
	local want = Config.Police.Chase[item.maxStars]
	check(item.key .. " sends the right units", cars >= want.cars and helis == want.helis, cars .. " cars " .. helis .. " helicopters")
	check(item.key .. " a moving rider is not arrested", not caught)
	ask(ana, "level", "easy")
	check("the level can not change in a chase", last("Notice")[1] == "warn")
	ask(ana, "choose", "spark")
	check("nor the bike", hull():GetAttribute("Key") == "varg")
	calm()
	for _ = 1, 5 do now += 0.1; hull().CFrame = C.new(0, 1.2, 700); hull().AssemblyLinearVelocity = V.zero; heartbeat.fire(0.1) end
end
-- Standing still gets arrested, with a fine
money = ana.folder.Cash.Value
local most = 0
hull().CFrame = C.new(0, 1.2, 0)
table.clear(sent)
Police.start((function() for _ = 1, 200 do now += 0.1; hull().CFrame = C.new(0, 1.2, 0); hull().AssemblyLinearVelocity = V.new(0, 0, -80); heartbeat.fire(0.1); if Police.units[1] then Police.units[1].x, Police.units[1].z = 30, 0 end; for _, u in Police.units do if u.target then return u.target end end end end)() or {}, nil)
for _ = 1, 600 do
	now += 0.1
	hull().CFrame = C.new(0, 1.2, 0); hull().AssemblyLinearVelocity = V.zero
	money = ana.folder.Cash.Value
	heartbeat.fire(0.1)
	if last("Effect", "busted") then break end
end
local busted = last("Effect", "busted")
check("standing still gets arrested", busted ~= nil)
check("the fine is $25", busted and busted[2] == 25 and ana.folder.Cash.Value == money - 25, busted and busted[2])
check("everything stands still", hull().Anchored == true)
ask(ana, "choose", "varg")
check("no buttons while busted", last("Effect", "ride") == nil)
for _ = 1, 40 do now += 0.1; heartbeat.fire(0.1); due() end
check("then on foot at the dealership", hull() == nil and math.abs(root.CFrame.Position.X - CityMap.Spawn.x) < 60 and math.abs(root.CFrame.Position.Z - CityMap.Spawn.z) < 5 and root.Anchored == false, tostring(root.CFrame.Position))

-- A fall in a chase: up on the feet, the officers get out and run
local function chased(level)
	calm()
	ask(ana, "level", level or "easy")
	ask(ana, "choose", "varg")
	check("back on the bike", hull() ~= nil and hull():GetAttribute("Riding") == true)
	for _ = 1, 300 do
		now += 0.1; hull().CFrame = C.new(0, 1.2, 0); hull().AssemblyLinearVelocity = V.new(0, 0, -80)
		if Police.units[1] and not Police.units[1].target then Police.units[1].x, Police.units[1].z = 30, 0 end
		heartbeat.fire(0.1)
		if Police.units[1] and Police.units[1].target then return true end
	end
	return false
end
check("a chase starts", chased())
root.CFrame = C.new(0, 3, 0)
ask(ana, "crash", "wall")
hull().AssemblyLinearVelocity = V.zero
money = ana.folder.Cash.Value
local ran, caughtAt = false, nil
for i = 1, 400 do
	now += 0.1; heartbeat.fire(0.1); due()
	for _, u in Police.units do if u.out then ran = true end end
	if i == 20 then check("the rider stands up on foot", hull():GetAttribute("Riding") == false and last("Effect", "walk") ~= nil) end
	if last("Effect", "busted") then caughtAt = i / 10 break end
end
check("officers get out and run", ran)
check("and catch a player who stands still", caughtAt ~= nil and caughtAt > 2.5, caughtAt)
check("with the same fine", ana.folder.Cash.Value == money - 25)
for _ = 1, 40 do now += 0.1; heartbeat.fire(0.1); due() end
check("on foot again", hull() == nil)
-- Running back to the bike
check("another chase", chased())
root.CFrame = C.new(0, 3, 0)
ask(ana, "crash", "wall")
hull().AssemblyLinearVelocity = V.zero
for _ = 1, 18 do now += 0.1; heartbeat.fire(0.1); due() end
root.CFrame = C.new(hull().CFrame.Position + V.new(3, 2, 0))
ask(ana, "mount")
check("gets back on the bike in a chase", hull():GetAttribute("Riding") == true and hull():GetAttribute("Down") == false and hull().Anchored == false)
for _ = 1, 100 do
	now += 0.1; hull().CFrame = C.new(400, 1.2, 0); hull().AssemblyLinearVelocity = V.new(0, 0, -80); heartbeat.fire(0.1)
end
local outside = 0
for _, u in Police.units do if u.out then outside += 1 end end
check("and the officers go back too", outside == 0, outside)
check("the feed fits one message", buffer.len(Police.pack(0, 0)) % Police.UNIT == 0 and 50 * Police.UNIT <= 900)

-- Escaping pays by stars
calm()
for stars, pay in { 50, 100, 250, 500, 1000 } do check("escape reward " .. stars, Config.Police.EscapeBonus[stars] == pay) end
hull().CFrame = C.new(0, 1.2, 0)
for _ = 1, 300 do
	now += 0.1; hull().CFrame = C.new(0, 1.2, 0); hull().AssemblyLinearVelocity = V.new(0, 0, -80)
	if Police.units[1] and not Police.units[1].target then Police.units[1].x, Police.units[1].z = 30, 0 end
	heartbeat.fire(0.1)
	if Police.units[1] and Police.units[1].target then break end
end
table.clear(sent)
money = ana.folder.Cash.Value
hull().CFrame = C.new(1200, 1.2, 300)
local out
for _ = 1, 400 do
	now += 0.1
	for _, u in Police.units do u.x, u.z = -700, -700 end
	hull().CFrame = C.new(1200, 1.2, 300); hull().AssemblyLinearVelocity = V.zero
	heartbeat.fire(0.1)
	for _, item in sent do if item.event == "Notice" and string.find(item.args[2], "escaped") then out = item.args[2] end end
	if out then break end
end
check("escaping pays the bonus", out ~= nil and ana.folder.Cash.Value - money == Config.Police.EscapeBonus[1], out)

-- Robux
local product = Config.Products[2]
money = ana.folder.Cash.Value
local receipt = { PlayerId = 11, ProductId = product.id, PurchaseId = "abc" }
local E = roblox.Enum.ProductPurchaseDecision
check("a purchase is granted", Market.ProcessReceipt(receipt) == E.PurchaseGranted and ana.folder.Cash.Value == money + product.cash)
check("only once", Market.ProcessReceipt(receipt) == E.PurchaseGranted and ana.folder.Cash.Value == money + product.cash)
check("nobody online: later", Market.ProcessReceipt({ PlayerId = 99, ProductId = product.id, PurchaseId = "x" }) == E.NotProcessedYet)
Market.PromptGamePassPurchaseFinished.fire(ana, Config.Passes[1].id, true)
check("a pass works at once", profile().passes[Config.Passes[1].key] == true)

money = ana.folder.Cash.Value
ask(ana, "code", "Martin is the best")
check("the ten million code", ana.folder.Cash.Value == money + 10000000)
ask(ana, "code", "Martin is the best")
check("only once", ana.folder.Cash.Value == money + 10000000)

-- Leaving saves, and coming back finds it all
money = ana.folder.Cash.Value
People.PlayerRemoving.fire(ana)
check("the bike goes away", hull() == nil)
local save = database["player_11"]
check("money is saved", save and save.data.cash == money and save.lock == nil, save and save.data.cash)
local back = join(11, "Ana")
ana = back
start(function() People.PlayerAdded.fire(back) end)
check("everything is back", profile().cash == money and profile().current == "varg" and profile().vehicles.varg.tire == "street", profile().cash)
broken = true
local eve = join(12, "Eve")
start(function() People.PlayerAdded.fire(eve) end)
for _ = 1, 60 do now += 1; due() end
check("a broken save never starts empty", eve.kicked ~= nil and bikes:FindFirstChild("Hull12") == nil)
H.finish()
