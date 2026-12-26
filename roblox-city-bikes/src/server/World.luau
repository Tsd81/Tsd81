-- Builds the city from CityParts: real parts, hidden boxes for parked cars and trunks, and the hills of the park.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CityMap = require(ReplicatedStorage.Shared.CityMap)
local CityParts = require(ReplicatedStorage.Shared.CityParts)

local World = {}

local function label(part, piece)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId[piece.face or "Back"]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Text = piece.text
	local color = piece.textColor or { 255, 255, 255 }
	text.TextColor3 = Color3.fromRGB(color[1], color[2], color[3])
	text.Parent = gui
	gui.Parent = part
end

local function build(piece)
	local part
	if piece.car or piece.tree then
		-- The look is drawn by each player's game; the server only keeps something solid to hit
		part = Instance.new("Part")
		part.Transparency = 1
		if piece.car then
			part.Size = Vector3.new(7.6, 5, 19)
			part.CFrame = piece.cframe * CFrame.new(0, 2.6, 0)
		else
			part.Size = Vector3.new(1.5, 9, 1.5) * piece.scale
			part.CFrame = piece.cframe * CFrame.new(0, 4.5 * piece.scale, 0)
		end
		part.CastShadow = false
	else
		part = if piece.shape == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
		if piece.shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		elseif piece.shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		end
		part.Size = piece.size
		part.CFrame = piece.cframe
		part.Color = Color3.fromRGB(piece.color[1], piece.color[2], piece.color[3])
		part.Material = Enum.Material[piece.material]
		part.Reflectance = piece.reflect or 0
		part.Transparency = piece.glass or 0
		if piece.collide == false then
			part.CanCollide = false
			part.CanQuery = false
			part.CastShadow = false
		end
		if piece.text then
			label(part, piece)
		end
		if piece.tag then
			CollectionService:AddTag(part, piece.tag)
		end
	end
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CanTouch = false
	part.Anchored = true
	return part
end

-- Hills of the offroad park as terrain
local function hills()
	local P = CityMap.Park
	local cell, low, high = 4, -12, 48
	local step = 96
	for x0 = P.x0, P.x1 - 1, step do
		for z0 = P.z0, P.z1 - 1, step do
			local region = Region3.new(Vector3.new(x0, low, z0), Vector3.new(math.min(P.x1, x0 + step), high, math.min(P.z1, z0 + step))):ExpandToGrid(cell)
			local size, corner = region.Size / cell, region.CFrame.Position - region.Size / 2
			local materials, fill = table.create(size.X), table.create(size.X)
			for i = 1, size.X do
				materials[i], fill[i] = table.create(size.Y), table.create(size.Y)
				for j = 1, size.Y do
					materials[i][j], fill[i][j] = table.create(size.Z), table.create(size.Z)
				end
				for k = 1, size.Z do
					local x, z = corner.X + (i - 0.5) * cell, corner.Z + (k - 0.5) * cell
					local ground = CityMap.height(x, z)
					local track = math.abs(z) < 40
					local surface = if CityMap.parkEdge(x, z) < 16 and math.abs(z) > 30 then Enum.Material.Sand elseif track then Enum.Material.Ground elseif CityMap.noise(math.floor(x / 60), math.floor(z / 60)) > 0.55 then Enum.Material.LeafyGrass else Enum.Material.Grass
					for j = 1, size.Y do
						local bottom = corner.Y + (j - 1) * cell
						local full = math.clamp((ground - bottom) / cell, 0, 1)
						materials[i][j][k] = if full <= 0 then Enum.Material.Air elseif ground - bottom > 12 then Enum.Material.Rock else surface
						fill[i][j][k] = full
					end
				end
			end
			workspace.Terrain:WriteVoxels(region, cell, materials, fill)
		end
		task.wait()
	end
end

function World.build()
	local city = Instance.new("Folder")
	city.Name = "City"
	local groups = {}
	local count = 0
	CityParts.build(function(piece, group)
		local parent = groups[group]
		if not parent then
			parent = Instance.new("Model")
			parent.Name = group
			groups[group] = parent
		end
		build(piece).Parent = parent
		count += 1
	end)
	for _, group in groups do
		group.Parent = city
	end
	local sea = Instance.new("Folder")
	sea.Name = "Sea"
	for i = -2, 2 do
		for j = -2, 2 do
			local water = Instance.new("Part")
			water.Anchored, water.CanCollide, water.CanQuery, water.CanTouch, water.CastShadow = true, false, false, false, false
			water.Size = Vector3.new(2000, 2, 2000)
			water.Position = Vector3.new(i * 2000, -8, j * 2000)
			water.Color = Color3.fromRGB(38, 78, 104)
			water.Material = Enum.Material.Glass
			water.Reflectance = 0.2
			water.Parent = sea
		end
	end
	sea.Parent = city
	city.Parent = workspace
	hills()
	World.city = city
	return count
end

return World
