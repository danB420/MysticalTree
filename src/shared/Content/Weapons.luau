--!strict
-- Weapon definitions. Stable ids; display names are never keys. Values PROVISIONAL.
-- Every weapon has a basic attack (LMB, free, no resource) and ONE signature ability (E) on a cooldown
-- that Focus shortens (GDD §11; dan 2026-12-19: the player has no abilities of their own, only the weapon's one).

export type Class = "Warrior" | "Mage" | "Ranger" | "Summoner"

export type AbilityKind =
	"Combo" -- melee arc; hold for a charged heavy hit
	| "Bolt" -- magic projectile
	| "Arrow" -- hold to draw; damage scales with draw
	| "Mark" -- marks a creature for the Summoner's companions (no damage)
	| "Lunge" -- dash forward and strike
	| "Burst" -- delayed ground circle at the aim point
	| "Pierce" -- line shot through every creature
	| "Rally" -- companions attack faster

export type StatusSpec = { kind: "Stun" | "Slow" | "Knockback", duration: number, magnitude: number }

export type AbilityDef = {
	id: string,
	name: string,
	kind: AbilityKind,
	cooldown: number, -- seconds (basic attacks: time between uses)
	damage: number, -- multiplier of the weapon's damage (0 = none)
	range: number,
	radius: number?, -- area / arc width / hit width
	speed: number?, -- projectile studs per second, dash speed
	duration: number?, -- buff, delay or draw time
	amount: number?, -- heavy multiplier, buff strength
	status: StatusSpec?,
}

export type WeaponDef = {
	id: string,
	displayName: string,
	class: Class,
	weaponType: string,
	rarity: string,
	damage: number,
	comboMultipliers: { number }?, -- Combo only
	comboWindow: number?,
	arcDegrees: number?,
	basic: AbilityDef,
	signature: AbilityDef,
	placeholder: boolean, -- model, animation and VFX are placeholders
	fxColor: Color3, -- the weapon's VFX theme: swing trail, hit sparks, ability decals
	sfx: "blade" | "arcane" | "arrow" | "spirit", -- hit sound family
}

local Weapons: { [string]: WeaponDef } = {
	w_sword_starter = {
		id = "w_sword_starter",
		displayName = "Apprentice Sword",
		class = "Warrior",
		weaponType = "sword",
		fxColor = Color3.fromRGB(200, 165, 255),
		sfx = "blade",
		rarity = "Common",
		damage = 18,
		comboMultipliers = { 1, 1, 1.6 },
		comboWindow = 1.0,
		arcDegrees = 110,
		basic = {
			id = "slash",
			name = "Slash",
			kind = "Combo",
			cooldown = 0.45,
			damage = 1,
			range = 8,
			amount = 2.2,
		}, -- amount = heavy multiplier
		signature = {
			id = "rising_slash",
			name = "Rising Slash",
			kind = "Lunge",
			cooldown = 8,
			damage = 2,
			range = 12,
			radius = 9,
			speed = 70,
			status = { kind = "Knockback", duration = 0, magnitude = 45 },
		},
		placeholder = true,
	},
	w_wand_starter = {
		id = "w_wand_starter",
		displayName = "Apprentice Wand",
		class = "Mage",
		weaponType = "wand",
		fxColor = Color3.fromRGB(110, 175, 255),
		sfx = "arcane",
		rarity = "Common",
		damage = 14,
		basic = {
			id = "arcane_bolt",
			name = "Arcane Bolt",
			kind = "Bolt",
			cooldown = 0.6,
			damage = 1,
			range = 45,
			speed = 90,
			radius = 2.5,
		},
		signature = {
			id = "arcane_burst",
			name = "Arcane Burst",
			kind = "Burst",
			cooldown = 10,
			damage = 3,
			range = 45,
			radius = 9,
			duration = 0.9,
			status = { kind = "Slow", duration = 3, magnitude = 0.5 },
		},
		placeholder = true,
	},
	w_bow_starter = {
		id = "w_bow_starter",
		displayName = "Hunter's Bow",
		class = "Ranger",
		weaponType = "bow",
		fxColor = Color3.fromRGB(170, 235, 120),
		sfx = "arrow",
		rarity = "Common",
		damage = 24, -- at full draw
		basic = {
			id = "arrow",
			name = "Arrow",
			kind = "Arrow",
			cooldown = 0.35,
			damage = 1,
			range = 75,
			speed = 160,
			radius = 2.5,
			duration = 1,
		}, -- duration = full draw time
		signature = {
			id = "pinning_shot",
			name = "Pinning Shot",
			kind = "Pierce",
			cooldown = 9,
			damage = 1.6,
			range = 90,
			radius = 3,
			status = { kind = "Slow", duration = 3, magnitude = 0.5 },
		},
		placeholder = true,
	},
	w_skull_starter = {
		id = "w_skull_starter",
		displayName = "Cracked Necro Skull",
		class = "Summoner",
		weaponType = "skull",
		fxColor = Color3.fromRGB(120, 255, 190),
		sfx = "spirit",
		rarity = "Common",
		damage = 0, -- the Summoner deals no direct weapon damage (GDD §10)
		basic = {
			id = "skull_mark",
			name = "Skull Mark",
			kind = "Mark",
			cooldown = 0.5,
			damage = 0,
			range = 60,
			radius = 3,
		},
		signature = {
			id = "rally",
			name = "Rally",
			kind = "Rally",
			cooldown = 15,
			damage = 0,
			range = 0,
			amount = 0.25,
			duration = 6,
		},
		placeholder = true,
	},
}

for _, w in Weapons do
	table.freeze(w.basic)
	table.freeze(w.signature)
	table.freeze(w)
end

return table.freeze(Weapons)
