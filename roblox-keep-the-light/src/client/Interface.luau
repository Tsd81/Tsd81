-- The screen: small and quiet, so the island stays in front.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)

local Interface = {}
local player = Players.LocalPlayer
local rgb = Color3.fromRGB
local INK, PAPER, DIM, AMBER, RED, GREEN = rgb(12, 15, 18), rgb(232, 228, 216), rgb(150, 154, 154), rgb(255, 190, 104), rgb(214, 74, 60), rgb(142, 190, 142)
local BOLD, PLAIN = Enum.Font.GothamBold, Enum.Font.GothamMedium

local function make(class, parent, properties)
	local item = Instance.new(class)
	for key, value in properties do
		item[key] = value
	end
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	item.Parent = parent
	return item
end
local function round(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius or 6) })
end
local function text(parent, properties)
	local item = make("TextLabel", parent, {
		BackgroundTransparency = 1, Font = PLAIN, TextColor3 = PAPER, TextSize = 16, TextStrokeTransparency = 0.75, TextXAlignment = Enum.TextXAlignment.Left,
	})
	for key, value in properties do
		item[key] = value
	end
	return item
end

local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "KeepTheLight", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
Interface.gui = gui
-- Keeps text readable on phones and not huge on large screens
local screen = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
local scale = make("UIScale", screen, { Scale = 1 })
local function fit()
	local size = gui.AbsoluteSize
	local value = math.clamp(math.min(size.X / 1100, size.Y / 620), 0.62, 1.5)
	scale.Scale = value
	screen.Size = UDim2.fromScale(1 / value, 1 / value)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- Warning edge
local edge = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BackgroundColor3 = RED, ZIndex = 0 })

-- Top: night, time, what to do
local top = make("Frame", screen, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44), Size = UDim2.fromOffset(520, 90), BackgroundTransparency = 1 })
local title = text(top, { Size = UDim2.new(1, 0, 0, 24), Font = BOLD, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center })
local objective = text(top, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 40), TextSize = 17, TextColor3 = AMBER, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Center })
local alarm = text(screen, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(700, 60), Font = BOLD, TextSize = 34, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Center, Visible = false })

-- Bottom left: lamp fuel, torch battery, bag
local status = make("Frame", screen, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -22), Size = UDim2.fromOffset(270, 92), BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
round(status, 8)
local function gauge(y, label, color)
	text(status, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(60, 16), Text = label, TextSize = 13, TextColor3 = DIM })
	local back = make("Frame", status, { Position = UDim2.fromOffset(70, y + 4), Size = UDim2.fromOffset(140, 8), BackgroundColor3 = rgb(50, 54, 56) })
	round(back, 4)
	local bar = make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color })
	round(bar, 4)
	local value = text(status, { Position = UDim2.fromOffset(218, y), Size = UDim2.fromOffset(44, 16), TextSize = 13 })
	return function(now, max, tint)
		bar.Size = UDim2.fromScale(math.clamp(now / max, 0, 1), 1)
		bar.BackgroundColor3 = tint or color
		value.Text = tostring(math.ceil(now))
	end
end
local setFuel = gauge(12, "Lamp", AMBER)
local setBattery = gauge(34, "Torch", rgb(170, 200, 214))
local bag = text(status, { Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -20, 0, 24), TextSize = 14 })

-- Bottom right: torch and flare buttons, for touch and mouse
local function tool(offset, label)
	local button = make("TextButton", screen, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22 - offset, 1, -150), Size = UDim2.fromOffset(74, 58),
		BackgroundColor3 = INK, BackgroundTransparency = 0.35, Font = PLAIN, TextColor3 = PAPER, TextSize = 14, Text = label, AutoButtonColor = true,
	})
	round(button, 8)
	return button
end
Interface.torchButton = tool(0, "Torch [F]")
Interface.flareButton = tool(82, "Flare [G]")
Interface.leaveButton = make("TextButton", screen, {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(220, 46), Visible = false,
	BackgroundColor3 = INK, BackgroundTransparency = 0.25, Font = BOLD, TextColor3 = PAPER, TextSize = 16, Text = "Leave the wheel [E]",
})
round(Interface.leaveButton, 8)

