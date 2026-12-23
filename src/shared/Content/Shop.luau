--!strict
-- The Mossy Market's stock. Always the same goods, all for Gold. random = the buyer can't know what is inside,
-- so it is hidden from players whose region restricts random items (Systems/Economy asks PolicyService).

export type ShopItem = {
	id: string,
	name: string,
	blurb: string,
	kind: "food" | "bag" | "chest" | "weapon",
	price: number,
	random: boolean,
	food: string?,
	amount: number?, -- food: how many
	range: { number }?, -- bag: fewest and most, every number between equally likely
	chest: string?,
	rarity: string?, -- weapon: the buyer's class weapons of this rarity
	icon: string,
	order: number,
}

local Shop: { [string]: ShopItem } = {
	chest_standard = {
		id = "chest_standard",
		name = "Mossy Chest",
		blurb = "Holds one weapon for your class.",
		kind = "chest",
		price = 260,
		random = true,
		chest = "chest_standard",
		icon = "chest",
		order = 1,
	},
	apple_1 = {
		id = "apple_1",
		name = "Golden Apple",
		blurb = "One apple. Creatures love them.",
		kind = "food",
		price = 4,
		random = false,
		food = "GoldenApple",
		amount = 1,
		icon = "apple",
		order = 2,
	},
	apple_10 = {
		id = "apple_10",
		name = "Basket of Apples",
		blurb = "Ten apples, picked this morning.",
		kind = "food",
		price = 36,
		random = false,
		food = "GoldenApple",
		amount = 10,
		icon = "apple",
		order = 3,
	},
	apple_50 = {
		id = "apple_50",
		name = "Cart of Apples",
		blurb = "Fifty apples. A feast for the whole grove.",
		kind = "food",
		price = 160,
		random = false,
		food = "GoldenApple",
		amount = 50,
		icon = "apple",
		order = 4,
	},
	bag_forest = {
		id = "bag_forest",
		name = "Forager's Bag",
		blurb = "Between 6 and 14 Golden Apples. Every amount is equally likely.",
		kind = "bag",
		price = 32,
		random = true,
		food = "GoldenApple",
		range = { 6, 14 },
		icon = "bag",
		order = 5,
	},
	weapon_common = {
		id = "weapon_common",
		name = "Common weapon",
		blurb = "",
		kind = "weapon",
		price = 600,
		random = false,
		rarity = "Common",
		icon = "sword",
		order = 6,
	},
	weapon_uncommon = {
		id = "weapon_uncommon",
		name = "Uncommon weapon",
		blurb = "",
		kind = "weapon",
		price = 1200,
		random = false,
		rarity = "Uncommon",
		icon = "sword",
		order = 7,
	},
	weapon_rare = {
		id = "weapon_rare",
		name = "Rare weapon",
		blurb = "",
		kind = "weapon",
		price = 2600,
		random = false,
		rarity = "Rare",
		icon = "sword",
		order = 8,
	},
}

for _, item in Shop do
	table.freeze(item)
end

return table.freeze(Shop)
