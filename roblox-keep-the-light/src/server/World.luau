-- Builds the island: terrain, lighthouse, cottage, dock, wreck, dead trees and lanterns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Island = require(ReplicatedStorage.Shared.Island)
local Config = require(ReplicatedStorage.Shared.Config)

local World = {}
local rad = math.rad
local M = Enum.Material

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function part(parent, size, cframe, material, color, extra)
	local item = Instance.new("Part")
	item.Anchored = true
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Size = size
	item.CFrame = cframe
	item.Material = material
	item.Color = color
	for key, value in extra or {} do
		item[key] = value
	end
	item.Parent = parent
	return item
end

-- A cylinder standing between two points
local function rod(parent, from, to, thickness, material, color, extra)
	local along = to - from
	local length = along.Magnitude
	local up = if math.abs(along.Y) > length * 0.98 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local item = part(parent, Vector3.new(length, thickness, thickness), CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, rad(90), 0), material, color, extra)
	item.Shape = Enum.PartType.Cylinder
	return item
end

local function pillar(parent, position, height, thickness, material, color, extra)
	local item = part(parent, Vector3.new(height, thickness, thickness), CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, rad(90)), material, color, extra)
	item.Shape = Enum.PartType.Cylinder
	return item
end

local function model(name, parent)
	local item = Instance.new("Model")
	item.Name = name
	item.Parent = parent
	return item
end

local function prompt(parent, name, action, object, hold, distance)
	local item = Instance.new("ProximityPrompt")
	item.Name = name
	item.ActionText = action
	item.ObjectText = object
	item.HoldDuration = hold or 0
	item.MaxActivationDistance = distance or 10
	item.RequiresLineOfSight = false
	item.Parent = parent
	return item
end
World.prompt = prompt

local function light(parent, color, range, brightness, shadows)
	local item = Instance.new("PointLight")
	item.Color = color
	item.Range = range
	item.Brightness = brightness
	item.Shadows = shadows == true
	item.Parent = parent
	return item
end

local function ground(x, z, lift)
	return Vector3.new(x, Island.height(x, z) + (lift or 0), z)
end

-- Small repeatable random source, so the island is the same on every server
local function randomSource(seed)
	local value = seed
	return function(low, high)
		value = (value * 16807) % 2147483647
		return low + (high - low) * (value / 2147483647)
	end
end

-- Terrain ------------------------------------------------------------------
local function buildTerrain()
	local terrain = workspace.Terrain
	terrain:Clear()
	-- Open sea all around
	terrain:FillBlock(CFrame.new(0, -12, 0), Vector3.new(2048, 24, 2048), M.Water)

	local half, low, high = 212, -24, 44
	local columns, layers = half * 2 / 4, (high - low) / 4
	local names = { "Slate", "Basalt", "Rock", "Cobblestone", "Ground", "Sand", "Mud", "LeafyGrass", "Grass" }
	local materials = {}
	for _, name in names do
		materials[name] = M[name]
	end
	-- Slices keep each write small
	local slice = 26
	for startX = 0, columns - 1, slice do
		local width = math.min(slice, columns - startX)
		local solid, solidAmount, liquid = {}, {}, {}
		for ix = 1, width do
			solid[ix], solidAmount[ix], liquid[ix] = {}, {}, {}
			for iy = 1, layers do
				solid[ix][iy], solidAmount[ix][iy], liquid[ix][iy] = {}, {}, {}
			end
			local x = -half + (startX + ix - 0.5) * 4
			for iz = 1, columns do
				local z = -half + (iz - 0.5) * 4
				local height = Island.height(x, z)
				local top = materials[Island.material(x, z, height)]
				for iy = 1, layers do
					local bottom = low + (iy - 1) * 4
					local amount = math.clamp((height - bottom) / 4, 0, 1)
					solidAmount[ix][iy][iz] = amount
					solid[ix][iy][iz] = if amount == 0 then M.Air elseif height - bottom > 9 then M.Rock else top
					liquid[ix][iy][iz] = if bottom < 0 then 1 else 0
				end
			end
		end
		local region = Region3.new(
			Vector3.new(-half + startX * 4, low, -half),
			Vector3.new(-half + (startX + width) * 4, high, half)
		)
		terrain:WriteVoxelChannels(region, 4, { SolidMaterial = solid, SolidOccupancy = solidAmount, LiquidOccupancy = liquid })
	end

	-- Sea stacks: broken rock teeth beyond the cliffs
	local random = randomSource(77)
	for _ = 1, 16 do
		local angle = rad(random(165, 295))
		local x, z = Island.shore(angle, -3)
		local out = random(1.02, 1.3)
		local size = random(4, 10)
		for level = 0, 3 do
			terrain:FillBall(Vector3.new(x * out + random(-2, 2), -4 + level * size * 0.55, z * out + random(-2, 2)), size * (1 - level * 0.2), if level > 1 then M.Basalt else M.Rock)
		end
	end
	-- Boulders on the beach and slopes
	for _ = 1, 46 do
		local angle, share = rad(random(0, 360)), random(0.45, 0.98)
		local x, z = Island.shore(angle, 0.5)
		x *= share
		z *= share
		if Island.pathDistance(x, z) > 9 and not Island.blocked(x, z, 14) and Vector3.new(x - Island.Generator.x, 0, z - Island.Generator.z).Magnitude > 16 then
			terrain:FillBall(ground(x, z, random(-1.5, 0)), random(2.2, 4.8), if random(0, 1) > 0.5 then M.Rock else M.Slate)
		end
	end
