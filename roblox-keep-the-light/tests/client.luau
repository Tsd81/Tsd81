-- Runs the player's scripts (screen, weather, controls) against stand-ins, without Roblox Studio.
-- lune run tests/client.luau
local H = require("./harness")
local task = require("@lune/task")
local R, check = H.roblox, H.check
local place = H.place
local RS, Workspace = place:GetService("ReplicatedStorage"), place:GetService("Workspace")
local Enum, Vector3 = R.Enum, R.Vector3

for _, spec in {
	{ "RemoteEvent", "OnClientEvent" }, { "UnreliableRemoteEvent", "OnClientEvent" }, { "TextButton", "Activated" },
} do
	R.implementProperty(spec[1], spec[2], function(item)
		return (H.event(item, spec[2]))
	end)
end
R.implementMethod("Instance", "WaitForChild", function(item, name)
	local child = item:FindFirstChild(name)
	check("exists: " .. name, child ~= nil, item:GetFullName())
	return child
end)
R.implementMethod("Instance", "GetPropertyChangedSignal", function(item, name) return (H.event(item, name)) end)
R.implementMethod("Instance", "GetAttributeChangedSignal", function(item, name) return (H.event(item, "@" .. name)) end)
R.implementMethod("ParticleEmitter", "Emit", function() end)
R.implementMethod("Sound", "Play", function() end)
local moved = 0
R.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	check("every part has a place", #parts == #frames)
	moved += #parts
end)
local sent = {}
R.implementMethod("RemoteEvent", "FireServer", function(_, name, value) table.insert(sent, { name, value }) end)

-- What the server would have created
local remotes = R.Instance.new("Folder")
remotes.Name = "Remotes"
for name, class in { Action = "RemoteEvent", Profile = "RemoteEvent", Notice = "RemoteEvent", Effect = "RemoteEvent", Snapshot = "UnreliableRemoteEvent" } do
	local item = R.Instance.new(class)
	item.Name = name
	item.Parent = remotes
end
remotes.Parent = RS
local run = R.Instance.new("Folder")
run.Name = "Run"
run.Parent = RS
local island = R.Instance.new("Folder")
island.Name = "Island"
for _, name in { "Hopper", "Workbench", "Castaway" } do
	local item = R.Instance.new("Part")
	item.Name = name
	item.Position = Vector3.new(4, 40, 4)
	item.Parent = island
end
island.Parent = Workspace
local camera = R.Instance.new("Camera")
camera.Parent = Workspace
Workspace.CurrentCamera = camera
local playerGui = R.Instance.new("Folder")
local attributes, attributeSignals = {}, {}
local player = { UserId = 7, Name = "Ana" }
function player:WaitForChild() return playerGui end
function player:GetAttribute(key) return attributes[key] end
function player:GetAttributeChangedSignal(key)
	attributeSignals[key] = attributeSignals[key] or H.signal()
	return attributeSignals[key]
end

local input = { InputBegan = H.signal(), InputChanged = H.signal() }
local frame = H.signal()
local promptShown = H.signal()
local env = H.environment({
	Players = { LocalPlayer = player },
	RunService = { RenderStepped = frame, IsStudio = function() return false end },
	MarketplaceService = { GetProductInfoAsync = function(_, id) return { PriceInRobux = id + 1 } end },
	UserInputService = input,
	ProximityPromptService = { PromptShown = promptShown },
	TweenService = { Create = function() return { Play = function() end } end },
}, {
	TweenInfo = { new = function() return {} end },
	task = { delay = function() end, wait = function() end, spawn = task.spawn },
})
local early = env.require(RS.Shared.Config)
early.Products[2].id = 20 -- Second Breath is on sale, for 21 in this country
env.run(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Client)
local Config = env.require(RS.Shared.Config)
local Packet = env.require(RS.Shared.Packet)
local Interface = env.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Interface)

