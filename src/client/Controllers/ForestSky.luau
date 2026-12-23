--!strict
-- Day and night in the Enchanted Forest: blends Config/ForestSky between Day and Night from the shared clock.
-- The two skies cannot be blended, so they are swapped at the middle of dusk and dawn while the mist is thickest.
-- In an opening of the leaf roof the light is a little brighter (Controllers/LeafLight).
-- Under the lake (attribute Realm = "Cave", Controllers/CaveFx) the cave has its own fixed light.
-- Also drives fireflies, the fairy dust that follows the camera, and the glow level GlowPulse uses.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Moods = require(Shared.Config.ForestSky)
local DayCycle = require(Shared.Logic.DayCycle)

local STEP = 0.25
local EASE = 0.4 -- most the darkness may change per second: a forced day or night (test button) fades in
local BIOME_IN, BIOME_OUT, BIOME_HALF = 300, 1090, 47 -- dust falls only inside the biome wedge

local ForestSky = {}
ForestSky.Glow = 0.6 -- current strength of every glowing thing (GlowPulse)
ForestSky.Ritual = 0 -- 0..1 while the fairies dance (Controllers/FairyDance sets it)
ForestSky.Open = 0 -- 0 under the leaves .. 1 in a clearing (Controllers/LeafLight sets it)
ForestSky.Dark = 0 -- 0 day .. 1 night, as shown on this screen

local D, N, O, CAVE = Moods.Day, Moods.Night, Moods.Opening, Moods.Cave

local OUTSIDE: { [string]: number } = { EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0 }

