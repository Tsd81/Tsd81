-- Every vehicle drawn from simple shapes. This file only makes a list of pieces (pure numbers);
-- Bikes.luau turns the list into real parts. Forward is -Z, the ground is Y = 0.
local Shapes = {}

local V = Vector3.new

-- Side view helper: f = forward, y = up, x = right
local function P(f, y, x)
	return V(x or 0, y, -f)
end

local function pen(list)
	local self = { group = "body" }
	local function add(shape, size, frame, zone, material)
		table.insert(list, { shape = shape, size = size, cframe = frame, zone = zone, material = material, group = self.group })
	end
	self.add = add
	-- Round bar between two points
	function self.tube(a, b, width, zone, material)
		local way = b - a
		local right = way.Unit
		local up = if math.abs(right.Y) > 0.95 then V(0, 0, 1) else V(0, 1, 0)
		local back = right:Cross(up).Unit
		add("Cylinder", V(way.Magnitude, width, width), CFrame.fromMatrix((a + b) / 2, right, back:Cross(right), back), zone, material)
	end
	-- Flat bar between two points; w = across the bike, h = thickness
	function self.bar(a, b, w, h, zone, material)
		local way = b - a
		local look = way.Unit
		local right = V(1, 0, 0)
		if math.abs(look.X) > 0.9 then
			right = V(0, 0, 1)
		end
		right = (right - look * right:Dot(look)).Unit
		add("Block", V(w, h, way.Magnitude), CFrame.fromMatrix((a + b) / 2, right, right:Cross(look), -look), zone, material)
	end
	function self.box(f, y, x, long, high, wide, tilt, zone, material)
		add("Block", V(wide, high, long), CFrame.new(P(f, y, x)) * CFrame.Angles(math.rad(tilt or 0), 0, 0), zone, material)
	end
	-- Round piece lying across the bike
	function self.drum(f, y, x, wide, diameter, zone, material)
		add("Cylinder", V(wide, diameter, diameter), CFrame.new(P(f, y, x)), zone, material)
	end
	function self.egg(f, y, x, long, high, wide, tilt, zone, material)
		add("Egg", V(wide, high, long), CFrame.new(P(f, y, x)) * CFrame.Angles(math.rad(tilt or 0), 0, 0), zone, material)
	end
	-- Thin triangle out of two wedges
	function self.triangle(a, b, c, thick, zone, material)
		local ab, ac, bc = b - a, c - a, c - b
		local x, y, z = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if x > y and x > z then
			c, a = a, c
		elseif y > z and y > x then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local cross = ac:Cross(ab)
		if cross.Magnitude < 1e-4 then
			return
		end
		local right = cross.Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local d1, d2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
		if d1 > 0.02 then
			add("Wedge", V(thick, height, d1), CFrame.fromMatrix((a + b) / 2, right, up, back), zone, material)
		end
		if d2 > 0.02 then
			add("Wedge", V(thick, height, d2), CFrame.fromMatrix((a + c) / 2, -right, up, -back), zone, material)
		end
	end
	-- Flat many-sided panel, points in order
	function self.panel(points, thick, zone, material)
		for index = 2, #points - 1 do
			self.triangle(points[1], points[index], points[index + 1], thick, zone, material)
		end
	end
	-- The same panel on both sides. points: { f, y, x }
	function self.sides(points, thick, zone, material)
		for side = -1, 1, 2 do
			local list3 = {}
			for _, point in points do
				table.insert(list3, P(point[1], point[2], point[3] * side))
			end
			self.panel(list3, thick, zone, material)
		end
	end
	-- Strip along the bike. rows: { f, y, half width }
	function self.strip(rows, thick, zone, material)
		for index = 1, #rows - 1 do
			local a, b = rows[index], rows[index + 1]
			local p1, p2, p3, p4 = P(a[1], a[2], -a[3]), P(a[1], a[2], a[3]), P(b[1], b[2], b[3]), P(b[1], b[2], -b[3])
			self.triangle(p1, p2, p3, thick, zone, material)
			self.triangle(p1, p3, p4, thick, zone, material)
		end
	end
	return self
end

-- Wheel around the point (f, y): tyre from short pieces, so one can see through the spokes
local function wheel(p, group, f, y, radius, o)
	local before = p.group
	p.group = group
	local x = o.x or 0
	local thick = o.tyre or 0.44
	local pieces = o.pieces or 18
	local middle = radius - thick / 2
	for index = 1, pieces do
		local angle = index / pieces * math.pi * 2
		local length = 2 * middle * math.tan(math.pi / pieces) + (if o.knobs then 0.1 else 0.14)
		local frame = CFrame.new(P(f, y, x)) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, middle, 0)
		if o.wide then
			p.add("Block", V(o.wide, thick, length), frame, "rubber")
		else
			p.add("Cylinder", V(length, thick, thick), frame * CFrame.Angles(0, math.pi / 2, 0), "rubber")
		end
		if o.knobs then
			p.add("Block", V((o.wide or thick) * 0.8, 0.07, length * 0.45), frame * CFrame.new(0, thick / 2, 0), "rubber")
		end
		p.add("Block", V((o.wide or thick) * 0.62, 0.09, length), frame * CFrame.new(0, -thick / 2, 0), "rims", "Metal")
	end
	local inner = radius - thick
	if o.disc then
		p.drum(f, y, x, 0.2, inner * 2, "rims", "Metal")
	elseif o.spokes == "cast" then
		for index = 1, 5 do
			local frame = CFrame.new(P(f, y, x)) * CFrame.Angles(index / 5 * math.pi * 2, 0, 0) * CFrame.new(0, inner / 2, 0)
			p.add("Block", V(0.16, inner, 0.17), frame, "rims", "Metal")
		end
	else
		for index = 1, 12 do
			local side = if index % 2 == 0 then 0.13 else -0.13
			local frame = CFrame.new(P(f, y, x)) * CFrame.Angles(index / 12 * math.pi * 2, 0, 0)
			local a, b = (frame * CFrame.new(side, 0.12, 0.1)).Position, (frame * CFrame.new(0, inner, -0.08)).Position
			p.tube(a, b, 0.035, "metal", "Metal")
		end
	end
	p.drum(f, y, x, 0.5, 0.42, "dark", "Metal")
	if not o.disc then
		p.drum(f, y, x + (o.rotor or 0.27), 0.05, inner * 1.12, "metal", "DiamondPlate")
	end
	p.group = before
