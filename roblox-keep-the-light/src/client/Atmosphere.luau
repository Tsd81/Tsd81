-- Everything that makes the island look and sound real: daylight, fog, rain,
-- storms and the lighthouse beam. Runs only on the player's device.
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)

local Atmosphere = {}
local rgb = Color3.fromRGB
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace

local function anchor(size)
	local item = Instance.new("Part")
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
	item.CastShadow = false
	item.Transparency = 1
	item.Size = size or Vector3.new(1, 1, 1)
	item.Parent = folder
	return item
end
Atmosphere.anchor = anchor

local function emitter(parent, settings)
	local item = Instance.new("ParticleEmitter")
	for key, value in settings do
		item[key] = value
	end
	item.Parent = parent
	return item
end

-- Looks ------------------------------------------------------------------------
-- Muted colours: real daylight by the sea is dull, and the lamps stand out against it.
local LOOKS = {
	day = {
		Brightness = 2.3, Exposure = 0.05, Ambient = rgb(34, 37, 42), Outdoor = rgb(98, 106, 116),
		Density = 0.34, Haze = 1.9, Glare = 0.25, Air = rgb(190, 199, 207), Decay = rgb(106, 116, 128),
		Saturation = -0.2, Contrast = 0.1, Tint = rgb(247, 250, 255), Cover = 0.72, Wave = 0.32, Rain = 0, Fog = 0.4,
	},
	dusk = {
		Brightness = 1.7, Exposure = 0, Ambient = rgb(30, 28, 34), Outdoor = rgb(82, 74, 82),
		Density = 0.4, Haze = 2.6, Glare = 0.7, Air = rgb(212, 164, 128), Decay = rgb(92, 72, 84),
		Saturation = -0.08, Contrast = 0.14, Tint = rgb(255, 242, 230), Cover = 0.66, Wave = 0.4, Rain = 0, Fog = 0.8,
	},
	night = {
		Brightness = 0.75, Exposure = 0.1, Ambient = rgb(9, 11, 16), Outdoor = rgb(24, 30, 41),
		Density = 0.47, Haze = 1.6, Glare = 0, Air = rgb(44, 56, 72), Decay = rgb(14, 18, 26),
		Saturation = -0.28, Contrast = 0.16, Tint = rgb(226, 236, 255), Cover = 0.7, Wave = 0.5, Rain = 0.12, Fog = 1,
	},
	storm = {
		Brightness = 0.45, Exposure = 0.05, Ambient = rgb(8, 10, 14), Outdoor = rgb(20, 25, 33),
		Density = 0.53, Haze = 2.4, Glare = 0, Air = rgb(38, 47, 58), Decay = rgb(12, 15, 20),
		Saturation = -0.36, Contrast = 0.2, Tint = rgb(220, 232, 248), Cover = 0.98, Wave = 1, Rain = 1, Fog = 1,
	},
	white = { -- the white night
		Brightness = 0.8, Exposure = 0.1, Ambient = rgb(14, 17, 21), Outdoor = rgb(34, 40, 48),
		Density = 0.72, Haze = 6, Glare = 0, Air = rgb(78, 88, 98), Decay = rgb(44, 50, 58),
		Saturation = -0.45, Contrast = 0.06, Tint = rgb(232, 240, 250), Cover = 1, Wave = 0.15, Rain = 0, Fog = 4,
	},
}

local function mix(a, b, t)
	local result = {}
	for key, value in a do
		result[key] = if type(value) == "number" then value + (b[key] - value) * t else value:Lerp(b[key], t)
	end
	return result
end

-- Clock time runs from dawn to dusk during the day, and through midnight at night
function Atmosphere.clock(phase, left)
	if phase == "night" then
		return 17.9 + (1 - math.clamp(left / Config.NightLength, 0, 1)) * 12.3
	elseif phase == "day" then
		return 6.2 + (1 - math.clamp(left / Config.DayLength, 0, 1)) * 11.7
	end
	return 6.6
end

