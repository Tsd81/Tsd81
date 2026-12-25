-- Parked cars stand on the right side of their street and look the way the lane goes. lune run tests/parked.luau
local L = require("./load")
local CityMap, CityParts, Config = L.load("CityMap"), L.load("CityParts"), L.load("Config")
local cars, wrong = 0, 0
local function right(x, z, dx, dz)
	-- Distance from the middle of the nearest street, to the right of the way it looks
	local best, side = math.huge, 0
	for i = 0, CityMap.N do
		local cx, cz = CityMap.crossing(i, i)
		local off = if math.abs(dx) > math.abs(dz) then z - cz else x - cx
		if math.abs(off) < best then best, side = math.abs(off), if math.abs(dx) > math.abs(dz) then off * dx else -off * dz end
	end
	return side, best
end
CityParts.build(function(piece)
	if piece.car then
		local at, look = piece.cframe.Position, piece.cframe.LookVector
		local side, away = right(at.X, at.Z, look.X, look.Z)
		if away < 45 and math.max(math.abs(look.X), math.abs(look.Z)) > 0.99 then
			cars += 1
			if side <= 0 then wrong += 1 end
		end
	end
end)
local bad = 0
for index = 1, Config.TrafficCars do
	for t = 0, 300, 7 do
		local x, z, turn = CityMap.trafficPlace(index, t, 30)
		if right(x, z, math.cos(turn), math.sin(turn)) < 0 then bad += 1 end
	end
end
print(cars, "parked cars on the streets,", wrong, "look the wrong way;", bad, "moments of traffic on the wrong side")
require("@lune/process").exit(if wrong > 0 or cars == 0 then 1 else 0)
