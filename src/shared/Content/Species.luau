--!strict
-- Creature species definitions (encounter side). Values PROVISIONAL (Claude tunes through playtests).
-- Base attacks only: each species' unique abilities come later from the owner (dan).
-- Behaviour rules follow GDD §9: aggression type, detection, territory, pursuit limit, group alert with
-- limited reinforcements (no chain alerts), retreat, gradual heal on return, readable telegraphs.

export type Aggression = "Aggressive" | "Territorial" | "Defensive" | "Passive"
export type Locomotion = "Walk" | "Hop" | "Fly"
export type AttackKind = "Melee" | "Slam" | "Charge" | "Leap" | "Beam" | "Projectile" | "Swoop"
export type StatusKind = "Stun" | "Slow" | "Knockback" | "Poison"

-- magnitude: Slow = fraction of speed removed, Poison = damage per second, Stun/Knockback unused.
export type StatusSpec = { kind: StatusKind, duration: number, magnitude: number }

export type AttackDef = {
	id: string,
	name: string,
	kind: AttackKind,
	damage: number, -- multiplier of the species' attack
	minRange: number, -- only used when the target is at least this far
	range: number,
	windup: number, -- telegraph time before the attack resolves
	cooldown: number,
	recover: number, -- the creature stands still after the attack: the punish window
	radius: number?, -- Slam/Leap/Projectile area, Charge/Swoop hit width
	distance: number?, -- Charge dash length
	speed: number?, -- Charge/Swoop/Projectile studs per second
	knockback: number?, -- studs/s pushed away from the creature
	status: StatusSpec?,
	interruptible: boolean, -- a heavy hit during the windup cancels it
}

export type SpeciesDef = {
	id: string,
	displayName: string,
	biome: string,
	aggression: Aggression,
	locomotion: Locomotion,
	hp: number,
	attack: number,
	defense: number,
	walkSpeed: number,
	runSpeed: number,
	detectRadius: number, -- Aggressive: notices players this close
	territoryRadius: number, -- Territorial: attacks players inside this radius of its home
	pursuitSeconds: number, -- gives up after this long without trading hits
	leashRadius: number, -- gives up beyond this distance from home
	wanderRadius: number,
	groupAlertRadius: number, -- same-species creatures this close join in (no chain alerts)
	maxReinforcements: number,
	fleeBelowHp: number, -- fraction of max HP that triggers a retreat (0 = never)
	fleeSeconds: number,
	fleeSpeed: number,
	keepAway: { min: number, max: number }?, -- kiters hold this distance band
	flushRadius: number, -- Fly: takes off when an unengaged player comes this close
	attacks: { AttackDef },
	respawnSeconds: number,
	spawnRarity: "Common" | "Uncommon" | "Rare", -- how common in the wild (Config/Rarity SpawnRarity)
	modelName: string, -- ServerStorage.Creatures.<modelName>
	heightStuds: number,
	facingYawDegrees: number,
}