local function fire(name, ...) H.event(remotes[name], "OnClientEvent").fire(...) end
local function state(values) for key, value in values do run:SetAttribute(key, value) end end
local function draw(times) for _ = 1, times or 1 do frame.fire(0.05) end end
local function shows(text)
	for _, item in Interface.gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and string.find(item.Text, text, 1, true) then return true end
	end
	return false
end

state({ Phase = "day", Night = 1, Time = 70, Storm = false, Fuel = 40, Tank = 100, Lit = true, DarkLeft = 0, Scrap = 5, Operator = 0, Upgrade_lens = 0, Upgrade_tank = 0, Upgrade_winch = 0 })
draw(20)
check("day title", shows("DAY 1 OF 100   dark in 1:10"))
check("day objective", shows("Gather driftwood and oil"))
attributes = { wood = 5, oil = 0, scrap = 0, flares = 1, flash = false, down = false, class = "keeper", battery = 80 }
draw()
check("fuel objective", shows("Load the fuel into the generator"))
check("bag", shows("Bag 5/5"))

fire("Profile", { shells = 260, best = 3, wins = 0, class = "keeper", owned = { keeper = true }, pages = {}, passes = {}, stock = { flares = 0, breath = 0, crate = 1, anchor = 1 }, color = "amber" })
fire("Notice", "open", "bench")
check("bench opens", shows("Shared scrap: 5") and shows("Clean Lens"))
fire("Notice", "open", "locker")
check("locker opens", shows("Shells: 260") and shows("Lampwright"))
check("locker has the light colours", shows("Ice Light") and shows("400 Shells"))
fire("Notice", "open", "shop")
check("shop opens", shows("Second Breath") and shows("Deep Backpack"))
check("unsold items say Soon", shows("Soon"))
check("the price comes from Roblox", shows("21 Robux"))
check("saved supplies are listed", shows("Your Anchor  x1") and shows("Waits for the morning"))
state({ LostDay = 27 })
H.event(run, "@LostDay").fire()
check("a lost day can be brought back", shows("Day 27 can be saved") and shows("back to day 27"))
state({ LostDay = 0, LampColor = "ice" })
draw()
Interface.close()
fire("Notice", "page", Config.Journal[1])
check("journal page opens", shows("The company promised"))
fire("Notice", "warn", "Your bag is full")
check("message shows", shows("Your bag is full"))

