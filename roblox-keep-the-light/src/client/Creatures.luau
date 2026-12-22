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

-- Colours that differ from the usual drowned skin and cloth
local LOOKS = {
	[4] = { skin = rgb(150, 168, 166), cloth = rgb(122, 138, 140), weed = rgb(26, 34, 32), eye = rgb(150, 220, 255) },
	[5] = { skin = rgb(12, 13, 15), cloth = rgb(8, 9, 11), weed = rgb(10, 12, 12), eye = rgb(255, 90, 70) },
	[6] = { skin = rgb(40, 50, 48), cloth = rgb(26, 32, 33), weed = rgb(30, 46, 34), eye = rgb(255, 176, 70) },
	[7] = { skin = rgb(196, 152, 126), cloth = rgb(196, 156, 40), weed = rgb(150, 116, 30), eye = rgb(40, 34, 30) },
}
-- Extra pieces: name, part it hangs on, size, position on that part, tilt in degrees, colour, is a ball
local WOOD, IRON = rgb(52, 42, 34), rgb(62, 50, 44)
local EXTRAS = {
	[3] = { -- the bosun's cap and whistle
		{ "cap", "head", { 1.25, 0.4, 1.35 }, { 0, 0.62, 0 }, 0, rgb(20, 24, 32), true },
		{ "brim", "head", { 1, 0.1, 0.6 }, { 0, 0.5, -0.75 }, -10, rgb(12, 14, 18), false },
		{ "whistle", "chest", { 0.16, 0.5, 0.16 }, { 0.1, 0.1, -0.68 }, 0, rgb(170, 150, 84), false },
	},
	[4] = { -- long wet hair
		{ "hairBack", "head", { 1.2, 2.6, 0.5 }, { 0, -0.8, 0.5 }, 0, rgb(26, 34, 32), true },
		{ "hairL", "head", { 0.35, 2.4, 0.5 }, { -0.55, -0.8, -0.1 }, 0, rgb(26, 34, 32), true },
		{ "hairR", "head", { 0.35, 2.4, 0.5 }, { 0.55, -0.8, -0.1 }, 0, rgb(26, 34, 32), true },
	},
	[6] = { -- it carries the masts and plates of the ships it sank
		{ "mast1", "chest", { 0.2, 4.4, 0.2 }, { 0.5, 1.2, 0.9 }, 42, WOOD, false },
		{ "mast2", "chest", { 0.16, 3.4, 0.16 }, { -0.6, 0.8, 0.9 }, 58, WOOD, false },
		{ "mast3", "belly", { 0.14, 2.6, 0.14 }, { 0.1, 0.4, 0.7 }, 70, WOOD, false },
		{ "yard", "chest", { 1.7, 0.1, 0.1 }, { 0.5, 2, 1.7 }, 42, WOOD, false },
		{ "plate", "chest", { 1.3, 1, 0.12 }, { 0.2, 0.1, -0.62 }, -6, IRON, false },
		{ "crown1", "head", { 0.14, 1.1, 0.14 }, { -0.35, 0.95, 0 }, 12, IRON, false },
		{ "crown2", "head", { 0.14, 1.4, 0.14 }, { 0, 1.05, 0.05 }, 4, IRON, false },
		{ "crown3", "head", { 0.14, 1, 0.14 }, { 0.36, 0.92, 0 }, 14, IRON, false },
	},
	[7] = { -- yellow rain hat
		{ "hat", "head", { 1.3, 0.8, 1.4 }, { 0, 0.5, 0.05 }, 0, rgb(206, 166, 44), true },
		{ "hatBrim", "head", { 1.8, 0.12, 2 }, { 0, 0.3, 0 }, 6, rgb(206, 166, 44), true },
	},
}

