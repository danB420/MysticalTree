--!strict
-- Creature progression. Level cap APPROVED; values PROVISIONAL.

local Creature = {}

Creature.MaxLevel = 50 -- APPROVED
Creature.MaxActiveTeam = 5 -- APPROVED

-- XP to go from level L to L+1 = Base * L ^ Exponent. Food is the only source: level 10 takes about 60 apples,
-- level 50 about 2,400.
Creature.XpCurve = table.freeze({ Base = 20, Exponent = 1.25 })

-- XP given by one unit of each biome food.
Creature.FoodXp = table.freeze({
	GoldenApple = 25,
}) :: { [string]: number }

-- Baseline common-creature stats at level 1; species scale these in Content.
Creature.BaselineStats = table.freeze({
	HP = 100,
	Attack = 25,
	AttackSpeed = 0.7, -- attacks per second
	MovementSpeed = 20, -- studs per second
	Defense = 10,
	Income = 1, -- gold per minute when stationed
})

-- Rarity stat multiplier range (min, max) rolled at hatch. Early example 1.0-1.5 for Common (GDD §8).
Creature.RarityStatMultiplier = table.freeze({
	Common = table.freeze({ 1.0, 1.5 }),
	Uncommon = table.freeze({ 1.4, 1.9 }),
	Rare = table.freeze({ 1.8, 2.4 }),
	Epic = table.freeze({ 2.3, 3.0 }),
	Legendary = table.freeze({ 2.9, 3.7 }),
	Mythic = table.freeze({ 3.6, 4.5 }),
	Secret = table.freeze({ 4.4, 5.5 }),
}) :: { [string]: { number } }

-- Renaming: free, filtered, and not more often than this.
Creature.NameMaxLength = 20
Creature.RenameCooldownSeconds = 60

return table.freeze(Creature)
