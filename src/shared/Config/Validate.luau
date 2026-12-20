--!strict
-- Startup validation for every config module. The server calls assertAll() before any system
-- starts; a bad value stops the server in DEV instead of silently shipping broken odds.
-- RULES doubles as the machine-readable part of the Configuration Reference (name, unit, range).

local Config = script.Parent
local Odds = require(Config.Parent.Logic.Odds)

local Rarity = require(Config.Rarity)
local SoulSeeds = require(Config.SoulSeeds)
local Player = require(Config.Player)
local Creature = require(Config.Creature)
local World = require(Config.World)
local Economy = require(Config.Economy)

type Rule = { name: string, value: number, min: number, max: number, unit: string }

local RULES: { Rule } = {
	{ name = "SoulSeeds.CarryCapacity", value = SoulSeeds.CarryCapacity, min = 3, max = 3, unit = "seeds" },
	{ name = "SoulSeeds.ReservedSlots", value = SoulSeeds.ReservedSlots, min = 1, max = 1, unit = "seeds" },
	{ name = "SoulSeeds.HatcherySlots", value = SoulSeeds.HatcherySlots, min = 5, max = 5, unit = "slots" },
	{
		name = "SoulSeeds.DropLifetimeSeconds",
		value = SoulSeeds.DropLifetimeSeconds,
		min = 10,
		max = 900,
		unit = "s",
	},
	{
		name = "SoulSeeds.ClaimDistanceStuds",
		value = SoulSeeds.ClaimDistanceStuds,
		min = 4,
		max = 40,
		unit = "studs",
	},
	{
		name = "SoulSeeds.X5Event.SpeedMultiplier",
		value = SoulSeeds.X5Event.SpeedMultiplier,
		min = 5,
		max = 5,
		unit = "x",
	},
	{
		name = "SoulSeeds.X5Event.DurationSeconds",
		value = SoulSeeds.X5Event.DurationSeconds,
		min = 300,
		max = 600,
		unit = "s",
	},
	{
		name = "Rarity.MutationChancePercent",
		value = Rarity.MutationChancePercent,
		min = 0,
		max = 5,
		unit = "%",
	},
	{ name = "Player.MaxLevel", value = Player.MaxLevel, min = 100, max = 100, unit = "level" },
	{
		name = "Player.StatCapFraction",
		value = Player.StatCapFraction,
		min = 0.65,
		max = 0.65,
		unit = "fraction",
	},
	{
		name = "Player.RespawnDelaySeconds",
		value = Player.RespawnDelaySeconds,
		min = 0,
		max = 30,
		unit = "s",
	},
	{ name = "Player.CombatExitSeconds", value = Player.CombatExitSeconds, min = 1, max = 30, unit = "s" },
	{ name = "Player.IdleKickSeconds", value = Player.IdleKickSeconds, min = 1800, max = 1800, unit = "s" },
	{ name = "Creature.MaxLevel", value = Creature.MaxLevel, min = 50, max = 50, unit = "level" },
	{ name = "Creature.MaxActiveTeam", value = Creature.MaxActiveTeam, min = 5, max = 5, unit = "creatures" },
	{
		name = "World.SpawnProtectionSeconds",
		value = World.SpawnProtectionSeconds,
		min = 0,
		max = 3,
		unit = "s",
	},
	{
		name = "Economy.OfflineIncomeCapSeconds",
		value = Economy.OfflineIncomeCapSeconds,
		min = 0,
		max = 86400,
		unit = "s",
	},
}

local Validate = {}

function Validate.collectErrors(): { string }
	local errors: { string } = {}

	for _, rule in RULES do
		if rule.value ~= rule.value or rule.value < rule.min or rule.value > rule.max then
			table.insert(errors, `{rule.name} = {rule.value} {rule.unit}, allowed {rule.min}..{rule.max}`)
		end
	end

	for biome, odds in Rarity.BiomeHatchOdds do
		local ok, why = Odds.check(odds, 100)
		if not ok then
			table.insert(errors, `Rarity.BiomeHatchOdds.{biome}: {why}`)
		end
		for _, tier in Rarity.Tiers do
			if odds[tier] == nil then
				table.insert(errors, `Rarity.BiomeHatchOdds.{biome} is missing tier {tier}`)
			end
		end
	end

	local ok, why = Odds.check(Rarity.MutationElementOdds, 100)
	if not ok then
		table.insert(errors, `Rarity.MutationElementOdds: {why}`)
	end

	for _, tier in Rarity.Tiers do
		if SoulSeeds.CrackPresses[tier] == nil then
			table.insert(errors, `SoulSeeds.CrackPresses missing tier {tier}`)
		end
		local range = Creature.RarityStatMultiplier[tier]
		if range == nil or range[1] > range[2] then
			table.insert(errors, `Creature.RarityStatMultiplier.{tier} missing or min > max`)
		end
	end

	local slots = Player.ActiveSlotUnlockLevels
	if #slots ~= Creature.MaxActiveTeam or slots[1] ~= 1 then
		table.insert(errors, "Player.ActiveSlotUnlockLevels must list 5 levels starting at 1")
	end
	for i = 2, #slots do
		if slots[i] <= slots[i - 1] or slots[i] > Player.MaxLevel then
			table.insert(errors, "Player.ActiveSlotUnlockLevels must increase and stay within MaxLevel")
		end
	end

	return errors
end

function Validate.assertAll()
	local errors = Validate.collectErrors()
	if #errors > 0 then
		error("[Config] invalid configuration:\n  " .. table.concat(errors, "\n  "))
	end
end

return table.freeze(Validate)
