-- Checks the client modules' maths and exports creature poses for a preview.
local H = require("./harness")
local fs = require("@lune/fs")
local R = H.roblox
local source = H.place:GetService("StarterPlayer").StarterPlayerScripts.Client.Creatures
local env = H.environment({}, { workspace = H.place:GetService("Workspace") })
local Creatures = env.require(source)
local RS = H.place:GetService("ReplicatedStorage")
local Island, Config = env.require(RS.Shared.Island), env.require(RS.Shared.Config)
local out = {}
for index, spot in { { 1, 18, 62, 0.8, false }, { 1, 30, 70, 2.2, true }, { 2, 8, 66, 1.1, false }, { 3, 24, 82, 0.5, false }, { 1, 2, 80, 4, false }, { 2, 36, 60, 2.6, false }, { 6, 92, 104, 0.9, false }, { 4, 62, 118, 1, true }, { 7, 40, 92, 0.6, false }, { 5, 16, 92, 1.4, false } } do
	local kind, x, z = spot[1], spot[2], spot[3]
	Creatures.sync({ { id = index, kind = kind, x = x, z = z, hitting = false, lit = false } })
	local scale = Config.Creatures[kind].scale
	local yaw = math.atan2(-(6 - x), -(20 - z))
	local foot = R.CFrame.new(x, Island.height(x, z), z) * R.CFrame.Angles(0, yaw, 0)
	local pose = Creatures.pose(kind, foot, spot[4], spot[5], 1.4, index, scale)
	for _, model in H.place:GetService("Workspace").Creatures:GetChildren() do
		for _, item in model:GetChildren() do
			local frame = pose[item.Name]
			H.check("pose has " .. item.Name, frame ~= nil)
			local p = frame.Position
			H.check("part stays above the ground", p.Y > foot.Position.Y - 0.6 * scale, item.Name .. " " .. (p.Y - foot.Position.Y) .. " kind " .. kind)
			table.insert(out, { s = { item.Size.X, item.Size.Y, item.Size.Z }, m = { frame:GetComponents() }, c = { item.Color.R, item.Color.G, item.Color.B }, k = "Ellipsoid", t = 0, n = item.Material.Name })
		end
	end
	Creatures.sync({})
end
fs.writeFile("/tmp/ktl-creatures.json", require("@lune/serde").encode("json", out))
H.finish()
