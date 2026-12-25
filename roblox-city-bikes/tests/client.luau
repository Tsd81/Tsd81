-- Runs the player's own game against stand-ins: models, city, screen, riding, clothes.
-- lune run tests/client.luau          with 3D models
-- lune run tests/client.luau simple   as if the mesh setting is off
local H = require("./harness")
local roblox, check = H.roblox, H.check
local simple = require("@lune/process").args[1] == "simple"
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local place = H.place
local RS, Workspace = place:GetService("ReplicatedStorage"), place:GetService("Workspace")

for class, names in {
	RemoteEvent = { "OnClientEvent" }, UnreliableRemoteEvent = { "OnClientEvent" }, GuiButton = { "Activated" }, GuiObject = { "InputBegan" }, TextBox = { "FocusLost" },
	Instance = { "ChildAdded", "ChildRemoved", "AttributeChanged" },
} do
	for _, name in names do roblox.implementProperty(class, name, function(item) return H.event(item, name) end) end
end
roblox.implementMethod("Instance", "WaitForChild", function(item, name)
	local child = item:FindFirstChild(name)
	check("exists: " .. name, child ~= nil, item:GetFullName())
	return child
end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(item, name) return H.event(item, name) end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(item, name) return H.event(item, "@" .. name) end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("Humanoid", "ChangeState", function() end)
H.keep("Humanoid", "PlatformStand", false)
roblox.implementMethod("Model", "GetScale", function() return 1 end)
H.keep("BasePart", "AssemblyLinearVelocity", V.zero)
H.keep("BasePart", "AssemblyAngularVelocity", V.zero)
H.keep("Sound", "Playing", false)
H.keep("Motor6D", "Transform", C.new())
local sent = {}
roblox.implementMethod("RemoteEvent", "FireServer", function(_, ...) table.insert(sent, { ... }) end)

-- Threads and time
local now, waiting = 5000, {}
local function start(handler, ...)
	local thread = if type(handler) == "thread" then handler else coroutine.create(handler)
	local ok, wait = coroutine.resume(thread, ...)
	check("background work runs", ok, wait)
	if ok and coroutine.status(thread) == "suspended" then table.insert(waiting, { thread = thread, at = now + (tonumber(wait) or 0) }) end
	return thread
end
local fakeTask = { spawn = start, defer = start, wait = function(s) coroutine.yield(s or 0.01); return s or 0.01 end }
function fakeTask.delay(seconds, handler, ...)
	local args = { ... }
	table.insert(waiting, { thread = coroutine.create(function() handler(table.unpack(args)) end), at = now + seconds })
end
local function due()
	for index = #waiting, 1, -1 do
		local item = waiting[index]
		if item and item.at <= now then table.remove(waiting, index); start(item.thread) end
	end
end

-- What the server would have made
local remotes = roblox.Instance.new("Folder")
remotes.Name = "Remotes"
for name, class in { Action = "RemoteEvent", Profile = "RemoteEvent", Notice = "RemoteEvent", Effect = "RemoteEvent", Combo = "UnreliableRemoteEvent", Police = "UnreliableRemoteEvent" } do
	local item = roblox.Instance.new(class)
	item.Name = name
	item.Parent = remotes
end
remotes.Parent = RS
local bikes = roblox.Instance.new("Folder")
bikes.Name = "Bikes"
bikes.Parent = Workspace
local camera = roblox.Instance.new("Camera")
camera.Parent = Workspace
Workspace.CurrentCamera = camera

-- An avatar of the new kind, with its joints
local character = roblox.Instance.new("Model")
character.Name = "Ana"
local LIMBS = {
	HumanoidRootPart = { V.new(2, 2, 1), V.new(0, 3, 0) }, LowerTorso = { V.new(2, 0.4, 1), V.new(0, 2.2, 0) }, UpperTorso = { V.new(2, 1.6, 1), V.new(0, 3.2, 0) }, Head = { V.new(1.2, 1.2, 1.2), V.new(0, 4.6, 0) },
	LeftUpperArm = { V.new(1, 1.17, 1), V.new(-1.5, 3.4, 0) }, LeftLowerArm = { V.new(1, 1.05, 1), V.new(-1.5, 2.7, 0) }, LeftHand = { V.new(1, 0.3, 1), V.new(-1.5, 2.1, 0) },
	RightUpperArm = { V.new(1, 1.17, 1), V.new(1.5, 3.4, 0) }, RightLowerArm = { V.new(1, 1.05, 1), V.new(1.5, 2.7, 0) }, RightHand = { V.new(1, 0.3, 1), V.new(1.5, 2.1, 0) },
	LeftUpperLeg = { V.new(1, 1.2, 1), V.new(-0.5, 1.6, 0) }, LeftLowerLeg = { V.new(1, 1.2, 1), V.new(-0.5, 0.9, 0) }, LeftFoot = { V.new(1, 0.3, 1), V.new(-0.5, 0.15, 0) },
	RightUpperLeg = { V.new(1, 1.2, 1), V.new(0.5, 1.6, 0) }, RightLowerLeg = { V.new(1, 1.2, 1), V.new(0.5, 0.9, 0) }, RightFoot = { V.new(1, 0.3, 1), V.new(0.5, 0.15, 0) },
}
for name, limb in LIMBS do
	local part = roblox.Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Parent = name, limb[1], C.new(limb[2]), character
end
local humanoid = roblox.Instance.new("Humanoid")
humanoid.Health = 100
humanoid.Parent = character
local hair = roblox.Instance.new("Accessory")
hair.AccessoryType = Enum.AccessoryType.Hair
local handle = roblox.Instance.new("Part")
handle.Name, handle.Transparency, handle.Parent = "Handle", 0, hair
hair.Parent = character
character.Parent = Workspace

local playerGui = roblox.Instance.new("Folder")
local attributes, attributeSignals = { Helmet = "full", Outfit = "red", Goggles = "blue" }, {}
local player = { UserId = 7, Name = "Ana", Character = character, CharacterAdded = H.signal(), CharacterAppearanceLoaded = H.signal() }
function player:WaitForChild() return playerGui end
function player:GetAttribute(key) return attributes[key] end
function player:GetAttributeChangedSignal(key) attributeSignals[key] = attributeSignals[key] or H.signal(); return attributeSignals[key] end

local keys = {}
local uis = { InputBegan = H.signal(), InputEnded = H.signal(), InputChanged = H.signal(), GamepadDisconnected = H.signal(), LastInputTypeChanged = H.signal(), TouchEnabled = false, KeyboardEnabled = true }
function uis:GetFocusedTextBox() return nil end
function uis:IsKeyDown(code) return keys[code.Name] == true end
function uis:IsMouseButtonPressed() return false end
local moved = 0
local marks = {}
local space = setmetatable({}, { __index = function(_, key)
	if key == "SetAttribute" then return function(_, name, value) marks[name] = value end end
	if key == "GetAttribute" then return function(_, name) return marks[name] end end
	if key == "Raycast" then
		return function(_, from, way)
			if from.Y >= 0 and from.Y + way.Y <= 0 then return { Position = V.new(from.X, 0, from.Z), Normal = V.yAxis } end
			return nil
		end
	elseif key == "GetServerTimeNow" then return function() return now end
	elseif key == "BulkMoveTo" then return function(_, parts, frames) check("every part has a place", #parts == #frames); moved += #parts end
	elseif key == "WaitForChild" then return function(_, name) return Workspace:FindFirstChild(name) end end
	return Workspace[key]
end })

-- Meshes: the real decoding of the real files, the parts get the size of their points
local CODES = {}
for index, byte in { string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", 1, 64) } do CODES[byte] = index - 1 end
local triangles, biggest, meshes = 0, 0, 0
local Assets = {
	CreateEditableMesh = function()
		if simple then error("Mesh APIs are off") end
		local mesh = {}
		function mesh:BatchAdd(kind, list)
			if kind == "Vertex" then
				local low, high = V.new(1e9, 1e9, 1e9), V.new(-1e9, -1e9, -1e9)
				for _, p in list do low = low:Min(p); high = high:Max(p) end
				mesh.size, mesh.count = high - low, #list
				local ids = table.create(#list)
				for i = 1, #list do ids[i] = i end
				return ids
			end
			for _, face in list do
				if not (face[1] and face[2] and face[3]) then check("faces point at real corners", false) break end
			end
			triangles += #list
			biggest = math.max(biggest, #list)
			check("mesh is under the Roblox limit", #list <= 20000 and mesh.count <= 60000, #list)
			return {}
		end
		function mesh:Destroy() end
		return mesh
	end,
	CreateDataModelContentAsync = function(_, content) return "ok", content end,
	CreateMeshPartAsync = function(_, content)
		meshes += 1
		local part = roblox.Instance.new("MeshPart")
		part.Size = content.size
		return part
	end,
}
local Encoding = { Base64Decode = function(_, text)
	local size = buffer.len(text)
	local out = buffer.create(size // 4 * 3)
	for i = 0, size // 4 - 1 do
		local value = 0
		for j = 0, 3 do value = value * 64 + (CODES[buffer.readu8(text, i * 4 + j)] or 0) end
		buffer.writeu8(out, i * 3, value // 65536)
		buffer.writeu8(out, i * 3 + 1, value // 256 % 256)
		buffer.writeu8(out, i * 3 + 2, value % 256)
	end
	return out
end }
local tagged, warned = {}, 0
local before, render = H.signal(), H.signal()
local Gui = { MenuIsOpen = false, TouchControlsEnabled = true, Select = function() end }
local env = H.environment({
	Workspace = space, AssetService = Assets, EncodingService = Encoding,
	Players = { LocalPlayer = player, PlayerAdded = H.signal(), GetPlayers = function() return { player } end, GetPlayerByUserId = function(_, id) return if id == 7 then player else nil end },
	RunService = { PreSimulation = before, PreRender = render, IsStudio = function() return false end },
	StarterGui = { SetCoreGuiEnabled = function() end }, GuiService = Gui, UserInputService = uis,
	MarketplaceService = { PromptProductPurchase = function(_, _, id) table.insert(sent, { "robux", id }) end, PromptGamePassPurchase = function() end },
	TweenService = { Create = function() return { Play = function() end } end },
	CollectionService = { GetTagged = function(_, tag) return tagged[tag] or {} end, GetInstanceAddedSignal = function() return H.signal() end, GetInstanceRemovedSignal = function() return H.signal() end },
}, {
	task = fakeTask, os = setmetatable({ clock = function() return now end }, { __index = os }),
	TweenInfo = { new = function() return {} end }, RaycastParams = { new = function() return {} end },
	Content = { fromObject = function(mesh) return mesh end },
	warn = function(...) warned += 1; check("warns only without meshes", simple, table.concat({ ... }, " ")) end,
}, {
	Scenery = function(s) return (s:gsub("Parent = workspace", "Parent = game.Workspace")) end,
	Interface = function(s) return (s:gsub("gui%.AbsoluteSize", "vec(1280, 720)")) end,
	Client = function(s) return (s:gsub("Parent = workspace", "Parent = game.Workspace")) end,
	Bikes = function(s) return (s:gsub("Enum%.MeshAttribute%.(%w+)", '"%1"'):gsub("Enum%.CreateContentResult%.Success", '"ok"'):gsub("Enum%.CollisionFidelity%.Box", "1"):gsub("Enum%.RenderFidelity%.Automatic", "1")) end,
})
for _, tag in { "Lamp", "SignalNSRed", "SignalNSGreen", "SignalEWRed", "SignalEWGreen" } do
	local part = roblox.Instance.new("Part")
	tagged[tag] = { part }
end
local Shared = RS.Shared
local Config, Logic, CityMap, Bikes = env.require(Shared.Config), env.require(Shared.Logic), env.require(Shared.CityMap), env.require(Shared.Bikes)
Config.Products[1].id = 77
local folder = place:GetService("StarterPlayer").StarterPlayerScripts.Client
start(function() env.run(folder.Client) end)
local Interface, Ride, Rig, Scenery = env.require(folder.Interface), env.require(folder.Ride), env.require(folder.Rig), env.require(folder.Scenery)

local function fire(name, ...) H.event(remotes[name], "OnClientEvent").fire(...) end
local function frames(seconds)
	for _ = 1, math.floor(seconds * 60) do
		now += 1 / 60
		before.fire(1 / 60)
		if Ride.mine then
			local h = Ride.mine.hull
			local p = h.CFrame.Position + h.AssemblyLinearVelocity / 60
			h.CFrame = C.new(p.X, h.Size.Y / 2, p.Z) * (h.Align.CFrame - h.Align.CFrame.Position)
			character.HumanoidRootPart.CFrame = h.CFrame
		end
		render.fire(1 / 60)
		due()
	end
end
local function visible(item)
	while item and item:IsA("GuiObject") do
		if not item.Visible then return false end
		item = item.Parent
	end
	return true
end
local function shows(text)
	for _, item in Interface.gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and string.find(item.Text, text, 1, true) and visible(item) then return item end
	end
	return nil
end
local function press(text)
	local item
	for _, other in Interface.gui:GetDescendants() do
		if other:IsA("TextButton") and visible(other) and (other.Text == text or not item and string.find(other.Text, text, 1, true)) then
			if other.Text == text then item = other break end
			item = other
		end
	end
	check("button is on the screen: " .. text, item ~= nil)
	if item then H.event(item, "Activated").fire() end
end
local function lastSent(...)
	local item, want = sent[#sent], { ... }
	if not item then return false end
	for index, value in want do if item[index] ~= value then return false end end
	return true
end

local profile = Logic.newProfile()
profile.cash, profile.passes = 30000, {}
fire("Profile", profile)
local function hullFor(key)
	local hull = roblox.Instance.new("Part")
	local r = math.max(Bikes.info(key).rearRadius, 1.1)
	hull.Name, hull.Size, hull.CFrame = "Hull7", V.new(r * 2, r * 2, r * 2), C.new(CityMap.Spawn.x, r, CityMap.Spawn.z)
	local align = roblox.Instance.new("AlignOrientation")
	align.Name, align.Parent = "Align", hull
	for name, value in { Key = key, Owner = 7, Paint = "", Light = "off", Tire = "stock", Trick = "", Down = false, Riding = true } do hull:SetAttribute(name, value) end
	hull.Parent = bikes
	H.event(bikes, "ChildAdded").fire(hull)
	return hull
end
-- Every vehicle is built, drawn and ridden
for _, item in Config.Vehicles do
	profile.vehicles[item.key] = profile.vehicles[item.key] or Logic.newVehicle()
	profile.current = item.key
	fire("Profile", profile)
	local hull = hullFor(item.key)
	fire("Effect", "ride", hull, hull.CFrame)
	keys.W = true
	frames(0.8)
	local rig
	for h, r in Rig.rigs do if h == hull then rig = r end end
	check(item.key .. " is drawn", rig and rig.ready and #rig.pieces >= 5, rig and #rig.pieces)
	check(item.key .. " moves", Ride.kmh > 3, Ride.kmh)
	if rig and rig.ready then
		local body = rig.pieces[1].part
		check(item.key .. " is welded together", rig.handles.rear ~= nil or rig.handles.rearL ~= nil)
		hull:SetAttribute("Paint", "frame=lime;body=pink")
		H.event(hull, "AttributeChanged").fire("Paint")
		local lime = false
		for _, piece in rig.pieces do lime = lime or (piece.zone == "frame" and math.abs(piece.part.Color.G * 255 - 230) < 2) end
		check(item.key .. " gets its frame painted", lime)
	end
	local anyTransform = false
	keys.W = false
	Ride.stop()
	H.event(bikes, "ChildRemoved").fire(hull)
	hull:Destroy()
	frames(0.05)
end
frames(20)
print("meshes", meshes, "triangles of all models", triangles, "largest", biggest)
check("simple shapes only when meshes are off", Bikes.simple == simple)
local stands = 0
for _, item in Scenery.folder:GetChildren() do if string.find(item.Name, "Show_") then stands += 1 end end
check("every bike stands in the dealership", stands == #Config.Vehicles, stands)
check("traffic drives", #Scenery.cars >= Config.TrafficCars and moved > 0, #Scenery.cars)
print("things around the player", #Scenery.folder:GetChildren(), "parts", #Scenery.folder:GetDescendants())

-- Riding on the starter, all the shop pages
profile.current = "spark"
fire("Profile", profile)
local hull = hullFor("spark")
fire("Effect", "ride", hull, hull.CFrame)
frames(0.5)
check("money on the screen", shows("$30,000") ~= nil)
check("bike name on the screen", shows(Logic.vehicles.spark.name) ~= nil)
check("the dealership offers itself", shows("OPEN DEALERSHIP") ~= nil)
press("OPEN DEALERSHIP")
profile.vehicles = { spark = profile.vehicles.spark, grom = Logic.newVehicle() }
fire("Profile", profile)
for _, item in Config.Vehicles do check("for sale: " .. item.key, shows(item.name) ~= nil) end
press("$12,000")
check("buying is asked from the server", lastSent("buy", "lightbee"))
press("TAKE OUT")
check("riding another own bike", lastSent("choose", "grom"))
check("and the window closes", Interface.window == nil)
press("OPEN DEALERSHIP")
local count = #sent
press("$120,000")
check("too expensive does nothing", #sent == count)
press("WORKSHOP")
check("workshop tells where to go", shows("Ride to the workshop") ~= nil)
for _, name in { "Paint", "Tires", "Underglow", "Upgrades" } do press(name) end
press("STYLE")
check("clothes", shows("Wheelie King") and shows("Jail Orange") and shows("Fire Mirror"))
press("ROBUX")
check("unsold items say soon", shows("SOON") ~= nil)
press("BUY")
check("Robux window of Roblox opens", lastSent("robux", 77))
press("CODES")
local box = Interface.gui:FindFirstChildWhichIsA("TextBox", true)
box.Text = "wheelie"
H.event(box, "Text").fire()
press("REDEEM")
check("code is sent", lastSent("code", "wheelie"))
press("SETTINGS")
press("ON")
check("balance help can be switched", lastSent("assist", false))
press("X")
check("window closes", Interface.window == nil and not Ride.busy)
press("POLICE: EASY")
press("CHOOSE")
check("police level", lastSent("level"))
Interface.close()

-- News from the server
fire("Notice", "warn", "Hello there")
check("a message shows", shows("Hello there") ~= nil)
fire("Combo", 1234, 1.5, 0, "Wheelie + Superman")
check("the combo shows", shows("$1,234  x1.5") and shows("Wheelie + Superman"), shows("$1,234") and shows("$1,234").Text)
fire("Effect", "paid", 5000, true)
check("pay shows", shows("NEW BEST  +$5,000") ~= nil)
local data = buffer.create(48)
for index = 0, 2 do
	buffer.writeu16(data, index * 16, index + 1)
	buffer.writeu8(data, index * 16 + 2, index + 1)
	buffer.writeu8(data, index * 16 + 3, 1)
	buffer.writei16(data, index * 16 + 4, (hull.CFrame.Position.X + 30 * index) * 8)
	buffer.writei16(data, index * 16 + 6, if index == 2 then 66 * 8 else 0)
	buffer.writei16(data, index * 16 + 8, (hull.CFrame.Position.Z + 60) * 8)
	buffer.writei16(data, index * 16 + 10, 0)
	buffer.writei16(data, index * 16 + 12, (hull.CFrame.Position.X + 30 * index) * 8)
	buffer.writei16(data, index * 16 + 14, (hull.CFrame.Position.Z + 60) * 8)
end
for _ = 1, 20 do fire("Police", data, 4, true, 0.4); frames(0.1) end
local function officer(kind)
	for _, unit in Scenery.units do if unit.kind == kind then return unit.item.officer.parts[1].CFrame.Position, unit end end
	return nil
end
-- The stand-in for BulkMoveTo only counts, so the last frames are laid by hand
check("an officer rides the police bike", officer("bike") ~= nil)
for step = 1, 30 do
	for index = 0, 1 do
		buffer.writeu8(data, index * 16 + 3, 3)
		buffer.writei16(data, index * 16 + 14, (hull.CFrame.Position.Z + 60 - step * 1.6) * 8)
	end
	fire("Police", data, 4, true, 0.4); frames(0.1)
end
local _, runner = officer("car")
check("officers run on foot", runner.out == true and runner.stride > 8, runner.stride)
local police = 0
for _ in Scenery.units do police += 1 end
check("police car, bike and helicopter are drawn", police == 3, police)
check("stars show", shows("★") ~= nil)
for _ = 1, 20 do fire("Police", buffer.create(0), 0, false, 0); frames(0.1) end
police = 0
for _ in Scenery.units do police += 1 end
check("and go away", police == 0, police)

-- Clothes
check("helmet and goggles are on", #(function() local l = {}; for _, item in character:GetChildren() do if item.Name == "Gear" then table.insert(l, item) end end return l end)() > 5)
check("hair is hidden under the helmet", handle.Transparency == 1)
check("race suit colors", math.abs(character.UpperTorso.Color.R * 255 - 200) < 2)
for _, helmet in Config.Helmets do for _, name in { "Helmet" } do attributes[name] = helmet.key; attributeSignals[name].fire(); frames(0.1) end end
for _, outfit in Config.Outfits do attributes.Outfit = outfit.key; attributeSignals.Outfit.fire(); frames(0.05) end
attributes.Helmet, attributes.Outfit, attributes.Goggles = "none", "own", "none"
for _, name in { "Helmet", "Outfit", "Goggles" } do attributeSignals[name].fire() end
frames(0.1)
check("own look comes back", handle.Transparency == 0 and character:FindFirstChild("Gear") == nil, handle.Transparency)

-- First person, crash, walking
for _ = 1, 3 do press("CAMERA") end
frames(0.5)
check("first person looks from the head", (camera.CFrame.Position - character.Head.CFrame.Position).Magnitude < 3, tostring(camera.CFrame.Position))
check("the view has a name", shows("CAMERA: FIRST PERSON") ~= nil)
Ride.view()
check("the steps of a combo are on the screen", shows("HOW TO DO A COMBO") ~= nil and shows("CTRL") ~= nil)
hull:SetAttribute("Down", true)
fire("Effect", "crash", hull, 7, V.new(0, 0, -50), 300, "wall")
check("crash shows the lost money", shows("CRASH!  -$300") ~= nil)
frames(0.5)
hull:SetAttribute("Down", false)
fire("Effect", "ride", hull, hull.CFrame)
frames(0.5)
check("rides again", Ride.mine ~= nil)
fire("Effect", "walk")
frames(0.2)
check("on foot there is a button to get on", shows("GET ON THE BIKE") ~= nil)
character.HumanoidRootPart.CFrame = C.new(hull.CFrame.Position + V.new(60, 0, 0))
frames(0.2)
check("far from the bike the menu is offered", shows("GET ON THE BIKE") == nil)
press("TAKE OUT YOUR BIKE")
check("with the own bikes on top", shows("YOUR BIKES") ~= nil and Interface.window == "bikes")
Interface.close()
fire("Effect", "busted", 25)
frames(1)
check("BUSTED fills the screen", shows("BUSTED") ~= nil and shows("-$25") ~= nil and shows("MENU") == nil)
check("the world slows down", Scenery.pace < 1)
fire("Effect", "walk")
frames(0.2)
check("and it is over at the dealership", shows("BUSTED") == nil and shows("MENU") ~= nil and Scenery.pace == 1)
fire("Effect", "ride", hull, hull.CFrame)
Ride.device = "touch"
frames(0.2)
check("phone buttons", shows("WHEELIE") and shows("GAS") and shows("Superman"))
-- A whole day passes
for _ = 1, 30 do now += Config.DaySeconds / 30; frames(0.3) end
check("the lamps know the night", tagged.Lamp[1]:FindFirstChildOfClass("SpotLight") ~= nil)
H.finish()
