--!strict
-- Weapon chests. Odds are percentages by rarity and total 100 (Validate). Every rarity a chest can hold is listed,
-- Secret included, and the shop shows exactly these numbers (Logic/ChestOdds).

local Features = require(script.Parent.Parent.Config.Features)

export type ChestDef = {
	id: string,
	name: string,
	blurb: string,
	odds: { [string]: number },
	wood: Color3, -- look in the shop and the reveal
	trim: Color3,
	glow: Color3,
	icon: string, -- UiArt icon
}

local Chests: { [string]: ChestDef } = {
	chest_standard = {
		id = "chest_standard",
		name = "Mossy Chest",
		blurb = "One weapon for your class.",
		odds = {
			Common = 46,
			Uncommon = 28,
			Rare = 16,
			Epic = 7,
			Legendary = 2.4,
			Mythic = 0.5,
			Secret = 0.1,
		},
		wood = Color3.fromRGB(104, 74, 52),
		trim = Color3.fromRGB(122, 148, 84),
		glow = Color3.fromRGB(206, 226, 140),
		icon = "chest",
	},
	chest_guardian = {
		id = "chest_guardian",
		name = if Features.Boss then "Guardian's Chest" else "Elder Chest",
		blurb = if Features.Boss
			then "Left behind by the Ancient Guardian. Better odds than a Mossy Chest."
			else "Grown deep among the oldest roots. Better odds than a Mossy Chest.",
		odds = {
			Common = 24,
			Uncommon = 30,
			Rare = 25,
			Epic = 13,
			Legendary = 6,
			Mythic = 1.6,
			Secret = 0.4,
		},
		wood = Color3.fromRGB(70, 82, 66),
		trim = Color3.fromRGB(214, 176, 98),
		glow = Color3.fromRGB(140, 226, 170),
		icon = "chest",
	},
	chest_secret1 = {
		id = "chest_secret1",
		name = "Sunken Chest",
		blurb = "It waited under the lake for a very long time.",
		odds = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0, Mythic = 0, Secret = 100 },
		wood = Color3.fromRGB(48, 58, 84),
		trim = Color3.fromRGB(132, 240, 226),
		glow = Color3.fromRGB(132, 240, 226),
		icon = "chest",
	},
}

for _, c in Chests do
	table.freeze(c.odds)
	table.freeze(c)
end

return table.freeze(Chests)
