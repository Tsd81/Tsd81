-- Draws the creatures. The server only sends positions; bodies and walking are made here,
-- so movement stays smooth and costs the server nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)

local Creatures = {}
local rgb = Color3.fromRGB
local rad = math.rad
local rigs = {}
local folder = Instance.new("Folder")
folder.Name = "Creatures"
folder.Parent = workspace

local SKIN, CLOTH, WEED = rgb(74, 84, 82), rgb(34, 39, 42), rgb(36, 50, 36)
-- name, width, length, depth, colour
local BODY = {
	{ "pelvis", 1.5, 1.2, 1.05, CLOTH }, { "belly", 1.35, 1.7, 0.95, CLOTH }, { "chest", 2.05, 1.9, 1.25, CLOTH },
	{ "neck", 0.55, 1, 0.55, SKIN }, { "head", 1.05, 1.45, 1.2, SKIN }, { "jaw", 0.75, 0.8, 0.85, SKIN },
	{ "armL", 0.62, 2.1, 0.62, CLOTH }, { "armR", 0.62, 2.1, 0.62, CLOTH }, { "foreL", 0.46, 2.2, 0.46, SKIN }, { "foreR", 0.46, 2.2, 0.46, SKIN },
	{ "handL", 0.55, 1.15, 0.3, SKIN }, { "handR", 0.55, 1.15, 0.3, SKIN },
	{ "thighL", 0.8, 1.9, 0.8, CLOTH }, { "thighR", 0.8, 1.9, 0.8, CLOTH }, { "shinL", 0.55, 1.9, 0.6, SKIN }, { "shinR", 0.55, 1.9, 0.6, SKIN },
	{ "footL", 0.55, 0.4, 1.25, SKIN }, { "footR", 0.55, 0.4, 1.25, SKIN },
	{ "weed1", 0.3, 2.6, 0.12, WEED }, { "weed2", 0.26, 2, 0.12, WEED }, { "weed3", 0.24, 1.6, 0.12, WEED },
	{ "eyeL", 0.17, 0.17, 0.17, nil }, { "eyeR", 0.17, 0.17, 0.17, nil },
}

local function build(kind)
	local scale = Config.Creatures[kind].scale
	local model = Instance.new("Model")
	model.Name = Config.Creatures[kind].name
	local parts = {}
	for _, info in BODY do
		local item = Instance.new("Part")
		item.Name = info[1]
		item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
		item.Size = Vector3.new(info[2], info[3], info[4]) * scale
		if info[5] then
			item.Color = info[5]
			item.Material = Enum.Material.SmoothPlastic
			item.Reflectance = 0.06 -- wet
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = item
		else
			item.Shape = Enum.PartType.Ball
			item.Material = Enum.Material.Neon
			item.Color = rgb(196, 226, 206)
			item.CastShadow = false
		end
		item.Parent = model
		parts[info[1]] = item
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = rgb(170, 214, 190), 7, 0.7
	glow.Parent = parts.head
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Size, steam.Transparency = NumberSequence.new(1.2, 4), NumberSequence.new(0.6, 1)
	steam.Lifetime, steam.Speed, steam.Rate = NumberRange.new(0.6, 1.2), NumberRange.new(3, 7), 22
	steam.Acceleration, steam.LightInfluence, steam.Enabled = Vector3.new(0, 7, 0), 0.7, false
	steam.Parent = parts.chest
	model.Parent = folder
	return { model = model, parts = parts, steam = steam, scale = scale }
end

local function limb(joint, angle, length, spread)
	local bent = joint * CFrame.Angles(angle, 0, spread or 0)
	return bent * CFrame.new(0, -length / 2, 0), bent * CFrame.new(0, -length, 0)
end

