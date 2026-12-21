-- Runs the client script with stand-ins: every property name and type is checked,
-- every button is pressed. Writes a scene file for a preview picture.
-- lune run tests/client.luau [scene.json]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local process = require("@lune/process")
local serde = require("@lune/serde")

local place = roblox.deserializePlace(fs.readFile("BerryHogs.rbxlx"))
local workspace = place:GetService("Workspace")
local shared = place:GetService("ReplicatedStorage").Shared
local loaded, clicks, stateHandler, noticeHandler, promptHandler, calls = {}, {}, nil, nil, nil, {}

local function connection(save)
	return { Connect = function(_, handler) save(handler) end }
end
roblox.implementProperty("GuiButton", "Activated", function(b)
	return connection(function(handler) table.insert(clicks, { button = b, press = handler }) end)
end)
roblox.implementProperty("ProximityPrompt", "Triggered", function() return connection(function(h) promptHandler = h end) end)
roblox.implementProperty("RemoteEvent", "OnClientEvent", function(event)
	return connection(function(h) if event.Name == "State" then stateHandler = h else noticeHandler = h end end)
end)
roblox.implementMethod("RemoteFunction", "InvokeServer", function(_, name, argument)
	table.insert(calls, name .. ":" .. tostring(argument))
	return true, "OK", if name == "Hatch" then 3 else nil
end)
roblox.implementMethod("Instance", "WaitForChild", function(item, name)
	return item:FindFirstChild(name) or error("Client waits forever for " .. name)
end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function() return connection(function() end) end)
roblox.implementMethod("Sound", "Play", function() end)

local player = roblox.Instance.new("Player")
local playerGui = roblox.Instance.new("Folder")
playerGui.Name = "PlayerGui"
playerGui.Parent = player
local camera = { ViewportSize = roblox.Vector2.new(844, 390), GetPropertyChangedSignal = function() return connection(function() end) end }
local tween = { Create = function() return { Play = function() end } end }
local fakes = { Players = { LocalPlayer = player }, TweenService = tween }
local fakeGame = { GetService = function(_, name) return fakes[name] or place:GetService(name) end }
local fakeWorkspace = setmetatable({ CurrentCamera = camera, WaitForChild = function(_, n) return workspace:WaitForChild(n) end }, { __index = workspace })

local function run(instance, isClient)
	local env
	env = {
		game = fakeGame, workspace = if isClient then fakeWorkspace else workspace, script = instance,
		task = { delay = function() end, wait = task.wait, spawn = task.spawn }, warn = warn,
		require = function(module)
			local name = module:GetFullName()
			if loaded[name] == nil then loaded[name] = run(module) end
			return loaded[name]
		end,
	}
	for _, name in { "Instance", "Vector3", "Vector2", "CFrame", "Color3", "Enum", "UDim2", "UDim", "ColorSequence", "NumberSequence", "NumberRange" } do
		env[name] = roblox[name]
	end
	return luau.load(luau.compile(instance.Source), { debugName = instance.Name, environment = env })()
end

local server = place:GetService("ServerScriptService").Server
local World, HogModel, Config, Logic = run(server.World), run(server.HogModel), run(shared.Config), run(shared.Logic)
local plots = World.build()
local remotes = roblox.Instance.new("Folder")
remotes.Name = "Remotes"
for name, class in { State = "RemoteEvent", Notice = "RemoteEvent", Action = "RemoteFunction" } do
	local r = roblox.Instance.new(class)
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = place:GetService("ReplicatedStorage")
for slot = 1, 8 do
	HogModel.build({ rarity = math.min(slot, 6), level = if slot == 7 then 5 else 1 }, if slot == 8 then "Cyber" else "", plots[1].slots[slot]).Parent = plots[1].hogs
end

run(place:GetService("StarterPlayer").StarterPlayerScripts.Client, true)
local function state(changes)
	local s = {
		coins = 12345, bagCount = 7, bagValue = 340, multiplier = 2, units = 5, eggCost = 87, rebirthCost = 3750,
		rebirths = 1, totalEggs = 9, luck = 0, canMerge = false, sold = true, skins = {}, skin = "", codeUsed = false,
		passes = {}, restricted = false, dailySkins = Logic.dailySkins(1), plot = 1,
	}
	for k, v in changes do s[k] = v end
	return s