local function num(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local flies: { [ParticleEmitter]: number } = {}

local function trackFlies(d: Instance)
	if d:IsA("ParticleEmitter") and d.Name == "Fireflies" then
		flies[d] = (d:GetAttribute("Full") :: number?) or d.Rate
	end
end

local function emitter(parent: Instance, color: Color3, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxassetid://133095730784250"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 0
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(0.2, 0.9)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(-20, 20)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, size),
		NumberSequenceKeypoint.new(0.5, size * 0.35),
		NumberSequenceKeypoint.new(0.75, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 2
	e.Parent = parent
	return e
end

function ForestSky.start()
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.StarCount = 0
	sky.SunTextureId = Moods.Moon
	sky.SunAngularSize = Moods.MoonAngularSize
	sky.Parent = Lighting
	local air = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	air.Parent = Lighting
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Parent = Lighting
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		or Instance.new("ColorCorrectionEffect")
	grade.Parent = Lighting
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")

	local dust = Instance.new("Part")
	dust.Name = "FairyDust"
	dust.Size = Vector3.new(110, 34, 110)
	dust.Transparency = 1
	dust.Anchored = true
	dust.CanCollide, dust.CanQuery, dust.CanTouch, dust.CastShadow = false, false, false, false
	dust.Parent = workspace
	local layers = {
		{ e = emitter(dust, Color3.fromRGB(255, 196, 240), 0.32, 7), rate = 34 },
		{ e = emitter(dust, Color3.fromRGB(150, 214, 255), 0.3, 6), rate = 26 },
		{ e = emitter(dust, Color3.fromRGB(255, 232, 170), 0.26, 8), rate = 14 },
	}

	local world = workspace:WaitForChild("World", 30)
	if world then
		for _, d in world:GetDescendants() do
			trackFlies(d)
		end
		world.DescendantAdded:Connect(trackFlies)
		world.DescendantRemoving:Connect(function(d)
			if d:IsA("ParticleEmitter") then
				flies[d] = nil
			end
		end)
	end

	local shown = -1 -- darkness last applied
	local shownRitual = -1
	local shownOpen = -1
	local nightSky: boolean? = nil
	local eased: number? = nil
	local last = os.clock()
	local inCave = false
	while true do
		local cave = (Players.LocalPlayer :: Player):GetAttribute("Realm") == "Cave"
		if cave ~= inCave then
			inCave = cave
			shown = -1 -- coming back writes the whole outside mood again
			for prop in OUTSIDE do -- what the mood below does not write
				if cave then
					OUTSIDE[prop] = (Lighting :: any)[prop]
				else
					(Lighting :: any)[prop] = OUTSIDE[prop]
				end
			end
			if cave then
				for prop, id in N.Sky do -- the lake mirrors a dark sky
					(sky :: any)[prop] = id
				end
				sky.CelestialBodiesShown = false
				nightSky = nil
				for prop, value in CAVE.Lighting do
					(Lighting :: any)[prop] = value
				end
				for prop, value in CAVE.Air do
					(air :: any)[prop] = value
				end
				for prop, value in CAVE.Grade do
					(grade :: any)[prop] = value
				end
				for prop, value in CAVE.Bloom do
					(bloom :: any)[prop] = value
				end
				ForestSky.Glow = CAVE.Glow
				ForestSky.Dark = 1 -- veins glow as at night
				workspace.Terrain.WaterColor = CAVE.Water
				workspace.Terrain.WaterReflectance = CAVE.WaterShine
				if rays then
					rays.Intensity = 0
				end
			end
		end
		local _, _, target = DayCycle.now()
		local now = os.clock()
		local limit = EASE * (now - last)
		last = now
		local from = eased or target
		local dark = from + math.clamp(target - from, -limit, limit)
		eased = dark
		local ritual, open = ForestSky.Ritual, ForestSky.Open
		if
			not inCave
			and (
				math.abs(dark - shown) > 0.002
				or math.abs(ritual - shownRitual) > 0.01
				or math.abs(open - shownOpen) > 0.01
			)
		then
			shown, shownRitual, shownOpen = dark, ritual, open
			ForestSky.Dark = dark
			local t = dark * dark * (3 - 2 * dark)
			local veil = math.clamp(1 - math.abs(dark - 0.5) * 6, 0, 1) -- thick mist around the sky swap
			local night = dark >= 0.5
			if night ~= nightSky then
				nightSky = night
				local m = if night then N else D
				for prop, id in m.Sky do
					(sky :: any)[prop] = id
				end
				sky.CelestialBodiesShown = night
				Lighting.ClockTime = m.Clock
			end
			Lighting.Brightness = (num(D.Brightness, N.Brightness, t) + O.Brightness * open)
				* (1 - 0.75 * veil)
			Lighting.ExposureCompensation = num(D.Exposure, N.Exposure, t) + O.Exposure * open
			Lighting.Ambient = D.Ambient:Lerp(N.Ambient, t)
			Lighting.OutdoorAmbient = D.Outdoor:Lerp(N.Outdoor, t)
			Lighting.ColorShift_Top = D.Shift:Lerp(N.Shift, t)
			air.Density = num(num(D.FogDensity, N.FogDensity, t), 0.56, veil)
			air.StartDistance = (num(D.FogStart, N.FogStart, t) + O.FogStart * open) * (1 - veil)
			air.Offset = num(D.FogOffset, N.FogOffset, t)
			air.Haze = num(num(D.FogHaze, N.FogHaze, t), 9, veil)
			air.Glare = num(D.FogGlare, N.FogGlare, t)
			air.Color = D.FogColor:Lerp(N.FogColor, t)
			air.Decay = D.FogDecay:Lerp(N.FogDecay, t)
			bloom.Intensity = num(D.BloomIntensity, N.BloomIntensity, t)
			bloom.Threshold = num(D.BloomThreshold, N.BloomThreshold, t)
			grade.Saturation = num(D.Saturation, N.Saturation, t)
			grade.Contrast = num(D.Contrast, N.Contrast, t)
			grade.TintColor = D.Tint:Lerp(N.Tint, t)
			if rays then
				rays.Intensity = num(D.SunRays, N.SunRays, t)
			end
			workspace.Terrain.WaterColor =
				D.Water:Lerp(N.Water, t):Lerp(Color3.fromRGB(70, 150, 255), ritual * 0.6)
			workspace.Terrain.WaterReflectance = num(D.WaterShine, N.WaterShine, t)
			ForestSky.Glow = num(D.Glow, N.Glow, t)
			local share = num(D.Firefly, N.Firefly, t)
			for e, full in flies do
				e.Rate = full * share
			end
		end
		local cam = workspace.CurrentCamera.CFrame.Position
		dust.CFrame = CFrame.new(cam + Vector3.new(0, 4, 0))
		local r = math.sqrt(cam.X * cam.X + cam.Z * cam.Z)
		local inside = not inCave
			and r > BIOME_IN
			and r < BIOME_OUT
			and math.abs(math.deg(math.atan2(cam.Z, cam.X))) < BIOME_HALF
		local k = if inside then num(D.Sparkle, N.Sparkle, dark) * (1 + ritual * 0.6) else 0
		for _, l in layers do
			l.e.Rate = l.rate * k
		end
		task.wait(if dark ~= target and limit < STEP then 0 else STEP)
	end
end

return ForestSky
