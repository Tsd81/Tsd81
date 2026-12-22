-- Connects the rules (Sim) to Roblox: characters, prompts, saves, purchases.
-- Clients only send requests. Every result is decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)
local Logic = require(ReplicatedStorage.Shared.Logic)
local Packet = require(ReplicatedStorage.Shared.Packet)
local Profiles = require(script.Parent.Profiles)
local Sim = require(script.Parent.Sim)
local World = require(script.Parent.World)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local item = Instance.new(class)
	item.Name = name
	item.Parent = remotes
	return item
end
local actionEvent = remote("RemoteEvent", "Action")
local profileEvent = remote("RemoteEvent", "Profile")
local noticeEvent = remote("RemoteEvent", "Notice")
local effectEvent = remote("RemoteEvent", "Effect")
local snapshotEvent = remote("UnreliableRemoteEvent", "Snapshot")
local run = Instance.new("Folder")
run.Name = "Run"

local world = World.build()
local randomSource = Random.new()
local state = Sim.new(function()
	return randomSource:NextNumber()
end)
local sessions = {} -- [player] = { profile, sim, passes }
local itemModels = {}
local GOLD = Color3.fromRGB(255, 188, 72)

local passById, productById = {}, {}
for _, pass in Config.Passes do
	if pass.id ~= 0 then
		passById[pass.id] = pass
	end
end
for _, product in Config.Products do
	if product.id ~= 0 then
		productById[product.id] = product
	end
end

local FUNNEL = { "Joined", "First item", "First fuel", "First night survived", "Third night survived" }
local function funnel(player, step)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL[step])
	end)
end

local function notify(player, kind, text)
	noticeEvent:FireClient(player, kind, text)
end

local function sendProfile(player)
	local session = sessions[player]
	if session then
		local profile = session.profile
		profileEvent:FireClient(player, {
			shells = profile.shells,
			best = profile.best,
			wins = profile.wins,
			class = profile.class,
			owned = profile.owned,
			pages = profile.pages,
			day = profile.run.day and profile.run.day.night,
			passes = session.passes,
			stock = profile.stock,
			color = profile.color,
		})
	end
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player)
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function near(player, position, distance)
	local root = rootOf(player)
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

local function teleport(player, position)
	if player.Character then
		player.Character:PivotTo(CFrame.new(position))
	end
end

-- Characters ------------------------------------------------------------------
local function setReviveSign(player, down)
	local root = rootOf(player)
	if not root then
		return
	end
	local old = root:FindFirstChild("Revive")
	if old then
		old:Destroy()
	end
	if down then
		local item = World.prompt(root, "Revive", "Help up", player.DisplayName, Config.ReviveTime, 9)
		item.Triggered:Connect(function(helper)
			if helper ~= player and near(helper, root.Position, 16) then
				Sim.revive(state, player.UserId, helper.UserId)
			end
		end)
	end
end

local function onCharacter(player, character)
	local session = sessions[player]
	if not session then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not root or not humanoid then
		return
	end
	humanoid.MaxHealth = Config.Health
	local torch = Instance.new("SpotLight")
	torch.Name = "Torch"
	torch.Face = Enum.NormalId.Front
	torch.Angle = 62
	torch.Range = 52
	torch.Brightness = 4
	torch.Color = if session.passes.supporter then GOLD else Color3.fromRGB(255, 238, 208)
	torch.Shadows = true
	torch.Enabled = false
	torch.Parent = root
	humanoid.Died:Connect(function()
		if state.phase == "night" then
			Sim.goDown(state, player.UserId)
		end
	end)
	if session.sim.down then
		setReviveSign(player, true)
	end
end

-- Prompts ---------------------------------------------------------------------
local function onPrompt(item, handler, distance)
	item.Triggered:Connect(function(player)
		if sessions[player] and near(player, item.Parent.Position, distance or 18) then
			handler(player, sessions[player])
		end
	end)
end

local function promptIn(name)
	return world.tower.tower:FindFirstChild(name, true)
