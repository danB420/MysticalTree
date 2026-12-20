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
	blade = { id = IMPACT, volume = 0.55, pitch = { 0.95, 1.1 } },
	heavy = { id = IMPACT, volume = 0.7, pitch = { 0.75, 0.85 } },
	arcane = { id = SPELL, volume = 0.45, pitch = { 0.95, 1.1 }, cut = 0.5 },
	arrow = { id = IMPACT, volume = 0.5, pitch = { 1.25, 1.35 } }, -- arrow landing thunk
	spirit = { id = SPELL, volume = 0.35, pitch = { 1.3, 1.45 }, cut = 0.5 },
	-- shoot / cast sounds (played where the shot leaves; hits play separately on impact)
	shoot_arrow = { id = 87013836896920, volume = 0.45, pitch = { 0.95, 1.05 }, cut = 0.5 }, -- Store: arrow shot
	shoot_pierce = { id = 87013836896920, volume = 0.6, pitch = { 0.8, 0.85 }, cut = 0.6 },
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

Fx.DamageColors = table.freeze({
	normal = Color3.fromRGB(240, 232, 255),
	heavy = Color3.fromRGB(255, 205, 90),
	hurt = Color3.fromRGB(255, 85, 85),
})

-- Inside this distance from the world origin is the Mother Tree hub (ring river 248-278, Blockout HUB_R).
Fx.SafeRadius = 262

return table.freeze(Fx)