local Species: { [string]: SpeciesDef } = {
	-- Herd animal: ignores players until one hurts it or the herd; two herd mates come to help.
	ef_star_deer = {
		id = "ef_star_deer",
		displayName = "Star Deer",
		biome = "EnchantedForest",
		aggression = "Defensive",
		locomotion = "Walk",
		hp = 140,
		attack = 9,
		defense = 5,
		walkSpeed = 8,
		runSpeed = 17,
		detectRadius = 0,
		territoryRadius = 0,
		pursuitSeconds = 10,
		leashRadius = 90,
		wanderRadius = 28,
		groupAlertRadius = 45,
		maxReinforcements = 1,
		fleeBelowHp = 0.2,
		fleeSeconds = 5,
		fleeSpeed = 14, -- slower than a player: a retreat you can still punish
		keepAway = nil,
		flushRadius = 0,
		attacks = {
			{
				id = "antler_charge",
				name = "Antler Charge",
				kind = "Charge",
				damage = 1.5,
				minRange = 11,
				range = 26,
				windup = 0.9,
				cooldown = 8,
				recover = 0.9,
				radius = 4,
				distance = 30,
				speed = 42,
				knockback = 55,
				interruptible = false,
			},
			{
				id = "antler_jab",
				name = "Antler Jab",
				kind = "Melee",
				damage = 1,
				minRange = 0,
				range = 7,
				windup = 0.55,
				cooldown = 1.8,
				recover = 0.3,
				interruptible = true,
			},
		},
		respawnSeconds = 20,
		spawnRarity = "Common",
		modelName = "StarDeer",
		heightStuds = 8,
		facingYawDegrees = 0,
	},
	-- Guards its patch: anyone who steps inside its territory gets kicked out.
	ef_gigantic_rabbit = {
		id = "ef_gigantic_rabbit",
		displayName = "Gigantic Rabbit",
		biome = "EnchantedForest",
		aggression = "Territorial",
		locomotion = "Walk",
		hp = 220,
		attack = 13,
		defense = 8,
		walkSpeed = 10,
		runSpeed = 20,
		detectRadius = 40,
		territoryRadius = 26,
		pursuitSeconds = 7,
		leashRadius = 60,
		wanderRadius = 18,
		groupAlertRadius = 0,
		maxReinforcements = 0,
		fleeBelowHp = 0,
		fleeSeconds = 0,
		fleeSpeed = 0,
		keepAway = nil,
		flushRadius = 0,
		attacks = {
			{
				id = "rear_stomp",
				name = "Rear Stomp",
				kind = "Slam",
				damage = 1.5,
				minRange = 0,
				range = 8,
				windup = 1.1,
				cooldown = 9,
				recover = 1,
				radius = 10,
				status = { kind = "Stun", duration = 1, magnitude = 0 },
				interruptible = false,
			},
			{
				id = "pounce",
				name = "Pounce",
				kind = "Leap",
				damage = 1.2,
				minRange = 12,
				range = 28,
				windup = 0.7,
				cooldown = 10,
				recover = 0.8,
				radius = 6,
				knockback = 30,
				interruptible = false,
			},
			{
				id = "kick",
				name = "Kick",
				kind = "Melee",
				damage = 1,
				minRange = 0,
				range = 8,
				windup = 0.6,
				cooldown = 2.2,
				recover = 0.35,
				knockback = 35,
				interruptible = true,
			},
		},
		respawnSeconds = 25,
		spawnRarity = "Uncommon",
		modelName = "GiganticRabbit",
		heightStuds = 10,
		facingYawDegrees = 0,
	},
	-- Hunts by sight and fights at range: hops back when you close in.
	ef_witch_frog = {
		id = "ef_witch_frog",
		displayName = "Witch Frog",
		biome = "EnchantedForest",
		aggression = "Aggressive",
		locomotion = "Hop",
		hp = 90,
		attack = 8,
		defense = 3,
		walkSpeed = 6,
		runSpeed = 13,
		detectRadius = 26,
		territoryRadius = 0,
		pursuitSeconds = 9,
		leashRadius = 70,
		wanderRadius = 20,
		groupAlertRadius = 30,
		maxReinforcements = 1,
		fleeBelowHp = 0,
		fleeSeconds = 0,
		fleeSpeed = 0,
		keepAway = { min = 8, max = 15 },
		flushRadius = 0,
		attacks = {
			{
				id = "bog_spit",
				name = "Bog Spit",
				kind = "Projectile",
				damage = 0.6,
				minRange = 6,
				range = 26,
				windup = 0.7,
				cooldown = 9,
				recover = 0.4,
				radius = 4,
				speed = 38,
				status = { kind = "Poison", duration = 4, magnitude = 3 },
				interruptible = true,
			},
			{
				id = "tongue_lash",
				name = "Tongue Lash",
				kind = "Beam",
				damage = 0.8,
				minRange = 0,
				range = 17,
				windup = 0.6,
				cooldown = 3.5,
				recover = 0.3,
				status = { kind = "Slow", duration = 2.5, magnitude = 0.4 },
				interruptible = true,
			},
		},
		respawnSeconds = 20,
		spawnRarity = "Common",
		modelName = "WitchFrog",
		heightStuds = 5,
		facingYawDegrees = 0,
	},
	-- Rare: lives on the treetops, flies off when you come close, dives at whoever hits it.
	ef_golden_barn_owl = {
		id = "ef_golden_barn_owl",
		displayName = "Golden Barn Owl",
		biome = "EnchantedForest",
		aggression = "Defensive",
		locomotion = "Fly",
		hp = 120,
		attack = 11,
		defense = 4,
		walkSpeed = 18,
		runSpeed = 30,
		detectRadius = 0,
		territoryRadius = 0,
		pursuitSeconds = 12,
		leashRadius = 140,
		wanderRadius = 110, -- perches within this range of home
		groupAlertRadius = 0,
		maxReinforcements = 0,
		fleeBelowHp = 0.25,
		fleeSeconds = 6,
		fleeSpeed = 34,
		keepAway = nil,
		flushRadius = 22,
		attacks = {
			{
				id = "talon_dive",
				name = "Talon Dive",
				kind = "Swoop",
				damage = 1.3,
				minRange = 0,
				range = 60,
				windup = 0.9,
				cooldown = 4.5,
				recover = 1.6, -- lands low after the dive: the moment to hit it
				radius = 5,
				speed = 55,
				knockback = 25,
				interruptible = false,
			},
		},
		respawnSeconds = 90,
		spawnRarity = "Rare",
		modelName = "GoldenBarnOwl",
		heightStuds = 6,
		facingYawDegrees = 0,
	},
}

for _, def in Species do
	for _, atk in def.attacks do
		table.freeze(atk)
	end
	table.freeze(def.attacks)
	table.freeze(def)
end

return table.freeze(Species)