end

onPrompt(world.hopper.Load, function(player, session)
	local ok, message = Sim.loadFuel(state, player.UserId)
	if message then
		notify(player, "warn", message)
	end
	if ok then
		funnel(player, 3)
		notify(player, "good", "The lamp drinks it in")
	end
	if session.sim.scrap > 0 and not ok then
		notify(player, "info", "Scrap goes to the workbench in the cottage")
	end
end)
local patchPrompt = world.hopper.Patch
local leakSteam = world.folder:FindFirstChild("Leak", true)
onPrompt(patchPrompt, function(player)
	Sim.patch(state, player.UserId)
end)
onPrompt(world.castaway.Guide, function(player)
	if Sim.guide(state, player.UserId) then
		notify(player, "good", "They are holding on to you. Walk to the cottage")
	end
end)
onPrompt(promptIn("Climb"), function(player, session)
	if not session.sim.down then
		teleport(player, world.tower.up)
	end
end)
onPrompt(promptIn("ClimbDown"), function(player, session)
	if not session.sim.down then
		teleport(player, world.tower.down)
	end
end)
local lampPrompt = promptIn("TakeLamp")
onPrompt(lampPrompt, function(player)
	local _, message = Sim.takeLamp(state, player.UserId)
	if message then
		notify(player, "warn", message)
	end
end)
onPrompt(world.bench.Bench, function(player)
	if Sim.storeScrap(state, player.UserId) then
		notify(player, "good", "Scrap stored for the whole crew")
	end
	notify(player, "open", "bench")
end)
onPrompt(world.locker.Locker, function(player)
	notify(player, "open", "locker")
end)
for index, page in world.pages do
	onPrompt(page.Read, function(player, session)
		if state.night < index then
			return
		end
		local key = tostring(index)
		if not session.profile.pages[key] then
			session.profile.pages[key] = true
			sendProfile(player)
		end
		notify(player, "page", Config.Journal[index])
	end)
end

-- What the rules report ---------------------------------------------------------
local handlers = {}

function handlers.item(data)
	local holder, pick = World.item(world.items, data.item)
	itemModels[data.item.id] = holder
	pick.Triggered:Connect(function(player)
		if not sessions[player] or not near(player, holder.PrimaryPart.Position, 16) then
			return
		end
		local ok, message = Sim.pickup(state, player.UserId, data.item.id)
		if ok then
			funnel(player, 2)
		elseif message then
			notify(player, "warn", message)
		end
	end)
end

function handlers.itemGone(data)
	if itemModels[data.id] then
		itemModels[data.id]:Destroy()
		itemModels[data.id] = nil
	end
end

function handlers.phase(data)
	if data.phase == "day" then
		for player, session in sessions do
			if session.passes.supporter and state.night > 1 and session.sim.flares < Config.MaxFlares then
				session.sim.flares += 1
			end
		end
	end
	for index, page in world.pages do
		page.Transparency = if state.night >= index then 0 else 1
		page.Read.Enabled = state.night >= index
	end
	effectEvent:FireAllClients("phase", data.phase, data.storm, data.event)
end

function handlers.survived(data)
	for player, session in sessions do
		local profile = session.profile
		local shells = math.floor(Logic.nightReward(data.night, data.kills, data.won) * (data.bonus or 1))
		profile.shells += shells
		profile.best = math.max(profile.best, data.night)
		if data.won then
			profile.wins += 1
		end
		if data.night == 1 then
			funnel(player, 4)
		elseif data.night == 3 then
			funnel(player, 5)
		end
		notify(player, "good", "Night " .. data.night .. " survived. +" .. shells .. " Shells")
		sendProfile(player)
	end
end

local function giveShells(amount, text)
	for player, session in sessions do
		session.profile.shells += amount
		notify(player, "good", text .. " +" .. amount .. " Shells")
		sendProfile(player)
	end
end

local function tellAll(kind, text)
	for player in sessions do
		notify(player, kind, text)
	end
