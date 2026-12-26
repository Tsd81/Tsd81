-- The player's own bike: buttons, movement and camera. Nothing here gives money, the server watches the bike itself.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local Bikes = require(Shared.Bikes)
local CityMap = require(Shared.CityMap)
local Motion = require(Shared.Motion)
local Scenery = require(script.Parent.Scenery)

local Ride = {}
local V, C, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local STUDS = Config.StudsPerKmh
local UP = Vector3.yAxis
local K, B = Enum.KeyCode, Enum.UserInputType
local player = Players.LocalPlayer

Ride.touch = { left = false, right = false, gas = false, brake = false, drift = false, boost = false } -- set by the screen
Ride.mine = nil -- { hull, state, trick, lights } while riding
Ride.first = false -- first person
Ride.lifted = false -- one press lifts the front wheel, the next one brings it down
Ride.trick = "" -- one press starts a trick, the same button ends it
Ride.slow = false -- being arrested: the camera takes over
Ride.busy = false -- a window is open: no driving
Ride.kmh = 0
Ride.stats = nil
Ride.profile = nil
Ride.device = "keys" -- keys, pad or touch
Ride.send = function(...) end
Ride.shop = function() end -- open the shop
Ride.menu = function() end
Ride.felt = function(...) end -- landing or knock, 0..1

local input = { throttle = 0, brake = 0, steer = 0, wheelie = false, stoppie = false, drift = false, boost = false, trick = "" }
local options = { assist = true, quad = false }
local ground = { hit = true, slope = 0 }
local state, info, hull
local normal, vertical = UP, 0
local crashed, wet, lights, knocked = false, 0, false, 0
local orbitX, orbitY, orbitAt = 0, 0, 0 -- camera turned by the player
local camYaw, camPos, shake = 0, nil, 0

local rays = RaycastParams.new()
rays.CollisionGroup = "Bike"
rays.RespectCanCollide = true

function Ride.refresh(profile)
	Ride.profile = profile
	options.assist = profile.assist ~= false
	local own = profile.vehicles[profile.current]
	local extra = { boost = profile.passes and profile.passes.boost, tire = own.tire, scrape = Bikes.info(profile.current).scrape }
	Ride.stats = Logic.stats(profile.current, own.up, extra)
	extra.dirt = true
	Ride.dirtStats = Logic.stats(profile.current, own.up, extra)
end

function Ride.start(newHull, frame)
	hull = newHull
	info = Bikes.info(hull:GetAttribute("Key"))
	options.quad = info.track ~= nil
	local look = frame.LookVector
	state = Motion.new(math.atan2(-look.X, -look.Z))
	normal, vertical, crashed = UP, 0, false
	input.trick = ""
	Ride.lifted, Ride.trick, Ride.slow = false, "", false
	camYaw, camPos = state.yaw, nil
	hull.Align.Enabled = true
	hull.CFrame = frame
	hull.AssemblyLinearVelocity = Vector3.zero
	Ride.mine = { hull = hull, state = state, trick = "", lights = lights }
	GuiService.TouchControlsEnabled = false
end

local hiddenParts, hiddenAt = {}, 0
local function hideHead(on)
	local character = player.Character
	if on and character then
		-- Helmets change now and then; the default camera script fights back every frame
		if os.clock() - hiddenAt > 0.5 then
			hiddenAt = os.clock()
			for _, item in character:GetDescendants() do
				if item:IsA("BasePart") and (item.Name == "Head" or item.Name == "Gear" or item:FindFirstAncestorOfClass("Accessory")) then
					hiddenParts[item] = true
				end
			end
		end
		for item in hiddenParts do
			item.LocalTransparencyModifier = 1
		end
	elseif next(hiddenParts) then
		for item in hiddenParts do
			item.LocalTransparencyModifier = 0
		end
		table.clear(hiddenParts)
		hiddenAt = 0
	end
end

function Ride.stop()
	Ride.mine, state = nil, nil
	Ride.kmh = 0
	Ride.lifted, Ride.trick, Ride.slow = false, "", false
	hideHead(false)
	GuiService.TouchControlsEnabled = true
	local character = player.Character
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	if character then
		camera.CameraSubject = character:FindFirstChildOfClass("Humanoid")
	end
end

