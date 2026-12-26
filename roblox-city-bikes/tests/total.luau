-- What it costs to own and max out everything. lune run tests/total.luau
local L = require("./load")
local Config, Logic = L.load("Config"), L.load("Logic")
local bikes, ups, kinds = 0, 0, {}
for _, v in Config.Vehicles do
	local up = 0
	for _, u in Config.Upgrades do
		for level = 0, u.max - 1 do up += Logic.upgradeCost(v.key, u.key, level) end
	end
	bikes += v.price; ups += up
	local k = kinds[v.kind] or { 0, 0 }; k[1] += v.price; k[2] += up; kinds[v.kind] = k
	print(string.format("%-9s price %7d  upgrades %7d  total %7d", v.key, v.price, up, v.price + up))
end
for k, x in kinds do print(k, x[1], x[2], x[1] + x[2]) end
print("bikes", bikes, "upgrades", ups, "total", bikes + ups)
local function all(list) local s = 0; for _, i in list do s += i.price end; return s end
local extra = (all(Config.Lights) + all(Config.Paints) * #Config.PaintParts + all(Config.TireTypes)) * #Config.Vehicles
print("every color, light and tire", extra, "gear", all(Config.Helmets) + all(Config.Outfits) + all(Config.Goggles))
local codes = 0; for _, c in Config.Codes do codes += c end
print("codes", codes)
