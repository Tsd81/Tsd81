-- All balance numbers, prices and product IDs live here.
local Config = {}

Config.GameName = "Berry Hogs"
Config.StartCoins = 25
Config.MaxUnits = 8
Config.MaxLevel = 5
Config.MergeCount = 3
Config.LevelPower = 4 -- value multiplier for each merge level
Config.DropInterval = 4 -- seconds between berries for each hog
Config.MaxBerries = 40 -- uncollected berries allowed on one plot
Config.PickupRadius = 7
Config.SellRadius = 9

Config.EggCosts = { 10, 15 } -- the first two eggs are affordable at once
Config.EggGrowth = 1.25
Config.RebirthCost = 1500
Config.RebirthGrowth = 2.5

-- Weights must sum to 1000 (0.1% each), so displayed odds are exact.
Config.Rarities = {
	{ name = "Common", weight = 600, value = 1, color = Color3.fromRGB(176, 118, 72) },
	{ name = "Uncommon", weight = 250, value = 3, color = Color3.fromRGB(92, 190, 92) },
	{ name = "Rare", weight = 100, value = 8, color = Color3.fromRGB(70, 140, 255) },
	{ name = "Epic", weight = 40, value = 25, color = Color3.fromRGB(170, 85, 255) },
	{ name = "Legendary", weight = 9, value = 80, color = Color3.fromRGB(255, 180, 30) },
	{ name = "Secret", weight = 1, value = 500, color = Color3.fromRGB(255, 60, 120) },
}

-- Paste the IDs from Creator Hub > Monetization. While an ID is 0 the item shows "Soon".
-- affectsEggs: hidden for players in regions that restrict paid random items.
Config.Passes = {
	{ key = "DoubleCash", id = 0, price = 199, name = "2x Cash", info = "Sold berries are worth double, forever", affectsEggs = true },
	{ key = "AutoCollect", id = 0, price = 149, name = "Auto-Collect", info = "Berries fly into your basket by themselves" },
}
Config.Products = {
	{ key = "Coins500", id = 0, price = 25, name = "Handful of Coins", info = "500 coins", coins = 500, affectsEggs = true },
	{ key = "Coins2500", id = 0, price = 79, name = "Bag of Coins", info = "2,500 coins", coins = 2500, affectsEggs = true },
	{ key = "Coins10000", id = 0, price = 199, name = "Vault of Coins", info = "10,000 coins", coins = 10000, affectsEggs = true },
	{ key = "Luck", id = 0, price = 49, name = "Luck Boost (15 min)", info = "Eggs roll twice, best one wins. Rare or better: 15% becomes 27.75%", luck = 900, affectsEggs = true },
	{ key = "SkipRebirth", id = 0, price = 99, name = "Skip Rebirth", info = "Rebirth now: +1x earnings. Coins and hogs reset", rebirth = true, affectsEggs = true },
	{ key = "SkinCyber", id = 0, price = 49, name = "Cyber Skin", info = "Look only", skin = "Cyber" },
	{ key = "SkinGalaxy", id = 0, price = 49, name = "Galaxy Skin", info = "Look only", skin = "Galaxy" },
	{ key = "SkinLava", id = 0, price = 49, name = "Lava Skin", info = "Look only", skin = "Lava" },
	{ key = "SkinDiamond", id = 0, price = 49, name = "Diamond Skin", info = "Look only", skin = "Diamond" },
	{ key = "SkinShadow", id = 0, price = 49, name = "Shadow Skin", info = "Look only", skin = "Shadow" },
}
Config.Skins = {
	Cyber = { color = Color3.fromRGB(0, 235, 255), material = Enum.Material.Neon },
	Galaxy = { color = Color3.fromRGB(105, 60, 200), material = Enum.Material.Glass },
	Lava = { color = Color3.fromRGB(255, 90, 20), material = Enum.Material.Neon },
	Diamond = { color = Color3.fromRGB(190, 240, 255), material = Enum.Material.Glass },
	Shadow = { color = Color3.fromRGB(35, 30, 45), material = Enum.Material.Slate },
}
Config.DailySkinCount = 3

-- One code per TikTok video, same reward: redemptions show which video brought players.
-- Each player can use one code in total.
Config.Codes = { BERRY = true, GOLDEN = true, SECRET = true }
Config.CodeCoins = 500
Config.CodeRarity = 3

-- Turn the imported HogMesh if it faces the wrong way (degrees).
Config.MeshTurn = 180

-- Built-in Studio sounds. Replace with your own rbxassetid://... after uploading audio.
Config.Sounds = {
	Collect = { id = "rbxasset://sounds/snap.mp3", volume = 0.25 },
	Sell = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35 },
	Hatch = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 },
	Music = { id = "", volume = 0.15 },
}

return Config