-- Above the gauges: the shop. While down: a way to stand up.
Interface.shopButton = make("TextButton", screen, {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -122), Size = UDim2.fromOffset(96, 40),
	BackgroundColor3 = INK, BackgroundTransparency = 0.35, Font = PLAIN, TextColor3 = AMBER, TextSize = 14, Text = "Shop [B]",
})
round(Interface.shopButton, 8)
Interface.breathButton = make("TextButton", screen, {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(280, 50), Visible = false,
	BackgroundColor3 = AMBER, Font = BOLD, TextColor3 = INK, TextSize = 17, Text = "",
})
round(Interface.breathButton, 8)

-- What makes tonight special
local tonight = text(top, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(940, 20), TextSize = 15, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center })

-- The giant's health
local boss = make("Frame", screen, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 146), Size = UDim2.fromOffset(420, 12), BackgroundColor3 = rgb(34, 24, 22), Visible = false })
round(boss, 6)
local bossBar = make("Frame", boss, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED })
round(bossBar, 6)
text(boss, { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 18), Font = BOLD, TextSize = 14, Text = "THE DEEP ONE", TextXAlignment = Enum.TextXAlignment.Center })

-- Dawn cards: the crew votes for one of three
local cardFrame = make("Frame", screen, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 146), Size = UDim2.fromOffset(612, 150), BackgroundTransparency = 1, Visible = false })
local cardTitle = text(cardFrame, { Size = UDim2.new(1, 0, 0, 22), Font = BOLD, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center })
local cardButtons = {}
Interface.cardChosen = function() end
for index = 1, 3 do
	local button = make("TextButton", cardFrame, { Position = UDim2.fromOffset((index - 1) * 206, 28), Size = UDim2.fromOffset(200, 112), BackgroundColor3 = INK, BackgroundTransparency = 0.15, Text = "", AutoButtonColor = true })
	round(button, 8)
	local outline = make("UIStroke", button, { Color = AMBER, Thickness = 2, Enabled = false, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local name = text(button, { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 20), Font = BOLD, TextSize = 16 })
	local info = text(button, { Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -24, 0, 40), TextSize = 14, TextColor3 = DIM, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local votes = text(button, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -8), Size = UDim2.new(1, -24, 0, 16), TextSize = 13 })
	cardButtons[index] = { button = button, outline = outline, name = name, info = info, votes = votes }
	button.Activated:Connect(function()
		Interface.choose(index)
	end)
end
local cardsShown = ""
function Interface.choose(index)
	if cardFrame.Visible then
		for other, card in cardButtons do
			card.outline.Enabled = other == index
		end
		Interface.cardChosen(index)
	end
end
local function drawCards(run, busy)
	cardFrame.Visible = run.Cards ~= "" and not busy
	if run.Cards == "" then
		cardsShown = ""
		return
	end
	if run.Cards ~= cardsShown then
		cardsShown = run.Cards
		for index, key in string.split(run.Cards, ",") do
			for _, card in Config.Cards do
				if card.key == key then
					local view = cardButtons[index]
					view.name.Text, view.info.Text = card.name, card.info
					view.name.TextColor3 = if card.danger then RED else PAPER
					view.outline.Enabled = false
				end
			end
		end
	end
	cardTitle.Text = "The tide offers one gift. Vote: " .. run.CardTime
	for index, votes in string.split(run.Votes, ",") do
		if cardButtons[index] then
			cardButtons[index].votes.Text = "[" .. index .. "]   Votes: " .. votes
		end
	end
end

-- Messages
local messages = make("Frame", screen, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(560, 130), BackgroundTransparency = 1 })
make("UIListLayout", messages, { VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4) })
local COLORS = { good = GREEN, warn = AMBER, bad = RED, info = PAPER }
function Interface.notify(kind, message)
	local label = text(messages, { Size = UDim2.new(1, 0, 0, 24), Text = message, TextColor3 = COLORS[kind] or PAPER, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center })
	task.delay(3.2, function()
		local fade = TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 })
		fade:Play()
		task.wait(0.6)
		label:Destroy()
	end)
end

