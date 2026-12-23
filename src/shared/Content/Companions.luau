--!strict
-- The companion side of each species: what it does once hatched and on your team. Encounter behaviour lives in
-- Content/Species. Values PROVISIONAL.

export type Role = "Tank" | "Damage" | "Support" | "Hybrid"
export type SignatureKind = "Charge" | "Slam" | "Bolt" | "Poison" | "Heal" | "Shield" | "Flurry" | "Dive"
export type Signature = {
	name: string,
	blurb: string,
	kind: SignatureKind,
	cooldown: number,
	power: number, -- multiplier of Attack (Heal/Shield: of the companion's max HP)
	range: number,
	radius: number?,
	duration: number?,
	status: { kind: "Stun" | "Slow" | "Knockback" | "Poison", duration: number, magnitude: number }?,
	when: "always" | "ownerHurt" | "manyEnemies" | "targetFar" | "targetLow", -- activation condition
}
export type CompanionDef = {
	speciesId: string,
	role: Role,
	food: string,
	base: { [string]: number }, -- level 1 stats
	growth: { [string]: number }, -- fraction of base gained per level
	attackName: string,
	attackRange: number,
	ranged: boolean,
	signature: Signature,
	lore: string,
}

local GROWTH = table.freeze({
	HP = 0.08,
	Attack = 0.07,
	AttackSpeed = 0,
	MovementSpeed = 0,
	Defense = 0.05,
	Income = 0.06,
})

local FALLBACK: CompanionDef = {
	speciesId = "",
	role = "Hybrid",
	food = "GoldenApple",
	base = { HP = 100, Attack = 12, AttackSpeed = 0.7, MovementSpeed = 20, Defense = 10, Income = 2 },
	growth = GROWTH,
	attackName = "Strike",
	attackRange = 7,
	ranged = false,
	signature = {
		name = "Pounce",
		blurb = "Leaps at the target.",
		kind = "Charge",
		cooldown = 10,
		power = 2,
		range = 20,
		when = "always",
	},
	lore = "",
}

local list: { [string]: CompanionDef } = {}

local Companions = { list = list }

function Companions.get(speciesId: string): CompanionDef
	return list[speciesId] or FALLBACK
end

return Companions