end

-- Lighthouse -----------------------------------------------------------------
local function buildLighthouse(parent)
	local site = Island.Lighthouse
	local base = Vector3.new(site.x, site.h, site.z)
	local tower = model("Lighthouse", parent)
	local sides = 18

	-- A ring of flat stones leaning inwards: a smooth taper without any meshes
	local function ring(bottomY, topY, bottomRadius, topRadius, material, colorAt, thickness)
		local tall = topY - bottomY
		local lean = math.atan2(bottomRadius - topRadius, tall)
		local middle = (bottomRadius + topRadius) / 2
		local width = 2 * bottomRadius * math.tan(math.pi / sides) + 0.08
		for index = 1, sides do
			local turn = CFrame.Angles(0, (index - 0.5) / sides * math.pi * 2, 0)
			part(tower, Vector3.new(width, tall / math.cos(lean) + 0.05, thickness or 1.4), CFrame.new(base + Vector3.new(0, (bottomY + topY) / 2, 0)) * turn * CFrame.new(0, 0, middle) * CFrame.Angles(-lean, 0, 0), material, colorAt(index))
		end
	end

	local random = randomSource(5)
	local function worn(color)
		return function()
			local shade = random(0.86, 1.04)
			return Color3.new(math.min(1, color.R * shade), math.min(1, color.G * shade), math.min(1, color.B * shade))
		end
	end
	local white, red = rgb(205, 201, 190), rgb(122, 44, 38)
	pillar(tower, base + Vector3.new(0, -8, 0), 9.2, 27, M.Slate, rgb(92, 92, 90))
	ring(0, 6, 11, 10.6, M.Cobblestone, worn(rgb(108, 106, 100)), 1.8)
	local radiusAt = function(y)
		return 10.2 - 3.6 * (y / 56) ^ 0.85
	end
	local bands = 7
	for band = 1, bands do
		local from, to = 6 + (band - 1) * 50 / bands, 6 + band * 50 / bands
		ring(from, to, radiusAt(from), radiusAt(to), M.Plaster, worn(if band % 2 == 0 then red else white))
	end
	pillar(tower, base, 56, 12, M.Concrete, rgb(90, 88, 84))

	-- Door with a warm lamp above it
	local facing = CFrame.new(base) * CFrame.Angles(0, rad(62), 0)
	local door = part(tower, Vector3.new(4.4, 7.6, 0.8), facing * CFrame.new(0, 4, 11.4), M.WoodPlanks, rgb(58, 42, 30), { Name = "Door" })
	part(tower, Vector3.new(5.6, 1, 1.6), facing * CFrame.new(0, 8.2, 11.3), M.Slate, rgb(80, 80, 78))
	for side = -1, 1, 2 do
		part(tower, Vector3.new(0.8, 8, 1.6), facing * CFrame.new(side * 2.6, 4, 11.3), M.Slate, rgb(80, 80, 78))
	end
	part(tower, Vector3.new(6.5, 0.7, 3.4), facing * CFrame.new(0, 0.3, 13), M.Slate, rgb(98, 98, 94))
	local lamp = part(tower, Vector3.new(0.7, 1, 0.7), facing * CFrame.new(0, 9.6, 12.3), M.Neon, rgb(255, 184, 104), { CanCollide = false })
	light(lamp, rgb(255, 176, 96), 26, 1.6, true)
	prompt(door, "Climb", "Climb to the lamp", "Lighthouse", 0.6, 11)
	-- Narrow windows up the shaft
	for index = 1, 4 do
		local y = 14 + index * 9
		part(tower, Vector3.new(1.4, 3, 0.5), facing * CFrame.Angles(0, rad(index * 95), 0) * CFrame.new(0, y, radiusAt(y) + 0.65), M.Neon, rgb(196, 134, 70))
	end

	-- Gallery, rail and lamp room
	local gallery = Island.GalleryHeight - site.h
	pillar(tower, base + Vector3.new(0, gallery - 3, 0), 1.6, 17, M.Concrete, rgb(150, 146, 136))
	pillar(tower, base + Vector3.new(0, gallery - 1.4, 0), 1.4, 23, M.DiamondPlate, rgb(66, 66, 66))
	local function around(count, radius, y)
		local points = {}
		for index = 1, count do
			local angle = index / count * math.pi * 2
			points[index] = base + Vector3.new(math.sin(angle) * radius, y, math.cos(angle) * radius)
		end
		return points
	end
	local iron = rgb(44, 46, 48)
	for _, y in { 1.7, 3.4 } do
		local points = around(18, 11, gallery + y)
		for index, point in points do
			rod(tower, point, points[index % 18 + 1], 0.24, M.Metal, iron)
		end
	end
	for _, point in around(18, 11, gallery) do
		pillar(tower, point, 3.5, 0.28, M.Metal, iron)
	end
	-- Invisible wall, so nobody slips off in the dark
	for index = 1, 18 do
		part(tower, Vector3.new(4, 9, 0.4), CFrame.new(base + Vector3.new(0, gallery + 4, 0)) * CFrame.Angles(0, index / 18 * math.pi * 2, 0) * CFrame.new(0, 0, 11.2), M.Glass, iron, { Transparency = 1, CanQuery = false })
	end
	local corners = around(10, 5.4, gallery)
	for index, point in corners do
		pillar(tower, point, 14, 0.4, M.Metal, iron)
		local nextPoint = corners[index % 10 + 1]
		local middle = (point + nextPoint) / 2
		part(tower, Vector3.new((point - nextPoint).Magnitude, 10.6, 0.12), CFrame.lookAt(middle + Vector3.new(0, 8.4, 0), Vector3.new(base.X, middle.Y + 8.4, base.Z)), M.Glass, rgb(190, 214, 214), { Transparency = 0.82, CastShadow = false })
		part(tower, Vector3.new((point - nextPoint).Magnitude, 3, 0.5), CFrame.lookAt(middle + Vector3.new(0, 1.5, 0), Vector3.new(base.X, middle.Y + 1.5, base.Z)), M.Metal, rgb(96, 36, 32))
	end
	pillar(tower, base + Vector3.new(0, gallery + 13.8, 0), 0.8, 13.4, M.CorrodedMetal, rgb(74, 66, 60))
	local dome = part(tower, Vector3.new(11.6, 11.6, 11.6), CFrame.new(base + Vector3.new(0, gallery + 12.6, 0)), M.Metal, rgb(92, 38, 33), { CanCollide = false })
	dome.Shape = Enum.PartType.Ball
	pillar(tower, base + Vector3.new(0, gallery + 18, 0), 6, 0.3, M.Metal, iron)

	local lampPosition = Vector3.new(site.x, Island.LampHeight, site.z)
	pillar(tower, base + Vector3.new(0, gallery, 0), 5.4, 2.4, M.Metal, rgb(60, 62, 62), { Name = "Pedestal" })
	local bulb = part(tower, Vector3.new(3, 2.2, 2.2), CFrame.new(lampPosition) * CFrame.Angles(0, 0, rad(90)), M.Neon, rgb(255, 232, 190), { Name = "Lamp", CanCollide = false, CastShadow = false })
	bulb.Shape = Enum.PartType.Cylinder

	-- Control wheel on the gallery side of the lamp room
	local inward = facing * CFrame.new(0, gallery, 6.4)
	local console = part(tower, Vector3.new(2.4, 3, 1), inward * CFrame.new(0, 1.5, 0), M.CorrodedMetal, rgb(84, 74, 62), { Name = "Console" })
	prompt(console, "TakeLamp", "Aim the light", "Lamp wheel", 0, 9)
	local hatch = part(tower, Vector3.new(3.4, 0.3, 3.4), facing * CFrame.Angles(0, rad(70), 0) * CFrame.new(0, gallery + 0.2, 8.4), M.WoodPlanks, rgb(70, 54, 40), { Name = "Hatch" })
	prompt(hatch, "ClimbDown", "Climb down", "Hatch", 0.3, 7)
	return {
		tower = tower,
		up = (facing * CFrame.new(-4.5, gallery + 3, 8.6)).Position,
		down = (facing * CFrame.new(0, 3.4, 15.5)).Position,
	}
