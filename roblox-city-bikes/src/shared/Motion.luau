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
		boost = 1, boosting = false, air = 0, grounded = true, stoppie = false, scraping = false, drift = false, brake = 0, throttle = 0,
	}
end

local function toward(value, goal, step)
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

-- input: throttle, brake (0..1), steer (-1 left .. 1 right), wheelie, stoppie, drift, boost (booleans), trick (key or "")
-- ground: { hit, slope } where slope is the climb in degrees. Returns "loop" when the bike goes over backwards.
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
	s.rate += (wanted - s.rate) * math.min(1, dt * 9)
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
			force += pull * throttle * math.max(-0.4, 1 - ratio * ratio)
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
	else
		if input.wheelie and s.pitch < 12 and kmh > W.MinSpeed and not s.popped then
			s.turn = math.max(s.turn, W.Pop * (0.85 + 0.1 * stats.accel))
			s.popped = true
		end
		if not input.wheelie then
			s.popped = false
		end
		if s.pitch > 0 or s.turn > 0 then
			local hard = if input.trick ~= "" then 1 / Config.TrickBalance else 1
			-- Holding the wheelie button is the rider leaning back
			local pull = if input.wheelie then 0.45 else 0
			s.pitch, s.turn = Logic.balance(s.pitch, s.turn, throttle, brake, pull, kmh, stats, hard, options.assist, dt)
			if s.pitch >= stats.scrape - 0.5 then
				s.scraping = kmh > 5
				s.speed = math.max(0, s.speed - 5 * dt)
			end
			if s.pitch > stats.scrape + W.LoopOver then
				event = "loop"
			elseif s.pitch <= 0 then
				s.pitch, s.turn = 0, 0
			end
		elseif s.pitch < 0 then
			s.pitch = math.min(0, s.pitch + 160 * dt)
			s.turn = 0
		end
	end

	-- Leaning into the corner
	local lean = math.deg(math.atan2(-s.rate * s.speed, M.LeanGravity))
	lean = math.clamp(lean, -M.LeanMax, M.LeanMax)
	if options.quad then
		lean = math.clamp(-lean * 0.15, -6, 6)
	elseif s.pitch > 15 then
		lean *= 0.5
	end
	s.roll += (lean - s.roll) * math.min(1, dt * 7)
	return event
end

-- The way the bike looks along the ground. normal: of the ground.
function Motion.frame(s, normal)
	local heading = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local look = heading - normal * heading:Dot(normal)
	look = if look.Magnitude > 0.01 then look.Unit else heading
	local right = look:Cross(normal).Unit
	return CFrame.fromMatrix(Vector3.zero, right, normal, -look)
end

return Motion
