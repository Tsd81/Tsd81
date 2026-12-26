-- The plan of the city as plain numbers. The builder, the police, the traffic and the small map all read it.
-- Streets are planned on straight paper (the "plan") and then bent: CityMap.bend gives the place in the world.
local CityMap = {}

CityMap.N = 6 -- blocks on each side
CityMap.Pitch = 260 -- from one road to the next
CityMap.Road = 52
CityMap.Block = CityMap.Pitch - CityMap.Road
CityMap.Walk = 12 -- sidewalk inside the block edge
CityMap.Ring = 92 -- width of the boulevard around the city
CityMap.Half = CityMap.N * CityMap.Pitch / 2 - CityMap.Road / 2 -- edge of the outer blocks
CityMap.Outer = CityMap.Half + CityMap.Ring -- edge of the boulevard

-- Blocks with a special use, by column and row from 1
CityMap.Special = {
	["3,4"] = "dealer",
	["4,4"] = "service",
	["2,2"] = "police",
	["5,4"] = "stunt",
	["3,3"] = "plaza",
	["5,2"] = "plaza",
}

-- Middle of a block on the plan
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

-- The bend -----------------------------------------------------------------------------------------
-- A few smooth waves that turn the straight net into curved streets and round off the square. Streets keep
-- their width and nearly right angles. The dealership block stays straight; the gate of the park stays at z = 0.
local Bend = { a2x = 0.04, a2z = 0.03, a3x = 0, a3z = -0.022, a5 = 0.011, round = 0.15, wave = 30, long = 185 }
CityMap.Bend = Bend

local function raw(x, z)
	local u, v = x / CityMap.Outer, z / CityMap.Outer
	local u2, v2 = u * u - v * v, 2 * u * v
	local u3, v3 = u2 * u - v2 * v, u2 * v + v2 * u
	local u5, v5 = u3 * u2 - v3 * v2, u3 * v2 + v3 * u2
	local p = u + Bend.a2x * u2 - Bend.a2z * v2 + Bend.a3x * u3 - Bend.a3z * v3 + Bend.a5 * u5
	local q = v + Bend.a2x * v2 + Bend.a2z * u2 + Bend.a3x * v3 + Bend.a3z * u3 + Bend.a5 * v5
	p, q = p * math.sqrt(1 - Bend.round * math.min(1.2, v * v)), q * math.sqrt(1 - Bend.round * math.min(1.2, u * u))
	return p * CityMap.Outer + Bend.wave * math.sin(z / Bend.long + 0.6), q * CityMap.Outer - Bend.wave * math.sin(x / Bend.long - 0.4)
end

local turnC, turnS, moveX, moveZ = 1, 0, 0, 0
do
	-- Turn and size everything so that the block of the dealership comes out straight and in true size
	local dx, dz = place("dealer")
	local ax, az = raw(dx - 1, dz)
	local bx, bz = raw(dx + 1, dz)
	local cx, cz = raw(dx, dz - 1)
	local ex, ez = raw(dx, dz + 1)
	local rx, rz = (bx - ax + ez - cz) / 4, (bz - az - (ex - cx)) / 4
	local size = rx * rx + rz * rz
	turnC, turnS = rx / size, rz / size
end

function CityMap.bend(x, z)
	local p, q = raw(x, z)
	return p * turnC + q * turnS + moveX, q * turnC - p * turnS + moveZ
end
do
	local x, z = CityMap.bend(CityMap.Outer, 0)
	moveX, moveZ = CityMap.Outer - x, -z
end

-- Where the bend takes the direction (dx, dz) at a point: returns the new direction (length 1) and the stretch
function CityMap.bendWay(x, z, dx, dz)
	local ax, az = CityMap.bend(x - dx, z - dz)
	local bx, bz = CityMap.bend(x + dx, z + dz)
	local wx, wz = bx - ax, bz - az
	local long = math.sqrt(wx * wx + wz * wz)
	return wx / long, wz / long, long / 2 / math.sqrt(dx * dx + dz * dz)
end

-- Something stiff at a point of the plan: world x, z, turn around the Y axis, and the smallest stretch
function CityMap.stiff(x, z)
	local wx, wz = CityMap.bend(x, z)
	local ax, az, long = CityMap.bendWay(x, z, 1, 0)
	local bx, bz, wide = CityMap.bendWay(x, z, 0, 1)
	return wx, wz, math.atan2(-(az - bx), ax + bz), math.min(long, wide)
end

-- A point beside the middle of a block with its own buildings (these stay stiff)
local function spot(kind, dx, dz)
	local x, z, turn = CityMap.stiff(place(kind))
	return { x = x + dx * math.cos(turn) + dz * math.sin(turn), z = z - dx * math.sin(turn) + dz * math.cos(turn), turn = turn }