end

-- Generator that feeds the lamp ------------------------------------------------
local function buildGenerator(parent)
	local at = ground(Island.Generator.x, Island.Generator.z)
	local frame = CFrame.new(at) * CFrame.Angles(0, rad(40), 0)
	local item = model("Generator", parent)
	part(item, Vector3.new(11, 1, 8), frame * CFrame.new(0, 0.1, 0), M.Concrete, rgb(104, 102, 96))
	local tank = part(item, Vector3.new(7, 4, 4), frame * CFrame.new(-1, 3.2, -0.6), M.CorrodedMetal, rgb(112, 78, 56), { Name = "Tank" })
	tank.Shape = Enum.PartType.Cylinder
	for _, x in { -3.5, 1.5 } do
		part(item, Vector3.new(0.6, 1.6, 3.4), frame * CFrame.new(x, 1.2, -0.6), M.Metal, rgb(52, 54, 56))
	end
	local hopper = part(item, Vector3.new(2.6, 3.6, 2.6), frame * CFrame.new(3.6, 2.2, 0.2), M.Metal, rgb(62, 66, 66), { Name = "Hopper" })
	local fire = part(item, Vector3.new(1.5, 1, 0.3), frame * CFrame.new(3.6, 1.8, 1.45), M.Neon, rgb(255, 122, 40), { Name = "Fire", CanCollide = false })
	light(fire, rgb(255, 130, 54), 22, 1.8, true)
	rod(item, (frame * CFrame.new(3.6, 4, 0.2)).Position, (frame * CFrame.new(3.6, 9.4, 0.2)).Position, 0.8, M.CorrodedMetal, rgb(70, 60, 52))
	local top = part(item, Vector3.new(0.9, 0.3, 0.9), frame * CFrame.new(3.6, 9.5, 0.2), M.Metal, rgb(40, 40, 40), { Name = "Chimney" })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(rgb(64, 62, 60))
	smoke.LightInfluence = 1
	smoke.Size = NumberSequence.new(1.2, 6)
	smoke.Transparency = NumberSequence.new(0.55, 1)
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 9
	smoke.Speed = NumberRange.new(4, 6)
	smoke.WindAffectsDrag = true
	smoke.Drag = 0.6
	smoke.Parent = top
	prompt(hopper, "Load", "Load fuel", "Generator", 0.4, 12)
	-- A second key, so patching a leak never mixes with loading fuel
	local patch = prompt(hopper, "Patch", "Patch the leak", "Generator", Config.PatchTime, 12)
	patch.KeyboardKeyCode = Enum.KeyCode.R
	patch.GamepadKeyCode = Enum.KeyCode.ButtonY
	patch.UIOffset = Vector2.new(0, -80)
	patch.Enabled = false
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Leak"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Size = NumberSequence.new(1, 5)
	steam.Transparency = NumberSequence.new(0.4, 1)
	steam.Lifetime = NumberRange.new(0.6, 1.2)
	steam.Speed = NumberRange.new(10, 16)
	steam.SpreadAngle = Vector2.new(25, 25)
	steam.Rate = 40
	steam.Enabled = false
	steam.Parent = tank
	-- Cable to the tower
	local from = (frame * CFrame.new(-4.4, 3.4, -0.6)).Position
	local to = Vector3.new(Island.Lighthouse.x + 8, Island.Lighthouse.h + 9, Island.Lighthouse.z + 5)
	local last = from
	for step = 1, 7 do
		local t = step / 7
		local point = from:Lerp(to, t) - Vector3.new(0, 7 * t * (1 - t), 0)
		rod(item, last, point, 0.22, M.Rubber, rgb(24, 24, 24), { CanCollide = false })
		last = point
	end
	return { hopper = hopper }
