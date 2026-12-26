-- The city: parked cars and traffic keep to the right, buildings stay off the bent streets. lune run tests/parked.luau
local L = require("./load")
local CityMap, CityParts, Config = L.load("CityMap"), L.load("CityParts"), L.load("Config")
-- The middle of every street, walked in small steps: place and direction in the world
local streets = {}
for i = 0, CityMap.N do
	local at = if i == 0 then -CityMap.Half - CityMap.Ring / 2 elseif i == CityMap.N then CityMap.Half + CityMap.Ring / 2 else (i - CityMap.N / 2) * CityMap.Pitch
	for s = -CityMap.Half, CityMap.Half, 6 do
		for _, way in { { at, s, 0, 1 }, { s, at, 1, 0 } } do
			local x, z = CityMap.bend(way[1], way[2])
			local dx, dz = CityMap.bendWay(way[1], way[2], way[3], way[4])
			table.insert(streets, { x = x, z = z, dx = dx, dz = dz, ring = i == 0 or i == CityMap.N })
		end
	end
end
-- Distance to the nearest street that runs the same way, and whether the place is on the right of the way it looks
local function right(x, z, dx, dz)
	local best, side = math.huge, 0
	for _, p in streets do
		if math.abs(p.dx * dx + p.dz * dz) > 0.9 then
			local ox, oz = x - p.x, z - p.z
			local far = ox * ox + oz * oz
			if far < best then
				best, side = far, dx * oz - dz * ox
			end
		end
	end
	return side, math.sqrt(best)
end
local cars, wrong, off = 0, 0, 0
CityParts.build(function(piece)
	if piece.car and piece.car ~= "police" then
		local at, look = piece.cframe.Position, piece.cframe.LookVector
		local side, away = right(at.X, at.Z, look.X, look.Z)
		cars += 1
		if side <= 0 then wrong += 1 end
		if away > 48 then off += 1 end
	end
end)
local bad, inside = 0, 0
for index = 1, Config.TrafficCars do
	for t = 0, 300, 13 do
		local x, z, turn = CityMap.trafficPlace(index, t, 30)
		local side, away = right(x, z, math.cos(turn), math.sin(turn))
		if side < 0 and away < 40 then bad += 1 end
		for _, s in CityMap.Solids do
			if CityMap.inside(s, x, z, 5) then inside += 1 end
		end
	end
end
local near = 0
for _, s in CityMap.Solids do
	for _, p in streets do
		if not p.ring and CityMap.inside(s, p.x, p.z, 27) then near += 1 end
	end
end
print(cars, "parked cars on the streets,", wrong, "look the wrong way,", off, "far from a street;", bad, "moments of traffic on the wrong side,", inside, "in a building;", near, "buildings too near a street")
require("@lune/process").exit(if wrong + off + bad + inside + near > 0 or cars == 0 then 1 else 0)