-- The rider flies on by itself, the camera stays with it
function Ride.crash(velocity)
	crashed = true
	Ride.mine = nil
	state = nil
	Ride.lifted, Ride.trick = false, ""
	Ride.kmh = 0
	shake = 1
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = velocity * 0.75 + V(0, 22, 0)
		root.AssemblyAngularVelocity = V(math.random(-9, 9), math.random(-4, 4), math.random(-9, 9))
	end
	if hull and hull.Parent then
		hull.Align.Enabled = false
		hull.AssemblyLinearVelocity = velocity * 0.6 + V(0, 8, 0)
	end
end

local function fall(reason)
	if not crashed then
		crashed = true
		Ride.send("crash", reason)
	end
end

-- Buttons ----------------------------------------------------------------------------------------------------
local TRICK_KEYS = { K.One, K.Two, K.Three, K.Four, K.Five, K.Six, K.Seven, K.Eight }
local PAD_TRICKS = { K.DPadUp, K.DPadRight, K.DPadDown, K.DPadLeft }
local pad = {} -- [key] = true while held
local stickX, lookX, lookY, right, left = 0, 0, 0, 0, 0

local function dead(value)
	return if math.abs(value) < 0.14 then 0 else (value - 0.14 * math.sign(value)) / 0.86
end

local function readButtons()
	local typing = UserInputService:GetFocusedTextBox() ~= nil or Ride.busy or GuiService.MenuIsOpen
	local function key(...)
		if typing then
			return false
		end
		for _, code in { ... } do
			if UserInputService:IsKeyDown(code) then
				return true
			end
		end
		return false
	end
	local touch = Ride.touch
	local usePad = not typing
	local function button(code)
		return usePad and pad[code] == true
	end
	input.throttle = math.max(if key(K.W, K.Up) or touch.gas then 1 else 0, if usePad then right else 0)
	input.brake = math.max(if key(K.S, K.Down) or touch.brake then 1 else 0, if usePad then left else 0)
	local steer = (if key(K.D, K.Right) or touch.right then 1 else 0) - (if key(K.A, K.Left) or touch.left then 1 else 0)
	input.steer = math.clamp(steer + (if usePad then stickX else 0), -1, 1)
	input.wheelie = Ride.lifted
	input.drift = key(K.Space) or touch.drift or button(K.ButtonB)
	input.stoppie = key(K.Q) or button(K.ButtonR1)
	input.boost = key(K.F) or touch.boost or button(K.ButtonX)
end

function Ride.lift()
	if state and not crashed then
		Ride.lifted = not Ride.lifted
	end
end

function Ride.stunt(key)
	if state and not crashed then
		Ride.trick = if Ride.trick == key then "" else key
	end
end

local LIFT = { K.LeftControl, K.RightControl, K.LeftShift, K.RightShift, K.ButtonA }

local function pressed(item, used)
	local kind = item.UserInputType
	if kind == B.Touch then
		Ride.device = "touch"
	elseif kind == B.Keyboard or kind == B.MouseButton1 then
		Ride.device = "keys"
	elseif string.sub(kind.Name, 1, 7) == "Gamepad" then
		Ride.device = "pad"
		pad[item.KeyCode] = true
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local code = item.KeyCode
	if code == K.ButtonSelect then
		Ride.menu()
		return
	end
	if code == K.M and not GuiService.MenuIsOpen then
		Ride.menu()
		return
	end
	if Ride.busy or GuiService.MenuIsOpen then
		return
	end
	-- Roblox uses some of these keys itself, on the bike they always belong to the bike
	if table.find(LIFT, code) then
		Ride.lift()
		return
	end
	local cross = table.find(PAD_TRICKS, code)
	local number = if cross then cross + (if pad[K.ButtonL1] then 4 else 0) else table.find(TRICK_KEYS, code) or 0
	local trick = Config.Tricks[number]
	if trick then
		Ride.stunt(trick.key)
		return
	end
	if used then
		return
	end
	if code == K.E or code == K.ButtonY then
		Ride.send("mount")
	elseif code == K.C or code == K.ButtonR3 then
		Ride.view()
	elseif code == K.L then
		Ride.lamp()
	elseif code == K.R then
		Ride.send("reset")
	elseif code == K.T or code == K.ButtonL3 then
		Ride.shop()
	end
end

