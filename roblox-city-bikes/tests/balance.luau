-- Can a person ride it? A rider with slow reactions tries to hold a wheelie on every vehicle. lune run tests/balance.luau
local L = require("./load")
local Config, Logic, Motion = L.load("Config"), L.load("Logic"), L.load("Motion")

local function ride(key, assist, delay, noise, level, seconds, style, trick)
	local up = {}
	for _, u in Config.Upgrades do up[u.key] = level end
	local info = L.load("Meshes/" .. key .. "/init")
	local stats = Logic.stats(key, up, { scrape = info.scrape })
	local s = Motion.new(0)
	s.speed = math.min(stats.speed, 60) * 0.8 * 0.6
	local input = { throttle = 0.6, brake = 0, steer = 0, wheelie = false, stoppie = false, drift = false, boost = false, trick = "" }
	local seen, held, scraped, falls, best, run = {}, 0, 0, 0, 0, 0
	local dt, t, press, rest = 1 / 60, 0, 0, 0
	local random = math.random
	for frame = 1, seconds * 60 do
		t += dt
		table.insert(seen, { s.pitch, s.turn })
		local old = seen[math.max(1, #seen - math.floor(delay / dt))]
		local pitch, turn = old[1] + (random() - 0.5) * noise, old[2]
		rest -= dt
		if s.pitch <= 0 then
			run = 0
			input.wheelie = rest <= 0 and not s.landed
			s.landed = false
			input.throttle, input.brake = 0.8, 0
			input.trick = ""
		else
			run += dt
			best = math.max(best, run)
			input.wheelie = true
			input.trick = if trick and run > 1 then trick else ""
			local goal = if style == "scrape" then stats.scrape + 2 else Config.Wheelie.Balance
			local ahead = pitch + turn * 0.25
			if style == "hold" then
				input.throttle, input.brake = 1, 0 -- a child who only holds the gas
			else
				input.throttle = if ahead < goal then 1 else 0
				input.brake = if ahead > goal + 7 then 1 else 0
			end
			if s.pitch > 22 then held += dt end
			if s.scraping then scraped += dt end
		end
		if Motion.step(s, input, { hit = true, slope = 0 }, stats, { assist = assist, quad = false }, dt) == "loop" then
			falls += 1
			s.pitch, s.turn, rest = 0, 0, 2.5
			s.speed = 40
			table.clear(seen)
		end
	end
	return held / seconds, scraped / seconds, falls, best, s.speed / 0.8
end

local bad = 0
for _, style in { { "tap", true }, { "tap", false }, { "scrape", true }, { "scrape", false }, { "hold", true }, { "hold", false } } do
	print("--", style[1], "assist", style[2])
	for _, item in Config.Vehicles do
		local h0, s0, f0, b0, v0 = ride(item.key, style[2], 0.2, 5, 0, 60, style[1])
		local h5, s5, f5, b5, v5 = ride(item.key, style[2], 0.2, 5, 5, 60, style[1])
		local ht, _, ft = ride(item.key, style[2], 0.2, 5, 0, 60, style[1], "nohand")
		print(string.format("%-9s stock: up %3d%% scrape %3d%% falls %2d longest %4.1f  %3d km/h | max: up %3d%% scrape %3d%% falls %2d | trick: up %3d%% falls %2d", item.key, h0 * 100, s0 * 100, f0, b0, v0, h5 * 100, s5 * 100, f5, ht * 100, ft))
		if style[1] == "tap" and style[2] and (h0 < 0.7 or f0 > 3) then bad += 1 end
		if style[1] == "tap" and not style[2] and (h0 < 0.35) then bad += 1 end
	end
end
print(bad, "vehicles are not playable")