end

-- Everybody who saw this dawn can continue from here, alone or with others
local function saveRun(day, checkpoint)
	for player, session in sessions do
		local run = session.profile.run
		-- Helping a crew on an earlier day never takes away a later save
		if not run.day or (tonumber(run.day.night) or 0) <= day.night or session.lead then
			run.day, run.checkpoint = table.clone(day), table.clone(checkpoint)
		end
		sendProfile(player)
	end
end

function handlers.dawn()
	saveRun(Sim.snapshot(state), state.checkpoint)
end

function handlers.chapter(data)
	giveShells(Config.ShellsForChapter, "Chapter " .. data.number .. ": " .. Config.Chapters[data.number].name .. ". Checkpoint saved.")
end

function handlers.card(data)
	tellAll("good", data.name .. ": " .. data.info)
end

function handlers.leak()
	tellAll("bad", "The tank is leaking! Patch it at the generator")
end

function handlers.patched()
	tellAll("good", "The leak is patched")
end

function handlers.castaway()
	tellAll("warn", "Somebody is calling for help on the beach")
end

function handlers.castawaySaved()
	giveShells(Config.CastawayReward.shells, "The castaway is safe and brought " .. Config.CastawayReward.scrap .. " scrap.")
end

function handlers.castawayLost()
	tellAll("bad", "The calling on the beach has stopped")
end

function handlers.giantDown()
	giveShells(Config.GiantReward.shells, "The Deep One sinks. +" .. Config.GiantReward.scrap .. " scrap,")
end

-- Supplies: say who used one and send the new count
local function used(data, text)
	for player, session in sessions do
		if session.sim.id == data.id then
			tellAll("good", player.DisplayName .. text)
			sendProfile(player)
		end
	end
end

function handlers.breath(data)
	used(data, " takes a Second Breath")
end

function handlers.crate(data)
	used(data, " opened a Supply Crate: full tank, +" .. Config.CrateScrap .. " scrap")
end

function handlers.anchor(data)
	used(data, " dropped an Anchor. The watch is back on day " .. state.night)
end

function handlers.arrived(data)
	effectEvent:FireAllClients("arrived", data.kind)
end

function handlers.finished(data)
	for _, session in sessions do
		local run = session.profile.run
		if data.won then
			session.profile.run = {}
		elseif session.lead then
			run.day, run.checkpoint = table.clone(state.checkpoint), table.clone(state.checkpoint)
		end
	end
	effectEvent:FireAllClients("finished", data)
end

function handlers.burned(data)
	effectEvent:FireAllClients("burned", data.x, data.z, data.kind)
end

function handlers.flare(data)
	effectEvent:FireAllClients("flare", data.x, data.z)
end

function handlers.generatorHit()
	effectEvent:FireAllClients("generatorHit")
end

function handlers.fuelled()
	effectEvent:FireAllClients("fuelled")
end

local function playerOf(id)
	for player, session in sessions do
		if session.sim.id == id then
			return player
		end
	end
	return nil
end

function handlers.hit(data)
	local player = playerOf(data.id)
	if player then
		effectEvent:FireClient(player, "hurt", data.damage)
	end
end

function handlers.down(data)
	local player = playerOf(data.id)
	if player then
		setReviveSign(player, true)
		notify(player, "bad", if data.wind then "You are down. Hold on, you still have one breath left" else "You are down. A keeper can help you up")
		for other in sessions do
			if other ~= player then
				notify(other, "bad", player.DisplayName .. " is down!")
			end
		end
	end
end

function handlers.revived(data)
	local player = playerOf(data.id)
	if player then
		setReviveSign(player, false)
	end
end

local function drainEvents()
	local events = state.events
	state.events = {}
	for _, data in events do
		local handler = handlers[data.type]
		if handler then
			handler(data)
		end
	end
end

-- Requests from clients -----------------------------------------------------------
local actions = {}