end

local function handlebar(p, f, y, half, rise, g)
	p.tube(P(f, y, -0.35), P(f, y, 0.35), 0.13, "fork", "Metal")
	for side = -1, 1, 2 do
		p.tube(P(f, y, 0.35 * side), P(f - 0.12, y + rise, half * 0.62 * side), 0.13, "fork", "Metal")
		p.tube(P(f - 0.12, y + rise, half * 0.62 * side), P(f - 0.3, y + rise, half * side), 0.18, "rubber")
		p.tube(P(f - 0.02, y + rise - 0.05, half * 0.62 * side), P(f - 0.05, y + rise - 0.08, half * 0.95 * side), 0.05, "metal", "Metal")
	end
	if g then
		for side = -1, 1, 2 do
			p.panel({ P(f + 0.1, y + rise + 0.2, half * 0.55 * side), P(f - 0.05, y + rise + 0.2, half * 1.03 * side), P(f - 0.05, y + rise - 0.22, half * 1.03 * side), P(f + 0.16, y + rise - 0.22, half * 0.6 * side) }, 0.06, "body")
		end
	end
end

local function footpegs(p, f, y)
	for side = -1, 1, 2 do
		p.box(f, y, 0.72 * side, 0.22, 0.08, 0.5, 0, "metal", "DiamondPlate")
	end
end

local function petrol(p, f, y, big, pipe)
	-- Cases, cylinder with fins, header and muffler
	p.box(f - 0.15, y, 0, 1.35 * big, 0.85 * big, 0.86, 0, "engine", "Metal")
	p.drum(f - 0.45, y - 0.05, 0.38, 0.3, 0.86 * big, "dark", "Metal")
	p.drum(f + 0.15, y - 0.02, -0.4, 0.24, 0.72 * big, "engine", "Metal")
	for index = 0, 4 do
		p.box(f + 0.28 + index * 0.05, y + 0.52 * big + index * 0.17, 0, 0.72 - index * 0.02, 0.08, 0.76, 14, "metal", "Metal")
	end
	p.box(f + 0.52, y + 1.42 * big, 0, 0.66, 0.32, 0.6, 14, "engine", "Metal")
	if pipe == "high" then
		p.tube(P(f + 0.85, y + 1.0, 0.1), P(f + 1.0, y + 0.35, 0.36), 0.18, "metal", "Metal")
		p.tube(P(f + 1.0, y + 0.35, 0.36), P(f + 0.1, y + 0.75, 0.56), 0.18, "metal", "Metal")
		p.tube(P(f + 0.1, y + 0.75, 0.56), P(f - 1.1, y + 1.2, 0.56), 0.18, "metal", "Metal")
		p.tube(P(f - 1.1, y + 1.2, 0.56), P(f - 2.4, y + 1.6, 0.56), 0.42, "metal", "Metal")
		p.tube(P(f - 2.4, y + 1.6, 0.56), P(f - 2.5, y + 1.63, 0.56), 0.3, "rubber")
	else
		for side = -0.18, 0.18, 0.36 do
			p.tube(P(f + 0.9, y + 0.8, side), P(f + 0.95, y - 0.35, side), 0.17, "metal", "Metal")
		end
		p.tube(P(f + 0.95, y - 0.4, 0), P(f - 0.7, y - 0.55, 0.2), 0.24, "metal", "Metal")
		p.tube(P(f - 0.7, y - 0.55, 0.3), P(f - 2.1, y + 0.05, 0.62), 0.42, "dark", "Metal")
	end
end

local makers = {}

