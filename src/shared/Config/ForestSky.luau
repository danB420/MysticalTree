--!strict
-- Day and night look of the Enchanted Forest (dan's approved references, 2026-12-22).
-- Day: pink and lavender sunset sky. Night: navy sky, huge moon, light from the plants.
-- 2026-12-23, closed leaf roof: Ambient is the light under the leaves, Outdoor and the sun the light in the openings;
-- the mist is lavender by day like the references and moon blue by night, purple and pink come from the sky and the magic only.
-- PROVISIONAL numbers; client Controllers/ForestSky blends between the two.

local function id(n: string): string
	return "rbxassetid://" .. n
end

local rgb = Color3.fromRGB

export type Mood = {
	Clock: number,
	Brightness: number,
	Exposure: number,
	Ambient: Color3,
	Outdoor: Color3,
	Shift: Color3,
	FogDensity: number,
	FogStart: number, -- studs round the camera without mist
	FogOffset: number,
	FogHaze: number,
	FogGlare: number,
	FogColor: Color3,
	FogDecay: Color3,
	Saturation: number,
	Contrast: number,
	Tint: Color3,
	BloomIntensity: number,
	BloomThreshold: number,
	SunRays: number,
	Water: Color3,
	WaterShine: number,
	Glow: number, -- multiplies every emissive surface and glow light
	Sparkle: number, -- share of the full fairy dust rate
	Firefly: number,
	Sky: { [string]: string },
}

local ForestSky = {}

ForestSky.Day = {
	Clock = 9.4, -- sun about 50 degrees up, so that it reaches the ground through the gaps in the roof
	Brightness = 1.75,
	Exposure = 0.3,
	Ambient = rgb(174, 177, 150),
	Outdoor = rgb(198, 194, 186),
	Shift = rgb(50, 34, 12),
	FogDensity = 0.37,
	FogStart = 50,
	FogOffset = 0.18,
	FogHaze = 1.1,
	FogGlare = 0.2,
	FogColor = rgb(150, 142, 208),
	FogDecay = rgb(106, 102, 188),
	Saturation = -0.1,
	Contrast = 0.03,
	Tint = rgb(255, 251, 244),
	BloomIntensity = 0.35,
	BloomThreshold = 1.3,
	SunRays = 0.04,
	Water = rgb(40, 150, 235),
	WaterShine = 0.15,
	Glow = 0.6,
	Sparkle = 0.35,
	Firefly = 0.35,
	Sky = {
		SkyboxLf = id("107216326536489"),
		SkyboxBk = id("115895340718924"),
		SkyboxRt = id("87953264450048"),
		SkyboxFt = id("131476522919814"),
		SkyboxUp = id("80692103563546"),
		SkyboxDn = id("140544998015408"),
	},
} :: Mood

ForestSky.Night = {
	Clock = 7.7,
	Brightness = 1,
	Exposure = 0.35,
	Ambient = rgb(130, 138, 174),
	Outdoor = rgb(148, 154, 206),
	Shift = rgb(10, 24, 80),
	FogDensity = 0.44,
	FogStart = 50,
	FogOffset = 0.18,
	FogHaze = 1.2,
	FogGlare = 0,
	FogColor = rgb(120, 128, 206),
	FogDecay = rgb(88, 98, 188),
	Saturation = 0,
	Contrast = 0.05,
	Tint = rgb(236, 240, 255),
	BloomIntensity = 0.45,
	BloomThreshold = 1.2,
	SunRays = 0,
	Water = rgb(34, 108, 212),
	WaterShine = 0.3,
	Glow = 1.25,
	Sparkle = 1,
	Firefly = 1,
	Sky = {
		SkyboxLf = id("114390738029881"),
		SkyboxBk = id("120581390526037"),
		SkyboxRt = id("80532300266555"),
		SkyboxFt = id("105330409050103"),
		SkyboxUp = id("122719958514087"),
		SkyboxDn = id("89200061063068"),
	},
} :: Mood

-- The moon is drawn with the sun disc (dimmed texture): Roblox darkens sky and mist to black once the real sun sets.
ForestSky.Moon = id("79237687331076")
ForestSky.MoonAngularSize = 17

-- Added on top of the mood when the camera stands in a real opening (clearing, lake); Controllers/LeafLight measures it.
ForestSky.Opening = {
	Radius = 34, -- studs round the camera that are looked at
	From = 0.35, -- share of open sky at which the opening begins to count
	Full = 0.85,
	Seconds = 4, -- how slowly the eye gets used to it
	Brightness = 0.15,
	Exposure = 0.05,
	FogStart = 40,
}

-- The Drowned Hollow under the lake (Config/Cave): no sky, grey rock in the dark, light comes
-- from the well in the roof, the roots and the mushrooms.
ForestSky.Cave = {
	Lighting = {
		Brightness = 0,
		ExposureCompensation = 0,
		EnvironmentDiffuseScale = 0, -- the pink daylight of the sky stays outside
		EnvironmentSpecularScale = 0.3,
		ColorShift_Top = rgb(0, 0, 0),
		Ambient = rgb(100, 102, 102),
		OutdoorAmbient = rgb(80, 84, 86),
	} :: { [string]: any },
	Air = {
		Density = 0.4,
		Offset = 0,
		Haze = 0.6,
		Glare = 0,
		Color = rgb(44, 68, 74),
		Decay = rgb(20, 34, 40),
	} :: { [string]: any },
	Grade = { Saturation = 0.02, Contrast = 0.06, TintColor = rgb(246, 252, 252) } :: { [string]: any },
	Bloom = { Intensity = 0.25, Threshold = 1.8 } :: { [string]: any },
	Glow = 0.8,
	Water = rgb(12, 48, 54),
	WaterShine = 0.18,
}

-- Soft light falling through the gaps of the leaf roof (Controllers/LeafLight).
ForestSky.Shafts = {
	Count = 12, -- most shafts at once
	Range = 170, -- studs from the camera
	Cell = 32, -- one possible shaft per square of this size
	Tries = 14, -- spots looked at in each square
	Gap = 3, -- free radius that a gap needs
	Rim = 24, -- there must be leaves this far round the gap, otherwise it is a clearing
	RimLeaves = 5, -- of 8 directions
	Fill = 0.92, -- how much of its bounding ellipse a crown really covers
	Lean = 15, -- degrees from vertical, away from the sun
	Width = NumberRange.new(7, 12),
	Spread = 1.5, -- the foot is this much wider than the top
	Layers = { 1, 0.72, 0.46, 0.24 }, -- beams inside each other give a soft edge without a texture
	Transparency = 0.975, -- of one layer; all four together are about 0.9
	FadeSeconds = 3,
	Near = NumberRange.new(5, 20), -- fades out when the camera walks into it
	Day = rgb(255, 236, 178),
	Night = rgb(176, 200, 255),
	DayStrength = 0.75, -- times the colour; over 1 is brighter
	NightStrength = 0.55,
}

return ForestSky
