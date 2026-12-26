-- Draws every bike and moves every rider: parts of the bike, wheels, steering, lights, sparks, arms and legs.
-- The server only moves an invisible ball; everything that can be seen is put on it here, in each player's own game.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local Bikes = require(Shared.Bikes)
local Pose = require(Shared.Pose)
local Motion = require(Shared.Motion)
local Body = require(Shared.Body)

local Rig = {}
local V, C, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local STUDS = Config.StudsPerKmh
local rigs = {} -- [hull] = rig
Rig.rigs = rigs
Rig.night = 0 -- 0 day .. 1 night, set by the scenery

local function hidden(name, size)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size or V(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Massless = true
	return part
end

local function weld(a, b, offset)
	local item = Instance.new("Weld")
	item.Part0, item.Part1, item.C0 = a, b, offset or C()
	item.Parent = b
	return item
end
Rig.weld, Rig.hidden = weld, hidden

local function emitter(parent, kind)
	local item = Instance.new("ParticleEmitter")
	item.Enabled = false
	if kind == "spark" then
		item.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		item.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 110, 20))
		item.LightEmission = 1
		item.Size = NumberSequence.new(0.35, 0)
		item.Lifetime = NumberRange.new(0.25, 0.6)
		item.Speed = NumberRange.new(16, 34)
		item.SpreadAngle = Vector2.new(24, 14)
		item.Acceleration = V(0, -60, 0)
		item.Rate = 170
	else
		item.Texture = "rbxasset://textures/particles/smoke_main.dds"
		item.Color = ColorSequence.new(Color3.fromRGB(205, 205, 205))
		item.Transparency = NumberSequence.new(0.72, 1)
		item.Size = NumberSequence.new(1.1, 4.4)
		item.Lifetime = NumberRange.new(0.5, 1.1)
		item.Speed = NumberRange.new(2, 6)
		item.SpreadAngle = Vector2.new(50, 50)
		item.Rate = 42
	end
	item.Parent = parent
	return item
end

local function sound(parent, name, fallback, volume)
	local id = Config.Sounds[name]
	local item = Instance.new("Sound")
	item.Name = name
	item.SoundId = if id and id ~= 0 then "rbxassetid://" .. id else fallback or ""
	item.Volume = volume or 0.4
	item.RollOffMaxDistance = 220
	item.RollOffMinDistance = 12
	item.Parent = parent
	return item
end
Rig.sound = sound

local function tint(rig)
	local colors = Bikes.colors(rig.key, Bikes.readPaint(rig.hull:GetAttribute("Paint")))
	for _, piece in rig.pieces do
		if colors[piece.zone] then
			piece.part.Color = colors[piece.zone]
		end
	end
	local tire = rig.hull:GetAttribute("Tire")
	for _, piece in rig.pieces do
		if piece.variant ~= "" then
			piece.part.Transparency = if Bikes.shows(piece, rig.info, tire) then 0 else 1
		end
	end
	local light = Logic.find(Config.Lights, rig.hull:GetAttribute("Light") or "off")
	rig.glow.Enabled = light ~= nil and light.color ~= nil
	if light and light.color then
		rig.glow.Color = Color3.fromRGB(light.color[1], light.color[2], light.color[3])
	end
end