-- Motocross and enduro -----------------------------------------------------------------------------------
function makers.dirt(p, o)
	local moto = o.moto -- supermoto: small slick wheels, headlight
	local rf, rr = if moto then 1.08 else 1.3, if moto then 1.08 else 1.22
	local fy, ry = rf, rr
	local FA, RA = 2.65, -2.6
	wheel(p, "rear", RA, ry, rr, { tyre = if moto then 0.46 else 0.5, knobs = not moto })
	wheel(p, "front", FA, fy, rf, { tyre = if moto then 0.4 else 0.4, knobs = not moto, rotor = -0.27 })
	-- Frame: twin beams, cradle, subframe, swingarm
	for side = -1, 1, 2 do
		p.bar(P(1.42, 3.35, 0.16 * side), P(0.1, 2.95, 0.42 * side), 0.16, 0.42, "frame", "Metal")
		p.bar(P(0.1, 2.95, 0.42 * side), P(-0.6, 1.65, 0.42 * side), 0.16, 0.42, "frame", "Metal")
		p.tube(P(1.35, 3.0, 0.1 * side), P(0.95, 1.0, 0.26 * side), 0.17, "frame", "Metal")
		p.tube(P(0.95, 1.0, 0.26 * side), P(-0.6, 1.0, 0.34 * side), 0.17, "frame", "Metal")
		p.tube(P(-0.6, 1.0, 0.34 * side), P(-0.62, 1.7, 0.42 * side), 0.17, "frame", "Metal")
		p.tube(P(-0.1, 2.95, 0.3 * side), P(-2.1, 3.35, 0.24 * side), 0.13, "frame", "Metal")
		p.tube(P(-0.5, 2.1, 0.34 * side), P(-1.8, 3.2, 0.24 * side), 0.11, "frame", "Metal")
		p.bar(P(-0.4, 1.62, 0.36 * side), P(RA - 0.12, ry, 0.42 * side), 0.17, 0.34, "metal", "Metal")
	end
	p.box(-1.0, 1.52, 0, 0.5, 0.34, 0.7, 8, "metal", "Metal")
	p.tube(P(-0.85, 1.5, 0), P(-0.45, 2.95, 0), 0.34, "spring", "Metal")
	-- Chain
	p.bar(P(-0.6, 1.88, 0.46), P(RA, ry + 0.34, 0.46), 0.06, 0.09, "dark", "Metal")
	p.bar(P(-0.6, 1.42, 0.46), P(RA, ry - 0.34, 0.46), 0.06, 0.09, "dark", "Metal")
	p.group = "rear"
	p.drum(RA, ry, 0.46, 0.05, 0.78, "metal", "Metal")
	p.group = "body"
	if o.petrol then
		petrol(p, 0.2, 1.5, 1, "high")
	else
		-- Battery with cooling ribs, motor behind it
		p.box(0.42, 1.98, 0, 1.25, 1.72, 0.74, -10, "battery", "Metal")
		for index = 0, 6 do
			p.box(0.32 + index * 0.028, 1.34 + index * 0.2, 0, 1.2, 0.06, 0.84, -10, "metal", "Metal")
		end
		p.drum(-0.45, 1.6, 0, 0.92, 0.92, "engine", "Metal")
		p.drum(-0.45, 1.6, -0.48, 0.06, 0.62, "metal", "DiamondPlate")
	end
	footpegs(p, -0.55, 1.42)
	-- Plastics: shrouds with a second tone, side number plates, rear fender
	p.sides({ { 1.62, 3.62, 0.36 }, { 0.55, 3.55, 0.42 }, { -0.35, 3.1, 0.46 }, { 0.25, 2.62, 0.56 }, { 1.0, 2.2, 0.6 }, { 1.62, 2.75, 0.64 }, { 1.98, 3.25, 0.6 } }, 0.07, "body")
	p.sides({ { 1.7, 3.32, 0.68 }, { 0.6, 3.12, 0.62 }, { 0.15, 2.85, 0.6 }, { 1.05, 2.72, 0.68 } }, 0.05, "accent")
	p.sides({ { -0.35, 3.3, 0.42 }, { -2.05, 3.55, 0.34 }, { -2.0, 3.0, 0.4 }, { -1.25, 2.35, 0.5 }, { -0.6, 2.45, 0.52 } }, 0.06, "body")
	p.sides({ { -0.72, 3.02, 0.55 }, { -1.72, 3.2, 0.46 }, { -1.62, 2.85, 0.48 }, { -1.2, 2.55, 0.56 }, { -0.8, 2.62, 0.57 } }, 0.04, "plate")
	p.strip({ { -1.3, 3.42, 0.34 }, { -2.3, 3.6, 0.36 }, { -3.1, 3.72, 0.32 }, { -3.75, 3.66, 0.2 } }, 0.07, "body")
	p.box(-3.55, 3.62, 0, 0.1, 0.12, 0.3, 0, "tail", "Neon")
	-- Seat
	p.bar(P(1.1, 3.72), P(-0.1, 3.56), 0.56, 0.3, "seat", "Fabric")
	p.bar(P(-0.05, 3.56), P(-1.35, 3.62), 0.66, 0.36, "seat", "Fabric")
	p.bar(P(-1.3, 3.62), P(-2.35, 3.78), 0.58, 0.3, "seat", "Fabric")
	p.drum(1.1, 3.72, 0, 0.56, 0.3, "seat", "Fabric")
	p.drum(-0.08, 3.56, 0, 0.62, 0.34, "seat", "Fabric")
	-- Front end turns with the bars
	p.group = "fork"
	for side = -1, 1, 2 do
		p.tube(P(FA, fy, 0.36 * side), P(FA - 0.52, fy + 1.15, 0.36 * side), 0.2, "metal", "Metal")
		p.tube(P(FA - 0.45, fy + 1.0, 0.36 * side), P(1.42, 4.0, 0.36 * side), 0.27, "fork", "Metal")
		p.panel({ P(FA + 0.18, fy + 0.05, 0.5 * side), P(FA - 0.1, fy - 0.1, 0.5 * side), P(FA - 0.62, fy + 1.0, 0.5 * side), P(FA - 0.3, fy + 1.1, 0.5 * side) }, 0.05, "body")
	end
	p.box(1.7, 3.3, 0, 0.42, 0.14, 0.98, -24, "dark", "Metal")
	p.box(1.45, 3.92, 0, 0.42, 0.14, 0.98, -24, "dark", "Metal")
	if moto then
		p.strip({ { FA - 1.05, rf * 2 - 0.25, 0.28 }, { FA - 0.4, rf * 2 + 0.16, 0.3 }, { FA + 0.35, rf * 2 + 0.14, 0.28 }, { FA + 0.95, rf * 2 - 0.3, 0.2 } }, 0.06, "body")
	else
		p.strip({ { 1.15, 3.0, 0.3 }, { 1.9, 3.12, 0.4 }, { 2.9, 3.08, 0.38 }, { 3.75, 2.78, 0.2 } }, 0.07, "body")
	end
	p.panel({ P(1.82, 4.32, -0.3), P(1.82, 4.32, 0.3), P(2.12, 3.75, 0.42), P(2.2, 3.3, 0.28), P(2.2, 3.3, -0.28), P(2.12, 3.75, -0.42) }, 0.06, if moto then "body" else "plate")
	p.box(2.22, 3.62, 0, 0.12, 0.24, 0.4, -22, "light", "Neon")
	p.box(1.3, 4.18, 0, 0.3, 0.06, 0.24, -30, "screen", "Neon")
	handlebar(p, 1.38, 4.12, 1.45, 0.3, true)
	p.group = "body"
	return { front = P(FA, fy), rear = P(RA, ry), rearRadius = rr, seat = P(-0.55, 3.78), grip = P(1.08, 4.42, 1.18), peg = P(-0.55, 1.46, 0.72), steer = { P(1.45, 3.9), P(1.72, 3.3) }, fender = P(-3.7, 3.66) }
end

function makers.supermoto(p, o)
	o.moto = true
	return makers.dirt(p, o)
end

