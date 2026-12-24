--!strict
-- The fairy dance over Lotus Lake (dan's brief 2026-12-22): at night the fairies dance in patterns over the water and
-- the lake glows brighter. Players join by standing in the light circles on the shore; enough of them wins the
-- fairies' trust and a Soul Seed (companions themselves come later). PROVISIONAL numbers.

local FairyRitual = {}

FairyRitual.StartAfterNight = 25 -- seconds into the night
FairyRitual.Seconds = 200
FairyRitual.CircleSeconds = 11 -- each light circle stays this long
FairyRitual.CircleGap = 2
FairyRitual.CirclesAtOnce = 2
FairyRitual.CircleRadius = 9
FairyRitual.TrustNeeded = 5 -- circles joined for the gift
FairyRitual.LakeCenter = Vector3.new(654.9, 0, 11.4) -- worldgen EnchantedForest LAKE = polar(655, 1)
FairyRitual.GiftSpecies =
	table.freeze({ "ef_prancy", "ef_golden_barn_owl", "ef_foxcat", "ef_mutated_tail_squirrel" })

return table.freeze(FairyRitual)
