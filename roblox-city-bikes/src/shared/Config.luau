-- All prices, speeds, rewards and limits live here. Change numbers only in this file.
local Config = {}

Config.GameName = "Wheelie Outlaws"
Config.StoreName = "WheelieOutlaws_v1"
Config.StudsPerKmh = 0.8 -- how many studs per second one km/h on the speedometer is

-- Vehicles ---------------------------------------------------------------------------
-- speed: km/h as sold. accel: 1 = calm, 3 = brutal. grip: cornering. balance: how forgiving the wheelie is (1 = hard, 2 = easy).
-- shape picks the simple spare model: mini, light (e-moto), dirt, street, sport, supermoto, quad.
-- Factory colors are in the module Colors.
Config.Vehicles = {
	{ key = "spark", name = "Tutto Spark 48", kind = "Electric", shape = "mini", price = 0, speed = 60, accel = 1.05, grip = 1.0, balance = 1.8, },
	{ key = "gt54", name = "Riders GT-54", kind = "Electric", shape = "mini", price = 4000, speed = 79, accel = 1.2, grip = 1.0, balance = 1.7, },
	{ key = "falcon", name = "79 Hawk", kind = "Electric", shape = "light", price = 8000, speed = 90, accel = 1.45, grip = 1.05, balance = 1.6, },
	{ key = "lightbee", name = "Sirron Light B", kind = "Electric", shape = "light", price = 12000, speed = 75, accel = 1.4, grip = 1.15, balance = 1.75, },
	{ key = "xxx", name = "Talon XX", kind = "Electric", shape = "light", price = 14000, speed = 79, accel = 1.35, grip = 1.15, balance = 1.85, },
	{ key = "eride", name = "E-Rider Pro", kind = "Electric", shape = "light", price = 20000, speed = 100, accel = 1.7, grip = 1.15, balance = 1.6, },
	{ key = "ultrabee", name = "Sirron Ultra B", kind = "Electric", shape = "light", price = 30000, speed = 95, accel = 1.85, grip = 1.2, balance = 1.65, },
	{ key = "komodo", name = "Talon Dragon", kind = "Electric", shape = "dirt", price = 40000, speed = 105, accel = 2.0, grip = 1.2, balance = 1.6, },
	{ key = "stormbee", name = "Sirron Storm B", kind = "Electric", shape = "dirt", price = 50000, speed = 110, accel = 2.0, grip = 1.2, balance = 1.5, },
	{ key = "varg", name = "Starck Wolf", kind = "Electric", shape = "dirt", price = 90000, speed = 142, accel = 2.8, grip = 1.3, balance = 1.45, },
	{ key = "grom", name = "Hondo Gremlin 125", kind = "Petrol", shape = "street", price = 10000, speed = 97, accel = 1.1, grip = 1.15, balance = 1.9, },
	{ key = "yz250", name = "Yama 250F", kind = "Petrol", shape = "dirt", price = 35000, speed = 130, accel = 1.9, grip = 1.2, balance = 1.55, },
	{ key = "mt07", name = "Yama MT-7", kind = "Petrol", shape = "street", price = 45000, speed = 214, accel = 2.1, grip = 1.3, balance = 1.4, },
	{ key = "sxf450", name = "KTX 450", kind = "Petrol", shape = "dirt", price = 55000, speed = 145, accel = 2.4, grip = 1.25, balance = 1.45, },
	{ key = "smc690", name = "KTX 690 Moto", kind = "Petrol", shape = "supermoto", price = 70000, speed = 200, accel = 2.4, grip = 1.4, balance = 1.5, },
	{ key = "r1", name = "Yama R-One", kind = "Petrol", shape = "sport", price = 120000, speed = 299, accel = 3.0, grip = 1.45, balance = 1.2, },
	{ key = "trx250", name = "Hondo TR 250", kind = "ATV", shape = "quad", price = 15000, speed = 85, accel = 1.2, grip = 1.1, balance = 1.8, },
	{ key = "banshee", name = "Yama Phantom", kind = "ATV", shape = "quad", price = 25000, speed = 120, accel = 1.9, grip = 1.1, balance = 1.5, },
	{ key = "renegade", name = "Can-Do Rebel", kind = "ATV", shape = "quad", price = 50000, speed = 125, accel = 2.2, grip = 1.2, balance = 1.45, },
	{ key = "raptor", name = "Yama Raider 700", kind = "ATV", shape = "quad", price = 65000, speed = 122, accel = 2.3, grip = 1.2, balance = 1.5, },
}
Config.Starter = "spark"

