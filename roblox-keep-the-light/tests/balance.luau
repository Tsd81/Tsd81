-- Simple bots play whole runs. Example, two players of medium skill, 20 runs:
-- lune run tests/balance.luau 2 0.5 3
-- A bot crew plays all 100 days. A lost night sends it back to the checkpoint, like in the game.
local H = require("./harness")
local process = require("@lune/process")
local check = H.check
local env = H.environment({})
local RS = H.place:GetService("ReplicatedStorage")
local Config, Island = env.require(RS.Shared.Config), env.require(RS.Shared.Island)
local Sim = env.require(H.place:GetService("ServerScriptService").Server.Sim)
local players, skill, runs = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 0.5, tonumber(process.args[3]) or 10
for index = 4, #process.args do -- try other numbers without editing Config: Key=value
	local key, value = process.args[index]:match("(%w+)=(.+)")
	Config[key] = tonumber(value)
end
local seed = 1
local function random()
	seed = seed * 16807 % 2147483647
	return seed / 2147483647
end

-- Bots play whole runs, so the balance is measured and not guessed ---------------------
-- skill: how fast the bot reacts and how well it aims
local function play(players, skill, runs)
	local wins, minutes, losses = 0, 0, table.create(10, 0)
	for _ = 1, runs do
		local s = Sim.new(random)
		local bots = {}
		for id = 1, players do
			bots[id] = { sim = Sim.addPlayer(s, id, "keeper"), wait = 0, id = id }
			bots[id].sim.x, bots[id].sim.z = Island.Cottage.x, Island.Cottage.z + 18
		end
		local steps, result = 0, nil
		while not result and steps < 500000 do
			steps += 1
			for _, bot in bots do
				local p = bot.sim
				bot.wait -= 0.1
				local function walk(x, z, stop)
					local dx, dz = x - p.x, z - p.z
					local d = math.sqrt(dx * dx + dz * dz)
					if d <= stop then return true end
					local go = Sim.speed(p) * 0.82 * 0.1 -- detours and slopes
					p.x += dx / d * go
					p.z += dz / d * go
					p.lx, p.lz = dx / d, dz / d
					return false
				end
				p.y = if p.operating then Island.GalleryHeight else Island.height(p.x, p.z)
				if s.cards and not s.votes[bot.id] then Sim.vote(s, bot.id, 1 + math.floor(random() * 2.99)) end
				if p.down or bot.wait > 0 then
					-- waiting
				elseif s.leaking and bot.id == math.min(2, players) then
					if p.operating then Sim.leaveLamp(s, bot.id) bot.wait = 2
					elseif walk(Island.Generator.x, Island.Generator.z, 8) then
						Sim.patch(s, bot.id)
						bot.wait = Config.PatchTime
					end
				elseif s.phase == "night" and bot.id == 1 and not (s.fuel < 14 and p.wood + p.oil == 0 and players == 1) and p.wood + p.oil == 0 then
					if not p.operating then
						if walk(Island.Lighthouse.x + 14, Island.Lighthouse.z + 9, 4) then
							Sim.takeLamp(s, bot.id)
							bot.wait = 3
						end
					else
						local best, score = nil, math.huge
						for _, c in s.creatures do
							local d = math.sqrt((c.x - Island.Generator.x) ^ 2 + (c.z - Island.Generator.z) ^ 2)
							if d < score then best, score = c, d end
						end
						if best then
							local miss = (random() - 0.5) * 2 * (1 - skill) * 14
							Sim.aim(s, bot.id, math.deg(math.atan2(best.x - Island.Lighthouse.x, best.z - Island.Lighthouse.z)) + miss)
							bot.wait = 0.1 + (1 - skill) * 0.5
						end
					end
				else
					if p.operating then Sim.leaveLamp(s, bot.id) bot.wait = 2 end
					local full = Sim.weight(p) >= Sim.bagSize(p) - 0.5
					local fallen
					for _, other in bots do
						if other.sim.down then fallen = other end
					end
					if fallen then
						if walk(fallen.sim.x, fallen.sim.z, 4) then
							bot.wait = Config.ReviveTime
							Sim.revive(s, fallen.id, bot.id)
						end
					elseif (full or (s.phase == "night" and p.wood + p.oil > 0) or s.time < 14) and p.wood + p.oil > 0 then
						if walk(Island.Generator.x, Island.Generator.z, 7) then
							Sim.loadFuel(s, bot.id)
							bot.wait = 1
							if p.wood + p.oil > 0 then p.wood, p.oil = 0, 0 end -- the tank is full
						end
					elseif p.scrap >= 3 then
						if walk(Island.Cottage.x + 5, Island.Cottage.z + 10, 4) then
							Sim.storeScrap(s, bot.id)
							for _, key in { "lens", "tank", "lens", "winch" } do Sim.upgrade(s, key) end
							bot.wait = 2
						end
					else
						local best, score = nil, math.huge
						local wantFuel = s.fuel < Sim.tankSize(s) * 0.9
						for id, item in s.items do
							local d = math.sqrt((item.x - p.x) ^ 2 + (item.z - p.z) ^ 2) + (if (item.kind == "scrap") == wantFuel then 120 else 0) - (if item.kind == "oil" then 40 else 0)
							if d < score and Sim.weight(p) + Config.Weight[item.kind] <= Sim.bagSize(p) then best, score = id, d end
						end
						if best and walk(s.items[best].x, s.items[best].z, 5) then
							Sim.pickup(s, bot.id, best)
							bot.wait = 0.5 + (1 - skill)
						end
					end
				end
			end
			Sim.step(s, 0.1)
			for _, data in s.events do
				if data.type == "finished" then
					if data.won then result = data else
						losses[Sim.chapter(s.night)] += 1
						local total = 0
						for _, value in losses do total += value end
						if total > 60 * runs then result = data end
					end
				end
			end
			s.events = {}
		end
		check("a run always ends", result ~= nil)
		minutes += steps / 600
		if result and result.won then wins += 1 end
	end
	return wins, minutes / runs, losses
end
local wins, minutes, losses = play(players, skill, runs)
local shown = {}
for index, value in losses do shown[index] = string.format("%.1f", value / runs) end
print(string.format("players %d  skill %.1f  finished %d of %d  hours %.1f  losses by chapter %s", players, skill, wins, runs, minutes / 60, table.concat(shown, " ")))
if H.failed > 0 then
	process.exit(1)
end