-- Works out where every body part goes. `stride` grows with distance walked.
function Creatures.pose(kind, foot, stride, hitting, time, id, scale)
	local s = scale
	local crawling = kind == 2
	local swing = math.sin(stride)
	local sway = math.sin(time * 1.3 + id)
	local pose = {}
	local hipHeight = (if crawling then 2.3 else 3.55 + 0.12 * math.abs(math.cos(stride))) * s
	local lean = if crawling then rad(-72) else rad(-24 + 3 * sway)
	local pelvis = foot * CFrame.new(0, hipHeight, 0) * CFrame.Angles(lean, 0, rad(4) * swing)
	pose.pelvis = pelvis
	pose.belly = pelvis * CFrame.new(0, 1 * s, 0)
	local chest = pelvis * CFrame.new(0, 2.1 * s, 0) * CFrame.Angles(rad(-12), rad(9) * swing, rad(3) * sway)
	pose.chest = chest
	local neck = chest * CFrame.new(0, 1 * s, -0.15 * s) * CFrame.Angles(rad(-16), 0, 0)
	pose.neck = neck
	-- The head stays level and tilts slowly, as if it listens
	local head = neck * CFrame.new(0, 0.75 * s, -0.25 * s) * CFrame.Angles(-lean + rad(18), rad(8) * sway, rad(12) * math.sin(time * 0.7 + id * 2))
	pose.head = head
	pose.jaw = head * CFrame.new(0, -0.62 * s, -0.22 * s) * CFrame.Angles(rad(if hitting then 26 else 8), 0, 0)
	pose.eyeL = head * CFrame.new(-0.24 * s, 0.1 * s, -0.56 * s)
	pose.eyeR = head * CFrame.new(0.24 * s, 0.1 * s, -0.56 * s)

	local reach = if crawling then rad(110) else rad(30)
	local strike = if hitting then rad(70) + rad(45) * math.sin(time * 9) else 0
	for side, name in { [-1] = "L", [1] = "R" } do
		local shoulder = chest * CFrame.new(side * 0.95 * s, 0.6 * s, 0)
		local arm, elbow = limb(shoulder, reach + strike + side * swing * rad(24), 1.9 * s, side * rad(9))
		local fore, wrist = limb(elbow, rad(if crawling then 38 else 26) + rad(6) * sway, 2 * s)
		pose["arm" .. name], pose["fore" .. name] = arm, fore
		pose["hand" .. name] = wrist * CFrame.new(0, -0.35 * s, 0)
		local hip = foot * CFrame.new(side * 0.45 * s, hipHeight, 0)
		local step = -side * swing
		local thigh, knee = limb(hip, rad(if crawling then 58 else 12) + step * rad(27), 1.75 * s)
		local bend = rad(if crawling then -92 else -18) - math.max(0, -step) * rad(34)
		local shin, ankle = limb(knee, bend, 1.75 * s)
		pose["thigh" .. name], pose["shin" .. name] = thigh, shin
		pose["foot" .. name] = CFrame.new(ankle.Position) * foot.Rotation * CFrame.new(0, 0, -0.35 * s)
	end
	pose.weed1 = chest * CFrame.new(0.7 * s, -0.3 * s, 0.5 * s) * CFrame.Angles(-lean + rad(6) * sway, 0, rad(8))
	pose.weed2 = chest * CFrame.new(-0.6 * s, -0.1 * s, -0.55 * s) * CFrame.Angles(-lean - rad(8) * sway, 0, rad(-6))
	pose.weed3 = head * CFrame.new(0.4 * s, -0.35 * s, 0.3 * s) * CFrame.Angles(rad(10) * sway, 0, rad(10))
	return pose
end

function Creatures.sync(list)
	local seen = {}
	for _, data in list do
		seen[data.id] = true
		local rig = rigs[data.id]
		if not rig then
			rig = build(data.kind)
			rig.kind, rig.id = data.kind, data.id
			rig.x, rig.z, rig.stride = data.x, data.z, 0
			rig.yaw = math.atan2(data.x, data.z) -- facing the island centre
			rigs[data.id] = rig
		end
		rig.tx, rig.tz, rig.hitting = data.x, data.z, data.hitting
		if rig.lit ~= data.lit then
			rig.lit = data.lit
			rig.steam.Enabled = data.lit
			local color = if data.lit then rgb(255, 214, 150) else rgb(196, 226, 206)
			rig.parts.eyeL.Color, rig.parts.eyeR.Color = color, color
		end
	end
	for id, rig in rigs do
		if not seen[id] then
			rig.model:Destroy()
			rigs[id] = nil
		end
	end
end

function Creatures.update(dt, time)
	local parts, frames = {}, {}
	for _, rig in rigs do
		local ease = 1 - math.exp(-9 * dt)
		local dx, dz = (rig.tx - rig.x) * ease, (rig.tz - rig.z) * ease
		rig.x += dx
		rig.z += dz
		local moved = math.sqrt(dx * dx + dz * dz)
		rig.stride += moved / rig.scale * (if rig.kind == 2 then 1.1 else 0.75)
		if moved > 0.02 then
			local gap = (math.atan2(-dx, -dz) - rig.yaw + math.pi) % (2 * math.pi) - math.pi
			rig.yaw += gap * (1 - math.exp(-6 * dt))
		end
		local foot = CFrame.new(rig.x, math.max(-7, Island.height(rig.x, rig.z)), rig.z) * CFrame.Angles(0, rig.yaw, 0)
		for name, frame in Creatures.pose(rig.kind, foot, rig.stride, rig.hitting, time, rig.id, rig.scale) do
			table.insert(parts, rig.parts[name])
			table.insert(frames, frame)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Distance to the closest creature, for the warning edge of the screen
function Creatures.nearest(position)
	local best = math.huge
	for _, rig in rigs do
		best = math.min(best, math.sqrt((rig.x - position.X) ^ 2 + (rig.z - position.Z) ^ 2))
	end
	return best
end

return Creatures
