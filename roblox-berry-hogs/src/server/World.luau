-- Builds the island, six plots, the egg pedestal and the sell ring.
local World = {}

World.PlotCount = 6
World.SellPosition = Vector3.new(0, 0, 17)
World.EggPosition = Vector3.new(0, 0, -17)

local function part(parent, name, size, cframe, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props or {} do
		p[key] = value
	end
	p.CFrame = cframe
	p.Parent = parent
	return p
end

-- A flat disc whose top is at the given height.
local function disc(parent, name, radius, height, position, color, props)
	props = props or {}
	props.Shape = Enum.PartType.Cylinder
	return part(parent, name, Vector3.new(height, radius * 2, radius * 2),
		CFrame.new(position - Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, props)
end

local function sign(parent, name, text, offset, color)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromScale(14, 2.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	gui.MaxDistance = 160
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
	return label
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function tree(parent, position, scale)
	part(parent, "Trunk", Vector3.new(2, 8, 2) * scale, CFrame.new(position + Vector3.new(0, 4 * scale, 0)),
		Color3.fromRGB(125, 82, 50))
	for i, size in { 9, 7, 4.5 } do
		part(parent, "Leaves", Vector3.new(size, 3, size) * scale,
			CFrame.new(position + Vector3.new(0, (6 + i * 2.6) * scale, 0)) * CFrame.Angles(0, i * 0.6, 0),
			Color3.fromRGB(70 + i * 12, 165 + i * 12, 75))
	end
end

function World.build()
	local root = folder(workspace, "World")
	local map = folder(root, "Map")
	disc(map, "Grass", 100, 8, Vector3.new(0, 0, 0), Color3.fromRGB(126, 205, 92))
	disc(map, "Sand", 110, 8, Vector3.new(0, -1.5, 0), Color3.fromRGB(245, 220, 150))
	part(map, "Water", Vector3.new(1200, 1, 1200), CFrame.new(0, -5, 0), Color3.fromRGB(70, 185, 235),
		{ CanCollide = false, Transparency = 0.15 })
	disc(map, "Plaza", 30, 0.4, Vector3.new(0, 0.3, 0), Color3.fromRGB(250, 235, 200))

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Spawn"
	spawnPad.Size = Vector3.new(8, 0.4, 8)
	spawnPad.CFrame = CFrame.new(0, 0.4, 0)
	spawnPad.Anchored = true
	spawnPad.Neutral = true
	spawnPad.Color = Color3.fromRGB(255, 255, 255)
	spawnPad.Material = Enum.Material.SmoothPlastic
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Parent = map

	local sell = disc(root, "SellRing", 8, 0.4, World.SellPosition + Vector3.new(0, 0.6, 0),
		Color3.fromRGB(255, 70, 80), { Material = Enum.Material.Neon })
	sign(sell, "Sign", "SELL BERRIES", 8, Color3.fromRGB(255, 240, 120))

	local egg = folder(root, "EggStand")
	disc(egg, "Pedestal", 5, 2, World.EggPosition + Vector3.new(0, 2.3, 0), Color3.fromRGB(255, 255, 255))
	local shell = part(egg, "Egg", Vector3.new(6, 8, 6), CFrame.new(World.EggPosition + Vector3.new(0, 6.3, 0)),
		Color3.fromRGB(255, 205, 70))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	sign(shell, "Sign", "HATCH AN EGG", 7, Color3.fromRGB(255, 255, 255))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EggPrompt"
	prompt.ActionText = "See odds & hatch"
	prompt.ObjectText = "Egg"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = shell

	local plotFolder = folder(root, "Plots")
	local plots = {}
	for index = 1, World.PlotCount do
		local angle = (index - 1) * math.pi * 2 / World.PlotCount
		local direction = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local position = direction * 66
		local base = CFrame.lookAt(position + Vector3.new(0, 0.5, 0), Vector3.new(0, 0.5, 0))
		local container = folder(plotFolder, "Plot" .. index)
		local floor = part(container, "Floor", Vector3.new(36, 1, 36), base, Color3.fromRGB(196, 146, 98))
		for _, side in { -1, 1 } do
			part(container, "Fence", Vector3.new(1, 2, 36), base * CFrame.new(side * 18, 1, 0),
				Color3.fromRGB(255, 250, 240))
		end
		part(container, "Fence", Vector3.new(36, 2, 1), base * CFrame.new(0, 1, 18), Color3.fromRGB(255, 250, 240))
		local label = sign(floor, "Sign", "Free plot", 13, Color3.fromRGB(255, 255, 255))

		local top = base * CFrame.new(0, 0.5, 0)
		local slots = {}
		for slot = 0, 7 do
			-- Two rows of four at the back of the plot. -Z points to the middle of the island.
			local x = (slot % 4 - 1.5) * 8.5
			local z = if slot < 4 then 4 else 12
			slots[slot + 1] = top * CFrame.new(x, 0, z)
		end
		plots[index] = {
			index = index,
			container = container,
			hogs = folder(container, "Hogs"),
			berries = folder(container, "Berries"),
			label = label,
			top = top,
			slots = slots,
			entry = top * CFrame.new(0, 3.5, -14),
			owner = nil,
		}
		local between = angle + math.pi / World.PlotCount
		tree(map, Vector3.new(math.sin(between), 0, math.cos(between)) * 82, 1 + (index % 3) * 0.25)
	end
	return plots
end

return World
