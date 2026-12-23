--!strict
-- Combat feedback tuning (polish pass 2026-12-20): sound ids, hit-stop, shake, damage number styles,
-- and the safe-zone radius used for the "back home" summary. Presentation only.

local Fx = {}

-- Custom set generated for this game (ForgeGUI, 2026-12-20): three base sounds reused at different
-- pitches. WHOOSH = airy blade swing, IMPACT = soft thump with sparkle, SPELL = moonlit shimmer burst.
local WHOOSH = 120961183290362
local IMPACT = 87363658537851
local SPELL = 118267961923827
Fx.Sounds = table.freeze({
	swing = { id = WHOOSH, volume = 0.4, pitch = { 0.95, 1.1 } },
	-- one consistent hit sound for every weapon and ability (Store: "Hit sound", sharp 0.37 s)
	hit = { id = 139520673393967, volume = 0.5, pitch = { 0.95, 1.08 } },
	hit_heavy = { id = 139520673393967, volume = 0.7, pitch = { 0.78, 0.85 } },
	arcane = { id = SPELL, volume = 0.45, pitch = { 0.95, 1.1 }, cut = 0.5 }, -- Arcane Burst landing
	spirit = { id = SPELL, volume = 0.35, pitch = { 1.3, 1.45 }, cut = 0.5 }, -- Rally
	-- shoot / cast sounds (played where the shot leaves; the hit plays separately on impact)
	shoot_arrow = { id = 136967567038278, volume = 0.6, pitch = { 0.95, 1.05 } }, -- Store: SFX_Bow_Shot_1
	shoot_pierce = { id = 7258329846, volume = 0.65, pitch = { 0.9, 0.95 } }, -- Store: Bow and Arrow Fire
	shoot_bolt = { id = SPELL, volume = 0.3, pitch = { 1.75, 1.9 }, cut = 0.3 },
	cast_burst = { id = SPELL, volume = 0.35, pitch = { 1.2, 1.25 }, cut = 0.5 },
	shoot_spirit = { id = SPELL, volume = 0.25, pitch = { 2.1, 2.3 }, cut = 0.3 },
	hurt = { id = IMPACT, volume = 0.55, pitch = { 0.6, 0.7 } },
	alert = { id = SPELL, volume = 0.3, pitch = { 1.7, 1.7 } },
	pickup = { id = 9116394545, volume = 0.35, pitch = { 1, 1.05 } }, -- Store: Magic Glows Soft Chiming 1
	xp = { id = 9116394876, volume = 0.2, pitch = { 1.25, 1.35 } }, -- Store: Magic Glows Soft Chiming 2
	seed = { id = 8807795651, volume = 0.45, pitch = { 1, 1 } }, -- Store: Fairy dust magic
	kill = { id = 9125639499, volume = 0.45, pitch = { 1.1, 1.2 }, cut = 0.6 }, -- Store: Magic Poof short breathy
	-- UI (Roblox's own free UI set), kept quiet
	ui_hover = { id = 10066931761, volume = 0.12, pitch = { 1, 1.05 } },
	ui_click = { id = 10128760939, volume = 0.25, pitch = { 1, 1 } },
	ui_open = { id = 10128766965, volume = 0.2, pitch = { 1, 1 } },
	ui_close = { id = 10066914500, volume = 0.2, pitch = { 1, 1 } },
	ui_equip = { id = 10066968815, volume = 0.3, pitch = { 1, 1 } },
	ui_release = { id = 10066926605, volume = 0.3, pitch = { 1, 1 } },
	ui_error = { id = 10066914500, volume = 0.25, pitch = { 0.7, 0.7 } },
	ready = { id = 9116395089, volume = 0.2, pitch = { 1.5, 1.5 } }, -- Store: Magic Glows Soft Chiming 4
})

Fx.HitStop = 0.05 -- seconds the attacker's animation and the target freeze on a hit
Fx.HitStopHeavy = 0.1
Fx.ShakeHeavy = 0.35 -- degrees
Fx.ShakeHurt = 0.5

-- Most effect parts and light trails alive at once (halved when the player asks for reduced effects). Beyond
-- the limit the oldest is reused, so a five-player fight never piles up parts.
Fx.MaxParts = 160
Fx.MaxTrails = 48
Fx.MaxNumbers = 28
Fx.MaxRibbons = 64 -- crescents, ground rings, cast circles
Fx.MaxEmitters = 90 -- one-off particle bursts

-- Swing look per weapon type: seconds the crescent takes, how far it reaches inwards (share of the weapon's
-- reach), its sound with pitch and volume, and how hard a hit pushes the camera (degrees).
export type SwingLook = {
	time: number,
	width: number,
	sound: string,
	pitch: number,
	volume: number,
	kick: number,
}
local function swing(time: number, width: number, sound: string, pitch: number, volume: number, kick: number)
	return table.freeze({
		time = time,
		width = width,
		sound = sound,
		pitch = pitch,
		volume = volume,
		kick = kick,
	})
end
Fx.Swing = table.freeze({
	sword = swing(0.16, 0.54, "swing", 1, 1, 0.3),
	dagger = swing(0.1, 0.44, "swing_dagger", 1, 0.9, 0.18),
	axe = swing(0.22, 0.52, "swing_axe", 1, 1, 0.45),
	mace = swing(0.22, 0.55, "swing_mace", 1, 1.05, 0.6),
	greatsword = swing(0.28, 0.5, "swing_great", 1, 1.1, 0.6),
	warstaff = swing(0.2, 0.42, "swing_warstaff", 1, 0.9, 0.3),
}) :: { [string]: SwingLook }

-- Shot sound per weapon type, with pitch and volume.
export type ShotSound = { sound: string, pitch: number, volume: number }
local function shot(sound: string, pitch: number, volume: number)
	return table.freeze({ sound = sound, pitch = pitch, volume = volume })
end
Fx.Shot = table.freeze({
	wand = shot("shoot_bolt", 1, 1),
	staff = shot("shoot_orb", 1, 1),
	warstaff = shot("shoot_bolt", 0.84, 0.7),
	bow = shot("shoot_arrow", 1, 1),
	greatbow = shot("shoot_greatbow", 1, 1),
	crossbow = shot("shoot_crossbow", 1, 1),
	skull = shot("shoot_spirit", 1, 1),
}) :: { [string]: ShotSound }

-- What a landing blow adds to the one shared hit sound, so a mace and an arrow don't land alike.
Fx.HitLayer = table.freeze({
	sword = "on_blade",
	dagger = "on_blade",
	axe = "on_blade",
	greatsword = "on_blunt",
	mace = "on_blunt",
	warstaff = "on_blunt",
	bow = "on_arrow",
	greatbow = "on_arrow",
	crossbow = "on_arrow",
	wand = "on_magic",
	staff = "on_magic",
	skull = "on_magic",
}) :: { [string]: string }

Fx.HealColor = Color3.fromRGB(150, 235, 150)

Fx.DamageColors = table.freeze({
	normal = Color3.fromRGB(240, 232, 255),
	heavy = Color3.fromRGB(255, 205, 90),
	hurt = Color3.fromRGB(255, 85, 85),
	crit = Color3.fromRGB(255, 160, 60),
	quiet = Color3.fromRGB(205, 200, 215), -- companions and other players
})

-- Inside this distance from the world origin is the Mother Tree hub (ring river 248-278, Blockout HUB_R).
Fx.SafeRadius = 262

return table.freeze(Fx)
