-- How a bike moves: only numbers, so it can be tested outside Studio. Speeds are in studs per second, angles in radians
-- except pitch (the wheelie), turn and roll, which are degrees.
local Config = require(script.Parent.Config)
local Logic = require(script.Parent.Logic)
local Motion = {}

local STUDS = Config.StudsPerKmh
local W = Config.Wheelie
local M = Config.Motion

function Motion.new(yaw)
	return {
		yaw = yaw or 0, speed = 0, side = 0, -- side: sliding to the right
		pitch = 0, turn = 0, roll = 0, steer = 0, rate = 0,
		aim = 0, clock = 0, lifted = false, landed = false, fender = 0, pull = 0, tip = 0, kick = 0, bite = 0, -- wheelie: wanted angle, seconds on the fender with gas, body thrown back
		boost = 1, boosting = false, air = 0, grounded = true, stoppie = false, scraping = false, drift = false, brake = 0, throttle = 0,
	}
end

local function toward(value, goal, step)
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

-- input: throttle, brake (0..1), steer (-1 left .. 1 right), wheelie, stoppie, drift, boost (booleans), trick (key or "")
-- ground: { hit, slope } where slope is the climb in degrees. Returns "loop" when the bike goes over backwards.
-- input.wheelie stays true from the press that lifts the front to the press that brings it down.
function Motion.step(s, input, ground, stats, options, dt)
	local kmh = math.abs(s.speed) / STUDS
	local throttle, brake = input.throttle, input.brake
	s.throttle, s.brake = throttle, brake
	s.grounded = ground.hit
	-- Boost empties while used and fills again by itself
	if input.boost and s.boost > (if s.boosting then 0 else 0.15) and throttle > 0.2 and s.speed > 4 then
		s.boosting = true
		s.boost = math.max(0, s.boost - dt / stats.boost)
		if s.boost <= 0 then
			s.boosting = false
		end
	else
		s.boosting = false
		s.boost = math.min(1, s.boost + dt / stats.recharge)
	end
	local top = stats.speed * STUDS
	if s.boosting then
		top = math.min(top * Config.BoostPower, Config.MaxSpeed * STUDS)
	end

	-- Steering gets calmer with speed
	s.steer = toward(s.steer, input.steer, dt * (if input.steer == 0 then 6 else M.SteerSpeed))
	s.drift = input.drift and kmh > 18 and ground.hit and s.pitch < 8
	local grip = stats.grip * (if s.drift then 1.6 else 1) * (if s.pitch > 8 then 0.5 else 1)
	local limit = math.min(M.TurnMax * (if s.pitch > 8 then 0.6 else 1), grip * M.Lateral / math.max(math.abs(s.speed), 14))
	local wanted = -s.steer * limit * math.clamp(s.speed / 10, -1, 1)
	if not ground.hit then
		wanted *= 0.25
	end
	-- On the rear wheel there is no front tire to steer with: the bike leans over around the point where the tire
	-- touches the road, the lean turns it, and the rear wheel swings out to the other side
	local rear = ground.hit and s.pitch > 15 and s.speed > 2
	if rear and not options.quad then
		local goal = s.steer * W.LeanMax * math.min(1, kmh / 25)
		local quick = W.LeanSpeed * math.clamp(1.1 - kmh / 400, 0.6, 1.1)
		s.tip += (quick ^ 2 * (goal - s.roll) - 2 * quick * s.tip) * dt
		s.roll += s.tip * dt
		s.kick = -math.rad(s.tip) * W.LeanKick * math.sin(math.rad(math.clamp(s.pitch, 0, 90)))
		wanted = -math.tan(math.rad(s.roll)) * W.LeanTurn / math.max(math.abs(s.speed), 20)
		s.rate += (wanted - s.rate) * math.min(1, dt * 12)
	else
		s.tip, s.kick = 0, 0
		s.rate += (wanted * (if rear then 0.6 else 1) - s.rate) * math.min(1, dt * (if rear then 4 else 9))
	end
	local turned = s.rate * dt
	s.yaw += turned

	if ground.hit then
		s.air = 0
		-- The bike turns first, the movement follows
		local forward = s.speed * math.cos(turned) - s.side * math.sin(turned)
		local side = s.side * math.cos(turned) + s.speed * math.sin(turned)
		local before = forward * forward + side * side
		side *= math.exp(-dt * (if s.drift then M.DriftHold else M.SideHold))
		local kept = math.sqrt(math.max(0, before - side * side))
		forward = if forward >= 0 then forward + (kept - forward) * 0.94 else forward
		s.side = side
		-- Motor, brakes, drag
		local force = -M.Climb * math.sin(math.rad(ground.slope))
		if brake > 0.05 and forward > 0.5 then
			local power = M.Brake * stats.brake * brake
			-- In a wheelie only the rear wheel brakes
			force -= if s.pitch > 5 then power * 0.35 else power
		elseif brake > 0.05 and throttle < 0.05 and s.pitch < 5 then
			force -= if forward > -M.Reverse then 26 else 0
		end
		if throttle > 0.02 then
			local pull = stats.accel * M.Accel * (if s.boosting then 1.5 else 1)
			local ratio = math.clamp(forward / top, -0.2, 1.4)
			local high = math.clamp((s.pitch - 20) / 30, 0, 1)
			force += pull * throttle * math.max(-0.4, 1 - ratio * ratio) * (1 + (W.Coast - 1) * high)
		elseif math.abs(forward) > 0.3 then
			force -= M.Drag * math.sign(forward) * (0.5 + math.abs(forward) / 90)
		end
		if forward > top then
			force -= (forward - top) * 0.8
		end
		local after = forward + force * dt
		if (forward > 0 and after < 0 and force < 0 and throttle < 0.05) or (math.abs(after) < 0.5 and throttle < 0.05 and brake < 0.05 and math.abs(ground.slope) < 8) then
			after = 0
		end
		s.speed = after
	else
		s.air += dt
	end

	-- Front wheel up or down
	local event
	kmh = math.abs(s.speed) / STUDS
	s.scraping = false
	if s.stoppie or (input.stoppie and ground.hit and kmh > 24 and s.pitch <= 0) then
		s.stoppie = input.stoppie and ground.hit and kmh > 6
		local goal = if s.stoppie then -38 else 0
		s.pitch += (goal - s.pitch) * math.min(1, dt * 4.5)
		s.turn = 0
		if s.stoppie then
			s.speed = math.max(0, s.speed - M.StoppieBrake * dt)
		elseif s.pitch > -1 then
			s.pitch, s.stoppie = 0, false
		else
			s.stoppie = s.pitch < -1
		end
	elseif not ground.hit then
		-- In the air the gas lifts the nose and the brake lowers it
		s.turn += ((throttle - brake) * 110 - s.turn * 1.6 - s.pitch * 1.2) * dt
		s.pitch = math.clamp(s.pitch + s.turn * dt, -70, 80)
		s.aim = math.max(0, s.pitch)
	else
		s.clock += dt
		s.landed = false
		if input.wheelie and not s.lifted and s.speed > W.MinSpeed * STUDS and brake < 0.3 then
			s.lifted = true
			s.aim = math.max(s.pitch, 16)
			s.fender = 0
			if not options.assist then
				s.turn = math.max(s.turn, W.Pop * (0.85 + 0.1 * stats.accel))
			end
		end
		-- The rider throws the body back to lift the front and then moves to the balance point
		local thrown = if input.wheelie and s.lifted and s.pitch < 32 then 1 else 0
		s.pull += (thrown - s.pull) * math.min(1, dt * 7)
		if s.pitch > 0 or s.turn > 0 or (s.lifted and input.wheelie) then
			local hard = if input.trick ~= "" then 1 / Config.TrickBalance else 1
			local over = stats.scrape + W.LoopOver
			if options.assist then
				s.pitch, s.turn = Logic.guide(s.pitch, s.turn, Motion.aim(s, input, throttle, brake, kmh, stats, hard, dt), stats, dt)
				if not input.wheelie and s.pitch < 14 then
					s.turn = math.max(s.turn, -38) -- set down softly
				end
			else
				local pull = if input.wheelie and s.pitch < 35 then 0.45 else 0
				local down = if input.wheelie then brake else math.max(brake, 0.6)
				-- Hanging far to one side pulls the front down
				s.turn -= math.max(0, math.abs(s.roll) - W.LeanSafe) * 5 * dt
				s.pitch, s.turn = Logic.balance(s.pitch, s.turn, if input.wheelie then throttle else 0, down, pull, kmh, stats, hard, dt)
			end
			if s.pitch >= stats.scrape - 0.5 then
				s.scraping = kmh > 5
				s.speed = math.max(0, s.speed - 5 * dt)
			end
			if s.pitch > over then
				event = "loop"
			elseif s.pitch <= 0 then
				s.landed, s.lifted = true, false
				s.pitch, s.turn, s.aim, s.pull = 0, 0, 0, 0
			end
		elseif not input.wheelie then
			s.lifted = false
		end
		if s.pitch < 0 then
			s.pitch = math.min(0, s.pitch + 160 * dt)
			s.turn = 0
		end
	end

	-- Leaning into the corner
	if not (rear and not options.quad) then
		local lean = math.deg(math.atan2(-s.rate * s.speed, M.LeanGravity))
		lean = math.clamp(lean, -M.LeanMax, M.LeanMax)
		if options.quad then
			lean = math.clamp(-lean * 0.15, -6, 6)
		end
		s.roll += (lean - s.roll) * math.min(1, dt * 7)
	end
	return event
