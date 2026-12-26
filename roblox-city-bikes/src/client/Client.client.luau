-- Starts everything in the player's own game and passes the news of the server on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local bikes = workspace:WaitForChild("Bikes")
local Rig = require(script.Parent.Rig)
local Ride = require(script.Parent.Ride)
local Scenery = require(script.Parent.Scenery)
local Wardrobe = require(script.Parent.Wardrobe)
local Interface = require(script.Parent.Interface)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local Bikes = require(Shared.Bikes)

local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "Looks"
folder.Parent = workspace

local action = remotes:WaitForChild("Action")
local function send(...)
	action:FireServer(...)
end
Ride.send, Interface.send = send, send
Interface.touch = Ride.touch
Interface.view, Ride.shop, Ride.menu = Ride.view, Interface.shop, Interface.toggle
Interface.lift, Interface.trick, Ride.seen = Ride.lift, Ride.stunt, Interface.seen
Interface.opened = function(on)
	Ride.busy = on
end

local sounds = {}
for name, volume in { cash = 0.5, crash = 0.7 } do
	sounds[name] = Rig.sound(folder, name, nil, volume)
end
local function play(name)
	if sounds[name].SoundId ~= "" then
		sounds[name]:Play()
	end
end

local profile
local down, told = false, false
-- Being arrested: everything slows down and turns grey until the server puts the player in front of the dealership
local arrested
local function free()
	if arrested then
		arrested = nil
		Scenery.pace = 1
		Interface.free()
	end
end
remotes:WaitForChild("Profile").OnClientEvent:Connect(function(data)
	profile = data
	Ride.refresh(data)
	Interface.profile(data)
	Scenery.owned(data)
	if Bikes.simple and not told then
		told = true
		Interface.notice("warn", "Simple bike models: turn on Mesh / Image APIs in Game Settings, Security")
	end
end)
remotes:WaitForChild("Notice").OnClientEvent:Connect(Interface.notice)
remotes:WaitForChild("Combo").OnClientEvent:Connect(Interface.combo)
remotes:WaitForChild("Police").OnClientEvent:Connect(function(data, stars, visible, bust)
	Scenery.police(data, os.clock())
	Interface.police(stars, visible, bust)
end)
remotes:WaitForChild("Effect").OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "ride" then
		if a and a.Parent then
			down = false
			free()
			Ride.done()
			Ride.start(a, b)
		end
	elseif kind == "walk" then
		down = false
		free()
		Ride.done()
		Ride.stop()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	elseif kind == "crash" then
		if b == player.UserId then
			down = true
			Ride.crash(c)
			play("crash")
			Interface.combo(0, 1, 0, "")
			Interface.flash(if d > 0 then "CRASH!  -$" .. Logic.commas(d) else "CRASH!", Color3.fromRGB(236, 56, 52))
		end
	elseif kind == "paid" then
		Interface.paid(a, b)
		play("cash")
	elseif kind == "cash" then
		play("cash")
	elseif kind == "busted" then
		arrested = 0
		Scenery.pace = 0.25
		Interface.combo(0, 1, 0, "")
		Interface.busted(a)
	end
end)

local function added(hull)
	-- The measures come as attributes, sometimes a moment later
	if not hull:GetAttribute("Key") then
		hull:GetAttributeChangedSignal("Key"):Wait()
	end
	Rig.add(hull, folder)
end
bikes.ChildAdded:Connect(added)
bikes.ChildRemoved:Connect(Rig.remove)
for _, hull in bikes:GetChildren() do
	task.spawn(added, hull)
end

-- Phones: the default stick is put away while riding
if game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled then
	Ride.device = "touch"
end
Ride.connect()
Wardrobe.start()
Scenery.start()
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local function eye()
	return workspace.CurrentCamera.CFrame.Position
end
RunService.PreSimulation:Connect(function(dt)
	Ride.step(dt)
	Rig.pose(dt, Ride.mine, eye())
end)

local slow = 0
RunService.PreRender:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local mine = Ride.mine
	Rig.draw(dt, mine)
	if arrested then
		arrested += dt
		Ride.arrest(dt, math.min(1, arrested / Config.Police.BustedSeconds))
	else
		Ride.look(dt)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local place = if mine then mine.hull.Position elseif root then root.Position else eye()
	Scenery.move(dt, os.clock(), eye(), place)
	Scenery.time(dt)
	Interface.ride(mine and mine.state, Ride.kmh, Ride.lifted, Ride.trick)
	Interface.goggles(if mine and Ride.first and profile then profile.goggles else nil)
	slow += dt
	if slow > 0.1 then
		slow = 0
		local look = workspace.CurrentCamera.CFrame.LookVector
		Interface.map(place, if mine then mine.state.yaw else math.atan2(-look.X, -look.Z), Scenery.units)
		Interface.near(place)
		local hull = bikes:FindFirstChild("Hull" .. player.UserId)
		Interface.layout(Ride.device, mine ~= nil, down, if hull and not mine then (hull.Position - place).Magnitude else nil)
	end
end)
