-- Everything on the screen: money, speed, combo, stars, small map, windows and the buttons for phones.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local CityMap = require(Shared.CityMap)

local Interface = {}
local player = Players.LocalPlayer
local rgb = Color3.fromRGB
local INK, PANEL, PAPER, DIM = rgb(14, 15, 19), rgb(26, 28, 34), rgb(240, 241, 244), rgb(160, 165, 176)
local HOT, RED, GREEN, GOLD, BLUE = rgb(255, 98, 24), rgb(236, 56, 52), rgb(84, 214, 122), rgb(255, 200, 66), rgb(64, 148, 255)
local BOLD, PLAIN = Enum.Font.GothamBold, Enum.Font.GothamMedium
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local at, off, full, vec = UDim2.new, UDim2.fromOffset, UDim2.fromScale, Vector2.new

Interface.send = function(...) end
Interface.touch = {}
Interface.view = function() end
Interface.lift = function() end
Interface.trick = function(...) end
Interface.riding = false
Interface.opened = function(...) end
Interface.window = nil -- name of the open window
Interface.device = "keys"
Interface.closest = "bikes"

local function make(class, parent, properties)
	local item = Instance.new(class)
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	for key, value in properties do
		item[key] = value
	end
	item.Parent = parent
	return item
end
local function round(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius or 8) })
	return parent
end
local function text(parent, properties)
	local item = make("TextLabel", parent, { BackgroundTransparency = 1, Font = PLAIN, TextColor3 = PAPER, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	for key, value in properties do
		item[key] = value
	end
	return item
end
local function button(parent, properties)
	local item = make("TextButton", parent, { BackgroundColor3 = PANEL, Font = BOLD, TextColor3 = PAPER, TextSize = 15, AutoButtonColor = true, Text = "" })
	for key, value in properties do
		item[key] = value
	end
	return round(item)
end

local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "WheelieOutlaws", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 })
Interface.gui = gui
local screen = make("Frame", gui, { Size = full(1, 1), BackgroundTransparency = 1 })
local scale = make("UIScale", screen, { Scale = 1 })
local function fit()
	local size = gui.AbsoluteSize
	local value = math.clamp(math.min(size.X / 1180, size.Y / 640), 0.58, 1.6)
	scale.Scale = value
	screen.Size = full(1 / value, 1 / value)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- Goggles in first person: the edge of the frame and a tinted lens ----------------------------------------------
local lens = make("Frame", gui, { Size = full(1, 1), BackgroundTransparency = 0.88, Visible = false, ZIndex = 0 })
local rim = {}
for index, spot in { { full(0.5, 0), vec(0.5, 0.62), full(1.2, 0.28) }, { full(0.5, 1), vec(0.5, 0.42), full(1.2, 0.3) }, { full(0, 0.5), vec(0.72, 0.5), full(0.18, 1.3) }, { full(1, 0.5), vec(0.28, 0.5), full(0.18, 1.3) } } do
	rim[index] = make("Frame", lens, { Position = spot[1], AnchorPoint = spot[2], Size = spot[3], BackgroundColor3 = INK })
	make("UICorner", rim[index], { CornerRadius = UDim.new(0.5, 0) })
end
function Interface.goggles(key)
	local item = key and Logic.find(Config.Goggles, key)
	lens.Visible = item ~= nil and item.lens ~= nil
	if lens.Visible then
		lens.BackgroundColor3 = rgb(item.lens[1], item.lens[2], item.lens[3])
		for _, side in rim do
			side.BackgroundColor3 = rgb(item.color[1], item.color[2], item.color[3])
		end
	end
end

