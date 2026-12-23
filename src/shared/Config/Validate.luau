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
local Hub = require(Config.Hub)
local Content = Config.Parent.Content
local Chests = require(Content.Chests)
local Foods = require(Content.Foods)
local PlotThemes = require(Content.PlotThemes)
local Shop = require(Content.Shop)
local WeaponDefs = require(Content.Weapons)
local ChestOdds = require(Config.Parent.Logic.ChestOdds)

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
	{
		name = "Economy.OfflineIncomeShare",
		value = Economy.OfflineIncomeShare,
		min = 0,
		max = 1,
		unit = "fraction",
	},
	{ name = "Economy.StationedMax", value = Economy.StationedMax, min = 1, max = 6, unit = "creatures" },
	{ name = "Economy.KillGold.PerHp", value = Economy.KillGold.PerHp, min = 0.001, max = 1, unit = "gold" },
	{
		name = "Economy.KillGold.HelperShare",
		value = Economy.KillGold.HelperShare,
		min = 0,
		max = 1,
		unit = "fraction",
	},
	{
		name = "Economy.Gather.Min",
		value = Economy.Gather.Min,
		min = 1,
		max = Economy.Gather.Max,
		unit = "food",
	},
	{
		name = "Economy.Gather.RespawnSeconds",
		value = Economy.Gather.RespawnSeconds,
		min = 30,
		max = 3600,
		unit = "s",
	},
	{ name = "Economy.Forge.MaxStars", value = Economy.Forge.MaxStars, min = 5, max = 5, unit = "stars" },
	{ name = "Hub.PlotCount", value = Hub.PlotCount, min = 6, max = 6, unit = "plots" },
}

local Validate = {}

-- Shop, chests, forge, dressings and travel: everything that takes or gives something of value.
local function economyErrors(add: (string) -> ())
	local classes: { [string]: boolean } = {}
	for id, w in WeaponDefs :: any do
		classes[w.class] = true
		if table.find(Rarity.Tiers :: any, w.rarity) == nil then
			add(`Weapons.{id} has unknown rarity {w.rarity}`)
		end
	end
	for id, chest in Chests :: any do
		local ok, why = Odds.check(chest.odds, 100)
		if not ok then
			add(`Chests.{id}.odds: {why}`)
		end
		for _, tier in Rarity.Tiers do
			if chest.odds[tier] == nil then
				add(`Chests.{id}.odds is missing tier {tier}`)
			end
		end
		for class in classes do
			local total = 0
			for _, e in ChestOdds.entries(id, class) do
				total += e.percent
				if not WeaponDefs[e.weaponId] then
					add(`Chests.{id} can give unknown weapon {e.weaponId}`)
				end
			end
			if math.abs(total - 100) > 1e-6 then
				add(`Chests.{id} for {class} totals {total}, expected 100`)
			end
		end
	end
	for id, item in Shop :: any do
		if item.id ~= id then
			add(`Shop.{id} has id {item.id}`)
		end
		if type(item.price) ~= "number" or item.price ~= item.price or item.price <= 0 then
			add(`Shop.{id}.price must be above 0`)
		end
		if (item.kind == "food" or item.kind == "bag") and (not item.food or not Foods[item.food]) then
			add(`Shop.{id} sells unknown food {item.food}`)
		end
		if item.kind == "food" and (item.amount or 0) < 1 then
			add(`Shop.{id}.amount must be at least 1`)
		end
		if item.kind == "bag" and (not item.range or item.range[1] < 1 or item.range[1] > item.range[2]) then
			add(`Shop.{id}.range must be min <= max, from 1`)
		end
		if item.kind == "chest" and (not item.chest or not Chests[item.chest]) then
			add(`Shop.{id} sells unknown chest {item.chest}`)
		end
		if item.kind == "weapon" then
			for class in classes do
				local found = false
				for _, w in WeaponDefs :: any do
					found = found or (w.class == class and w.rarity == item.rarity)
				end
				if not found then
					add(`Shop.{id}: {class} has no {item.rarity} weapon`)
				end
			end
		end
	end
	for id in Foods :: any do
		if (Creature.FoodXp[id] or 0) <= 0 then
			add(`Creature.FoodXp.{id} must be above 0`)
		end
	end
	local forge = Economy.Forge
	for name, list in { DamageMult = forge.DamageMult, AbilityMult = forge.AbilityMult } :: any do
		if #list ~= forge.MaxStars or list[1] ~= 1 then
			add(`Economy.Forge.{name} needs {forge.MaxStars} entries starting at 1`)
		end
		for i = 2, #list do
			if list[i] < list[i - 1] then
				add(`Economy.Forge.{name} must not fall with more stars`)
			end
		end
	end
	for name, list in { Duplicates = forge.Duplicates, Gold = forge.Gold } :: any do
		if #list ~= forge.MaxStars - 1 then
			add(`Economy.Forge.{name} needs {forge.MaxStars - 1} entries`)
		end
		for _, n in list do
			if n <= 0 then
				add(`Economy.Forge.{name} must be above 0`)
			end
		end
	end
	for _, tier in Rarity.Tiers do
		if (forge.RarityGold[tier] or 0) <= 0 then
			add(`Economy.Forge.RarityGold.{tier} must be above 0`)
		end
	end
	for id, theme in PlotThemes :: any do
		if theme.id ~= id or theme.price < 0 then
			add(`PlotThemes.{id}: id must match and price can't be negative`)
		end
	end
	if not PlotThemes.Grove or PlotThemes.Grove.price ~= 0 then
		add("PlotThemes.Grove must exist and be free: every new player starts with it")
	end
	for _, place in Economy.TravelPlaces do
		if place.cost < 0 or (place.id == "hub" and place.cost ~= 0) then
			add(`Economy.TravelPlaces.{place.id}: the way home is free, no cost is negative`)
		end
	end
end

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

	economyErrors(function(message: string)
		table.insert(errors, message)
	end)

	return errors
end

function Validate.assertAll()
	local errors = Validate.collectErrors()
	if #errors > 0 then
		error("[Config] invalid configuration:\n  " .. table.concat(errors, "\n  "))
	end
end

return table.freeze(Validate)