end

-- Keeper's cottage -------------------------------------------------------------
local function buildCottage(parent)
	local site = Island.Cottage
	local frame = CFrame.new(site.x, site.h, site.z)
	local house = model("Cottage", parent)
	local random = randomSource(19)
	local w, d, h = 24, 18, 9
	part(house, Vector3.new(w + 2, 3, d + 2), frame * CFrame.new(0, -1.2, 0), M.Cobblestone, rgb(96, 94, 90))
	part(house, Vector3.new(w, 0.3, d), frame * CFrame.new(0, 0.4, 0), M.WoodPlanks, rgb(88, 66, 46))

	-- Clapboard walls: every board is separate and slightly different
	local function wall(from, to, y0, y1)
		local along = to - from
		local length = along.Magnitude
		local rows = math.floor((y1 - y0) / 1 + 0.5)
		for row = 1, rows do
			local shade = random(0.8, 1.05)
			local middle = (from + to) / 2 + Vector3.new(0, y0 + row - 0.5, 0)
			part(house, Vector3.new(length, 1.08, 0.5), frame * CFrame.lookAt(middle, middle + Vector3.new(-along.Z, 0, along.X)) * CFrame.Angles(rad(3), 0, 0), M.WoodPlanks, Color3.new(0.46 * shade, 0.45 * shade, 0.42 * shade))
		end
	end
	local x, z = w / 2, d / 2
	local function corner(cx, cz)
		return Vector3.new(cx, 0, cz)
	end
	wall(corner(-x, -z), corner(x, -z), 0, h)
	-- South wall: door in the middle, a window on each side
	wall(corner(-x, z), corner(-8.5, z), 0, h)
	wall(corner(-8.5, z), corner(-4.5, z), 0, 3)
	wall(corner(-8.5, z), corner(-4.5, z), 7, h)
	wall(corner(-4.5, z), corner(-2.4, z), 0, h)
	wall(corner(-2.4, z), corner(2.4, z), 8, h)
	wall(corner(2.4, z), corner(4.5, z), 0, h)
	wall(corner(4.5, z), corner(8.5, z), 0, 3)
	wall(corner(4.5, z), corner(8.5, z), 7, h)
	wall(corner(8.5, z), corner(x, z), 0, h)
	for side = -1, 1, 2 do
		wall(corner(side * x, -z), corner(side * x, z), 0, h)
		-- Gable: boards getting shorter towards the ridge
		for row = 0, 6 do
			local reach = z * (1 - row / 7)
			wall(corner(side * x, -reach), corner(side * x, reach), h + row, h + row + 1)
		end
		part(house, Vector3.new(4, 4, 0.15), frame * CFrame.new(side * 6.5, 5, z), M.Glass, rgb(255, 196, 120), { Transparency = 0.45 })
		part(house, Vector3.new(4.4, 0.4, 0.8), frame * CFrame.new(side * 6.5, 3, z + 0.2), M.Wood, rgb(60, 48, 38))
		part(house, Vector3.new(0.25, 4, 0.4), frame * CFrame.new(side * 6.5, 5, z), M.Wood, rgb(60, 48, 38))
		part(house, Vector3.new(4, 0.25, 0.4), frame * CFrame.new(side * 6.5, 5, z), M.Wood, rgb(60, 48, 38))
		for end_ = -1, 1, 2 do
			part(house, Vector3.new(0.8, h, 0.8), frame * CFrame.new(side * x, h / 2, end_ * z), M.Wood, rgb(66, 56, 46))
		end
	end
	-- Slate roof in overlapping courses
	local pitch = math.atan2(7.4, z + 1.4)
	local slopeLength = (z + 1.4) / math.cos(pitch)
	for side = -1, 1, 2 do
		for course = 1, 8 do
			local t = (course - 0.5) / 8
			local shade = random(0.75, 1.1)
			part(house, Vector3.new(w + 3, 0.4, slopeLength / 8 + 0.5), frame * CFrame.new(0, h + 7.5 - 7.4 * t, side * (z + 1.4) * t) * CFrame.Angles(side * (pitch - rad(3)), 0, 0), M.Slate, Color3.new(0.24 * shade, 0.25 * shade, 0.27 * shade))
		end
	end
	part(house, Vector3.new(w + 3.2, 0.6, 1), frame * CFrame.new(0, h + 7.7, 0), M.Slate, rgb(48, 50, 54))
	part(house, Vector3.new(3, 14, 3), frame * CFrame.new(-7, h + 4, -4), M.Brick, rgb(104, 66, 54))
	-- Inside: stove, table, bed, workbench, locker
	local stove = part(house, Vector3.new(2.6, 3.4, 2.6), frame * CFrame.new(-7, 2.2, -5.5), M.CorrodedMetal, rgb(46, 44, 44))
	local ember = part(house, Vector3.new(1.4, 0.9, 0.2), frame * CFrame.new(-7, 2, -4.15), M.Neon, rgb(255, 120, 44), { CanCollide = false })
	light(ember, rgb(255, 146, 72), 24, 1.7, true)
	light(stove, rgb(255, 170, 100), 30, 0.6)
	local bench = part(house, Vector3.new(7, 0.5, 2.8), frame * CFrame.new(5, 3.4, -7), M.WoodPlanks, rgb(92, 68, 46), { Name = "Workbench" })
	for _, leg in { -3, 3 } do
		part(house, Vector3.new(0.5, 3, 2.4), frame * CFrame.new(5 + leg, 1.8, -7), M.Wood, rgb(74, 56, 40))
	end
	part(house, Vector3.new(1.6, 0.5, 0.5), frame * CFrame.new(4, 3.9, -7) * CFrame.Angles(0, rad(24), 0), M.Metal, rgb(120, 118, 112))
	prompt(bench, "Bench", "Open workbench", "Upgrades and flares", 0, 9)
	local locker = part(house, Vector3.new(3, 7, 2), frame * CFrame.new(-10, 4, 3) * CFrame.Angles(0, rad(90), 0), M.Metal, rgb(66, 82, 78), { Name = "Locker" })
	prompt(locker, "Locker", "Open locker", "Roles and Shells", 0, 8)
	part(house, Vector3.new(4, 0.4, 7), frame * CFrame.new(9, 2, 2.5), M.Fabric, rgb(92, 84, 74))
	part(house, Vector3.new(4, 1.4, 7), frame * CFrame.new(9, 1.2, 2.5), M.Wood, rgb(70, 54, 40))
	-- Porch lantern
	local lantern = part(house, Vector3.new(0.7, 1, 0.7), frame * CFrame.new(3.4, 7, z + 0.9), M.Neon, rgb(255, 190, 110), { CanCollide = false })
	light(lantern, rgb(255, 180, 100), 28, 1.5, true)
	for step = 1, 3 do
		part(house, Vector3.new(6, 0.8, 1.6), frame * CFrame.new(0, 0.5 - step * 0.55, z + 0.4 + step * 1.3), M.Slate, rgb(94, 94, 90))
	end
	return { bench = bench, locker = locker }
