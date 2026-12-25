-- The plan of the city as plain numbers. The builder, the police, the traffic and the small map all read it.
local CityMap = {}

CityMap.N = 6 -- blocks on each side
CityMap.Pitch = 260 -- from one road to the next
CityMap.Road = 52
CityMap.Block = CityMap.Pitch - CityMap.Road
CityMap.Walk = 12 -- sidewalk inside the block edge
CityMap.Ring = 92 -- width of the boulevard around the city
CityMap.Half = CityMap.N * CityMap.Pitch / 2 - CityMap.Road / 2 -- edge of the outer blocks
CityMap.Outer = CityMap.Half + CityMap.Ring -- edge of the boulevard

-- Offroad park, east of the boulevard
CityMap.Park = { x0 = CityMap.Outer + 24, x1 = CityMap.Outer + 744, z0 = -360, z1 = 360 }

-- Blocks with a special use, by column and row from 1
CityMap.Special = {
	["3,4"] = "dealer",
	["4,4"] = "service",
	["2,2"] = "police",
	["5,4"] = "stunt",
	["3,3"] = "plaza",
	["5,2"] = "plaza",
}

function CityMap.center(column, row)
	local middle = (CityMap.N + 1) / 2
	return (column - middle) * CityMap.Pitch, (row - middle) * CityMap.Pitch
end

function CityMap.use(column, row)
	return CityMap.Special[column .. "," .. row] or "tower"
end

local function place(kind)
	for key, use in CityMap.Special do
		if use == kind then
			local column, row = string.match(key, "(%d+),(%d+)")
			return CityMap.center(tonumber(column), tonumber(row))
		end
	end
	return 0, 0
end

local function spot(kind, dx, dz)
	local x, z = place(kind)
	return { x = x + dx, z = z + dz }
end
-- Buildings of these blocks stand at the back (north); the open front looks south to the road
CityMap.Spawn = spot("dealer", 0, 72)
CityMap.Dealer = spot("dealer", 0, 20)
CityMap.Service = spot("service", 0, 40)
CityMap.Station = spot("police", 0, 78)
CityMap.Stunt = spot("stunt", 0, 0)
CityMap.OffroadGate = { x = CityMap.Park.x0 + 30, z = 0 }

-- Solid footprints: x0, z0, x1, z1, height ------------------------------------------------------
local function noise(a, b)
	local value = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return value - math.floor(value)
end
CityMap.noise = noise

local solids = {}
for column = 1, CityMap.N do
	for row = 1, CityMap.N do
		local cx, cz = CityMap.center(column, row)
		local use = CityMap.use(column, row)
		if use == "tower" then
			-- Two or three lots on each side of the block
			local inner = CityMap.Block - 2 * CityMap.Walk
			local split = 2 + (if noise(column, row) > 0.6 then 1 else 0)
			local lot = inner / split
			for i = 1, split do
				for j = 1, 2 do
					local seed = noise(column * 7 + i, row * 13 + j)
					local depth = inner / 2
					local x = cx - inner / 2 + (i - 0.5) * lot
					local z = cz - inner / 2 + (j - 0.5) * depth
					local gapX, gapZ = 5 + seed * 5, 5 + seed * 6
					local near = 1 - math.min(1, math.sqrt(cx * cx + cz * cz) / 800)
					local height = 34 + seed * 60 + near * near * 210 * (0.4 + noise(i + row, j + column))
					table.insert(solids, { x0 = x - lot / 2 + gapX, x1 = x + lot / 2 - gapX, z0 = z - depth / 2 + gapZ, z1 = z + depth / 2 - gapZ, height = math.floor(height / 12) * 12, seed = seed, kind = "tower" })
				end
			end
		elseif use == "dealer" then
			table.insert(solids, { x0 = cx - 84, x1 = cx + 84, z0 = cz - 88, z1 = cz + 14, height = 30, seed = 0.2, kind = "dealer" })
		elseif use == "service" then
			table.insert(solids, { x0 = cx - 70, x1 = cx + 70, z0 = cz - 88, z1 = cz + 4, height = 26, seed = 0.3, kind = "service" })
		elseif use == "police" then
			table.insert(solids, { x0 = cx - 74, x1 = cx + 74, z0 = cz - 84, z1 = cz + 20, height = 48, seed = 0.4, kind = "police" })
		end
	end
end
CityMap.Solids = solids