local function build(rig)
	local info, hull = rig.info, rig.hull
	local list = Bikes.template(rig.key) -- waits while the model is being made
	if rigs[hull] ~= rig or not hull.Parent then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Look"
	local handles = {}
	local function handle(name)
		local part = hidden(name)
		part.CFrame = hull.CFrame
		handles[name] = { part = part, weld = weld(if name == "body" then hull else handles.body.part, part) }
		part.Parent = model
	end
	handle("body")
	for _, piece in list do
		if not handles[piece.group] then
			handle(piece.group)
		end
		local part = piece.part:Clone()
		local item = { part = part, zone = piece.zone, variant = piece.variant }
		weld(handles[piece.group].part, part, piece.offset)
		part.Parent = model
		table.insert(rig.pieces, item)
	end
	rig.handles, rig.model = handles, model
	local base = handles.body.part
	rig.glow = Instance.new("PointLight")
	rig.glow.Range, rig.glow.Brightness = 13, 3.2
	rig.glow.Parent = base
	local spark = Instance.new("Attachment")
	spark.CFrame = C(info.scrapeAt or info.rear) * A(rad(60), math.pi, 0)
	spark.Parent = base
	rig.sparks = emitter(spark, "spark")
	local smoke = Instance.new("Attachment")
	smoke.Position = V(0, 0.2, info.rear.Z + 0.6)
	smoke.Parent = base
	rig.smoke = emitter(smoke, "smoke")
	if info.lamp then
		local lamp = Instance.new("Attachment")
		lamp.CFrame = C(info.lamp) * A(rad(-8), 0, 0)
		lamp.Parent = (handles.fork or handles.body).part
		rig.beam = Instance.new("SpotLight")
		rig.beam.Range, rig.beam.Angle, rig.beam.Brightness, rig.beam.Face = 60, 70, 3, Enum.NormalId.Front
		rig.beam.Color = Color3.fromRGB(240, 244, 255)
		rig.beam.Parent = lamp
	end
	local item = Logic.vehicles[rig.key]
	local kind = if item and item.kind == "Electric" then "electric" else "petrol"
	rig.engine = sound(base, kind, nil, if kind == "electric" then 0.22 else 0.35)
	rig.engine.Looped = true
	rig.scrape = sound(base, "scrape", nil, 0.5)
	rig.scrape.Looped = true
	if rig.engine.SoundId ~= "" then
		rig.engine:Play()
	end
	model.Parent = rig.folder
	tint(rig)
	rig.ready = true
end

function Rig.add(hull, folder)
	if rigs[hull] then
		return
	end
	local key = hull:GetAttribute("Key")
	if not key then
		return
	end
	local rig = {
		hull = hull, key = key, info = Bikes.info(key), folder = folder, pieces = {}, spin = 0, steer = 0, roll = 0, pitch = 0, speed = 0, ready = false,
		pull = 0, hang = 0, push = 0, was = 0, high = 0, dip = 0, dipping = 0, sag = 0, sagging = 0, susp = C(), trick = "", blend = 0, clock = math.random() * 10, last = hull.Position, yaw = 0, owner = hull:GetAttribute("Owner"),
		item = Logic.vehicles[key],
	}
	rig.quad = rig.info.track ~= nil
	rigs[hull] = rig
	rig.changed = hull.AttributeChanged:Connect(function()
		if rig.ready then
			tint(rig)
		end
	end)
	task.spawn(build, rig)
end

function Rig.remove(hull)
	local rig = rigs[hull]
	if rig then
		rigs[hull] = nil
		rig.changed:Disconnect()
		if rig.model then
			rig.model:Destroy()
		end
	end
end

-- The avatar of the rider: joints are read again when the avatar changes
local bodies = setmetatable({}, { __mode = "k" })
local function bodyOf(character)
	local entry = bodies[character]
	if not entry or (entry.body == nil and os.clock() > entry.again) or (entry.body and entry.scale ~= character:GetScale()) then
		entry = { body = Body.read(character), again = os.clock() + 0.5, scale = character:GetScale() }
		bodies[character] = entry
	end
	return entry.body
end
Rig.bodyOf = bodyOf

local spec = { trick = "", t = 0, wheelie = 0, clock = 0, steer = 0, pull = 0, hang = 0, brake = 0, frame = C() }

