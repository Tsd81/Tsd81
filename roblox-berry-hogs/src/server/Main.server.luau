-- Game server: plots, berries, selling, hatching, merging, rebirths, codes and purchases.
-- The client only sends requests. Every result is decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local AnalyticsService = game:GetService("AnalyticsService")

local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic)
local HogModel = require(script.Parent.HogModel)
local Profiles = require(script.Parent.Profiles)
local World = require(script.Parent.World)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local stateEvent = Instance.new("RemoteEvent")
stateEvent.Name = "State"
stateEvent.Parent = remotes
local noticeEvent = Instance.new("RemoteEvent")
noticeEvent.Name = "Notice"
noticeEvent.Parent = remotes
local actionFunction = Instance.new("RemoteFunction")
actionFunction.Name = "Action"
actionFunction.Parent = remotes

local plots = World.build()
remotes.Parent = ReplicatedStorage

local sessions = {} -- [player] = session
local loading = {}
local randomSource = Random.new()
local function random(low, high)
	return randomSource:NextInteger(low, high)
end

local passById, productById, productBySkin = {}, {}, {}
for _, pass in Config.Passes do
	if pass.id ~= 0 then
		passById[pass.id] = pass
	end
end
for _, product in Config.Products do
	if product.id ~= 0 then
		productById[product.id] = product
	end
	if product.skin then
		productBySkin[product.skin] = product
	end
end

local FUNNEL = { "Joined", "First sale", "First hatch", "First merge", "First rebirth" }
local function funnel(player, step)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL[step])
	end)
end

local function notify(player, kind, text)
	noticeEvent:FireClient(player, kind, text)
end

local function sendState(session)
	local profile = session.profile
	session.dirty = false
	session.coinsStat.Value = profile.coins
	session.rebirthsStat.Value = profile.rebirths
	stateEvent:FireClient(session.player, {
		coins = profile.coins,
		bagCount = profile.bagCount,
		bagValue = math.floor(profile.bag * Logic.multiplier(profile, session.passes.DoubleCash)),
		multiplier = Logic.multiplier(profile, session.passes.DoubleCash),
		units = #profile.units,
		eggCost = Logic.eggCost(profile),
		rebirthCost = Logic.rebirthCost(profile),
		rebirths = profile.rebirths,
		totalEggs = profile.totalEggs,
		luck = profile.luck,
		canMerge = Logic.canMerge(profile),
		sold = profile.sold,
		skins = profile.skins,
		skin = profile.skin,
		codeUsed = profile.code ~= "",
		passes = session.passes,
		restricted = session.restricted,
		dailySkins = Logic.dailySkins(math.floor(os.time() / 86400)),
		plot = session.plot.index,
	})
end

local function drawHogs(session)
	local plot = session.plot
	plot.hogs:ClearAllChildren()
	for index, unit in session.profile.units do
		HogModel.build(unit, session.profile.skin, plot.slots[index]).Parent = plot.hogs
	end
	session.dirty = true
end

local function removeBerry(session, berry)
	session.berries[berry] = nil
	session.berryCount -= 1
	berry:Destroy()
end

local function clearBerries(session)
	for berry in session.berries do
		berry:Destroy()
	end
	session.berries = {}
	session.berryCount = 0
end

local function dropBerry(session, index, unit)
	if session.berryCount >= Config.MaxBerries then
		return
	end
	local plot = session.plot
	local rarity = Config.Rarities[unit.rarity]
	local berry = Instance.new("Part")
	berry.Name = "Berry"
	berry.Shape = Enum.PartType.Ball
	local size = 1.1 + unit.level * 0.15
	berry.Size = Vector3.new(size, size, size)
	berry.Color = rarity.color
	berry.Material = if unit.rarity >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	berry.Anchored = true
	berry.CanCollide = false
	berry.CanTouch = false
	berry.CanQuery = false
	-- The front half of the plot is kept free for berries.
	local x = ((index - 1) % 4 - 1.5) * 8.5 + random(-30, 30) / 10
	berry.CFrame = plot.top * CFrame.new(x, 1, -random(10, 150) / 10)
	berry.Parent = plot.berries
	session.berries[berry] = Logic.unitValue(unit)
	session.berryCount += 1
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function sendToPlot(session, character)
	task.spawn(function()
		local root = character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1) -- let the default spawn finish first
		if root and character.Parent and sessions[session.player] == session then
			character:PivotTo(session.plot.entry)
		end
	end)