-- True when a straight line between two points crosses a building
function CityMap.blocked(ax, az, bx, bz, margin)
	margin = margin or 0
	local dx, dz = bx - ax, bz - az
	for _, s in solids do
		local low, high = 0, 1
		local hit = true
		for axis = 1, 2 do
			local origin = if axis == 1 then ax else az
			local delta = if axis == 1 then dx else dz
			local a = (if axis == 1 then s.x0 else s.z0) - margin
			local b = (if axis == 1 then s.x1 else s.z1) + margin
			if math.abs(delta) < 1e-6 then
				if origin <= a or origin >= b then
					hit = false
					break
				end
			else
				local t1, t2 = (a - origin) / delta, (b - origin) / delta
				low, high = math.max(low, math.min(t1, t2)), math.min(high, math.max(t1, t2))
				if low >= high then
					hit = false
					break
				end
			end
		end
		if hit then
			return true
		end
	end
	return false
end

-- Streets as a net of crossings, 0..N in both directions -------------------------------------------
function CityMap.crossing(i, j)
	local function at(index)
		if index == 0 then
			return -CityMap.Half - CityMap.Ring / 2
		elseif index == CityMap.N then
			return CityMap.Half + CityMap.Ring / 2
		end
		return (index - CityMap.N / 2) * CityMap.Pitch
	end
	return at(i), at(j)
end

function CityMap.nearestCrossing(x, z)
	local best, bi, bj = math.huge, 0, 0
	for i = 0, CityMap.N do
		for j = 0, CityMap.N do
			local cx, cz = CityMap.crossing(i, j)
			local distance = (cx - x) ^ 2 + (cz - z) ^ 2
			if distance < best then
				best, bi, bj = distance, i, j
			end
		end
	end
	return bi, bj
end

-- The next point to drive to on the way from a to b
function CityMap.route(ax, az, bx, bz)
	if not CityMap.blocked(ax, az, bx, bz, 5) then
		return bx, bz
	end
	-- Best crossing we can see: shortest way over the net to the target
	local bestCost, x, z = math.huge, bx, bz
	for i = 0, CityMap.N do
		for j = 0, CityMap.N do
			local cx, cz = CityMap.crossing(i, j)
			local first = math.abs(cx - ax) + math.abs(cz - az)
			if first > 14 and first < CityMap.Pitch * 2.2 then
				local cost = first + math.abs(cx - bx) + math.abs(cz - bz)
				if CityMap.blocked(cx, cz, bx, bz, 5) then
					cost += 60
				end
				if cost < bestCost and not CityMap.blocked(ax, az, cx, cz, 5) then
					bestCost, x, z = cost, cx, cz
				end
			end
		end
	end
	return x, z
end

-- Height of the ground: flat city, hills in the park ---------------------------------------------------
function CityMap.height(x, z)
	local P = CityMap.Park
	if x <= P.x0 or x >= P.x1 or z <= P.z0 or z >= P.z1 then
		return 0
	end
	local edge = math.min(x - P.x0, P.x1 - x, z - P.z0, P.z1 - z)
	local fade = math.clamp(edge / 70, 0, 1)
	fade = fade * fade * (3 - 2 * fade)
	local u, v = x - P.x0, z
	local hills = 17 * math.sin(u * 0.0135) * math.cos(v * 0.0125) + 9 * math.sin(u * 0.031 + v * 0.02) + 4 * math.sin(v * 0.047)
	-- A dirt track of jumps through the middle
	local track = math.clamp(1 - math.abs(v) / 46, 0, 1)
	local jumps = math.max(0, math.sin(u * 0.05)) ^ 2 * 11
	hills = hills * (1 - track) + jumps * track
	return math.max(0, hills + 6 * (1 - track)) * fade
end

function CityMap.inPark(x, z)
	local P = CityMap.Park
	return x > P.x0 and x < P.x1 and z > P.z0 and z < P.z1
end

-- Traffic: every car circles one block in its own lane, so its place is a pure function of time ----------
function CityMap.trafficPlace(index, clock, speed)
	local total = CityMap.N * CityMap.N
	local block = (index * 11) % total
	local column, row = block % CityMap.N + 1, block // CityMap.N + 1
	local cx, cz = CityMap.center(column, row)
	local half = CityMap.Block / 2 + 13 -- middle of the lane next to the sidewalk
	local corner = 16
	local side = 2 * half - 2 * corner
	local arc = math.pi / 2 * corner
	local round = 4 * (side + arc)
	local way = (clock * speed + index * 137) % round
	-- Clockwise seen from above (x right, z down): right-hand traffic with only right turns
	local leg = way // (side + arc)
	local rest = way - leg * (side + arc)
	local x, z, turn
	if rest < side then
		x, z, turn = -half + corner + rest, -half, 0
	else
		local angle = (rest - side) / corner
		x, z, turn = half - corner + math.sin(angle) * corner, -half + corner - math.cos(angle) * corner, angle
	end
	for _ = 1, leg do
		x, z = -z, x
	end
	turn += leg * math.pi / 2
	-- heading: direction of travel is (cos turn, sin turn) in x, z
	return cx + x, cz + z, turn
end

return CityMap
