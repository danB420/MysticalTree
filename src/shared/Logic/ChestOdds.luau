--!strict
-- What a chest can hold for a class, and the roll itself. The server rolls from the same list the shop shows, so
-- the shown odds are the real odds. A rarity's share is split evenly between that class's weapons of the rarity;
-- if a class had no weapon of a rarity, the rest is scaled up to 100 again (both sides see the same).

local Content = script.Parent.Parent.Content
local Chests = require(Content.Chests)
local WeaponDefs = require(Content.Weapons)
local Rarity = require(script.Parent.Parent.Config.Rarity)

export type Entry = { weaponId: string, rarity: string, percent: number }

local ChestOdds = {}

-- Rarest last, then by id. Empty when the chest or class is unknown.
function ChestOdds.entries(chestId: string, class: string): { Entry }
	local chest = Chests[chestId]
	local out: { Entry } = {}
	if not chest then
		return out
	end
	local total = 0
	for _, tier in Rarity.Tiers do
		local share = chest.odds[tier] or 0
		if share > 0 then
			local ids: { string } = {}
			for id, w in WeaponDefs :: any do
				if w.class == class and w.rarity == tier then
					table.insert(ids, id)
				end
			end
			table.sort(ids)
			for _, id in ids do
				table.insert(out, { weaponId = id, rarity = tier, percent = share / #ids })
				total += share / #ids
			end
		end
	end
	if total > 0 then
		for _, e in out do
			e.percent = e.percent * 100 / total
		end
	end
	return out
end

-- pick is a number in [0, 1). nil only when the chest can hold nothing for this class.
function ChestOdds.roll(chestId: string, class: string, pick: number): Entry?
	local list = ChestOdds.entries(chestId, class)
	local running = 0
	for _, e in list do
		running += e.percent
		if pick * 100 < running then
			return e
		end
	end
	return list[#list]
end

-- 46 -> "46%", 0.05 -> "0.05%"
function ChestOdds.format(percent: number): string
	local s = string.format("%.2f", percent)
	s = s:gsub("0+$", ""):gsub("%.$", "")
	return `{s}%`
end

return table.freeze(ChestOdds)
