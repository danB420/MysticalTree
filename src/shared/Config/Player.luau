--!strict
-- Player progression and lifecycle. Caps are APPROVED (GDD §10); curves and timers PROVISIONAL.

local Player = {}

Player.MaxLevel = 100 -- APPROVED
Player.StatPointsPerLevel = 1 -- APPROVED
Player.StatCapFraction = 0.65 -- APPROVED: one stat may hold at most 65% of available points
Player.RespecAndClassChangeLevel = 40 -- APPROVED
Player.RebirthLevel = 40 -- APPROVED

-- Places where the test tools (class switch, level, finish hatches) are on for everyone: the DEV place only.
Player.DevPlaceIds = table.freeze({ 131837294074861 })

-- XP needed to go from level L to L+1 = Base * L ^ Exponent
Player.XpCurve = table.freeze({ Base = 40, Exponent = 1.6 })

-- Player level at which active team slots 1..5 unlock.
Player.ActiveSlotUnlockLevels = table.freeze({ 1, 5, 12, 22, 35 })

Player.RespawnDelaySeconds = 5
Player.CombatExitSeconds = 5 -- no damage dealt/taken for this long = out of combat
Player.IdleKickSeconds = 1800 -- APPROVED: 30 minutes

return table.freeze(Player)
