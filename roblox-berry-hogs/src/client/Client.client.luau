-- Interface, hints and small animations. Works with touch, mouse and gamepad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Logic = require(ReplicatedStorage.Shared:WaitForChild("Logic"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("Action")
local player = Players.LocalPlayer
local state = nil

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(240, 70, 85)
local GREEN = Color3.fromRGB(70, 190, 90)
local BLUE = Color3.fromRGB(65, 140, 240)
local PURPLE = Color3.fromRGB(150, 90, 235)
local GRAY = Color3.fromRGB(130, 135, 150)
local PANEL = Color3.fromRGB(45, 42, 66)

local function make(class, props, parent)
	local object = Instance.new(class)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(object, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, object)
	return object
end

local function text(parent, props)
	local label = make("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = WHITE,
		TextSize = 20, TextWrapped = true, Text = "",
	}, parent)
	for key, value in props do
		label[key] = value
	end
	return label
end

local function button(parent, props, onClick)
	local b = round(make("TextButton", {
		Font = Enum.Font.FredokaOne, TextColor3 = WHITE, TextSize = 20, TextWrapped = true,
		BackgroundColor3 = BLUE, AutoButtonColor = true, Text = "",
	}, parent))
	for key, value in props do
		b[key] = value
	end
	b.Activated:Connect(onClick)
	return b
end

local function short(number)
	for _, unit in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e4, "K" } } do
		if number >= unit[1] then
			local size = if unit[2] == "K" then 1e3 else unit[1]
			return (string.format("%.1f", math.floor(number / size * 10) / 10):gsub("%.0$", "")) .. unit[2]
		end
	end
	return tostring(math.floor(number))
end

local gui = make("ScreenGui", { Name = "BerryHogs", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))
local scale = make("UIScale", {}, gui)
local camera = workspace.CurrentCamera
local function fit()
	local size = camera.ViewportSize
	scale.Scale = math.clamp(math.min(size.X / 800, size.Y / 480), 0.5, 1.4)
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

-- Sounds
local sounds = {}
for name, info in Config.Sounds do
	if info.id ~= "" then
		sounds[name] = make("Sound", { Name = name, SoundId = info.id, Volume = info.volume }, SoundService)
	end
end
if sounds.Music then
	sounds.Music.Looped = true
	sounds.Music:Play()
end
local function play(name, speed)
	if sounds[name] then
		sounds[name].PlaybackSpeed = speed or 1
		sounds[name]:Play()
	end
end

-- Top bar
local top = round(make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(420, 50),
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.15,
}, gui))
local coinsLabel = text(top, { Size = UDim2.fromScale(0.36, 1), TextSize = 24, TextColor3 = Color3.fromRGB(255, 215, 70) })
local bagLabel = text(top, { Position = UDim2.fromScale(0.36, 0), Size = UDim2.fromScale(0.42, 1), TextSize = 17 })
local multiplierLabel = text(top, { Position = UDim2.fromScale(0.78, 0), Size = UDim2.fromScale(0.22, 1), TextColor3 = Color3.fromRGB(140, 240, 150) })
local hint = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(460, 28),
	TextStrokeTransparency = 0.2,
})
local toast = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(460, 40),
	TextSize = 28, TextStrokeTransparency = 0, TextTransparency = 1,
})
local toastId = 0
local function showToast(message, color)
	toastId += 1
	local id = toastId
	toast.Text, toast.TextColor3 = message, color or WHITE
	toast.TextTransparency, toast.TextStrokeTransparency = 0, 0
	task.delay(2.2, function()
		if id == toastId then
			TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local busy = false
local function request(name, argument)
	if busy then
		return false
	end
	busy = true
	local called, success, message, extra = pcall(function()
		return action:InvokeServer(name, argument)
	end)
	busy = false
	if not called then
		showToast("Connection problem, try again", RED)
		return false
	end
	if message then
		showToast(message, if success then (extra and Config.Rarities[extra].color or GREEN) else RED)
	end
	return success, extra
end

-- Windows
local windows = {}
local function window(name, title)
	local frame = round(make("Frame", {
		Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromOffset(430, 330), BackgroundColor3 = PANEL, Visible = false, ZIndex = 5, Active = true,
	}, gui), 18)
	text(frame, { Text = title, TextSize = 26, Size = UDim2.new(1, -110, 0, 46), Position = UDim2.fromOffset(55, 0), ZIndex = 6 })
	button(frame, {
		Text = "X", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -50, 0, 6), BackgroundColor3 = RED, ZIndex = 6,
	}, function()
		frame.Visible = false
	end)
	windows[name] = frame
	return frame
end
local function toggle(name)
	for key, frame in windows do
		frame.Visible = key == name and not frame.Visible
	end
end

-- Egg window: the odds are always shown next to the button that spends coins.
local eggWindow = window("Egg", "Egg odds")
local oddsLabels = {}
for index, rarity in Config.Rarities do
	text(eggWindow, {
		Text = rarity.name, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(40, 24 + index * 27), Size = UDim2.fromOffset(180, 26), ZIndex = 6,
	})
	oddsLabels[index] = text(eggWindow, {
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(220, 24 + index * 27), Size = UDim2.fromOffset(170, 26), ZIndex = 6,
	})
