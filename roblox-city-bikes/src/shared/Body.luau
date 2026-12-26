-- Reads the joints and sizes of a new style (R15) avatar for the rider poses.
local Pose = require(script.Parent.Pose)
local Body = {}

local LIMBS = { "HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }

-- Returns { measure, motors } or nil when the avatar is not complete yet (or is the old R6 kind)
function Body.read(character)
	for _, name in LIMBS do
		if not character:FindFirstChild(name) then
			return nil
		end
	end
	local joints, motors, sizes = {}, {}, {}
	for name, pair in Pose.Joints do
		local limb = character[pair[1]]
		local joint = limb:FindFirstChild(name)
		if joint and joint:IsA("Motor6D") then
			joints[name] = { c0 = joint.C0, c1 = joint.C1 }
		else
			-- Avatars with animation constraints keep the same places in attachments
			local upper = character[pair[2]]:FindFirstChild(name .. "RigAttachment")
			local lower = limb:FindFirstChild(name .. "RigAttachment")
			if not upper or not lower then
				return nil
			end
			joints[name] = { c0 = upper.CFrame, c1 = lower.CFrame }
			if not (joint and joint:IsA("AnimationConstraint")) then
				joint = nil
				for _, item in character:GetDescendants() do
					if item:IsA("AnimationConstraint") and item.Name == name then
						joint = item
						break
					end
				end
			end
		end
		motors[name] = joint
	end
	for _, name in LIMBS do
		sizes[name] = character[name].Size
	end
	return { measure = Pose.measure(joints, sizes), motors = motors }
end

-- Seat height for avatars that can not be read
Body.DefaultSeat = 0.55

return Body
