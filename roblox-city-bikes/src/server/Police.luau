-- Police: patrols, chases, helicopters. Units are only numbers here; every player's game draws them from the feed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic)
local CityMap = require(ReplicatedStorage.Shared.CityMap)

local Police = {}
local P = Config.Police
local STUDS = Config.StudsPerKmh
Police.KINDS = { car = 1, bike = 2, heli = 3 }

local units = {}
Police.units = units
local nextId = 0
local random = Random.new()

local function newUnit(kind, x, z, mode)
	nextId = nextId % 60000 + 1
	local unit = { id = nextId, kind = kind, x = x, z = z, y = 0, heading = random:NextNumber(-math.pi, math.pi), speed = 0, mode = mode, age = 0, slot = 0 }
	table.insert(units, unit)
	return unit
end

local function turnTo(unit, x, z, rate, dt)
	local wanted = math.atan2(-(x - unit.x), -(z - unit.z)) -- the same as the Y turn of a CFrame that looks there
	local delta = (wanted - unit.heading + math.pi) % (2 * math.pi) - math.pi
	local step = math.clamp(delta, -rate * dt, rate * dt)
	unit.heading += step
	return math.abs(delta)
end

local function drive(unit, dt)
	unit.x -= math.sin(unit.heading) * unit.speed * dt
	unit.z -= math.cos(unit.heading) * unit.speed * dt
end