-- Light electric bikes ---------------------------------------------------------------------------------------
function makers.light(p, o)
	local r = 1.14
	local FA, RA = 2.35, -2.3
	wheel(p, "rear", RA, r, r, { tyre = 0.38, knobs = true })
	wheel(p, "front", FA, r, r, { tyre = 0.36, knobs = true, rotor = -0.25 })
	for side = -1, 1, 2 do
		-- Forged side frame around the battery
		p.bar(P(1.25, 3.2, 0.2 * side), P(-0.1, 2.85, 0.4 * side), 0.14, 0.36, "frame", "Metal")
		p.bar(P(1.2, 3.0, 0.2 * side), P(0.72, 1.5, 0.4 * side), 0.14, 0.32, "frame", "Metal")
		p.bar(P(0.72, 1.45, 0.4 * side), P(-0.55, 1.35, 0.4 * side), 0.14, 0.3, "frame", "Metal")
		p.bar(P(-0.1, 2.85, 0.4 * side), P(-0.6, 1.35, 0.4 * side), 0.14, 0.34, "frame", "Metal")
		p.tube(P(-0.05, 2.85, 0.3 * side), P(-1.75, 3.2, 0.2 * side), 0.13, "frame", "Metal")
		p.tube(P(-0.4, 2.0, 0.34 * side), P(-1.4, 3.08, 0.2 * side), 0.1, "frame", "Metal")
		p.bar(P(-0.4, 1.5, 0.34 * side), P(RA - 0.1, r, 0.36 * side), 0.14, 0.28, "frame", "Metal")
	end
	p.box(0.32, 2.15, 0, 1.1, 1.35, 0.6, -14, "battery", "Metal")
	p.box(0.36, 2.35, 0, 0.8, 0.4, 0.66, -14, "accent")
	p.drum(-0.35, 1.5, 0, 0.72, 0.78, "engine", "Metal")
	p.tube(P(-0.8, 1.5, 0), P(-0.35, 2.75, 0), 0.3, "spring", "Metal")
	p.bar(P(-0.4, 1.72, 0.4), P(RA, r + 0.3, 0.4), 0.05, 0.08, "dark", "Metal")
	p.bar(P(-0.4, 1.3, 0.4), P(RA, r - 0.3, 0.4), 0.05, 0.08, "dark", "Metal")
	footpegs(p, -0.5, 1.3)
	p.sides({ { 1.35, 3.42, 0.26 }, { 0.1, 3.28, 0.34 }, { 0.0, 2.95, 0.46 }, { 0.75, 2.55, 0.48 }, { 1.45, 2.95, 0.42 } }, 0.06, "body")
	p.sides({ { -0.2, 3.1, 0.34 }, { -1.75, 3.3, 0.24 }, { -1.2, 2.85, 0.3 }, { -0.4, 2.7, 0.42 } }, 0.05, "body")
	p.bar(P(0.95, 3.46), P(-0.2, 3.32), 0.44, 0.24, "seat", "Fabric")
	p.bar(P(-0.15, 3.32), P(-1.85, 3.5), 0.52, 0.28, "seat", "Fabric")
	p.drum(-0.18, 3.32, 0, 0.48, 0.26, "seat", "Fabric")
	p.strip({ { -1.4, 3.26, 0.24 }, { -2.4, 3.42, 0.26 }, { -3.15, 3.32, 0.18 } }, 0.06, "body")
	p.box(-2.95, 3.3, 0, 0.1, 0.12, 0.26, 0, "tail", "Neon")
	p.group = "fork"
	for side = -1, 1, 2 do
		p.tube(P(FA, r, 0.3 * side), P(FA - 0.45, r + 1.05, 0.3 * side), 0.17, "metal", "Metal")
		p.tube(P(FA - 0.38, r + 0.9, 0.3 * side), P(1.25, 3.6, 0.3 * side), 0.23, "fork", "Metal")
	end
	p.box(1.42, 3.12, 0, 0.36, 0.12, 0.84, -24, "dark", "Metal")
	p.box(1.24, 3.54, 0, 0.36, 0.12, 0.84, -24, "dark", "Metal")
	p.strip({ { 1.2, 2.62, 0.22 }, { 1.95, 2.72, 0.28 }, { 2.75, 2.66, 0.26 }, { 3.35, 2.4, 0.15 } }, 0.06, "body")
	p.box(1.75, 3.35, 0, 0.3, 0.42, 0.5, -20, "body")
	p.box(1.92, 3.35, 0, 0.06, 0.28, 0.36, -20, "light", "Neon")
	p.box(1.12, 3.78, 0, 0.26, 0.05, 0.2, -30, "screen", "Neon")
	handlebar(p, 1.2, 3.72, 1.32, 0.32)
	p.group = "body"
	return { front = P(FA, r), rear = P(RA, r), rearRadius = r, seat = P(-0.6, 3.5), grip = P(0.9, 4.04, 1.08), peg = P(-0.5, 1.34, 0.72), steer = { P(1.24, 3.5), P(1.45, 3.05) }, fender = P(-3.1, 3.3) }
end