end
-- Buildings of these blocks stand at the back (north); the open front looks south to the road
CityMap.Spawn = spot("dealer", 0, 72)
CityMap.Dealer = spot("dealer", 0, 20)
CityMap.Service = spot("service", 0, 40)
CityMap.Station = spot("police", 0, 78)
CityMap.Stunt = spot("stunt", 0, 0)

-- Offroad park, east of the boulevard
CityMap.East = CityMap.Outer
CityMap.Park = { x0 = CityMap.East + 24, x1 = CityMap.East + 744, z0 = -360, z1 = 360 }
CityMap.OffroadGate = { x = CityMap.Park.x0 + 30, z = 0 }

-- The edge of the city on the plan: a square with round corners, `out` beyond the boulevard. t from 0 to 1.
CityMap.Corner = 230
function CityMap.edge(t, out)
	local r = CityMap.Corner
	local side, arc = 2 * (CityMap.Outer - r), math.pi / 2 * r
	local way = (t % 1) * 4 * (side + arc)
	local leg = way // (side + arc)
	local rest = way - leg * (side + arc)
	local x, z
	if rest < side then
		x, z = rest - side / 2, -CityMap.Outer - out
	else
		local a = (rest - side) / r
		x, z = side / 2 + math.sin(a) * (r + out), -side / 2 - math.cos(a) * (r + out)
	end
	for _ = 1, leg do
		x, z = -z, x
	end
	return x, z
end
CityMap.EdgeLong = 4 * (2 * (CityMap.Outer - CityMap.Corner) + math.pi / 2 * CityMap.Corner)

-- The outline in the world, as a list of { x, z }
function CityMap.outline(out, count)
	local points = {}
	for k = 1, count do
		local x, z = CityMap.edge(k / count, out)
		points[k] = { CityMap.bend(x, z) }
	end
	return points
end

-- The outline of a block with cut corners
function CityMap.blockOutline(column, row)
	local cx, cz = CityMap.center(column, row)
	local b, c = CityMap.Block / 2, 8
	local points = {}
	for leg = 0, 3 do
		for k = 0, 6 do
			local x, z = -b + c + (2 * b - 2 * c) * k / 6, -b
			for _ = 1, leg do
				x, z = -z, x
			end
			table.insert(points, { CityMap.bend(cx + x, cz + z) })
		end
	end
	return points
end

