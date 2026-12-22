-- All balance numbers, prices, product IDs and sound IDs live here.
local Config = {}

Config.GameName = "Keep the Light"
Config.MaxPlayers = 5
Config.Nights = 10
Config.StormNights = { [3] = true, [6] = true, [9] = true, [10] = true }

-- Time, in seconds
Config.FirstDay = 100
Config.DayLength = 75
Config.NightLength = 90
Config.EndScreen = 20
Config.DarkLimit = 40 -- the run is lost after the lamp stays dark this long at night

-- Lamp and fuel
Config.StartFuel = 45
Config.TankSize = 100
Config.FuelDrain = 0.8 -- per second at night
Config.DrainGrowth = 0.04 -- added every night
Config.StormDrain = 1.2
Config.Fuel = { wood = 8, oil = 25 }
Config.BeamSweep = 24 -- degrees per second when nobody aims
Config.BeamTurn = 55 -- degrees per second when a player aims
Config.BeamHalfWidth = 7 -- degrees
Config.BeamDamage = 70 -- per second
Config.BeamMinRange = 14
Config.BeamMaxRange = 250

-- Players
Config.WalkSpeed = 17
Config.CarrySlow = 0.7 -- speed lost per unit carried
Config.BagSize = 5
Config.Weight = { wood = 1, oil = 2, scrap = 1 }
Config.Health = 100
Config.Regen = 2
Config.RegenDelay = 6
Config.ReviveTime = 4
Config.SecondWind = 8 -- a lone player stands up once per run after this many seconds
Config.BatteryDrain = 5
Config.BatteryCharge = 10
Config.FlashRange = 42
Config.FlashAngle = 26
Config.FlashSlow = 0.3 -- creature speed left while lit
Config.FlashDamage = 6
Config.WorldRadius = 260

-- Flares
Config.StartFlares = 1
Config.MaxFlares = 3
Config.FlareCost = 2
Config.FlareTime = 10
Config.FlareRadius = 22
Config.FlareDamage = 35

-- Things that wash ashore every dawn, for one player. Each extra player adds ItemsPerPlayer of that.
Config.Items = { wood = 11, oil = 3, scrap = 5 }
Config.ItemsPerPlayer = 0.6

-- Creatures from the sea
Config.MaxAlive = 40
Config.BaseCount = 3
Config.CountPerNight = 2.1
Config.CountPerPlayer = 0.9
Config.SoloCount = 0.85 -- fewer creatures for a lone keeper
Config.StormCount = 1.3
Config.HealthGrowth = 0.28
Config.HealthPerPlayer = 0.35 -- tougher creatures for bigger crews
Config.DarkSpeed = 1.25
Config.Sight = 45
Config.HitTime = 1.4
Config.FuelPerHit = 2
Config.Creatures = {
	{ name = "Drowned", hp = 60, speed = 9, damage = 18, scale = 1, from = 1, share = 1 },
	{ name = "Crawler", hp = 35, speed = 15, damage = 12, scale = 0.85, from = 3, share = 0.3 },
	{ name = "Bosun", hp = 220, speed = 6.5, damage = 34, scale = 1.75, from = 5, share = 0.12 },
	-- Stands at the waterline and sings: the lamp turns slowly until she burns
	{ name = "Siren", hp = 80, speed = 10, damage = 10, scale = 1.05, from = 7, share = 0.06, sings = true },
	-- Only its eyes show until light touches it
	{ name = "Shade", hp = 45, speed = 11, damage = 20, scale = 1, from = 4, share = 0.18 },
	{ name = "The Deep One", hp = 620, speed = 3.4, damage = 45, scale = 5, from = 99, share = 0, boss = true },
	{ name = "Castaway", hp = 1, speed = 13, damage = 0, scale = 0.8, from = 99, share = 0, friend = true },
}
Config.SirenPull = 0.5 -- lamp speed left for each singing siren
Config.BossSight = 26

-- What makes each night different. The crew learns it at dawn and can prepare.
Config.FixedEvents = { [1] = "calm", [2] = "castaway", [5] = "giant", [10] = "giant" }
Config.Events = {
	calm = { name = "A quiet night", info = "Learn the lamp while you can" },
	castaway = { name = "A voice on the beach", info = "Bring the castaway to the cottage before dawn", random = true },
	swarm = { name = "The crawling tide", info = "Many crawlers, all of them weak", random = true, only = 2, count = 1.4, hp = 0.6 },
	fog = { name = "The white night", info = "Fog hides everything past a few steps", random = true, count = 0.9 },
	leak = { name = "Burst pipes", info = "The tank will leak. Keep somebody near the generator", random = true, count = 0.9 },
	siren = { name = "The singing", info = "Sirens hold the lamp. Burn them first", random = true, count = 0.85 },
	shades = { name = "Eyes in the dark", info = "Shades walk tonight. Only light shows them", random = true, only = 5, count = 0.9 },
	giant = { name = "The Deep One", info = "Something enormous is rising from the sea", count = 0.6 },
}
Config.SirenTimes = { 80, 58, 36 } -- seconds left in the night
Config.GiantTime = 76
Config.CastawayTime = 80
Config.LeakTimes = { 70, 34 }
Config.LeakDrain = 3
Config.PatchTime = 2.5
Config.CastawayReward = { scrap = 8, shells = 25 }
Config.GiantReward = { scrap = 12, shells = 60 }

