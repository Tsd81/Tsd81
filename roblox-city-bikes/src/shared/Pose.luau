-- How the rider sits and does tricks. Pure numbers: from the measures of the avatar and points on the bike
-- it works out how every joint must turn, so hands stay on the bar and feet on the pegs for any body size.
local Pose = {}

local V, C, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

-- Joints of a new style avatar: name of the limb that holds the joint, and what it hangs from
Pose.Joints = {
	Root = { "LowerTorso", "HumanoidRootPart" }, Waist = { "UpperTorso", "LowerTorso" }, Neck = { "Head", "UpperTorso" },
	LeftShoulder = { "LeftUpperArm", "UpperTorso" }, LeftElbow = { "LeftLowerArm", "LeftUpperArm" }, LeftWrist = { "LeftHand", "LeftLowerArm" },
	RightShoulder = { "RightUpperArm", "UpperTorso" }, RightElbow = { "RightLowerArm", "RightUpperArm" }, RightWrist = { "RightHand", "RightLowerArm" },
	LeftHip = { "LeftUpperLeg", "LowerTorso" }, LeftKnee = { "LeftLowerLeg", "LeftUpperLeg" }, LeftAnkle = { "LeftFoot", "LeftLowerLeg" },
	RightHip = { "RightUpperLeg", "LowerTorso" }, RightKnee = { "RightLowerLeg", "RightUpperLeg" }, RightAnkle = { "RightFoot", "RightLowerLeg" },
}

-- Frame whose down axis runs along `down` and whose back side looks to `back`
local function aim(down, back)
	local y = -down.Unit
	local z = back - y * back:Dot(y)
	z = if z.Magnitude < 1e-4 then V(0, 0, 1) else z.Unit
	return CFrame.fromMatrix(V(0, 0, 0), y:Cross(z), y, z)
end

-- Two bones from `from` to `to`. Returns the place of the middle joint and the reachable end.
function Pose.bend(from, to, l1, l2, side)
	local way = to - from
	local distance = math.clamp(way.Magnitude, math.abs(l1 - l2) + 0.02, (l1 + l2) * 0.999)
	local unit = if way.Magnitude < 1e-4 then V(0, -1, 0) else way.Unit
	local pole = side - unit * side:Dot(unit)
	pole = if pole.Magnitude < 1e-4 then V(0, 0, -1) else pole.Unit
	local along = (l1 * l1 - l2 * l2 + distance * distance) / (2 * distance)
	local out = math.sqrt(math.max(0, l1 * l1 - along * along))
	return from + unit * along + pole * out, from + unit * distance
end