end

-- Balance help: the angle the rider wants to hold, from the gas and the rear brake
function Motion.aim(s, input, throttle, brake, kmh, stats, hard, dt)
	local top = stats.scrape + 1.5
	if not input.wheelie then
		s.fender = 0
		s.aim = math.max(-8, math.min(s.aim, s.pitch + 4) - 95 * dt)
		return s.aim
	end
	-- A touch of the rear brake corrects a little, holding it brings the front down
	s.bite = if brake > 0.1 then math.min(1, s.bite + dt / W.BrakeBite) else 0
	local rate
	if kmh < W.MinSpeed then
		rate = -60
	elseif brake > 0.1 then
		rate = -(W.BrakeTouch + (W.BrakeSink - W.BrakeTouch) * s.bite) * brake
	elseif throttle > 0.3 then
		rate = if s.aim < W.Hold then W.RiseFast else W.RiseSlow * throttle
	else
		rate = -W.Sink
	end
	-- Hanging far to one side costs height
	rate -= math.max(0, math.abs(s.roll) - W.LeanSafe) * 2.4
	s.aim = math.clamp(s.aim + rate * dt, -8, top)
	if s.aim < 12 and rate < 0 then
		s.aim = math.max(-8, s.aim - 40 * dt)
	end
	if s.pitch >= stats.scrape - 0.5 and throttle > 0.3 then
		s.fender += dt
		if s.fender > W.FenderSeconds then
			return top + W.LoopOver + 25
		end
	else
		s.fender = math.max(0, s.fender - dt * 2)
	end
	local calm = if s.aim > 25 then 1 else 0
	return s.aim + (math.sin(s.clock * 1.9) + 0.6 * math.sin(s.clock * 3.1 + 1)) * W.Sway * hard * calm * (if s.aim >= top - 1 then 0.2 else 1)