function Atmosphere.look(clock, storm, thick)
	local hour = clock % 24
	local daylight = Island.smooth(6, 8.4, hour) * (1 - Island.smooth(16, 17.8, hour))
	local dark = 1 - Island.smooth(5.2, 6.4, hour) * (1 - Island.smooth(17.8, 18.8, hour))
	local look = mix(LOOKS.dusk, LOOKS.day, daylight)
	return mix(look, mix(mix(LOOKS.night, LOOKS.storm, storm), LOOKS.white, thick or 0), dark)
end

local air = Lighting:WaitForChild("Atmosphere")
local grade = Lighting:WaitForChild("Grade")
local clouds = workspace.Terrain:WaitForChild("Clouds")

-- Weather ------------------------------------------------------------------------
local rainSource = anchor(Vector3.new(80, 1, 80))
local rain = emitter(rainSource, {
	Texture = SPARK, EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(75, 90), Lifetime = NumberRange.new(0.45, 0.6),
	Rate = 0, Size = NumberSequence.new(0.16), Squash = NumberSequence.new(3), Transparency = NumberSequence.new(0.55),
	Color = ColorSequence.new(rgb(186, 204, 220)), LightInfluence = 1, LightEmission = 0.1,
	Orientation = Enum.ParticleOrientation.VelocityParallel, Acceleration = Vector3.new(12, 0, 12),
})
local snow = emitter(rainSource, {
	Texture = SMOKE, EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(9, 15), Lifetime = NumberRange.new(2.6, 3.6),
	Rate = 0, Size = NumberSequence.new(0.22, 0.3), Transparency = NumberSequence.new(0.15), Color = ColorSequence.new(rgb(236, 242, 250)),
	LightInfluence = 1, SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(5, 0, 5),
})
local fogSource = anchor(Vector3.new(130, 2, 130))
local fog = emitter(fogSource, {
	Texture = SMOKE, Speed = NumberRange.new(0.5, 1.5), Lifetime = NumberRange.new(9, 13), Rate = 5,
	Size = NumberSequence.new(16, 26), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(0.7, 0.9), NumberSequenceKeypoint.new(1, 1),
	}),
	Color = ColorSequence.new(rgb(176, 190, 202)), LightInfluence = 1, ZOffset = -1, SpreadAngle = Vector2.new(60, 60),
	Acceleration = Vector3.new(0.4, 0, 0.4),
})
-- Spray where the waves break on the cliffs
for index = 1, 12 do
	local x, z = Island.shore(math.rad(165 + index * 11), -1)
	local source = anchor(Vector3.new(16, 1, 16))
	source.Position = Vector3.new(x, 0.5, z)
	emitter(source, {
		Texture = SMOKE, Speed = NumberRange.new(5, 11), Lifetime = NumberRange.new(1, 1.8), Rate = 5, Size = NumberSequence.new(3, 8),
		Transparency = NumberSequence.new(0.8, 1), Color = ColorSequence.new(rgb(224, 232, 236)), LightInfluence = 1,
		Acceleration = Vector3.new(3, -12, 3), SpreadAngle = Vector2.new(30, 30), Rotation = NumberRange.new(0, 360),
	})
end

-- Lighthouse beam -------------------------------------------------------------------
-- Roblox lights reach about 60 studs, so the long beam is a chain of spotlights that
-- travels over the ground plus two see-through beams that draw the light in the fog.
local LAMP = Vector3.new(Island.Lighthouse.x, Island.LampHeight, Island.Lighthouse.z)
local origin = anchor()
origin.Position = LAMP
local lampGlow = Instance.new("PointLight")
lampGlow.Range, lampGlow.Brightness, lampGlow.Color = 45, 3, rgb(255, 226, 176)
lampGlow.Parent = origin
local start = Instance.new("Attachment")
start.Parent = origin
local tip = anchor()
local finish = Instance.new("Attachment")
finish.Parent = tip

local function shaft(width0, width1, near, far)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = start, finish
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = width0, width1
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(rgb(255, 232, 188))
	beam.Transparency = NumberSequence.new(near, far)
	beam.Segments = 12
	beam.Parent = origin
	return beam