local function patrolGoal(unit)
	local i, j = unit.i, unit.j
	local options = {}
	for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local a, b = i + way[1], j + way[2]
		if a >= 0 and a <= CityMap.N and b >= 0 and b <= CityMap.N and not (a == unit.fromI and b == unit.fromJ) then
			table.insert(options, { a, b })
		end
	end
	local pick = options[random:NextInteger(1, #options)]
	unit.fromI, unit.fromJ, unit.i, unit.j = i, j, pick[1], pick[2]
end

local function newPatrol(kind, away)
	local unit
	for _ = 1, 20 do
		local i, j = random:NextInteger(0, CityMap.N), random:NextInteger(0, CityMap.N)
		local x, z = CityMap.crossing(i, j)
		if not away or (x - away.x) ^ 2 + (z - away.z) ^ 2 > 500 ^ 2 then
			unit = newUnit(kind, x, z, "patrol")
			unit.i, unit.j, unit.fromI, unit.fromJ = i, j, i, j
			break
		end
	end
	if not unit then
		local x, z = CityMap.crossing(0, 0)
		unit = newUnit(kind, x, z, "patrol")
		unit.i, unit.j, unit.fromI, unit.fromJ = 0, 0, 0, 0
	end
	patrolGoal(unit)
	return unit
end

local function stepPatrol(unit, dt)
	local gx, gz = CityMap.crossing(unit.i, unit.j)
	local fx, fz = CityMap.crossing(unit.fromI, unit.fromJ)
	local dx, dz = gx - fx, gz - fz
	local long = math.max(1, math.sqrt(dx * dx + dz * dz))
	-- Keep to the right lane
	local px, pz = -dz / long * 9, dx / long * 9
	if (gx - unit.x) ^ 2 + (gz - unit.z) ^ 2 < 24 ^ 2 then
		patrolGoal(unit)
		return
	end
	local off = turnTo(unit, gx + px, gz + pz, 2.2, dt)
	unit.speed += (Config.TrafficSpeed * STUDS * (if off > 0.7 then 0.45 else 1.1) - unit.speed) * math.min(1, dt * 2)
	drive(unit, dt)
end

-- Officers on foot ---------------------------------------------------------------------------------
-- unit.out = { x, z, heading, speed } while the officer is out of the vehicle

local function walk(out, x, z, speed, dt)
	local dx, dz = x - out.x, z - out.z
	local distance = math.sqrt(dx * dx + dz * dz)
	out.speed += (speed - out.speed) * math.min(1, dt * 5)
	if distance < 0.1 then
		return distance
	end
	out.heading = math.atan2(-dx, -dz)
	local step = math.min(distance, out.speed * dt)
	-- Slides along the walls of buildings
	local function wall(px, pz)
		for _, s in CityMap.Solids do
			if s.kind ~= "dealer" and s.kind ~= "service" and CityMap.inside(s, px, pz, 1.5) then
				return s
			end
		end
		return nil
	end
	local mx, mz = dx / distance * step, dz / distance * step
	local s = wall(out.x + mx, out.z + mz)
	if not s or wall(out.x, out.z) then
		out.x += mx
		out.z += mz
		return distance
	end
	-- Split the step along the two walls of this building and take the way that is open
	local a, b = mx * s.cos - mz * s.sin, mx * s.sin + mz * s.cos
	local ax, az = (if a >= 0 then step else -step) * s.cos, (if a >= 0 then -step else step) * s.sin
	local bx, bz = (if b >= 0 then step else -step) * s.sin, (if b >= 0 then step else -step) * s.cos
	if math.abs(a) > 0.02 and not wall(out.x + ax, out.z + az) then
		out.x += ax
		out.z += az
	elseif not wall(out.x + bx, out.z + bz) then
		out.x += bx
		out.z += bz
	end
	return distance
end

-- Back to the vehicle. Returns true while the officer is still on the way.
local function goBack(unit, dt)
	local out = unit.out
	if not out then
		return false
	end
	unit.speed = 0
	unit.back = (unit.back or 0) + dt
	local distance = walk(out, unit.x, unit.z, P.RunSpeed, dt)
	if distance < 5 or unit.back > 3 then
		unit.out, unit.back, unit.door = nil, nil, 0
		return false
	end
	return true
end

-- The rider is on foot: stop close by, get out and run. Returns true when the vehicle must not drive.
local function chaseOnFoot(unit, target, dt)
	local distance = math.sqrt((target.x - unit.x) ^ 2 + (target.z - unit.z) ^ 2)
	local out = unit.out
	if out then
		local far = math.sqrt((target.x - out.x) ^ 2 + (target.z - out.z) ^ 2)
		if far > 170 then
			unit.leaving = true
		end
		if unit.leaving then
			if goBack(unit, dt) then
				return true
			end
			unit.leaving = nil
			return false
		end
		unit.speed, unit.back = 0, nil
		-- Everybody comes from another side
		local ring = if target.grab then 0 else 5
		local angle = unit.slot * 2.4
		walk(out, target.x + math.cos(angle) * ring, target.z + math.sin(angle) * ring, P.RunSpeed, dt)
		return true
	end
	local near = distance < P.DropRange and not CityMap.blocked(unit.x, unit.z, target.x, target.z, 0)
	if not near then
		unit.door = 0
		return false
	end
	unit.speed = math.max(0, unit.speed - 90 * dt)
	drive(unit, dt)
	if unit.speed < 2 then
		unit.speed = 0
		unit.door = (unit.door or 0) + dt
		if unit.door > 0.5 then
			-- Out through the left door, or off the bike
			local side = if unit.kind == "bike" then 2.2 else 5
			unit.out = { x = unit.x - math.cos(unit.heading) * side, z = unit.z + math.sin(unit.heading) * side, heading = unit.heading, speed = 0 }
		end
	end
	return true
end

-- The park has one gate; everything else is open street
local function toward(unit, x, z)
	local inside, wanted = CityMap.inPark(unit.x, unit.z) or unit.x > CityMap.East, CityMap.inPark(x, z) or x > CityMap.East
	if inside ~= wanted then
		local gate = CityMap.East + (if wanted then 30 else -30)
		if math.abs(unit.z) > 34 and not inside then
			local gx, gz = CityMap.route(unit.x, unit.z, CityMap.East - 40, 0)
			return gx, gz
		end
		return gate, 0
	end
	if inside then
		return x, z
	end
	return CityMap.route(unit.x, unit.z, x, z)
end

local function stepChaser(unit, target, dt)
	local dx, dz = target.x - unit.x, target.z - unit.z
	local distance = math.sqrt(dx * dx + dz * dz)
	local stars = math.max(1, target.chase.stars)
	if unit.kind == "heli" then
		-- Circles over the rider
		local angle = os.clock() * 0.35 + unit.slot * math.pi
		local gx, gz = target.x + math.cos(angle) * 46, target.z + math.sin(angle) * 46
		local fx, fz = gx - unit.x, gz - unit.z
		local far = math.sqrt(fx * fx + fz * fz)
		local limit = math.max(130, target.speed * 1.15 + 20)
		local move = math.min(limit, far * 1.6) * dt
		if far > 1 then
			unit.x += fx / far * move
			unit.z += fz / far * move
		end
		local tall = 0
		for _, s in CityMap.Solids do
			if CityMap.inside(s, unit.x, unit.z, 30) then
				tall = math.max(tall, s.height + 24)
			end
		end
		unit.y += (math.max(target.y + 66, tall) - unit.y) * math.min(1, dt * 1.6)
		turnTo(unit, target.x, target.z, 1.8, dt)
		return distance
	end
	if target.foot then
		if chaseOnFoot(unit, target, dt) then
			return distance
		end
	elseif goBack(unit, dt) then
		return distance
	end
	-- Each unit aims at its own place next to the rider, so they surround and do not pile up
	local side = (unit.slot % 2 * 2 - 1) * (5 + 2 * (unit.slot // 2))
	local ahead = math.min(60, target.speed * 0.35)
	local tx = target.x + math.cos(target.heading) * side - math.sin(target.heading) * ahead * (if unit.slot == 1 then 1 else 0)
	local tz = target.z - math.sin(target.heading) * side - math.cos(target.heading) * ahead * (if unit.slot == 1 then 1 else 0)
	local gx, gz = toward(unit, tx, tz)
	local off = turnTo(unit, gx, gz, if unit.kind == "bike" then 4 else 3.2, dt)
	local limit = (if unit.kind == "bike" then P.BikeSpeed else P.CarSpeed)[stars] * STUDS
	local wanted = limit
	if distance > 110 then
		wanted = math.clamp(target.speed * P.CatchUp, limit, limit * 1.25)
	elseif distance < 40 then
		wanted = math.min(limit, target.speed + (distance - 9) * 2.4)
	end
	wanted = math.max(0, wanted * (if off > 1.2 then 0.3 elseif off > 0.5 then 0.6 else 1))
	unit.speed += (wanted - unit.speed) * math.min(1, dt * (if wanted < unit.speed then 3.5 else 1.6))
	drive(unit, dt)
	return distance
end

local function separate()
	for a = 1, #units do
		local u = units[a]
		if u.kind ~= "heli" then
			for b = a + 1, #units do
				local w = units[b]
				if w.kind ~= "heli" then
					-- A parked vehicle stays where its officer left it
					local a1, b1 = if u.out then 0 else 1, if w.out then 0 else 1
					local dx, dz = w.x - u.x, w.z - u.z
					local distance = math.sqrt(dx * dx + dz * dz)
					if distance < 9 and distance > 0.01 then
						local push = (9 - distance) / 2 / distance
						u.x -= dx * push * a1
						u.z -= dz * push * a1
						w.x += dx * push * b1
						w.z += dz * push * b1
					end
				end
			end
		end
	end
end

local function remove(unit)
	local index = table.find(units, unit)
	if index then
		table.remove(units, index)
	end
end

-- Ends a chase: the units drive away. stay: seconds they stand around the rider first
function Police.release(target, stay)
	for _, unit in units do
		if unit.target == target then
			unit.target = nil
			unit.mode = "leave"
			unit.age = 0
			unit.stay = stay
		end
	end
	target.chase = nil
end

function Police.start(target, patrol)
	target.chase = { stars = 1, seen = 0, hidden = 0, bust = 0, top = 1 }
	if patrol then
		patrol.mode, patrol.target, patrol.slot = "chase", target, 1
	end
end

local function sees(unit, target)
	local range = if unit.kind == "heli" then P.LoseRange * 1.15 else P.LoseRange
	local from = unit.out or unit
	local dx, dz = target.x - from.x, target.z - from.z
	if dx * dx + dz * dz > range * range then
		return false
	end
	return unit.kind == "heli" or not CityMap.blocked(from.x, from.z, target.x, target.z, 0)
end

-- Sends as many units as the stars ask for, from crossings the rider does not see
local function reinforce(target)
	local want = P.Chase[math.clamp(target.chase.stars, 1, 5)]
	local have = { car = 0, bike = 0, heli = 0 }
	local slots = {}
	for _, unit in units do
		if unit.target == target then
			have[unit.kind] += 1
			slots[unit.slot] = true
		end
	end
	for kind, number in { car = want.cars, bike = want.bikes, heli = want.helis } do
		for _ = have[kind] + 1, number do
			local best, bx, bz = math.huge, 0, 0
			for i = 0, CityMap.N do
				for j = 0, CityMap.N do
					local x, z = CityMap.crossing(i, j)
					local distance = math.sqrt((x - target.x) ^ 2 + (z - target.z) ^ 2)
					local cost = math.abs(distance - 300) + random:NextNumber(0, 90)
					if not CityMap.blocked(x, z, target.x, target.z, 0) then
						cost += 150
					end
					if cost < best then
						best, bx, bz = cost, x, z
					end
				end
			end
			local unit = newUnit(kind, bx, bz, "chase")
			unit.target = target
			unit.y = if kind == "heli" then 180 else 0
			local slot = 1
			while slots[slot] do
				slot += 1
			end
			slots[slot] = true
			unit.slot = slot
			unit.heading = math.atan2(-(target.x - bx), -(target.z - bz))
			unit.speed = 40
		end
	end
end

-- targets: list of riders { x, y, z, heading, speed (studs/s), kmh, wild (doing something the police dislikes), level, chase,
-- foot (not on the bike), grab (on foot and can be caught) }
-- Returns events: { target, name, stars }
function Police.step(targets, dt)
	local events = {}
	local cars, bikes = 0, 0
	for index = #units, 1, -1 do
		local unit = units[index]
		unit.age += dt
		if unit.mode == "patrol" then
			if unit.kind == "car" then
				cars += 1
			else
				bikes += 1
			end
			stepPatrol(unit, dt)
		elseif unit.mode == "chase" then
			if unit.target and unit.target.chase then
				unit.distance = stepChaser(unit, unit.target, dt)
				-- A car lost far behind comes back from a nearer street
				if unit.distance > 700 then
					remove(unit)
				end
			else
				unit.mode, unit.target, unit.age = "leave", nil, 0
			end
		else
			if unit.stay and unit.stay > 0 then
				unit.stay -= dt
				unit.speed = 0
				if unit.out then
					unit.out.speed = 0
				end
			elseif unit.out then
				goBack(unit, dt)
			elseif unit.kind == "heli" then
				unit.y += 30 * dt
				unit.speed = 90
				drive(unit, dt)
			else
				if not unit.i then
					unit.i, unit.j = CityMap.nearestCrossing(unit.x, unit.z)
					unit.fromI, unit.fromJ = unit.i, unit.j
				end
				stepPatrol(unit, dt)
			end
			if unit.age > 14 then
				remove(unit)
			end
		end
	end
	if #targets > 0 then
		if cars < P.PatrolCars then
			newPatrol("car", targets[1])
		end
		if bikes < P.PatrolBikes then
			newPatrol("bike", targets[1])
		end
	end
	separate()

	for _, target in targets do
		local level = Logic.policeLevel(target.level)
		if not target.chase then
			-- Only a patrol that can see the rider starts a chase
			local patrol
			if target.wild and not target.safe then
				for _, unit in units do
					if unit.mode == "patrol" and (unit.x - target.x) ^ 2 + (unit.z - target.z) ^ 2 < P.SpotRange ^ 2 and sees(unit, target) then
						patrol = unit
						break
					end
				end
			end
			target.spot = if patrol then (target.spot or 0) + dt else math.max(0, (target.spot or 0) - dt)
			if patrol and target.spot >= P.SpotSeconds then
				target.spot = 0
				Police.start(target, patrol)
				table.insert(events, { target = target, name = "start", stars = 1 })
			end
		end
		local chase = target.chase
		if chase then
			local visible, close, caught = false, false, false
			for _, unit in units do
				if unit.target == target then
					visible = visible or sees(unit, target)
					close = close or (unit.kind ~= "heli" and not target.foot and (unit.x - target.x) ^ 2 + (unit.z - target.z) ^ 2 < P.BustRange ^ 2)
					local out = unit.out
					caught = caught or (out ~= nil and target.foot and target.grab and (out.x - target.x) ^ 2 + (out.z - target.z) ^ 2 < P.CatchRange ^ 2)
				end
			end
			chase.visible = visible
			local result = Logic.chaseStep(chase, visible, close, target.kmh, level.maxStars, dt)
			chase.top = math.max(chase.top, chase.stars)
			if caught then
				result = "busted"
			end
			if result == "escaped" or result == "busted" then
				table.insert(events, { target = target, name = result, stars = math.max(1, if result == "busted" then chase.stars else chase.top) })
				Police.release(target, if result == "busted" then P.BustedSeconds else nil)
			else
				if result then
					table.insert(events, { target = target, name = result, stars = chase.stars })
				end
				reinforce(target)
			end
		end
	end
	return events
end

-- Packs the units near a point: id, kind, flags (1 chasing, 2 officer on foot), x, y, z, heading, x and z of the officer.
-- 16 bytes each; one message to a player must stay under 900 bytes.
Police.UNIT = 16
function Police.pack(x, z)
	local near = {}
	for _, unit in units do
		if (unit.x - x) ^ 2 + (unit.z - z) ^ 2 < 1000 ^ 2 then
			table.insert(near, unit)
		end
	end
	if #near > 50 then
		table.sort(near, function(a, b)
			return (a.x - x) ^ 2 + (a.z - z) ^ 2 < (b.x - x) ^ 2 + (b.z - z) ^ 2
		end)
	end
	local count = math.min(#near, 50)
	local data = buffer.create(count * Police.UNIT)
	for index = 1, count do
		local unit, at = near[index], (index - 1) * Police.UNIT
		buffer.writeu16(data, at, unit.id)
		buffer.writeu8(data, at + 2, Police.KINDS[unit.kind])
		buffer.writeu8(data, at + 3, (if unit.mode == "chase" then 1 else 0) + (if unit.out then 2 else 0))
		buffer.writei16(data, at + 4, math.clamp(math.round(unit.x * 8), -32768, 32767))
		buffer.writei16(data, at + 6, math.clamp(math.round(unit.y * 8), -32768, 32767))
		buffer.writei16(data, at + 8, math.clamp(math.round(unit.z * 8), -32768, 32767))
		local heading = (unit.heading + math.pi) % (2 * math.pi) - math.pi
		buffer.writei16(data, at + 10, math.round(heading * 10000))
		local out = unit.out or unit
		buffer.writei16(data, at + 12, math.clamp(math.round(out.x * 8), -32768, 32767))
		buffer.writei16(data, at + 14, math.clamp(math.round(out.z * 8), -32768, 32767))
	end
	return data
end

return Police