-- Small fat-tyre electric bikes ---------------------------------------------------------------------------------
function makers.mini(p, o)
	local rf, rr = 1.02, 0.96
	local FA, RA = 2.15, -2.1
	wheel(p, "rear", RA, rr, rr, { tyre = 0.42, knobs = true, pieces = 16 })
	wheel(p, "front", FA, rf, rf, { tyre = 0.38, knobs = true, pieces = 16, rotor = -0.25 })
	for side = -1, 1, 2 do
		p.tube(P(1.2, 3.0, 0.12 * side), P(-0.2, 2.65, 0.32 * side), 0.17, "frame", "Metal")
		p.tube(P(1.15, 2.75, 0.12 * side), P(0.8, 1.25, 0.32 * side), 0.17, "frame", "Metal")
		p.tube(P(0.8, 1.25, 0.32 * side), P(-0.6, 1.15, 0.32 * side), 0.17, "frame", "Metal")
		p.tube(P(-0.2, 2.65, 0.32 * side), P(-0.6, 1.15, 0.32 * side), 0.17, "frame", "Metal")
		p.tube(P(-0.2, 2.65, 0.3 * side), P(-1.7, 2.95, 0.22 * side), 0.13, "frame", "Metal")
		p.tube(P(-0.5, 1.9, 0.32 * side), P(-1.4, 2.85, 0.22 * side), 0.1, "frame", "Metal")
		p.bar(P(-0.45, 1.3, 0.32 * side), P(RA - 0.1, rr, 0.36 * side), 0.13, 0.24, "frame", "Metal")
		p.tube(P(-1.55, 1.15, 0.4 * side), P(-1.15, 2.7, 0.3 * side), 0.2, "spring", "Metal")
	end
	p.box(0.25, 2.0, 0, 1.05, 1.1, 0.54, -8, "battery", "Metal")
	p.drum(-0.4, 1.35, 0, 0.62, 0.7, "engine", "Metal")
	p.bar(P(-0.4, 1.56, 0.38), P(RA, rr + 0.26, 0.38), 0.05, 0.08, "dark", "Metal")
	footpegs(p, -0.45, 1.12)
	p.sides({ { 1.25, 3.25, 0.26 }, { 0.0, 3.05, 0.34 }, { -0.1, 2.5, 0.42 }, { 0.6, 1.75, 0.42 }, { 1.2, 2.5, 0.42 } }, 0.06, "body")
	p.sides({ { 0.9, 2.85, 0.42 }, { 0.15, 2.65, 0.44 }, { 0.6, 2.1, 0.46 } }, 0.05, "accent")
	p.sides({ { -0.3, 2.9, 0.34 }, { -1.65, 3.05, 0.26 }, { -1.3, 2.5, 0.34 }, { -0.5, 2.3, 0.4 } }, 0.05, "body")
	p.bar(P(0.85, 3.24), P(-1.75, 3.24), 0.5, 0.26, "seat", "Fabric")
	p.drum(0.85, 3.24, 0, 0.5, 0.26, "seat", "Fabric")
	p.strip({ { -1.3, 3.02, 0.26 }, { -2.2, 3.12, 0.28 }, { -2.95, 2.95, 0.18 } }, 0.06, "body")
	p.box(-2.75, 2.95, 0, 0.1, 0.12, 0.26, 0, "tail", "Neon")
	p.group = "fork"
	for side = -1, 1, 2 do
		p.tube(P(FA, rf, 0.32 * side), P(FA - 0.4, rf + 0.95, 0.32 * side), 0.17, "metal", "Metal")
		p.tube(P(FA - 0.33, rf + 0.8, 0.32 * side), P(1.15, 3.35, 0.32 * side), 0.23, "fork", "Metal")
	end
	p.box(1.32, 2.9, 0, 0.34, 0.12, 0.84, -24, "dark", "Metal")
	p.strip({ { 1.0, 2.3, 0.24 }, { 1.75, 2.42, 0.3 }, { 2.55, 2.36, 0.28 }, { 3.1, 2.1, 0.16 } }, 0.06, "body")
	p.panel({ P(1.45, 3.7, -0.24), P(1.45, 3.7, 0.24), P(1.75, 3.0, 0.3), P(1.75, 3.0, -0.3) }, 0.06, "plate")
	p.box(1.72, 3.28, 0, 0.1, 0.22, 0.32, -22, "light", "Neon")
	handlebar(p, 1.12, 3.45, 1.25, 0.34)
	p.group = "body"
	return { front = P(FA, rf), rear = P(RA, rr), rearRadius = rr, seat = P(-0.5, 3.4), grip = P(0.82, 3.79, 1.02), peg = P(-0.45, 1.16, 0.7), steer = { P(1.15, 3.3), P(1.35, 2.85) }, fender = P(-2.9, 2.94) }
end

-- Naked street bikes ---------------------------------------------------------------------------------------------
function makers.street(p, o)
	local r = 1.1
	local FA, RA = 2.5, -2.45
	wheel(p, "rear", RA, r, r, { tyre = 0.62, spokes = "cast", pieces = 20 })
	wheel(p, "front", FA, r, r, { tyre = 0.44, spokes = "cast", pieces = 20, rotor = -0.27 })
	for side = -1, 1, 2 do
		p.tube(P(1.35, 3.1, 0.14 * side), P(0.0, 2.7, 0.44 * side), 0.2, "frame", "Metal")
		p.tube(P(1.3, 2.75, 0.14 * side), P(-0.55, 1.75, 0.44 * side), 0.2, "frame", "Metal")
		p.tube(P(0.0, 2.7, 0.44 * side), P(-0.65, 1.5, 0.44 * side), 0.2, "frame", "Metal")
		p.tube(P(-0.1, 2.7, 0.32 * side), P(-1.9, 3.2, 0.24 * side), 0.14, "frame", "Metal")
		p.bar(P(-0.5, 1.55, 0.44 * side), P(RA - 0.12, r, 0.48 * side), 0.17, 0.36, "dark", "Metal")
	end
	petrol(p, 0.3, 1.5, 1.05, "low")
	footpegs(p, -0.7, 1.45)
	-- Tank with cheeks, seat, tail
	p.egg(0.62, 3.2, 0, 1.75, 0.95, 1.02, -8, "body")
	p.box(0.35, 3.05, 0, 1.2, 0.5, 0.88, -8, "body")
	p.sides({ { 1.75, 3.2, 0.5 }, { 0.55, 3.15, 0.56 }, { 0.7, 2.6, 0.6 }, { 1.5, 2.45, 0.62 } }, 0.07, "accent")
	p.bar(P(-0.2, 3.14), P(-1.25, 3.2), 0.72, 0.28, "seat", "Fabric")
	p.bar(P(-1.25, 3.32), P(-2.15, 3.52), 0.54, 0.26, "seat", "Fabric")
	p.sides({ { -0.25, 3.05, 0.4 }, { -2.5, 3.6, 0.16 }, { -2.3, 3.3, 0.22 }, { -0.7, 2.6, 0.44 } }, 0.06, "body")
	p.box(-2.5, 3.46, 0, 0.12, 0.12, 0.34, 0, "tail", "Neon")
	p.strip({ { -2.1, 3.25, 0.18 }, { -2.9, 2.75, 0.2 }, { -3.15, 2.4, 0.2 } }, 0.05, "dark")
	p.group = "fork"
	for side = -1, 1, 2 do
		p.tube(P(FA, r, 0.38 * side), P(FA - 0.5, r + 1.2, 0.38 * side), 0.2, "metal", "Metal")
		p.tube(P(FA - 0.42, r + 1.0, 0.38 * side), P(1.4, 3.55, 0.38 * side), 0.28, "fork", "Metal")
	end
	p.box(1.6, 3.0, 0, 0.4, 0.14, 1.02, -24, "dark", "Metal")
	p.box(1.42, 3.48, 0, 0.4, 0.14, 1.02, -24, "dark", "Metal")
	p.strip({ { FA - 0.95, r * 2 - 0.3, 0.26 }, { FA - 0.35, r * 2 + 0.14, 0.28 }, { FA + 0.35, r * 2 + 0.12, 0.26 }, { FA + 0.85, r * 2 - 0.3, 0.18 } }, 0.06, "body")
	p.egg(1.98, 3.3, 0, 0.7, 0.72, 0.8, -10, "dark")
	p.egg(2.16, 3.32, 0, 0.5, 0.5, 0.58, -8, "light", "Neon")
	p.panel({ P(1.75, 3.95, -0.24), P(1.75, 3.95, 0.24), P(2.1, 3.62, 0.34), P(2.1, 3.62, -0.34) }, 0.05, "body")
	p.box(1.45, 3.75, 0, 0.3, 0.06, 0.4, -35, "screen", "Neon")
	handlebar(p, 1.35, 3.6, 1.3, 0.22)
	p.group = "body"
	return { front = P(FA, r), rear = P(RA, r), rearRadius = r, seat = P(-0.65, 3.32), grip = P(1.05, 3.84, 1.05), peg = P(-0.7, 1.5, 0.72), steer = { P(1.4, 3.45), P(1.62, 2.95) }, fender = P(-3.1, 2.5) }