end

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function updatePlayer(session)
	local root = rootOf(session.player)
	local collected = 0
	for berry, value in session.berries do
		if session.passes.AutoCollect
			or (root and (berry.CFrame.Position - root.Position).Magnitude <= Config.PickupRadius) then
			Logic.collect(session.profile, value)
			removeBerry(session, berry)
			collected += 1
		end
	end
	if collected > 0 then
		session.dirty = true
		notify(session.player, "Collect", "")
	end
	if not root then
		return
	end
	if root.Position.Y < -7 then
		session.player.Character:PivotTo(session.plot.entry)
	elseif flatDistance(root.Position, World.SellPosition) <= Config.SellRadius then
		local firstSale = not session.profile.sold
		local earned = Logic.sell(session.profile, session.passes.DoubleCash)
		if earned > 0 then
			session.dirty = true
			notify(session.player, "Sell", "+" .. earned .. " coins")
			if firstSale then
				funnel(session.player, 2)
			end
		end
	end
end

-- Requests from the client. Each returns success and an optional message.
local actions = {}

function actions.Hatch(session)
	local unit, problem = Logic.hatch(session.profile, random)
	if not unit then
		return false, problem
	end
	drawHogs(session)
	if session.profile.totalEggs == 1 then
		funnel(session.player, 3)
	end
	return true, "You hatched: " .. Config.Rarities[unit.rarity].name .. "!", unit.rarity
end

function actions.Merge(session)
	local merges = Logic.mergeAll(session.profile)
	if merges == 0 then
		return false, "You need 3 hogs of the same rarity and level"
	end
	drawHogs(session)
	funnel(session.player, 4)
	return true, "Merged into a stronger hog!"
end

function actions.Release(session)
	local unit, problem = Logic.releaseWeakest(session.profile)
	if not unit then
		return false, problem
	end
	drawHogs(session)
	return true, "Released: " .. Config.Rarities[unit.rarity].name
end

function actions.Rebirth(session)
	local success, problem = Logic.rebirth(session.profile)
	if not success then
		return false, problem
	end
	clearBerries(session)
	drawHogs(session)
	funnel(session.player, 5)
	return true, "Rebirth! All berries now sell for x" .. Logic.multiplier(session.profile, session.passes.DoubleCash)
end

function actions.Code(session, code)
	if type(code) ~= "string" or #code > 30 then
		return false, "This code does not exist"
	end
	local used, problem = Logic.redeem(session.profile, code)
	if not used then
		return false, problem
	end
	drawHogs(session)
	pcall(function()
		AnalyticsService:LogCustomEvent(session.player, "Code_" .. used, 1)
	end)
	return true, "+" .. Config.CodeCoins .. " coins and a free Rare hog!"
end

function actions.EquipSkin(session, skin)
	if skin ~= "" and (type(skin) ~= "string" or not session.profile.skins[skin]) then
		return false, "You do not own this skin"
	end
	session.profile.skin = skin
	drawHogs(session)
	return true
end

function actions.Buy(session, key)
	for _, pass in Config.Passes do
		if pass.key == key then
			if pass.id == 0 then
				return false, "Coming soon!"
			elseif session.passes[key] then
				return false, "You already own this"
			elseif pass.affectsEggs and session.restricted then
				return false, "This item is unavailable in your region"
			end
			MarketplaceService:PromptGamePassPurchase(session.player, pass.id)
			return true
		end
	end
	for _, product in Config.Products do
		if product.key == key then
			if product.id == 0 then
				return false, "Coming soon!"
			elseif product.affectsEggs and session.restricted then
				return false, "This item is unavailable in your region"
			elseif product.skin and session.profile.skins[product.skin] then
				return false, "You already own this"
			end
			MarketplaceService:PromptProductPurchase(session.player, product.id)
			return true
		end
	end
	return false, "Unknown item"
end

