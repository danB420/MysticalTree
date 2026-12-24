--!strict
-- Which baked clip (Anim/Clips/<model>, made by tools/critterkit) a skinned creature plays for what the server says it does.
-- The keys of `moves` are the `move` of an attack in Content/Species, or its kind. Companions (Content/Companions) use
-- kinds their wild selves don't have: a basic attack is Melee or Projectile, and every dash ends as a Charge.

export type Part = { any } -- clip name, from (s), to (s)
export type Act = {
	windup: { Part }, -- fitted to the windup: its last frame is the moment of the blow
	again: { Part }?, -- windup of a second dash
	strike: { Part }?,
	other: { Part }?, -- every other strike
	loose: boolean?, -- the strike keeps its own pace
	recover: { Part }?,
	through: boolean?, -- the server often strikes and recovers in the same instant: play the strike all the same
	gait: string?, -- the strike is this gait, driven by the distance covered
	stay: boolean?, -- stays down to the end of the recovery instead of getting up in time
}
export type Set = {
	idle: string,
	rest: string?, -- a longer rest, when nothing happens for a while
	gaits: { { clip: string, speed: number } }, -- speed (studs/s) at which each is at its best
	hop: string?, -- hops on the server's clock instead of walking
	fly: { hover: string, fast: string, glide: string }?, -- never walks: `idle` is sitting on a perch
	hurt: string,
	tired: string,
	death: string,
	steer: { string }, -- bones that bend into a turn
	turn: { clip: string, degrees: number }?, -- steps on the spot while it turns: one loop for so many degrees
	stomps: { number }?, -- moments of a gait's loop at which a foot comes down hard (CreatureAnimator)
	heavy: number?, -- changes from one thing to the next take this much longer
	rise: number?, -- seconds to get up at the end of a recovery
	deathSeconds: number?, -- how long the server leaves the body
	moves: { [string]: Act },
}

local STEER = { "Chest", "Neck", "Head" }

