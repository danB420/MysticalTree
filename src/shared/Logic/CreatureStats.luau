--!strict
-- What an owned creature's stats are, from its record (server data and client snapshot use the same fields):
-- species base x growth per level x the multiplier rolled for that stat at hatch.

local CreatureConfig = require(script.Parent.Parent.Config.Creature)
local PlayerConfig = require(script.Parent.Parent.Config.Player)
local Companions = require(script.Parent.Parent.Content.Companions)
local Curves = require(script.Parent.Curves)

export type Record = {
	s: string,
	r: number,
	m: number?,
	l: number,
	x: number?,
	g: number?,
	st: { [string]: number }?,
	n: string?, -- given name
	f: boolean?, -- favourite
}
export type StatBlock = {
	HP: number,
	Attack: number,
	AttackSpeed: number,
	MovementSpeed: number,
	Defense: number,
	Income: number,
}

local CreatureStats = {}

CreatureStats.Names = table.freeze({ "HP", "Attack", "AttackSpeed", "MovementSpeed", "Defense", "Income" })

function CreatureStats.derive(rec: Record): StatBlock
	local def = Companions.get(rec.s)
	local out: { [string]: number } = {}
	for _, name in CreatureStats.Names do
		local base = def.base[name] or CreatureConfig.BaselineStats[name] or 1
		local growth = def.growth[name] or 0
		local mult = (rec.st and rec.st[name]) or rec.g or 1
		if name == "AttackSpeed" or name == "MovementSpeed" then
			mult = 1 + (mult - 1) * 0.25 -- speeds grow gently, or high tiers would be uncontrollable
		end
		out[name] = base * (1 + growth * (rec.l - 1)) * mult
	end
	return out :: any
end

-- XP needed for the next level, or nil at the cap.
function CreatureStats.xpToNext(level: number): number?
	if level >= CreatureConfig.MaxLevel then
		return nil
	end
	return Curves.xpToNext(CreatureConfig.XpCurve, level)
end

-- Adds XP to (level, xp). Returns the new level, xp and how much of the XP was used (the rest hit the cap).
function CreatureStats.addXp(level: number, xp: number, amount: number): (number, number, number)
	local used = 0
	while amount > 0 do
		local need = CreatureStats.xpToNext(level)
		if not need then
			return level, 0, used
		end
		local step = math.min(amount, need - xp)
		xp += step
		used += step
		amount -= step
		if xp >= need then
			level += 1
			xp = 0
		end
	end
	return level, xp, used
end

-- XP one unit of this food is worth to this species (0: it won't eat it).
function CreatureStats.foodXp(speciesId: string, foodId: string): number
	return if Companions.get(speciesId).food == foodId then CreatureConfig.FoodXp[foodId] or 0 else 0
end

-- How many units of food take a creature from (level, xp) to the level cap (0 at the cap).
function CreatureStats.foodToCap(level: number, xp: number, perUnit: number): number
	if perUnit <= 0 then
		return 0
	end
	local need = -xp
	for l = level, CreatureConfig.MaxLevel - 1 do
		need += Curves.xpToNext(CreatureConfig.XpCurve, l)
	end
	return if level >= CreatureConfig.MaxLevel then 0 else math.max(0, math.ceil(need / perUnit))
end

-- Active team slots a player of this level has.
function CreatureStats.teamSlots(playerLevel: number): number
	local n = 0
	for _, needed in PlayerConfig.ActiveSlotUnlockLevels do
		if playerLevel >= needed then
			n += 1
		end
	end
	return math.max(1, n)
end

return table.freeze(CreatureStats)