end

-- Dock, wreck, trees, lanterns and graves ------------------------------------------
local function buildDock(parent)
	local item = model("Dock", parent)
	local random = randomSource(31)
	local out = Vector3.new(math.cos(Island.DockAngle), 0, math.sin(Island.DockAngle))
	local side = Vector3.new(-out.Z, 0, out.X)
	local start = Vector3.new(Island.Dock.x, 3.2, Island.Dock.z) - out * 6
	for plank = 0, 30 do
		if plank ~= 17 and plank ~= 24 then -- two boards are missing
			local at = start + out * plank * 1.5 + Vector3.new(0, random(-0.08, 0.08), 0)
			local shade = random(0.75, 1.05)
			part(item, Vector3.new(1.35, 0.4, 7.4 + random(-0.4, 0.4)), CFrame.lookAt(at, at + side) * CFrame.Angles(0, rad(random(-2, 2)), rad(random(-1, 1))), M.WoodPlanks, Color3.new(0.37 * shade, 0.32 * shade, 0.27 * shade))
		end
	end
	for row = 1, 7 do
		for lane = -1, 1, 2 do
			local at = start + out * row * 6.4 + side * lane * 3.3
			rod(item, Vector3.new(at.X, -14, at.Z), Vector3.new(at.X + random(-0.4, 0.4), 4 + random(0, 2.4), at.Z), 0.9, M.Wood, rgb(62, 52, 42))
		end
	end
