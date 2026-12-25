-- Turns the exported 3D models (folder Meshes) into real parts, one time for each model, and clones them after that.
-- Meshes built in the game are not sent from the server to players, so every player's game builds them here.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Shapes = require(script.Parent.Shapes)
local Config = require(script.Parent.Config)
local Colors = require(script.Parent.Colors)
local Logic = require(script.Parent.Logic)
local Meshes = script.Parent.Meshes

local Bikes = {}
Bikes.simple = false -- true when the game is not allowed to build meshes: simple shapes are used then

local rgb = Color3.fromRGB
-- color, reflectance, material
local LOOK = {
	frame = { rgb(34, 35, 39), 0.06 }, body = { rgb(18, 18, 21), 0.12 }, seat = { rgb(22, 22, 24), 0 }, rims = { rgb(24, 24, 27), 0.08 }, fork = { rgb(28, 28, 32), 0.12 },
	dark = { rgb(28, 29, 32), 0 }, rubber = { rgb(20, 20, 21), 0 }, metal = { rgb(170, 172, 178), 0.18, "Metal" }, metal2 = { rgb(74, 77, 84), 0.08, "Metal" },
	disc = { rgb(150, 152, 158), 0.15, "Metal" }, accent = { rgb(196, 150, 60), 0.15 }, accent2 = { rgb(52, 54, 60), 0.1 }, light = { rgb(235, 240, 250), 0, "Neon" },
	tail = { rgb(190, 10, 14), 0 }, screen = { rgb(60, 130, 190), 0.1 }, chrome = { rgb(215, 217, 222), 0.4, "Metal" }, glass = { rgb(16, 20, 26), 0.25 },
	white = { rgb(232, 234, 238), 0.05 }, blue = { rgb(20, 60, 235), 0, "Neon" }, red = { rgb(225, 20, 24), 0, "Neon" }, wood = { rgb(92, 72, 54), 0, "Wood" }, leaf = { rgb(70, 112, 46), 0, "Grass" },
	engine = { rgb(92, 96, 102), 0, "Metal" }, battery = { rgb(30, 32, 36), 0 }, spring = { rgb(196, 150, 60), 0, "Metal" }, plate = { rgb(238, 238, 240), 0 },
	side = { rgb(24, 24, 27), 0.08 }, decal = { rgb(60, 63, 69), 0.06 }, ink = { rgb(16, 16, 18), 0 }, stitch = { rgb(44, 45, 50), 0 },
}

local function vector(list)
	return Vector3.new(list[1], list[2], list[3])
end

-- Measures of a vehicle in studs: axles, grips, seat, pegs and so on
local infos = {}
function Bikes.info(key)
	if infos[key] then
		return infos[key]
	end
	local info = {}
	for name, value in require(Meshes[key]) do
		info[name] = if type(value) == "table" then vector(value) else value
	end
	infos[key] = info
	return info
end

-- The mesh as Vector3 points and triangles, from the packed text
function Bikes.decode(piece)
	local data = EncodingService:Base64Decode(buffer.fromstring(piece.data))
	local points, faces = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local size = vector(piece.size)
	local sx, sy, sz = size.X / 65535, size.Y / 65535, size.Z / 65535
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local vertices, triangles = table.create(points), table.create(faces)
	local at = 4
	for i = 1, points do
		vertices[i] = Vector3.new(buffer.readu16(data, at) * sx - hx, buffer.readu16(data, at + 2) * sy - hy, buffer.readu16(data, at + 4) * sz - hz)
		at += 6
	end
	for i = 1, faces do
		triangles[i] = { buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1 }
		at += 6
	end
	return vertices, triangles
end

local function meshPart(piece)
	local vertices, triangles = Bikes.decode(piece)
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "no memory left for meshes")
	local ids = mesh:BatchAdd(Enum.MeshAttribute.Vertex, vertices)
	local faces = table.create(#triangles)
	for index, face in triangles do
		faces[index] = { ids[face[1]], ids[face[2]], ids[face[3]] }
	end
	mesh:BatchAdd(Enum.MeshAttribute.Face, faces)
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	-- A finished copy uses less memory than the editable one
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	end)
	local part
	if ok and result == Enum.CreateContentResult.Success and content then
		part = AssetService:CreateMeshPartAsync(content, options)
		mesh:Destroy()
	else
		part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), options)
	end
	return part
end

local function dress(part, zone)
	local look = LOOK[zone] or LOOK.dark
	part.Color = look[1]
	part.Reflectance = look[2]
	part.Material = Enum.Material[look[3] or "SmoothPlastic"]
	if zone == "glass" then
		part.Transparency = 0.15
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = part.Size.Magnitude > 1.2
	part.Name = zone
	part:SetAttribute("Zone", zone)
	return part