-- Top left: money -------------------------------------------------------------------------------------------------
local cash = text(screen, { Position = off(20, 52), Size = off(300, 34), Font = BOLD, TextSize = 30, TextColor3 = GREEN, TextStrokeTransparency = 0.6, Text = "$0" })
local bikeName = text(screen, { Position = off(20, 86), Size = off(300, 20), TextSize = 15, TextColor3 = DIM, TextStrokeTransparency = 0.7 })
local menuRow = make("Frame", screen, { Position = off(20, 114), Size = off(400, 40), BackgroundTransparency = 1 })
make("UIListLayout", menuRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
local menuButton = button(menuRow, { Size = off(92, 38), Text = "MENU", LayoutOrder = 1, BackgroundTransparency = 0.15 })
local cameraButton = button(menuRow, { Size = off(104, 38), Text = "CAMERA", LayoutOrder = 2, BackgroundTransparency = 0.15, Visible = false })
local policeButton = button(menuRow, { Size = off(150, 38), Text = "POLICE: EASY", TextSize = 14, LayoutOrder = 3, BackgroundTransparency = 0.15 })
local shopButton = button(screen, { AnchorPoint = vec(0.5, 0), Position = at(0.5, 0, 0, 150), Size = off(260, 46), BackgroundColor3 = HOT, TextSize = 17, Visible = false })

-- Top middle: stars and arrest bar ----------------------------------------------------------------------------------
local starRow = make("Frame", screen, { AnchorPoint = vec(0.5, 0), Position = at(0.5, 0, 0, 14), Size = off(220, 40), BackgroundTransparency = 1, Visible = false })
local stars = {}
for index = 1, 5 do
	stars[index] = text(starRow, { Position = off((index - 1) * 44, 0), Size = off(44, 40), Font = BOLD, TextSize = 36, Text = "★", TextXAlignment = CENTER, TextStrokeTransparency = 0.5 })
end
local bustBack = round(make("Frame", screen, { AnchorPoint = vec(0.5, 0), Position = at(0.5, 0, 0, 60), Size = off(220, 10), BackgroundColor3 = PANEL, Visible = false }), 5)
local bustBar = round(make("Frame", bustBack, { Size = full(0, 1), BackgroundColor3 = RED }), 5)

-- Middle: combo --------------------------------------------------------------------------------------------------------
local combo = make("Frame", screen, { AnchorPoint = vec(0.5, 0), Position = at(0.5, 0, 0, 78), Size = off(460, 76), BackgroundTransparency = 1, Visible = false })
local comboMoney = text(combo, { Size = at(1, 0, 0, 38), Font = BOLD, TextSize = 34, TextXAlignment = CENTER, TextColor3 = GOLD, TextStrokeTransparency = 0.5 })
local comboWords = text(combo, { Position = off(0, 38), Size = at(1, 0, 0, 20), TextSize = 16, TextXAlignment = CENTER, TextStrokeTransparency = 0.6 })
local comboBack = round(make("Frame", combo, { AnchorPoint = vec(0.5, 0), Position = at(0.5, 0, 0, 64), Size = off(200, 5), BackgroundColor3 = PANEL }), 3)
local comboBar = round(make("Frame", comboBack, { Size = full(1, 1), BackgroundColor3 = GOLD }), 3)
local paid = text(screen, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.36), Size = off(600, 60), Font = BOLD, TextSize = 44, TextXAlignment = CENTER, TextColor3 = GREEN, TextStrokeTransparency = 0.4, TextTransparency = 1 })
local function flash(words, tone)
	paid.Text, paid.TextColor3 = words, tone
	paid.TextTransparency, paid.TextStrokeTransparency = 0, 0.4
	paid.Position = full(0.5, 0.38)
	TweenService:Create(paid, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1, Position = full(0.5, 0.31) }):Play()
end
Interface.flash = flash

local running = false -- a combo is going on
function Interface.combo(money, mult, idle, words)
	combo.Visible = money > 0 or words ~= ""
	running = combo.Visible
	comboMoney.Text = "$" .. Logic.commas(money) .. "  x" .. string.format("%.2f", mult):gsub("0$", ""):gsub("%.0$", "")
	comboWords.Text = words
	comboBar.Size = full(math.clamp(1 - idle / Config.Combo.Window, 0, 1), 1)
end
local combos = 0
function Interface.paid(amount, best)
	combo.Visible = false
	running = false
	combos += 1
	flash((if best then "NEW BEST  " else "") .. "+$" .. Logic.commas(amount), if best then GOLD else GREEN)
end

-- Bottom right: speed and boost ---------------------------------------------------------------------------------------------
local meter = make("Frame", screen, { AnchorPoint = vec(1, 1), Position = at(1, -24, 1, -20), Size = off(210, 96), BackgroundTransparency = 1 })
local speed = text(meter, { Size = at(1, -52, 0, 64), Font = BOLD, TextSize = 58, TextXAlignment = RIGHT, TextStrokeTransparency = 0.6, Text = "0" })
text(meter, { Position = at(1, -46, 0, 34), Size = off(46, 20), TextSize = 15, TextColor3 = DIM, Text = "km/h" })
local boostBack = round(make("Frame", meter, { Position = off(0, 72), Size = at(1, 0, 0, 9), BackgroundColor3 = PANEL }), 4)
local boostBar = round(make("Frame", boostBack, { Size = full(1, 1), BackgroundColor3 = BLUE }), 4)

-- How to do a combo: the steps light up as the rider does them ----------------------------------------------------------------
local guide = round(make("Frame", screen, { Position = off(20, 166), Size = off(330, 246), BackgroundColor3 = INK, BackgroundTransparency = 0.35, Visible = false }), 10)
text(guide, { Position = off(12, 8), Size = off(300, 20), Font = BOLD, TextSize = 15, TextColor3 = HOT, Text = "HOW TO DO A COMBO" })
local steps, chips = {}, {}
for index = 1, 5 do
	steps[index] = text(guide, { Position = off(12, 12 + index * 20), Size = off(312, 20), TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd })
end
for index, item in Config.Tricks do
	local column, line = (index - 1) % 2, (index - 1) // 2
	chips[item.key] = round(text(guide, { Position = off(12 + column * 154, 140 + line * 25), Size = off(148, 22), BackgroundTransparency = 0.2, BackgroundColor3 = PANEL, TextSize = 13, Text = "  " .. index .. "  " .. item.name }), 6)