local function build(kind)
	local look = LOOKS[kind] or {}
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
			item.Color = if info[5] == SKIN then look.skin or SKIN elseif info[5] == CLOTH then look.cloth or CLOTH else look.weed or WEED
			item.Material = Enum.Material.SmoothPlastic
			item.Reflectance = 0.06 -- wet
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = item
		else
			item.Shape = Enum.PartType.Ball
			item.Material = Enum.Material.Neon
			item.Color = look.eye or rgb(196, 226, 206)
			item.CastShadow = false
		end
		item.Parent = model
		parts[info[1]] = item
	end
	for _, extra in EXTRAS[kind] or {} do
		local item = Instance.new("Part")
		item.Name = extra[1]
		item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
		item.Size = Vector3.new(extra[3][1], extra[3][2], extra[3][3]) * scale
		item.Color = extra[6]
		item.Material = if kind == 6 then Enum.Material.CorrodedMetal else Enum.Material.SmoothPlastic
		if extra[7] then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = item
		end
		item.Parent = model
		parts[extra[1]] = item
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = rgb(170, 214, 190), 7, 0.7
	if kind == 6 then
		glow.Color, glow.Range, glow.Brightness = rgb(255, 170, 80), 50, 3
	end
	glow.Enabled = kind ~= 7
	glow.Parent = parts.head
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Size, steam.Transparency = NumberSequence.new(1.2, 4), NumberSequence.new(0.6, 1)
	steam.Lifetime, steam.Speed, steam.Rate = NumberRange.new(0.6, 1.2), NumberRange.new(3, 7), 22
	steam.Acceleration, steam.LightInfluence, steam.Enabled = Vector3.new(0, 7, 0), 0.7, false
	steam.Parent = parts.chest
	model.Parent = folder
	return { model = model, parts = parts, steam = steam, scale = scale, eye = look.eye or rgb(196, 226, 206) }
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
	local lean = if crawling then rad(-72) elseif kind == 7 then rad(-6) else rad(-24 + 3 * sway)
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
	local strike = if kind == 4 and hitting then rad(118) + rad(8) * sway elseif hitting then rad(70) + rad(45) * math.sin(time * 9) else 0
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
	for _, extra in EXTRAS[kind] or {} do
		local at = extra[4]
		pose[extra[1]] = pose[extra[2]] * CFrame.new(at[1] * s, at[2] * s, at[3] * s) * CFrame.Angles(rad(extra[5]), 0, 0)
	end
	return pose
end

-- Shades are only eyes until light finds them
local function show(rig, visible)
	for name, item in rig.parts do
		if name ~= "eyeL" and name ~= "eyeR" then
			item.Transparency = if visible then 0 else 1
		end
	end
	rig.glow.Enabled = visible and rig.kind ~= 7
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
			rig.glow = rig.parts.head:FindFirstChildOfClass("PointLight")
			rigs[data.id] = rig
			if data.kind == 5 then
				show(rig, false)
			end
		end
		rig.tx, rig.tz, rig.hitting, rig.hp = data.x, data.z, data.hitting, data.hp
		if rig.lit ~= data.lit then
			rig.lit = data.lit
			rig.steam.Enabled = data.lit
			if rig.kind == 5 then
				show(rig, data.lit)
			end
			local color = if data.lit then rgb(255, 214, 150) else rig.eye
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

-- The client replaces this to shake the camera under the giant's steps
function Creatures.onStomp() end

-- Health of the giant, from 0 to 1, or nil when there is none
function Creatures.giant()
	for _, rig in rigs do
		if rig.kind == 6 then
			return rig.hp
		end
	end
	return nil
end

function Creatures.update(dt, time)
	local parts, frames = {}, {}
	for _, rig in rigs do
		local ease = 1 - math.exp(-9 * dt)
		local dx, dz = (rig.tx - rig.x) * ease, (rig.tz - rig.z) * ease
		rig.x += dx
		rig.z += dz
		local moved = math.sqrt(dx * dx + dz * dz)
		local before = rig.stride
		rig.stride += moved / rig.scale * (if rig.kind == 2 then 1.1 else 0.75)
		if moved > 0.02 then
			local gap = (math.atan2(-dx, -dz) - rig.yaw + math.pi) % (2 * math.pi) - math.pi
			rig.yaw += gap * (1 - math.exp(-6 * dt))
		end
		if rig.kind == 6 and rig.stride // math.pi > before // math.pi then
			Creatures.onStomp(rig.x, rig.z)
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
		if rig.kind == 7 then
			continue
		end
		best = math.min(best, math.sqrt((rig.x - position.X) ^ 2 + (rig.z - position.Z) ^ 2))
	end
	return best
end

return Creatures