end

-- Superbike with a full fairing --------------------------------------------------------------------------------------
function makers.sport(p, o)
	local r = 1.1
	local FA, RA = 2.45, -2.4
	wheel(p, "rear", RA, r, r, { tyre = 0.68, spokes = "cast", pieces = 20 })
	wheel(p, "front", FA, r, r, { tyre = 0.46, spokes = "cast", pieces = 20, rotor = -0.27 })
	for side = -1, 1, 2 do
		p.bar(P(1.35, 3.0, 0.24 * side), P(-0.35, 2.1, 0.5 * side), 0.16, 0.5, "frame", "Metal")
		p.bar(P(-0.4, 1.55, 0.44 * side), P(RA - 0.12, r, 0.5 * side), 0.18, 0.42, "metal", "Metal")
	end
	petrol(p, 0.25, 1.45, 1, "low")
	footpegs(p, -0.95, 1.7)
	p.egg(0.35, 3.05, 0, 1.75, 0.95, 1.05, -6, "body")
	p.box(0.05, 2.86, 0, 1.2, 0.5, 0.9, -6, "body")
	-- Fairing
	p.sides({ { 2.35, 3.05, 0.34 }, { 1.2, 3.2, 0.56 }, { 0.55, 2.65, 0.66 }, { 0.2, 1.75, 0.66 }, { -0.6, 0.85, 0.5 }, { 0.95, 0.72, 0.42 }, { 1.45, 1.3, 0.6 }, { 1.65, 2.3, 0.66 } }, 0.07, "body")
	p.sides({ { 1.25, 2.6, 0.72 }, { 0.75, 2.35, 0.71 }, { 0.45, 1.7, 0.71 }, { 0.9, 1.3, 0.68 }, { 1.3, 1.6, 0.7 } }, 0.05, "accent")
	p.strip({ { 1.0, 0.72, 0.42 }, { -0.6, 0.82, 0.5 } }, 0.06, "body")
	p.panel({ P(2.7, 2.6, -0.12), P(2.7, 2.6, 0.12), P(2.35, 3.08, 0.36), P(2.35, 3.08, -0.36) }, 0.07, "body")
	p.sides({ { 2.7, 2.6, 0.12 }, { 2.35, 3.08, 0.36 }, { 1.68, 2.3, 0.66 }, { 2.2, 2.25, 0.4 } }, 0.07, "body")
	p.sides({ { 2.62, 2.7, 0.19 }, { 2.4, 2.98, 0.35 }, { 2.2, 2.75, 0.5 }, { 2.35, 2.6, 0.4 } }, 0.09, "light", "Neon")
	p.strip({ { 2.32, 3.1, 0.34 }, { 1.85, 3.6, 0.3 }, { 1.5, 3.82, 0.24 } }, 0.05, "glass", "Glass")
	p.bar(P(-0.45, 2.98), P(-1.2, 3.08), 0.7, 0.24, "seat", "Fabric")
	p.bar(P(-1.35, 3.42), P(-2.0, 3.6), 0.4, 0.2, "seat", "Fabric")
	p.sides({ { -0.5, 2.9, 0.4 }, { -1.2, 3.35, 0.36 }, { -2.65, 3.85, 0.1 }, { -2.3, 3.4, 0.22 }, { -0.8, 2.45, 0.42 } }, 0.06, "body")
	p.box(-2.5, 3.66, 0, 0.12, 0.1, 0.26, 0, "tail", "Neon")
	p.strip({ { -2.1, 3.3, 0.16 }, { -2.85, 2.7, 0.18 } }, 0.05, "dark")
	p.group = "fork"
	for side = -1, 1, 2 do
		p.tube(P(FA, r, 0.38 * side), P(FA - 0.45, r + 1.1, 0.38 * side), 0.2, "metal", "Metal")
		p.tube(P(FA - 0.4, r + 0.95, 0.38 * side), P(1.42, 3.3, 0.38 * side), 0.28, "fork", "Metal")
		p.tube(P(1.4, 3.15, 0.42 * side), P(1.1, 3.1, 1.0 * side), 0.18, "rubber")
		p.tube(P(1.62, 3.55, 0.45 * side), P(1.7, 3.72, 0.95 * side), 0.08, "dark")
		p.box(1.7, 3.75, 1.0 * side, 0.1, 0.24, 0.42, 0, "body")
	end
	p.box(1.45, 3.22, 0, 0.4, 0.14, 1.02, -24, "dark", "Metal")
	p.strip({ { FA - 1.0, r * 2 - 0.4, 0.28 }, { FA - 0.4, r * 2 + 0.12, 0.3 }, { FA + 0.35, r * 2 + 0.1, 0.27 }, { FA + 0.85, r * 2 - 0.32, 0.18 } }, 0.06, "body")
	p.box(1.55, 3.4, 0, 0.3, 0.06, 0.44, -45, "screen", "Neon")
	p.group = "body"
	return { front = P(FA, r), rear = P(RA, r), rearRadius = r, seat = P(-0.8, 3.12), grip = P(1.2, 3.18, 0.82), peg = P(-0.95, 1.75, 0.72), steer = { P(1.42, 3.25), P(1.65, 2.75) }, fender = P(-2.8, 2.75) }