local sets: { [string]: Set } = {
	StarDeer = {
		idle = "idle",
		rest = "graze",
		gaits = { { clip = "walk", speed = 6 }, { clip = "trot", speed = 10 }, { clip = "run", speed = 16 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Chest", "Neck", "Neck2", "Head" },
		moves = {
			starcall = { windup = { { "star_wind" } }, recover = { { "star_fall" } } },
			Charge = {
				windup = { { "charge_wind" } },
				strike = { { "charge" } },
				recover = { { "charge_stop" } },
			},
			Melee = { windup = { { "jab", 0, 0.55 } }, recover = { { "jab", 0.55 } } },
		},
	},
	FimbleFeet = {
		idle = "idle",
		rest = "graze",
		gaits = { { clip = "walk", speed = 6 }, { clip = "trot", speed = 11 }, { clip = "run", speed = 19 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Chest", "Neck", "Neck2", "Head" },
		moves = {
			Charge = {
				windup = { { "dash_wind" } },
				again = { { "dash_turn" } },
				strike = { { "dash" } },
				recover = { { "dash_stop" } },
			},
			gust = { windup = { { "gust_wind" } }, recover = { { "gust_throw" } } },
			Nova = { windup = { { "gust_wind" } }, recover = { { "gust_throw" } } },
			Melee = { windup = { { "flick", 0, 0.4 } }, recover = { { "flick", 0.4 } } },
		},
	},
	GoldenBarnOwl = {
		idle = "idle",
		gaits = {},
		fly = { hover = "hover", fast = "fly", glide = "glide" },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Head" },
		moves = {
			flash = { windup = { { "flash_wind" } }, recover = { { "flash_hit" } } },
			Swoop = {
				windup = { { "dive_wind" } },
				strike = { { "dive" } },
				recover = { { "dive_end" } },
			},
			Charge = { windup = { { "dive_wind" } }, strike = { { "dive" } }, recover = { { "dive_end" } } },
			Melee = { windup = { { "dive_wind", 0.3, 0.9 } }, recover = { { "dive_end" } } },
		},
	},
	WitchFrog = {
		idle = "idle",
		gaits = {},
		hop = "hop",
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Head" },
		moves = {
			hexhop = {
				windup = { { "hex_wind" } },
				strike = { { "hex_air" } },
				recover = { { "hex_land" } },
			},
			Projectile = { windup = { { "spit", 0, 0.7 } }, recover = { { "spit", 0.7 } } },
			Beam = { windup = { { "lash", 0, 0.6 } }, recover = { { "lash", 0.6 } } },
		},
	},
	LongTailSquirrel = {
		idle = "idle",
		gaits = { { clip = "walk", speed = 9 }, { clip = "run", speed = 16 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Chest", "Head" },
		moves = {
			cyclone = {
				windup = { { "spin_wind" } },
				strike = { { "spin" } },
				recover = { { "dizzy" } },
			},
			Slam = { windup = { { "slam_wind" } }, recover = { { "slam_hit" } } },
			Charge = { windup = { { "slam_wind" } }, strike = { { "spin" } }, recover = { { "slam_hit" } } },
			Melee = { windup = { { "nip", 0, 0.45 } }, recover = { { "nip", 0.45 } } },
			Projectile = { windup = { { "nip", 0, 0.45 } }, recover = { { "nip", 0.45 } } },
		},
	},
	Foxcat = {
		idle = "idle",
		rest = "sit",
		gaits = { { clip = "walk", speed = 5 }, { clip = "trot", speed = 9.5 }, { clip = "run", speed = 18 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = STEER,
		moves = {
			Melee = { windup = { { "swipe", 0, 0.45 } }, recover = { { "swipe", 0.45 } } },
			Leap = {
				windup = { { "jump_wind" } },
				strike = { { "jump_air" } },
				recover = { { "jump_land" } },
			},
			flurry = {
				windup = { { "flurry_wind" } },
				again = { { "flurry_rewind" } },
				strike = { { "dash_r" } },
				other = { { "dash_l" } },
			},
			Flurry = { -- the companion's: five slashes on the spot
				windup = { { "flurry_wind" } },
				strike = { { "dash_r" }, { "dash_l" }, { "dash_r" }, { "dash_l" } },
				recover = { { "swipe", 0.6 } },
			},
		},
	},
	RuneBear = {
		idle = "idle",
		rest = "sniff",
		gaits = { { clip = "walk", speed = 6 }, { clip = "run", speed = 12 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = STEER,
		moves = {
			awaken = { windup = { { "awaken_wind" } }, recover = { { "awaken_hit" } } },
			rear = { windup = { { "rear_wind" } }, recover = { { "rear_hit" } } },
			Slam = { windup = { { "rear_wind" } }, recover = { { "rear_hit" } } },
			Charge = {
				windup = { { "charge_wind" } },
				again = { { "charge_turn" } },
				strike = { { "charge" } },
				recover = { { "charge_stop" } },
			},
			Melee = { windup = { { "swipe", 0, 0.7 } }, recover = { { "swipe", 0.7 } } },
			Nova = { windup = { { "bellow", 0, 0.4 } }, recover = { { "bellow", 0.4 } } },
		},
	},
	-- The boss (Systems/Bosses). Its windups end in the first moments of the blow, so that it lands when the server says.
	AncientGuardian = {
		idle = "idle",
		gaits = { { clip = "walk", speed = 11 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = { "Chest", "Head" },
		turn = { clip = "turn", degrees = 70 },
		stomps = { 0, 0.5 },
		heavy = 3,
		rise = 0.9,
		deathSeconds = 5,
		moves = {
			sweep = {
				windup = { { "sweep_wind" }, { "sweep_hit", 0, 0.12 } },
				strike = { { "sweep_hit", 0.12 } },
				recover = { { "sweep_end" } },
			},
			sweepback = {
				windup = { { "back_wind" }, { "back_hit", 0, 0.12 } },
				strike = { { "back_hit", 0.12 } },
				recover = { { "sweep_end", 0.4 } },
			},
			slam = {
				windup = { { "slam_wind" }, { "slam_hit", 0, 0.17 } },
				again = { { "slam_again" } },
				strike = { { "slam_hit", 0.17 } },
				loose = true,
				through = true,
				recover = { { "slam_end" } },
			},
			roots = {
				windup = { { "roots_wind" }, { "roots_hit", 0, 0.18 } },
				strike = { { "roots_hit", 0.18 } },
				recover = { { "roots_end" } },
			},
			spores = {
				windup = { { "spores_wind" }, { "spores_hit", 0, 0.12 } },
				strike = { { "spores_hit", 0.12 } },
				through = true,
			},
			charge = { windup = { { "rush_wind" } }, gait = "rush", recover = { { "rush_end" } } },
			vines = {
				windup = { { "grip_wind" }, { "grip_hit", 0, 0.1 } },
				strike = { { "grip_hit", 0.1 } },
				recover = { { "grip_end" } },
			},
			pods = {
				windup = { { "pods_wind" }, { "pods_hit", 0, 0.14 } },
				strike = { { "pods_hit", 0.14 } },
				through = true,
			},
			call = {
				windup = { { "call_wind" }, { "call_hit", 0, 0.12 } },
				strike = { { "call_hit", 0.12 } },
				through = true,
			},
			roar = { windup = { { "roar" } } }, -- starts on its knee: how it wakes, and how it gets up between phases
			stagger = { windup = {}, recover = { { "kneel" } } },
			kneel = { windup = {}, recover = { { "kneel" } }, stay = true },
		},
	},
	GiganticRabbit = {
		idle = "idle",
		gaits = { { clip = "walk", speed = 10 }, { clip = "run", speed = 18 } },
		hurt = "hurt",
		tired = "winded",
		death = "death",
		steer = STEER,
		moves = {
			burrow = {
				windup = { { "stomp_wind", 0, 0.38 }, { "burrow" } },
				strike = { { "burrow", 0.349, 0.35 } },
				recover = { { "erupt" } },
			},
			Slam = { windup = { { "rear_wind" } }, recover = { { "rear_hit" } } },
			Leap = {
				windup = { { "jump_wind" } },
				strike = { { "jump_air" } },
				recover = { { "jump_land" } },
			},
			Charge = {
				windup = { { "jump_wind" } },
				strike = { { "jump_air" } },
				recover = { { "jump_land" } },
			},
			Melee = { windup = { { "kick", 0, 0.6 } }, recover = { { "kick", 0.6 } } },
		},
	},
}

return { sets = sets }