end
local luckLabel = text(eggWindow, {
	Position = UDim2.fromOffset(20, 216), Size = UDim2.new(1, -40, 0, 38), TextSize = 15,
	TextColor3 = Color3.fromRGB(160, 240, 160), ZIndex = 6,
})
local hatchButton = button(eggWindow, {
	Position = UDim2.new(0.5, -150, 1, -68), Size = UDim2.fromOffset(300, 56), TextSize = 24, BackgroundColor3 = GREEN, ZIndex = 6,
}, function()
	local success, rarity = request("Hatch")
	if success then
		play("Hatch", 0.8 + (rarity or 1) * 0.12)
	end
end)

-- Rebirth window
local rebirthWindow = window("Rebirth", "Rebirth")
local rebirthText = text(rebirthWindow, { Position = UDim2.fromOffset(25, 60), Size = UDim2.new(1, -50, 0, 170), ZIndex = 6 })
local rebirthButton = button(rebirthWindow, {
	Position = UDim2.new(0.5, -150, 1, -76), Size = UDim2.fromOffset(300, 58), TextSize = 24, ZIndex = 6,
}, function()
	if request("Rebirth") then
		play("Hatch", 1.5)
		rebirthWindow.Visible = false
	end
end)

-- Code window
local codeWindow = window("Code", "Welcome code")
text(codeWindow, {
	Text = "Got a code from a video? Type it here for a gift.", Position = UDim2.fromOffset(25, 60),
	Size = UDim2.new(1, -50, 0, 50), ZIndex = 6,
})
local codeBox = round(make("TextBox", {
	Position = UDim2.new(0.5, -150, 0, 130), Size = UDim2.fromOffset(300, 56), BackgroundColor3 = WHITE,
	TextColor3 = PANEL, Font = Enum.Font.FredokaOne, TextSize = 26, PlaceholderText = "CODE", Text = "",
	ClearTextOnFocus = false, ZIndex = 6,
}, codeWindow))
button(codeWindow, {
	Text = "Redeem", Position = UDim2.new(0.5, -150, 0, 205), Size = UDim2.fromOffset(300, 56), BackgroundColor3 = GREEN, ZIndex = 6,
}, function()
	if request("Code", codeBox.Text) then
		play("Hatch", 1.3)
		codeWindow.Visible = false
	end
end)

-- Shop window
local shopWindow = window("Shop", "Shop")
local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(14, 54), Size = UDim2.new(1, -28, 1, -66), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 6,
}, shopWindow)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local shopRows = {}
local function addRow(item, order)
	local row = round(make("Frame", {
		Size = UDim2.new(1, -14, 0, 66), BackgroundColor3 = Color3.fromRGB(68, 63, 98), LayoutOrder = order, ZIndex = 6,
	}, list))
	text(row, {
		Text = item.name, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 5),
		Size = UDim2.new(1, -140, 0, 26), ZIndex = 7,
		TextColor3 = if item.skin and item.skin ~= "Shadow" then Config.Skins[item.skin].color else WHITE,
	})
	text(row, {
		Text = item.info, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 30),
		Size = UDim2.new(1, -140, 0, 32), ZIndex = 7, TextColor3 = Color3.fromRGB(215, 210, 235),
	})
	local buy = button(row, {
		Position = UDim2.new(1, -120, 0.5, -22), Size = UDim2.fromOffset(110, 44), TextSize = 17, ZIndex = 7,
	}, function()
		if item.skin and state and state.skins[item.skin] then
			request("EquipSkin", if state.skin == item.skin then "" else item.skin)
		else
			request("Buy", item.key)
		end
	end)
	table.insert(shopRows, { item = item, row = row, buy = buy })
end
for order, item in Config.Passes do
	addRow(item, order)
end
for order, item in Config.Products do
	addRow(item, 100 + order)
end

local function refreshShop()
	for _, entry in shopRows do
		local item, buy = entry.item, entry.buy
		local owned = state.passes[item.key] or (item.skin and state.skins[item.skin])
		entry.row.Visible = not (item.affectsEggs and state.restricted and not owned)
			and (not item.skin or owned or table.find(state.dailySkins, item.skin) ~= nil)
		if item.skin and owned then
			buy.Text = if state.skin == item.skin then "Take off" else "Wear"
			buy.BackgroundColor3 = PURPLE
		elseif owned then
			buy.Text, buy.BackgroundColor3 = "Owned", GRAY
		elseif item.id == 0 then
			buy.Text, buy.BackgroundColor3 = "Soon", GRAY
		else
			buy.Text, buy.BackgroundColor3 = item.price .. " Robux", GREEN
		end
	end
end

-- Side menu
local menu = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(112, 280),
	BackgroundTransparency = 1,
}, gui)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, menu)
local function menuButton(label, color, order, onClick)
	return button(menu, { Text = label, BackgroundColor3 = color, Size = UDim2.fromOffset(112, 46), TextSize = 19, LayoutOrder = order }, onClick)