-- Views of the camera: distance, height of the look, turn around the bike
local VIEWS = {
	{ name = "NORMAL", away = 14.5, tilt = -0.2, turn = 0 },
	{ name = "FAR", away = 27, tilt = -0.27, turn = 0 },
	{ name = "SIDE", away = 13, tilt = -0.08, turn = math.pi / 2 },
	{ name = "FIRST PERSON", first = true },
	{ name = "NEAR", away = 9.5, tilt = -0.14, turn = 0 },
}
local view = VIEWS[1]
function Ride.view()
	view = VIEWS[(table.find(VIEWS, view) or 0) % #VIEWS + 1]
	Ride.first = view.first == true
	orbitX, orbitY = 0, 0
	Ride.seen(view.name)
end
Ride.seen = function(...) end

function Ride.lamp()
	lights = not lights
	if Ride.mine then
		Ride.mine.lights = lights
	end
end

function Ride.connect()
	UserInputService.InputBegan:Connect(pressed)
	UserInputService.InputEnded:Connect(function(item)
		pad[item.KeyCode] = nil
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		table.clear(pad)
		stickX, lookX, lookY, right, left = 0, 0, 0, 0, 0
	end)
	UserInputService.InputChanged:Connect(function(item, used)
		local code, at = item.KeyCode, item.Position
		if code == K.Thumbstick1 then
			stickX = dead(at.X)
		elseif code == K.Thumbstick2 then
			lookX, lookY = dead(at.X), dead(at.Y)
		elseif code == K.ButtonR2 then
			right = at.Z
		elseif code == K.ButtonL2 then
			left = at.Z
		elseif item.UserInputType == B.MouseMovement and UserInputService:IsMouseButtonPressed(B.MouseButton2) then
			orbitX -= item.Delta.X * 0.006
			orbitY = math.clamp(orbitY + item.Delta.Y * 0.004, -0.35, 1.1)
			orbitAt = os.clock()
		elseif item.UserInputType == B.Touch and not used and Ride.mine and item.Position.X > workspace.CurrentCamera.ViewportSize.X * 0.3 then
			orbitX -= item.Delta.X * 0.007
			orbitY = math.clamp(orbitY + item.Delta.Y * 0.005, -0.35, 1.1)
			orbitAt = os.clock()
		end
	end)
	-- The right mouse button turns the camera and must not run away from the window
	UserInputService.InputBegan:Connect(function(item, used)
		if item.UserInputType == B.MouseButton2 and Ride.mine and not used then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end)
	UserInputService.InputEnded:Connect(function(item)
		if item.UserInputType == B.MouseButton2 then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)
end

-- Movement: before every physics step --------------------------------------------------------------------------
local function heading()
	return V(-math.sin(state.yaw), 0, -math.cos(state.yaw))
end

local function climb(over)
	local way = heading()
	return math.deg(math.atan2(-over:Dot(way), math.max(0.1, over.Y)))
end

-- Cars are only drawn, so the bike checks them by itself
local function traffic(at, velocity)
	if at.Y > 8 or os.clock() < knocked then
		return
	end
	local own = velocity.Magnitude / STUDS
	for _, car in Scenery.cars do
		local x, z = at.X - car.x, at.Z - car.z
		if x * x + z * z < 260 then
			local along, across = x * car.dx + z * car.dz, -x * car.dz + z * car.dx
			local long, wide = if car.bike then 4.4 else 9.6, if car.bike then 1.4 else 4.3
			if math.abs(along) < long and math.abs(across) < wide + 0.6 then
				local other = V(car.dx, 0, car.dz) * car.speed
				local hard = (velocity - other).Magnitude / STUDS
				if own > 6 and hard > (if car.police then 45 else Config.Motion.CrashSpeed) then
					fall("car")
				else
					-- Pushed out through the closest side
					local gapA, gapB = long - math.abs(along), wide + 0.6 - math.abs(across)
					local out = if gapA < gapB then V(car.dx, 0, car.dz) * math.sign(along) else V(-car.dz, 0, car.dx) * math.sign(across)
					state.speed *= 0.4
					knocked = os.clock() + 0.25
					hull.CFrame += out * math.min(gapA, gapB)
					Ride.felt(0.3)
				end
				return
			end
		end
	end
end

function Ride.step(dt)
	readButtons()
	if not state or crashed or Ride.slow or not hull or not hull.Parent or not Ride.stats then
		return
	end
	dt = math.min(dt, 1 / 20)
	local at = hull.Position
	local radius = hull.Size.Y / 2
	local base = info.front.Z - info.rear.Z -- negative: forward is -Z
	local length = math.abs(base)
	-- On the front wheel the rear one is high above the road
	local height = radius
	if state.pitch < 0 then
		height = math.max(radius, info.frontRadius + length * math.sin(rad(-state.pitch)))
	end
	local way = heading()
	local hit = workspace:Raycast(at + V(0, 1, 0), V(0, -height - 5, 0), rays)
	local ahead = workspace:Raycast(at + way * math.clamp(state.speed * 0.04, -2, 4) + V(0, 1, 0), V(0, -height - 5, 0), rays)
	local floor = hit and hit.Position.Y or -1e4
	if ahead and ahead.Normal.Y > 0.5 and ahead.Position.Y > floor and ahead.Position.Y - floor < 1.4 then
		floor = ahead.Position.Y
	end
	local gap = at.Y - height - floor
	local was = ground.hit
	ground.hit = hit ~= nil and hit.Normal.Y > 0.4 and gap < (if was then 0.4 else 0.12)
	if ground.hit then
		if not was then
			-- Landing: the wheels must meet the ground at a sane angle
			local slope = climb(hit.Normal)
			state.pitch -= slope
			normal = hit.Normal
			local drop = math.max(0, -vertical)
			if state.pitch < -48 or state.pitch > Ride.stats.scrape + Config.Wheelie.LoopOver then
				fall("landing")
				return
			end
			if state.pitch > 0 then
				state.turn = math.min(state.turn, 0) - drop * 0.4
			end
			Ride.felt(math.clamp(drop / 90, 0, 1))
			shake = math.max(shake, math.clamp(drop / 110, 0, 0.6))
		end
		normal = normal:Lerp(hit.Normal, math.min(1, dt * 14)).Unit
	elseif was then
		-- Take-off: keep the direction of the ramp
		local slope = climb(normal)
		state.pitch += slope
		state.speed *= math.cos(rad(slope))
		state.turn = 0
		normal = UP
	end
	ground.slope = if ground.hit then climb(normal) else 0

	-- Tricks need some speed
	local fast = math.abs(state.speed) / STUDS >= Config.TrickMinSpeed
	if not fast or state.stoppie then
		Ride.trick = ""
	end
	local trick = Ride.trick
	if trick ~= input.trick then
		input.trick = trick
		Ride.mine.trick = trick
		Ride.send("trick", trick)
	end
	if options.quad then
		input.stoppie = false
	end
	local stats = if CityMap.inPark(at.X, at.Z) then Ride.dirtStats else Ride.stats
	if Motion.step(state, input, ground, stats, options, dt) == "loop" then
		fall("loop")
		return
	end
	if state.landed then
		Ride.lifted = false
		state.landed = false
	end

	local frame = Motion.frame(state, normal)
	local velocity
	if ground.hit then
		velocity = frame.LookVector * state.speed + frame.RightVector * (state.side + state.kick)
		local fix = -gap * 14
		velocity += V(0, math.clamp(fix, -8, 25), 0)
	else
		velocity = heading() * state.speed + V(math.cos(state.yaw), 0, -math.sin(state.yaw)) * state.side
		velocity += V(0, hull.AssemblyLinearVelocity.Y, 0)
	end

	-- Walls in front of the wheels (or behind them when rolling back)
	local travel = V(velocity.X, 0, velocity.Z)
	local speed = travel.Magnitude
	if speed > 0.4 then
		local dir = travel.Unit
		local front = dir:Dot(way) > 0
		local reach = if front then length * math.max(0.25, math.cos(rad(state.pitch))) + info.frontRadius else info.rearRadius
		local from = at + V(0, 1.2 - height + math.max(0, ground.slope) * 0.02, 0)
		local wall = workspace:Raycast(from, (if ground.hit then (dir - normal * dir:Dot(normal)).Unit else dir) * (reach + speed * dt + 0.3), rays)
		if wall and wall.Normal.Y < 0.45 then
			local flat = V(wall.Normal.X, 0, wall.Normal.Z)
			flat = if flat.Magnitude > 0.01 then flat.Unit else -dir
			local into = -dir:Dot(flat)
			if into * speed / STUDS > Config.Motion.CrashSpeed then
				fall("wall")
				return
			end
			-- Slow or slanted: slide along the wall
			if into > 0 then
				local along = travel + flat * (into * speed)
				if into < 0.75 and along.Magnitude > 1 and front then
					local goal = math.atan2(-along.X, -along.Z)
					local turn = (goal - state.yaw + math.pi) % (2 * math.pi) - math.pi
					state.yaw += turn * math.min(1, dt * 12)
					state.speed = math.min(state.speed, along.Magnitude)
				else
					along = Vector3.zero
					state.speed = 0
				end
				state.side = 0
				velocity = along + flat * 1.5 + V(0, velocity.Y, 0)
			end
		end
	end
	traffic(at + way * (length / 2), velocity)
	if crashed then
		return
	end

	vertical = velocity.Y
	hull.AssemblyLinearVelocity = velocity
	hull.Align.CFrame = Motion.body(state, normal)
	Ride.kmh = math.abs(state.speed) / STUDS
	if at.Y < -5 and os.clock() > wet then
		wet = os.clock() + 1.5
		Ride.send("water")
	end
end

local high = 0 -- 0..1: the camera view of a wheelie
-- Camera: every frame ------------------------------------------------------------------------------------------------
function Ride.look(dt)
	local camera = workspace.CurrentCamera
	if not state and not crashed then
		hideHead(false)
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	if Ride.slow then
		return
	end
	if lookX ~= 0 or lookY ~= 0 then
		orbitX -= lookX * dt * 2.6
		orbitY = math.clamp(orbitY - lookY * dt * 1.6, -0.35, 1.1)
		orbitAt = os.clock()
	elseif os.clock() - orbitAt > 1.6 then
		local back = math.exp(-dt * 3)
		orbitX, orbitY = orbitX * back, orbitY * back
	end
	shake = math.max(0, shake - dt * 1.8)
	local jolt = A((math.random() - 0.5) * shake * 0.06, (math.random() - 0.5) * shake * 0.06, 0)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local kmh = Ride.kmh
	local wide = 70 + math.min(22, kmh / 300 * 26) + (if state and state.boosting then 5 else 0)
	camera.FieldOfView += (wide - camera.FieldOfView) * math.min(1, dt * 5)
	if Ride.first and state and head then
		hideHead(true)
		local frame = hull.CFrame
		-- The rider keeps the eyes on the road while the bike goes up
		local flat = Motion.frame(state, UP) * A(rad(state.pitch) * 0.35, 0, 0) * A(0, 0, -rad(state.roll) * 0.5)
		camera.CFrame = (C(head.Position + frame.UpVector * 0.15) * flat * A(-orbitY * 0.8, orbitX, 0) * C(0, 0.1, -0.35)) * jolt
		camera.Focus = camera.CFrame * C(0, 0, -20)
		return
	end
	hideHead(false)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target
	if state then
		-- In a wheelie the camera stays with the rider, low and level, and the bike swings under it
		high += (math.clamp((state.pitch - 15) / 30, 0, 1) - high) * math.min(1, dt * 4)
		local lean = rad(state.roll)
		target = hull.Position + V(0, 3.4 + 0.5 * high, 0) + heading() * 1.6
		target += V(math.cos(state.yaw), 0, -math.sin(state.yaw)) * math.sin(lean) * 3 * high
		local delta = (state.yaw - camYaw + math.pi) % (2 * math.pi) - math.pi
		camYaw += delta * math.min(1, dt * (5.5 - 2 * high))
	elseif root then
		target = root.Position + V(0, 1.5, 0)
	else
		return
	end
	camPos = if camPos and (camPos - target).Magnitude < 60 then camPos:Lerp(target, math.min(1, dt * 18)) else target
	local look = if view.first then VIEWS[1] else view
	local away = look.away + math.min(5, kmh / 40)
	local turn = A(0, camYaw + look.turn + orbitX, 0) * A(look.tilt * (1 - 0.35 * high) - orbitY, 0, 0)
	local offset = turn * V(0, 0, away)
	local hit = workspace:Raycast(camPos, offset, rays)
	if hit then
		offset = offset.Unit * math.max(2.5, (hit.Position - camPos).Magnitude - 0.6)
	end
	camera.CFrame = CFrame.lookAt(camPos + offset, camPos) * jolt
	camera.Focus = C(camPos)
end

-- Caught: a slow turn around the player, closer and closer. part: 0..1
local arrest = 0
function Ride.arrest(dt, part)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if not Ride.slow then
		Ride.slow = true
		local look = workspace.CurrentCamera.CFrame.LookVector
		arrest = math.atan2(-look.X, -look.Z)
	end
	arrest += dt * 0.12
	hideHead(false)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local target = root.Position + V(0, 1, 0)
	local offset = A(0, arrest, 0) * A(-0.22, 0, 0) * V(0, 0, 13 - 4 * part)
	local hit = workspace:Raycast(target, offset, rays)
	if hit then
		offset = offset.Unit * math.max(2.5, (hit.Position - target).Magnitude - 0.6)
	end
	camera.CFrame = CFrame.lookAt(target + offset, target) * A(0, 0, 0.05 * part)
	camera.Focus = C(target)
	camera.FieldOfView = 66 - 12 * part
end

function Ride.done()
	crashed = false
end
Ride.lampOn = function()
	return lights
end

return Ride
