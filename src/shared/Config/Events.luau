--!strict
-- Timed events beyond the fairy dance (Config/FairyRitual) and the x5 Hatchery (Config/SoulSeeds.X5Event): the wild
-- surge, and how quests and exploration are paced. PROVISIONAL.

local Events = {}

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

-- Wild surge: now and then rare creatures gather at one spot in the Enchanted Forest for a few minutes.
Events.WildSurge = table.freeze({
	FirstAfterSeconds = 480, -- a new server waits this long
	MinGapSeconds = 1080,
	MaxGapSeconds = 1680,
	DurationSeconds = 180,
	LingerSeconds = 60, -- a creature still in a fight at the end may stay this much longer
	-- one entry is picked each time; count = creatures of that species
	Flights = table.freeze({
		{ speciesId = "ef_golden_barn_owl", count = 2, text = "Golden Barn Owls circle" },
		{ speciesId = "ef_prancy", count = 3, text = "A swift herd of Fimble Feet races" },
		{ speciesId = "ef_golden_barn_owl", count = 1, text = "A lone Golden Barn Owl glides" },
	}) :: { { speciesId: string, count: number, text: string } },
	Sites = table.freeze({
		{ name = "the southern meadow", at = polar(500, -27) },
		{ name = "the Waterfall Glade", at = polar(745, 31) },
		{ name = "the willow woods", at = polar(450, 17) },
		{ name = "the old eastern woods", at = polar(880, 13) },
	}) :: { { name: string, at: Vector3 } },
})

-- Quests.
Events.DailyCount = 3 -- daily quests per UTC day
Events.ForestEntryRadius = 296 -- past the ring river and the bridge: "in the forest"
Events.HintSeconds = 240 -- a one-time hint (the Forge) leaves the screen after this long

-- Discovery.
Events.DiscoverySeconds = 1 -- how often positions are checked
Events.MapCell = 100 -- the map clears in squares of this many studs
Events.MapReveal = 125 -- map squares whose centre is this close to a player are cleared

return table.freeze(Events)
