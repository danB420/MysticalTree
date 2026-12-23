--!strict
-- Weapon star upgrades (GDD 11). Pure: the server applies it, combat reads the multipliers, the Forge window
-- previews with the same functions. One copy + 13 duplicates = five stars; duplicates are per exact weapon.

local Economy = require(script.Parent.Parent.Config.Economy)

local cfg = Economy.Forge

local Forge = {}

Forge.MaxStars = cfg.MaxStars

local function clampStars(stars: number?): number
	return math.clamp(math.floor(stars or 1), 1, cfg.MaxStars)
end

-- Multiplies the weapon's damage. weaponId only matters for weapons with their own table in Config/Economy.
function Forge.damageMult(stars: number?, weaponId: string?): number
	local own = if weaponId then cfg.WeaponDamageMult[weaponId] else nil
	local list = (own or cfg.DamageMult) :: { number }
	return list[clampStars(stars)] or 1
end

-- Multiplies the signature's strength (damage, heal, buff amount), on top of nothing else.
function Forge.abilityMult(stars: number?): number
	return (cfg.AbilityMult :: { number })[clampStars(stars)] or 1
end

-- Duplicates used up by the next star, or nil at the cap.
function Forge.duplicatesFor(stars: number?): number?
	local s = clampStars(stars)
	return if s >= cfg.MaxStars then nil else (cfg.Duplicates :: { number })[s]
end

-- Gold for the next star, or nil at the cap.
function Forge.goldFor(stars: number?, rarity: string): number?
	local s = clampStars(stars)
	if s >= cfg.MaxStars then
		return nil
	end
	local raw = (cfg.Gold :: { number })[s] * (cfg.RarityGold[rarity] or 1)
	return math.floor(raw / 5 + 0.5) * 5
end

-- Copies still missing until this weapon can reach five stars (0 = more copies are no use).
function Forge.copiesLeft(stars: number?, dupes: number): number
	local left = -dupes
	for s = clampStars(stars), cfg.MaxStars - 1 do
		left += (cfg.Duplicates :: { number })[s]
	end
	return math.max(0, left)
end

-- "ready", or why not: "max" | "copies" | "gold".
function Forge.check(stars: number, dupes: number, gold: number, rarity: string): string
	local need = Forge.duplicatesFor(stars)
	if not need then
		return "max"
	elseif dupes < need then
		return "copies"
	elseif gold < (Forge.goldFor(stars, rarity) or 0) then
		return "gold"
	end
	return "ready"
end

return table.freeze(Forge)