function actions.flash(_, session, on)
	local sim = session.sim
	sim.flash = on == true and not sim.down and sim.battery > 5
end

function actions.aim(player, _, yaw)
	Sim.aim(state, player.UserId, yaw)
end

function actions.leaveLamp(player)
	Sim.leaveLamp(state, player.UserId)
end

function actions.flare(player, session)
	local bought = session.profile.stock.flares
	Sim.throwFlare(state, player.UserId)
	if session.profile.stock.flares ~= bought then
		sendProfile(player)
	end
end

local supplies = { breath = Sim.breathe, crate = Sim.openCrate, anchor = Sim.dropAnchor }
function actions.use(player, _, key)
	local use = type(key) == "string" and supplies[key]
	if use then
		local ok, message = use(state, player.UserId)
		if not ok and message then
			notify(player, "warn", message)
		end
	end
end

function actions.upgrade(player, _, key)
	if near(player, world.bench.Position, 24) then
		local ok, message = Sim.upgrade(state, key)
		if message then
			notify(player, if ok then "good" else "warn", message)
		end
	end
end

function actions.restart(player, session)
	local crew = 0
	for _ in sessions do
		crew += 1
	end
	if crew > 1 or state.phase ~= "day" then
		notify(player, "warn", "Only a lone keeper can start over, and only by day")
	elseif os.clock() - (session.restartAsked or -99) > 6 then
		session.restartAsked = os.clock()
		notify(player, "warn", "This erases day " .. state.night .. ". Press again to start from day 1")
	else
		session.restartAsked = nil
		session.profile.run, session.lead = {}, true
		Sim.reset(state)
		notify(player, "good", "A new watch begins")
	end
end

function actions.vote(player, _, choice)
	Sim.vote(state, player.UserId, choice)
end

function actions.buyFlare(player)
	if near(player, world.bench.Position, 24) then
		local ok, message = Sim.buyFlare(state, player.UserId)
		if message then
			notify(player, if ok then "good" else "warn", message)
		end
	end
end

function actions.class(player, session, key)
	if state.phase == "night" then
		notify(player, "warn", "Change roles during the day")
		return
	end
	local ok, message = Logic.chooseClass(session.profile, key)
	session.sim.class = session.profile.class
	notify(player, if ok then "good" else "warn", message)
	sendProfile(player)
end

function actions.color(player, session, key)
	local ok, message = Logic.chooseColor(session.profile, key, session.passes.colors)
	notify(player, if ok then "good" else "warn", message)
	sendProfile(player)
end

actionEvent.OnServerEvent:Connect(function(player, name, value)
	local session = sessions[player]
	local action = type(name) == "string" and actions[name]
	if not session or not action then
		return
	end
	-- At most 25 requests a second from one player
	local now = os.clock()
	if now - session.windowStart > 1 then
		session.windowStart, session.requests = now, 0
	end
	session.requests += 1
	if session.requests <= 25 then
		action(player, session, value)
	end
end)

-- Purchases -------------------------------------------------------------------------
local function bought(player, session, product)
	Logic.give(session.profile, product)
	notify(player, "good", "Thank you! " .. product.name .. " is yours")
	-- Somebody who is down bought it to get up now
	if product.give == "breath" then
		Sim.breathe(state, player.UserId)
	end
	sendProfile(player)
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	-- An item bought outside the game can arrive before the save has loaded
	for _ = 1, 60 do
		if not player or sessions[player] or player.Parent ~= Players then
			break
		end
		task.wait(0.5)
	end
	local session = player and sessions[player]
	local product = productById[receipt.ProductId]
	if not session or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = session.profile
	if not table.find(profile.receipts, receipt.PurchaseId) then
		table.insert(profile.receipts, receipt.PurchaseId)
		if #profile.receipts > 200 then
			table.remove(profile.receipts, 1)
		end
		bought(player, session, product)
	end
	-- Roblox asks again later when the save fails; the receipt list stops a double reward
	if Profiles.save(player.UserId, profile, false) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function givePass(player, session, key)
	session.passes[key] = true
	if key == "supporter" then
		local root = rootOf(player)
		local torch = root and root:FindFirstChild("Torch")
		if torch then
			torch.Color = GOLD
		end
	elseif key == "backpack" then
		session.sim.pocket = Config.BackpackSize
	end
	sendProfile(player)