end

-- Standing scooter ------------------------------------------------------------------------------------------------------
function makers.scooter(p, o)
	local r = 0.62
	local FA, RA = 2.0, -2.0
	wheel(p, "rear", RA, r, r, { tyre = 0.4, disc = true, pieces = 16 })
	wheel(p, "front", FA, r, r, { tyre = 0.4, disc = true, pieces = 16 })
	p.box(0, 0.98, 0, 2.75, 0.4, 0.95, 0, "frame", "Metal")
	p.box(0, 1.2, 0, 2.65, 0.06, 0.86, 0, "seat", "DiamondPlate")
	for side = -1, 1, 2 do
		p.box(0, 0.98, 0.49 * side, 2.5, 0.1, 0.05, 0, "accent", "Neon")
		p.bar(P(-1.2, 0.98, 0.36 * side), P(RA, r, 0.36 * side), 0.13, 0.26, "body", "Metal")
		p.tube(P(-1.75, 0.8, 0.3 * side), P(-1.3, 1.45, 0.3 * side), 0.2, "spring", "Metal")
	end
	p.bar(P(-1.25, 1.25), P(-1.95, 1.62), 0.8, 0.14, "body", "Metal")
	p.box(-2.0, 1.5, 0, 0.1, 0.14, 0.5, 0, "tail", "Neon")
	p.bar(P(1.25, 1.05), P(1.65, 1.5), 0.5, 0.36, "frame", "Metal")
	p.group = "fork"
	for side = -1, 1, 2 do
		p.bar(P(FA, r, 0.34 * side), P(1.65, 1.5, 0.3 * side), 0.13, 0.26, "body", "Metal")
		p.tube(P(FA - 0.1, r + 0.1, 0.42 * side), P(1.7, 1.55, 0.34 * side), 0.2, "spring", "Metal")
	end
	p.strip({ { 1.45, 1.35, 0.24 }, { 2.0, 1.42, 0.26 }, { 2.55, 1.1, 0.2 } }, 0.06, "body")
	p.tube(P(1.65, 1.45), P(1.05, 4.5), 0.27, "fork", "Metal")
	p.box(1.52, 2.35, 0, 0.3, 0.32, 0.36, -10, "dark")
	p.box(1.7, 2.35, 0, 0.06, 0.24, 0.28, -10, "light", "Neon")
	p.tube(P(1.05, 4.5, -1.15), P(1.05, 4.5, 1.15), 0.14, "fork", "Metal")
	for side = -1, 1, 2 do
		p.tube(P(1.05, 4.5, 0.75 * side), P(1.02, 4.5, 1.2 * side), 0.19, "rubber")
	end
	p.box(1.0, 4.62, 0, 0.3, 0.1, 0.4, -20, "screen", "Neon")
	p.group = "body"
	return { front = P(FA, r), rear = P(RA, r), rearRadius = r, stand = true, seat = P(-0.25, 1.24), grip = P(1.03, 4.55, 0.98), peg = P(-0.3, 1.24, 0.24), steer = { P(1.05, 4.4), P(1.65, 1.5) }, fender = P(-2.1, 1.5) }
end

