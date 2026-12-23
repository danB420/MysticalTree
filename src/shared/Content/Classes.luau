--!strict
-- The four classes (GDD §10). Every class gets its starter weapon at once.

export type ClassDef = { id: string, displayName: string, starterWeapon: string, blurb: string }

local Classes: { [string]: ClassDef } = {
	Warrior = {
		id = "Warrior",
		displayName = "Warrior",
		starterWeapon = "w_sword_starter",
		blurb = "Fights up close. Quick combos, and heavy hits when you hold the swing.",
	},
	Mage = {
		id = "Mage",
		displayName = "Mage",
		starterWeapon = "w_wand_starter",
		blurb = "Throws spells from a distance and shapes the ground creatures stand on.",
	},
	Ranger = {
		id = "Ranger",
		displayName = "Ranger",
		starterWeapon = "w_bow_starter",
		blurb = "Draws and looses from far away. The quiver never runs dry.",
	},
	Summoner = {
		id = "Summoner",
		displayName = "Summoner",
		starterWeapon = "w_skull_starter",
		blurb = "Never strikes. Marks a creature, and the whole team hunts it.",
	},
}

for _, c in Classes do
	table.freeze(c)
end

return table.freeze(Classes)
