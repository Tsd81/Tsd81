-- Connects the rules to Roblox: bikes, money, shops, police, saves and purchases.
-- Players' games only send requests; every result is decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local AnalyticsService = game:GetService("AnalyticsService")
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local CityMap = require(Shared.CityMap)
local Bikes = require(Shared.Bikes)
local Pose = require(Shared.Pose)
local Body = require(Shared.Body)
local Profiles = require(script.Parent.Profiles)
local Police = require(script.Parent.Police)
local World = require(script.Parent.World)

local STUDS = Config.StudsPerKmh
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles

-- Collision groups: bikes and walking players touch the city but not each other
for _, name in { "Bike", "Rider", "Walker" } do
	PhysicsService:RegisterCollisionGroup(name)
end
PhysicsService:CollisionGroupSetCollidable("Bike", "Bike", false)
PhysicsService:CollisionGroupSetCollidable("Bike", "Rider", false)
PhysicsService:CollisionGroupSetCollidable("Bike", "Walker", false)
PhysicsService:CollisionGroupSetCollidable("Rider", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Rider", "Rider", false)
PhysicsService:CollisionGroupSetCollidable("Rider", "Walker", false)
PhysicsService:CollisionGroupSetCollidable("Walker", "Walker", false)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local item = Instance.new(class)
	item.Name = name
	item.Parent = remotes
	return item
end
local actionEvent = remote("RemoteEvent", "Action")
local profileEvent = remote("RemoteEvent", "Profile")
local noticeEvent = remote("RemoteEvent", "Notice")
local effectEvent = remote("RemoteEvent", "Effect")
local comboEvent = remote("UnreliableRemoteEvent", "Combo")
local policeEvent = remote("UnreliableRemoteEvent", "Police")
local bikesFolder = Instance.new("Folder")
bikesFolder.Name = "Bikes"
bikesFolder.Parent = workspace

World.build()

local sessions = {} -- [player] = { profile, passes, hull, weld, riding, combo, ... }
local passById, productById = {}, {}
for _, pass in Config.Passes do
	if pass.id ~= 0 then
		passById[pass.id] = pass
	end
end
for _, product in Config.Products do
	if product.id ~= 0 then
		productById[product.id] = product
	end
end

local FUNNEL = { "Joined", "First wheelie", "First combo paid", "First upgrade", "Second vehicle" }
local function funnel(player, step)
	local session = sessions[player]
	if session and not session.funnel[step] then
		session.funnel[step] = true
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL[step])
		end)
	end
end

local function notify(player, kind, text)
	noticeEvent:FireClient(player, kind, text)
end

local function sendProfile(player)
	local session = sessions[player]
	if not session then
		return
	end
	local profile = session.profile
	profileEvent:FireClient(player, {
		cash = profile.cash,
		best = profile.best,
		vehicles = profile.vehicles,
		current = profile.current,
		level = profile.level,
		assist = profile.assist,
		helmet = profile.helmet,
		outfit = profile.outfit,
		goggles = profile.goggles,
		gear = profile.gear,
		codes = profile.codes,
		passes = session.passes,
	})
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Cash.Value = profile.cash
		stats["Best Combo"].Value = profile.best
	end
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

