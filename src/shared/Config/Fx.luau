--!strict
-- Combat feedback tuning (polish pass 2026-12-20): sound ids, hit-stop, shake, damage number styles,
-- and the safe-zone radius used for the "back home" summary. Presentation only.

local Fx = {}

-- Creator Store audio (free). Swap freely at the audio pass.
Fx.Sounds = table.freeze({
	swing = { id = 5789211405, volume = 0.35, pitch = { 0.95, 1.1 } },
	blade = { id = 7171761940, volume = 0.5, pitch = { 0.9, 1.1 } },
	heavy = { id = 138382448405483, volume = 0.6, pitch = { 0.85, 0.95 } },
	arcane = { id = 107001835875685, volume = 0.45, pitch = { 0.95, 1.15 } },
	arrow = { id = 114751690910911, volume = 0.5, pitch = { 0.95, 1.1 } },
	spirit = { id = 107001835875685, volume = 0.35, pitch = { 1.3, 1.5 } },
	hurt = { id = 138382448405483, volume = 0.5, pitch = { 0.7, 0.8 } },
	alert = { id = 104620233396865, volume = 0.45, pitch = { 1, 1 } },
	pickup = { id = 4612374209, volume = 0.4, pitch = { 0.95, 1.1 } },
	xp = { id = 93529351909119, volume = 0.25, pitch = { 1.1, 1.3 } },
	seed = { id = 79130903404606, volume = 0.55, pitch = { 1, 1 } },
	kill = { id = 7171761940, volume = 0.55, pitch = { 0.6, 0.7 } },
	ready = { id = 99102731755541, volume = 0.3, pitch = { 1.4, 1.4 } },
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
