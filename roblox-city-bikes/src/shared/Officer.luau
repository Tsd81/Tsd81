-- The police officer: joints of the model in Meshes/officer and the poses for riding, running and standing.
-- The numbers are the same as in tools/models/people.py. Points are in studs, feet on the ground at 0.
local Pose = require(script.Parent.Pose)
local Officer = {}

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local HIP = 2.65

-- Every limb keeps the place it has in the standing model, so both sides of a joint are the same point
local points = { Root = V(0, 0, 0), Waist = V(0, 3, 0), Neck = V(0, 4.52, 0) }
for name, side in { Left = -1, Right = 1 } do
	points[name .. "Shoulder"], points[name .. "Elbow"], points[name .. "Wrist"] = V(0.74 * side, 4.2, 0), V(0.76 * side, 3.4, 0), V(0.76 * side, 2.65, 0)
	points[name .. "Hip"], points[name .. "Knee"], points[name .. "Ankle"] = V(0.3 * side, HIP, 0), V(0.3 * side, 1.45, 0), V(0.3 * side, 0.35, 0)
end
local joints = {}
for name, point in points do
	local place = C(if name == "Root" then V(0, 0, 0) else point - V(0, HIP, 0))
	joints[name] = { c0 = place, c1 = place }
end
local measure = { joints = joints, legs = 2.3, arms = 1.55, rest = C(), sole = 0.35, seat = 0.3, half = 0.3, torso = 1.4 }
Officer.measure = measure
Officer.Hip = HIP

-- Turns the solved limbs into moves of the model groups
local down = C(0, -HIP, 0)
local function moves(placed, base)
	local turns = {}
	for joint, pair in Pose.Joints do
		turns[pair[1]] = base * placed[joint] * down
	end
	return turns
end

-- On the police motorbike. The result is relative to the model of the bike.
function Officer.ride(info, hang, clock)
	local root = Pose.root(info, measure.seat)
	local _, placed = Pose.solve(measure, Pose.spec(info, measure, root, { trick = "", t = 0, wheelie = 0, steer = 0, clock = clock, hang = hang }))
	return moves(placed, C(info.rear) * root)
end

-- On foot. step: how far the run has come, in radians. speed: studs per second. grab: 0..1, arms reaching for the player.
-- The result is relative to the ground under the officer.
function Officer.run(step, speed, grab)
	local run = math.clamp(speed / 14, 0, 1)
	local spec = { toe = 0 }
	local bob = math.abs(math.cos(step)) * 0.16 * run - 0.12 * run
	spec.hips = C(0, bob, 0) * A(0, math.sin(step) * 0.12 * run, 0) * A(-0.14 * run, 0, 0)
	spec.chest = 9 * run
	spec.twist = -math.deg(math.sin(step)) * 0.28 * run
	spec.head = 0
	for name, side in { L = -1, R = 1 } do
		local phase = step + (if side < 0 then 0 else math.pi)
		-- The foot stays low on the way back and swings high on the way forward
		local forward, lift = math.sin(phase), math.max(0, math.cos(phase))
		spec["foot" .. name] = V(0.26 * side, -HIP + measure.sole + lift * 0.85 * run + math.max(0, -forward) * 0.25 * run, -forward * 1.25 * run)
		local swing = -forward
		local hand = V(0.74 * side, 0.05 + run * (0.55 + 0.25 * swing), -0.1 - run * (0.35 + 0.8 * swing))
		spec["hand" .. name] = hand:Lerp(V(0.42 * side, 1.25, -1.35), grab or 0)
	end
	spec.elbows = V(0, -0.5, 0.8)
	local _, placed = Pose.solve(measure, spec)
	return moves(placed, C(0, HIP, 0))
end

return Officer