end
local WORDS = {
	keys = { "1. Hold W and press CTRL: the front goes up", "2. W lifts higher, S brings it lower", "3. Press 1-8 for a trick. New tricks pay more", "4. More W: scrape the fender for the best money", "5. CTRL again to come down. Then you get paid" },
	pad = { "1. Hold RT and press A: the front goes up", "2. RT lifts higher, LT brings it lower", "3. D-pad (or LB + D-pad) for a trick", "4. More RT: scrape the fender for the best money", "5. A again to come down. Then you get paid" },
	touch = { "1. Hold GAS and tap WHEELIE: the front goes up", "2. GAS lifts higher, BRAKE brings it lower", "3. Tap a trick. New tricks pay more", "4. More GAS: scrape the fender for the best money", "5. WHEELIE again to come down. You get paid" },
}
local careful = text(screen, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.3), Size = off(600, 40), Font = BOLD, TextSize = 30, TextXAlignment = CENTER, TextColor3 = RED, TextStrokeTransparency = 0.3, Text = "EASE OFF THE GAS!", Visible = false })
local tips -- nil: until the player has done some combos; true or false: chosen in Settings
local tapped = {} -- buttons for phones that show what is on

local function tipsOn()
	return if tips == nil then combos < 4 else tips
end

function Interface.ride(state, kmh, lifted, trick)
	speed.Text = tostring(math.floor(kmh + 0.5))
	boostBar.Size = full(if state then state.boost else 1, 1)
	boostBar.BackgroundColor3 = if state and state.boosting then HOT else BLUE
	guide.Visible = state ~= nil and tipsOn() and Interface.window == nil
	careful.Visible = state ~= nil and state.fender > Config.Wheelie.FenderSeconds * 0.45
	for key, item in tapped do
		item.BackgroundColor3 = if key == trick or (key == "wheelie" and lifted) then HOT else PANEL
	end
	if not guide.Visible then
		return
	end
	local up = state.pitch > 15
	local now = if not up then (if running then 5 else 1) elseif trick ~= "" then 4 elseif state.pitch > 40 then 3 else 2
	local words = WORDS[Interface.device] or WORDS.keys
	for index, line in steps do
		line.Text = words[index]
		line.TextColor3 = if index == now then GOLD elseif index < now then GREEN else PAPER
	end
	for key, chip in chips do
		chip.BackgroundColor3 = if key == trick then HOT else PANEL
	end
end

-- Small map -----------------------------------------------------------------------------------------------------------------------
local MAP, SPAN = 150, 900 -- pixels, studs shown
local map = make("Frame", screen, { AnchorPoint = vec(1, 0), Position = at(1, -24, 0, 52), Size = off(MAP, MAP), BackgroundColor3 = rgb(38, 46, 40), BackgroundTransparency = 0.1, ClipsDescendants = true })
round(map, 10)
local board = make("Frame", map, { BackgroundTransparency = 1, Size = off(1, 1) })
local function px(studs)
	return studs * MAP / SPAN
end
local function area(x0, z0, x1, z1, tone, order)
	return make("Frame", board, { Position = off(px(x0), px(z0)), Size = off(px(x1 - x0), px(z1 - z0)), BackgroundColor3 = tone, ZIndex = order or 1 })
end
do
	-- Curved shapes drawn as flat rows
	local function shape(points, step, tone, order)
		CityMap.rows(points, step, function(x0, z0, x1, z1)
			area(x0, z0, x1, z1 + 1, tone, order)
		end)
	end
	shape(CityMap.outline(20, 120), 14, rgb(196, 176, 130), 1)
	shape(CityMap.outline(0, 120), 14, rgb(74, 78, 88), 1)
	for column = 1, CityMap.N do
		for row = 1, CityMap.N do
			local use = CityMap.use(column, row)
			local tone = if use == "dealer" then HOT elseif use == "service" then BLUE elseif use == "police" then rgb(150, 40, 48) elseif use == "stunt" then rgb(150, 120, 50) elseif use == "plaza" then rgb(66, 108, 70) else rgb(44, 47, 55)
			shape(CityMap.blockOutline(column, row), 18, tone, 2)
		end
	end
	local P = CityMap.Park
	shape(CityMap.parkOutline(60), 14, rgb(96, 122, 70), 2)
	area(P.x0, -30, P.x1 - 40, 30, rgb(126, 96, 62), 3)
end
local function dot(size, tone, order)
	return round(make("Frame", map, { AnchorPoint = vec(0.5, 0.5), Size = off(size, size), BackgroundColor3 = tone, ZIndex = order, Visible = false }), size)
end
local me = text(map, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.5), Size = off(20, 20), Text = "▲", TextSize = 17, TextXAlignment = CENTER, TextStrokeTransparency = 0.3, ZIndex = 6 })
local dots = {}
function Interface.map(place, yaw, units)
	board.Position = off(MAP / 2 - px(place.X), MAP / 2 - px(place.Z))
	me.Rotation = -math.deg(yaw)
	local index = 0
	for _, unit in units do
		local x, z = px(unit.x - place.X), px(unit.z - place.Z)
		if math.abs(x) < MAP / 2 and math.abs(z) < MAP / 2 then
			index += 1
			dots[index] = dots[index] or dot(8, RED, 5)
			dots[index].Position = off(MAP / 2 + x, MAP / 2 + z)
			dots[index].BackgroundColor3 = if unit.chase then RED else BLUE
			dots[index].Visible = true
		end
	end
	for rest = index + 1, #dots do
		dots[rest].Visible = false
	end