actionFunction.OnServerInvoke = function(player, name, argument)
	local session = sessions[player]
	local action = type(name) == "string" and actions[name]
	if not session or not action then
		return false, "Still loading..."
	end
	local now = os.clock()
	if now - session.lastAction < 0.15 then
		return false, "Too fast!"
	end
	session.lastAction = now
	return action(session, argument)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local pass, session = passById[passId], sessions[player]
	if purchased and pass and session then
		session.passes[pass.key] = true
		session.dirty = true
		notify(player, "Buy", pass.name .. " is active!")
	end
end)

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and sessions[player]
	local product = productById[receipt.ProductId]
	if not session or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = session.profile
	if not table.find(profile.receipts, receipt.PurchaseId) then
		Logic.applyProduct(profile, product)
		table.insert(profile.receipts, receipt.PurchaseId)
		if #profile.receipts > 200 then
			table.remove(profile.receipts, 1)
		end
		if product.rebirth then
			clearBerries(session)
		end
		drawHogs(session)
		notify(player, "Buy", product.name .. " received!")
	end
	-- Confirm only after the purchase is safely stored. Otherwise Roblox asks again.
	if Profiles.save(player.UserId, profile) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function isRestricted(player)
	local success, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	return not success or policy.ArePaidRandomItemsRestricted == true
end

local function ownedPasses(player)
	local owned = {}
	for id, pass in passById do
		local success, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if success and owns then
			owned[pass.key] = true
		end
	end
	return owned
end

local function onPlayerAdded(player)
	if sessions[player] or loading[player] then
		return
	end
	loading[player] = true
	local profile = Profiles.load(player.UserId)
	local passes = ownedPasses(player)
	local restricted = isRestricted(player)
	loading[player] = nil
	if not profile then
		player:Kick("Your save could not be loaded, so we stopped to protect it. Please rejoin in 3 minutes.")
		return
	end
	if player.Parent ~= Players then
		Profiles.save(player.UserId, profile, true)
		return
	end
	local plot
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		Profiles.save(player.UserId, profile, true)
		player:Kick("This server is full. Please join another one.")
		return
	end
	plot.owner = player
	plot.label.Text = player.DisplayName .. "'s Hogs"

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coinsStat = Instance.new("NumberValue")
	coinsStat.Name = "Coins"
	coinsStat.Parent = stats
	local rebirthsStat = Instance.new("NumberValue")
	rebirthsStat.Name = "Rebirths"
	rebirthsStat.Parent = stats
	stats.Parent = player

	local session = {
		player = player,
		profile = profile,
		plot = plot,
		passes = passes,
		restricted = restricted,
		berries = {},
		berryCount = 0,
		dropClock = 0,
		lastAction = 0,
		dirty = true,
		coinsStat = coinsStat,
		rebirthsStat = rebirthsStat,
	}
	sessions[player] = session
	drawHogs(session)
	player.CharacterAdded:Connect(function(character)
		sendToPlot(session, character)
	end)
	if player.Character then
		sendToPlot(session, player.Character)
	end
	funnel(player, 1)
end

local function onPlayerRemoving(player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	clearBerries(session)
	session.plot.hogs:ClearAllChildren()
	session.plot.label.Text = "Free plot"
	session.plot.owner = nil
	Profiles.save(player.UserId, session.profile, true)
end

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

-- Main loop: berries, pickup, selling and state updates.
task.spawn(function()
	while true do
		local passed = task.wait(0.2)
		for player, session in table.clone(sessions) do
			local success, problem = pcall(function()
				session.dropClock += passed
				if session.dropClock >= Config.DropInterval then
					session.dropClock -= Config.DropInterval
					for index, unit in session.profile.units do
						dropBerry(session, index, unit)
					end
				end
				if session.profile.luck > 0 then
					session.profile.luck = math.max(0, session.profile.luck - passed)
					session.dirty = true
				end
				updatePlayer(session)
				if session.dirty then
					sendState(session)
				end
			end)
			if not success then
				warn("[BerryHogs] " .. player.Name .. ": " .. tostring(problem))
			end
		end
	end
end)

-- Autosave. Also renews the save lock.
task.spawn(function()
	while true do
		task.wait(60)
		for player, session in table.clone(sessions) do
			task.spawn(Profiles.save, player.UserId, session.profile)
		end
	end
end)