-- Before the physics step: the pose of every rider. `mine` holds the exact numbers of the local bike.
function Rig.pose(dt, mine, eye)
	for hull, rig in rigs do
		local player = Players:GetPlayerByUserId(rig.owner or 0)
		local character = player and player.Character
		if character and hull:GetAttribute("Riding") and not hull:GetAttribute("Down") and (hull.Position - eye).Magnitude < 420 then
			local body = bodyOf(character)
			if body then
				-- One trick ends before another begins
				local wanted = hull:GetAttribute("Trick") or ""
				if mine and mine.hull == hull then
					wanted = mine.trick
				end
				if rig.trick ~= wanted and rig.blend > 0 then
					rig.blend = math.max(0, rig.blend - dt * 4.5)
				else
					rig.trick = wanted
					rig.blend = if wanted == "" then 0 else math.min(1, rig.blend + dt * 3.2)
				end
				spec.trick, spec.t = rig.trick, rig.blend
				spec.wheelie, spec.clock, spec.steer = rig.pitch, rig.clock, rig.steer
				spec.pull, spec.hang, spec.brake, spec.frame = rig.pull, rig.hang, math.clamp(-rig.push / 60, -1, 1), rig.susp
				local root = Pose.root(rig.info, body.measure.seat)
				local transforms = Pose.solve(body.measure, Pose.spec(rig.info, body.measure, root, spec))
				for name, motor in body.motors do
					motor.Transform = transforms[name]
				end
			end
		end
	end
end

-- Springs: the front dips when braking and when it comes down from a wheelie, the rear sinks under gas
local function suspend(rig, dt)
	if dt <= 0 then
		return
	end
	local pitch = rig.pitch
	rig.push += (math.clamp((rig.speed - rig.was) / dt, -90, 90) - rig.push) * math.min(1, dt * 7)
	rig.was = rig.speed
	local rate = (pitch - rig.high) / dt
	local up = pitch > 4
	if rig.high > 2 and pitch <= 2 then
		rig.dipping += math.clamp(-rate * 0.05, 0.6, 5) -- the front wheel meets the road
	end
	rig.high = pitch
	local front = if up then -0.12 else math.clamp(-rig.push * 0.0035, -0.1, 0.2)
	local back = if up then 0.1 + math.clamp(rate * 0.0012, -0.05, 0.1) else math.clamp(rig.push * 0.003, -0.08, 0.14)
	dt = math.min(dt, 1 / 30)
	rig.dipping += ((front - rig.dip) * 190 - rig.dipping * 13) * dt
	rig.sagging += ((back - rig.sag) * 190 - rig.sagging * 13) * dt
	rig.dip = math.clamp(rig.dip + rig.dipping * dt, -0.16, 0.3)
	rig.sag = math.clamp(rig.sag + rig.sagging * dt, -0.12, 0.24)
	local length = math.max(1, rig.info.rear.Z - rig.info.front.Z)
	rig.susp = C(0, -rig.sag, 0) * A((rig.sag - rig.dip) / length, 0, 0)
end