end

local function buildWreck(parent)
	local item = model("Wreck", parent)
	local random = randomSource(53)
	local frame = CFrame.new(Island.Wreck.x + 4, Island.height(Island.Wreck.x + 4, Island.Wreck.z) + 0.5, Island.Wreck.z) * CFrame.Angles(0, rad(38), 0) * CFrame.Angles(rad(5), 0, rad(24))
	rod(item, (frame * CFrame.new(0, 0, -24)).Position, (frame * CFrame.new(0, 0, 24)).Position, 1.6, M.Wood, rgb(48, 40, 34))
	for rib = -7, 7 do
		local z = rib * 3
		local beam = 7.5 * (1 - (math.abs(rib) / 8.5) ^ 2.2) + 1
		for side = -1, 1, 2 do
			local whole = random(0, 1) > 0.25
			local last = frame * Vector3.new(0, 0, z)
			local bends = if whole then 5 else 3
			for bend = 1, bends do
				local t = bend / 5
				local point = frame * Vector3.new(side * beam * math.sin(t * math.pi / 2), 11 * (1 - math.cos(t * math.pi / 2)) + t * 1.5, z)
				rod(item, last, point, 0.95 - t * 0.35, M.Wood, rgb(66, 55, 45))
				last = point
			end
		end
	end
	-- Planks still hanging on one side
	for row = 1, 5 do
		for span = -3, 1 do
			if random(0, 1) > 0.3 then
				local t = row / 5.4
				local shade = random(0.7, 1.1)
				local at = frame * CFrame.new(-(8.1 * math.sin(t * math.pi / 2)), 11 * (1 - math.cos(t * math.pi / 2)) + t, span * 5.4) * CFrame.Angles(0, 0, -t * math.pi / 2)
				part(item, Vector3.new(1.9, 0.35, 5.6), at, M.WoodPlanks, Color3.new(0.3 * shade, 0.25 * shade, 0.2 * shade))
			end
		end
	end
	rod(item, (frame * CFrame.new(-1, 1, 6)).Position, (frame * CFrame.new(-9, 27, 13)).Position, 1.3, M.Wood, rgb(70, 58, 46))
	rod(item, (frame * CFrame.new(-11, 19, 8)).Position, (frame * CFrame.new(-3, 19.6, 13.6)).Position, 0.6, M.Wood, rgb(70, 58, 46))