-- At dawn the crew votes for one of three cards. Cards last until the run ends and are free.
Config.CardTime = 25
Config.Cards = {
	{ key = "scrap", name = "Tide's Gift", info = "+10 scrap right now" },
	{ key = "oil", name = "Oil Slick", info = "+50 fuel right now" },
	{ key = "flares", name = "Signal Box", info = "2 flares for every keeper" },
	{ key = "beam", name = "Burning Lens", info = "The beam burns 25% stronger", mod = "beam", times = 1.25 },
	{ key = "width", name = "Wide Flame", info = "The beam is wider", mod = "width", add = 2 },
	{ key = "speed", name = "Dry Boots", info = "Everyone walks faster", mod = "speed", add = 2 },
	{ key = "bag", name = "Deep Pockets", info = "Everyone carries 1 more", mod = "bag", add = 1 },
	{ key = "armor", name = "Salt Skin", info = "Creatures hurt you 25% less", mod = "armor", times = 0.75 },
	{ key = "drain", name = "Long Wick", info = "The lamp burns 15% less fuel", mod = "drain", times = 0.85 },
	{ key = "battery", name = "Dry Cells", info = "Torches last twice as long", mod = "battery", times = 0.5 },
	{ key = "blood", name = "Blood Tide", info = "Danger: 30% more creatures, 60% more Shells", mod = "crowd", times = 1.3, mod2 = "shells", times2 = 1.6, danger = true },
}

-- Upgrades for the current run, paid with shared scrap at the workbench
Config.Upgrades = {
	{ key = "lens", name = "Clean Lens", info = "Wider and stronger beam", costs = { 4, 8, 14 } },
	{ key = "tank", name = "Bigger Tank", info = "+40 fuel capacity", costs = { 4, 8, 14 } },
	{ key = "winch", name = "Oiled Winch", info = "The lamp turns faster", costs = { 3, 6, 10 } },
}
Config.LensWidth = 1.5
Config.LensDamage = 0.25
Config.TankStep = 40
Config.WinchStep = 25

-- Permanent roles, bought with Shells
Config.Classes = {
	{ key = "keeper", name = "Keeper", cost = 0, info = "No bonus. Every keeper starts here." },
	{ key = "stoker", name = "Stoker", cost = 150, info = "Fuel you load is worth 30% more" },
	{ key = "runner", name = "Runner", cost = 250, info = "Faster, and carries 1 more" },
	{ key = "medic", name = "Medic", cost = 250, info = "Revives twice as fast, with full health" },
	{ key = "gunner", name = "Lampwright", cost = 400, info = "The beam is 25% stronger while you aim" },
}

-- Shells earned
Config.ShellsBase = 10
Config.ShellsPerNight = 5
Config.ShellsPerKill = 1
Config.ShellsForWin = 150

-- Paste the IDs from Creator Hub > Monetization. While an ID is 0 the item shows "Soon".
-- Nothing here is random: players always see exactly what they buy.
Config.Passes = {
	{ key = "supporter", id = 0, price = 149, name = "Supporter", info = "1 extra flare every dawn and a golden torch" },
}
Config.Products = {
	{ key = "shells200", id = 0, price = 49, name = "Handful of Shells", info = "200 Shells", shells = 200 },
	{ key = "shells1000", id = 0, price = 199, name = "Chest of Shells", info = "1,000 Shells", shells = 1000 },
}

-- Paste sound IDs after uploading the files from the sounds folder. 0 means silent.
Config.Sounds = { waves = 0, wind = 0, rain = 0, thunder = 0, horn = 0, creature = 0, hit = 0, generator = 0 }
-- Until then these sounds, which ship inside Roblox, fill in. { file, speed }
Config.SpareSounds = {
	waves = { "rbxasset://sounds/action_swim.mp3", 0.45 },
	wind = { "rbxasset://sounds/action_falling.ogg", 0.5 },
	hit = { "rbxasset://sounds/action_jump_land.mp3", 0.8 },
	generator = { "rbxasset://sounds/action_jump_land.mp3", 0.45 },
	creature = { "rbxasset://sounds/impact_water.mp3", 0.5 },
	thunder = { "rbxasset://sounds/impact_water.mp3", 0.25 },
}

Config.Journal = {
	"Day 1. The company promised a crew of six. There is one plate on the table and it is still warm.",
	"Day 4. The horn sounded twice last night. I did not touch the horn.",
	"Day 9. They stop at the edge of the beam. They do not like to be seen. I would not either.",
	"Day 13. Found my own coat on the beach. I was wearing my coat.",
	"Day 20. The big one wears a bosun's whistle. It blew the tune for 'all hands'.",
	"Day 26. They are not climbing out of the sea to hurt us. They are climbing out to put out the light.",
	"Day 31. If the light dies, whatever sleeps below will think it is home time.",
	"Day 40. A ship answered. Ten nights, she said. Keep the light ten nights and she will find us.",
}

return Config