-- Quad ---------------------------------------------------------------------------------------------------------------------
function makers.quad(p, o)
	local rf, rr = 1.02, 0.98
	local FA, RA = 2.05, -2.0
	for side = -1, 1, 2 do
		wheel(p, "rear", RA, rr, rr, { x = 1.45 * side, tyre = 0.52, wide = 0.95, disc = true, knobs = true, pieces = 14 })
		wheel(p, "front", FA, rf, rf, { x = 1.5 * side, tyre = 0.44, wide = 0.66, disc = true, knobs = true, pieces = 14 })
		p.tube(P(FA, rf - 0.05, 1.25 * side), P(1.55, 1.3, 0.3 * side), 0.13, "frame", "Metal")
		p.tube(P(FA, rf + 0.2, 1.25 * side), P(1.6, 1.85, 0.3 * side), 0.13, "frame", "Metal")
		p.tube(P(FA - 0.05, rf + 0.1, 1.05 * side), P(1.35, 2.75, 0.42 * side), 0.24, "spring", "Metal")
		p.tube(P(1.8, 1.25, 0.3 * side), P(-0.9, 1.2, 0.4 * side), 0.17, "frame", "Metal")
		p.tube(P(1.6, 2.3, 0.28 * side), P(-0.2, 2.75, 0.36 * side), 0.17, "frame", "Metal")
		p.tube(P(1.8, 1.25, 0.3 * side), P(1.6, 2.3, 0.28 * side), 0.17, "frame", "Metal")
		p.tube(P(-0.2, 2.75, 0.36 * side), P(-1.9, 2.95, 0.3 * side), 0.13, "frame", "Metal")
		p.box(-0.35, 1.35, 0.95 * side, 1.5, 0.1, 0.62, 0, "dark", "DiamondPlate")
		-- Fenders
		local s = side
		p.panel({ P(3.05, 2.35, 0.75 * s), P(2.2, 2.75, 0.55 * s), P(1.0, 2.75, 0.6 * s), P(0.75, 2.1, 1.35 * s), P(1.3, 2.45, 1.85 * s), P(2.5, 2.4, 1.85 * s) }, 0.07, "body")
		p.panel({ P(-0.75, 2.1, 1.3 * s), P(-0.9, 2.8, 0.45 * s), P(-2.7, 2.95, 0.4 * s), P(-3.0, 2.45, 1.4 * s), P(-2.4, 2.5, 1.9 * s), P(-1.3, 2.5, 1.9 * s) }, 0.07, "body")
		p.panel({ P(2.55, 2.45, 0.9 * s), P(1.5, 2.62, 0.85 * s), P(1.5, 2.52, 1.5 * s), P(2.4, 2.46, 1.5 * s) }, 0.09, "accent")
		p.box(2.7, 2.3, 0.55 * side, 0.12, 0.26, 0.42, -15, "light", "Neon")
	end
	p.tube(P(RA, rr, -1.2), P(RA, rr, 1.2), 0.22, "metal", "Metal")
	p.bar(P(-0.6, 1.3), P(RA, rr), 0.4, 0.34, "frame", "Metal")
	p.tube(P(-1.3, 1.25, 0), P(-0.7, 2.6, 0), 0.32, "spring", "Metal")
	petrol(p, 0.15, 1.6, 0.95, "high")
	-- Nose, bumper, tank, seat
	p.strip({ { 3.05, 2.15, 0.4 }, { 2.5, 2.7, 0.5 }, { 1.55, 3.15, 0.4 } }, 0.07, "body")
	p.tube(P(3.1, 1.5, -0.5), P(3.1, 1.5, 0.5), 0.14, "metal", "Metal")
	for side = -1, 1, 2 do
		p.tube(P(3.1, 1.5, 0.45 * side), P(1.85, 1.35, 0.3 * side), 0.13, "metal", "Metal")
		p.tube(P(3.1, 1.5, 0.45 * side), P(2.7, 2.2, 0.35 * side), 0.13, "metal", "Metal")
	end
	p.egg(0.75, 2.95, 0, 1.5, 0.75, 0.85, -8, "body")
	p.bar(P(0.4, 3.02), P(-0.6, 2.94), 0.68, 0.34, "seat", "Fabric")
	p.bar(P(-0.55, 2.94), P(-2.1, 3.14), 0.8, 0.36, "seat", "Fabric")
	p.box(-2.75, 2.72, 0, 0.1, 0.14, 0.4, 0, "tail", "Neon")
	p.group = "fork"
	p.tube(P(1.75, 1.8, 0), P(1.15, 3.55, 0), 0.2, "fork", "Metal")
	p.box(1.15, 3.7, 0, 0.3, 0.12, 0.4, -20, "screen", "Neon")
	handlebar(p, 1.12, 3.58, 1.3, 0.22, o.key ~= "trx250")
	p.group = "body"
	return { front = P(FA, rf), rear = P(RA, rr), rearRadius = rr, quad = true, seat = P(-0.6, 3.14), grip = P(0.82, 3.82, 1.05), peg = P(-0.3, 1.42, 0.95), steer = { P(1.15, 3.5), P(1.7, 1.9) }, fender = P(-2.95, 2.5) }
end

local cache = {}

-- Pieces and the important points of one vehicle, already scaled
function Shapes.of(item)
	if cache[item.key] then
		return cache[item.key]
	end
	local pieces = {}
	local points = makers[item.shape](pen(pieces), { petrol = item.kind == "Petrol" or item.kind == "ATV", key = item.key })
	local k = item.scale or 1
	for _, piece in pieces do
		piece.size *= k
		piece.cframe = (piece.cframe - piece.cframe.Position) + piece.cframe.Position * k
	end
	local result = { pieces = pieces, scale = k, stand = points.stand, quad = points.quad, rearRadius = points.rearRadius * k, steer = { points.steer[1] * k, points.steer[2] * k } }
	for _, name in { "front", "rear", "seat", "grip", "peg", "fender" } do
		result[name] = points[name] * k
	end
	-- Angle at which the rear fender meets the road when the bike stands on its rear wheel
	local arm = result.fender - result.rear
	local reach = math.sqrt(arm.Y ^ 2 + arm.Z ^ 2)
	local touch = math.deg(math.acos(math.clamp(-result.rearRadius / reach, -1, 1)) - math.atan2(arm.Z, arm.Y))
	result.scrape = math.clamp(touch, 60, 80)
	cache[item.key] = result
	return result
end

-- Factory colors for every zone; `paint` replaces some of them
local rgb = Color3.fromRGB
local fixed = {
	rubber = rgb(24, 24, 26), dark = rgb(38, 40, 44), metal = rgb(158, 162, 168), engine = rgb(92, 96, 102), battery = rgb(30, 32, 36),
	spring = rgb(214, 160, 40), light = rgb(255, 250, 232), tail = rgb(255, 36, 30), screen = rgb(90, 200, 255), glass = rgb(40, 48, 58), plate = rgb(238, 238, 240),
}
function Shapes.colors(item, paint)
	local main = rgb(item.color[1], item.color[2], item.color[3])
	local light = item.color[1] + item.color[2] + item.color[3] > 520
	local colors = table.clone(fixed)
	colors.body = main
	colors.accent = if light then rgb(214, 40, 44) else rgb(240, 240, 242)
	colors.frame = if item.shape == "light" then rgb(70, 74, 80) elseif item.shape == "scooter" then rgb(30, 32, 36) else rgb(52, 56, 62)
	colors.seat = rgb(28, 28, 32)
	colors.rims = if item.shape == "dirt" then rgb(34, 36, 40) else rgb(48, 50, 56)
	colors.fork = if item.shape == "street" or item.shape == "sport" then rgb(196, 152, 60) else rgb(60, 64, 70)
	for zone, color in paint or {} do
		colors[zone] = color
	end
	return colors
end

return Shapes