end

local function checkPass(player, session, id)
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	if ok and owns and sessions[player] == session then
		givePass(player, session, passById[id].key)
		return true
	end
	return false
end

-- The event only says when to look. Roblox itself is asked who owns the pass.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, purchased)
	local session = sessions[player]
	if not purchased or not passById[id] or not session or session.checking then
		return
	end
	session.checking = true
	for try = 1, 5 do
		if checkPass(player, session, id) then
			notify(player, "good", "Thank you! " .. passById[id].name .. " is yours")
			break
		elseif try == 5 then
			notify(player, "warn", "Roblox is still confirming your pass. Rejoin if it does not appear")
		else
			task.wait(try * 2)
		end
	end
	session.checking = nil
end)

function actions.buy(player, session, key)
	for _, product in Config.Products do
		if product.key == key then
			if product.id ~= 0 then
				MarketplaceService:PromptProductPurchase(player, product.id)
			elseif RunService:IsStudio() then
				bought(player, session, product) -- a free test, only inside Studio
			end
		end
	end
	for _, pass in Config.Passes do
		if pass.key == key and not session.passes[key] then
			if pass.id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			elseif RunService:IsStudio() then
				givePass(player, session, key)
			end
		end
	end
end

-- Players ----------------------------------------------------------------------------
local loading = {}
local function onPlayerAdded(player)
	if sessions[player] or loading[player] then
		return
	end
	loading[player] = true
	local profile = Profiles.load(player.UserId)
	loading[player] = nil
	if player.Parent ~= Players then
		if profile then
			Profiles.save(player.UserId, profile, true)
		end
		return
	end
	if not profile then
		player:Kick("Your save could not be loaded. Please rejoin in a minute.")
		return
	end
	local session = { profile = profile, passes = {}, windowStart = 0, requests = 0 }
	-- The first keeper on the island brings their saved day
	local lead = next(sessions) == nil
	local saved = if lead then Logic.savedRun(profile) else nil
	session.lead = lead
	session.sim = Sim.addPlayer(state, player.UserId, profile.class, saved, profile.stock)
	sessions[player] = session
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	sendProfile(player)
	if saved and saved.night > 1 then
		notify(player, "good", "Welcome back. The watch continues on day " .. saved.night)
	end
	funnel(player, 1)
	for id in passById do
		task.spawn(checkPass, player, session, id)
	end
end

