-- Writes the whole city as JSON for the preview pictures. lune run tests/dump_city.luau out.json
local fs, serde, roblox, process = require("@lune/fs"), require("@lune/serde"), require("@lune/roblox"), require("@lune/process")
local luau = require("@lune/luau")
local function load(name)
	return luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, script = { Parent = setmetatable({}, { __index = function(_, k) return k end }) }, require = function(path) return load(string.match(path, "(%w+)$")) end }, { __index = getfenv() }) })()
end
local CityMap, out = load("CityMap"), {}
load("CityParts").build(function(piece, group)
	local size = piece.size
	table.insert(out, { s = piece.shape or "Car", d = size and { size.X, size.Y, size.Z }, m = { piece.cframe:GetComponents() }, c = piece.color, k = piece.material, t = piece.text, tc = piece.textColor, car = piece.car, p = piece.paint, g = piece.glass, face = piece.face })
end)
local P, ground = CityMap.Park, {}
for i = 0, 90 do
	local line = {}
	for j = 0, 90 do
		table.insert(line, CityMap.height(P.x0 + (P.x1 - P.x0) * i / 90, P.z0 + (P.z1 - P.z0) * j / 90))
	end
	table.insert(ground, line)
end
fs.writeFile(process.args[1], serde.encode("json", { pieces = out, ground = ground, park = P, outer = CityMap.Outer }))
print(#out, "pieces")