-- Windows ------------------------------------------------------------------------
local window = make("Frame", screen, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(500, 410), BackgroundColor3 = INK, BackgroundTransparency = 0.08, Visible = false, ZIndex = 5 })
round(window, 10)
local heading = text(window, { Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -80, 0, 26), Font = BOLD, TextSize = 21 })
local subheading = text(window, { Position = UDim2.fromOffset(20, 42), Size = UDim2.new(1, -40, 0, 18), TextSize = 14, TextColor3 = AMBER })
local close = make("TextButton", window, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(44, 40), BackgroundTransparency = 1, Font = BOLD, Text = "X", TextColor3 = PAPER, TextSize = 18 })
local list = make("ScrollingFrame", window, { Position = UDim2.fromOffset(14, 70), Size = UDim2.new(1, -28, 1, -84), BackgroundTransparency = 1, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y })
make("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local opened

function Interface.close()
	window.Visible = false
	opened = nil
end
close.Activated:Connect(Interface.close)
function Interface.isOpen()
	return opened ~= nil
end

local function row(order, name, info, action, enabled, callback)
	local item = make("Frame", list, { Size = UDim2.new(1, -8, 0, 56), BackgroundColor3 = rgb(28, 33, 37), LayoutOrder = order })
	round(item, 6)
	text(item, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -150, 0, 20), Text = name, Font = BOLD, TextSize = 15 })
	text(item, { Position = UDim2.fromOffset(12, 29), Size = UDim2.new(1, -150, 0, 18), Text = info, TextSize = 13, TextColor3 = DIM, TextTruncate = Enum.TextTruncate.AtEnd })
	local button = make("TextButton", item, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(122, 40), Font = BOLD, TextSize = 14, Text = action,
		BackgroundColor3 = if enabled then AMBER else rgb(54, 59, 62), TextColor3 = if enabled then INK else DIM, AutoButtonColor = enabled, Active = enabled,
	})
	round(button, 6)
	if enabled then
		button.Activated:Connect(callback)
	end
end
local function clearList()
	for _, item in list:GetChildren() do
		if item:IsA("Frame") then
			item:Destroy()
		end
	end
end

local function itemByKey(key)
	for _, items in { Config.Products, Config.Passes } do
		for _, item in items do
			if item.key == key then
				return item
			end
		end
	end
	return nil
end
-- Text on the buy button, and whether it works
local function price(item, context)
	if item.id ~= 0 then
		return (context.prices[item.key] or item.price) .. " Robux", true
	elseif context.studio then
		return "Test (free)", true
	end
	return "Soon", false
end
function Interface.sells(key, context)
	local _, open = price(itemByKey(key), context)
	return open or (context.profile ~= nil and (context.profile.stock[key] or 0) > 0)
end
function Interface.breathText(context)
	local profile = context.profile
	if profile and profile.stock.breath > 0 then
		return "Use a Second Breath (" .. profile.stock.breath .. ")"
	elseif profile and Interface.sells("breath", context) then
		return "Stand up now: " .. price(itemByKey("breath"), context)
	end
	return nil
end