-- Upgrades: every vehicle has its own set. The cost is a share of the vehicle price, never below minCost.
Config.Upgrades = {
	{ key = "motor", name = "Motor", info = "+10% top speed per level", max = 5, share = 0.06, minCost = 300 },
	{ key = "controller", name = "Controller", info = "Harder acceleration, +4% top speed", max = 5, share = 0.05, minCost = 250 },
	{ key = "battery", name = "Battery / Fuel system", info = "+6% top speed, longer boost", max = 5, share = 0.04, minCost = 200 },
	{ key = "brakes", name = "Brakes", info = "Shorter stops, safer wheelies", max = 5, share = 0.03, minCost = 150 },
	{ key = "tires", name = "Tire compound", info = "More grip in corners", max = 5, share = 0.03, minCost = 150 },
	{ key = "suspension", name = "Suspension", info = "Softer landings, wider balance point", max = 5, share = 0.03, minCost = 150 },
}
Config.UpgradeCostGrowth = 1.45
-- Everything at level 5 doubles the top speed: motor +50%, battery +30%, controller +20%
Config.SpeedPerMotor = 0.10
Config.SpeedPerBattery = 0.06
Config.SpeedPerController = 0.04
Config.MaxSpeed = 300 -- km/h, nothing goes faster
Config.AccelOverMax = 1.0 -- speed lost to the limit comes back as acceleration
-- What the battery levels are called (volts, amp-hours, watts); taken from real aftermarket packs
Config.Batteries = {
	{ name = "72V 42Ah", watts = 18000 },
	{ name = "72V Race 42Ah", watts = 30000 },
	{ name = "81V 45Ah", watts = 32000 },
	{ name = "84V 63Ah", watts = 48600 },
	{ name = "84V 75Ah", watts = 64800 },
}
Config.BigBatteries = { -- for vehicles sold with 60 kW already
	{ name = "7.5 kWh Pack", watts = 65000 },
	{ name = "8 kWh Pack", watts = 70000 },
	{ name = "8.5 kWh Pack", watts = 76000 },
	{ name = "9 kWh Pack", watts = 82000 },
	{ name = "10 kWh Pack", watts = 90000 },
}
-- Tire types, changed in the workshop. grip on the street and in the offroad park.
Config.TireTypes = {
	{ key = "stock", name = "Factory tires", price = 0 },
	{ key = "street", name = "Supermoto slicks", price = 1500, road = 1.2, dirt = 0.6 },
	{ key = "knob", name = "Motocross knobbies", price = 1500, road = 0.95, dirt = 1.25 },
}
Config.AccelPerController = 0.08
Config.BrakePerLevel = 0.12
Config.GripPerLevel = 0.05
Config.BalancePerLevel = 0.06

-- Underglow for each vehicle, one payment
Config.Lights = {
	{ key = "off", name = "No underglow", price = 0 },
	{ key = "blue", name = "Blue glow", price = 500, color = { 40, 130, 255 } },
	{ key = "red", name = "Red glow", price = 500, color = { 255, 40, 40 } },
	{ key = "green", name = "Green glow", price = 500, color = { 60, 255, 110 } },
	{ key = "purple", name = "Purple glow", price = 1000, color = { 170, 60, 255 } },
	{ key = "gold", name = "Gold glow", price = 1500, color = { 255, 190, 50 } },
}
-- Every part is painted on its own; each paint is paid once per part
Config.PaintParts = {
	{ key = "frame", name = "Frame" },
	{ key = "body", name = "Plastics" },
	{ key = "seat", name = "Seat" },
	{ key = "rims", name = "Rims" },
	{ key = "fork", name = "Fork and bars" },
}
Config.Paints = {
	{ key = "stock", name = "Factory", price = 0 },
	{ key = "black", name = "Midnight", price = 200, color = { 18, 18, 22 } },
	{ key = "white", name = "Ice", price = 200, color = { 240, 242, 246 } },
	{ key = "silver", name = "Silver", price = 200, color = { 160, 166, 174 } },
	{ key = "red", name = "Cherry", price = 300, color = { 200, 24, 34 } },
	{ key = "blue", name = "Ocean", price = 300, color = { 24, 90, 220 } },
	{ key = "orange", name = "Orange", price = 300, color = { 255, 106, 10 } },
	{ key = "yellow", name = "Yellow", price = 300, color = { 250, 205, 30 } },
	{ key = "lime", name = "Lime", price = 400, color = { 150, 230, 40 } },
	{ key = "pink", name = "Hot Pink", price = 400, color = { 255, 70, 160 } },
	{ key = "purple", name = "Purple", price = 400, color = { 120, 50, 220 } },
	{ key = "gold", name = "Gold", price = 1000, color = { 212, 160, 50 } },
}