end
local gui = playerGui.BerryHogs
stateHandler(state({ sold = false, bagCount = 0, totalEggs = 0 }))
stateHandler(state({ sold = false }))
stateHandler(state({ totalEggs = 0 }))
stateHandler(state({ units = 8, luck = 899.7, coins = 0 }))
assert(gui.Egg:FindFirstChildOfClass("TextLabel"), "egg window has no labels")
local function shows(textValue)
	for _, item in gui:GetDescendants() do
		if item:IsA("TextLabel") and string.find(item.Text, textValue, 1, true) then return true end
	end
	return false
end
assert(shows("0.1999%"), "odds with luck are not shown")
stateHandler(state({ restricted = true }))
assert(shows("0.1000%"), "odds are not shown")
local visible = 0
for _, item in gui.Shop:FindFirstChildOfClass("ScrollingFrame"):GetChildren() do
	if item:IsA("Frame") and item.Visible then visible += 1 end
end
assert(visible == 4, "restricted shop must show auto-collect and 3 skins, shows " .. visible)
stateHandler(state({ skins = { Lava = true }, skin = "Lava", passes = { DoubleCash = true } }))
for _, click in clicks do click.press() end
for _, kind in { "Collect", "Sell", "Buy" } do noticeHandler(kind, "x") end
for _, expected in { "Hatch:nil", "Merge:nil", "Release:nil", "Rebirth:nil", "Code:", "EquipSkin:", "Buy:Coins500" } do
	assert(table.find(calls, expected), "button does not send " .. expected)
end
for _, name in { "Shop", "Rebirth", "Code" } do gui[name].Visible = false end
gui.Egg.Visible = false
promptHandler()
assert(gui.Egg.Visible, "the pedestal must open the egg window")
stateHandler(state({}))
print("Client OK: " .. #clicks .. " buttons, " .. #calls .. " requests")

if process.args[1] then
	local function rgb(c) return { c.R, c.G, c.B } end
	local parts, elements = {}, {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, { cf = { p.CFrame:GetComponents() }, size = { p.Size.X, p.Size.Y, p.Size.Z },
				color = rgb(p.Color), shape = if p:FindFirstChildOfClass("SpecialMesh") then "Ball" elseif p.ClassName == "Part" then p.Shape.Name else "Block",
				neon = p.Material.Name == "Neon", alpha = p.Transparency })
		end
	end
	local function walk(item)
		local children = {}
		for _, child in item:GetChildren() do
			if child:IsA("GuiObject") then table.insert(children, walk(child)) end
		end
		return {
			class = item.ClassName, name = item.Name, children = children, visible = item.Visible,
			pos = { item.Position.X.Scale, item.Position.X.Offset, item.Position.Y.Scale, item.Position.Y.Offset },
			size = { item.Size.X.Scale, item.Size.X.Offset, item.Size.Y.Scale, item.Size.Y.Offset },
			anchor = { item.AnchorPoint.X, item.AnchorPoint.Y }, color = rgb(item.BackgroundColor3), alpha = item.BackgroundTransparency,
			text = if item:IsA("TextLabel") or item:IsA("TextButton") then item.Text else nil,
			textColor = if item:IsA("TextLabel") or item:IsA("TextButton") then rgb(item.TextColor3) else nil,
			textSize = if item:IsA("TextLabel") or item:IsA("TextButton") then item.TextSize else nil,
			left = item:IsA("TextLabel") and item.TextXAlignment.Name or "Center",
			list = item:FindFirstChildOfClass("UIListLayout") ~= nil, order = item.LayoutOrder,
		}
	end
	for _, item in gui:GetChildren() do
		if item:IsA("GuiObject") then table.insert(elements, walk(item)) end
	end
	fs.writeFile(process.args[1], serde.encode("json", { parts = parts, gui = elements, scale = gui.UIScale.Scale }))
end
process.exit(0)