function Interface.draw(context)
	if not opened then
		return
	end
	clearList()
	local run, profile, send = context.run, context.profile, context.send
	if opened == "bench" then
		local scrap = run:GetAttribute("Scrap") or 0
		heading.Text = "Workbench"
		subheading.Text = "Shared scrap: " .. scrap
		for index, upgrade in Config.Upgrades do
			local level = run:GetAttribute("Upgrade_" .. upgrade.key) or 0
			local cost = upgrade.costs[level + 1]
			row(index, upgrade.name .. "  " .. level .. "/" .. #upgrade.costs, upgrade.info, if cost then cost .. " scrap" else "Done", cost ~= nil and scrap >= cost, function()
				send("upgrade", upgrade.key)
			end)
		end
		local flares = player:GetAttribute("carriedFlares") or 0
		row(9, "Flare  " .. flares .. "/" .. Config.MaxFlares, "Burns everything near it for " .. Config.FlareTime .. " seconds", Config.FlareCost .. " scrap", scrap >= Config.FlareCost and flares < Config.MaxFlares, function()
			send("buyFlare")
		end)
	elseif opened == "locker" and profile then
		heading.Text = "Locker"
		subheading.Text = "Shells: " .. profile.shells .. "    Best night: " .. profile.best .. "    Rescues: " .. profile.wins
		for index, class in Config.Classes do
			local owned, current = profile.owned[class.key] == true, profile.class == class.key
			row(index, class.name, class.info, if current then "Current" elseif owned then "Use" else class.cost .. " Shells", not current and (owned or profile.shells >= class.cost), function()
				send("class", class.key)
			end)
		end
		row(15, "Start over from day 1", "Only alone and by day. Erases the saved day " .. (profile.day or 1), "Restart", true, function()
			send("restart")
		end)
		for index, color in Config.LampColors do
			local owned, current = color.cost == 0 or profile.passes.colors or profile.owned["color_" .. color.key] == true, profile.color == color.key
			row(7 + index, color.name, "The light burns in this colour while you aim it", if current then "Current" elseif owned then "Use" else color.cost .. " Shells", not current and (owned or profile.shells >= color.cost), function()
				send("color", color.key)
			end)
		end
	elseif opened == "shop" and profile then
		heading.Text = "Shop"
		subheading.Text = "Shells: " .. profile.shells .. "    The watch can be won without buying anything"
		local lost = run:GetAttribute("LostDay") or 0
		-- Supplies that are waiting to be used come first
		for index, key in { "anchor", "crate", "breath" } do
			local amount = profile.stock[key]
			if amount > 0 then
				local ready, info = true, "Use it while you are down"
				if key == "anchor" then
					ready, info = lost > 0, if lost > 0 then "Take the whole crew back to day " .. lost else "Waits for the morning after a lost night"
				elseif key == "crate" then
					info = "Fill the tank now, +" .. Config.CrateScrap .. " scrap. One a day"
				else
					ready = player:GetAttribute("down") == true
				end
				row(index, "Your " .. itemByKey(key).name .. "  x" .. amount, info, if ready then "Use" else "Saved", ready, function()
					send("use", key)
				end)
			end
		end
		if profile.stock.flares > 0 then
			row(4, "Your bought flares  x" .. profile.stock.flares, "Thrown after the ones you carry", "Saved", false)
		end
		for index, item in Config.Passes do
			local label, open = price(item, context)
			local owned = profile.passes[item.key] == true
			row(10 + index, item.name, item.info, if owned then "Owned" else label, open and not owned, function()
				send("buy", item.key)
			end)
		end
		for index, item in Config.Products do
			local label, open = price(item, context)
			row(20 + index, item.name, item.info, label, open, function()
				send("buy", item.key)
			end)
		end
	end
end

function Interface.open(name, context)
	opened = name
	window.Visible = true
	Interface.draw(context)
end

-- Journal page
local paper = make("TextButton", screen, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(420, 240), BackgroundColor3 = rgb(206, 194, 164), Text = "", AutoButtonColor = false, Visible = false, ZIndex = 6 })
round(paper, 3)
local writing = text(paper, { Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -56, 1, -60), Font = Enum.Font.IndieFlower, TextSize = 24, TextColor3 = rgb(44, 36, 28), TextStrokeTransparency = 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 })
text(paper, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 28, 1, -12), Size = UDim2.new(1, -56, 0, 16), Text = "Tap to put it away", TextSize = 13, TextColor3 = rgb(110, 96, 76), TextStrokeTransparency = 1, ZIndex = 7 })
paper.Activated:Connect(function()
	paper.Visible = false
end)
function Interface.page(message)
	writing.Text = message
	paper.Visible = true
end

-- End of a run
local result = make("Frame", screen, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(4, 6, 8), BackgroundTransparency = 0.25, Visible = false, ZIndex = 8 })
local resultTitle = text(result, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(800, 50), Font = BOLD, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 9 })
local resultInfo = text(result, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(800, 60), TextSize = 19, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 9 })
function Interface.result(data)
	resultTitle.Text = data.reason
	resultTitle.TextColor3 = if data.won then AMBER else RED
	resultInfo.Text = "Nights survived: " .. data.nights .. "    Sent back to the sea: " .. data.kills .. (if data.won then "" else "\nYou wake up on day " .. (data.back or 1))
	result.Visible = true
end

-- Signs in the world ----------------------------------------------------------------
local function sign(message)
	local board = make("BillboardGui", gui, { Size = UDim2.fromOffset(150, 34), StudsOffsetWorldSpace = Vector3.new(0, 5, 0), AlwaysOnTop = true, MaxDistance = 400, Enabled = false })
	local label = text(board, { Size = UDim2.fromScale(1, 1), Font = BOLD, TextSize = 15, TextColor3 = AMBER, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Text = message })
	return function(target, visible, position)
		board.Adornee = target
		board.Enabled = visible and target ~= nil
		if board.Enabled and position then
			label.Text = message .. "\n" .. math.floor((target.Position - position).Magnitude) .. " studs"
		end
	end
end
Interface.fuelSign = sign("Load fuel")
Interface.benchSign = sign("Store scrap")
Interface.castawaySign = sign("Castaway")

