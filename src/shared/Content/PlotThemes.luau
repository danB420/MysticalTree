--!strict
-- Grove dressings for a player's plot. Cosmetic only, bought once with Gold. Props stand on the rim so the
-- creatures keep the middle. Each prop names models of our own kits (first one found wins) and a plain part shape
-- for when none is there.

export type FallbackShape = "rock" | "stump" | "bush" | "lantern" | "mushroom" | "flowers" | "stone"
export type Prop = {
	models: { string }, -- ServerStorage.HubKit / ForestKit
	fallback: FallbackShape,
	r: number, -- studs from the plot's centre
	deg: number, -- 0 = the front of the plot (away from the Mother Tree)
	scale: number,
	light: { color: Color3, range: number, brightness: number, height: number }?,
}
export type ThemeDef = {
	id: string,
	name: string,
	blurb: string,
	price: number, -- 0 = everyone has it
	order: number,
	color: Color3, -- its swatch in the grove window
	props: { Prop },
}

local WARM = Color3.fromRGB(255, 206, 130)
local TEAL = Color3.fromRGB(120, 226, 210)
local VIOLET = Color3.fromRGB(176, 130, 240)

-- n copies of a prop spread over an arc
local function arc(out: { Prop }, from: number, to: number, n: number, make: (number) -> Prop)
	for i = 1, n do
		local p = make(i)
		p.deg = from + (to - from) * (if n > 1 then (i - 1) / (n - 1) else 0.5)
		table.insert(out, p)
	end
end

local function prop(
	models: { string },
	fallback: FallbackShape,
	r: number,
	deg: number,
	scale: number,
	light: { color: Color3, range: number, brightness: number, height: number }?
): Prop
	return { models = models, fallback = fallback, r = r, deg = deg, scale = scale, light = light }
end

local grove: { Prop } = {
	prop({ "MossRockA" }, "rock", 18, 118, 0.45),
	prop({ "MossRockB" }, "rock", 19, 232, 0.4),
	prop({ "FernBig", "Fern" }, "bush", 18.5, 140, 0.6),
	prop({ "Bush" }, "bush", 19, 215, 0.7),
	prop({ "FlowersWhite" }, "flowers", 18, 165, 0.8),
	prop({ "FlowersWhite" }, "flowers", 18, 195, 0.8),
}

local meadow: { Prop } = {
	prop({ "Stump", "StumpA" }, "stump", 18, 180, 0.6),
	prop({ "Bush" }, "bush", 19, 122, 0.7),
	prop({ "Bush" }, "bush", 19, 238, 0.7),
}
arc(meadow, 60, 300, 12, function(i)
	local kind = ({ "FlowersPink", "FlowersWhite", "FlowersViolet", "FlowersBells" })[(i - 1) % 4 + 1]
	return prop({ kind }, "flowers", if i % 2 == 0 then 19.5 else 17.2, 0, 1)
end)

local ring: { Prop } = {
	prop(
		{ "MushGiantTeal", "MushGiantCyan" },
		"mushroom",
		18.5,
		150,
		0.4,
		{ color = TEAL, range = 18, brightness = 0.8, height = 4 }
	),
	prop(
		{ "MushGiantBellViolet", "MushGiantViolet" },
		"mushroom",
		18.5,
		222,
		0.34,
		{ color = VIOLET, range = 16, brightness = 0.7, height = 4 }
	),
	prop({ "LogMossy", "LogA" }, "stump", 19, 186, 0.35),
}
arc(ring, 72, 288, 7, function(i)
	return prop({ if i % 2 == 0 then "MossPatch" else "FernBig", "Fern" }, "bush", 19.5, 0, 0.6)
end)

local lanterns: { Prop } = {
	prop({ "Bush" }, "bush", 19, 180, 0.8),
	prop({ "FlowersBells" }, "flowers", 18, 150, 0.9),
	prop({ "FlowersBells" }, "flowers", 18, 210, 0.9),
}
arc(lanterns, 62, 298, 5, function(_)
	return prop(
		{ "Lantern", "LanternPost" },
		"lantern",
		18.6,
		0,
		1,
		{ color = WARM, range = 20, brightness = 0.9, height = 6 }
	)
end)

local elder: { Prop } = {
	prop({ "MossMound" }, "rock", 19, 180, 0.5),
	prop({ "FernBig", "Fern" }, "bush", 18, 160, 0.6),
	prop({ "FernBig", "Fern" }, "bush", 18, 200, 0.6),
}
arc(elder, 66, 294, 7, function(i)
	return prop(
		{ "RuneStone", "StandingStone" },
		"stone",
		19,
		0,
		if i % 2 == 0 then 1.15 else 0.9,
		if i % 2 == 0 then { color = TEAL, range = 14, brightness = 0.7, height = 4 } else nil
	)
end)

local PlotThemes: { [string]: ThemeDef } = {
	Grove = {
		id = "Grove",
		name = "Quiet Grove",
		blurb = "Moss, ferns and a few white flowers.",
		price = 0,
		order = 1,
		color = Color3.fromRGB(104, 146, 84),
		props = grove,
	},
	Meadow = {
		id = "Meadow",
		name = "Flower Meadow",
		blurb = "A ring of wildflowers around the clearing.",
		price = 600,
		order = 2,
		color = Color3.fromRGB(220, 130, 176),
		props = meadow,
	},
	FairyRing = {
		id = "FairyRing",
		name = "Fairy Ring",
		blurb = "Tall mushrooms that glow after dusk.",
		price = 1400,
		order = 3,
		color = Color3.fromRGB(110, 206, 196),
		props = ring,
	},
	LanternRest = {
		id = "LanternRest",
		name = "Lantern Rest",
		blurb = "Warm lanterns that burn all night.",
		price = 2600,
		order = 4,
		color = Color3.fromRGB(240, 186, 104),
		props = lanterns,
	},
	ElderStones = {
		id = "ElderStones",
		name = "Elder Stones",
		blurb = "Seven rune stones, older than the bridge.",
		price = 5000,
		order = 5,
		color = Color3.fromRGB(146, 150, 168),
		props = elder,
	},
}

for _, t in PlotThemes do
	table.freeze(t.props)
	table.freeze(t)
end

return table.freeze(PlotThemes)