-- Helmets and clothes for the rider. "none" and "own" show the player's own avatar.
-- shape: open, full, cross, mohawk, crown. Outfit colors: top, arms, legs, gloves, boots, trim.
Config.Helmets = {
	{ key = "none", name = "No helmet", price = 0 },
	{ key = "open", name = "City Open", price = 0, shape = "open", color = { 30, 32, 38 }, trim = { 230, 230, 234 } },
	{ key = "retro", name = "Retro Cream", price = 300, shape = "open", color = { 236, 222, 190 }, trim = { 120, 60, 30 } },
	{ key = "full", name = "Street Black", price = 600, shape = "full", color = { 20, 20, 24 }, trim = { 90, 94, 104 } },
	{ key = "racer", name = "Racer Red", price = 1200, shape = "full", color = { 206, 26, 34 }, trim = { 245, 245, 248 } },
	{ key = "ice", name = "Ice Blue", price = 1200, shape = "full", color = { 236, 242, 250 }, trim = { 30, 110, 230 } },
	{ key = "cross", name = "Motocross Orange", price = 2000, shape = "cross", color = { 255, 106, 10 }, trim = { 24, 24, 28 } },
	{ key = "crossgreen", name = "Motocross Lime", price = 2000, shape = "cross", color = { 140, 220, 40 }, trim = { 24, 24, 28 } },
	{ key = "mohawk", name = "Pink Mohawk", price = 5000, shape = "mohawk", color = { 24, 24, 28 }, trim = { 255, 60, 160 } },
	{ key = "crown", name = "Wheelie King", price = 25000, shape = "crown", color = { 24, 24, 28 }, trim = { 236, 182, 46 } },
}
Config.Outfits = {
	{ key = "own", name = "My own clothes", price = 0 },
	{ key = "hoodie", name = "Grey Hoodie", price = 0, top = { 110, 114, 120 }, arms = { 110, 114, 120 }, legs = { 38, 44, 60 }, gloves = { 28, 28, 32 }, boots = { 235, 235, 238 }, trim = { 70, 74, 80 } },
	{ key = "black", name = "Black Leather", price = 800, top = { 24, 24, 28 }, arms = { 24, 24, 28 }, legs = { 34, 36, 44 }, gloves = { 18, 18, 20 }, boots = { 20, 20, 22 }, trim = { 150, 154, 162 } },
	{ key = "red", name = "Race Suit Red", price = 1500, top = { 200, 26, 34 }, arms = { 240, 240, 244 }, legs = { 200, 26, 34 }, gloves = { 24, 24, 28 }, boots = { 240, 240, 244 }, trim = { 24, 24, 28 } },
	{ key = "blue", name = "Race Suit Blue", price = 1500, top = { 24, 80, 210 }, arms = { 240, 240, 244 }, legs = { 24, 80, 210 }, gloves = { 24, 24, 28 }, boots = { 24, 24, 28 }, trim = { 250, 205, 30 } },
	{ key = "cross", name = "Motocross Orange", price = 2000, top = { 255, 106, 10 }, arms = { 24, 24, 28 }, legs = { 255, 106, 10 }, gloves = { 240, 240, 244 }, boots = { 24, 24, 28 }, trim = { 245, 245, 248 } },
	{ key = "lime", name = "Motocross Lime", price = 2000, top = { 140, 220, 40 }, arms = { 24, 24, 28 }, legs = { 24, 24, 28 }, gloves = { 140, 220, 40 }, boots = { 24, 24, 28 }, trim = { 245, 245, 248 } },
	{ key = "pink", name = "Neon Pink", price = 3000, top = { 255, 60, 160 }, arms = { 255, 60, 160 }, legs = { 30, 30, 36 }, gloves = { 60, 230, 240 }, boots = { 60, 230, 240 }, trim = { 60, 230, 240 } },
	{ key = "prison", name = "Jail Orange", price = 4000, top = { 240, 120, 30 }, arms = { 240, 120, 30 }, legs = { 240, 120, 30 }, gloves = { 230, 190, 160 }, boots = { 240, 240, 240 }, trim = { 24, 24, 28 } },
	{ key = "gold", name = "Outlaw Gold", price = 25000, top = { 26, 26, 30 }, arms = { 212, 160, 50 }, legs = { 26, 26, 30 }, gloves = { 212, 160, 50 }, boots = { 212, 160, 50 }, trim = { 212, 160, 50 } },
}

