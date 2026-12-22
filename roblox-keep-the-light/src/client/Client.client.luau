-- The player's side: input, the lamp wheel, and passing server news to the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Island = require(ReplicatedStorage.Shared:WaitForChild("Island"))
local Packet = require(ReplicatedStorage.Shared:WaitForChild("Packet"))
local Atmosphere = require(script.Parent:WaitForChild("Atmosphere"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Interface = require(script.Parent:WaitForChild("Interface"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local runFolder = ReplicatedStorage:WaitForChild("Run")
local island = workspace:WaitForChild("Island")
local actionEvent = remotes:WaitForChild("Action")
local function send(name, value)
	actionEvent:FireServer(name, value)
end

local context = { run = runFolder, profile = nil, send = send, prices = {}, studio = RunService:IsStudio() }
local beamTarget, beamYaw = 0, 0
local hurt, shake = 0, 0
local camera = workspace.CurrentCamera

-- News from the server ---------------------------------------------------------
remotes:WaitForChild("Snapshot").OnClientEvent:Connect(function(data)
	local yaw, list = Packet.read(data)
	beamTarget = yaw
	Creatures.sync(list)
end)

remotes:WaitForChild("Profile").OnClientEvent:Connect(function(profile)
	context.profile = profile
	Interface.draw(context)
end)

remotes:WaitForChild("Notice").OnClientEvent:Connect(function(kind, value)
	if kind == "open" then
		Interface.open(value, context)
	elseif kind == "page" then
		Interface.page(value)
	else
		Interface.notify(kind, value)
	end
end)

local effects = {}
function effects.phase(phase, storm, event)
	if phase == "night" then
		Interface.notify("bad", if storm then "A storm rolls in. They are coming in numbers" else "Night falls. Something is walking out of the sea")
		Atmosphere.play("horn", 0.7)
		local tonight = Config.Events[event]
		if tonight and event ~= "calm" then
			Interface.notify("warn", tonight.name .. ". " .. tonight.info)
		end
	else
		Interface.notify("good", "Morning. The tide has left new things on the beach")
	end
end
function effects.finished(data)
	Interface.close()
	Interface.result(data)
	if data.won then
		Atmosphere.play("horn", 0.9, 1.15)
	end
end
function effects.burned(x, z, kind)
	Atmosphere.burned(x, z, kind)
	Atmosphere.play("creature", 0.4, if kind == 3 then 0.7 else 1 + math.random() * 0.2)
end
function effects.flare(x, z)
	Atmosphere.flare(x, z)
end
function effects.hurt()
	hurt = 1
	Atmosphere.play("hit", 0.6)
end
function effects.generatorHit()
	Atmosphere.play("generator", 0.5)
end
function effects.fuelled() end
function effects.arrived(kind)
	if kind == 6 then
		Interface.notify("bad", "THE SEA IS STANDING UP")
		Atmosphere.play("creature", 1, 0.45)
		shake = 1.2
	elseif kind == 4 then
		Interface.notify("warn", "A siren is singing at the waterline. The lamp grows heavy")
	end
end
function Creatures.onStomp(x, z)
	local distance = (camera.CFrame.Position - Vector3.new(x, 0, z)).Magnitude
	shake = math.max(shake, math.clamp(1.1 - distance / 220, 0, 1))
	Atmosphere.play("generator", math.clamp(1.1 - distance / 260, 0.1, 1), 0.6)
end
remotes:WaitForChild("Effect").OnClientEvent:Connect(function(name, ...)
	if effects[name] then
		effects[name](...)
	end
end)

-- State in one plain table -------------------------------------------------------
local function readRun()
	local run = {}
	for key, default in { Phase = "day", Night = 1, Time = 0, Storm = false, Fuel = 0, Tank = 100, Lit = true, DarkLeft = 0, Scrap = 0, Operator = 0, Event = "calm", Chapter = 1, Leaking = false, BagBonus = 0, Cards = "", Votes = "", CardTime = 0, Castaway = "", Guide = 0, LostDay = 0, LampColor = "amber" } do
		local value = runFolder:GetAttribute(key)
		run[key] = if value == nil then default else value
	end
	return run
end
local function readMe(run)
	local me = {}
	for key, default in { wood = 0, oil = 0, scrap = 0, flares = 0, flash = false, down = false, class = "keeper", battery = 100, pocket = 0 } do
		local value = player:GetAttribute(key)
		me[key] = if value == nil then default else value
	end
	me.operating = run.Operator == player.UserId
	return me
end
for _, key in { "Scrap", "Upgrade_lens", "Upgrade_tank", "Upgrade_winch", "LostDay" } do
	runFolder:GetAttributeChangedSignal(key):Connect(function()
		Interface.draw(context)
	end)
end
player:GetAttributeChangedSignal("flares"):Connect(function()
	Interface.draw(context)
end)
runFolder:GetAttributeChangedSignal("LostDay"):Connect(function()
	local day = runFolder:GetAttribute("LostDay")
	if day > 0 and Interface.sells("anchor", context) then
		Interface.notify("info", "Day " .. day .. " can be saved with an Anchor from the Shop, until dark")
	end
end)

-- The real price for this player, which Roblox may change by country
local function loadPrices(items, kind)
	for _, item in items do
		if item.id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(item.id, kind)
				end)
				if ok and info and info.PriceInRobux then
					context.prices[item.key] = info.PriceInRobux
					Interface.draw(context)
				end
			end)
		end
	end
end
loadPrices(Config.Passes, Enum.InfoType.GamePass)
loadPrices(Config.Products, Enum.InfoType.Product)

-- Prompts: nobody helps themselves up, and medics are faster ------------------------
ProximityPromptService.PromptShown:Connect(function(item)
	if item.Name == "Revive" then
		if player.Character and item:IsDescendantOf(player.Character) then
			item.Enabled = false
		elseif player:GetAttribute("class") == "medic" then
			item.HoldDuration = Config.ReviveTime / 2
		end
	end
end)

-- Tools ------------------------------------------------------------------------------
local operating = false
local function toggleTorch()
	if not operating then
		send("flash", not player:GetAttribute("flash"))
	end
end
local function throwFlare()
	if not operating then
		send("flare")
	end
end
local function leaveLamp()
	if operating then
		send("leaveLamp")
	end
end
Interface.torchButton.Activated:Connect(toggleTorch)
Interface.flareButton.Activated:Connect(throwFlare)
Interface.leaveButton.Activated:Connect(leaveLamp)
local function toggleShop()
	if Interface.isOpen() then
		Interface.close()
	elseif not operating then
		Interface.open("shop", context)
	end
end
Interface.shopButton.Activated:Connect(toggleShop)
Interface.breathButton.Activated:Connect(function()
	local profile = context.profile
	if profile then
		send(if profile.stock.breath > 0 then "use" else "buy", "breath")
	end
end)
Interface.cardChosen = function(index)
	send("vote", index)
end
local NUMBERS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }

UserInputService.InputBegan:Connect(function(input, handled)
	if handled then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonL1 then
		toggleTorch()
	elseif key == Enum.KeyCode.G or key == Enum.KeyCode.ButtonR1 then
		throwFlare()
	elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonB then
		leaveLamp()
	elseif key == Enum.KeyCode.B then
		toggleShop()
	elseif NUMBERS[key] then
		Interface.choose(NUMBERS[key])
	end
end)

-- The lamp wheel: the camera moves up to the glass and looks along the light -------------
local aimYaw, aimPitch, sinceAim = 0, -16, 0
local stick = Vector2.zero
local LAMP = Vector3.new(Island.Lighthouse.x, Island.LampHeight, Island.Lighthouse.z)

local function look(delta, speed)
	-- Turning right lowers the yaw, because yaw 90 points along +X
	aimYaw = (aimYaw - delta.X * speed) % 360
	aimPitch = math.clamp(aimPitch - delta.Y * speed, -50, 4)
end
UserInputService.InputChanged:Connect(function(input)
	if not operating then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		look(input.Delta, 0.22)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		look(input.Delta, 0.3)
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = if input.Position.Magnitude > 0.15 then Vector2.new(input.Position.X, -input.Position.Y) else Vector2.zero
	end
end)

local function setOperating(on)
	if on == operating then
		return
	end
	operating = on
	stick = Vector2.zero
	if on then
		aimYaw, aimPitch = beamYaw, -16
		camera.CameraType = Enum.CameraType.Scriptable
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		Interface.close()
	else
		camera.CameraType = Enum.CameraType.Custom
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

-- Every frame ------------------------------------------------------------------------------
local hopper = island:FindFirstChild("Hopper", true)
local castaway = island:FindFirstChild("Castaway", true)
local bench = island:FindFirstChild("Workbench", true)

RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera
	local run = readRun()
	local me = readMe(run)
	setOperating(me.operating)

	-- The beam follows the server, smoothed
	beamYaw = (beamYaw + ((beamTarget - beamYaw + 180) % 360 - 180) * (1 - math.exp(-10 * dt))) % 360
	if operating then
		look(stick, 90 * dt)
		sinceAim += dt
		if sinceAim > 0.1 then
			sinceAim = 0
			send("aim", aimYaw)
		end
		local direction = CFrame.Angles(0, math.rad(aimYaw + 180), 0) * CFrame.Angles(math.rad(aimPitch), 0, 0)
		local flat = Vector3.new(math.sin(math.rad(aimYaw)), 0, math.cos(math.rad(aimYaw)))
		camera.CFrame = CFrame.new(LAMP + flat * 7.2 + Vector3.new(0, 1.6, 0)) * direction
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	Atmosphere.setColor(run.LampColor)
	Atmosphere.setBeam(beamYaw, run.Lit and run.Phase == "night", operating)
	Atmosphere.update(dt, run.Phase, run.Time, run.Storm, camera, run.Event == "fog" and run.Phase == "night", Config.Chapters[run.Chapter])
	Creatures.update(dt, os.clock())

	hurt = math.max(0, hurt - dt * 1.6)
	-- The ground shakes under the giant
	shake = math.max(0, shake - dt * 1.8)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * shake
	end
	run.Boss = Creatures.giant()
	run.Breath = me.down and run.Phase == "night" and Interface.breathText(context) or nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local position = if root then root.Position else camera.CFrame.Position
	Interface.update(run, me, if operating then math.huge else Creatures.nearest(position), hurt)
	Interface.fuelSign(hopper, not operating and (me.wood + me.oil > 0 or run.Fuel < 20), position)
	Interface.castawaySign(castaway, run.Castaway == "waiting" or (run.Castaway == "guided" and run.Guide ~= player.UserId), position)
	Interface.benchSign(bench, not operating and me.scrap > 0, position)
end)