-- body: { joints = { [name] = { c0, c1 } } } in the avatar's own measures.
-- spec: hips (CFrame of the lower torso), chest (degrees forward), head (degrees up), handL/handR/footL/footR (points),
-- toe (degrees the feet point down). Everything relative to the HumanoidRootPart. Returns joint name -> Transform.
function Pose.solve(body, spec)
	local joints, out, placed = body.joints, {}, {}
	local function set(name, parent, frame)
		local joint = joints[name]
		out[name] = (parent * joint.c0):Inverse() * frame * joint.c1
		placed[name] = frame
		return frame
	end
	-- Turns a limb around its joint: world rotation `turn`, joint point fixed at `point`
	local function hang(name, parent, turn, point)
		return set(name, parent, C(point) * turn * C(-joints[name].c1.Position))
	end
	local hips = set("Root", C(), spec.hips)
	local waist = (hips * joints.Waist.c0).Position
	local chest = hang("Waist", hips, hips.Rotation * A(rad(-(spec.chest or 0)), rad(spec.twist or 0), 0), waist)
	local neck = (chest * joints.Neck.c0).Position
	hang("Neck", chest, A(rad(spec.head or 0), rad(spec.look or 0), 0), neck)
	local function limb(shoulder, elbow, wrist, parent, target, side, arm, ending)
		local top = (parent * joints[shoulder].c0).Position
		local first = joints[elbow].c0.Position - joints[shoulder].c1.Position
		local second = joints[wrist].c0.Position - joints[elbow].c1.Position
		local middle, reached = Pose.bend(top, target, first.Magnitude, second.Magnitude, side)
		local back = if arm then side else -side
		-- The bone inside a limb is not always exactly straight down, so its own tilt is taken out
		local upper = hang(shoulder, parent, aim(middle - top, back) * aim(first, V(0, 0, 1)):Inverse(), top)
		local lower = hang(elbow, upper, aim(reached - middle, back) * aim(second, V(0, 0, 1)):Inverse(), (upper * joints[elbow].c0).Position)
		hang(wrist, lower, ending or lower.Rotation, (lower * joints[wrist].c0).Position)
	end
	local armSide = spec.elbows or V(0, -0.35, 0.8)
	limb("LeftShoulder", "LeftElbow", "LeftWrist", chest, spec.handL, armSide + V(-0.75, 0, 0), true)
	limb("RightShoulder", "RightElbow", "RightWrist", chest, spec.handR, armSide + V(0.75, 0, 0), true)
	local knees = spec.knees or V(0, 0.5, -1)
	local foot = A(rad(-(spec.toe or 0)), 0, 0)
	limb("LeftHip", "LeftKnee", "LeftAnkle", hips, spec.footL, (spec.kneeL or knees) + V(-0.3, 0, 0), false, foot)
	limb("RightHip", "RightKnee", "RightAnkle", hips, spec.footR, (spec.kneeR or knees) + V(0.3, 0, 0), false, foot)
	return out, placed
end

-- Lengths taken once from an avatar
function Pose.measure(joints, sizes)
	local legs = (joints.LeftKnee.c0.Position - joints.LeftHip.c1.Position).Magnitude + (joints.LeftAnkle.c0.Position - joints.LeftKnee.c1.Position).Magnitude
	local arms = (joints.LeftElbow.c0.Position - joints.LeftShoulder.c1.Position).Magnitude + (joints.LeftWrist.c0.Position - joints.LeftElbow.c1.Position).Magnitude
	local rest = joints.Root.c0 * joints.Root.c1:Inverse()
	local sole = sizes.LeftFoot.Y / 2 + joints.LeftAnkle.c1.Position.Y -- from the ankle to the ground
	return {
		joints = joints,
		legs = legs,
		arms = arms,
		rest = rest,
		sole = math.max(0.1, sole),
		seat = sizes.LowerTorso.Y / 2 - rest.Position.Y, -- from the bottom of the hips up to the root part
		half = sizes.LowerTorso.Y / 2,
		torso = sizes.UpperTorso.Y,
	}
end

-- Where the root part of the rider sits, relative to the middle of the rear wheel
function Pose.root(info, seat)
	local spot = info.seat - info.rear
	return C(spot + V(0, seat, 0))
end