-- Every frame: wheels, steering, lights, sparks
function Rig.draw(dt, mine)
	for hull, rig in rigs do
		if rig.ready and hull.Parent then
			local info, own = rig.info, mine and mine.hull == hull and mine or nil
			local frame = hull.CFrame
			local ahead = Motion.ahead(frame)
			rig.clock += dt
			if own then
				local s = own.state
				rig.speed, rig.pitch, rig.roll, rig.steer = s.speed, s.pitch, s.roll, -s.steer * rad(24) / (1 + math.abs(s.speed) / 40)
				-- With the front in the air the bars only follow a little, the lean does the turning
				rig.steer *= 1 - 0.5 * math.clamp(s.pitch / 20, 0, 1)
				rig.pull = s.pull
				-- While the bike tips over the rider stays above the road, then settles into the lean
				local up = math.clamp(s.pitch / 25, 0, 1)
				local goal = s.steer + (math.clamp(s.roll / 38 * 0.7 - s.tip / 150, -1, 1) - s.steer) * up
				rig.hang += (goal - rig.hang) * math.min(1, dt * 10)
			else
				-- Other players: from how their bike really moves
				local moved = frame.Position - rig.last
				local flat = V(moved.X, 0, moved.Z)
				local speed = if dt > 0 then flat.Magnitude / dt else 0
				speed *= if flat:Dot(ahead) < 0 then -1 else 1
				rig.speed += (math.clamp(speed, -300, 300) - rig.speed) * math.min(1, dt * 10)
				rig.pitch, rig.roll = Motion.read(frame)
				local yaw = math.atan2(-ahead.X, -ahead.Z)
				local turned = (yaw - rig.yaw + math.pi) % (2 * math.pi) - math.pi
				rig.yaw = yaw
				local goal = if math.abs(rig.speed) > 3 and dt > 0 then math.clamp(turned / dt * 5 / math.abs(rig.speed), -0.4, 0.4) else 0
				if rig.pitch > 15 then
					goal *= 0.2
				end
				rig.steer += (goal - rig.steer) * math.min(1, dt * 8)
				rig.hang += (math.clamp(rig.roll / 45, -1, 1) - rig.hang) * math.min(1, dt * 6)
				local lifting = if rig.pitch > 2 and rig.pitch < 32 and rig.pitch > rig.high + 25 * dt then 1 else 0
				rig.pull += (lifting - rig.pull) * math.min(1, dt * 7)
			end
			suspend(rig, dt)
			rig.last = frame.Position
			rig.spin = (rig.spin - rig.speed * dt / info.rearRadius) % (2 * math.pi)
			-- A leaning tire touches the road closer to its side
			local lean = math.asin(math.clamp(frame.RightVector.Y, -1, 1))
			local radius = hull.Size.Y / 2
			local drop = if rig.quad then 0 else info.rearRadius * (1 - math.cos(lean))
			drop += radius - info.rearRadius
			rig.handles.body.weld.C0 = C(frame:VectorToObjectSpace(V(0, -drop, 0))) * rig.susp * C(-info.rear)
			local dip, sag = C(0, rig.dip, 0), C(0, rig.sag, 0)
			local steer
			if rig.quad then
				local pivot = info.steer
				steer = C(pivot) * CFrame.fromAxisAngle(V(0, math.cos(rad(info.rake)), math.sin(rad(info.rake))), rig.steer) * C(-pivot)
				for name, side in { frontL = -1, frontR = 1 } do
					local item = rig.handles[name]
					if item then
						local hub = V(info.track * side, info.front.Y, info.front.Z)
						item.weld.C0 = dip * C(hub) * A(0, rig.steer, 0) * A(rig.spin, 0, 0) * C(-hub)
					end
				end
				for _, name in { "rearL", "rearR" } do
					local item = rig.handles[name]
					if item then
						item.weld.C0 = sag * C(info.rear) * A(rig.spin, 0, 0) * C(-info.rear)
					end
				end
			else
				local angle = rad(info.rake)
				steer = C(info.steer) * CFrame.fromAxisAngle(V(0, math.cos(angle), math.sin(angle)), rig.steer) * C(-info.steer)
				if rig.handles.front then
					rig.handles.front.weld.C0 = dip * steer * C(info.front) * A(rig.spin * info.rearRadius / info.frontRadius, 0, 0) * C(-info.front)
				end
				if rig.handles.rear then
					rig.handles.rear.weld.C0 = sag * C(info.rear) * A(rig.spin, 0, 0) * C(-info.rear)
				end
			end
			if rig.handles.fork then
				rig.handles.fork.weld.C0 = steer
			end
			local down = hull:GetAttribute("Down")
			local limit = math.clamp(info.scrape or Config.Wheelie.Scrape, Config.Wheelie.ScrapeMin, Config.Wheelie.ScrapeMax)
			local scraping = if own then own.state.scraping else (rig.pitch >= limit - 1.5 and rig.speed > 6)
			rig.sparks.Enabled = scraping or (down and math.abs(rig.speed) > 12) or false
			rig.smoke.Enabled = own ~= nil and own.state.drift and math.abs(own.state.side) > 4
			if rig.beam then
				rig.beam.Enabled = Rig.night > 0.3 or (own ~= nil and own.lights)
			end
			if rig.scrape.SoundId ~= "" and rig.sparks.Enabled ~= rig.scrape.Playing then
				rig.scrape.Playing = rig.sparks.Enabled
			end
			rig.engine.PlaybackSpeed = 0.55 + math.min(1.9, math.abs(rig.speed) / STUDS / 90) + (if own then own.state.throttle * 0.25 else 0.1)
			rig.engine.Volume = if hull:GetAttribute("Riding") then (if rig.item and rig.item.kind == "Electric" then 0.22 else 0.32) else 0
		end
	end
end

return Rig
