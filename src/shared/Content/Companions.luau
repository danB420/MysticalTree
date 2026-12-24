--!strict
-- The companion side of each species: what it does once hatched and on your team. Encounter behaviour lives in
-- Content/Species. Every species has its own level 1 stats, growth, basic attack and one signature with its own
-- activation condition and cooldown (GDD §7). Values PROVISIONAL (Claude tunes through playtests).

export type Role = "Tank" | "Damage" | "Support" | "Hybrid"
export type SignatureKind =
	"Charge" -- runs through the target, hitting everything on the way
	| "Slam" -- area hit around itself
	| "Bolt" -- one strong shot
	| "Poison" -- lobbed puddle: damage now, poison after
	| "Heal" -- heals the owner and the team
	| "Shield" -- a ward on the owner that swallows damage
	| "Haste" -- wind at your back: the owner runs and the team attacks faster
	| "Flurry" -- a row of quick hits
	| "Dive" -- leaps or swoops onto the target
export type Condition =
	"always"
	| "ownerHurt" -- the owner's health is below `threshold`
	| "teamHurt" -- the owner or any companion is below `threshold`
	| "manyEnemies" -- two or more enemies in reach (a giant counts as a crowd)
	| "enemyWindup" -- an enemy in reach is about to attack
	| "targetFar" -- the target is at least `minRange` away
	| "targetLow" -- the target is below `threshold`
	| "targetHealthy" -- the target is above `threshold`