-- Goggles go with every helmet, also in first person
Config.Goggles = {
	{ key = "none", name = "No goggles", price = 0 },
	{ key = "smoke", name = "Smoke Lens", price = 400, color = { 30, 32, 38 }, lens = { 60, 66, 76 } },
	{ key = "blue", name = "Blue Mirror", price = 800, color = { 24, 24, 28 }, lens = { 40, 120, 255 } },
	{ key = "fire", name = "Fire Mirror", price = 800, color = { 240, 240, 244 }, lens = { 255, 90, 30 } },
	{ key = "gold", name = "Gold Mirror", price = 5000, color = { 24, 24, 28 }, lens = { 255, 196, 60 } },
}

-- Boost
Config.BoostSeconds = 4
Config.BoostPerBattery = 0.5
Config.BoostRecharge = 9 -- seconds from empty to full
Config.BoostPower = 1.18

-- Wheelie: the bike falls forward below the balance point and backward above it --------
Config.Wheelie = {
	Balance = 58, -- degrees of the balance point
	Scrape = 74, -- from here the rear fender touches the road (each model has its own, between ScrapeMin and ScrapeMax)
	ScrapeMin = 72,
	ScrapeMax = 80,
	LoopOver = 13, -- degrees past the scrape: the bike goes over backwards
	MinSpeed = 8, -- km/h needed to keep the front up
	Start = 0.35, -- seconds before a wheelie counts
	-- With balance help (Settings): gas lifts the front, no gas lets it sink, the rear brake brings it down
	Hold = 54, -- degrees: gas lifts the front quickly to here
	RiseFast = 75, -- degrees per second up to Hold
	RiseSlow = 9, -- degrees per second from Hold to the fender while the gas stays on
	Sink = 13, -- degrees per second down without gas
	BrakeSink = 110, -- degrees per second down with the rear brake held
	BrakeTouch = 38, -- the same for a short touch: a small correction
	BrakeBite = 0.22, -- seconds from a touch to full force
	Weight = 3.1, -- how quickly a bike follows the rider: small = heavy and lazy
	FenderSeconds = 4, -- full gas on the fender for longer than this goes over backwards
	Sway = 1.3, -- degrees of small natural movement
	-- Turning on the rear wheel: only by leaning
	LeanMax = 38, -- degrees
	LeanSpeed = 7.5, -- how quickly the bike leans over: left to right takes about half a second
	LeanTurn = 60, -- how much a lean turns the bike
	LeanKick = 2.1, -- studs: the rear wheel swings out to the other side while the rider stays above the line
	LeanSafe = 34, -- leaning more than this costs height
	Coast = 0.55, -- high on the rear wheel the gas holds the balance and pushes less
	-- Without balance help
	Gravity = 2.6, -- how fast the bike falls away from the balance point
	Throttle = 105, -- degrees per second squared that full throttle lifts with
	Brake = 170, -- degrees per second squared that the rear brake pulls down with
	Pop = 78, -- first kick when the wheelie button is pressed, degrees per second
	Damping = 1.9,
}

-- How the bikes drive (studs and seconds). Change with care, the tests check that riding stays playable.
Config.Motion = {
	Accel = 22, -- times accel of the vehicle
	Brake = 70,
	StoppieBrake = 34,
	Drag = 6,
	Climb = 26, -- how much hills slow down
	Reverse = 9,
	SteerSpeed = 3.6,
	TurnMax = 2.7, -- radians per second at low speed
	Lateral = 78, -- how hard a corner can be taken, times grip
	SideHold = 9,
	DriftHold = 1.7,
	LeanMax = 48,
	LeanGravity = 85,
	CrashSpeed = 35, -- km/h into a wall
}

-- Money for tricks: dollars per second, before the combo multiplier ---------------------
Config.Pay = { Wheelie = 9, Scrape = 24, Stoppie = 16, Drift = 8, Lean = 4, NearMiss = 20, Air = 14 }
Config.Tricks = {
	{ key = "onehand", name = "One-Hander", pay = 8 },
	{ key = "nohand", name = "No-Hander", pay = 14 },
	{ key = "seatfoot", name = "Foot on Seat", pay = 11 },
	{ key = "legout", name = "Leg Out", pay = 9 },
	{ key = "cancan", name = "Can-Can", pay = 13 },
	{ key = "highchair", name = "High Chair", pay = 16 },
	{ key = "seatstand", name = "Seat Stand", pay = 18 },
	{ key = "superman", name = "Superman", pay = 22 },
}
Config.TrickMinSpeed = 15 -- km/h
Config.TrickBalance = 0.72 -- a trick makes the balance this much harder
Config.WheelieTrickBonus = 1.5 -- a trick during a wheelie pays more
Config.Combo = {
	Window = 2.6, -- seconds to start the next move
	Step = 0.25, -- multiplier added by every new move in the chain
	Max = 5,
	MaxPerSecond = 260, -- the server never pays more than this per second of riding
	MaxPay = 25000, -- nor more than this for one combo
}