-- Cuts a shape into flat rows: calls draw(x0, z0, x1, z1)
function CityMap.rows(points, step, draw)
	local low, high = math.huge, -math.huge
	for _, p in points do
		low, high = math.min(low, p[2]), math.max(high, p[2])
	end
	local count = math.max(1, math.round((high - low) / step))
	local tall = (high - low) / count
	for k = 1, count do
		local z = low + (k - 0.5) * tall
		local x0, x1 = math.huge, -math.huge
		for index, p in points do
			local q = points[index % #points + 1]
			if (p[2] <= z) ~= (q[2] <= z) then
				local x = p[1] + (q[1] - p[1]) * (z - p[2]) / (q[2] - p[2])
				x0, x1 = math.min(x0, x), math.max(x1, x)
			end
		end
		if x1 > x0 then
			draw(x0, z - tall / 2, x1, z + tall / 2)
		end
	end
end

-- Solid footprints: x0, z0, x1, z1 around the middle x, z in the world, turned by `turn` ------------------------------------------------------
local function noise(a, b)
	local value = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return value - math.floor(value)
end
CityMap.noise = noise

local solids = {}
-- (x, z) is a place on the plan; stiff blocks give their own middle, so the whole block turns as one
local function solid(x, z, w, d, item, bx, bz)
	local wx, wz, turn, size = CityMap.stiff(bx or x, bz or z)
	if bx then
		local dx, dz = x - bx, z - bz
		wx, wz = wx + dx * math.cos(turn) + dz * math.sin(turn), wz - dx * math.sin(turn) + dz * math.cos(turn)
		size = 1
	end
	size = math.min(1, size)
	w, d = w * size, d * size
	item.x, item.z, item.turn, item.cos, item.sin = wx, wz, turn, math.cos(turn), math.sin(turn)
	item.x0, item.x1, item.z0, item.z1 = wx - w / 2, wx + w / 2, wz - d / 2, wz + d / 2
	item.reach = math.sqrt(w * w + d * d) / 2
	table.insert(solids, item)
end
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
					solid(x, z, lot - 2 * gapX, depth - 2 * gapZ, { height = math.floor(height / 12) * 12, seed = seed, kind = "tower", block = column .. "_" .. row })
				end
			end
		elseif use == "dealer" then
			solid(cx, cz - 37, 168, 102, { height = 30, seed = 0.2, kind = "dealer", block = column .. "_" .. row }, cx, cz)
		elseif use == "service" then
			solid(cx, cz - 42, 140, 92, { height = 26, seed = 0.3, kind = "service", block = column .. "_" .. row }, cx, cz)
		elseif use == "police" then
			solid(cx, cz - 32, 148, 104, { height = 48, seed = 0.4, kind = "police", block = column .. "_" .. row }, cx, cz)
		end
	end
end
CityMap.Solids = solids

-- True when a point is in the building or closer to its walls than the margin
function CityMap.inside(s, x, z, margin)
	local dx, dz = x - s.x, z - s.z
	local far = s.reach + margin
	if dx > far or dx < -far or dz > far or dz < -far then
		return false
	end
	local px, pz = dx * s.cos - dz * s.sin, dx * s.sin + dz * s.cos
	return math.abs(px) < (s.x1 - s.x0) / 2 + margin and math.abs(pz) < (s.z1 - s.z0) / 2 + margin
end

-- True when a straight line between two points crosses a building
function CityMap.blocked(ax, az, bx, bz, margin)
	margin = margin or 0
	local dx, dz = bx - ax, bz - az
	local long = math.max(1e-6, dx * dx + dz * dz)
	for _, s in solids do
		-- Quick look first: how near does the line pass
		local ox, oz = s.x - ax, s.z - az
		local along = math.clamp((ox * dx + oz * dz) / long, 0, 1)
		local mx, mz = ox - dx * along, oz - dz * along
		local far = s.reach + margin * 1.5
		if mx * mx + mz * mz > far * far then
			continue
		end
		local low, high = 0, 1
		local hit = true
		for axis = 1, 2 do
			-- In the building's own directions
			local origin = if axis == 1 then -ox * s.cos + oz * s.sin else -ox * s.sin - oz * s.cos
			local delta = if axis == 1 then dx * s.cos - dz * s.sin else dx * s.sin + dz * s.cos
			local half = (if axis == 1 then s.x1 - s.x0 else s.z1 - s.z0) / 2 + margin
			if math.abs(delta) < 1e-6 then
				if origin <= -half or origin >= half then
					hit = false
					break
				end
			else
				local t1, t2 = (-half - origin) / delta, (half - origin) / delta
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
local crossings = {}
for i = 0, CityMap.N do
	crossings[i] = {}
	for j = 0, CityMap.N do
		local function at(index, other)
			local middle = CityMap.Half + CityMap.Ring / 2
			-- The boulevard turns in a curve, so its corners lie further in
			if (index == 0 or index == CityMap.N) and (other == 0 or other == CityMap.N) then
				middle = CityMap.Half + 22
			end
			return if index == 0 then -middle elseif index == CityMap.N then middle else (index - CityMap.N / 2) * CityMap.Pitch
		end
		crossings[i][j] = { CityMap.bend(at(i, j), at(j, i)) }
	end
end
function CityMap.crossing(i, j)
	local spot = crossings[i][j]
	return spot[1], spot[2]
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
-- The park is a round island with a wavy shore; the gate touches its west side.
-- Returns how far inside the shore a point is (negative in the water).
local function shore(angle)
	return 336 + 16 * math.sin(3 * angle - math.pi / 2) + 10 * math.sin(5 * angle - math.pi / 2)
end
function CityMap.parkEdge(x, z)
	local P = CityMap.Park
	local dx, dz = x - (P.x0 + P.x1) / 2, z - (P.z0 + P.z1) / 2
	return shore(math.atan2(dz, dx)) - math.sqrt(dx * dx + dz * dz)
end
function CityMap.parkOutline(count)
	local P, points = CityMap.Park, {}
	for k = 1, count do
		local a = k / count * 2 * math.pi
		points[k] = { (P.x0 + P.x1) / 2 + math.cos(a) * shore(a), (P.z0 + P.z1) / 2 + math.sin(a) * shore(a) }
	end
	return points
end

function CityMap.height(x, z)
	local P = CityMap.Park
	if x <= P.x0 then
		return 0
	elseif x >= P.x1 or z <= P.z0 or z >= P.z1 then
		return -16
	end
	local edge = CityMap.parkEdge(x, z)
	if edge <= 0 then
		-- The beach runs down into the water
		return math.max(-16, edge * 0.32)
	end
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
	return CityMap.parkEdge(x, z) > -20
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
	local wx, wz = CityMap.bend(cx + x, cz + z)
	local dx, dz = CityMap.bendWay(cx + x, cz + z, math.cos(turn), math.sin(turn))
	return wx, wz, math.atan2(dz, dx)
end

return CityMap
