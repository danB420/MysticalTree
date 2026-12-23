--!strict
-- Player stat math (GDD §10). Pure: shared so the UI can preview; the server result is authoritative.
-- One point per level after 1 (99 at level 100); any one stat may hold at most 65% of available points.

local Combat = require(script.Parent.Parent.Config.Combat)
local Player = require(script.Parent.Parent.Config.Player)

export type StatName = "HP" | "Agility" | "Focus" | "Defense" | "Power"
export type Points = { HP: number, Agility: number, Focus: number, Defense: number, Power: number }

local Stats = {}

Stats.Names = table.freeze({ "HP", "Agility", "Focus", "Defense", "Power" }) :: { StatName }

-- PROVISIONAL per-point effects
Stats.HpPerPoint = 8
Stats.AgilityPerPoint = 0.01 -- +1% move and attack speed
Stats.FocusCdrPerPoint = 0.008 -- 0.8% cooldown reduction
Stats.MaxCdr = 0.4
Stats.DefensePerPoint = 2 -- flat defense rating (mitigated by Combat.DefenseK)
Stats.PowerPerPoint = 0.02 -- +2% damage / Summoner buff strength

function Stats.available(level: number): number
	return math.max(0, math.floor(level) - 1) * Player.StatPointsPerLevel
end

function Stats.spent(p: Points): number
	return p.HP + p.Agility + p.Focus + p.Defense + p.Power
end

-- Cap for one stat: 65% of the points available at this level (at least 1 so level 2 can spend).
function Stats.capFor(level: number): number
	return math.max(1, math.floor(Stats.available(level) * Player.StatCapFraction))
end

function Stats.canAdd(p: Points, level: number, stat: StatName): boolean
	return Stats.spent(p) < Stats.available(level) and (p :: any)[stat] + 1 <= Stats.capFor(level)
end

export type Derived = {
	maxHp: number,
	speedMult: number,
	cdrMult: number,
	defense: number,
	powerMult: number,
	critChance: number, -- 0..1
}

function Stats.derive(p: Points, baseHp: number): Derived
	return {
		maxHp = baseHp + p.HP * Stats.HpPerPoint,
		speedMult = 1 + p.Agility * Stats.AgilityPerPoint,
		cdrMult = 1 - math.min(Stats.MaxCdr, p.Focus * Stats.FocusCdrPerPoint),
		defense = p.Defense * Stats.DefensePerPoint,
		powerMult = 1 + p.Power * Stats.PowerPerPoint,
		critChance = math.min(
			Combat.CritChanceCap,
			Combat.CritChance + p.Power * Combat.CritPerPower + p.Agility * Combat.CritPerAgility
		),
	}
end

-- Seconds between two basic attacks. Client and server both use this, so queued clicks never get lost.
function Stats.basicInterval(cooldown: number, speedMult: number): number
	return math.max(Combat.MinBasicInterval, cooldown / math.max(speedMult, 0.1))
end

return table.freeze(Stats)
