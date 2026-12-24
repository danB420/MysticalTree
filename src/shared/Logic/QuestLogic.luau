--!strict
-- Quest rules without any services: progress, completion, unlocking, the daily draw and which quest the HUD follows.
-- Systems/Quests applies them on the server; the journal and HUD use the same functions to read a snapshot.

local Content = script.Parent.Parent.Content
local Chests = require(Content.Chests)
local Foods = require(Content.Foods)
local Quests = require(Content.Quests)
local Species = require(Content.Species)

export type Record = { s: string, p: { number } } -- s = "active" | "ready" | "done"
export type Records = { [string]: Record }
-- the parts of a player's current state that some objectives read
export type View = {
	level: number,
	team: number,
	creatureLevel: number,
	station: number,
	discovered: { [string]: any },
}
type QuestDef = Quests.QuestDef
type Objective = Quests.Objective

local QuestLogic = {}

local DAY = 86400
local FROM_STATE = { level = true, team = true, creatureLevel = true, station = true, discover = true }

-- Lifetime counter names: "kill" and "kill:ef_star_deer".
function QuestLogic.counterKey(kind: string, target: string?): string
	return if target then `{kind}:{target}` else kind
end

function QuestLogic.fresh(def: QuestDef, counters: { [string]: number }): Record
	local p = {}
	for i, o in def.objectives do
		p[i] = if o.lifetime
			then math.min(o.count, counters[QuestLogic.counterKey(o.kind, o.target)] or 0)
			else 0
	end
	return { s = "active", p = p }
end

-- Something happened (amount times). Returns true when any objective of the quest moved.
function QuestLogic.advance(
	def: QuestDef,
	rec: Record,
	kind: string,
	target: string?,
	amount: number
): boolean
	if rec.s ~= "active" or amount <= 0 then
		return false
	end
	local moved = false
	for i, o in def.objectives do
		local have = rec.p[i] or 0
		if
			o.kind == kind
			and not FROM_STATE[o.kind]
			and (o.target == nil or o.target == target)
			and have < o.count
		then
			rec.p[i] = math.min(o.count, have + amount)
			moved = true
		end
	end
	return moved
end

local function read(o: Objective, view: View): number
	if o.kind == "discover" then
		if o.target then
			return if view.discovered[o.target] then 1 else 0
		end
		local n = 0
		for _ in view.discovered do
			n += 1
		end
		return n
	end
	return (view :: any)[o.kind] or 0
end

-- Objectives that depend on the current state (level, team, places found). They never go backwards.
function QuestLogic.refresh(def: QuestDef, rec: Record, view: View): boolean
	if rec.s ~= "active" then
		return false
	end
	local moved = false
	for i, o in def.objectives do
		if FROM_STATE[o.kind] then
			local have = rec.p[i] or 0
			local now = math.min(o.count, read(o, view))
			if now > have then
				rec.p[i] = now
				moved = true
			end
		end
	end
	return moved
end

function QuestLogic.isComplete(def: QuestDef, p: { number }): boolean
	for i, o in def.objectives do
		if (p[i] or 0) < o.count then
			return false
		end
	end
	return true
end

-- The first objective still open (what the fireflies lead to), or nil.
function QuestLogic.openObjective(def: QuestDef, p: { number }): Objective?
	for i, o in def.objectives do
		if (p[i] or 0) < o.count then
			return o
		end
	end
	return nil
end

-- 0..1 over all objectives.
function QuestLogic.fraction(def: QuestDef, p: { number }): number
	local sum = 0
	for i, o in def.objectives do
		sum += math.min(1, (p[i] or 0) / o.count)
	end
	return sum / math.max(1, #def.objectives)
end

function QuestLogic.isUnlocked(def: QuestDef, records: Records, level: number): boolean
	if def.requires then
		local r = records[def.requires]
		if not r or r.s ~= "done" then
			return false
		end
	end
	return level >= (def.minLevel or 1)
end

-- Days ------------------------------------------------------------------------------------------------------

function QuestLogic.dayOf(unix: number): number
	return math.floor(unix / DAY)
end

function QuestLogic.secondsLeftInDay(unix: number): number
	return DAY - unix % DAY
end

-- Draws `count` different templates for a day. The same day gives the same order to everyone; templates the player
-- can't do yet are passed over.
function QuestLogic.drawDaily(
	list: { QuestDef },
	day: number,
	count: number,
	records: Records,
	level: number
): { string }
	local order = table.clone(list)
	-- a small fixed shuffle, so the server and a test agree (Park-Miller steps from the day number)
	local seed = (day * 48271 + 12345) % 2147483647
	for i = #order, 2, -1 do
		seed = (seed * 48271) % 2147483647
		local j = seed % i + 1
		order[i], order[j] = order[j], order[i]
	end
	local out = {}
	for _, def in order do
		if #out >= count then
			break
		end
		if QuestLogic.isUnlocked(def, records, level) then
			table.insert(out, def.id)
		end
	end
	return out
end

-- HUD choice ------------------------------------------------------------------------------------------------

-- The player's own choice while it is running; otherwise: a finished story step, the story, any finished quest,
-- the biome quest nearest to done, then the daily nearest to done.
function QuestLogic.pickTracked(records: Records, chosen: string?): string?
	local own = if chosen then records[chosen] else nil
	if chosen and own and own.s ~= "done" and Quests.ById[chosen] then
		return chosen
	end
	local best: string? = nil
	local bestScore = -math.huge
	for id, rec in records do
		local def = Quests.ById[id]
		if def and rec.s ~= "done" then
			local ready = rec.s == "ready"
			local score = if def.category == "main"
				then (if ready then 500 else 400)
				elseif ready then 300
				elseif def.category == "biome" then 200
				else 100
			score += QuestLogic.fraction(def, rec.p) * 50 - def.order * 0.1
			if score > bestScore then
				best, bestScore = id, score
			end
		end
	end
	return best
end

-- Rewards in words, for the journal and Elder Rowan: { "150 XP", "80 Gold", "3 Golden Apples" }.
function QuestLogic.rewardLines(rewards: { [string]: any }): { string }
	local out = {}
	local function name(list: any, id: string): string
		local def = list[id]
		return if def then def.name or def.displayName or id else id
	end
	local function add(n: number, one: string)
		table.insert(out, if n == 1 then `1 {one}` else `{n} {one}s`)
	end
	if rewards.xp then
		table.insert(out, `{rewards.xp} XP`)
	end
	if rewards.gold then
		table.insert(out, `{rewards.gold} Gold`)
	end
	if rewards.rubies then
		table.insert(out, if rewards.rubies == 1 then "1 Ruby" else `{rewards.rubies} Rubies`)
	end
	for id, n in rewards.food or {} do
		add(n, name(Foods, id))
	end
	for id, n in rewards.chests or {} do
		add(n, name(Chests, id))
	end
	for _, id in rewards.seeds or {} do
		table.insert(out, `{name(Species, id)} Soul Seed`)
	end
	return out
end

return table.freeze(QuestLogic)
