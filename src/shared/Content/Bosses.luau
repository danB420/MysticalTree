--!strict
-- Main bosses. One entry per boss: who it is, its numbers, its attacks, its rewards. The behaviour lives in
-- Systems/Bosses, the look of every attack in Controllers/BossFx. Values PROVISIONAL.

export type StatusSpec =
	{ kind: "Stun" | "Slow" | "Knockback" | "Poison", duration: number, magnitude: number }

export type BossAttack = {
	id: string,
	name: string,
	phase: number, -- first phase that uses it
	weight: number,
	minRange: number, -- from the boss's middle to its target
	maxRange: number,
	cooldown: number,
	windup: number, -- the telegraph
	recover: number, -- it stands still afterwards
	open: number, -- of that, seconds with its guard down (full damage)
	damage: number, -- multiplier of the boss's attack
	radius: number?,
	length: number?,
	width: number?,
	angle: number?, -- degrees of a sweep
	speed: number?,
	count: { number }?, -- per phase: waves, lanes, spores, pods...
	knockback: number?,
	status: StatusSpec?,
}

export type BossDef = {
	id: string,
	displayName: string,
	title: string,
	modelName: string,
	height: number,
	hp: number, -- for one fighter
	attack: number,
	defense: number, -- bark: mitigates while its guard is up
	openDefense: number, -- while staggered or recovering from a big attack
	walkSpeed: { number }, -- per phase
	turnSpeed: number, -- radians per second
	gap: { number }, -- breath between attacks, per phase
	phases: { number }, -- health fractions that end phase 1, 2, ...
	phaseLines: { string },
	recommendedLevel: number,
	enrageAfter: number, -- seconds
	enrageEvery: number,
	enrageDamage: number, -- added per step
	enrageMax: number,
	attacks: { [string]: BossAttack },
	stagger: { phase: number, heart: number, crash: number }, -- seconds
	heart: { share: number, strikeShare: number, reach: number }, -- damage (share of max HP) that breaks its call
	phaseHeal: number, -- share of max health the grove gives back to standing fighters between phases
	pod: {
		hp: number,
		height: number,
		hatchSeconds: number,
		bossHeal: number,
		playerHeal: number,
		healRadius: number,
	},
	reward: { gold: number, xp: number, chests: { [string]: number } },
	firstReward: { gold: number, xp: number, rubies: number, chests: { [string]: number } },
}

local Bosses: { [string]: BossDef } = {
	-- A giant of stone and moss the forest has grown through. It is not evil: the roots hold it, and the fight frees it.
	boss_ancient_guardian = {
		id = "boss_ancient_guardian",
		displayName = "Ancient Guardian",
		title = "Warden of the First Root",
		modelName = "AncientGuardian",
		height = 35, -- to the tips of its antlers
		hp = 18000,
		attack = 20,
		defense = 55,
		openDefense = 0,
		walkSpeed = { 9, 11, 13 },
		turnSpeed = 1.9,
		gap = { 1.1, 0.8, 0.55 },
		phases = { 0.65, 0.3 },
		phaseLines = {
			"The Guardian wakes",
			"The roots answer its call",
			"Its heart burns with the first light",
		},
		recommendedLevel = 12,
		enrageAfter = 480,
		enrageEvery = 30,
		enrageDamage = 0.15,
		enrageMax = 1.2,
		attacks = {
			sweep = {
				id = "sweep",
				name = "Bough Sweep",
				phase = 1,
				weight = 4,
				minRange = 0,
				maxRange = 24,
				cooldown = 4,
				windup = 1.05,
				recover = 0.8,
				open = 0,
				damage = 1.3,
				radius = 25,
				angle = 200,
				count = { 1, 2, 2 },
				knockback = 48,
			},
			slam = {
				id = "slam",
				name = "Worldshaker",
				phase = 1,
				weight = 3,
				minRange = 0,
				maxRange = 60,
				cooldown = 11,
				windup = 1.4,
				recover = 2.1,
				open = 1.8,
				damage = 1.6,
				radius = 17,
				speed = 27, -- the ring that runs over the ground
				width = 5,
				count = { 1, 2, 3 },
				knockback = 40,
			},
			roots = {
				id = "roots",
				name = "Root Eruption",
				phase = 1,
				weight = 3,
				minRange = 8,
				maxRange = 90,
				cooldown = 8,
				windup = 1.15,
				recover = 0.9,
				open = 0,
				damage = 1.2,
				length = 64,
				width = 8,
				count = { 1, 3, 3 }, -- lanes per fighter (the fan opens in phase 2)
				status = { kind = "Slow", duration = 2, magnitude = 0.35 },
			},
			spores = {
				id = "spores",
				name = "Spore Volley",
				phase = 1,
				weight = 2,
				minRange = 18,
				maxRange = 100,
				cooldown = 12,
				windup = 0.8,
				recover = 0.9,
				open = 0,
				damage = 0.7,
				radius = 7,
				speed = 1.25, -- seconds in the air
				count = { 5, 7, 9 },
				status = { kind = "Poison", duration = 3, magnitude = 4 },
			},
			charge = {
				id = "charge",
				name = "Antler Rush",
				phase = 1,
				weight = 3,
				minRange = 22,
				maxRange = 100,
				cooldown = 14,
				windup = 1.5,
				recover = 1.6,
				open = 1.4,
				damage = 1.9,
				length = 90,
				width = 16,
				speed = 58,
				knockback = 75,
			},
			vines = {
				id = "vines",
				name = "Vine Cage",
				phase = 2,
				weight = 3,
				minRange = 0,
				maxRange = 100,
				cooldown = 16,
				windup = 1.3,
				recover = 0.5,
				open = 0,
				damage = 0.6,
				radius = 9,
				status = { kind = "Slow", duration = 3, magnitude = 0.6 },
			},
			pods = {
				id = "pods",
				name = "Seedfall",
				phase = 2,
				weight = 2,
				minRange = 0,
				maxRange = 100,
				cooldown = 42,
				windup = 1.2,
				recover = 0.6,
				open = 0,
				damage = 1.5,
				radius = 13,
				count = { 0, 3, 4 },
			},
			call = {
				id = "call",
				name = "Call of the First Root",
				phase = 2,
				weight = 3,
				minRange = 0,
				maxRange = 100,
				cooldown = 38,
				windup = 6.5, -- the channel: strike the heart, or reach a safe circle
				recover = 1.2,
				open = 0,
				damage = 2.6,
				radius = 11, -- safe circles
				count = { 0, 3, 2 },
			},
		},
		stagger = { phase = 3.2, heart = 6, crash = 3.6 },
		heart = { share = 0.035, strikeShare = 0.004, reach = 9 },
		phaseHeal = 0.45,
		pod = {
			hp = 170,
			height = 6,
			hatchSeconds = 11,
			bossHeal = 0.015,
			playerHeal = 0.14,
			healRadius = 16,
		},
		reward = { gold = 320, xp = 1100, chests = { chest_guardian = 1 } },
		firstReward = { gold = 500, xp = 1500, rubies = 25, chests = { chest_guardian = 1 } },
	},
}

return Bosses
