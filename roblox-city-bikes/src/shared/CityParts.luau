-- Everything that stands in the city, as a list of plain pieces. World.luau turns it into parts;
-- the preview pictures are drawn from the same list. The road surface is Y = 0, north is -Z.
local CityMap = require("./CityMap")
local CityParts = {}

local V, C, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

local GREY = { 142, 142, 140 }
local WALLS = {
	{ { 150, 84, 66 }, "Brick" }, { { 168, 146, 120 }, "Brick" }, { { 116, 66, 56 }, "Brick" }, { { 190, 184, 172 }, "Concrete" },
	{ { 126, 128, 132 }, "Concrete" }, { { 206, 198, 180 }, "Limestone" }, { { 92, 98, 106 }, "Concrete" }, { { 176, 160, 138 }, "Sandstone" },
}
local GLASS = { { 58, 88, 112 }, { 44, 66, 84 }, { 74, 110, 124 }, { 52, 60, 78 } }
local AWNINGS = { { 176, 40, 44 }, { 30, 96, 74 }, { 28, 66, 128 }, { 220, 150, 40 }, { 60, 60, 66 } }

-- Calls add(piece, group). piece: shape, size, cframe, color, material, and optional collide = false, tag, glass (transparency)
function CityParts.build(add)
	local group = "Ground"
	local function put(shape, size, frame, color, material, extra)
		local piece = { shape = shape, size = size, cframe = frame, color = color, material = material or "SmoothPlastic" }
		if extra then
			for key, value in extra do
				piece[key] = value
			end
		end
		add(piece, group)
	end
	local function box(x, y, z, sx, sy, sz, color, material, extra)
		put("Block", V(sx, sy, sz), C(x, y, z), color, material, extra)
	end
	local soft = { collide = false }
	local function pole(x, y, z, height, width, color, material, extra)
		put("Cylinder", V(height, width, width), C(x, y + height / 2, z) * A(0, 0, rad(90)), color, material or "Metal", extra)
	end

	local N, Pitch, Road, Block = CityMap.N, CityMap.Pitch, CityMap.Road, CityMap.Block
	local Half, Outer = CityMap.Half, CityMap.Outer
	local P = CityMap.Park

	-- Asphalt in big plates, water around, shore on the edge
	local tile = Outer * 2 / 4
	for i = 1, 4 do
		for j = 1, 4 do
			box(-Outer + (i - 0.5) * tile, -2, -Outer + (j - 0.5) * tile, tile, 4, tile, { 62, 63, 66 }, "Asphalt", { tag = "Road" })
		end
	end
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local dx, dz = side[1], side[2]
		local long = Outer * 2 + (if dz ~= 0 then 48 else 0)
		local x, z = dx * (Outer + 12), dz * (Outer + 12)
		if dx == 1 then
			-- gap to the offroad park
			for s = -1, 1, 2 do
				local piece = (long - 90) / 2
				box(x, -1.7, s * (45 + piece / 2), 24, 4.4, piece, GREY, "Concrete")
				box(x + 11, 2.2, s * (45 + piece / 2), 1.4, 3.6, piece, { 176, 176, 172 }, "Concrete")
			end
			box(x, -2, 0, 24, 4, 90, { 112, 92, 66 }, "Ground")
		else
			box(x, -1.7, z, if dz ~= 0 then long else 24, 4.4, if dz ~= 0 then 24 else long, GREY, "Concrete")
			box(x + dx * 11, 2.2, z + dz * 11, if dz ~= 0 then long else 1.4, 3.6, if dz ~= 0 then 1.4 else long, { 176, 176, 172 }, "Concrete")
		end
	end

	-- Street furniture -----------------------------------------------------------------------------
	local function tree(x, y, z, seed, palm)
		if palm then
			local h = 24 + seed * 10
			put("Cylinder", V(h, 1.7, 1.7), C(x, y + h / 2, z) * A(rad(seed * 6 - 3), 0, rad(90 + seed * 5)), { 138, 116, 88 }, "Wood")
			for k = 0, 6 do
				local turn = C(x, y + h, z) * A(0, rad(k * 360 / 7 + seed * 50), 0)
				put("Block", V(1.8, 0.3, 7), turn * C(0, 0.8, -3.4) * A(rad(12), 0, 0), { 74, 122, 54 }, "Grass", soft)
				put("Block", V(1.5, 0.3, 6), turn * C(0, -0.2, -8.8) * A(rad(-34), 0, 0), { 64, 110, 48 }, "Grass", soft)
			end
			return
		end
		local s = 0.85 + seed * 0.45
		pole(x, y, z, 9 * s, 1.3 * s, { 96, 74, 54 }, "Wood")
		local green = { 66 + seed * 26, 108 + seed * 18, 48 }
		put("Ball", V(11, 9, 11) * s, C(x, y + 13 * s, z), green, "Grass", soft)
		put("Ball", V(8, 7, 8) * s, C(x + 2.6 * s, y + 16.5 * s, z + 1.4 * s), { green[1] + 10, green[2] + 10, green[3] + 6 }, "Grass", soft)
		put("Ball", V(8, 7, 8) * s, C(x - 3 * s, y + 11.5 * s, z - 2 * s), { green[1] - 8, green[2] - 10, green[3] - 4 }, "Grass", soft)
	end
	-- (dx, dz) points from the lamp to the road
	local function lamp(x, y, z, dx, dz)
		pole(x, y, z, 23, 0.8, { 48, 50, 54 })
		box(x + dx * 4, y + 23, z + dz * 4, 0.6 + math.abs(dx) * 8, 0.5, 0.6 + math.abs(dz) * 8, { 48, 50, 54 }, "Metal", soft)
		box(x + dx * 7.4, y + 22.6, z + dz * 7.4, 1.3 + math.abs(dx) * 1.6, 0.4, 1.3 + math.abs(dz) * 1.6, { 255, 226, 170 }, "Neon", { collide = false, tag = "Lamp" })
	end
	local function signal(x, y, z, dx, dz)
		pole(x, y, z, 19, 0.9, { 40, 42, 46 })
		box(x + dx * 8, y + 18.6, z + dz * 8, 0.5 + math.abs(dx) * 16, 0.5, 0.5 + math.abs(dz) * 16, { 40, 42, 46 }, "Metal", soft)
		for _, reach in { 9, 15.4 } do
			box(x + dx * reach, y + 17, z + dz * reach, 1.5, 4.4, 1.5, { 24, 25, 28 }, "Metal", soft)
			local axis = if dx ~= 0 then "NS" else "EW"
			for index, name in { "Red", "Yellow", "Green" } do
				put("Ball", V(1.1, 1.1, 1.1), C(x + dx * reach + dz * 0.6, y + 18.4 - (index - 1) * 1.4, z + dz * reach + dx * 0.6), ({ { 255, 50, 40 }, { 255, 190, 40 }, { 60, 235, 110 } })[index], "Neon", { collide = false, tag = "Signal" .. axis .. name })
			end
		end
	end

	-- Road paint --------------------------------------------------------------------------------------
	local WHITE, YELLOW = { 232, 232, 228 }, { 236, 184, 40 }
	local paint = { collide = false, tag = "Paint" }
	local function line(x, z, sx, sz, color)
		box(x, 0.03, z, sx, 0.06, sz, color, "SmoothPlastic", paint)
	end
	for i = 1, N - 1 do
		local at = (i - N / 2) * Pitch
		for j = 1, N do
			local mid = (j - (N + 1) / 2) * Pitch
			local long = Block - 34
			for s = -1, 1, 2 do
				line(at + s * 0.7, mid, 0.5, long, YELLOW)
				line(mid, at + s * 0.7, long, 0.5, YELLOW)
				line(at + s * 18, mid, 0.35, long, WHITE)
				line(mid, at + s * 18, long, 0.35, WHITE)
				-- stop lines and crossings at both ends
				line(at + s * 9.5, mid + s * (Block / 2 - 14), 17, 1.6, WHITE)
				line(mid - s * (Block / 2 - 14), at + s * 9.5, 1.6, 17, WHITE)
				for k = -4, 4 do
					line(at + k * 5, mid + s * (Block / 2 - 6), 2.6, 9, WHITE)
					line(mid + s * (Block / 2 - 6), at + k * 5, 9, 2.6, WHITE)
				end
			end
		end
	end
	-- Boulevard: green middle with palms, dashed lanes
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local dx, dz = side[1], side[2]
		local r = Half + CityMap.Ring / 2
		for j = 1, N do
			local mid = (j - (N + 1) / 2) * Pitch
			local x, z = dx * r + math.abs(dz) * mid, dz * r + math.abs(dx) * mid
			local sx, sz = math.abs(dz), math.abs(dx)
			local gate = dx == 1 and (j == N / 2 or j == N / 2 + 1)
			box(x, 0.3, z, 8 + sx * (Block - 48), 0.7, 8 + sz * (Block - 48), { 84, 118, 58 }, "Grass")
			box(x, 0.25, z, 9.4 + sx * (Block - 48), 0.6, 9.4 + sz * (Block - 48), { 170, 170, 166 }, "Concrete")
			for k = -2, 2 do
				tree(x + sx * k * 38, 0.6, z + sz * k * 38, CityMap.noise(k + j * 5, dx * 3 + dz * 7), true)
				for s = -1, 1, 2 do
					for q = 0, 1 do
						local o = s * 25
						line(x + dx * o + sx * (k * 40 + q * 20 - 10), z + dz * o + sz * (k * 40 + q * 20 - 10), 0.6 + sx * 10, 0.6 + sz * 10, WHITE)
					end
				end
			end
			if not gate then
				lamp(dx * (Outer + 4) + sx * mid, 0.5, dz * (Outer + 4) + sz * mid, -dx, -dz)
			end
			for k = -1, 1, 2 do
				lamp(dx * (Outer + 4) + sx * (mid + k * 86), 0.5, dz * (Outer + 4) + sz * (mid + k * 86), -dx, -dz)
			end
		end
	end

	-- Buildings ------------------------------------------------------------------------------------------
	local Y = 0.5
	local function tower(s, style)
		local w, d = s.x1 - s.x0, s.z1 - s.z0
		local cx, cz, h, seed = (s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2, s.height, s.seed
		local wall = WALLS[math.floor(seed * 7919) % #WALLS + 1]
		local color, material = wall[1], wall[2]
		local glass = GLASS[math.floor(seed * 104729) % #GLASS + 1]
		local modern = h > 130 and seed > 0.35 or seed > 0.86
		local base = 15
		-- shop floor
		box(cx, Y + base / 2, cz, w - 1, base, d - 1, { 40, 50, 58 }, "Glass", { reflect = 0.12 })
		box(cx, Y + base + 0.8, cz, w + 1.6, 1.8, d + 1.6, { color[1] * 0.82, color[2] * 0.82, color[3] * 0.82 }, material)
		box(cx, Y + 1, cz, w + 0.6, 2, d + 0.6, { 74, 74, 76 }, "Concrete")
		local awning = AWNINGS[math.floor(seed * 3331) % #AWNINGS + 1]
		for side = -1, 1, 2 do
			for k = -1, 1, 2 do
				if CityMap.noise(cx + side * 3 + k, cz) > 0.35 then
					put("Block", V(w * 0.36, 0.5, 5), C(cx + k * w * 0.24, Y + 10.4, cz + side * (d / 2 + 2.2)) * A(rad(side * 20), 0, 0), awning, "Fabric", soft)
				end
			end
		end
		local function piers(x0, x1, z0, z1, from, to, step, thick, out, zone, mat)
			local nx, nz = math.max(2, math.round((x1 - x0) / step)), math.max(2, math.round((z1 - z0) / step))
			for i = 0, nx do
				for _, z in { z0, z1 } do
					box(x0 + (x1 - x0) * i / nx, (from + to) / 2, z, thick, to - from, out, zone, mat)
				end
			end
			for i = 1, nz - 1 do
				for _, x in { x0, x1 } do
					box(x, (from + to) / 2, z0 + (z1 - z0) * i / nz, out, to - from, thick, zone, mat)
				end
			end
		end
		piers(s.x0, s.x1, s.z0, s.z1, Y, Y + base, w / 3, 2.4, 1.6, color, material)
		local roof = Y + h
		local function body(x0, x1, z0, z1, from, to)
			local mx, mz, sx, sz = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
			box(mx, (from + to) / 2, mz, sx - 1.4, to - from, sz - 1.4, glass, "Glass", { reflect = if modern then 0.28 else 0.15 })
			local floors = math.max(1, math.round((to - from) / 12))
			local high = (to - from) / floors
			if modern then
				piers(x0, x1, z0, z1, from, to, 13, 0.7, 1.0, { 196, 200, 204 }, "Metal")
				for f = 1, floors do
					box(mx, from + f * high - 0.5, mz, sx - 0.6, 1.4, sz - 0.6, { 60, 66, 74 }, "Metal")
				end
			else
				piers(x0, x1, z0, z1, from, to, 9.5, 4.2, 1.6, color, material)
				for f = 1, floors do
					box(mx, from + f * high - 2, mz, sx, 4.4, sz, color, material)
				end
			end
			box(mx, to + 1, mz, sx + 1.4, 2.4, sz + 1.4, { color[1] * 0.86, color[2] * 0.86, color[3] * 0.86 }, material)
			box(mx, to + 2.4, mz, sx - 2, 0.6, sz - 2, { 92, 92, 94 }, "Concrete")
		end
		local first = Y + base + 1.6
		if h > 150 then
			local step = first + (roof - first) * 0.62
			body(s.x0, s.x1, s.z0, s.z1, first, step)
			body(s.x0 + w * 0.14, s.x1 - w * 0.14, s.z0 + d * 0.14, s.z1 - d * 0.14, step + 2, roof)
			pole(cx, roof + 2, cz, 34, 0.9, { 180, 184, 190 })
			put("Ball", V(1.6, 1.6, 1.6), C(cx, roof + 36, cz), { 255, 50, 40 }, "Neon", soft)
		else
			body(s.x0, s.x1, s.z0, s.z1, first, roof)
		end
		-- roof: air units and sometimes a water tank
		local top = roof + 2.7
		box(cx - w * 0.2, top + 2, cz + d * 0.12, 9, 4, 7, { 150, 152, 154 }, "Metal")
		if h <= 150 and seed > 0.5 then
			for ox = -1, 1, 2 do
				for oz = -1, 1, 2 do
					box(cx + w * 0.2 + ox * 3, top + 3, cz - d * 0.15 + oz * 3, 0.6, 6, 0.6, { 70, 60, 52 }, "Metal")
				end
			end
			put("Cylinder", V(10, 9, 9), C(cx + w * 0.2, top + 11, cz - d * 0.15) * A(0, 0, rad(90)), { 122, 88, 62 }, "Wood")
			put("Cylinder", V(1.6, 7, 7), C(cx + w * 0.2, top + 16.6, cz - d * 0.15) * A(0, 0, rad(90)), { 74, 62, 54 }, "Wood")
		end
	end

	local function sign(x, y, z, w, h, text, color)
		box(x, y, z, w, h, 1, { 18, 19, 22 }, "Metal", { text = text, textColor = color })
	end

	-- Glass front with a flat roof: the dealership and the workshop. Open to the south (+Z).
	local function hall(s, floor, trim, open)
		local cx, cz, w, d, h = (s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2, s.x1 - s.x0, s.z1 - s.z0, s.height
		box(cx, Y + 0.1, cz, w, 0.5, d, floor, "Marble", { reflect = 0.1 })
		box(cx, Y + h / 2, s.z0 + 1, w, h, 2, { 226, 228, 232 }, "Concrete")
		for side = -1, 1, 2 do
			box(cx + side * (w / 2 - 1), Y + h / 2, cz, 2, h, d, { 226, 228, 232 }, "Concrete")
		end
		box(cx, Y + h + 1, cz + 4, w + 6, 2.4, d + 14, { 28, 30, 34 }, "Metal")
		box(cx, Y + h - 1.4, s.z1 + 10.4, w + 6.4, 3, 1, trim, "Neon", soft)
		local count = 8
		for i = 0, count do
			local x = s.x0 + w * i / count
			box(x, Y + h / 2, s.z1, 1, h, 1, { 40, 42, 46 }, "Metal")
			if i < count and math.abs(i - (count - 1) / 2) > open then
				box(x + w / count / 2, Y + h / 2, s.z1, w / count, h, 0.4, { 160, 200, 220 }, "Glass", { glass = 0.65 })
			end
		end
		for i = -2, 2 do
			box(cx + i * w / 6, Y + h - 0.6, cz, 2, 0.4, d * 0.7, { 255, 250, 240 }, "Neon", { collide = false, tag = "Hall" })
		end
	end

	for column = 1, N do
		for row = 1, N do
			group = "Block" .. column .. "_" .. row
			local cx, cz = CityMap.center(column, row)
			local use = CityMap.use(column, row)
			-- Curb and sidewalk; two slabs crossed give cut corners
			local b = Block / 2
			box(cx, -0.75, cz, Block, 2.5, Block - 16, { 164, 163, 158 }, "Concrete", { tag = "Walk" })
			for s = -1, 1, 2 do
				box(cx, -0.75, cz + s * (b - 4), Block - 16, 2.5, 8, { 164, 163, 158 }, "Concrete", { tag = "Walk" })
				for t = -1, 1, 2 do
					put("Cylinder", V(2.5, 16, 16), C(cx + s * (b - 8), -0.75, cz + t * (b - 8)) * A(0, 0, rad(90)), { 164, 163, 158 }, "Concrete", { tag = "Walk" })
				end
			end
			for i = -1, 1, 2 do
				signal(cx + i * (b - 5), Y, cz + i * (b - 5), i, 0)
				signal(cx + i * (b - 5), Y, cz - i * (b - 5), 0, -i)
				for k = -1, 1, 2 do
					lamp(cx + i * (b - 3), Y, cz + k * 52, i, 0)
					lamp(cx + k * 52, Y, cz + i * (b - 3), 0, i)
				end
			end
			if use ~= "stunt" then
				for i = -1, 1, 2 do
					for k = -1, 1 do
						tree(cx + i * (b - 5), Y, cz + k * 34 + 8, CityMap.noise(cx + k * 3, cz + i), false)
						if use == "tower" or i == -1 then
							tree(cx + k * 34 + 8, Y, cz + i * (b - 5), CityMap.noise(cx + i, cz + k * 5), false)
						end
					end
				end
			end
			-- Parked cars along the curbs
			for i = -1, 1, 2 do
				for k = -3, 3 do
					local seed = CityMap.noise(column * 31 + k * 7, row * 17 + i)
					if seed > 0.5 and (use == "tower" or i == -1) then
						add({ car = math.floor(seed * 1000) % 3 + 1, cframe = C(cx + i * (b + 4.4), 0, cz + k * 22) * A(0, if i > 0 then 0 else math.pi, 0), paint = seed }, group)
					end
				end
			end

			if use == "plaza" then
				box(cx, Y + 0.1, cz, Block - 40, 0.5, Block - 40, { 92, 128, 62 }, "Grass")
				box(cx, Y + 0.25, cz, 14, 0.5, Block - 40, { 190, 180, 160 }, "Cobblestone")
				box(cx, Y + 0.26, cz, Block - 40, 0.5, 14, { 190, 180, 160 }, "Cobblestone")
				put("Cylinder", V(2.4, 40, 40), C(cx, Y + 1, cz) * A(0, 0, rad(90)), { 196, 192, 184 }, "Marble")
				put("Cylinder", V(2.6, 36, 36), C(cx, Y + 1.05, cz) * A(0, 0, rad(90)), { 70, 150, 190 }, "Glass", { reflect = 0.2 })
				put("Cylinder", V(9, 5, 5), C(cx, Y + 5, cz) * A(0, 0, rad(90)), { 196, 192, 184 }, "Marble")
				put("Cylinder", V(1.2, 15, 15), C(cx, Y + 9, cz) * A(0, 0, rad(90)), { 196, 192, 184 }, "Marble")
				for k = 0, 11 do
					local a = k / 12 * 2 * math.pi + 0.26
					tree(cx + math.cos(a) * 60, Y, cz + math.sin(a) * 60, CityMap.noise(k, cx), k % 3 == 0)
				end
				for k = 0, 3 do
					local turn = C(cx, Y, cz) * A(0, rad(45 + k * 90), 0)
					put("Block", V(9, 0.6, 2.6), turn * C(0, 2.2, -30), { 130, 92, 60 }, "Wood")
					put("Block", V(9, 2.4, 0.5), turn * C(0, 3.8, -28.8), { 130, 92, 60 }, "Wood")
				end
			elseif use == "stunt" then
				box(cx, Y, cz, Block - 24, 0.3, Block - 24, { 78, 79, 82 }, "Asphalt")
				-- kickers with a landing, a table, a long manual pad and a quarter pipe
				local function kicker(x, z, w, l, h, turn, color)
					put("Wedge", V(w, h, l), C(x, Y + h / 2, z) * A(0, rad(turn), 0), color, "Metal")
				end
				kicker(cx - 60, cz + 40, 22, 26, 9, 180, { 220, 70, 40 })
				kicker(cx - 60, cz - 34, 22, 40, 9, 0, { 60, 62, 68 })
				box(cx, Y + 4, cz, 30, 8, 34, { 60, 62, 68 }, "Metal")
				kicker(cx, cz + 33, 30, 32, 8, 180, { 40, 120, 220 })
				kicker(cx, cz - 33, 30, 32, 8, 0, { 40, 120, 220 })
				box(cx + 56, Y + 0.7, cz, 8, 1.4, 110, { 236, 184, 40 }, "Concrete")
				for k = 0, 5 do
					local a = rad(k * 14)
					put("Block", V(60, 1, 8), C(cx, Y + 28 - math.cos(a) * 28, cz - 62 - math.sin(a) * 28) * A(a, 0, 0), { 120, 124, 130 }, "Metal")
				end
				for i = -1, 1, 2 do
					for k = -4, 4 do
						if math.abs(k) > 1 then
							put("Cylinder", V(3, 4, 4), C(cx + i * (b - 14), Y + 1.5, cz + k * 20) * A(0, 0, rad(90)), if k % 2 == 0 then { 200, 40, 40 } else { 236, 236, 236 }, "SmoothPlastic")
						end
					end
				end
				sign(cx, Y + 26, cz - b + 12, 70, 14, "STUNT LOT", { 255, 120, 40 })
				for i = -1, 1, 2 do
					pole(cx + i * 30, Y, cz - b + 12, 20, 1.4, { 60, 62, 66 })
				end
			end
		end
	end

	for _, s in CityMap.Solids do
		local cx, cz = (s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2
		local column = math.clamp(math.round(cx / Pitch + (N + 1) / 2), 1, N)
		local row = math.clamp(math.round(cz / Pitch + (N + 1) / 2), 1, N)
		group = "Block" .. column .. "_" .. row
		if s.kind == "tower" then
			tower(s)
		elseif s.kind == "dealer" then
			hall(s, { 214, 216, 220 }, { 255, 90, 20 }, 1)
			sign(cx, Y + s.height + 8, s.z1 + 8, 110, 11, "OUTLAW MOTORS", { 255, 110, 30 })
			box(cx, Y, s.z1 + 44, 150, 0.4, 66, { 84, 85, 88 }, "Asphalt")
		elseif s.kind == "service" then
			hall(s, { 120, 122, 126 }, { 40, 140, 255 }, 2)
			sign(cx, Y + s.height + 7, s.z1 + 8, 84, 10, "WORKSHOP", { 60, 160, 255 })
			box(cx, Y, s.z1 + 44, 130, 0.4, 66, { 84, 85, 88 }, "Asphalt")
			for i = -2, 2, 2 do
				box(cx + i * 22, Y + 2, cz - 20, 9, 3, 22, { 200, 40, 40 }, "Metal")
				box(cx + i * 22, Y + 6, s.z0 + 5, 26, 10, 4, { 60, 64, 72 }, "Metal")
			end
			for k = 0, 5 do
				put("Cylinder", V(1.8, 7, 7), C(s.x0 + 8, Y + 1.2 + k * 1.8, cz + 20) * A(0, 0, rad(90)), { 26, 26, 28 }, "Rubber")
			end
		elseif s.kind == "police" then
			local w, d, h = s.x1 - s.x0, s.z1 - s.z0, s.height
			box(cx, Y + h / 2, cz, w - 2, h, d - 2, { 44, 60, 78 }, "Glass", { reflect = 0.15 })
			for f = 0, 3 do
				box(cx, Y + 3 + f * 14, cz, w, 6, d, { 214, 216, 220 }, "Concrete")
			end
			for i = 0, 8 do
				for _, z in { s.z0, s.z1 } do
					box(s.x0 + w * i / 8, Y + h / 2, z, 3, h, 1.6, { 196, 198, 204 }, "Concrete")
				end
			end
			box(cx, Y + h + 1, cz, w + 3, 2, d + 3, { 30, 44, 84 }, "Metal")
			put("Cylinder", V(0.6, 44, 44), C(cx, Y + h + 2.2, cz) * A(0, 0, rad(90)), { 60, 62, 66 }, "Concrete")
			box(cx - 6, Y + h + 2.6, cz, 2.4, 0.2, 18, WHITE, nil, soft)
			box(cx + 6, Y + h + 2.6, cz, 2.4, 0.2, 18, WHITE, nil, soft)
			box(cx, Y + h + 2.6, cz, 10, 0.2, 2.4, WHITE, nil, soft)
			sign(cx, Y + 18, s.z1 + 1.6, 60, 9, "POLICE", { 90, 160, 255 })
			box(cx - w / 2 - 0.4, Y + h - 3, cz, 1, 2, d, { 40, 90, 255 }, "Neon", soft)
			box(cx + w / 2 + 0.4, Y + h - 3, cz, 1, 2, d, { 255, 40, 50 }, "Neon", soft)
			for k = -2, 2 do
				if k ~= 0 then
					add({ car = "police", cframe = C(cx + k * 26, Y, s.z1 + 30), paint = 0 }, group)
				end
			end
		end
	end

	-- Gate of the offroad park
	group = "Park"
	for s = -1, 1, 2 do
		pole(P.x0 - 4, 0, s * 40, 30, 3, { 110, 80, 54 }, "Wood")
		for k = 1, 5 do
			local seed = CityMap.noise(k * 9, s)
			tree(P.x0 + 10, CityMap.height(P.x0 + 10, s * (50 + k * 58)) , s * (50 + k * 58), seed, false)
		end
	end
	box(P.x0 - 4, 27, 0, 2, 9, 84, { 34, 28, 24 }, "Wood", { text = "OFFROAD PARK", textColor = { 255, 190, 60 }, face = "Left" })
	for k = 1, 70 do
		local x = P.x0 + 30 + CityMap.noise(k, 3) * 680
		local z = -340 + CityMap.noise(k, 8) * 680
		if math.abs(z) > 60 then
			tree(x, CityMap.height(x, z) - 0.4, z, CityMap.noise(k, 5), false)
		end
	end
end

return CityParts