-- What the rider does right now. info: measures of the bike; state: { trick, t (0..1 into the trick), wheelie, lean, speed, brake, clock }
-- `root` is Pose.root(...); points in the result are relative to it.
function Pose.spec(info, body, root, state)
	local function at(point)
		return root:PointToObjectSpace(point - info.rear)
	end
	local wheelie = math.clamp((state.wheelie or 0) / 60, -0.6, 1.2)
	local grip, peg = info.grip, info.peg
	local gripL = V(-grip.X, grip.Y, grip.Z)
	local steer = state.steer or 0
	-- Bars turn around the steering axis; a flat turn is close enough for the hands
	local pivot = info.steer
	local function turned(point)
		local around = C(pivot.X, 0, pivot.Z) * A(0, steer, 0) * C(-pivot.X, 0, -pivot.Z)
		return around * point
	end
	local sole = body.sole
	local up = V(0, sole, 0)
	local spec = {
		handL = at(turned(gripL)) + V(0, 0.12, 0.1), handR = at(turned(grip)) + V(0, 0.12, 0.1),
		footL = at(V(-peg.X - 0.12, peg.Y, peg.Z)) + up, footR = at(V(peg.X + 0.12, peg.Y, peg.Z)) + up,
		toe = 0, look = math.deg(steer) * 0.6,
	}
	local seatY = body.half
	local reach = (info.seat - grip).Magnitude
	-- Sport bikes and far bars bend the back more
	local chest = math.clamp((reach - body.arms * 0.8) * 26, 4, 38)
	local hips, tilt
	hips = at(info.seat) + V(0, seatY, 0.55 * math.max(0, wheelie))
	tilt = chest * 0.45
	-- In a wheelie the rider hangs back with straight arms and looks where the bike goes
	chest = chest * (1 - 0.7 * math.max(0, wheelie))
	spec.head = tilt * 0.8 + chest * 0.8 - 34 * wheelie
	local roll, turn = 0, 0
	local trick, t = state.trick, state.t or 1
	t = t * t * (3 - 2 * t)
	local function mix(name, target)
		spec[name] = spec[name]:Lerp(target, t)
	end
	local seat, back = info.seat, info.seatBack
	local wave = math.sin((state.clock or 0) * 5) * 0.12
	if trick == "onehand" then
		mix("handL", hips + V(-1.9, 2.5 + wave, 0.1))
	elseif trick == "nohand" then
		mix("handL", hips + V(-2.6, 1.9 + wave, 0.2))
		mix("handR", hips + V(2.6, 1.9 - wave, 0.2))
		chest = chest * (1 - t)
	elseif trick == "seatfoot" then
		hips += V(0.1, 0.75, -0.1) * t
		mix("footL", at(back) + V(-0.2, sole + 0.05, -0.2))
		spec.kneeL = V(-0.8, 0.7, -0.6)
	elseif trick == "legout" then
		mix("footL", at(V(-2.5, seat.Y - 0.4 + wave, seat.Z - 0.9)))
		hips += V(0.15, 0, 0) * t
		roll = 7 * t
		spec.kneeL = V(-0.3, 1, -0.4)
	elseif trick == "cancan" then
		-- The left leg comes over the tank to the right side
		mix("footL", at(V(2.0, seat.Y + 0.55 + wave, seat.Z - 1.5)))
		hips += V(-0.1, 0.35, 0.1) * t
		turn = -14 * t
		spec.kneeL = V(0.4, 1, -0.5)
	elseif trick == "highchair" then
		mix("footL", at(V(-0.62, info.grip.Y + 0.35, info.grip.Z + 0.15)) + up)
		mix("footR", at(V(0.62, info.grip.Y + 0.35, info.grip.Z + 0.15)) + up)
		hips += V(0, 0.3, 0.55) * t
		tilt = tilt - 26 * t
		chest = chest * (1 - t)
		spec.kneeL, spec.kneeR = V(-0.3, 1, 0), V(0.3, 1, 0)
	elseif trick == "seatstand" then
		mix("footL", at(back) + V(-0.32, sole, 0.1))
		mix("footR", at(seat) + V(0.32, sole, 0.1))
		hips = hips:Lerp(at(seat) + V(0, body.legs * 0.86 + sole + 0.2, 0.75), t)
		tilt = tilt + (26 - tilt) * t
		chest = chest + (24 - chest) * t
	elseif trick == "superman" then
		hips = hips:Lerp(at(back) + V(0, 1.0, 1.0), t)
		tilt = tilt + (78 - tilt) * t
		chest = chest * (1 - t)
		mix("footL", at(back) + V(-0.45, 1.15 + wave, 1.0 + body.legs * 0.95))
		mix("footR", at(back) + V(0.45, 1.15 - wave, 1.0 + body.legs * 0.95))
		spec.toe = 80 * t
		spec.head += 46 * t
		spec.knees = V(0, -1, 0)
	end
	spec.hips = C(hips) * A(0, rad(turn), rad(roll)) * A(rad(-tilt), 0, 0)
	spec.chest = chest * 0.55
	return spec
end

return Pose