end
local shafts = { shaft(2, 44, 0.72, 1), shaft(1.2, 20, 0.62, 1) }

local chain = {}
for index, distance in { 26, 58, 94, 134, 178 } do
	local holder = anchor()
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Range, spot.Angle, spot.Brightness = 60, 44 + index * 5, 9
	spot.Color = rgb(255, 230, 186)
	spot.Shadows = index <= 3
	spot.Parent = holder
	chain[index] = { part = holder, spot = spot, distance = distance }
end

local colorNow
function Atmosphere.setColor(key)
	if key == colorNow then
		return
	end
	colorNow = key
	for _, option in Config.LampColors do
		if option.key == key then
			local color = rgb(option.color[1], option.color[2], option.color[3])
			lampGlow.Color = color
			for _, beam in shafts do
				beam.Color = ColorSequence.new(color)
			end
			for _, link in chain do
				link.spot.Color = color
			end
		end
	end
end

function Atmosphere.setBeam(yaw, lit, operating)
	local direction = Vector3.new(math.sin(math.rad(yaw)), 0, math.cos(math.rad(yaw)))
	tip.Position = LAMP + direction * 215 + Vector3.new(0, -58, 0)
	lampGlow.Enabled = lit
	for _, beam in shafts do
		beam.Enabled = lit and not operating
	end
	for _, link in chain do
		local at = LAMP + direction * link.distance
		local floor = math.max(0, Island.height(at.X, at.Z))
		local position = Vector3.new(at.X, floor + 32, at.Z) - direction * 14
		link.part.CFrame = CFrame.lookAt(position, Vector3.new(at.X, floor, at.Z) + direction * 6)
		link.spot.Enabled = lit
	end
end

-- Sound -----------------------------------------------------------------------------
local sounds, speeds = {}, {}
for name, id in Config.Sounds do
	local spare = Config.SpareSounds[name]
	if id ~= 0 or spare then
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = if id ~= 0 then "rbxassetid://" .. id else spare[1]
		speeds[name] = if id ~= 0 then 1 else spare[2]
		sound.PlaybackSpeed = speeds[name]
		sound.Volume = 0
		sound.Looped = name == "waves" or name == "wind" or name == "rain"
		sound.Parent = SoundService
		sounds[name] = sound
		if sound.Looped then
			sound:Play()
		end
	end
end
function Atmosphere.play(name, volume, pitch)
	local sound = sounds[name]
	if sound then
		sound.Volume = volume or 0.6
		sound.PlaybackSpeed = (pitch or 1) * speeds[name]
		sound:Play()
	end
end
local function loopVolume(name, volume)
	if sounds[name] then
		sounds[name].Volume = volume
	end
end

-- Every frame -------------------------------------------------------------------------
local snowAmount = 0
local stormAmount, thickAmount, flash, nextStrike = 0, 0, 0, 12
local clockNow = 7