-- Night, storm, creatures
state({ Phase = "night", Night = 3, Time = 60, Storm = true })
fire("Effect", "phase", "night", true)
local creatures = {}
for kind = 1, 3 do creatures[kind] = { id = kind, kind = kind, x = 30 + kind * 6, z = 60, lit = kind == 2, hitting = kind == 1, hp = 10, maxHp = 60 } end
fire("Snapshot", Packet.write(90, creatures))
draw(200)
check("storm title", shows("STORM NIGHT 3 OF 10"))
check("creatures are drawn", moved > 0 and #Workspace.Creatures:GetChildren() == 3)
check("it is dark at night", place:GetService("Lighting").Brightness < 1)
fire("Effect", "hurt", 10)
fire("Effect", "burned", 20, 40, 3)
fire("Effect", "flare", 20, 40)
fire("Effect", "generatorHit")
fire("Effect", "fuelled")
fire("Snapshot", Packet.write(95, {}))
draw(3)
check("gone creatures are removed", #Workspace.Creatures:GetChildren() == 0)
attributes.wood = 0
state({ Fuel = 0, Lit = false, DarkLeft = 31 })
draw()
check("alarm", shows("THE LIGHT IS OUT   31") and shows("The lamp is out!"))

-- Keys and the lamp wheel
local function last(name) return sent[#sent] and sent[#sent][1] == name end
local function press(key) input.InputBegan.fire({ KeyCode = key }, false) end
attributes.down = true
draw()
check("a fallen player can stand up", Interface.breathButton.Visible and shows("Stand up now: 21 Robux"))
H.event(Interface.breathButton, "Activated").fire()
check("and the button asks to buy", last("buy") and sent[#sent][2] == "breath")
attributes.down = false
draw()
check("the button goes away", not Interface.breathButton.Visible)
press(Enum.KeyCode.B)
check("B opens the shop", Interface.isOpen())
press(Enum.KeyCode.B)
check("B closes the shop", not Interface.isOpen())
press(Enum.KeyCode.F)
check("F sends torch", last("flash") and sent[#sent][2] == true)
press(Enum.KeyCode.G)
check("G sends flare", last("flare"))
state({ Operator = 7, Fuel = 60, Lit = true, DarkLeft = 0 })
draw(60)
check("wheel takes the camera", camera.CameraType == Enum.CameraType.Scriptable)
check("wheel sends the aim", last("aim"))
local before = sent[#sent][2]
local look = camera.CFrame.LookVector
check("camera looks along the light", math.abs(look.X - math.sin(math.rad(before)) * math.cos(math.rad(16))) < 0.05, tostring(look))
input.InputChanged.fire({ UserInputType = Enum.UserInputType.MouseMovement, Delta = R.Vector2.new(50, 0) })
draw(4)
local right = camera.CFrame.LookVector
check("mouse right turns right", look.X * right.Z - look.Z * right.X > 0, tostring(right))
press(Enum.KeyCode.E)
check("E leaves the wheel", last("leaveLamp"))
state({ Operator = 0 })
draw()
check("camera is given back", camera.CameraType == Enum.CameraType.Custom)

-- Second version: cards, special nights, the giant, shades
state({ Phase = "day", Night = 5, Storm = false, Event = "giant", Cards = "beam,blood,scrap", Votes = "0,1,0", CardTime = 20 })
draw()
check("cards are shown", shows("Burning Lens") and shows("Blood Tide") and shows("[2]   Votes: 1"))
check("tonight is announced", shows("Tonight: The Deep One"))
press(Enum.KeyCode.Three)
check("number key votes", last("vote") and sent[#sent][2] == 3)
state({ Phase = "night", Cards = "", Votes = "", Leaking = true, BagBonus = 1 })
draw()
check("leak objective", shows("The tank is leaking!") and shows("/6"))
state({ Leaking = false, Castaway = "guided", Guide = 7 })
draw()
check("castaway objective", shows("Lead the castaway"))
fire("Effect", "phase", "night", false, "giant")
for kind = 4, 7 do fire("Effect", "arrived", kind) end
local function group(lit)
	local list = {}
	for kind = 4, 7 do list[#list + 1] = { id = kind, kind = kind, x = 60 + kind * 4, z = 70, lit = lit, hitting = kind == 4, hp = 30, maxHp = 60 } end
	fire("Snapshot", Packet.write(40, list))
	draw(3)
end
group(false)
check("a shade hides in the dark", Workspace.Creatures.Shade.chest.Transparency == 1 and Workspace.Creatures.Shade.eyeL.Transparency == 0)
group(true)
check("light shows the shade", Workspace.Creatures.Shade.chest.Transparency == 0)
check("the giant has a health bar", shows("THE DEEP ONE"))
env.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Creatures).onStomp(50, 50)
fire("Effect", "burned", 20, 40, 6)
state({ Event = "fog" })
draw(100)
check("the white night is thick", place:GetService("Lighting").Atmosphere.Density > 0.65, place:GetService("Lighting").Atmosphere.Density)

for number = 1, 10 do
	state({ Phase = if number % 2 == 0 then "day" else "night", Chapter = number, Night = number * 10, Event = "swarm" })
	draw(30)
end
state({ Phase = "day", Chapter = 4 })
draw()
check("the chapter is shown", shows("Chapter 4, First Snow"))
fire("Effect", "finished", { won = false, reason = "The light went out", nights = 13, kills = 9, back = 11 })
check("the checkpoint is explained", shows("You wake up on day 11"))
state({ Phase = "won" })
fire("Effect", "finished", { won = true, reason = "The rescue ship is here", nights = 10, kills = 99 })
draw()
check("result screen", shows("The rescue ship is here") and shows("Nights survived: 10"))
H.finish()
