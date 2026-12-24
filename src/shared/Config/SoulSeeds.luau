--!strict
-- Soul Seed carry/drop and Hatchery values. Capacity rules are APPROVED (D005, D027); times are PROVISIONAL.

local SoulSeeds = {}

SoulSeeds.CarryCapacity = 3 -- APPROVED
SoulSeeds.ReservedSlots = 1 -- APPROVED: the reserved 4th seed (D027)
SoulSeeds.DropLifetimeSeconds = 120 -- unclaimed owner-only world drop expires
SoulSeeds.ClaimDistanceStuds = 14

-- Sizes in studs (dan 2026-12-24: bigger, easier to see and click; on a strand the seed grows until it can hatch)
SoulSeeds.DropHeight = 3.2
SoulSeeds.PodHeight = table.freeze({ new = 3.2, ripe = 4.4 }) -- ripe + 0.2 must stay under StrandTipHeight

SoulSeeds.HatcherySlots = 5 -- APPROVED

-- Hatch duration comes from the species' wild rarity (Config/Rarity SpawnRarity.hatchSeconds), not the
-- hatch tier, which is rolled only when the seed is opened (dan 2026-12-20).

SoulSeeds.FirstHatchSeconds = 15 -- a player's very first seed, so the first companion joins within minutes

SoulSeeds.X5Event = table.freeze({
	SpeedMultiplier = 5, -- APPROVED
	DurationSeconds = 360,
	ScheduledIntervalSeconds = 7200,
	RandomChancePerHour = 0.15,
})

-- Soul Strands (the Hatchery): presses needed to crack a ready seed open, by rarity (dan 2026-12-19).
SoulSeeds.CrackPresses = table.freeze({
	Common = 2,
	Uncommon = 3,
	Rare = 4,
	Epic = 5,
	Legendary = 6,
	Mythic = 7,
	Secret = 8,
}) :: { [string]: number }
SoulSeeds.StrandReachStuds = 12
SoulSeeds.StrandTipHeight = 5.5 -- a strand's tip above the ground, where the seed hangs
SoulSeeds.CrackMinIntervalSeconds = 0.12 -- fastest accepted press rate

return table.freeze(SoulSeeds)