function Atmosphere.update(dt, phase, left, storm, camera, thick, chapter)
	chapter = chapter or Config.Chapters[1]
	snowAmount += ((chapter.snow or 0) - snowAmount) * math.min(1, dt * 0.3)
	thickAmount += ((if thick then 1 else chapter.fog or 0) - thickAmount) * math.min(1, dt * 0.4)
	stormAmount += ((if storm then 1 else 0) - stormAmount) * math.min(1, dt * 0.4)
	local target = Atmosphere.clock(phase, left)
	-- The server sends whole seconds, so ease towards them
	local gap = (target - clockNow + 12) % 24 - 12
	clockNow += gap * math.min(1, dt * 1.2)
	local look = Atmosphere.look(clockNow, stormAmount, thickAmount)

	if stormAmount > 0.6 then
		nextStrike -= dt
		if nextStrike <= 0 then
			nextStrike = 7 + math.random() * 12
			flash = 1
			task.delay(0.6 + math.random() * 1.8, Atmosphere.play, "thunder", 0.8, 0.9 + math.random() * 0.2)
		end
	end
	flash = math.max(0, flash - dt * 2.6)
	local strike = flash * (0.6 + 0.4 * math.sin(flash * 40))

	Lighting.ClockTime = clockNow % 24
	Lighting.Brightness = look.Brightness + strike * 3
	Lighting.ExposureCompensation = look.Exposure + strike * 0.5
	Lighting.Ambient = look.Ambient
	Lighting.OutdoorAmbient = look.Outdoor:Lerp(rgb(170, 190, 225), strike * 0.8)
	air.Density, air.Haze, air.Glare = look.Density, look.Haze, look.Glare
	air.Color, air.Decay = look.Air, look.Decay
	grade.Saturation, grade.Contrast, grade.TintColor = look.Saturation, look.Contrast, look.Tint:Lerp(rgb(chapter.tint[1], chapter.tint[2], chapter.tint[3]), 0.6)
	clouds.Cover = look.Cover
	workspace.Terrain.WaterWaveSize = look.Wave

	local at = camera.CFrame.Position
	rainSource.Position = at + Vector3.new(0, 30, 0)
	rain.Rate = 900 * look.Rain * (1 - snowAmount)
	snow.Rate = 260 * snowAmount
	fogSource.Position = Vector3.new(at.X, math.max(0, Island.height(at.X, at.Z)) + 3, at.Z)
	fog.Rate = 6 * look.Fog
	loopVolume("waves", 0.35 + 0.3 * look.Wave)
	loopVolume("wind", 0.12 + 0.5 * stormAmount)
	loopVolume("rain", 0.6 * look.Rain)
end

-- One-off effects ----------------------------------------------------------------------
local function burst(position, settings, amount, life)
	local source = anchor()
	source.Position = position
	emitter(source, settings):Emit(amount)
	task.delay(life, function()
		source:Destroy()
	end)
end

function Atmosphere.burned(x, z, kind)
	local at = Vector3.new(x, math.max(0, Island.height(x, z)) + 3, z)
	local size = if kind == 6 then 5 elseif kind == 3 then 2 else 1
	burst(at, {
		Texture = SMOKE, Rate = 0, Speed = NumberRange.new(4, 12), Lifetime = NumberRange.new(1.2, 2.4), Size = NumberSequence.new(3 * size, 9 * size),
		Transparency = NumberSequence.new(0.45, 1), Color = ColorSequence.new(rgb(206, 214, 214)), LightInfluence = 0.8,
		SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, 6, 0),
	}, 16, 3)
	burst(at, {
		Texture = SPARK, Rate = 0, Speed = NumberRange.new(8, 22), Lifetime = NumberRange.new(0.6, 1.4), Size = NumberSequence.new(0.35, 0),
		Color = ColorSequence.new(rgb(255, 196, 110)), LightEmission = 1, LightInfluence = 0,
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -14, 0),
	}, 26 * size, 2)
end

function Atmosphere.flare(x, z)
	local source = anchor(Vector3.new(0.4, 0.4, 1.6))
	source.Transparency = 0
	source.Material = Enum.Material.Neon
	source.Color = rgb(255, 92, 60)
	source.Position = Vector3.new(x, math.max(0, Island.height(x, z)) + 0.4, z)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = rgb(255, 84, 52), 48, 7, true
	glow.Parent = source
	emitter(source, {
		Texture = SMOKE, Rate = 14, Speed = NumberRange.new(5, 8), Lifetime = NumberRange.new(1.5, 2.5), Size = NumberSequence.new(1, 7),
		Transparency = NumberSequence.new(0.6, 1), Color = ColorSequence.new(rgb(255, 120, 96)), LightInfluence = 0.6, LightEmission = 0.3,
	})
	emitter(source, {
		Texture = SPARK, Rate = 40, Speed = NumberRange.new(6, 14), Lifetime = NumberRange.new(0.3, 0.7), Size = NumberSequence.new(0.3, 0),
		LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(rgb(255, 170, 120)), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -20, 0),
	})
	task.delay(Config.FlareTime, function()
		source:Destroy()
	end)
end

return Atmosphere