-- Police ---------------------------------------------------------------------------------
Config.Police = {
	Levels = {
		{ key = "easy", name = "Easy", maxStars = 1, pay = 1, info = "Up to 1 star. Tricks pay x1" },
		{ key = "medium", name = "Medium", maxStars = 3, pay = 1.25, info = "Up to 3 stars. Tricks pay x1.25" },
		{ key = "hard", name = "Hard", maxStars = 5, pay = 1.5, info = "Up to 5 stars. Tricks pay x1.5" },
	},
	-- Units that chase at each number of stars
	Chase = {
		{ cars = 1, bikes = 0, helis = 0 },
		{ cars = 2, bikes = 1, helis = 0 },
		{ cars = 3, bikes = 1, helis = 1 },
		{ cars = 4, bikes = 2, helis = 1 },
		{ cars = 5, bikes = 2, helis = 2 },
	},
	PatrolCars = 3,
	PatrolBikes = 2,
	SpotRange = 150, -- a patrol sees tricks and speeding this close, in studs
	SpotSpeed = 75, -- km/h that counts as speeding near a patrol
	SpotSeconds = 1.2,
	LoseRange = 260, -- farther than this from every unit you are out of sight
	StarUp = 28, -- seconds in sight before the next star
	StarDown = 14, -- seconds out of sight before one star goes away
	BustRange = 15,
	BustSpeed = 14, -- km/h: slower than this next to a police unit and you are being arrested
	BustSeconds = 3.2,
	-- On foot: after a fall, or when you get off, officers leave their vehicles and run after you
	DropRange = 60, -- studs from you where they stop and get out
	RunSpeed = 16, -- studs per second; players walk 18
	CatchRange = 4.5,
	HeadStart = 1.2, -- seconds after getting up when nobody can catch you
	RemountRange = 14, -- studs from the bike to get back on it
	BustedSeconds = 3.2, -- how long BUSTED stays on the screen
	CarSpeed = { 85, 105, 125, 145, 165 }, -- km/h at 1..5 stars
	BikeSpeed = { 95, 120, 140, 160, 185 },
	CatchUp = 1.12, -- far units drive this much faster than the player, up to the speed limits above plus 25%
	Fine = 25, -- dollars every time you get caught
	EscapeBonus = { 50, 100, 250, 500, 1000 }, -- dollars for escaping, by the most stars you had
}

-- Traffic and city -------------------------------------------------------------------------
Config.TrafficCars = 14
Config.TrafficSpeed = 38 -- km/h
Config.DaySeconds = 900 -- one full day and night
Config.DayShare = 0.8 -- part of it that is day
Config.StartHour = 10 -- every new server starts at this hour

-- Codes: spaces and small letters are fine. Every player can use each code once.
Config.Codes = {
	RIDE = 500,
	WHEELIE = 1000,
	SCRAPE = 1500,
	COMBO = 2000,
	POLICE = 2500,
	CLAUDEISTHEBEST = 50000,
	RESPECT = 100000,
	MARTINISTHEBEST = 10000000,
}

-- Items for real Robux. id = 0 means "not on sale yet": the shop then shows "Soon".
-- robux is only a suggestion; the real price is the one you set in Creator Hub.
Config.Passes = {
	{ key = "double", name = "2x Cash", info = "Double money from every combo, forever", id = 0, robux = 249 },
	{ key = "vip", name = "VIP Rider", info = "Gold underglow, VIP tag and +20% escape bonus", id = 0, robux = 149 },
	{ key = "boost", name = "Turbo Pack", info = "Boost lasts twice as long, forever", id = 0, robux = 99 },
}
Config.Products = {
	{ key = "cash1", name = "Pocket Cash", info = "$5,000", cash = 5000, id = 0, robux = 25 },
	{ key = "cash2", name = "Cash Bag", info = "$25,000", cash = 25000, id = 0, robux = 99 },
	{ key = "cash3", name = "Cash Case", info = "$75,000", cash = 75000, id = 0, robux = 249 },
	{ key = "cash4", name = "Cash Vault", info = "$250,000", cash = 250000, id = 0, robux = 699 },
}

-- Sounds: 0 = silent. Paste your own audio ids here if you upload any.
Config.Sounds = { electric = 0, petrol = 0, siren = 0, scrape = 0, crash = 0, cash = 0, heli = 0 }

return Config
