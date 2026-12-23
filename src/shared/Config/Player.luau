--!strict
-- Player progression and lifecycle. Caps are APPROVED (GDD §10); curves and timers PROVISIONAL.

local Player = {}

Player.MaxLevel = 100 -- APPROVED
Player.StatPointsPerLevel = 1 -- APPROVED
Player.StatCapFraction = 0.65 -- APPROVED: one stat may hold at most 65% of available points
Player.RespecAndClassChangeLevel = 40 -- APPROVED
Player.RebirthLevel = 40 -- APPROVED: the first rebirth

-- Rebirth: level, XP and stat points start over; everything else stays. Each one asks for a higher level
-- (40, 50, 60 ... up to the level cap) and adds to the permanent income multiplier.
Player.Rebirth = table.freeze({
	LevelStep = 10, -- extra levels asked for by every further rebirth
	IncomePerRebirth = 0.25, -- +25% general income each
	MaxIncomeMultiplier = 5,
})

-- Places where the test tools (class switch, level, finish hatches) are on for everyone: the DEV place only.
Player.DevPlaceIds = table.freeze({ 131837294074861 })

-- Sprint and dash (dan 2026-12-20). Characters are client-owned, so both run on the client; the server checks
-- the dash cooldown, gives the dodge window and lets the movement check allow the burst.
Player.SprintMultiplier = 1.45 -- hold Shift
Player.Dash = table.freeze({
	cooldown = 1.6, -- seconds
	speed = 85, -- studs per second
	duration = 0.2, -- seconds (about 17 studs)
	iframes = 0.25, -- seconds of dodge: creature hits in this window miss
})

-- XP needed to go from level L to L+1 = Base * L ^ Exponent. Pace: level 5 in about 15 minutes, level 10 within
-- the first hour, then gradually slower.
Player.XpCurve = table.freeze({ Base = 40, Exponent = 1.5 })

-- XP for a defeated creature = its species' max HP * PerHp, scaled by its level (Content/SpawnPools.rewardScale).
Player.KillXp = table.freeze({
	PerHp = 0.4,
	Max = 600, -- one creature never gives more than this; bosses pay out through their own rewards
	HelperShare = 0.6, -- players who helped but didn't land the final blow
	HelperMinDamage = 0.1, -- fraction of the creature's max HP that counts as helping
})

-- Gold for reaching a level = Base + PerLevel * level.
Player.LevelGold = table.freeze({ Base = 10, PerLevel = 5 })

-- One-time gifts for the first time a level is reached (a reward table for Systems/Rewards).
Player.Milestones = table.freeze({
	[5] = { food = { GoldenApple = 5 }, gold = 60 },
	[10] = { chests = { chest_standard = 1 } },
	[15] = { food = { GoldenApple = 12 }, gold = 150 },
	[20] = { chests = { chest_standard = 1 }, gold = 200 },
	[30] = { chests = { chest_standard = 2 }, food = { GoldenApple = 25 } },
	[40] = { chests = { chest_guardian = 1 }, gold = 750 },
	[50] = { chests = { chest_guardian = 1, chest_standard = 2 } },
	[75] = { chests = { chest_guardian = 2 }, gold = 2500 },
	[100] = { chests = { chest_guardian = 3 }, gold = 7500 },
}) :: { [number]: any }

-- Onboarding gifts (D025: the pouch pays for the first weapon chest). Skipping the guidance gives both at once.
Player.Onboarding = table.freeze({
	PouchGold = 270, -- never less than the first chest costs (Systems/Tutorial checks the shop price)
	Finish = { xp = 120, food = { GoldenApple = 5 } },
	SkipAtLevel = 5, -- someone this far along (with a creature) is never sent back to the first steps
	SeedWaitSeconds = 130, -- a dropped seed is gone by then: the guidance goes back to the fight
})

-- Settings the client may save: numbers are clamped to their range, toggles are true/false.
Player.SettingRanges = table.freeze({
	music = { 0, 1 },
	sfx = { 0, 1 },
	uiScale = { 0.7, 1.4 },
	cameraSensitivity = { 0.2, 3 },
}) :: { [string]: { number } }
Player.SettingToggles = table.freeze({ "reducedEffects", "reducedShake" }) :: { string }

-- Player level at which active team slots 1..5 unlock.
Player.ActiveSlotUnlockLevels = table.freeze({ 1, 5, 12, 22, 35 })

Player.RespawnDelaySeconds = 2.7 -- the roots take the body and the screen turns black (Controllers/DeathScreen)
Player.CombatExitSeconds = 5 -- no damage dealt/taken for this long = out of combat
Player.IdleKickSeconds = 1800 -- APPROVED: 30 minutes

return table.freeze(Player)
