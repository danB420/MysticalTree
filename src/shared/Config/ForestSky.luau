--!strict
-- Day and night look of the Enchanted Forest (dan's approved references, 2026-12-22).
-- Day: pink and lavender sunset sky. Night: navy sky, huge moon, light from the plants.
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
	Clock = 7.7,
	Brightness = 1.6,
	Exposure = 0.3,
	Ambient = rgb(158, 152, 164),
	Outdoor = rgb(186, 178, 200),
	Shift = rgb(48, 22, 14),
	FogDensity = 0.34,
	FogOffset = 0.1,
	FogHaze = 1.4,
	FogGlare = 0.2,
	FogColor = rgb(152, 138, 216),
	FogDecay = rgb(104, 98, 192),
	Saturation = -0.1,
	Contrast = 0.03,
	Tint = rgb(255, 246, 250),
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
	Brightness = 0.9,
	Exposure = 0.35,
	Ambient = rgb(122, 124, 170),
	Outdoor = rgb(144, 148, 208),
	Shift = rgb(10, 24, 80),
	FogDensity = 0.38,
	FogOffset = 0.1,
	FogHaze = 1.2,
	FogGlare = 0,
	FogColor = rgb(138, 124, 220),
	FogDecay = rgb(104, 94, 204),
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

return ForestSky