end
local eggMenu = menuButton("Egg", GREEN, 1, function() toggle("Egg") end)
local mergeMenu = menuButton("Merge", GRAY, 2, function()
	if request("Merge") then
		play("Hatch", 1.2)
	end
end)
local rebirthMenu = menuButton("Rebirth", BLUE, 3, function() toggle("Rebirth") end)
menuButton("Shop", PURPLE, 4, function() toggle("Shop") end)
local codeMenu = menuButton("Code", RED, 5, function() toggle("Code") end)
local releaseMenu = menuButton("Release weakest", GRAY, 6, function() request("Release") end)
releaseMenu.TextSize = 15

-- Beam that points a new player to the next step
local world = workspace:WaitForChild("World")
local sellRing = world:WaitForChild("SellRing")
local egg = world:WaitForChild("EggStand"):WaitForChild("Egg")
egg:WaitForChild("EggPrompt").Triggered:Connect(function()
	if not eggWindow.Visible then
		toggle("Egg")
	end
end)
local targetPoint = make("Attachment", { Name = "GuideTarget" }, sellRing)
local beam = make("Beam", {
	Name = "Guide", Width0 = 1.2, Width1 = 1.2, FaceCamera = true, Enabled = false, LightEmission = 0.6,
	Color = ColorSequence.new(Color3.fromRGB(255, 230, 80)), Attachment1 = targetPoint,
}, sellRing)

local function guide()
	local message, target = "", nil
	if state.bagCount == 0 and not state.sold then
		message = "Walk over the berries on your plot"
		target = world.Plots:FindFirstChild("Plot" .. state.plot)
		target = target and target:FindFirstChild("Floor")
	elseif not state.sold then
		message, target = "Carry the berries to the red ring", sellRing
	elseif state.totalEggs == 0 then
		message, target = "Hatch your first egg!", egg
	elseif state.canMerge then
		message = "You can merge 3 hogs - tap Merge"
	elseif state.units >= Config.MaxUnits then
		message = "Plot full - release your weakest hog to make room"
	elseif state.coins >= state.rebirthCost then
		message = "Rebirth is ready!"
	end
	hint.Text = message
	local character = player.Character
	local from = character and character:FindFirstChild("HumanoidRootPart")
	from = from and from:FindFirstChild("RootAttachment")
	beam.Enabled = target ~= nil and from ~= nil
	if beam.Enabled then
		targetPoint.Parent = target
		beam.Attachment0 = from
	end
end

local lastLuck = nil
local function render()
	coinsLabel.Text = short(state.coins) .. " coins"
	bagLabel.Text = state.bagCount .. " berries = " .. short(state.bagValue)
	multiplierLabel.Text = "x" .. state.multiplier
	eggMenu.Text = "Egg " .. short(state.eggCost)
	eggMenu.BackgroundColor3 = if state.coins >= state.eggCost then GREEN else GRAY
	mergeMenu.BackgroundColor3 = if state.canMerge then PURPLE else GRAY
	rebirthMenu.BackgroundColor3 = if state.coins >= state.rebirthCost then GREEN else BLUE
	codeMenu.Visible = not state.codeUsed
	releaseMenu.Visible = state.units >= Config.MaxUnits and not state.canMerge

	local lucky = state.luck > 0
	if lucky ~= lastLuck then
		lastLuck = lucky
		for index, chance in Logic.odds(lucky) do
			oddsLabels[index].Text = string.format("%.4f%%", chance)
		end
	end
	luckLabel.Text = if lucky
		then string.format("Luck Boost is on: %d:%02d left. Odds above include it.", state.luck // 60, state.luck % 60)
		else (if state.restricted then "" else "Luck Boost rolls twice and keeps the better hog. Secret: 0.1% becomes 0.1999%.")
	hatchButton.Text = "Hatch for " .. short(state.eggCost) .. " coins"
	hatchButton.BackgroundColor3 = if state.coins >= state.eggCost then GREEN else GRAY

	rebirthText.Text = "Your berries will sell for " .. (state.rebirths + 2) .. "x instead of " .. (state.rebirths + 1)
		.. "x, forever.\n\nCoins and hogs reset. You keep skins, passes and one starter hog."
	rebirthButton.Text = "Rebirth for " .. short(state.rebirthCost) .. " coins"
	rebirthButton.BackgroundColor3 = if state.coins >= state.rebirthCost then GREEN else GRAY
	refreshShop()
	guide()
end

remotes:WaitForChild("State").OnClientEvent:Connect(function(newState)
	state = newState
	render()
end)
remotes:WaitForChild("Notice").OnClientEvent:Connect(function(kind, message)
	play(if kind == "Buy" then "Hatch" else kind, if kind == "Collect" then 0.9 + math.random() * 0.3 else 1)
	if message ~= "" then
		showToast(message, Color3.fromRGB(255, 215, 70))
	end
end)
