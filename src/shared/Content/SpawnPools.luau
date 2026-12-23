--!strict
-- Enchanted Forest encounters (GDD §9). Each spot rolls a group from its pool by weight, now and then from its rare
-- pool instead, and rolls again once the whole group is gone. Spots get harder from the forest entrance (level 1)
-- to the far side (level 12). Positions fit tools/worldgen/EnchantedForest (off the paths, dry, fairly level); the
-- server still looks for a free place around each one (Systems/Creatures/Ground), so trees may move.

export type Member = { id: string, min: number, max: number }
export type Group = { weight: number, of: { Member } } -- an empty `of` = nobody this time
export type Spot = {
	id: string,
	x: number,
	z: number,
	level: number,
	scatter: number, -- members stand within this many studs
	pool: { Group },
	rare: { Group }?,
	rareChance: number?, -- 0..1, independent of group size
	night: boolean?, -- only there at dusk and night
}

local DEER, RABBIT, FROG = "ef_star_deer", "ef_gigantic_rabbit", "ef_witch_frog"
local OWL, FOXCAT = "ef_golden_barn_owl", "ef_foxcat"
local SQUIRREL, PRANCY, BEAR = "ef_mutated_tail_squirrel", "ef_prancy", "ef_rune_bear"

local function g(weight: number, ...: { any }): Group
	local of: { Member } = {}
	for _, m in { ... } do
		table.insert(of, { id = m[1], min = m[2], max = m[3] or m[2] })
	end
	return { weight = weight, of = of }
end

