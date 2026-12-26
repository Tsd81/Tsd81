-- Helmets, goggles and clothes over the avatar. Built in each player's own game from the choice in the player's attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic)
local Bikes = require(Shared.Bikes)
local Rig = require(script.Parent.Rig)

local Wardrobe = {}
local V, C = Vector3.new, CFrame.new

local function color(list)
	return Color3.fromRGB(list[1], list[2], list[3])
end

local AREAS = {
	top = { "UpperTorso" }, arms = { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }, legs = { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
	gloves = { "LeftHand", "RightHand" }, boots = { "LeftFoot", "RightFoot" },
}
local HAIR = { [Enum.AccessoryType.Hat] = true, [Enum.AccessoryType.Hair] = true, [Enum.AccessoryType.Face] = true, [Enum.AccessoryType.Eyebrow] = true, [Enum.AccessoryType.Eyelash] = true }
local BODY = { [Enum.AccessoryType.Neck] = true, [Enum.AccessoryType.Shoulder] = true, [Enum.AccessoryType.Front] = true, [Enum.AccessoryType.Back] = true, [Enum.AccessoryType.Waist] = true }
local FACE = { [Enum.AccessoryType.Unknown] = false }

local worn = setmetatable({}, { __mode = "k" }) -- [character] = { looks = {...}, old = {...} }

local function put(state, name, value, item, property)
	-- Remembers how it was, so "My own clothes" brings it back
	state.old[item] = state.old[item] or {}
	if state.old[item][property] == nil then
		state.old[item][property] = item[property]
	end
	item[property] = value
	state.names[name] = true
end

local function restore(state)
	for item, values in state.old do
		for property, value in values do
			pcall(function()
				item[property] = value
			end)
		end
	end
	table.clear(state.old)
	for _, part in state.extra do
		part:Destroy()
	end
	table.clear(state.extra)
end

-- key: model name; colors: zone -> Color3
local function onHead(state, character, key, colors)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	-- The models are made for a head that is a ball of 11 cm
	local scale = math.max(head.Size.X, head.Size.Y * 0.92, head.Size.Z) * 0.5 / 0.46
	for _, piece in Bikes.template(key) do
		local part = piece.part:Clone()
		part.Size *= scale
		if colors[piece.zone] then
			part.Color = colors[piece.zone]
		end
		part.Name = "Gear"
		part.CFrame = head.CFrame
		Rig.weld(head, part, C(piece.offset.Position * scale) * piece.offset.Rotation)
		part.Parent = character
		table.insert(state.extra, part)
	end
end

local function stripe(state, limb, size, offset, tint)
	local part = Rig.hidden("Gear", size)
	part.Transparency = 0
	part.Color = tint
	part.Material = Enum.Material.Fabric
	part.CFrame = limb.CFrame
	Rig.weld(limb, part, offset)
	part.Parent = limb.Parent
	table.insert(state.extra, part)
end

local busy = setmetatable({}, { __mode = "k" })
function Wardrobe.dress(player)
	local character = player.Character
	if not character or not character:FindFirstChild("UpperTorso") then
		return
	end
	busy[character] = (busy[character] or 0) + 1
	local turn = busy[character]
	-- Models first: this can wait, the avatar must not be half dressed meanwhile
	local helmet = Logic.find(Config.Helmets, player:GetAttribute("Helmet") or "none")
	local outfit = Logic.find(Config.Outfits, player:GetAttribute("Outfit") or "own")
	local goggles = Logic.find(Config.Goggles, player:GetAttribute("Goggles") or "none")
	if helmet and helmet.shape then
		Bikes.template("h_" .. helmet.shape)
	end
	if goggles and goggles.lens then
		Bikes.template("goggles")
	end
	if busy[character] ~= turn or not character.Parent then
		return
	end
	local state = worn[character] or { old = {}, extra = {}, names = {} }
	worn[character] = state
	restore(state)
	local covered = helmet and helmet.shape
	local dressed = outfit and outfit.top
	for _, item in character:GetChildren() do
		if item:IsA("Accessory") then
			local handle = item:FindFirstChild("Handle")
			local kind = item.AccessoryType
			local hide = (covered and HAIR[kind]) or (dressed and not HAIR[kind] and not BODY[kind] and FACE[kind] == nil)
			if handle and hide then
				put(state, "hair", 1, handle, "Transparency")
			end
		elseif dressed and item:IsA("Shirt") then
			put(state, "shirt", "", item, "ShirtTemplate")
		elseif dressed and item:IsA("Pants") then
			put(state, "pants", "", item, "PantsTemplate")
		elseif dressed and item:IsA("ShirtGraphic") then
			put(state, "print", "", item, "Graphic")
		end
	end
	if dressed then
		for area, names in AREAS do
			for _, name in names do
				local limb = character:FindFirstChild(name)
				if limb then
					put(state, "color", color(outfit[area]), limb, "Color")
					put(state, "material", Enum.Material.Fabric, limb, "Material")
				end
			end
		end
		local trim = color(outfit.trim)
		local chest = character.UpperTorso
		stripe(state, chest, V(chest.Size.X * 1.03, chest.Size.Y * 0.14, chest.Size.Z * 1.05), C(0, chest.Size.Y * 0.12, 0), trim)
		for _, name in { "LeftUpperArm", "RightUpperArm" } do
			local arm = character:FindFirstChild(name)
			if arm then
				stripe(state, arm, V(arm.Size.X * 1.06, arm.Size.Y * 0.12, arm.Size.Z * 1.06), C(0, -arm.Size.Y * 0.05, 0), trim)
			end
		end
	end
	-- The motocross helmet already has goggles in it: they only change color
	local lens = goggles and goggles.lens
	if covered then
		onHead(state, character, "h_" .. helmet.shape, { body = color(helmet.color), accent = color(helmet.trim), accent2 = color(helmet.trim), red = color({ 210, 30, 50 }), screen = lens and color(lens) })
	end
	if lens and not (helmet and helmet.shape == "cross") then
		onHead(state, character, "goggles", { dark = color(goggles.color), accent2 = color(goggles.color), screen = color(lens) })
	end
	Wardrobe.changed(player, character)
end
Wardrobe.changed = function(...) end

local function watch(player)
	local function again()
		task.spawn(Wardrobe.dress, player)
	end
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		again()
	end)
	player.CharacterAppearanceLoaded:Connect(function(character)
		-- The avatar got its own clothes now: forget what was remembered before
		local state = worn[character]
		if state then
			for _, part in state.extra do
				part:Destroy()
			end
			worn[character] = nil
		end
		again()
	end)
	for _, name in { "Helmet", "Outfit", "Goggles" } do
		player:GetAttributeChangedSignal(name):Connect(again)
	end
	if player.Character then
		again()
	end
end

function Wardrobe.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Wardrobe
