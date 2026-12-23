--!strict
-- Weapon definitions. Stable ids; display names are never keys. Values PROVISIONAL.
-- Every weapon has a basic attack (LMB, free, no resource) and ONE signature ability (E) on a cooldown
-- that Focus shortens (GDD §11; dan 2026-12-19: the player has no abilities of their own, only the weapon's one).
-- The weapon type decides how the basic attack feels; rarity buys a more interesting signature, not raw damage.
-- Damage = the type's base x Config/Combat.RarityPower. Ability `damage` numbers multiply the weapon's damage.

local CombatConfig = require(script.Parent.Parent.Config.Combat)

export type Class = "Warrior" | "Mage" | "Ranger" | "Summoner"

export type AbilityKind =
	-- basic attacks
	"Combo" -- melee arc; hold for a charged heavy hit
	| "Sweep" -- melee arc that also throws a short bolt
	| "Bolt" -- magic projectile (with `splash`: bursts where it lands)
	| "Arrow" -- hold to draw; damage scales with draw
	| "Repeater" -- a quick burst of bolts, no draw
	| "Mark" -- marks a creature for the Summoner's companions (no damage)
	-- signatures
	| "Lunge" -- dash forward and strike
	| "Spin" -- several hits around you while you keep moving
	| "Blink" -- step through a creature and strike its back; a kill returns part of the cooldown
	| "Quake" -- a line of eruptions running away from you
	| "Toll" -- growing rings around you; the last one stuns
	| "Orbit" -- blades circle you, and swings that land throw one more
	| "Bough" -- one huge blow along a lane, which leaves healing ground
	| "Burst" -- delayed ground circle at the aim point
	| "Bloom" -- healing ground under your feet
	| "Cloud" -- lingering cloud at the aim point; your own bolts set it off
	| "Vortex" -- pulls creatures in, then bursts
	| "Beam" -- a beam that follows where you face and grows hotter
	| "Rain" -- falling stars over an area
	| "Orb" -- a slow orb that burns everything near its path
	| "Pierce" -- line shot through every creature
	| "Volley" -- a fan of bolts
	| "Chain" -- an arrow that leaps between creatures
	| "Plant" -- a shot that sprouts roots where it lands
	| "Swarm" -- homing shots
	| "Echo" -- for a while every arrow is followed by phantom ones
	| "Skystrike" -- strikes from above, spread over every creature near the aim point
	| "Rally" -- buffs, heals or doubles the whole companion team

export type StatusSpec = { kind: "Stun" | "Slow" | "Knockback", duration: number, magnitude: number }

-- What a skull does for the companion team. Fractions: 0.25 = +25%.
export type CompanionSpec = {
	attack: number?, -- more damage
	speed: number?, -- faster attacks and movement
	heal: number?, -- share of each companion's max HP healed per second
	echo: number?, -- phantom copies striking beside every companion
	ramp: number?, -- attack bonus gained every second while it lasts
	hop: boolean?, -- when the marked creature falls, the mark leaps to another one nearby
}

export type AbilityDef = {
	id: string,
	name: string,
	kind: AbilityKind,
	blurb: string, -- one sentence for the player
	cooldown: number, -- seconds (basic attacks: time between uses)
	damage: number, -- multiplier of the weapon's damage (0 = none); per hit when an ability hits several times
	range: number,
	radius: number?, -- area / hit width
	speed: number?, -- projectile studs per second, dash speed
	duration: number?, -- buff, zone, delay or draw time; Combo: hold needed for a heavy hit
	minDraw: number?, -- Arrow: shortest hold that fires (a tap draws nothing)
	amount: number?, -- heavy multiplier, finishing hit multiplier, echo share
	status: StatusSpec?,
	ground: boolean?, -- aimed at a point on the ground (the client sends it)
	count: number?, -- hits, bolts, stars, strikes
	interval: number?, -- seconds between them
	spread: number?, -- Volley: full fan angle
	splash: number?, -- projectile: radius of the burst where it lands
	splashDamage: number?, -- share of the hit dealt by that burst
	pierce: boolean?, -- projectile passes through every creature on its way
	targets: number?, -- Combo: most creatures one swing can hit
	thump: number?, -- Combo: the finisher and heavy hit also strike the ground in front, this wide
	stagger: number?, -- interrupts a creature that is winding up an attack, for this long
	growth: number?, -- each further hit is this much stronger (negative = weaker)
	heal: number?, -- share of max HP healed for players (per tick / per hit wave)
	refund: number?, -- Blink: share of the cooldown returned by a kill
	pull: number?, -- Vortex pull speed
	companion: CompanionSpec?,
}

export type WeaponDef = {
	id: string,
	displayName: string,
	blurb: string, -- one line of flavour
	class: Class,
	weaponType: string,
	rarity: string,
	damage: number,
	comboMultipliers: { number }?, -- Combo and Sweep
	comboWindow: number?,
	arcDegrees: number?,
	companionPower: number?, -- skulls: how much harder companions hit while you hold it
	basic: AbilityDef,
	signature: AbilityDef,
	fxColor: Color3, -- the weapon's VFX theme: swing trail, hit sparks, ability decals
}

-- Weapon types -------------------------------------------------------------------------------------------
-- One entry per type: base damage at Common and the basic attack every weapon of the type shares.

type TypeDef = {
	class: Class,
	damage: number,
	combo: { number }?,
	window: number?,
	arc: number?,
	basic: { [string]: any },
}

local TYPES: { [string]: TypeDef } = {
	-- even rhythm, hard third hit
	sword = {
		class = "Warrior",
		damage = 12,
		combo = { 1, 1, 1.6 },
		window = 1.0,
		arc = 110,
		basic = { kind = "Combo", cooldown = 0.45, damage = 1, range = 8, amount = 2, duration = 0.6 },
	},
	-- slow, wide, hits a whole pack
	axe = {
		class = "Warrior",
		damage = 19,
		combo = { 1, 1.35 },
		window = 1.4,
		arc = 170,
		basic = {
			kind = "Combo",
			cooldown = 0.75,
			damage = 1,
			range = 9,
			amount = 2,
			duration = 0.85,
			targets = 5,
		},
	},
	-- breaks attacks; every second blow shakes the ground
	mace = {
		class = "Warrior",
		damage = 21,
		combo = { 1, 1.5 },
		window = 1.6,
		arc = 100,
		basic = {
			kind = "Combo",
			cooldown = 0.9,
			damage = 1,
			range = 8,
			amount = 2,
			duration = 0.95,
			thump = 7,
			stagger = 0.5,
			targets = 3,
		},
	},
	-- very slow, reaches everything in front and beside you
	greatsword = {
		class = "Warrior",
		damage = 28,
		combo = { 1, 1.4 },
		window = 1.9,
		arc = 210,
		basic = {
			kind = "Combo",
			cooldown = 1.1,
			damage = 1,
			range = 11,
			amount = 1.9,
			duration = 1.1,
			targets = 8,
		},
	},
	-- four quick cuts, but you have to stand close
	dagger = {
		class = "Warrior",
		damage = 8.5,
		combo = { 0.8, 0.8, 0.8, 1.6 },
		window = 0.8,
		arc = 90,
		basic = {
			kind = "Combo",
			cooldown = 0.28,
			damage = 1,
			range = 6,
			amount = 2.2,
			duration = 0.5,
			targets = 2,
		},
	},
	wand = {
		class = "Mage",
		damage = 12,
		basic = { kind = "Bolt", cooldown = 0.5, damage = 1, range = 45, speed = 100, radius = 2.5 },
	},
	staff = {
		class = "Mage",
		damage = 20,
		basic = {
			kind = "Bolt",
			cooldown = 0.95,
			damage = 1,
			range = 50,
			speed = 65,
			radius = 3,
			splash = 7,
			splashDamage = 0.6,
		},
	},
	-- fights in reach like a warrior; the sweep throws an ember that hits a little further out
	warstaff = {
		class = "Mage",
		damage = 14,
		combo = { 1, 1, 1.4 },
		window = 1.3,
		arc = 160,
		basic = {
			kind = "Sweep",
			cooldown = 0.65,
			damage = 1,
			range = 10,
			amount = 0.45,
			speed = 80,
			radius = 2.5,
			targets = 4,
		},
	},
	bow = {
		class = "Ranger",
		damage = 24, -- at full draw
		basic = {
			kind = "Arrow",
			cooldown = 0.35,
			damage = 1,
			range = 75,
			speed = 160,
			radius = 2.5,
			duration = 1,
			minDraw = 0.2,
		},
	},
	greatbow = {
		class = "Ranger",
		damage = 40,
		basic = {
			kind = "Arrow",
			cooldown = 0.6,
			damage = 1,
			range = 105,
			speed = 190,
			radius = 3,
			duration = 1.6,
			minDraw = 0.5,
			pierce = true,
		},
	},
	crossbow = {
		class = "Ranger",
		damage = 7.8, -- per bolt, three bolts a burst
		basic = {
			kind = "Repeater",
			cooldown = 1.0,
			damage = 1,
			range = 60,
			speed = 170,
			radius = 2.5,
			count = 3,
			interval = 0.11,
		},
	},
	skull = {
		class = "Summoner",
		damage = 0, -- the Summoner deals no direct weapon damage (GDD §10)
		basic = { kind = "Mark", cooldown = 0.5, damage = 0, range = 60, radius = 3 },
	},
}

local Weapons: { [string]: WeaponDef } = {}

type Entry = {
	name: string,
	blurb: string,
	type: string,
	rarity: string,
	color: Color3,
	basic: { name: string, blurb: string },
	signature: AbilityDef,
}

local function add(id: string, e: Entry)
	local t = TYPES[e.type]
	local power = CombatConfig.RarityPower[e.rarity]
	local basic = table.clone(t.basic)
	basic.id = `{id}_basic`
	basic.name = e.basic.name
	basic.blurb = e.basic.blurb
	local skull = t.class == "Summoner"
	Weapons[id] = {
		id = id,
		displayName = e.name,
		blurb = e.blurb,
		class = t.class,
		weaponType = e.type,
		rarity = e.rarity,
		damage = math.floor(t.damage * power * 10 + 0.5) / 10,
		comboMultipliers = t.combo,
		comboWindow = t.window,
		arcDegrees = t.arc,
		companionPower = if skull then power - 1 else nil,
		basic = (basic :: any) :: AbilityDef,
		signature = e.signature,
		fxColor = e.color,
	}
end

local rgb = Color3.fromRGB

-- Warrior ------------------------------------------------------------------------------------------------

add("w_sword_starter", {
	name = "Apprentice Sword",
	blurb = "Plain steel, honest edge.",
	type = "sword",
	rarity = "Common",
	color = rgb(200, 165, 255),
	basic = { name = "Slash", blurb = "Three quick cuts, the third one hardest; hold for a heavy blow." },
	signature = {
		id = "rising_slash",
		name = "Rising Slash",
		kind = "Lunge",
		blurb = "Dash forward and cut everything in front of you, knocking it back.",
		cooldown = 8,
		damage = 3.5,
		range = 12,
		radius = 9,
		speed = 70,
		status = { kind = "Knockback", duration = 0, magnitude = 45 },
	},
})

add("w_axe_mossbite", {
	name = "Mossbite",
	blurb = "The moss on it grows back after every fight.",
	type = "axe",
	rarity = "Uncommon",
	color = rgb(150, 215, 110),
	basic = { name = "Chop", blurb = "Two slow, wide chops that catch a whole group; hold for a heavy blow." },
	signature = {
		id = "whirling_bite",
		name = "Whirling Bite",
		kind = "Spin",
		blurb = "Spin with the axe held out, hitting everything around you four times while you move.",
		cooldown = 9,
		damage = 1.25,
		range = 0,
		radius = 10,
		count = 4,
		interval = 0.24,
	},
})

add("w_dagger_thornfang", {
	name = "Thornfang",
	blurb = "Cut from a briar that never stopped growing.",
	type = "dagger",
	rarity = "Rare",
	color = rgb(235, 110, 160),
	basic = { name = "Quick Cuts", blurb = "Four fast stabs at very short reach; hold for a heavy blow." },
	signature = {
		id = "briar_step",
		name = "Briar Step",
		kind = "Blink",
		blurb = "Step through your target and stab it from behind; if that ends it, most of the cooldown comes back.",
		cooldown = 8,
		damage = 8,
		range = 32,
		radius = 4,
		refund = 0.7,
	},
})

add("w_greatsword_rootcleaver", {
	name = "Rootcleaver",
	blurb = "It has opened older ground than this.",
	type = "greatsword",
	rarity = "Epic",
	color = rgb(225, 160, 90),
	basic = {
		name = "Cleave",
		blurb = "Two huge, slow swings that reach all around your front; hold for a heavy blow.",
	},
	signature = {
		id = "rootquake",
		name = "Rootquake",
		kind = "Quake",
		blurb = "Split the ground: roots burst out in a line ahead of you, stunning what they strike.",
		cooldown = 11,
		damage = 4.6,
		range = 42,
		radius = 6.5,
		count = 6,
		interval = 0.1,
		status = { kind = "Stun", duration = 1, magnitude = 0 },
	},
})

add("w_mace_stagsong", {
	name = "Stagsong",
	blurb = "The herd still answers when it rings.",
	type = "mace",
	rarity = "Legendary",
	color = rgb(255, 205, 110),
	basic = {
		name = "Crush",
		blurb = "Slow blows that break a creature's attack; every second one shakes the ground.",
	},
	signature = {
		id = "antler_toll",
		name = "Antler Toll",
		kind = "Toll",
		blurb = "Ring the mace three times: each wave is wider and heals you if it hits, and the last one stuns.",
		cooldown = 14,
		damage = 2.1,
		range = 0,
		radius = 19,
		count = 3,
		interval = 0.65,
		heal = 0.06,
		status = { kind = "Stun", duration = 1.2, magnitude = 0 },
	},
})

add("w_sword_dawnheart", {
	name = "Dawnheart",
	blurb = "Warm to the touch, even at midnight.",
	type = "sword",
	rarity = "Mythic",
	color = rgb(255, 170, 130),
	basic = { name = "Dawn Slash", blurb = "Three quick cuts, the third one hardest; hold for a heavy blow." },
	signature = {
		id = "dawnblades",
		name = "Dawnblades",
		kind = "Orbit",
		blurb = "Blades of light circle you and strike what comes near; every swing that lands throws one more.",
		cooldown = 18,
		damage = 0.6,
		range = 0,
		radius = 13,
		duration = 8,
		count = 5,
		interval = 0.5,
		amount = 0.55, -- the blade thrown by a swing
	},
})

add("w_greatsword_worldbough", {
	name = "Worldbough",
	blurb = "A splinter of the Mother Tree. It remembers standing.",
	type = "greatsword",
	rarity = "Secret",
	color = rgb(140, 235, 190),
	basic = {
		name = "Bough Sweep",
		blurb = "Two huge, slow swings that reach all around your front; hold for a heavy blow.",
	},
	signature = {
		id = "fall_of_the_bough",
		name = "Fall of the Bough",
		kind = "Bough",
		blurb = "Call down a bough of the Mother Tree along a wide lane; the ground it leaves behind heals everyone on it.",
		cooldown = 22,
		damage = 10,
		range = 46,
		radius = 8,
		duration = 0.9,
		count = 5, -- seconds the healing ground lasts
		heal = 0.05,
		status = { kind = "Stun", duration = 1.5, magnitude = 0 },
	},
})

-- Mage ---------------------------------------------------------------------------------------------------

add("w_wand_starter", {
	name = "Apprentice Wand",
	blurb = "Every mage starts with a stick and some stubbornness.",
	type = "wand",
	rarity = "Common",
	color = rgb(110, 175, 255),
	basic = { name = "Arcane Bolt", blurb = "Quick bolts that fly to your aim." },
	signature = {
		id = "arcane_burst",
		name = "Arcane Burst",
		kind = "Burst",
		blurb = "After a moment the ground you aim at bursts, hurting and slowing everything on it.",
		cooldown = 10,
		damage = 4,
		range = 45,
		radius = 9,
		duration = 0.9,
		ground = true,
		status = { kind = "Slow", duration = 3, magnitude = 0.5 },
	},
})

add("w_staff_dewlight", {
	name = "Dewlight",
	blurb = "Morning collects in the crook of it.",
	type = "staff",
	rarity = "Uncommon",
	color = rgb(125, 230, 215),
	basic = { name = "Dew Orb", blurb = "A slower orb that splashes where it lands." },
	signature = {
		id = "healing_dew",
		name = "Healing Dew",
		kind = "Bloom",
		blurb = "Flowers open around you for five seconds, healing players inside and slowing creatures.",
		cooldown = 13,
		damage = 0.45,
		range = 0,
		radius = 12,
		count = 5,
		interval = 1,
		heal = 0.06,
		status = { kind = "Slow", duration = 1.5, magnitude = 0.35 },
	},
})

add("w_wand_sporecaller", {
	name = "Sporecaller",
	blurb = "Hold your breath when you wave it.",
	type = "wand",
	rarity = "Rare",
	color = rgb(195, 215, 95),
	basic = { name = "Spore Bolt", blurb = "Quick bolts that fly to your aim." },
	signature = {
		id = "spore_cloud",
		name = "Spore Cloud",
		kind = "Cloud",
		blurb = "Leave a slowing cloud for six seconds; hit a creature inside it with a bolt and the whole cloud goes off.",
		cooldown = 11,
		damage = 0.7,
		range = 45,
		radius = 10,
		count = 6,
		interval = 1,
		amount = 4,
		ground = true,
		status = { kind = "Slow", duration = 1.5, magnitude = 0.4 },
	},
})

add("w_staff_moonwell", {
	name = "Moonwell",
	blurb = "Look into the head of it and something looks up.",
	type = "staff",
	rarity = "Epic",
	color = rgb(150, 150, 255),
	basic = { name = "Moon Orb", blurb = "A slower orb that splashes where it lands." },
	signature = {
		id = "moonwell",
		name = "Moonwell",
		kind = "Vortex",
		blurb = "Open a well that drags creatures to its centre, then bursts over them.",
		cooldown = 13,
		damage = 0.4,
		range = 48,
		radius = 15,
		count = 5,
		interval = 0.45,
		amount = 4,
		pull = 34,
		ground = true,
		status = { kind = "Slow", duration = 1, magnitude = 0.5 },
	},
})

add("w_warstaff_emberroot", {
	name = "Emberroot",
	blurb = "Lightning struck the root. The root kept it.",
	type = "warstaff",
	rarity = "Legendary",
	color = rgb(255, 135, 80),
	basic = {
		name = "Ember Sweep",
		blurb = "Sweep the staff through everything close, throwing an ember a little further.",
	},
	signature = {
		id = "rootfire",
		name = "Rootfire",
		kind = "Beam",
		blurb = "Pour fire where you face for two and a half seconds; it burns hotter the longer it touches something.",
		cooldown = 14,
		damage = 0.55,
		range = 42,
		radius = 3,
		count = 12,
		interval = 0.2,
		growth = 0.08,
	},
})

add("w_wand_starfall", {
	name = "Starfall",
	blurb = "It points up on its own.",
	type = "wand",
	rarity = "Mythic",
	color = rgb(255, 220, 130),
	basic = { name = "Star Bolt", blurb = "Quick bolts that fly to your aim." },
	signature = {
		id = "starfall",
		name = "Starfall",
		kind = "Rain",
		blurb = "Ten stars fall around your aim, and they lean towards creatures.",
		cooldown = 16,
		damage = 1.7,
		range = 55,
		radius = 16,
		count = 10,
		interval = 0.25,
		ground = true,
	},
})

add("w_staff_firstlight", {
	name = "Firstlight",
	blurb = "Older than the sun over this forest.",
	type = "staff",
	rarity = "Secret",
	color = rgb(255, 235, 190),
	basic = { name = "Light Orb", blurb = "A slower orb that splashes where it lands." },
	signature = {
		id = "first_light",
		name = "First Light",
		kind = "Orb",
		blurb = "Send out a small sun that burns everything along its path, then breaks open, wounding creatures and healing players.",
		cooldown = 20,
		damage = 0.85,
		range = 48,
		radius = 11,
		count = 10,
		interval = 0.3,
		amount = 4.5,
		heal = 0.25,
	},
})

-- Ranger -------------------------------------------------------------------------------------------------

add("w_bow_starter", {
	name = "Hunter's Bow",
	blurb = "Yew, gut and patience.",
	type = "bow",
	rarity = "Common",
	color = rgb(170, 235, 120),
	basic = { name = "Arrow", blurb = "Hold to draw; a full draw flies furthest and hits hardest." },
	signature = {
		id = "pinning_shot",
		name = "Pinning Shot",
		kind = "Pierce",
		blurb = "One arrow through every creature in a line, slowing them.",
		cooldown = 9,
		damage = 2.4,
		range = 90,
		radius = 3,
		status = { kind = "Slow", duration = 3, magnitude = 0.5 },
	},
})

add("w_crossbow_briar", {
	name = "Briar Crossbow",
	blurb = "The string is a vine and it is always angry.",
	type = "crossbow",
	rarity = "Uncommon",
	color = rgb(140, 205, 135),
	basic = { name = "Triple Shot", blurb = "Three bolts in a quick burst, no draw needed." },
	signature = {
		id = "bramble_fan",
		name = "Bramble Fan",
		kind = "Volley",
		blurb = "Loose seven thorned bolts in a fan; up close they all find the same creature.",
		cooldown = 8,
		damage = 1.1,
		range = 45,
		radius = 2,
		speed = 150,
		count = 7,
		spread = 50,
		status = { kind = "Slow", duration = 1.5, magnitude = 0.3 },
	},
})

add("w_bow_willowsong", {
	name = "Willowsong",
	blurb = "Hums a little before every shot.",
	type = "bow",
	rarity = "Rare",
	color = rgb(120, 225, 180),
	basic = { name = "Song Arrow", blurb = "Hold to draw; a full draw flies furthest and hits hardest." },
	signature = {
		id = "wandering_note",
		name = "Wandering Note",
		kind = "Chain",
		blurb = "An arrow that leaps from creature to creature, striking harder with every leap.",
		cooldown = 10,
		damage = 0.75,
		range = 80,
		radius = 30,
		speed = 150,
		count = 5,
		growth = 0.15,
	},
})

add("w_greatbow_oakheart", {
	name = "Oakheart",
	blurb = "Two people to string it, one to use it.",
	type = "greatbow",
	rarity = "Epic",
	color = rgb(215, 180, 105),
	basic = {
		name = "Heavy Arrow",
		blurb = "A long, heavy draw; the arrow passes through every creature in its way.",
	},
	signature = {
		id = "planted_oak",
		name = "Planted Oak",
		kind = "Plant",
		blurb = "Shoot an acorn that sprouts where it lands: the shock stuns, then its roots keep lashing out.",
		cooldown = 13,
		damage = 2.2,
		range = 80,
		radius = 11,
		speed = 120,
		count = 4,
		interval = 0.8,
		amount = 0.5, -- each lash of the roots
		ground = true,
		status = { kind = "Stun", duration = 1.2, magnitude = 0 },
	},
})

add("w_crossbow_hornet", {
	name = "Hornet's Nest",
	blurb = "Don't shake it. Aim it.",
	type = "crossbow",
	rarity = "Legendary",
	color = rgb(250, 195, 70),
	basic = { name = "Stinger Burst", blurb = "Three bolts in a quick burst, no draw needed." },
	signature = {
		id = "swarm",
		name = "Let Them Out",
		kind = "Swarm",
		blurb = "Ten hornets hunt down the creatures in front of you, sharing themselves between them.",
		cooldown = 13,
		damage = 1.7,
		range = 65,
		count = 10,
		interval = 0.09,
		speed = 60,
	},
})

add("w_bow_moonthread", {
	name = "Moonthread",
	blurb = "Strung with one long hair of moonlight.",
	type = "bow",
	rarity = "Mythic",
	color = rgb(190, 170, 255),
	basic = { name = "Moon Arrow", blurb = "Hold to draw; a full draw flies furthest and hits hardest." },
	signature = {
		id = "twin_moons",
		name = "Twin Moons",
		kind = "Echo",
		blurb = "For eight seconds two phantom arrows follow every arrow you loose.",
		cooldown = 18,
		damage = 0,
		range = 0,
		duration = 8,
		count = 2,
		interval = 0.13,
		amount = 0.5,
	},
})

add("w_greatbow_skyroot", {
	name = "Skyroot",
	blurb = "Some roots grow upwards.",
	type = "greatbow",
	rarity = "Secret",
	color = rgb(130, 210, 255),
	basic = {
		name = "Sky Arrow",
		blurb = "A long, heavy draw; the arrow passes through every creature in its way.",
	},
	signature = {
		id = "roots_of_the_sky",
		name = "Roots of the Sky",
		kind = "Skystrike",
		blurb = "Shoot the sky and its roots come down: eight strikes shared between every creature near your aim.",
		cooldown = 22,
		damage = 1.9,
		range = 100,
		radius = 26,
		duration = 0.9,
		count = 8,
		interval = 0.12,
		growth = -0.2, -- repeated strikes on one creature fade
		ground = true,
		status = { kind = "Slow", duration = 2.5, magnitude = 0.5 },
	},
})

-- Summoner -----------------------------------------------------------------------------------------------
-- No skull ever deals damage. They mark, and they strengthen, heal, double or direct the companion team.

local MARK_BLURB = "Mark a creature; your whole team hunts it until it falls."

add("w_skull_starter", {
	name = "Cracked Skull",
	blurb = "Somebody's. They don't seem to mind.",
	type = "skull",
	rarity = "Common",
	color = rgb(120, 255, 190),
	basic = { name = "Skull Mark", blurb = MARK_BLURB },
	signature = {
		id = "rally",
		name = "Rally",
		kind = "Rally",
		blurb = "Your companions move and attack faster for eight seconds.",
		cooldown = 15,
		damage = 0,
		range = 0,
		duration = 8,
		companion = { speed = 0.35 },
	},
})

add("w_skull_mosscrown", {
	name = "Mosscrown",
	blurb = "Something small nests in the left eye.",
	type = "skull",
	rarity = "Uncommon",
	color = rgb(150, 225, 120),
	basic = { name = "Moss Mark", blurb = MARK_BLURB },
	signature = {
		id = "moss_mantle",
		name = "Moss Mantle",
		kind = "Rally",
		blurb = "Moss closes your companions' wounds for eight seconds while they fight a little faster.",
		cooldown = 16,
		damage = 0,
		range = 0,
		duration = 8,
		companion = { speed = 0.25, heal = 0.05 },
	},
})

add("w_skull_foxfire", {
	name = "Foxfire Skull",
	blurb = "It grins wider when something runs.",
	type = "skull",
	rarity = "Rare",
	color = rgb(255, 160, 95),
	basic = { name = "Foxfire Mark", blurb = MARK_BLURB },
	signature = {
		id = "running_fire",
		name = "Running Fire",
		kind = "Rally",
		blurb = "Your companions hit harder for ten seconds, and whenever the marked creature falls the mark leaps to the next one.",
		cooldown = 16,
		damage = 0,
		range = 0,
		radius = 45, -- how far the mark can leap
		duration = 10,
		companion = { attack = 0.35, speed = 0.15, hop = true },
	},
})

add("w_skull_antlered", {
	name = "Antlered Skull",
	blurb = "Listen closely. Hooves.",
	type = "skull",
	rarity = "Epic",
	color = rgb(170, 160, 255),
	basic = { name = "Herd Mark", blurb = MARK_BLURB },
	signature = {
		id = "phantom_herd",
		name = "Phantom Herd",
		kind = "Rally",
		blurb = "For ten seconds a phantom copy fights beside every companion.",
		cooldown = 18,
		damage = 0,
		range = 0,
		duration = 10,
		companion = { speed = 0.15, echo = 1 },
	},
})

add("w_skull_owlking", {
	name = "Skull of the Owl King",
	blurb = "He ruled by patience, then all at once.",
	type = "skull",
	rarity = "Legendary",
	color = rgb(255, 215, 120),
	basic = { name = "Royal Mark", blurb = MARK_BLURB },
	signature = {
		id = "royal_hunt",
		name = "The Royal Hunt",
		kind = "Rally",
		blurb = "For twelve seconds your companions are quicker, and every second of the hunt they hit harder.",
		cooldown = 20,
		damage = 0,
		range = 0,
		duration = 12,
		companion = { attack = 0.1, speed = 0.3, ramp = 0.07 },
	},
})

add("w_skull_rootmother", {
	name = "Rootmother",
	blurb = "She buried them all. She can call them, too.",
	type = "skull",
	rarity = "Mythic",
	color = rgb(235, 130, 175),
	basic = { name = "Rootbound Mark", blurb = MARK_BLURB },
	signature = {
		id = "mothers_call",
		name = "Mother's Call",
		kind = "Rally",
		blurb = "For ten seconds a phantom copy fights beside every companion, all of them hit harder, and their wounds close.",
		cooldown = 20,
		damage = 0,
		range = 0,
		duration = 10,
		companion = { attack = 0.25, speed = 0.2, heal = 0.06, echo = 1 },
	},
})

add("w_skull_worldbeast", {
	name = "Skull of the Worldbeast",
	blurb = "The forest grew over it, not around it.",
	type = "skull",
	rarity = "Secret",
	color = rgb(125, 235, 240),
	basic = { name = "Worldbeast Mark", blurb = MARK_BLURB },
	signature = {
		id = "the_beast_wakes",
		name = "The Beast Wakes",
		kind = "Rally",
		blurb = "For twelve seconds two phantom copies fight beside every companion, and the mark leaps on whenever its creature falls.",
		cooldown = 22,
		damage = 0,
		range = 0,
		radius = 55,
		duration = 12,
		companion = { attack = 0.2, speed = 0.3, heal = 0.04, echo = 2, hop = true },
	},
})

local function deepFreeze(t: any)
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			deepFreeze(v)
		end
	end
	table.freeze(t)
end

for _, w in Weapons do
	deepFreeze(w)
end

return table.freeze(Weapons)
