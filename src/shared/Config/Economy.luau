--!strict
-- Economy values: gold sources and sinks, forge, grove (plot) income, gathering, travel. PROVISIONAL.
-- Pace the numbers aim for: a first chest after 10-15 minutes, a second within 10 more, and by the end of the
-- first hour a grove that pays for a chest or two on its own.

local Features = require(script.Parent.Features)

local Economy = {}

Economy.StartingGold = 0

-- Gold per kill = the creature's max HP x PerHp, then + PerLevel for each creature level above 1.
Economy.KillGold = table.freeze({
	PerHp = 0.075,
	PerLevel = 0.06,
	Min = 5,
	Max = 400,
	HelperShare = 0.4, -- players who helped but didn't land the last blow
	HelperMinDamage = 0.1, -- fraction of the creature's max HP that counts as helping
})

-- Forge. Index = current stars. Duplicates are APPROVED (GDD 11); multipliers and gold are tuned.
Economy.Forge = table.freeze({
	MaxStars = 5, -- APPROVED
	Duplicates = table.freeze({ 1, 2, 4, 6 }), -- APPROVED: 1->2, 2->3, 3->4, 4->5
	Gold = table.freeze({ 60, 150, 350, 700 }),
	RarityGold = table.freeze({
		Common = 1,
		Uncommon = 1.25,
		Rare = 1.6,
		Epic = 2.1,
		Legendary = 2.8,
		Mythic = 3.6,
		Secret = 5,
	}) :: { [string]: number },
	DamageMult = table.freeze({ 1, 1.12, 1.26, 1.42, 1.6 }), -- by stars 1..5
	AbilityMult = table.freeze({ 1, 1.08, 1.17, 1.28, 1.4 }),
	-- per-weapon exceptions: weaponId -> its own five damage multipliers
	WeaponDamageMult = table.freeze({}) :: { [string]: { number } },
})

-- Grove (plot) income. Rates come from each stationed creature's Income stat (gold per minute).
Economy.OfflineIncomeCapSeconds = 8 * 3600
Economy.OfflineIncomeShare = 0.5 -- a grove earns at half pace while its owner is away
Economy.IncomeTickSeconds = 10
Economy.StationedMax = 6
Economy.PlotCreatureScale = 0.6
Economy.PlotReachStuds = 26 -- from the plot's centre: tending and collecting
Economy.PlotReachHeight = 10 -- above or below it: the plots of the tree lie over each other's ways

-- Golden Apple trees: each player has their own apples on every tree.
Economy.Gather = table.freeze({
	Min = 1,
	Max = 3,
	RespawnSeconds = 240,
	ReachStuds = 14,
	StandInTrees = 14, -- made only when the world has none
})

-- Fast travel from the Wayfinder or the return stone. Places unlock by being discovered on foot. The lake cave
-- and the bear den are left out on purpose: finding the way back to them is part of the forest.
export type TravelPlace = {
	id: string,
	name: string,
	blurb: string,
	cost: number, -- gold
	needsDiscovery: boolean,
	at: Vector3, -- y is found by raycast
	face: Vector3, -- point the traveller looks at on arrival
}
local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end
Economy.ReturnStoneAt = polar(318, 0)
Economy.TravelArriveClear = 5 -- width of open ground an arrival spot needs, in studs
Economy.TravelPlaces = table.freeze({
	{
		id = "hub",
		name = "Home Tree",
		blurb = "Back under the Mother Tree. The way home is always free.",
		cost = 0,
		needsDiscovery = false,
		at = polar(212, -9),
		face = Vector3.zero,
	},
	{
		id = "ef_entrance",
		name = "Forest Edge",
		blurb = "The first trees past the bridge.",
		cost = 5,
		needsDiscovery = false,
		at = polar(328, 2),
		face = polar(420, 8),
	},
	{
		id = "ef_willowmere",
		name = "Willowmere",
		blurb = "Soft ground, old willows and still water.",
		cost = 15,
		needsDiscovery = true,
		at = polar(545, -27),
		face = polar(585, -27),
	},
	{
		id = "ef_lotus_lake",
		name = "Lotus Lake",
		blurb = "The west landing, at the edge of the lilies.",
		cost = 20,
		needsDiscovery = true,
		at = polar(530, 1),
		face = polar(655, 1),
	},
	{
		id = "ef_waterfall",
		name = "Veilwater Falls",
		blurb = "The glade where the water comes down.",
		cost = 30,
		needsDiscovery = true,
		at = polar(790, 21),
		face = polar(850, 29),
	},
	{
		id = "ef_guardians_grove",
		name = if Features.Boss then "Guardian's Grove" else "The Old Grove",
		blurb = if Features.Boss
			then "The oldest trees, close to the Guardian's gate."
			else "The oldest trees, at the far end of the forest.",
		cost = 40,
		needsDiscovery = true,
		at = polar(880, 10),
		face = polar(930, 5),
	},
}) :: { TravelPlace }

return table.freeze(Economy)
