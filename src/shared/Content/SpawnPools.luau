--!strict
-- Enchanted Forest spawns for the 2026-12-22 layout (tools/worldgen/EnchantedForest). Fixed points; real pools come later.

export type SpawnPoint = { speciesId: string, x: number, z: number, count: number }

local SpawnPools: { SpawnPoint } = {
	{ speciesId = "ef_star_deer", x = 449, z = -137, count = 3 }, -- meadow herd
	{ speciesId = "ef_star_deer", x = 925, z = 97, count = 3 }, -- Ancient Grove herd
	{ speciesId = "ef_star_deer", x = 359, z = 207, count = 2 }, -- willow edge
	{ speciesId = "ef_gigantic_rabbit", x = 441, z = -265, count = 2 }, -- meadow
	{ speciesId = "ef_gigantic_rabbit", x = 419, z = 213, count = 1 }, -- Willow Woods
	{ speciesId = "ef_gigantic_rabbit", x = 879, z = -46, count = 1 }, -- grove
	{ speciesId = "ef_witch_frog", x = 530, z = 18, count = 2 }, -- west landing
	{ speciesId = "ef_witch_frog", x = 729, z = 155, count = 2 }, -- north shore
	{ speciesId = "ef_witch_frog", x = 634, z = -182, count = 2 }, -- south shore
	{ speciesId = "ef_foxcat", x = 753, z = -384, count = 1 }, -- Root Passage
	{ speciesId = "ef_foxcat", x = 595, z = -432, count = 1 }, -- hollow edge
	{ speciesId = "ef_foxcat", x = 553, z = 258, count = 1 }, -- lake woods
	{ speciesId = "ef_mutated_tail_squirrel", x = 386, z = 104, count = 2 }, -- Willow Woods
	{ speciesId = "ef_mutated_tail_squirrel", x = 958, z = -67, count = 2 }, -- grove
	{ speciesId = "ef_mutated_tail_squirrel", x = 526, z = -268, count = 1 }, -- meadow trees
	{ speciesId = "ef_prancy", x = 723, z = 292, count = 1 }, -- Waterfall Glade
	{ speciesId = "ef_prancy", x = 526, z = -192, count = 1 }, -- meadow
	{ speciesId = "ef_golden_barn_owl", x = 949, z = 50, count = 1 }, -- grove
	{ speciesId = "ef_golden_barn_owl", x = 442, z = 144, count = 1 }, -- willows
}

return table.freeze(SpawnPools)
