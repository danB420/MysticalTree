--!strict
-- Player combat values. PROVISIONAL: tuned through playtests. Per-weapon numbers live in Content/Weapons.

local Combat = {}

Combat.PlayerBaseHP = 100
Combat.OutOfCombatRegenPerSecond = 0.05 -- fraction of max HP per second once out of combat
Combat.RegenTickSeconds = 0.5

-- Reach checks run on server positions. Allowance absorbs latency and hitbox size.
Combat.ReachAllowanceStuds = 3
Combat.MaxTargetsPerSwing = 3 -- weapons can override it (basic.targets)

-- Defense mitigation: damage * K / (K + defense)
Combat.DefenseK = 100

-- Basic attacks never come faster than this, however much Agility (the remote allows 5 uses a second).
Combat.MinBasicInterval = 0.21
Combat.HeavyHold = 0.6 -- seconds of hold that turn a melee swing into a heavy hit (weapons can override it)

-- Critical hits. Power and Agility add a little; the summoner's companions never use this.
Combat.CritChance = 0.05
Combat.CritPerPower = 0.001
Combat.CritPerAgility = 0.0015
Combat.CritChanceCap = 0.3
Combat.CritMultiplier = 1.6

Combat.LastTargetSeconds = 6 -- how long Combat.lastTarget remembers a creature

-- Weapon damage by rarity, on top of the type's base damage: about +14% per tier. The rest of a rare weapon's
-- worth is its signature.
Combat.RarityPower = table.freeze({
	Common = 1,
	Uncommon = 1.13,
	Rare = 1.28,
	Epic = 1.45,
	Legendary = 1.65,
	Mythic = 1.88,
	Secret = 2.15,
}) :: { [string]: number }

-- A summoner's phantom companions strike for this share of the real companion's damage.
Combat.PhantomDamage = 0.35

-- Creatures with at least this much health can't be pulled or knocked around.
Combat.ImmovableHp = 900

-- Gold for a copy that no star needs any more (five stars reached, or enough copies saved up).
Combat.SpareCopyGold = table.freeze({
	Common = 25,
	Uncommon = 50,
	Rare = 110,
	Epic = 260,
	Legendary = 650,
	Mythic = 1600,
	Secret = 4000,
}) :: { [string]: number }

return table.freeze(Combat)