local Spots: { Spot } = {
	-- Forest edge (r 330-450): one creature at a time, none of them hunts
	{ id = "gate_deer", x = 364, z = -3, level = 1, scatter = 5, pool = { g(1, { DEER, 1 }) } },
	{ id = "gate_squirrel", x = 371, z = 23, level = 1, scatter = 5, pool = { g(1, { SQUIRREL, 1 }) } },
	{
		id = "gate_fork",
		x = 398,
		z = 14,
		level = 1,
		scatter = 8,
		pool = { g(2, { DEER, 1 }), g(2, { SQUIRREL, 1 }) },
		rare = { g(1, { PRANCY, 1 }) },
		rareChance = 0.05,
	},
	{
		id = "gate_rabbit",
		x = 436,
		z = -58,
		level = 2,
		scatter = 6,
		pool = { g(3, { RABBIT, 1 }), g(1, { DEER, 1 }) },
	},
	{
		id = "willow_squirrels",
		x = 371,
		z = 146,
		level = 2,
		scatter = 12,
		pool = { g(3, { SQUIRREL, 1, 2 }), g(1, { SQUIRREL, 1 }, { DEER, 1 }) },
	},
	{
		id = "willow_edge",
		x = 388,
		z = 207,
		level = 2,
		scatter = 14,
		pool = { g(3, { DEER, 2, 3 }), g(1, { RABBIT, 1 }) },
		rare = { g(1, { PRANCY, 1 }) },
		rareChance = 0.08,
	},
	-- Meadow and the woods around the lake (r 450-740)
	{
		id = "meadow_herd",
		x = 442,
		z = -204,
		level = 3,
		scatter = 20,
		pool = { g(3, { DEER, 2, 4 }), g(1, { DEER, 2 }, { SQUIRREL, 1 }) },
		rare = { g(1, { PRANCY, 1 }, { DEER, 1, 2 }) },
		rareChance = 0.1,
	},
	{
		id = "meadow_rabbits",
		x = 441,
		z = -265,
		level = 3,
		scatter = 14,
		pool = { g(2, { RABBIT, 1, 2 }), g(1, { DEER, 1, 2 }) },
	},
	{
		id = "landing_frogs",
		x = 505,
		z = 17,
		level = 3,
		scatter = 10,
		pool = { g(3, { FROG, 1, 2 }), g(1, { DEER, 1, 2 }) },
	},
	{
		id = "north_foxcat",
		x = 437,
		z = 249,
		level = 4,
		scatter = 10,
		pool = { g(3, { FOXCAT, 1 }), g(1, { SQUIRREL, 2 }) },
	},
	{
		id = "south_woods",
		x = 518,
		z = -212,
		level = 4,
		scatter = 14,
		pool = { g(2, { SQUIRREL, 1, 3 }), g(1, { DEER, 1, 2 }, { SQUIRREL, 1 }), g(1, { PRANCY, 1 }) },
	},
	{
		id = "north_shore",
		x = 570,
		z = 230,
		level = 5,
		scatter = 14,
		pool = { g(3, { FROG, 1, 3 }), g(1, { FROG, 1 }, { SQUIRREL, 1 }) },
	},
	{ id = "south_shore", x = 591, z = -186, level = 5, scatter = 12, pool = { g(1, { FROG, 2, 3 }) } },
	{
		id = "lake_woods",
		x = 552,
		z = 293,
		level = 5,
		scatter = 14,
		pool = { g(2, { FOXCAT, 1, 2 }), g(1, { SQUIRREL, 1, 2 }, { FOXCAT, 1 }) },
	},
	{
		id = "hollow",
		x = 522,
		z = -379,
		level = 6,
		scatter = 14,
		pool = { g(3, { FOXCAT, 1, 2 }), g(1, { RABBIT, 1 }), g(1, { FROG, 2 }) },
	},
	{
		id = "glade",
		x = 625,
		z = 406,
		level = 6,
		scatter = 14,
		pool = { g(3, { PRANCY, 1 }), g(1, { DEER, 2, 3 }) },
		rare = { g(1, { PRANCY, 2 }) },
		rareChance = 0.12,
	},
	{
		id = "root_passage",
		x = 636,
		z = -304,
		level = 7,
		scatter = 16,
		pool = { g(2, { FOXCAT, 1, 2 }), g(1, { RABBIT, 1, 2 }), g(1, { SQUIRREL, 2, 3 }) },
	},
	-- Den of the Rune Bear: polar(765, -30)
	{ id = "bear_den", x = 645, z = -411, level = 8, scatter = 14, pool = { g(1, { BEAR, 1 }) } },
	-- Far side (r 780-1000)
	{ id = "east_shore", x = 800, z = 28, level = 8, scatter = 14, pool = { g(1, { FROG, 2, 3 }) } },
	{
		id = "falls",
		x = 766,
		z = 221,
		level = 8,
		scatter = 16,
		pool = { g(2, { PRANCY, 1 }), g(2, { RABBIT, 1, 2 }), g(1, { DEER, 2, 3 }) },
	},
	{
		id = "southeast_clearing",
		x = 688,
		z = -500,
		level = 9,
		scatter = 20,
		pool = { g(2, { DEER, 3, 4 }), g(1, { DEER, 2 }, { RABBIT, 1 }) },
		rare = { g(1, { PRANCY, 1, 2 }) },
		rareChance = 0.15,
	},
	{
		id = "east_woods",
		x = 776,
		z = -267,
		level = 9,
		scatter = 18,
		pool = { g(2, { FOXCAT, 2 }), g(1, { FOXCAT, 1 }, { SQUIRREL, 2 }) },
	},
	{
		id = "grove_rabbits",
		x = 870,
		z = -91,
		level = 10,
		scatter = 16,
		pool = { g(2, { RABBIT, 1, 2 }), g(1, { RABBIT, 1 }, { FOXCAT, 1 }) },
	},
	{
		id = "grove_herd",
		x = 902,
		z = -19,
		level = 10,
		scatter = 18,
		pool = { g(3, { DEER, 2, 4 }), g(1, { PRANCY, 1 }, { DEER, 1, 2 }) },
	},
	{
		id = "grove_foxcats",
		x = 894,
		z = 276,
		level = 11,
		scatter = 16,
		pool = { g(2, { FOXCAT, 2, 3 }), g(1, { FROG, 2, 3 }) },
	},
	{
		id = "grove_squirrels",
		x = 969,
		z = -34,
		level = 11,
		scatter = 16,
		pool = { g(1, { SQUIRREL, 2, 3 }) },
	},
	{
		id = "far_clearing",
		x = 878,
		z = -447,
		level = 12,
		scatter = 18,
		pool = { g(2, { DEER, 2 }, { RABBIT, 1 }), g(1, { RABBIT, 2 }), g(1, { FOXCAT, 2, 3 }) },
		rare = { g(1, { PRANCY, 2 }) },
		rareChance = 0.15,
	},
	{
		id = "far_north",
		x = 959,
		z = 244,
		level = 12,
		scatter = 16,
		pool = { g(2, { RABBIT, 1, 2 }), g(1, { PRANCY, 1, 2 }), g(1, { FROG, 3 }) },
	},
	-- Treetop perches: often empty by day, usually taken at night
	{ id = "owl_willows", x = 428, z = 173, level = 3, scatter = 4, pool = { g(1, { OWL, 1 }), g(0.4) } },
	{ id = "owl_meadow", x = 435, z = -326, level = 5, scatter = 4, pool = { g(1, { OWL, 1 }), g(0.4) } },
	{ id = "owl_lake", x = 653, z = 304, level = 7, scatter = 4, pool = { g(1, { OWL, 1 }), g(0.4) } },
	{ id = "owl_grove", x = 948, z = 119, level = 11, scatter = 4, pool = { g(1, { OWL, 1 }), g(0.4) } },
	-- Night only
	{
		id = "night_stream",
		x = 495,
		z = -40,
		level = 3,
		scatter = 10,
		night = true,
		pool = { g(1, { FROG, 1, 2 }) },
	},
	{
		id = "night_shore",
		x = 640,
		z = 170,
		level = 6,
		scatter = 14,
		night = true,
		pool = { g(1, { FROG, 2, 3 }) },
	},
	{
		id = "night_grove",
		x = 853,
		z = -307,
		level = 10,
		scatter = 14,
		night = true,
		pool = { g(1, { FROG, 2, 3 }) },
	},
	{
		id = "night_owl",
		x = 520,
		z = -120,
		level = 4,
		scatter = 4,
		night = true,
		pool = { g(1, { OWL, 1 }) },
	},
}

-- Level scaling, relative to the level a species' numbers are written for (SpeciesDef.nativeLevel, default 4).
local HP_PER_LEVEL, ATTACK_PER_LEVEL, REWARD_PER_LEVEL = 1.12, 1.07, 1.14
local NATIVE_LEVEL = 4

local SpawnPools = {
	Spots = Spots,
	NativeLevel = NATIVE_LEVEL,
}

function SpawnPools.hpScale(level: number, native: number?): number
	return HP_PER_LEVEL ^ (level - (native or NATIVE_LEVEL))
end

function SpawnPools.attackScale(level: number, native: number?): number
	return ATTACK_PER_LEVEL ^ (level - (native or NATIVE_LEVEL))
end

-- XP and gold: a little more than the extra HP, so harder ground pays.
function SpawnPools.rewardScale(level: number, native: number?): number
	return REWARD_PER_LEVEL ^ (level - (native or NATIVE_LEVEL))
end

return table.freeze(SpawnPools)