end

local function buildTrees(parent)
	local item = model("DeadTrees", parent)
	local random = randomSource(91)
	-- Wind-bent trunks: every branch leans to the south-east, away from the storm
	local function branch(from, direction, length, thickness, depth)
		local to = from + direction * length
		local shade = random(0.8, 1.1)
		rod(item, from, to, thickness, M.Wood, Color3.new(0.27 * shade, 0.24 * shade, 0.21 * shade), { CanCollide = depth == 0 })
		if depth >= 3 then
			return
		end
		for _ = 1, if depth == 0 then 3 else 2 do
			local turn = Vector3.new(random(-1, 1) + 0.28, random(0.05, 0.75), random(-1, 1) + 0.28)
			branch(to, (direction * 0.75 + turn * 0.8).Unit, length * random(0.55, 0.78), thickness * 0.6, depth + 1)
		end
	end
	local made = 0
	for _ = 1, 400 do
		if made >= 20 then
			break
		end
		local x, z = random(-130, 130), random(-130, 130)
		if Island.height(x, z) > 7 and Island.slope(x, z) < 0.5 and Island.pathDistance(x, z) > 9 and not Island.blocked(x, z, 9)
			and Vector3.new(x - Island.Generator.x, 0, z - Island.Generator.z).Magnitude > 22 then
			made += 1
			branch(ground(x, z, -0.6), Vector3.new(random(0, 0.3), 1, random(0, 0.3)).Unit, random(6, 9.5), random(1.1, 1.7), 0)
		end
	end
end

local function buildPathside(parent)
	local item = model("Pathside", parent)
	local random = randomSource(13)
	for _, path in Island.Paths do
		local from, to = Vector3.new(path[1], 0, path[2]), Vector3.new(path[3], 0, path[4])
		local along = to - from
		local steps = math.floor(along.Magnitude / 26)
		local side = Vector3.new(-along.Z, 0, along.X).Unit
		for step = 1, steps do
			local at = from + along * (step / (steps + 0.4)) + side * 5
			if not Island.blocked(at.X, at.Z, 2) then
				local foot = ground(at.X, at.Z, -0.8)
				rod(item, foot, foot + Vector3.new(random(-0.3, 0.3), 8, 0), 0.55, M.Wood, rgb(58, 48, 38))
				rod(item, foot + Vector3.new(0, 7.6, 0), foot + Vector3.new(0, 7.8, 0) - side * 1.8, 0.3, M.Metal, rgb(40, 40, 42))
				local glow = part(item, Vector3.new(0.7, 0.9, 0.7), CFrame.new(foot + Vector3.new(0, 6.9, 0) - side * 1.8), M.Neon, rgb(255, 180, 96), { Name = "Lantern", CanCollide = false })
				light(glow, rgb(255, 172, 90), 24, 1.3, step % 2 == 0)
			end
		end
	end
	-- Six graves for a crew of six
	for index = 1, 6 do
		local x, z = Island.Cottage.x + 22 + (index - 1) % 3 * 5, Island.Cottage.z - 20 - math.floor((index - 1) / 3) * 6
		part(item, Vector3.new(2.2, 3.4, 0.6), CFrame.new(ground(x, z, 1.1)) * CFrame.Angles(rad(random(-9, 9)), rad(random(-14, 14)), rad(random(-7, 7))), M.Slate, rgb(98, 100, 98))
	end
end

local PAGE_SPOTS = {
	function() return Vector3.new(Island.Cottage.x + 9, Island.Cottage.h + 2.5, Island.Cottage.z + 1) end,
	function() return ground(Island.Generator.x + 6, Island.Generator.z + 9, 0.6) end,
	function() return Vector3.new(Island.Dock.x, 3.7, Island.Dock.z) end,
	function() return ground(Island.Wreck.x - 9, Island.Wreck.z + 6, 0.5) end,
	function() return ground(Island.Cottage.x + 27, Island.Cottage.z - 18, 0.6) end,
	function() return ground(-88, 30, 0.6) end,
	function() return ground(30, -96, 0.6) end,
	function() return Vector3.new(Island.Lighthouse.x - 8.4, Island.GalleryHeight + 0.5, Island.Lighthouse.z) end,
}

