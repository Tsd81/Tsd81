-- Writes the shapes of vehicles as JSON for a preview picture: lune run tests/dump.luau out.json
local fs, luau, roblox, net, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/net"), require("@lune/process")
local serde = require("@lune/serde")
local cache = {}
local function load(name)
	if cache[name] then return cache[name] end
	local env = { script = { Parent = setmetatable({}, { __index = function(_, key) return key end }) }, require = load }
	for _, key in { "Vector3", "CFrame", "Color3" } do env[key] = roblox[key] end
	cache[name] = luau.load(luau.compile(fs.readFile("src/shared/" .. name .. ".luau")), { debugName = name, environment = env })()
	return cache[name]
end
local Config, Shapes = load("Config"), load("Shapes")
local out = {}
for _, item in Config.Vehicles do
	local shape = Shapes.of(item)
	local colors = Shapes.colors(item)
	local list = {}
	for _, piece in shape.pieces do
		local c = colors[piece.zone] or error("no color " .. piece.zone)
		table.insert(list, { s = piece.shape, z = { piece.size.X, piece.size.Y, piece.size.Z }, m = { piece.cframe:GetComponents() }, c = { c.R, c.G, c.B }, mat = piece.material or "Plastic", g = piece.group })
	end
	table.insert(out, { key = item.key, name = item.name, pieces = list })
	print(item.key, #list)
end
fs.writeFile(process.args[1], serde.encode("json", out))
