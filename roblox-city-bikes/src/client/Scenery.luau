-- The living city: trees, parked cars, traffic, police, dealership floor, street lights and the time of day.
-- All of it is drawn in each player's own game, so it costs the server nothing.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local CityMap = require(Shared.CityMap)
local CityParts = require(Shared.CityParts)
local Bikes = require(Shared.Bikes)
local Officer = require(Shared.Officer)
local Rig = require(script.Parent.Rig)

local Scenery = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local STUDS = Config.StudsPerKmh
local PAINTS = { rgb(176, 30, 34), rgb(28, 60, 130), rgb(224, 226, 230), rgb(30, 31, 35), rgb(128, 132, 138), rgb(196, 150, 60), rgb(38, 84, 62), rgb(210, 96, 30), rgb(88, 110, 140) }
local MODELS = { "sedan", "suv", "hatch" }

local folder = Instance.new("Folder")
folder.Name = "Scenery"
folder.Parent = workspace
Scenery.folder = folder

-- Things standing still: made when the player comes near, put away when far ---------------------------------
local still = {} -- { x, z, range, make, model }
local function collect()
	CityParts.build(function(piece)
		local frame = piece.cframe
		if piece.tree then
			local tint = if piece.tree == "palm" then rgb(84 + piece.tint * 20, 128, 54) else rgb(62 + piece.tint * 40, 104 + piece.tint * 22, 40 + piece.tint * 12)
			table.insert(still, { x = frame.Position.X, z = frame.Position.Z, range = 620, key = piece.tree, make = function()
				return Bikes.statue(piece.tree, frame, nil, { leaf = tint }, piece.scale)
			end })
		elseif piece.car then
			local key = (if piece.car == "police" then "police" else MODELS[piece.car]) .. "_still"
			local colors = if piece.car == "police" then nil else { body = PAINTS[math.floor(piece.paint * 7001) % #PAINTS + 1] }
			table.insert(still, { x = frame.Position.X, z = frame.Position.Z, range = 480, key = key, make = function()
				return Bikes.statue(key, frame, nil, colors)
			end })
		end
	end)
end

local place = V(CityMap.Spawn.x, 0, CityMap.Spawn.z)
local function standing()
	while true do
		local clock = os.clock()
		for _, item in still do
			local distance = math.sqrt((item.x - place.X) ^ 2 + (item.z - place.Z) ^ 2)
			if distance < item.range and not item.model then
				item.model = item.make()
				item.model.Parent = folder
			elseif distance > item.range + 120 and item.model then
				item.model:Destroy()
				item.model = nil
			end
			if os.clock() - clock > 0.003 then
				task.wait()
				clock = os.clock()
			end
		end
		task.wait(0.7)
	end
end

-- Dealership floor: every vehicle with its name and price -------------------------------------------------------
local tags = {}
local function showroom()
	local hall
	for _, solid in CityMap.Solids do
		if solid.kind == "dealer" then
			hall = solid
		end
	end
	local order = table.clone(Config.Vehicles)
	table.sort(order, function(a, b)
		return a.price < b.price
	end)
	local columns, rows = 7, 3
	for index, item in order do
		local column, row = (index - 1) % columns, (index - 1) // columns
		local x = hall.x0 + (hall.x1 - hall.x0) * (column + 0.5) / columns
		local z = hall.z1 - 20 - row * 30
		local frame = C(x, 1.35, z) * A(0, math.rad(215), 0)
		local stand = Instance.new("Part")
		stand.Shape = Enum.PartType.Cylinder
		stand.Size = V(0.5, 13, 13)
		stand.CFrame = C(x, 1.1, z) * A(0, 0, math.rad(90))
		stand.Color = rgb(38, 40, 46)
		stand.Material = Enum.Material.SmoothPlastic
		stand.Reflectance = 0.1
		stand.Anchored, stand.CanTouch, stand.CanQuery = true, false, false
		stand.Parent = folder
		local info = Bikes.info(item.key)
		local model = Bikes.statue(item.key, frame * C(0, 0, -(info.front.Z + info.rear.Z) / 2), folder, Bikes.colors(item.key))
		model.Name = "Show_" .. item.key
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(8, 2.4)
		gui.StudsOffsetWorldSpace = V(0, 6.6, 0)
		gui.MaxDistance = 110
		gui.LightInfluence = 0
		gui.Adornee = stand
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.4
		label.Parent = gui
		gui.Parent = stand
		tags[item.key] = label
		Scenery.owned(Scenery.profile)
		task.wait()
	end
end

function Scenery.owned(profile)
	Scenery.profile = profile
	for key, label in tags do
		local item = Logic.vehicles[key]
		local own = profile and profile.vehicles[key]
		label.Text = item.name .. "\n" .. (if own then "YOURS" elseif item.price == 0 then "FREE" else "$" .. Logic.commas(item.price))
		label.TextColor3 = if own then rgb(120, 230, 140) elseif profile and profile.cash >= item.price then rgb(255, 205, 90) else rgb(235, 235, 240)
	end
end

-- Things that move: a model kept as a list of parts, all set at once ---------------------------------------------------
local function mover(key, colors)
	local model = Bikes.statue(key, C(0, -500, 0), folder, colors)
	local parts, offsets, groups = {}, {}, {}
	local inverse = C(0, -500, 0):Inverse()
	local pieces = Bikes.template(key)
	local index = 0
	for _, piece in pieces do
		if Bikes.shows(piece, Bikes.info(key)) then
			index += 1
			local part = model:GetChildren()[index]
			table.insert(parts, part)
			table.insert(offsets, inverse * part.CFrame)
			table.insert(groups, piece.group)
		end
	end
	return { model = model, parts = parts, offsets = offsets, groups = groups, key = key, spin = 0 }
end

local allParts, allFrames = {}, {}
local function lay(item, frame, turns)
	for index, part in item.parts do
		local turn = turns and turns[item.groups[index]]
		table.insert(allParts, part)
		table.insert(allFrames, frame * (if turn then turn * item.offsets[index] else item.offsets[index]))
	end
end

-- Turning wheels around their own middle
local hubs = {}
local function wheels(item, spin)
	local key = item.key
	local list = hubs[key]
	if not list then
		list = {}
		for _, piece in Bikes.template(key) do
			if piece.zone == "rubber" and piece.group ~= "body" and piece.group ~= "fork" then
				list[piece.group] = piece.offset.Position
			end
		end
		hubs[key] = list
	end
	local turns = {}
	for group, hub in list do
		turns[group] = C(hub) * A(spin, 0, 0) * C(-hub)
	end
	return turns
end

local traffic = {}
local function makeTraffic()
	for index = 1, Config.TrafficCars do
		traffic[index] = mover(MODELS[index % 3 + 1], { body = PAINTS[index * 5 % #PAINTS + 1] })
		task.wait()
	end
end

-- Cars near the bike, for the crash check: { x, z, heading, speed, police }
Scenery.cars = {}

local units, pool = {}, { car = {}, bike = {}, heli = {} }
local KEYS = { "car", "bike", "heli" }
local MESH = { car = "police", bike = "policebike", heli = "heli" }
Scenery.units = units
-- The officer of a unit: sits on the bike, or gets out and runs after a rider who fell
local seated
local function makeOfficer()
	local officer = mover("officer", Bikes.colors("officer"))
	seated = seated or Officer.ride(Bikes.info("policebike"), 0, 0)
	return officer
end

local function newUnit(kind)
	local spare = table.remove(pool[kind])
	if spare then
		return spare
	end
	local item = mover(MESH[kind], if kind == "bike" then Bikes.colors("policebike") else nil)
	local core = Rig.hidden("Core")
	core.Anchored = true
	core.Parent = item.model
	item.core = core
	item.siren = Rig.sound(core, if kind == "heli" then "heli" else "siren", nil, if kind == "heli" then 0.5 else 0.35)
	item.siren.Looped = true
	if kind ~= "heli" then
		item.officer = makeOfficer()
	end
	item.red, item.blue = Instance.new("PointLight"), Instance.new("PointLight")
	for light, tone in { [item.red] = rgb(255, 30, 40), [item.blue] = rgb(40, 80, 255) } do
		light.Color, light.Range, light.Brightness, light.Enabled = tone, 26, 4, false
		light.Parent = core
	end
	if kind == "heli" then
		local lamp = Instance.new("SpotLight")
		lamp.Range, lamp.Angle, lamp.Brightness, lamp.Face, lamp.Color = 60, 26, 8, Enum.NormalId.Front, rgb(235, 242, 255)
		local beam = Rig.hidden("Beam", V(1, 14, 14))
		beam.Anchored = true
		beam.Shape = Enum.PartType.Cylinder
		beam.Material = Enum.Material.Neon
		beam.Color = rgb(220, 235, 255)
		beam.Parent = item.model
		local eye = Rig.hidden("Eye")
		eye.Anchored = true
		eye.Parent = item.model
		lamp.Range = 60
		lamp.Parent = eye
		-- A light on the ground: lamps reach 60 studs, the helicopter flies higher
		local spot = Instance.new("SpotLight")
		spot.Range, spot.Angle, spot.Brightness, spot.Face, spot.Color, spot.Shadows = 60, 38, 10, Enum.NormalId.Front, lamp.Color, true
		local low = Rig.hidden("Low")
		low.Anchored = true
		low.Parent = item.model
		spot.Parent = low
		item.beam, item.eye, item.low = beam, eye, low
	end
	return item
end

local waiting, gone = {}, {}
function Scenery.police(data, now)
	local seen = {}
	for index = 0, buffer.len(data) // 16 - 1 do
		local at = index * 16
		local id = buffer.readu16(data, at)
		local kind = KEYS[buffer.readu8(data, at + 2)]
		seen[id] = true
		local x, y, z = buffer.readi16(data, at + 4) / 8, buffer.readi16(data, at + 6) / 8, buffer.readi16(data, at + 8) / 8
		local heading = buffer.readi16(data, at + 10) / 10000
		local flags = buffer.readu8(data, at + 3)
		local ox, oz = buffer.readi16(data, at + 12) / 8, buffer.readi16(data, at + 14) / 8
		local unit = units[id]
		if not unit and not waiting[id] then
			waiting[id] = true
			task.spawn(function()
				local item = newUnit(kind)
				waiting[id] = nil
				if units[id] then
					table.insert(pool[kind], item)
				else
					units[id] = { item = item, kind = kind, x = x, y = y, z = z, heading = heading, fx = x, fy = y, fz = z, fh = heading, speed = 0, at = now, seen = now, ox = ox, oz = oz, step = 0, stride = 0, grab = 0 }
				end
			end)
		elseif unit then
			unit.fx, unit.fy, unit.fz, unit.fh = unit.x, unit.y, unit.z, unit.heading
			unit.tx, unit.ty, unit.tz, unit.th = x, y, z, heading
			unit.at, unit.seen = now, now
			unit.chase = bit32.btest(flags, 1)
			local out = bit32.btest(flags, 2)
			if out and not unit.out then
				unit.ox, unit.oz, unit.facing, unit.stand = ox, oz, heading, nil
			end
			unit.out = out
			unit.fox, unit.foz, unit.tox, unit.toz = unit.ox, unit.oz, ox, oz
		end
	end
	for id, unit in units do
		if not seen[id] and now - unit.seen > 0.6 then
			units[id] = nil
			gone[unit.item] = true
			unit.item.red.Enabled, unit.item.blue.Enabled = false, false
			unit.item.siren.Playing = false
			table.insert(pool[unit.kind], unit.item)
		end
	end
end

local floorRay = RaycastParams.new()
floorRay.CollisionGroup = "Bike"
floorRay.RespectCanCollide = true

local function floorAt(x, y, z)
	local hit = workspace:Raycast(V(x, y + 24, z), V(0, -60, 0), floorRay)
	return if hit then hit.Position.Y else CityMap.height(x, z)
end

-- frame: where the vehicle stands
local function drawOfficer(unit, frame, dt, now, target)
	local officer = unit.item.officer
	if not unit.out then
		if unit.kind == "bike" then
			lay(officer, frame, seated)
		elseif not officer.away then
			lay(officer, C(0, -500, 0))
		end
		officer.away = unit.kind ~= "bike"
		return
	end
	officer.away = false
	local x, z = unit.ox, unit.oz
	if unit.tox then
		local part = math.min(1.4, (now - unit.at) / 0.1)
		x, z = unit.fox + (unit.tox - unit.fox) * part, unit.foz + (unit.toz - unit.foz) * part
	end
	local dx, dz = x - unit.ox, z - unit.oz
	unit.ox, unit.oz = x, z
	local pace = math.min(24, math.sqrt(dx * dx + dz * dz) / math.max(dt, 0.001))
	unit.stride += (pace - unit.stride) * math.min(1, dt * 8)
	unit.step += unit.stride * dt / 1.25
	local tx, tz = if target then target.X - x else 0, if target then target.Z - z else 0
	local distance = math.sqrt(tx * tx + tz * tz)
	local goal = unit.facing or unit.heading
	if unit.stride > 1.5 and dx * dx + dz * dz > 1e-5 then
		goal = math.atan2(-dx, -dz)
	elseif unit.chase and distance > 0.5 and distance < 40 then
		goal = math.atan2(-tx, -tz)
	end
	local delta = (goal - (unit.facing or goal) + math.pi) % (2 * math.pi) - math.pi
	unit.facing = (unit.facing or goal) + delta * math.min(1, dt * 9)
	local reach = if unit.chase and distance < 8 then 1 else 0
	unit.grab += (reach - unit.grab) * math.min(1, dt * 7)
	if not unit.standAt or now - unit.standAt > 0.12 then
		unit.standAt = now
		unit.standFloor = floorAt(x, 0, z)
	end
	unit.stand = (unit.stand or unit.standFloor) + (unit.standFloor - (unit.stand or unit.standFloor)) * math.min(1, dt * 12)
	lay(officer, C(x, unit.stand, z) * A(0, unit.facing, 0), Officer.run(unit.step, unit.stride, unit.grab))
end

Scenery.pace = 1 -- slower than 1 while the player is being arrested
local lag = 0
function Scenery.move(dt, now, eye, target)
	place = eye
	table.clear(allParts)
	table.clear(allFrames)
	for item in gone do
		lay(item, C(0, -500, 0))
		if item.officer then
			lay(item.officer, C(0, -500, 0))
			item.officer.away = true
		end
	end
	table.clear(gone)
	-- Slow motion: the traffic falls behind the clock of the server and catches up when it is over
	lag = if Scenery.pace < 1 then lag + dt * (1 - Scenery.pace) else 0
	dt *= Scenery.pace
	table.clear(Scenery.cars)
	local speed = Config.TrafficSpeed * STUDS
	local server = workspace:GetServerTimeNow() - lag
	for index = 1, Config.TrafficCars do
		local x, z, turn = CityMap.trafficPlace(index, server, speed)
		table.insert(Scenery.cars, { x = x, z = z, dx = math.cos(turn), dz = math.sin(turn), speed = speed })
		local item = traffic[index]
		if item then
			local far = (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 > 750 ^ 2
			if not far then
				item.spin -= speed * dt / 1.35
				lay(item, C(x, 0, z) * A(0, -turn - math.pi / 2, 0), wheels(item, item.spin))
				item.away = false
			elseif not item.away then
				item.away = true
				lay(item, C(0, -500, 0))
			end
		end
	end
	local flash = math.floor(now * 5) % 2 == 0
	for _, unit in units do
		if unit.tx then
			local part = math.min(1.4, (now - unit.at) / 0.1)
			unit.x, unit.y, unit.z = unit.fx + (unit.tx - unit.fx) * part, unit.fy + (unit.ty - unit.fy) * part, unit.fz + (unit.tz - unit.fz) * part
			local delta = (unit.th - unit.fh + math.pi) % (2 * math.pi) - math.pi
			unit.heading = unit.fh + delta * math.min(1, part)
			unit.speed = math.sqrt((unit.tx - unit.fx) ^ 2 + (unit.tz - unit.fz) ^ 2) / 0.1
		end
		local item = unit.item
		if unit.kind == "heli" then
			local frame = C(unit.x, unit.y, unit.z) * A(0, unit.heading, 0) * A(math.rad(-7), 0, 0)
			item.spin += dt * 24
			if not item.pivots then
				-- The big rotor turns around its mast, the small one around its hub
				item.pivots = {}
				for index, group in item.groups do
					if group ~= "body" and not item.pivots[group] then
						item.pivots[group] = item.offsets[index].Position
					end
				end
			end
			local turns = {}
			for group, hub in item.pivots do
				turns[group] = C(hub) * (if group == "rotor" then A(0, item.spin, 0) else A(item.spin, 0, 0)) * C(-hub)
			end
			lay(item, frame, turns)
			item.core.CFrame = frame
			local goal = target or V(unit.x, 0, unit.z)
			local from = V(unit.x, unit.y - 2, unit.z)
			local way = goal - from
			local on = unit.chase == true and way.Magnitude > 4
			item.beam.Transparency = if on and Rig.night > 0.25 then 0.94 else 1
			if on then
				local length = math.min(way.Magnitude, 240)
				item.beam.Size = V(length, 9, 9)
				item.beam.CFrame = CFrame.lookAt(from + way.Unit * length / 2, goal) * A(0, math.pi / 2, 0)
				item.low.CFrame = CFrame.lookAt(goal - way.Unit * 34, goal)
			end
			item.low.SpotLight.Enabled = on and Rig.night > 0.15
			item.eye.CFrame = CFrame.lookAt(from, goal)
			item.eye.SpotLight.Enabled = on
		else
			-- Hills and curbs
			if not unit.floorAt or now - unit.floorAt > 0.12 then
				unit.floorAt = now
				unit.floor = floorAt(unit.x, unit.y, unit.z)
			end
			unit.level = (unit.level or unit.floor) + (unit.floor - (unit.level or unit.floor)) * math.min(1, dt * 12)
			local frame = C(unit.x, unit.level, unit.z) * A(0, unit.heading, 0)
			item.spin -= unit.speed * dt / 1.35
			local turns = wheels(item, item.spin)
			if unit.kind == "bike" then
				local middle = Bikes.info("policebike").front.Z / 2
				local delta = if unit.th then (unit.th - unit.fh + math.pi) % (2 * math.pi) - math.pi else 0
				unit.lean = (unit.lean or 0) + (math.clamp(delta * unit.speed * 0.1, -0.6, 0.6) - (unit.lean or 0)) * math.min(1, dt * 6)
				-- Parked on its stand
				frame *= A(0, 0, if unit.out then 0.16 else unit.lean) * C(0, 0, -middle)
			end
			lay(item, frame, turns)
			drawOfficer(unit, frame, dt, now, target)
			item.core.CFrame = frame * C(0, 6, 0)
			table.insert(Scenery.cars, { x = unit.x, z = unit.z, dx = -math.sin(unit.heading), dz = -math.cos(unit.heading), speed = unit.speed, police = true, bike = unit.kind == "bike" })
		end
		local loud = unit.chase == true
		item.red.Enabled, item.blue.Enabled = loud and flash, loud and not flash
		if item.siren.SoundId ~= "" then
			local play = loud or unit.kind == "heli"
			if item.siren.Playing ~= play then
				item.siren.Playing = play
			end
		end
	end
	if #allParts > 0 then
		workspace:BulkMoveTo(allParts, allFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Day and night --------------------------------------------------------------------------------------------------------
local lampLights = {}
local function lampOn(part)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle, light.Range, light.Brightness = 130, 44, 1.6
	light.Color = rgb(255, 214, 150)
	light.Enabled = Rig.night > 0.3
	light.Parent = part
	lampLights[part] = light
	part.Material = if Rig.night > 0.3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
end
local signals = {}
local function watch(tag, added, removed)
	for _, item in CollectionService:GetTagged(tag) do
		added(item)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
end

local dark = false
local since = 10
local shown = ""
function Scenery.time(dt)
	since += dt
	if since < 0.25 then
		return
	end
	since = 0
	local now = workspace:GetServerTimeNow()
	-- Every server starts in the morning, and most of the round is day
	local day = Config.DayShare
	local start = (Config.StartHour - 6.4) / 12 * day
	local part = ((now - (workspace:GetAttribute("DayStart") or now)) / Config.DaySeconds + start) % 1
	local hour = if part < day then 6.4 + part / day * 12 else 18.4 + (part - day) / (1 - day) * 12
	Lighting.ClockTime = hour % 24
	local sun = math.sin((hour - 6) / 12 * math.pi)
	Rig.night = math.clamp(0.5 - sun * 3, 0, 1)
	Lighting.Brightness = 3 - 1.1 * Rig.night
	Lighting.OutdoorAmbient = rgb(158, 162, 170):Lerp(rgb(104, 112, 140), Rig.night)
	Lighting.Ambient = rgb(118, 120, 126):Lerp(rgb(84, 90, 110), Rig.night)
	local night = Rig.night > 0.3
	if night ~= dark then
		dark = night
		for lamp, light in lampLights do
			light.Enabled = night
			lamp.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	-- Traffic lights: both directions take turns
	local phase = now % 24
	local ns = if phase < 10 then "Green" elseif phase < 12 then "Yellow" else "Red"
	local ew = if phase < 12 then "Red" elseif phase < 22 then "Green" else "Yellow"
	if ns .. ew ~= shown then
		shown = ns .. ew
		for bulb, way in signals do
			Scenery.bulb(bulb, way, ns, ew)
		end
	end
end
local BULB = { Red = rgb(255, 50, 40), Yellow = rgb(255, 190, 40), Green = rgb(60, 235, 110) }
function Scenery.bulb(part, way, ns, ew)
	local on = (way.axis == "NS" and ns or ew) == way.name
	part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = if on then BULB[way.name] else BULB[way.name]:Lerp(Color3.new(0, 0, 0), 0.8)
end

function Scenery.start()
	watch("Lamp", lampOn, function(part)
		lampLights[part] = nil
	end)
	for _, axis in { "NS", "EW" } do
		for name in BULB do
			watch("Signal" .. axis .. name, function(part)
				signals[part] = { axis = axis, name = name }
				Scenery.bulb(part, signals[part], string.match(shown, "^(%u%l+)") or "Red", string.match(shown, "(%u%l+)$") or "Green")
			end, function(part)
				signals[part] = nil
			end)
		end
	end
	collect()
	task.spawn(function()
		showroom()
		makeTraffic()
	end)
	task.spawn(standing)
end

return Scenery