local function buildPages(parent)
	local pages = {}
	for index in Config.Journal do
		local page = part(parent, Vector3.new(1.2, 0.08, 1.6), CFrame.new(PAGE_SPOTS[index]()) * CFrame.Angles(0, rad(index * 47), 0), M.SmoothPlastic, rgb(214, 202, 172), { Name = "Page" .. index, CanCollide = false })
		page:SetAttribute("Page", index)
		prompt(page, "Read", "Read", "Journal page", 0, 8)
		pages[index] = page
	end
	return pages
end

-- Loose items ------------------------------------------------------------------
function World.item(parent, item)
	local at = CFrame.new(ground(item.x, item.z, 0.6)) * CFrame.Angles(0, item.id * 1.7, 0)
	local holder = model("Item" .. item.id, parent)
	local main, label
	if item.kind == "wood" then
		main = rod(holder, at * Vector3.new(-2.6, -0.1, 0), at * Vector3.new(2.6, 0.25, 0), 0.95, M.Wood, rgb(126, 112, 96))
		rod(holder, at * Vector3.new(0.6, 0, 0), at * Vector3.new(1.7, 1.3, 0.8), 0.4, M.Wood, rgb(118, 104, 88), { CanCollide = false })
		rod(holder, at * Vector3.new(-2.6, -0.1, 0), at * Vector3.new(-3.3, 0.5, -0.6), 0.55, M.Wood, rgb(118, 104, 88), { CanCollide = false })
		label = "Driftwood"
	elseif item.kind == "oil" then
		main = rod(holder, at * Vector3.new(0, -0.6, 0), at * Vector3.new(0, 2.9, 0), 2.4, M.CorrodedMetal, rgb(116, 48, 40))
		for _, y in { 0.4, 1.8 } do
			rod(holder, at * Vector3.new(0, y, 0), at * Vector3.new(0, y + 0.22, 0), 2.6, M.Metal, rgb(72, 40, 36), { CanCollide = false })
		end
		label = "Lamp oil"
	else
		main = part(holder, Vector3.new(2.6, 0.3, 1.8), at * CFrame.Angles(rad(8), 0, rad(6)), M.CorrodedMetal, rgb(120, 92, 72))
		rod(holder, at * Vector3.new(-1, 0.2, -0.6), at * Vector3.new(1.4, 0.7, 0.7), 0.35, M.Metal, rgb(98, 96, 92), { CanCollide = false })
		label = "Scrap metal"
	end
	holder.PrimaryPart = main
	return holder, prompt(main, "Pick", "Pick up", label, 0.15, 9)
end

function World.build()
	local folder = Instance.new("Folder")
	folder.Name = "Island"
	buildTerrain()
	local lighthouse = buildLighthouse(folder)
	local generator = buildGenerator(folder)
	local cottage = buildCottage(folder)
	buildDock(folder)
	buildWreck(folder)
	buildTrees(folder)
	buildPathside(folder)
	local pages = buildPages(folder)
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = folder

	local door = Vector3.new(Island.Cottage.x, Island.Cottage.h, Island.Cottage.z + 17)
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Anchored = true
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	spawnPad.Size = Vector3.new(8, 1, 6)
	spawnPad.CFrame = CFrame.lookAt(ground(door.X, door.Z, 0.6), ground(Island.Generator.x, Island.Generator.z, 0.6) * Vector3.new(1, 0, 1) + Vector3.new(0, Island.height(door.X, door.Z) + 0.6, 0))
	spawnPad.Duration = 0
	spawnPad.Parent = folder

	-- Follows the castaway around; the figure itself is drawn on the players' devices
	local castaway = part(folder, Vector3.new(2, 5, 2), CFrame.new(0, -50, 0), M.SmoothPlastic, rgb(255, 255, 255), { Name = "Castaway", Transparency = 1, CanCollide = false })
	light(castaway, rgb(255, 196, 120), 16, 1.6).Enabled = false
	prompt(castaway, "Guide", "Take their hand", "Castaway", 0.5, 12).Enabled = false

	folder.Parent = workspace
	return { castaway = castaway, folder = folder, items = items, pages = pages, tower = lighthouse, hopper = generator.hopper, bench = cottage.bench, locker = cottage.locker, spawn = spawnPad }
end

return World
