--!strict
-- Rarity tiers, hatch rarity odds and mutation odds. PROVISIONAL values (tuned by playtest).
-- Odds are percentages and must total 100 (checked by Validate). Shown to players unchanged.

local Rarity = {}

Rarity.Tiers = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" })

-- Default hatch rarity odds per biome (%). Species may override in Content.
Rarity.BiomeHatchOdds = table.freeze({
	EnchantedForest = table.freeze({
		Common = 60,
		Uncommon = 25,
		Rare = 10,
		Epic = 4,
		Legendary = 0.9,
		Mythic = 0.1,
		Secret = 0, -- Secret only from special sources (GDD §7)
	}),
}) :: { [string]: { [string]: number } }

-- Chance that a hatch gets a mutation at all (%), then which element (%; totals 100).
Rarity.MutationChancePercent = 1
Rarity.MutationElementOdds = table.freeze({
	Fire = 25,
	Ice = 25,
	Poison = 25,
	Electric = 25,
}) :: { [string]: number }

-- How common a species is in the wild (dan 2026-12-20: some creatures are naturally rarer). Separate from the
-- hatch tier above. chance = how much its weight counts when a spawn spot rolls a new group (Content/SpawnPools);
-- respawnMult scales the species' respawnSeconds (each wait also jitters +-30%); hatchSeconds = how long its
-- seed takes on a Soul Strand, so the timer says how rare the species is, never the hatch tier.
Rarity.SpawnRarity = table.freeze({
	Common = table.freeze({ chance = 1, respawnMult = 1, hatchSeconds = 60 }),
	Uncommon = table.freeze({ chance = 0.6, respawnMult = 1.4, hatchSeconds = 180 }),
	Rare = table.freeze({ chance = 0.35, respawnMult = 2, hatchSeconds = 480 }),
	Elite = table.freeze({ chance = 1, respawnMult = 1, hatchSeconds = 900 }),
}) :: { [string]: { chance: number, respawnMult: number, hatchSeconds: number } }

-- Tiers announced to the whole server on hatch.
Rarity.ServerAnnounceFrom = "Mythic"

return table.freeze(Rarity)