end

function Interface.police(count, visible, bust)
	starRow.Visible = count > 0
	for index, star in stars do
		star.TextColor3 = if index <= count then GOLD else rgb(70, 72, 80)
		star.TextTransparency = if index <= count and not visible and math.floor(os.clock() * 3) % 2 == 0 then 0.6 else 0
	end
	bustBack.Visible = bust > 0.02
	bustBar.Size = full(math.clamp(bust, 0, 1), 1)
end

-- Messages ---------------------------------------------------------------------------------------------------------------------------
local notices = make("Frame", screen, { AnchorPoint = vec(0, 1), Position = at(0, 20, 1, -20), Size = off(340, 200), ZIndex = 4, BackgroundTransparency = 1 })
make("UIListLayout", notices, { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local TONES = { good = GREEN, warn = GOLD, bad = RED, info = BLUE }
local count = 0
function Interface.notice(kind, words)
	if words == "" then
		return
	end
	count += 1
	local item = round(make("Frame", notices, { Size = off(330, 38), BackgroundColor3 = INK, BackgroundTransparency = 0.2, LayoutOrder = count }), 6)
	make("Frame", item, { Size = at(0, 4, 1, 0), BackgroundColor3 = TONES[kind] or PAPER })
	text(item, { Position = off(14, 0), Size = at(1, -20, 1, 0), Text = words, TextSize = 14, TextWrapped = true })
	task.delay(4.5, item.Destroy, item)
	local list = {}
	for _, child in notices:GetChildren() do
		if child:IsA("Frame") then
			table.insert(list, child)
		end
	end
	if #list > 4 then
		table.sort(list, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		list[1]:Destroy()
	end
end

-- Windows -------------------------------------------------------------------------------------------------------------------------------
local window = make("Frame", screen, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.52), Size = off(760, 480), BackgroundColor3 = INK, BackgroundTransparency = 0.04, Visible = false, ZIndex = 20, Active = true })
round(window, 14)
make("UIStroke", window, { Color = HOT, Thickness = 2, Transparency = 0.3 })
local title = text(window, { Position = off(22, 14), Size = off(420, 30), Font = BOLD, TextSize = 24, ZIndex = 21 })
local purse = text(window, { AnchorPoint = vec(1, 0), Position = at(1, -70, 0, 16), Size = off(220, 26), Font = BOLD, TextSize = 18, TextColor3 = GREEN, TextXAlignment = RIGHT, ZIndex = 21 })
local close = button(window, { AnchorPoint = vec(1, 0), Position = at(1, -14, 0, 12), Size = off(40, 36), Text = "X", BackgroundColor3 = RED, ZIndex = 21 })
local tabs = make("Frame", window, { Position = off(18, 56), Size = at(1, -36, 0, 36), BackgroundTransparency = 1, ZIndex = 21 })
make("UIListLayout", tabs, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local list = make("ScrollingFrame", window, { Position = off(18, 102), Size = at(1, -36, 1, -118), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = off(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 21 })
make("UIListLayout", list, { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder })

local profile
local nearDealer, nearService = false, false
local tab, sub = "bikes", "upgrades"
local codeText = ""
local order = 0

local function heading(words)
	order += 1
	text(list, { Size = at(1, -10, 0, 26), Font = BOLD, TextSize = 16, TextColor3 = HOT, Text = words, LayoutOrder = order, ZIndex = 21 })
end
-- One line of a window: color dot, name, explanation and a button
local function row(name, info, label, tone, action, swatch)
	order += 1
	local item = round(make("Frame", list, { Size = at(1, -10, 0, 54), BackgroundColor3 = PANEL, LayoutOrder = order, ZIndex = 21 }))
	local left = 14
	if swatch then
		round(make("Frame", item, { AnchorPoint = vec(0, 0.5), Position = at(0, 14, 0.5, 0), Size = off(30, 30), BackgroundColor3 = swatch, ZIndex = 22 }), 15)
		left = 56
	end
	text(item, { Position = off(left, 7), Size = at(1, -left - 170, 0, 20), Font = BOLD, TextSize = 16, Text = name, ZIndex = 22, TextTruncate = Enum.TextTruncate.AtEnd })
	text(item, { Position = off(left, 28), Size = at(1, -left - 170, 0, 18), TextSize = 13, TextColor3 = DIM, Text = info, ZIndex = 22, TextTruncate = Enum.TextTruncate.AtEnd })
	if label then
		local click = button(item, { AnchorPoint = vec(1, 0.5), Position = at(1, -10, 0.5, 0), Size = off(146, 38), Text = label, BackgroundColor3 = tone or HOT, ZIndex = 22 })
		if action then
			click.Activated:Connect(action)
		else
			click.AutoButtonColor, click.Active, click.Selectable = false, false, false
			click.TextColor3 = DIM
		end
	end
end
local GREY = rgb(52, 55, 64)
local function price(value)
	return "$" .. Logic.commas(value)
end
local function ask(...)
	local values = { ... }
	return function()
		Interface.send(table.unpack(values))
	end
end
local function tint(list_)
	return list_ and rgb(list_[1], list_[2], list_[3])
end

local pages = {}
-- Taking a bike out closes the window: the player sits on it right away
local function takeOut(key)
	return function()
		Interface.send("choose", key)
		Interface.close()
	end
end
function pages.bikes()
	local function facts(item)
		local own = profile.vehicles[item.key]
		local stats = Logic.stats(item.key, own and own.up, { tire = own and own.tire })
		return string.format("%d km/h now, up to %d km/h with all upgrades", math.floor(stats.speed + 0.5), math.floor(math.min(item.speed * 2, Config.MaxSpeed)))
	end
	heading("YOUR BIKES")
	for _, item in Config.Vehicles do
		if profile.vehicles[item.key] then
			if profile.current == item.key and Interface.riding then
				row(item.name, facts(item), "RIDING", GREY)
			else
				row(item.name, facts(item), "TAKE OUT", GREEN, takeOut(item.key))
			end
		end
	end
	if not nearDealer then
		heading("New bikes are sold at the dealership (orange on the map).")
	end
	for _, kind in { "Electric", "Petrol", "ATV" } do
		heading(string.upper(kind))
		for _, item in Config.Vehicles do
			if item.kind == kind and not profile.vehicles[item.key] then
				local can = nearDealer and profile.cash >= item.price
				row(item.name, facts(item), price(item.price), if can then HOT else GREY, if can then ask("buy", item.key) else nil)
			end
		end
	end
end

function pages.workshop()
	local own = profile.vehicles[profile.current]
	local item = Logic.vehicles[profile.current]
	if not nearService then
		heading("Ride to the workshop next to the dealership (blue on the map) to change your bike.")
	end
	local function offer(name, info, cost, owned, active, action, swatch)
		if active then
			row(name, info, "ON", GREY, nil, swatch)
		else
			local can = nearService and (owned or profile.cash >= cost)
			row(name, info, if owned or cost == 0 then "USE" else price(cost), if can then HOT else GREY, if can then action else nil, swatch)
		end
	end
	if sub == "upgrades" then
		heading(item.name)
		for _, upgrade in Config.Upgrades do
			local level = Logic.levelOf(own, upgrade.key)
			local info = upgrade.info
			if upgrade.key == "battery" and item.kind == "Electric" then
				local packs = if item.key == "varg" then Config.BigBatteries else Config.Batteries
				local pack = packs[math.min(level + 1, #packs)]
				info = (if level < upgrade.max then "Next: " else "Fitted: ") .. pack.name .. ", " .. Logic.commas(pack.watts) .. " W"
			end
			local label = upgrade.name .. "  " .. level .. "/" .. upgrade.max
			if level >= upgrade.max then
				row(label, info, "MAX", GREY)
			else
				local cost = Logic.upgradeCost(profile.current, upgrade.key, level)
				local can = nearService and profile.cash >= cost
				row(label, info, price(cost), if can then HOT else GREY, if can then ask("upgrade", upgrade.key) else nil)
			end
		end
	elseif sub == "paint" then
		for _, part in Config.PaintParts do
			heading(string.upper(part.name))
			for _, paint in Config.Paints do
				offer(paint.name, part.name, paint.price, own.paints[part.key .. "_" .. paint.key] or paint.price == 0, (own.paint[part.key] or "stock") == paint.key, ask("paint", part.key, paint.key), tint(paint.color) or GREY)
			end
		end
	elseif sub == "tires" then
		for _, tire in Config.TireTypes do
			local info = if tire.road then string.format("Street grip x%.2f, dirt grip x%.2f", tire.road, tire.dirt) else "What the bike was sold with"
			offer(tire.name, info, tire.price, own.tires[tire.key] or tire.price == 0, own.tire == tire.key, ask("tire", tire.key))
		end
	else
		for _, light in Config.Lights do
			local free = own.lights[light.key] or light.price == 0 or (light.key == "gold" and profile.passes.vip)
			offer(light.name, "Light under the bike", light.price, free, own.light == light.key, ask("light", light.key), tint(light.color) or GREY)
		end
	end
end

function pages.style()
	for _, kind in { { "helmet", "HELMETS", Config.Helmets }, { "goggles", "GOGGLES", Config.Goggles }, { "outfit", "CLOTHES", Config.Outfits } } do
		heading(kind[2])
		for _, item in kind[3] do
			local owned = item.price == 0 or profile.gear[kind[1] .. "_" .. item.key]
			local swatch = tint(item.lens or item.color or item.top) or GREY
			if profile[kind[1]] == item.key then
				row(item.name, "", "WEARING", GREY, nil, swatch)
			else
				local can = owned or profile.cash >= item.price
				row(item.name, "", if owned then "WEAR" else price(item.price), if can then HOT else GREY, if can then ask("gear", kind[1], item.key) else nil, swatch)
			end
		end
	end
end

function pages.police()
	heading("HOW HARD SHOULD THE POLICE CHASE YOU?")
	for _, level in Config.Police.Levels do
		if profile.level == level.key then
			row(level.name, level.info, "ON", GREY)
		else
			row(level.name, level.info, "CHOOSE", HOT, ask("level", level.key))
		end
	end
	heading("Get out of sight to lose the stars one by one. Do not stop next to a police car.")
end

function pages.robux()
	for _, pass in Config.Passes do
		if profile.passes[pass.key] then
			row(pass.name, pass.info, "OWNED", GREY)
		elseif pass.id == 0 then
			row(pass.name, pass.info, "SOON", GREY)
		else
			row(pass.name, pass.info, "BUY", GREEN, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end)
		end
	end
	for _, product in Config.Products do
		if product.id == 0 then
			row(product.name, product.info, "SOON", GREY)
		else
			row(product.name, product.info, "BUY", GREEN, function()
				MarketplaceService:PromptProductPurchase(player, product.id)
			end)
		end
	end
end

function pages.codes()
	order += 1
	local item = round(make("Frame", list, { Size = at(1, -10, 0, 64), BackgroundColor3 = PANEL, LayoutOrder = order, ZIndex = 21 }))
	local box = round(make("TextBox", item, { Position = off(12, 11), Size = at(1, -184, 0, 42), BackgroundColor3 = INK, Font = BOLD, TextColor3 = PAPER, PlaceholderText = "Type a code", TextSize = 18, Text = codeText, ClearTextOnFocus = false, ZIndex = 22 }))
	box:GetPropertyChangedSignal("Text"):Connect(function()
		codeText = string.sub(box.Text, 1, 60)
	end)
	local function redeem()
		if codeText ~= "" then
			Interface.send("code", codeText)
			codeText = ""
			box.Text = ""
		end
	end
	box.FocusLost:Connect(function(enter)
		if enter then
			redeem()
		end
	end)
	button(item, { AnchorPoint = vec(1, 0.5), Position = at(1, -10, 0.5, 0), Size = off(146, 42), Text = "REDEEM", BackgroundColor3 = HOT, ZIndex = 22 }).Activated:Connect(redeem)
	heading("Every code works one time.")
end

function pages.help()
	row("Wheelie balance help", "Off: you hold the bike up all by yourself", if profile.assist then "ON" else "OFF", if profile.assist then GREEN else GREY, function()
		Interface.send("assist", not profile.assist)
	end)
	row("On-screen tips", "How to do a combo, step by step", if tipsOn() then "SHOWN" else "HIDDEN", if tipsOn() then GREEN else GREY, function()
		tips = not tipsOn()
		Interface.redraw()
	end)
	row("Back to the dealership", "Only when no police is after you", "GO", HOT, function()
		Interface.send("home")
		Interface.close()
	end)
	heading("CONTROLS")
	for _, line in {
		{ "Gas / brake / steer", "W S A D     Pad: RT, LT, left stick" },
		{ "Wheelie", "Ctrl or Shift: up. Press again: down     Pad: A" },
		{ "Turn in a wheelie", "A, D: lean over. Too much lean brings the front down" },
		{ "Tricks", "1 to 8: start. Same key: stop     Pad: D-pad, LB + D-pad" },
		{ "Drift / stoppie / boost", "Space, Q, F     Pad: B, RB, X" },
		{ "Camera / menu", "C, M     Pad: right stick click, View button" },
		{ "Get off or on / lights", "E, L     Pad: Y" },
		{ "Back on the road / shop", "R, T     Pad: left stick click for the shop" },
	} do
		row(line[1], line[2])
	end
end

local TABS = { { "bikes", "BIKES" }, { "workshop", "WORKSHOP" }, { "style", "STYLE" }, { "police", "POLICE" }, { "robux", "ROBUX" }, { "codes", "CODES" }, { "help", "SETTINGS" } }
local TITLES = { bikes = "Bikes", workshop = "Workshop", style = "Rider style", police = "Police", robux = "Robux shop", codes = "Codes", help = "Settings" }
local SUBS = { { "upgrades", "Upgrades" }, { "paint", "Paint" }, { "tires", "Tires" }, { "lights", "Underglow" } }
local tabButtons = {}
local subRow = make("Frame", window, { Position = off(18, 98), Size = at(1, -36, 0, 34), BackgroundTransparency = 1, ZIndex = 21, Visible = false })
make("UIListLayout", subRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local subButtons = {}

local function draw(keep)
	if not profile or not window.Visible then
		return
	end
	local place = if keep then list.CanvasPosition else vec(0, 0)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	order = 0
	title.Text = TITLES[tab]
	purse.Text = price(profile.cash)
	for key, item in tabButtons do
		item.BackgroundColor3 = if key == tab then HOT else PANEL
	end
	for key, item in subButtons do
		item.BackgroundColor3 = if key == sub then BLUE else PANEL
	end
	subRow.Visible = tab == "workshop"
	list.Position = off(18, if subRow.Visible then 140 else 102)
	list.Size = at(1, -36, 1, if subRow.Visible then -156 else -118)
	pages[tab]()
	list.CanvasPosition = place
	if Interface.device == "pad" then
		task.defer(function()
			GuiService:Select(list)
		end)
	end
end
Interface.redraw = function()
	draw(true)
end
for index, item in TABS do
	local click = button(tabs, { Size = off(98, 36), Text = item[2], TextSize = 13, LayoutOrder = index, ZIndex = 22 })
	tabButtons[item[1]] = click
	click.Activated:Connect(function()
		tab = item[1]
		draw()
	end)
end
for index, item in SUBS do
	local click = button(subRow, { Size = off(130, 34), Text = item[2], TextSize = 14, LayoutOrder = index, ZIndex = 22 })
	subButtons[item[1]] = click
	click.Activated:Connect(function()
		sub = item[1]
		draw()
	end)
end

function Interface.open(name)
	tab = name or tab
	window.Visible = true
	Interface.window = tab
	Interface.opened(true)
	draw()
end
function Interface.close()
	window.Visible = false
	Interface.window = nil
	GuiService.SelectedObject = nil
	Interface.opened(false)
end
function Interface.toggle()
	if window.Visible then
		Interface.close()
	else
		Interface.open()
	end
end
close.Activated:Connect(Interface.close)
menuButton.Activated:Connect(Interface.toggle)
cameraButton.Activated:Connect(function()
	Interface.view()
end)
-- The name of the new view, for a moment
function Interface.seen(name)
	flash("CAMERA: " .. name, PAPER)
end
policeButton.Activated:Connect(function()
	Interface.open("police")
end)
function Interface.shop()
	if nearDealer or nearService then
		Interface.open(if nearService and not nearDealer then "workshop" elseif nearDealer and not nearService then "bikes" else Interface.closest)
	end
end
shopButton.Activated:Connect(Interface.shop)
UserInputService.InputBegan:Connect(function(item)
	if window.Visible and item.KeyCode == Enum.KeyCode.ButtonB then
		Interface.close()
	end
end)

function Interface.near(place)
	local function away(spot)
		return math.sqrt((place.X - spot.x) ^ 2 + (place.Z - spot.z) ^ 2)
	end
	local a, b = away(CityMap.Dealer), away(CityMap.Service)
	local dealer, service = a < 105, b < 100
	Interface.closest = if a < b then "bikes" else "workshop"
	shopButton.Visible = (dealer or service) and not window.Visible and not combo.Visible
	shopButton.Text = if Interface.closest == "bikes" then "OPEN DEALERSHIP  [T]" else "OPEN WORKSHOP  [T]"
	if dealer ~= nearDealer or service ~= nearService then
		nearDealer, nearService = dealer, service
		draw(true)
	end
end

function Interface.profile(data)
	profile = data
	cash.Text = price(data.cash)
	bikeName.Text = Logic.vehicles[data.current].name
	policeButton.Text = "POLICE: " .. string.upper(Logic.policeLevel(data.level).name)
	draw(true)
end

-- Buttons for phones --------------------------------------------------------------------------------------------------------------------------
local pads = make("Frame", screen, { Size = full(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })
local held = {}
local function hold(label, anchor, position, size, down, up)
	local item = button(pads, { AnchorPoint = anchor, Position = position, Size = size, Text = label, BackgroundTransparency = 0.45, TextSize = 16, ZIndex = 4, AutoButtonColor = false })
	local finger
	item.InputBegan:Connect(function(touch)
		if touch.UserInputType == Enum.UserInputType.Touch and not finger then
			finger = touch
			item.BackgroundTransparency = 0.1
			down()
		end
	end)
	held[item] = function()
		finger = nil
		item.BackgroundTransparency = 0.45
		up()
	end
	UserInputService.InputEnded:Connect(function(touch)
		if touch == finger then
			held[item]()
		end
	end)
	return item
end
local function flag(name)
	return function()
		Interface.touch[name] = true
	end, function()
		Interface.touch[name] = false
	end
end
local LB, RB = vec(0, 1), vec(1, 1)
hold("◀", LB, at(0, 24, 1, -30), off(96, 96), flag("left"))
hold("▶", LB, at(0, 132, 1, -30), off(96, 96), flag("right"))
hold("GAS", RB, at(1, -24, 1, -128), off(104, 104), flag("gas"))
hold("BRAKE", RB, at(1, -140, 1, -128), off(92, 74), flag("brake"))
-- One touch starts, the next one stops
local function tap(key, label, anchor, position, size, action)
	local item = button(pads, { AnchorPoint = anchor, Position = position, Size = size, Text = label, BackgroundTransparency = 0.35, TextSize = 16, ZIndex = 4, AutoButtonColor = false })
	item.InputBegan:Connect(function(touch)
		if touch.UserInputType == Enum.UserInputType.Touch then
			action()
		end
	end)
	tapped[key] = item
	return item
end
tap("wheelie", "WHEELIE", RB, at(1, -24, 1, -244), off(104, 84), function()
	Interface.lift()
end)
hold("DRIFT", RB, at(1, -140, 1, -214), off(92, 62), flag("drift"))
hold("BOOST", RB, at(1, -140, 1, -288), off(92, 62), flag("boost"))
for index, item in Config.Tricks do
	local column, line = (index - 1) % 4, (index - 1) // 4
	tap(item.key, item.name, vec(0.5, 1), at(0.5, (column - 1.5) * 92, 1, -64 - line * 46), off(86, 40), function()
		Interface.trick(item.key)
	end).TextSize = 11
end
local extra = make("Frame", pads, { Position = off(20, 162), Size = off(300, 38), BackgroundTransparency = 1 })
make("UIListLayout", extra, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
for index, item in { { "ON/OFF", function() Interface.send("mount") end }, { "RESET", function() Interface.send("reset") end } } do
	button(extra, { Size = off(76, 38), Text = item[1], TextSize = 13, LayoutOrder = index, BackgroundTransparency = 0.3 }).Activated:Connect(item[2])
end
local walkOn = button(screen, { AnchorPoint = vec(0.5, 1), Position = at(0.5, 0, 1, -70), Size = off(330, 50), BackgroundColor3 = HOT, TextSize = 16, Visible = false })
local beside = false -- the player's bike stands next to the player
walkOn.Activated:Connect(function()
	if beside then
		Interface.send("mount")
	else
		Interface.open("bikes")
	end
end)

-- Caught: a grey screen and one big word -----------------------------------------------------------------------------------------------
local grey = make("ColorCorrectionEffect", Lighting, { Name = "Caught", Enabled = false })
local caught = make("Frame", gui, { Size = full(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 1, Visible = false, ZIndex = 50 })
local band = make("Frame", caught, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.5), Size = full(1, 0), BackgroundColor3 = INK, BackgroundTransparency = 0.25, ClipsDescendants = true, ZIndex = 51 })
make("Frame", band, { Size = at(1, 0, 0, 5), BackgroundColor3 = BLUE, ZIndex = 52 })
make("Frame", band, { AnchorPoint = vec(0, 1), Position = full(0, 1), Size = at(1, 0, 0, 5), BackgroundColor3 = RED, ZIndex = 52 })
local word = text(band, { AnchorPoint = vec(0.5, 0.5), Position = full(0.5, 0.42), Size = full(0.9, 0.66), Font = Enum.Font.Bangers, TextScaled = true, TextXAlignment = CENTER, Text = "BUSTED", TextColor3 = PAPER, ZIndex = 53 })
make("UIStroke", word, { Color = HOT, Thickness = 4 })
local grow = make("UIScale", word, { Scale = 1 })
local fined = text(band, { AnchorPoint = vec(0.5, 1), Position = full(0.5, 0.94), Size = full(0.6, 0.17), Font = BOLD, TextScaled = true, TextXAlignment = CENTER, TextColor3 = RED, ZIndex = 53 })
function Interface.busted(fine)
	Interface.close()
	screen.Visible = false
	fined.Text = "-$" .. Logic.commas(fine)
	caught.Visible, grey.Enabled = true, true
	grey.Saturation, grey.Contrast, grey.Brightness = 0, 0, 0
	band.Size, grow.Scale, caught.BackgroundTransparency = full(1, 0), 1.7, 1
	local slow = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(grey, slow, { Saturation = -1, Contrast = 0.15, Brightness = -0.04 }):Play()
	TweenService:Create(caught, slow, { BackgroundTransparency = 0.65 }):Play()
	TweenService:Create(band, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = full(1, 0.36) }):Play()
	TweenService:Create(grow, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
function Interface.free()
	caught.Visible, grey.Enabled = false, false
	screen.Visible = true
end

-- distance: studs between the player on foot and the own bike, nil without a bike
function Interface.layout(device, riding, down, distance)
	Interface.device = device
	if riding ~= Interface.riding then
		Interface.riding = riding
		draw(true)
	end
	beside = distance ~= nil and distance < Config.Police.RemountRange
	walkOn.Text = if beside then "GET ON THE BIKE" .. (if device == "keys" then "  [E]" elseif device == "pad" then "  (Y)" else "") else "TAKE OUT YOUR BIKE" .. (if device == "keys" then "  [M]" elseif device == "pad" then "  (VIEW BUTTON)" else "")
	cameraButton.Visible = riding
	local phone = device == "touch"
	guide.Position = off(20, if phone then 206 else 166)
	guide.Size = off(330, if phone then 138 else 246)
	for _, chip in chips do
		chip.Visible = not phone
	end
	notices.Position = at(0, 20, 1, if phone then -140 else -20)
	local touch = device == "touch" and riding and not window.Visible
	if pads.Visible ~= touch then
		pads.Visible = touch
		if not touch then
			for _, release in held do
				release()
			end
		end
	end
	meter.Position = if device == "touch" then at(1, -24, 1, -6) else at(1, -24, 1, -20)
	meter.Visible = riding
	walkOn.Visible = not riding and not down and not window.Visible
end

return Interface