local function onPlayerRemoving(player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		Sim.removePlayer(state, player.UserId)
		Profiles.save(player.UserId, session.profile, true)
	end
end

-- Every step: read characters, run the rules, publish the result --------------------------
local function publish()
	run:SetAttribute("Phase", state.phase)
	run:SetAttribute("Night", state.night)
	run:SetAttribute("Time", math.max(0, math.ceil(state.time)))
	run:SetAttribute("Storm", state.phase == "night" and Sim.isStorm(state.night))
	run:SetAttribute("Fuel", math.ceil(state.fuel))
	run:SetAttribute("Tank", Sim.tankSize(state))
	run:SetAttribute("Lit", state.fuel > 0)
	run:SetAttribute("DarkLeft", if state.darkFor > 0 then math.ceil(Config.DarkLimit - state.darkFor) else 0)
	run:SetAttribute("Scrap", state.scrap)
	run:SetAttribute("Operator", state.operator or 0)
	run:SetAttribute("Kills", state.kills)
	run:SetAttribute("LostDay", if state.lost then state.lost.night else 0)
	local color = "amber"
	-- E also leaves the wheel, so the prompt must be off while somebody holds it
	lampPrompt.Enabled = state.operator == nil
	run:SetAttribute("Event", state.event)
	run:SetAttribute("Chapter", Sim.chapter(state.night))
	run:SetAttribute("Leaking", state.leaking)
	run:SetAttribute("BagBonus", state.mods.bag)
	local cards = {}
	for index, card in state.cards or {} do
		cards[index] = card.key
	end
	run:SetAttribute("Cards", table.concat(cards, ","))
	run:SetAttribute("Votes", if state.cards then table.concat(Sim.countVotes(state), ",") else "")
	run:SetAttribute("CardTime", math.max(0, math.ceil(state.cardTime)))
	patchPrompt.Enabled = state.leaking
	leakSteam.Enabled = state.leaking
	local castaway = state.castaway
	run:SetAttribute("Castaway", if not castaway then "" elseif castaway.with then "guided" else "waiting")
	run:SetAttribute("Guide", if castaway and castaway.with then castaway.with else 0)
	world.castaway.Guide.Enabled = castaway ~= nil and castaway.with == nil
	world.castaway.PointLight.Enabled = castaway ~= nil
	world.castaway.CFrame = if castaway then CFrame.new(castaway.x, Island.height(castaway.x, castaway.z) + 2.5, castaway.z) else CFrame.new(0, -50, 0)
	for key, level in state.upgrades do
		run:SetAttribute("Upgrade_" .. key, level)
	end
	for player, session in sessions do
		local sim = session.sim
		for _, key in { "wood", "oil", "scrap", "flash", "down", "class", "pocket" } do
			player:SetAttribute(key, sim[key])
		end
		player:SetAttribute("flares", sim.flares + sim.stock.flares)
		player:SetAttribute("carriedFlares", sim.flares)
		if sim.operating then
			color = session.profile.color
		end
		player:SetAttribute("battery", math.floor(sim.battery))
		local humanoid = humanoidOf(player)
		if humanoid and humanoid.Health > 0 then
			humanoid.WalkSpeed = Sim.speed(sim)
			humanoid.JumpHeight = if sim.down or sim.operating then 0 else 7.2
			humanoid.Health = math.max(1, sim.hp)
		end
		local root = rootOf(player)
		local torch = root and root:FindFirstChild("Torch")
		if torch then
			torch.Enabled = sim.flash
		end
	end
	run:SetAttribute("LampColor", color)
end

local function readCharacters()
	for player, session in sessions do
		local root = rootOf(player)
		if root then
			local position, look = root.Position, root.CFrame.LookVector
			local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
			local sim = session.sim
			sim.x, sim.y, sim.z = position.X, position.Y - 3, position.Z
			if flat > 0.01 then
				sim.lx, sim.lz = look.X / flat, look.Z / flat
			end
			if position.X ^ 2 + position.Z ^ 2 > Config.WorldRadius ^ 2 or position.Y < -60 then
				teleport(player, world.spawn.Position + Vector3.new(0, 4, 0))
				notify(player, "warn", "The current carries you back to the island")
			end
		end
	end
end

local function tick(dt)
	readCharacters()
	Sim.step(state, dt)
	drainEvents()
	publish()
	if next(sessions) ~= nil then
		local visible = state.creatures
		if state.castaway then
			visible = table.clone(visible)
			table.insert(visible, state.castaway)
		end
		snapshotEvent:FireAllClients(Packet.write(state.yaw, visible))
	end
end

drainEvents()
publish()
remotes.Parent = ReplicatedStorage
run.Parent = ReplicatedStorage

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	local waiting = 0
	for player in table.clone(sessions) do
		waiting += 1
		task.spawn(function()
			onPlayerRemoving(player)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		local dt = task.wait(0.1)
		local ok, problem = pcall(tick, math.min(dt, 0.5))
		if not ok then
			warn("[KeepTheLight] " .. tostring(problem))
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(60)
		for player, session in table.clone(sessions) do
			if sessions[player] == session then
				task.spawn(Profiles.save, player.UserId, session.profile, false)
			end
		end
	end
end)
