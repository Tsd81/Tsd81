-- Builds one hog standing on a CFrame. Uses ReplicatedStorage.Assets.HogMesh when it exists.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local HogModel = {}

local CREAM = Color3.fromRGB(255, 226, 180)
local DARK = Color3.fromRGB(35, 25, 25)

local function part(model, name, size, cframe, color, shape, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = cframe
	p.Parent = model
	return p
end

local function buildFromParts(model, at, scale, color, material)
	local function add(name, x, y, z, size, partColor, partMaterial)
		return part(model, name, Vector3.new(size, size, size) * scale,
			at * CFrame.new(x * scale, y * scale, z * scale), partColor, nil, partMaterial)
	end
	-- Front of the hog is -Z.
	add("Back", 0, 1.7, 0.35, 3, color, material)
	add("Belly", 0, 1.45, -0.35, 2.5, CREAM)
	add("Head", 0, 2.45, -0.75, 1.9, CREAM)
	add("Nose", 0, 2.4, -1.75, 0.38, DARK)
	for _, side in { -1, 1 } do
		add("Eye", side * 0.45, 2.75, -1.5, 0.42, DARK)
		add("Shine", side * 0.4, 2.85, -1.68, 0.14, Color3.new(1, 1, 1))
		add("Ear", side * 0.85, 3.2, -0.45, 0.6, CREAM)
		add("Foot", side * 0.65, 0.3, -0.85, 0.75, CREAM)
	end
	-- Chunky spikes: tilted blocks fanned over the back.
	for row = 0, 2 do
		for column = -2, 2 do
			local angle = CFrame.Angles(math.rad(25 + row * 38), 0, math.rad(column * 28))
			part(model, "Spike", Vector3.new(0.55, 1, 0.55) * scale,
				at * CFrame.new(0, 1.7 * scale, 0.35 * scale) * angle * CFrame.new(0, 1.5 * scale, 0),
				color, Enum.PartType.Block, material)
		end
	end
	add("Strawberry", 0, 3.7, -0.4, 0.75, Color3.fromRGB(230, 40, 50))
	part(model, "Leaf", Vector3.new(0.5, 0.12, 0.5) * scale,
		at * CFrame.new(0, 4.08 * scale, -0.4 * scale), Color3.fromRGB(70, 170, 60), Enum.PartType.Block)
end

local function buildFromMesh(model, template, at, scale)
	local mesh = template:Clone()
	if not mesh:IsA("Model") then
		local wrapper = Instance.new("Model")
		mesh.Parent = wrapper
		mesh = wrapper
	end
	local size = mesh:GetExtentsSize()
	mesh:ScaleTo(mesh:GetScale() * 4 * scale / size.Y)
	for _, item in mesh:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		end
	end
	mesh:PivotTo(at * CFrame.Angles(0, math.rad(Config.MeshTurn), 0))
	local box, extents = mesh:GetBoundingBox()
	local center = at * CFrame.new(0, extents.Y / 2, 0)
	mesh:PivotTo(mesh:GetPivot() + (center.Position - box.Position))
	mesh.Parent = model
end

function HogModel.build(unit, skinName, at)
	local rarity = Config.Rarities[unit.rarity]
	local skin = Config.Skins[skinName]
	local scale = 0.8 + unit.level * 0.12
	local model = Instance.new("Model")
	model.Name = "Hog"

	-- The coloured stand shows the rarity whatever skin or mesh is used.
	local stand = part(model, "Stand", Vector3.new(0.3, 5, 5),
		at * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		rarity.color, Enum.PartType.Cylinder, if unit.rarity >= 4 then Enum.Material.Neon else nil)
	model.PrimaryPart = stand

	local feet = at * CFrame.new(0, 0.3, 0)
	local template = ReplicatedStorage.Assets:FindFirstChild("HogMesh")
	if template and not skin then
		buildFromMesh(model, template, feet, scale)
	else
		buildFromParts(model, feet, scale, if skin then skin.color else rarity.color, skin and skin.material)
	end

	if unit.rarity >= 4 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(rarity.color)
		sparkles.LightEmission = 0.7
		sparkles.Rate = 4 + unit.rarity
		sparkles.Lifetime = NumberRange.new(1, 2)
		sparkles.Speed = NumberRange.new(2, 4)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new(0.35)
		sparkles.Parent = stand
	end

	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(6, 1.2)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 5.2 * scale, 0)
	sign.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = rarity.color
	label.TextStrokeTransparency = 0
	label.Text = rarity.name .. (if unit.level > 1 then "  Lv" .. unit.level else "")
	label.Parent = sign
	sign.Parent = stand
	return model
end

return HogModel