end

-- The way the bike looks along the ground. normal: of the ground.
local function along(s, normal)
	local heading = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local look = heading - normal * heading:Dot(normal)
	look = if look.Magnitude > 0.01 then look.Unit else heading
	local right = look:Cross(normal).Unit
	return CFrame.fromMatrix(Vector3.zero, right, normal, -look)
end
Motion.frame = along

-- The bike itself: it leans over the road first and goes up in that lean, so a wheelie tips to the side as one piece.
-- (The other way round a high wheelie only twists around its own length.)
function Motion.body(s, normal)
	return along(s, normal) * CFrame.Angles(0, 0, -math.rad(s.roll)) * CFrame.Angles(math.rad(s.pitch), 0, 0)
end

function Motion.ahead(frame)
	local right = frame.RightVector
	return if math.abs(right.X) + math.abs(right.Z) < 0.01 then Vector3.new(0, 0, -1) else Vector3.new(right.Z, 0, -right.X).Unit
end

-- How high the front is and how far the bike leans, read back from its position in the world. Degrees; right is positive.
-- The third value is where it is going: not the look of the frame, a leaning wheelie points far to the side.
function Motion.read(frame)
	local lean = math.asin(math.clamp(-frame.RightVector.Y, -1, 1))
	return math.deg(math.asin(math.clamp(frame.LookVector.Y / math.max(0.2, math.cos(lean)), -1, 1))), math.deg(lean), Motion.ahead(frame)
end

return Motion