end

local function simplePart(piece)
	local part
	if piece.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if piece.shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		elseif piece.shape == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end
	part.Size = piece.size
	return part
end

-- Without meshes: vehicles from simple shapes, everything else as a box of the right size
local function simpleModel(key)
	local list = {}
	local item = Logic.vehicles[key]
	if item then
		local shape = Shapes.of(item)
		for _, piece in shape.pieces do
			table.insert(list, { part = dress(simplePart(piece), piece.zone), zone = piece.zone, group = piece.group, variant = "", offset = piece.cframe + Vector3.new(0, 0, -shape.rear.Z) })
		end
		return list
	end
	for _, piece in Bikes.pieces(key) do
		local part = simplePart({ shape = if piece.zone == "rubber" then "Cylinder" elseif piece.zone == "leaf" then "Egg" else "Block", size = vector(piece.size) })
		table.insert(list, { part = dress(part, piece.zone), zone = piece.zone, group = piece.group, variant = piece.variant, offset = CFrame.new(vector(piece.center)) })
	end
	return list
end

function Bikes.pieces(key)
	local list = {}
	for index = 1, 9 do
		local module = Meshes[key]:FindFirstChild("P" .. index)
		if not module then
			break
		end
		for _, piece in require(module) do
			table.insert(list, piece)
		end
	end
	return list
end

-- The ready pieces of a model: { part, zone, group, variant, offset }. Waits while they are being built.
local built, building = {}, {}
function Bikes.template(key)
	while building[key] do
		task.wait()
	end
	if built[key] then
		return built[key]
	end
	building[key] = true
	local list
	if not Bikes.simple then
		local ok, problem = pcall(function()
			list = {}
			local clock = os.clock()
			for _, piece in Bikes.pieces(key) do
				table.insert(list, { part = dress(meshPart(piece), piece.zone), zone = piece.zone, group = piece.group, variant = piece.variant, offset = CFrame.new(vector(piece.center)) })
				-- A short rest, so the game does not freeze
				if os.clock() - clock > 0.006 then
					task.wait()
					clock = os.clock()
				end
			end
		end)
		if not ok then
			list = nil
			if next(built) == nil then
				Bikes.simple = true
			end
			warn("[Wheelie Outlaws] 3D models are off, using simple shapes. Turn on Allow Mesh / Image APIs in the settings. " .. tostring(problem))
		end
	end
	list = list or simpleModel(key)
	built[key] = list
	building[key] = nil
	return list
end

function Bikes.ready(key)
	return built[key] ~= nil
end

-- Colors of a vehicle: factory ones, then what its owner chose: { frame = "red", ... }
function Bikes.colors(key, paint)
	local colors = {}
	for zone, color in Colors[key] or {} do
		colors[zone] = rgb(color[1], color[2], color[3])
	end
	for zone, choice in paint or {} do
		local item = Logic.find(Config.Paints, choice)
		if item and item.color and colors[zone] then
			colors[zone] = rgb(item.color[1], item.color[2], item.color[3])
		end
	end
	return colors
end

-- "frame=red;seat=gold" to a table and back; this is how the server tells everybody the colors
function Bikes.readPaint(text)
	local paint = {}
	for part, key in string.gmatch(text or "", "(%w+)=(%w+)") do
		paint[part] = key
	end
	return paint
end
function Bikes.writePaint(paint)
	local list = {}
	for _, part in Config.PaintParts do
		if paint[part.key] and paint[part.key] ~= "stock" then
			table.insert(list, part.key .. "=" .. paint[part.key])
		end
	end
	return table.concat(list, ";")
end

-- Which tire pieces to show for the chosen tire type
function Bikes.shows(piece, info, tire)
	if piece.variant == "" then
		return true
	end
	local other = tire ~= nil and tire ~= "stock" and tire ~= info.stockTire
	return piece.variant == (if other then "other" else "stock")
end

-- A copy standing still in the world, for the showroom and parked cars
function Bikes.statue(key, frame, parent, colors, scale, tire)
	local model = Instance.new("Model")
	model.Name = key
	local info = Bikes.info(key)
	for _, piece in Bikes.template(key) do
		if Bikes.shows(piece, info, tire) then
			local part = piece.part:Clone()
			if scale and scale ~= 1 then
				part.Size *= scale
			end
			part.Anchored = true
			part.CFrame = frame * (piece.offset.Rotation + piece.offset.Position * (scale or 1))
			local color = colors and colors[piece.zone]
			if color then
				part.Color = color
			end
			part.Parent = model
		end
	end
	model.Parent = parent
	return model
end

return Bikes