export type Signature = {
	name: string,
	blurb: string,
	kind: SignatureKind,
	cooldown: number,
	power: number, -- multiplier of Attack (Heal/Shield: of the companion's max HP; Haste: how much faster)
	range: number,
	radius: number?,
	duration: number?, -- Shield, Haste: how long it holds
	hits: number?, -- Flurry: number of hits (`power` is per hit)
	minRange: number?, -- targetFar
	threshold: number?, -- fraction of health for the health conditions
	status: { kind: "Stun" | "Slow" | "Knockback" | "Poison", duration: number, magnitude: number }?,
	when: Condition,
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
	scale: number, -- size next to its wild self
	color: Color3, -- its attacks and signature
	signature: Signature,
	lore: string,
}

local FALLBACK: CompanionDef = {
	speciesId = "",
	role = "Hybrid",
	food = "GoldenApple",
	base = { HP = 100, Attack = 11, AttackSpeed = 0.7, MovementSpeed = 21, Defense = 8, Income = 2 },
	growth = { HP = 0.08, Attack = 0.07, AttackSpeed = 0, MovementSpeed = 0, Defense = 0.05, Income = 0.06 },
	attackName = "Strike",
	attackRange = 7,
	ranged = false,
	scale = 0.6,
	color = Color3.fromRGB(200, 180, 255),
	signature = {
		name = "Pounce",
		blurb = "Leaps at the target.",
		kind = "Charge",
		cooldown = 10,
		power = 2,
		range = 20,
		radius = 4,
		when = "always",
	},
	lore = "",
}

local list: { [string]: CompanionDef } = {
	-- Opens every fight: crosses the clearing in one shining rush.
	ef_star_deer = {
		speciesId = "ef_star_deer",
		role = "Hybrid",
		food = "GoldenApple",
		base = { HP = 110, Attack = 12, AttackSpeed = 0.75, MovementSpeed = 22, Defense = 8, Income = 2 },
		growth = {
			HP = 0.08,
			Attack = 0.07,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.05,
			Income = 0.06,
		},
		attackName = "Antler Jab",
		attackRange = 6,
		ranged = false,
		scale = 0.58,
		color = Color3.fromRGB(170, 200, 255),
		signature = {
			name = "Starlit Charge",
			blurb = "Rushes a distant target and knocks it back.",
			kind = "Charge",
			cooldown = 10,
			power = 2.6,
			range = 34,
			minRange = 10,
			radius = 4,
			status = { kind = "Knockback", duration = 0, magnitude = 30 },
			when = "targetFar",
		},
		lore = "Each star on its coat is a wish somebody forgot they made.",
	},
	-- The wall: soaks hits for you and stomps out attacks before they land.
	ef_gigantic_rabbit = {
		speciesId = "ef_gigantic_rabbit",
		role = "Tank",
		food = "GoldenApple",
		base = { HP = 170, Attack = 10, AttackSpeed = 0.6, MovementSpeed = 21, Defense = 18, Income = 2.2 },
		growth = {
			HP = 0.095,
			Attack = 0.058,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.065,
			Income = 0.06,
		},
		attackName = "Kick",
		attackRange = 6.5,
		ranged = false,
		scale = 0.56,
		color = Color3.fromRGB(255, 214, 150),
		signature = {
			name = "Meadow Quake",
			blurb = "Stomps when an enemy winds up, stunning everything around it.",
			kind = "Slam",
			cooldown = 14,
			power = 1.8,
			range = 9,
			radius = 10,
			status = { kind = "Stun", duration = 1, magnitude = 0 },
			when = "enemyWindup",
		},
		lore = "It has never once lost a staring contest with a bear.",
	},
	-- Softens the strong ones from a safe distance.
	ef_witch_frog = {
		speciesId = "ef_witch_frog",
		role = "Hybrid",
		food = "GoldenApple",
		base = { HP = 85, Attack = 9, AttackSpeed = 0.7, MovementSpeed = 19, Defense = 5, Income = 2.4 },
		growth = {
			HP = 0.07,
			Attack = 0.076,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.045,
			Income = 0.065,
		},
		attackName = "Hex Bubble",
		attackRange = 22,
		ranged = true,
		scale = 0.7,
		color = Color3.fromRGB(150, 230, 90),
		signature = {
			name = "Bog Brew",
			blurb = "Hurls a bubbling brew at a healthy target and poisons everything it splashes.",
			kind = "Poison",
			cooldown = 11,
			power = 1.2,
			range = 26,
			radius = 7,
			threshold = 0.45,
			status = { kind = "Poison", duration = 5, magnitude = 0.45 }, -- magnitude: share of Attack per second
			when = "targetHealthy",
		},
		lore = "The hat came first. The frog grew into it.",
	},
	-- Rare hunter: waits for the moment and ends the fight from above.
	ef_golden_barn_owl = {
		speciesId = "ef_golden_barn_owl",
		role = "Damage",
		food = "GoldenApple",
		base = { HP = 80, Attack = 15, AttackSpeed = 0.8, MovementSpeed = 28, Defense = 5, Income = 3.2 },
		growth = {
			HP = 0.066,
			Attack = 0.078,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.042,
			Income = 0.07,
		},
		attackName = "Talon Rake",
		attackRange = 6,
		ranged = false,
		scale = 0.7,
		color = Color3.fromRGB(255, 214, 110),
		signature = {
			name = "Golden Descent",
			blurb = "Dives onto a wounded target for a heavy finishing blow.",
			kind = "Dive",
			cooldown = 12,
			power = 3.6,
			range = 40,
			radius = 5,
			threshold = 0.5,
			when = "targetLow",
		},
		lore = "Old foresters set their clocks by its first call at dusk.",
	},
	-- Fast and fragile: the most hits of any forest friend.
	ef_foxcat = {
		speciesId = "ef_foxcat",
		role = "Damage",
		food = "GoldenApple",
		base = { HP = 90, Attack = 10.5, AttackSpeed = 1.1, MovementSpeed = 25, Defense = 6, Income = 1.8 },
		growth = {
			HP = 0.07,
			Attack = 0.075,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.045,
			Income = 0.058,
		},
		attackName = "Claw Swipe",
		attackRange = 5.5,
		ranged = false,
		scale = 0.66,
		color = Color3.fromRGB(255, 150, 90),
		signature = {
			name = "Ember Flurry",
			blurb = "Slashes one target five times in a blur.",
			kind = "Flurry",
			cooldown = 9,
			power = 0.6,
			hits = 5,
			range = 7,
			when = "always",
		},
		lore = "Half fox, half cat, and wholly convinced this is your house now.",
	},
	-- Peppers from range; punishes anything that crowds the party.
	ef_mutated_tail_squirrel = {
		speciesId = "ef_mutated_tail_squirrel",
		role = "Hybrid",
		food = "GoldenApple",
		base = { HP = 95, Attack = 9.5, AttackSpeed = 0.9, MovementSpeed = 23, Defense = 7, Income = 2.6 },
		growth = {
			HP = 0.074,
			Attack = 0.072,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.048,
			Income = 0.072,
		},
		attackName = "Acorn Toss",
		attackRange = 18,
		ranged = true,
		scale = 0.64,
		color = Color3.fromRGB(230, 170, 110),
		signature = {
			name = "Great Tail Sweep",
			blurb = "Jumps into a crowd and sweeps every enemy away.",
			kind = "Slam",
			cooldown = 11,
			power = 2.1,
			range = 16,
			radius = 9,
			status = { kind = "Knockback", duration = 0, magnitude = 38 },
			when = "manyEnemies",
		},
		lore = "Nobody knows where the tail ends. The squirrel has stopped asking.",
	},
	-- The quickest companion there is, and it makes everyone else quick.
	ef_prancy = {
		speciesId = "ef_prancy",
		role = "Support",
		food = "GoldenApple",
		base = { HP = 88, Attack = 6, AttackSpeed = 1.5, MovementSpeed = 30, Defense = 5, Income = 2.4 },
		growth = {
			HP = 0.07,
			Attack = 0.068,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.045,
			Income = 0.066,
		},
		attackName = "Hoof Flick",
		attackRange = 5.5,
		ranged = false,
		scale = 0.62,
		color = Color3.fromRGB(140, 220, 245),
		signature = {
			name = "Tailwind",
			blurb = "Raises a wind at your back: you run faster and the whole team attacks faster.",
			kind = "Haste",
			cooldown = 14,
			power = 0.3,
			range = 40,
			duration = 6,
			when = "always",
		},
		lore = "You have never seen its feet touch the ground, and neither has the ground.",
	},
	-- Elite guardian: slow, heavy, and nothing gets past it.
	ef_rune_bear = {
		speciesId = "ef_rune_bear",
		role = "Tank",
		food = "GoldenApple",
		base = { HP = 240, Attack = 18, AttackSpeed = 0.55, MovementSpeed = 20, Defense = 24, Income = 4 },
		growth = {
			HP = 0.1,
			Attack = 0.066,
			AttackSpeed = 0,
			MovementSpeed = 0,
			Defense = 0.07,
			Income = 0.075,
		},
		attackName = "Rune Claw",
		attackRange = 7.5,
		ranged = false,
		scale = 0.55,
		color = Color3.fromRGB(110, 230, 210),
		signature = {
			name = "Runic Ward",
			blurb = "Wraps you in a ward of old runes that swallows the next blows.",
			kind = "Shield",
			cooldown = 18,
			power = 0.3,
			range = 40,
			duration = 6,
			threshold = 0.75,
			when = "ownerHurt",
		},
		lore = "The runes on its back are older than the Home Tree's tallest branch.",
	},
}

for _, def in list do
	table.freeze(def.base)
	table.freeze(def.growth)
	table.freeze(def.signature)
	table.freeze(def)
end
table.freeze(list)

local Companions = { list = list }

function Companions.get(speciesId: string): CompanionDef
	return list[speciesId] or FALLBACK
end

return Companions
