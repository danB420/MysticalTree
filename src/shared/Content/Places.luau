--!strict
-- Named places of the Enchanted Forest: what can be discovered, the map's landmarks, and the forest's paths and
-- waters as lines (same layout as tools/worldgen/EnchantedForest). Used by Discovery, the map and the firefly guide.

local Features = require(script.Parent.Parent.Config.Features)

export type PlaceKind = "subregion" | "secret" | "landmark"
export type PlaceDef = {
	id: string,
	name: string,
	blurb: string, -- shown under the name when it is discovered
	kind: PlaceKind, -- subregions show ??? on the map; secrets and landmarks appear only once found
	centre: Vector3,
	radius: number,
	underground: boolean?, -- its centre lies far below the forest: height counts
	mapAt: Vector3?, -- where the map draws it, when that differs from the centre
	xp: number,
	gold: number,
}

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local Places = {}

Places.List = {
	{
		id = "ef_lotus_lake",
		name = "Lotus Lake",
		blurb = "The water remembers every face that ever leaned over it.",
		kind = "subregion",
		centre = polar(655, 1),
		radius = 130,
		xp = 80,
		gold = 40,
	},
	{
		id = "ef_willowmere",
		name = "Willowmere",
		blurb = "Willows lean together here, as if sharing a secret.",
		kind = "subregion",
		centre = polar(560, -28),
		radius = 90,
		xp = 80,
		gold = 40,
	},
	{
		id = "ef_guardians_grove",
		name = if Features.Boss then "Guardian's Grove" else "The Old Grove",
		blurb = "Even the wind walks softly beneath these old branches.",
		kind = "subregion",
		centre = polar(930, 5),
		radius = 80,
		xp = 120,
		gold = 60,
	},
	{
		id = "ef_waterfall",
		name = "Veilwater Falls",
		blurb = "All the water of the forest begins its journey here.",
		kind = "landmark",
		centre = polar(850, 29),
		radius = 60,
		xp = 60,
		gold = 30,
	},
	{
		id = "ef_bear_den",
		name = "The Rune Bear's Den",
		blurb = "Claw marks on the stones. Between them, a glowing rune.",
		kind = "landmark",
		centre = polar(765, -30),
		radius = 45,
		xp = 100,
		gold = 50,
	},
	{
		id = "ef_hidden_cave",
		name = "The Drowned Hollow",
		blurb = "Below the lake, another sky glimmers.",
		kind = "secret",
		centre = Vector3.new(655, -400, 0),
		radius = 130,
		underground = true,
		mapAt = polar(690, -3),
		xp = 200,
		gold = 120,
	},
} :: { PlaceDef }

if not Features.Cave then
	for i, p in Places.List do
		if p.kind == "secret" then
			table.remove(Places.List, i)
			break
		end
	end
end

Places.ById = {} :: { [string]: PlaceDef }
for _, p in Places.List do
	Places.ById[p.id] = p
end

-- The wedge of the Enchanted Forest and its fixed points.
Places.Forest = table.freeze({ inner = 300, outer = 1060, halfAngle = 45, lakeRadius = 112 })
Places.BridgeIn = polar(244, 0) -- the hub end of the forest bridge
Places.BridgeOut = polar(290, 0) -- the forest end
Places.BossGate = polar(930, 5)
Places.CaveEntrance = polar(690, -3)

-- True when a position counts as being inside the place.
function Places.contains(place: PlaceDef, at: Vector3): boolean
	local d = at - place.centre
	if Vector3.new(d.X, 0, d.Z).Magnitude > place.radius then
		return false
	end
	return math.abs(d.Y) < (if place.underground then 120 else 220)
end

-- Walking paths as centre lines. Shared points (same coordinates) join the lines into one network.
Places.Paths = {
	{
		polar(290, 0),
		polar(330, 3),
		polar(385, 12),
		polar(440, 13),
		polar(490, 22),
		polar(560, 20),
		polar(620, 16),
		polar(690, 17),
		polar(745, 21),
		polar(790, 21),
		polar(835, 14),
		polar(880, 10),
		polar(925, 4),
	},
	{
		polar(330, 3),
		polar(375, -9),
		polar(430, -20),
		polar(490, -23),
		polar(560, -28),
		polar(630, -25),
		polar(700, -30),
		polar(765, -30),
		polar(820, -26),
		polar(870, -21),
		polar(905, -14),
		polar(925, -6),
		polar(925, 4),
	},
	{
		polar(490, -23),
		polar(520, -14),
		polar(545, -7),
		polar(572, -13),
		polar(640, -14),
		polar(720, -12),
		polar(790, -14),
		polar(870, -21),
	},
	{ polar(440, 13), polar(480, 6), polar(535, 1), polar(545, -7) },
} :: { { Vector3 } }

Places.Streams = {
	{
		polar(850, 29),
		polar(832, 29),
		polar(800, 27),
		polar(770, 25),
		polar(742, 14),
		polar(720, 7),
		polar(690, 4),
	},
	{
		polar(590, 4),
		polar(520, 9),
		polar(470, 1),
		polar(415, -3),
		polar(350, -11),
		polar(300, -13),
		polar(268, -13),
	},
} :: { { Vector3 } }

return table.freeze(Places)