-- Feet on the ground: controls and collisions of a walking player
local function onFeet(player)
	local character, root = player.Character, rootOf(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = "Walker"
			item.Massless = false
		end
	end
	root.Anchored = false
	humanoid.PlatformStand = false
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	return root
end

-- Where the player is: on the bike or on foot
local function placeOf(player)
	local session = sessions[player]
	if session and session.riding and session.hull then
		return session.hull.Position
	end
	local root = rootOf(player)
	return root and root.Position
end

local function near(player, spot, distance)
	local place = placeOf(player)
	return place ~= nil and (place.X - spot.x) ^ 2 + (place.Z - spot.z) ^ 2 <= distance * distance
end

-- Bikes ------------------------------------------------------------------------------------
local function hullRadius(key)
	return math.max(Bikes.info(key).rearRadius, 1.1)
end

local function describe(session)
	local profile, hull = session.profile, session.hull
	local own = profile.vehicles[profile.current]
	hull:SetAttribute("Paint", Bikes.writePaint(own.paint))
	hull:SetAttribute("Light", own.light)
	hull:SetAttribute("Tire", own.tire)
end

local function wear(player)
	local profile = sessions[player].profile
	player:SetAttribute("Helmet", profile.helmet)
	player:SetAttribute("Outfit", profile.outfit)
	player:SetAttribute("Goggles", profile.goggles)
end

local function setGroup(character, group, light)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = group
			item.Massless = light
		end
	end
end

local function clearBike(session)
	if session.hull then
		session.hull:Destroy()
	end
	session.hull, session.weld, session.riding = nil, nil, false
end

local function newHull(player, frame)
	local session = sessions[player]
	local key = session.profile.current
	local radius = hullRadius(key)
	local hull = Instance.new("Part")
	hull.Name = "Hull" .. player.UserId
	hull.Shape = Enum.PartType.Ball
	hull.Size = V(radius * 2, radius * 2, radius * 2)
	hull.Transparency = 1
	hull.CanTouch = false
	hull.CastShadow = false
	hull.CustomPhysicalProperties = PhysicalProperties.new(4, 0, 0, 100, 100)
	hull.CollisionGroup = "Bike"
	hull.RootPriority = 127
	hull.CFrame = frame
	local attachment = Instance.new("Attachment")
	attachment.Name = "Center"
	attachment.Parent = hull
	local align = Instance.new("AlignOrientation")
	align.Name = "Align"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = true
	align.CFrame = frame.Rotation
	align.Parent = hull
	hull:SetAttribute("Key", key)
	hull:SetAttribute("Owner", player.UserId)
	hull:SetAttribute("Trick", "")
	hull:SetAttribute("Down", false)
	hull:SetAttribute("Riding", false)
	session.hull = hull
	describe(session)
	hull.Parent = bikesFolder
	return hull
end

local function flat(frame)
	local look = frame.LookVector
	local yaw = if math.abs(look.X) + math.abs(look.Z) < 0.01 then 0 else math.atan2(-look.X, -look.Z)
	return C(frame.Position) * A(0, yaw, 0)
end

-- Height of the street or whatever is solid under a point
local floorRay = RaycastParams.new()
floorRay.CollisionGroup = "Bike"
floorRay.RespectCanCollide = true
local function onFloor(frame, radius)
	local at = frame.Position
	local hit = workspace:Raycast(at + V(0, 6, 0), V(0, -60, 0), floorRay)
	local y = if hit then hit.Position.Y else CityMap.height(at.X, at.Z)
	return C(at.X, y + radius + 0.05, at.Z) * frame.Rotation
end

local function sitDown(player, frame)
	local session = sessions[player]
	local character, root = player.Character, rootOf(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if session.hull and session.hull:GetAttribute("Key") ~= session.profile.current then
		clearBike(session)
	end
	local key = session.profile.current
	frame = onFloor(flat(frame), hullRadius(key))
	local hull = session.hull or newHull(player, frame)
	if session.weld then
		session.weld:Destroy()
	end
	hull.Anchored = false
	hull.AssemblyLinearVelocity = Vector3.zero
	hull.Align.CFrame = frame.Rotation
	hull.CFrame = frame
	local body = Body.read(character)
	humanoid.PlatformStand = true
	setGroup(character, "Rider", true)
	local weld = Instance.new("Weld")
	weld.Name = "Rider"
	weld.Part0, weld.Part1 = hull, root
	weld.C0 = Pose.root(Bikes.info(key), if body then body.measure.seat else Body.DefaultSeat)
	root.CFrame = frame * weld.C0
	weld.Parent = hull
	session.weld, session.riding, session.down = weld, true, false
	session.safe, session.safeAge = frame, 0
	session.last = nil
	hull:SetAttribute("Down", false)
	hull:SetAttribute("Trick", "")
	hull:SetAttribute("Riding", true)
	pcall(function()
		hull:SetNetworkOwner(player)
	end)
	effectEvent:FireClient(player, "ride", hull, frame)
	return true
end

local function standUp(player, speed)
	local session = sessions[player]
	local hull = session.hull
	if session.weld then
		session.weld:Destroy()
		session.weld = nil
	end
	session.riding = false
	session.combo = Logic.newCombo()
	local character, root = player.Character, rootOf(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if hull then
		hull:SetAttribute("Trick", "")
		hull:SetAttribute("Riding", false)
	end
	if root and humanoid then
		setGroup(character, "Walker", false)
		if not speed then
			onFeet(player)
			if hull then
				local frame = flat(hull.CFrame)
				root.CFrame = frame * C(-3.5, 2.4, 0)
				root.AssemblyLinearVelocity = Vector3.zero
				hull.Anchored = true
				hull.CFrame = onFloor(frame, hull.Size.Y / 2)
			end
		end
	end
end

-- Puts a player on foot at a place; the bike goes back to the garage (MENU takes it out again)
local function placeOnFoot(player, frame)
	local session = sessions[player]
	if session.riding then
		standUp(player)
	end
	clearBike(session)
	session.down, session.trick = false, ""
	session.combo = Logic.newCombo()
	local root = onFeet(player)
	if root then
		root.CFrame = onFloor(flat(frame), 3)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	effectEvent:FireClient(player, "walk")
end

local spots = 0
local function spawnFrame()
	spots = (spots + 1) % 8
	return C(CityMap.Spawn.x - 42 + spots * 12, 3, CityMap.Spawn.z) * A(0, math.pi, 0)
end

local function crash(player, reason)
	local session = sessions[player]
	if not session.riding or session.down then
		return
	end
	local hull = session.hull
	local velocity = hull.AssemblyLinearVelocity
	local lost = Logic.comboEnd(session.combo)
	standUp(player, velocity)
	session.down = true
	session.crashes = (session.crashes or 0) + 1
	local count = session.crashes
	hull:SetAttribute("Down", true)
	effectEvent:FireAllClients("crash", hull, player.UserId, velocity, lost, reason)
	local back = session.safe
	-- With the police around you get up on your own feet and have to run. Otherwise you are put back on the bike.
	local function getUp()
		session.down = false
		session.up = os.clock()
		local root = onFeet(player)
		if root then
			local at = root.Position
			local floor = onFloor(C(at), 3)
			root.CFrame = C(at.X, math.max(floor.Position.Y, at.Y), at.Z) * flat(root.CFrame).Rotation
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			-- The bike lies where it stopped, but never too far away
			local way = hull.Position - at
			way = V(way.X, 0, way.Z)
			if way.Magnitude > 45 then
				way = way.Unit * 45
			end
			hull.Anchored = true
			hull.CFrame = onFloor(C(at + way) * flat(hull.CFrame).Rotation, hull.Size.Y / 2) * A(0, 0, math.rad(78))
		end
		effectEvent:FireClient(player, "walk")
	end
	local function still()
		return sessions[player] == session and session.down and session.crashes == count and not session.busted and session.hull == hull
	end
	task.delay(1.6, function()
		if still() and session.target.chase then
			getUp()
		end
	end)
	task.delay(2.2, function()
		if still() then
			if session.target.chase then
				getUp()
			else
				session.down = false
				sitDown(player, back)
			end
		end
	end)
end

-- Sending somebody to a place, on the bike or on foot as they are now
local function sendTo(player, frame)
	local session = sessions[player]
	if not session.riding then
		placeOnFoot(player, frame)
		return
	end
	session.combo = Logic.newCombo()
	sitDown(player, frame)
end

-- Characters --------------------------------------------------------------------------------------
local function onCharacter(player, character)
	local session = sessions[player]
	if not session then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not root or not humanoid then
		return
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.Died:Connect(function()
		if sessions[player] == session and player.Character == character then
			clearBike(session)
			session.down = false
			if session.target.chase then
				Police.release(session.target)
			end
		end
	end)
	-- The avatar needs a moment to get its clothes and joints
	if not player:HasAppearanceLoaded() then
		local limit = os.clock() + 4
		repeat
			task.wait(0.1)
		until player:HasAppearanceLoaded() or os.clock() > limit or player.Character ~= character
	end
	if sessions[player] ~= session or player.Character ~= character then
		return
	end
	session.busted = false
	placeOnFoot(player, spawnFrame())
	-- Hats that arrive late must not bump into things
	character.DescendantAdded:Connect(function(item)
		if item:IsA("BasePart") then
			item.CollisionGroup = if session.riding then "Rider" else "Walker"
			item.Massless = session.riding
		end
	end)
end

-- Requests -------------------------------------------------------------------------------------------
local function text(value, limit)
	return type(value) == "string" and #value <= (limit or 24)
end

local actions = {}

local function refreshBike(player)
	local session = sessions[player]
	if session.hull then
		describe(session)
	end
end

local function result(player, ok, message)
	notify(player, if ok then "good" else "warn", message)
	if ok then
		effectEvent:FireClient(player, "cash")
	end
	sendProfile(player)
end

-- Takes the chosen bike out, or changes the one under the player
local function swapBike(player)
	local session = sessions[player]
	local place = placeOf(player)
	local frame = if session.hull and session.riding then session.hull.CFrame else (if place then C(place) else spawnFrame())
	clearBike(session)
	session.combo = Logic.newCombo()
	sitDown(player, frame)
end

function actions.buy(player, session, key)
	if not text(key) or not near(player, CityMap.Dealer, 115) or session.down then
		return
	end
	local ok, message = Logic.buyVehicle(session.profile, key)
	if ok then
		funnel(player, 5)
		if session.riding then
			swapBike(player)
		else
			clearBike(session)
			message ..= " Press MENU to take it out"
		end
	end
	result(player, ok, message)
end

function actions.choose(player, session, key)
	if not text(key) or not session.profile.vehicles[key] or not Logic.vehicles[key] or session.down then
		return
	end
	if session.target.chase then
		notify(player, "warn", "Not while the police is after you")
		return
	end
	if key ~= session.profile.current or not session.riding then
		session.profile.current = key
		swapBike(player)
		sendProfile(player)
	end
end

local function inService(player)
	if near(player, CityMap.Service, 110) then
		return true
	end
	notify(player, "warn", "Come to the workshop next to the dealership")
	return false
end

function actions.upgrade(player, session, key)
	if text(key) and inService(player) then
		local ok, message = Logic.buyUpgrade(session.profile, key)
		if ok then
			funnel(player, 4)
		end
		result(player, ok, message)
	end
end

function actions.light(player, session, key)
	if text(key) and inService(player) then
		result(player, Logic.chooseLight(session.profile, key, session.passes.vip))
		refreshBike(player)
	end
end

function actions.paint(player, session, part, key)
	if text(part) and text(key) and inService(player) then
		result(player, Logic.choosePaint(session.profile, part, key))
		refreshBike(player)
	end
end

function actions.tire(player, session, key)
	if text(key) and inService(player) then
		result(player, Logic.chooseTire(session.profile, key))
		refreshBike(player)
	end
end

function actions.gear(player, session, kind, key)
	if text(kind) and text(key) then
		result(player, Logic.chooseGear(session.profile, kind, key))
		wear(player)
	end
end

function actions.code(player, session, code)
	if text(code, 60) then
		result(player, Logic.redeem(session.profile, code))
	end
end

function actions.level(player, session, key)
	if not text(key) or not Logic.find(Config.Police.Levels, key) then
		return
	end
	if session.target.chase then
		notify(player, "warn", "Lose the police first")
		return
	end
	session.profile.level = key
	notify(player, "info", "Police: " .. Logic.policeLevel(key).name)
	sendProfile(player)
end

function actions.assist(player, session, on)
	if type(on) == "boolean" then
		session.profile.assist = on
		sendProfile(player)
	end
end

function actions.trick(_, session, key)
	if session.riding and (key == "" or (text(key) and Logic.tricks[key])) then
		session.trick = key
		session.hull:SetAttribute("Trick", key)
	end
end

function actions.crash(player, _, reason)
	crash(player, if text(reason) then reason else "")
end

function actions.reset(player, session)
	if session.down or not session.riding then
		return
	end
	if session.target.chase and session.target.chase.visible then
		notify(player, "warn", "Not while the police sees you")
		return
	end
	local place = placeOf(player)
	-- Out of the water: back to the last good place
	local frame = if place and place.Y > -4 and session.hull then session.hull.CFrame else session.safe
	sendTo(player, frame or spawnFrame())
end

function actions.water(player, session)
	local place = placeOf(player)
	if place and place.Y < -4 and not session.down and session.riding then
		sendTo(player, session.safe or spawnFrame())
	end
end

function actions.home(player, session)
	if session.target.chase then
		notify(player, "warn", "Lose the police first")
	elseif not session.down then
		sendTo(player, spawnFrame())
	end
end

function actions.mount(player, session)
	if session.down then
		return
	end
	if session.riding then
		local speed = session.hull.AssemblyLinearVelocity.Magnitude
		if speed < 12 then
			standUp(player)
			effectEvent:FireClient(player, "walk")
		else
			notify(player, "info", "Slow down to get off")
		end
	else
		local root = rootOf(player)
		if root then
			local hull = session.hull
			if hull and (hull.Position - root.Position).Magnitude < Config.Police.RemountRange then
				sitDown(player, hull.CFrame)
			else
				notify(player, "info", if hull and session.target.chase then "Run to your bike!" else "Press MENU to take out your bike")
			end
		end
	end
end

local RATE, BURST = 8, 14
actionEvent.OnServerEvent:Connect(function(player, name, a, b)
	local session = sessions[player]
	if not session or type(name) ~= "string" or not actions[name] or session.busted then
		return
	end
	local now = os.clock()
	session.tokens = math.min(BURST, session.tokens + (now - session.asked) * RATE)
	session.asked = now
	-- A crash is never dropped, the rest is limited
	if session.tokens < 1 and name ~= "crash" then
		return
	end
	session.tokens = math.max(0, session.tokens - 1)
	actions[name](player, session, a, b)
end)

-- Money and police: ten times a second --------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.CollisionGroup = "Bike"
rayParams.RespectCanCollide = true

-- What the bike is doing, from its real movement
local function watch(session, now, dt)
	local hull = session.hull
	local frame, velocity = hull.CFrame, hull.AssemblyLinearVelocity
	local key = session.profile.current
	local own = session.profile.vehicles[key]
	local stats = Logic.stats(key, own.up, { tire = own.tire, scrape = Bikes.info(key).scrape })
	local look = frame.LookVector
	local speed = V(velocity.X, 0, velocity.Z).Magnitude
	local kmh = speed / STUDS
	local pitch = math.deg(math.asin(math.clamp(look.Y, -1, 1)))
	local up = frame.UpVector
	if up.Y < 0 then
		pitch = 180 - pitch
	end
	local reach = hull.Size.Y / 2 + 0.8 + (if pitch < -10 then 6 else 0)
	local hit = workspace:Raycast(hull.Position, V(0, -reach, 0), rayParams)
	local heading = V(look.X, 0, look.Z)
	heading = if heading.Magnitude > 0.05 then heading.Unit else V(-up.X, 0, -up.Z).Unit
	if up.Y < 0 then
		heading = -heading
	end
	local slope = 0
	if hit then
		slope = math.deg(math.atan2(-hit.Normal:Dot(heading), math.max(0.1, hit.Normal.Y)))
	end
	local lift = pitch - slope
	local forward = velocity:Dot(heading)
	local slip = if speed > 1 then math.deg(math.acos(math.clamp(forward / speed, -1, 1))) else 0
	local roll = math.deg(math.asin(math.clamp(frame.RightVector.Y, -1, 1)))
	local doing = session.doing
	table.clear(doing)
	session.kmh = kmh
	-- Faster than the vehicle can go: no money
	local limit = math.min(stats.speed * Config.BoostPower, Config.MaxSpeed) * 1.2 + 15
	session.fast = if kmh > limit then (session.fast or 0) + dt else math.max(0, (session.fast or 0) - dt)
	if session.fast > 1 then
		return
	end
	if hit then
		session.air = 0
		session.wheelie = if lift >= 22 and kmh > 5 then (session.wheelie or 0) + dt else 0
		if session.wheelie >= Config.Wheelie.Start then
			doing.Wheelie = true
			if lift >= stats.scrape - 1 and lift < stats.scrape + 25 then
				doing.Scrape = true
			end
		end
		if lift <= -18 and kmh > 8 then
			doing.Stoppie = true
		end
		if slip > 14 and slip < 100 and kmh > 20 and session.wheelie == 0 then
			doing.Drift = true
		elseif math.abs(roll) > 32 and kmh > 30 then
			doing.Lean = true
		end
		if up.Y > 0.8 and math.abs(lift) < 12 then
			session.safeAge += dt
			if session.safeAge > 1.2 then
				session.safeAge = 0
				session.safe, session.nextSafe = session.nextSafe or flat(frame), flat(frame)
			end
		end
	else
		session.air = (session.air or 0) + dt
		if session.air > 0.5 and session.air < 4 then
			doing.Air = true
		end
	end
	if session.trick ~= "" and kmh >= Config.TrickMinSpeed then
		doing[session.trick] = true
	end
	-- Close passes between the traffic
	if kmh > 45 and hit then
		for index = 1, Config.TrafficCars do
			local x, z = CityMap.trafficPlace(index, now, Config.TrafficSpeed * STUDS)
			if (x - hull.Position.X) ^ 2 + (z - hull.Position.Z) ^ 2 < 8.5 ^ 2 and now - (session.passed[index] or 0) > 4 then
				session.passed[index] = now
				Logic.comboBonus(session.combo, "Near Miss", Config.Pay.NearMiss)
			end
		end
	end
end

local function payOut(player, session, money)
	local level = Logic.policeLevel(session.profile.level)
	local cash = math.floor(money * level.pay * (if session.passes.double then 2 else 1))
	if cash <= 0 then
		return
	end
	Logic.earn(session.profile, cash)
	local best = cash > session.profile.best
	session.profile.best = math.max(session.profile.best, cash)
	funnel(player, 3)
	effectEvent:FireClient(player, "paid", cash, best)
	sendProfile(player)
end

local NAMES = { Wheelie = "Wheelie", Scrape = "Fender Scrape", Stoppie = "Stoppie", Drift = "Drift", Lean = "Knee Down", Air = "Big Air" }
local function comboWords(session)
	local list = {}
	for name in session.doing do
		table.insert(list, NAMES[name] or (Logic.tricks[name] and Logic.tricks[name].name) or name)
	end
	table.sort(list)
	return table.concat(list, " + ")
end

local STAR = { "Police spotted you!", "2 stars: more cars and a police bike", "3 stars: the helicopter is coming", "4 stars: they are everywhere", "5 stars: two helicopters, five cars!" }
local function onPolice(event)
	local target = event.target
	local player, session = target.player, sessions[target.player]
	if not session then
		return
	end
	if event.name == "start" or event.name == "up" then
		notify(player, "bad", STAR[event.stars] or "")
	elseif event.name == "down" then
		notify(player, "good", "They lost sight. " .. event.stars .. " to go")
	elseif event.name == "escaped" then
		local bonus = Config.Police.EscapeBonus[math.clamp(event.stars, 1, 5)]
		if session.passes.vip then
			bonus = math.floor(bonus * 1.2)
		end
		Logic.earn(session.profile, bonus)
		notify(player, "good", "You escaped! +$" .. Logic.commas(bonus))
		effectEvent:FireClient(player, "cash")
		sendProfile(player)
	elseif event.name == "busted" then
		local fine = Logic.fine(session.profile.cash)
		session.profile.cash -= fine
		session.busted = true
		session.combo = Logic.newCombo()
		-- Everything stands still while BUSTED is on the screen, then you are in front of the dealership, on foot
		local root = rootOf(player)
		if session.riding and session.hull then
			session.hull.Anchored = true
		elseif root then
			root.Anchored = true
		end
		effectEvent:FireClient(player, "busted", fine)
		sendProfile(player)
		task.delay(Config.Police.BustedSeconds, function()
			if sessions[player] == session and session.busted then
				session.busted = false
				placeOnFoot(player, spawnFrame())
			end
		end)
	end
end

local clock, tick = 0, 0
local targets = {}
RunService.Heartbeat:Connect(function(dt)
	clock += dt
	if clock < 0.1 then
		return
	end
	local step = math.min(clock, 0.5)
	clock = 0
	tick += 1
	local now = workspace:GetServerTimeNow()
	table.clear(targets)
	for player, session in sessions do
		local place = placeOf(player)
		if place and not session.busted then
			local target = session.target
			target.wild = false
			target.speed, target.kmh = 0, 0
			if session.riding and session.hull and session.hull.Parent then
				watch(session, now, step)
				if session.doing.Wheelie then
					funnel(player, 2)
				end
				local money = Logic.comboStep(session.combo, session.doing, step)
				if money then
					payOut(player, session, money)
					comboEvent:FireClient(player, 0, 1, 0, "")
				elseif session.combo.moves > 0 then
					comboEvent:FireClient(player, math.floor(session.combo.money), session.combo.mult, session.combo.idle, comboWords(session))
				end
				target.kmh = session.kmh
				target.speed = session.kmh * STUDS
				local look = session.hull.CFrame.LookVector
				target.heading = math.atan2(-look.X, -look.Z)
				local doing = session.doing
				target.wild = doing.Wheelie or doing.Stoppie or doing.Drift or next(doing) ~= nil and session.trick ~= "" or session.kmh > Config.Police.SpotSpeed
			elseif session.combo.moves > 0 then
				session.combo = Logic.newCombo()
			end
			-- Lying on the road next to a patrol starts a chase as well
			target.foot = not session.riding
			target.grab = target.foot and not session.down and os.clock() - (session.up or 0) > Config.Police.HeadStart
			if session.down then
				target.wild = true
			end
			target.x, target.y, target.z = place.X, place.Y, place.Z
			target.level = session.profile.level
			target.safe = near(player, CityMap.Spawn, 60)
			table.insert(targets, target)
		end
	end
	for _, event in Police.step(targets, step) do
		onPolice(event)
	end
	for _, target in targets do
		local chase = target.chase
		policeEvent:FireClient(target.player, Police.pack(target.x, target.z), if chase then chase.stars else 0, if chase then chase.visible == true else false, if chase then chase.bust / Config.Police.BustSeconds else 0)
	end
end)

-- Joining, leaving, saving ------------------------------------------------------------------------------------
local function checkPasses(player, session)
	for id, pass in passById do
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok and owns then
			session.passes[pass.key] = true
		end
	end
end

local function onPlayer(player)
	if sessions[player] then
		return
	end
	local profile = Profiles.load(player.UserId)
	if not profile then
		player:Kick("Your save could not be loaded, so nothing was changed. Please join again in a minute.")
		return
	end
	if not player.Parent then
		Profiles.save(player.UserId, profile, true)
		return
	end
	local session = {
		profile = profile, passes = {}, combo = Logic.newCombo(), doing = {}, passed = {}, trick = "", funnel = {}, safeAge = 0,
		tokens = BURST, asked = os.clock(), saved = os.clock(),
	}
	session.target = { player = player, x = 0, y = 0, z = 0, heading = 0, speed = 0, kmh = 0, wild = false, level = profile.level }
	sessions[player] = session
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Cash", "Best Combo" } do
		local value = Instance.new("NumberValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	wear(player)
	checkPasses(player, session)
	sendProfile(player)
	funnel(player, 1)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	else
		player:LoadCharacter()
	end
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if not session then
		return
	end
	if session.target.chase then
		Police.release(session.target)
	end
	-- Money of a running combo is not lost
	local money = Logic.comboEnd(session.combo)
	if money > 0 and not session.down then
		payOut(player, session, money)
	end
	clearBike(session)
	sessions[player] = nil
	Profiles.save(player.UserId, session.profile, true)
end)

task.spawn(function()
	while true do
		task.wait(10)
		for player, session in sessions do
			if os.clock() - session.saved > 60 then
				session.saved = os.clock()
				task.spawn(Profiles.save, player.UserId, session.profile)
			end
		end
	end
end)

game:BindToClose(function()
	local waiting = 0
	for player, session in sessions do
		waiting += 1
		task.spawn(function()
			Profiles.save(player.UserId, session.profile, true)
			waiting -= 1
		end)
	end
	local limit = os.clock() + 25
	while waiting > 0 and os.clock() < limit do
		task.wait(0.1)
	end
end)

-- Purchases with Robux ----------------------------------------------------------------------------------------
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
	local session, pass = sessions[player], passById[id]
	if session and pass and bought then
		session.passes[pass.key] = true
		notify(player, "good", pass.name .. " is active. Thank you!")
		sendProfile(player)
	end
end)

MarketplaceService.ProcessReceipt = function(receipt)
	local later, done = Enum.ProductPurchaseDecision.NotProcessedYet, Enum.ProductPurchaseDecision.PurchaseGranted
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session, product = player and sessions[player], productById[receipt.ProductId]
	if not session or not product then
		return later
	end
	local profile, id = session.profile, tostring(receipt.PurchaseId)
	if not profile.receipts[id] then
		profile.receipts[id] = os.time()
		profile.cash += product.cash
		-- Only the newest receipts are kept
		local list = {}
		for key, time in profile.receipts do
			table.insert(list, { key = key, time = tonumber(time) or 0 })
		end
		table.sort(list, function(a, b)
			return a.time > b.time
		end)
		for index = 41, #list do
			profile.receipts[list[index].key] = nil
		end
		notify(player, "good", product.name .. ": +$" .. Logic.commas(product.cash))
		effectEvent:FireClient(player, "cash")
		sendProfile(player)
	end
	-- Roblox asks again until the money is really saved
	return if Profiles.save(player.UserId, profile) then done else later
end

-- Every server starts in the morning
workspace:SetAttribute("DayStart", workspace:GetServerTimeNow())
remotes.Parent = ReplicatedStorage
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
