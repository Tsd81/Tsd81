-- The shape of the island as plain maths. Server and clients get the same answer,
-- so creatures can follow the ground without physics.
local Island = {}

Island.Seed = 41.7
Island.Lighthouse = { x = -62, z = -52, h = 25, r = 26 }
Island.Cottage = { x = 2, z = -14, h = 15, r = 21 }
Island.Door = { x = 2, z = 3 } -- in front of the cottage
Island.LampHeight = 25 + 66
Island.GalleryHeight = 25 + 58
Island.TowerRadius = 12
Island.Generator = { x = -44, z = -44 }

local function clamp(v, low, high)
	return math.max(low, math.min(high, v))
end
local function smooth(a, b, v)
	local t = clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
Island.smooth = smooth

local function noise(x, z, size)
	return math.noise(x / size + 0.37, z / size + 0.71, Island.Seed)
end

-- 1 on the north-west cliffs, 0 on the south-east beaches
function Island.cliff(x, z)
	local length = math.sqrt(x * x + z * z)
	if length < 1 then
		return 0.5
	end
	return smooth(-0.1, 0.6, (-x - z) / length / 1.414 + 0.25 * noise(x, z, 60))
end

function Island.coast(x, z)
	local length = math.max(1, math.sqrt(x * x + z * z))
	local ux, uz = x / length, z / length
	return 142 + 34 * math.noise(ux * 1.6 + 5, uz * 1.6 + 5, Island.Seed) + 12 * math.noise(ux * 5, uz * 5, Island.Seed)
end

local function rawHeight(x, z)
	local distance = math.sqrt(x * x + z * z)
	local t = 1 - distance / Island.coast(x, z)
	if t < 0 then
		return math.max(-22, t * 75)
	end
	local cliff = Island.cliff(x, z)
	local beach = 17 * smooth(-0.02, 0.75, t) + 5 * t
	local wall = 19 * smooth(0, 0.1, t) + 8 * t
	local height = beach + (wall - beach) * cliff
	local rough = 4 * noise(x, z, 46) + 1.6 * noise(x, z, 17) + 1.2 * cliff * noise(x, z, 8)
	return height + rough * smooth(0.04, 0.3, t)
end

function Island.height(x, z)
	local height = rawHeight(x, z)
	for _, pad in { Island.Lighthouse, Island.Cottage } do
		local dx, dz = x - pad.x, z - pad.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < pad.r * 1.7 then
			height += (pad.h - height) * (1 - smooth(pad.r * 0.8, pad.r * 1.7, distance))
		end
	end
	return height
end

-- The point on the shore in a direction, where the ground reaches the given height
function Island.shore(angle, height)
	local ux, uz = math.cos(angle), math.sin(angle)
	for distance = 215, 20, -1 do
		if Island.height(ux * distance, uz * distance) >= height then
			return ux * distance, uz * distance
		end
	end
	return ux * 20, uz * 20
end

Island.DockAngle = math.rad(62)
Island.WreckAngle = math.rad(8)
do
	local x, z = Island.shore(Island.DockAngle, 2.5)
	Island.Dock = { x = x, z = z }
	x, z = Island.shore(Island.WreckAngle, 1.5)
	Island.Wreck = { x = x, z = z }
end

local L, C, D, W, G = Island.Lighthouse, Island.Cottage, Island.Dock, Island.Wreck, Island.Generator
Island.Paths = {
	{ G.x, G.z, C.x - 14, C.z - 4 },
	{ C.x + 12, C.z + 13, D.x, D.z },
	{ C.x + 14, C.z + 2, W.x - 12, W.z },
	{ G.x, G.z, L.x + 12, L.z + 8 },
}

function Island.pathDistance(x, z)
	local best = math.huge
	for _, path in Island.Paths do
		local ax, az, bx, bz = path[1], path[2], path[3], path[4]
		local dx, dz = bx - ax, bz - az
		local t = clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = x - ax - dx * t, z - az - dz * t
		best = math.min(best, math.sqrt(px * px + pz * pz))
	end
	return best + 1.6 * noise(x, z, 9)
end

function Island.slope(x, z)
	local dx = Island.height(x + 2, z) - Island.height(x - 2, z)
	local dz = Island.height(x, z + 2) - Island.height(x, z - 2)
	return math.sqrt(dx * dx + dz * dz) / 4
end

-- Name of the terrain material for a column
function Island.material(x, z, height)
	local slope = Island.slope(x, z)
	local patch = noise(x, z, 13)
	if height < -9 then
		return "Slate"
	elseif slope > 1.05 then
		return if patch > 0.12 then "Basalt" else "Rock"
	elseif height > 3.5 and Island.pathDistance(x, z) < 3.2 then
		return if patch > 0.25 then "Cobblestone" else "Ground"
	elseif height < 3.4 + patch * 2.5 then
		return if Island.cliff(x, z) > 0.55 then "Rock" else "Sand"
	elseif slope > 0.72 or patch > 0.42 then
		return "Rock"
	elseif patch < -0.38 then
		return "Mud"
	end
	return if patch > 0.05 then "LeafyGrass" else "Grass"
end

-- Is there a building in the way?
function Island.blocked(x, z, margin)
	local dx, dz = x - L.x, z - L.z
	if dx * dx + dz * dz < (Island.TowerRadius + margin) ^ 2 then
		return true
	end
	return math.abs(x - C.x) < 14 + margin and math.abs(z - C.z) < 11 + margin
end

return Island