-- What should this player do now? One short line, always.
function Interface.objective(run, me)
	local phase, fuel, tank = run.Phase, run.Fuel, run.Tank
	local carryingFuel = me.wood + me.oil > 0
	local used = me.wood * Config.Weight.wood + me.oil * Config.Weight.oil + me.scrap * Config.Weight.scrap
	if me.down then
		return "You are down. Wait for a keeper to help you up"
	elseif phase == "over" or phase == "won" then
		return ""
	elseif run.Leaking and not me.operating then
		return "The tank is leaking! Hold R at the generator to patch it"
	elseif run.Castaway == "guided" and run.Guide == player.UserId then
		return "Lead the castaway to the cottage door"
	elseif run.Boss and me.operating then
		return "Keep the light on the giant until it falls"
	elseif me.operating then
		return "Turn the light. Hold it on them until they burn"
	elseif carryingFuel and (used >= Config.BagSize + run.BagBonus + me.pocket - 1 or phase == "night") then
		return "Load the fuel into the generator by the lighthouse"
	elseif phase == "day" then
		if fuel < tank * 0.85 then
			return "Gather driftwood and oil on the beach before dark"
		elseif me.scrap > 0 or run.Scrap >= 3 then
			return "Take scrap to the workbench in the cottage"
		end
		return "The tank is full. Look for scrap, or climb to the lamp"
	elseif fuel <= 0 then
		return "The lamp is out! Bring any fuel, now"
	elseif fuel < 25 then
		return "The lamp is running low. Bring fuel"
	elseif run.Castaway == "waiting" and run.Operator ~= 0 then
		return "Somebody is calling on the beach. Go and get them"
	elseif run.Operator == 0 then
		return "Climb the lighthouse and aim the light"
	end
	return "Protect the generator. Your torch slows them"
end

function Interface.update(run, me, danger, hurt)
	local minutes = string.format("%d:%02d", run.Time // 60, run.Time % 60)
	if run.Phase == "night" then
		title.Text = (if run.Storm then "STORM NIGHT " else "NIGHT ") .. run.Night .. " OF " .. Config.Nights .. "   dawn in " .. minutes
	elseif run.Phase == "day" then
		title.Text = "DAY " .. run.Night .. " OF " .. Config.Nights .. "   dark in " .. minutes
		result.Visible = false
	else
		title.Text = "The watch continues in " .. run.Time
	end
	objective.Text = Interface.objective(run, me)
	local event = Config.Events[run.Event]
	tonight.Text = if not event or run.Phase == "over" or run.Phase == "won" then "" elseif run.Phase == "day" then "Chapter " .. run.Chapter .. ", " .. Config.Chapters[run.Chapter].name .. ".  Tonight: " .. event.name .. ". " .. event.info else event.name
	drawCards(run, opened ~= nil)
	boss.Visible = run.Boss ~= nil
	bossBar.Size = UDim2.fromScale(run.Boss or 0, 1)
	setFuel(run.Fuel, run.Tank, if run.Fuel < 25 then RED else nil)
	setBattery(me.battery, 100)
	local size = Config.BagSize + run.BagBonus + me.pocket + (if me.class == "runner" then 1 else 0)
	local used = me.wood * Config.Weight.wood + me.oil * Config.Weight.oil + me.scrap * Config.Weight.scrap
	bag.Text = "Bag " .. used .. "/" .. size .. "   Wood " .. me.wood .. "  Oil " .. me.oil .. "  Scrap " .. me.scrap
	Interface.torchButton.TextColor3 = if me.flash then AMBER else PAPER
	Interface.flareButton.Text = "Flare [G]\n" .. me.flares
	Interface.torchButton.Visible = not me.operating
	Interface.flareButton.Visible = not me.operating
	Interface.leaveButton.Visible = me.operating
	Interface.shopButton.Visible = not me.operating
	Interface.breathButton.Visible = run.Breath ~= nil and opened == nil
	Interface.breathButton.Text = run.Breath or ""
	alarm.Visible = run.Phase == "night" and run.DarkLeft > 0
	alarm.Text = "THE LIGHT IS OUT   " .. run.DarkLeft
	local fear = math.clamp((26 - danger) / 26, 0, 1) * 0.12
	edge.BackgroundTransparency = 1 - math.clamp(fear + hurt * 0.45 + (if me.down then 0.3 else 0), 0, 0.6)
end

return Interface
