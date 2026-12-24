--!strict
-- First-hour guidance (GDD §17, D025): twelve small steps from meeting Elder Rowan to opening the first weapon chest,
-- plus one-time hints that appear when they first matter (the Forge). It only watches the lifetime counters that
-- Systems/Quests keeps: nothing is ever locked behind a step, steps done early are passed over, and skipping gives
-- the same gifts. State: data.progress.tutorial = {step, done, base, hints}.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlayerConfig = require(Shared.Config.Player)
local EventsConfig = require(Shared.Config.Events)
local Dialogue = require(Shared.Content.Dialogue)
local Shop = require(Shared.Content.Shop)
local Rewards = require(script.Parent.Rewards)

local STEPS = Dialogue.Tutorial
local CONFIG = PlayerConfig.Onboarding
-- steps in which the only seed may be lost, sending the player back to the fight
local SEED_STEPS = { seed = true, bank = true, attach = true }

local Tutorial = {}

local stepSince: { [Player]: number } = {}
local hintShown: { [Player]: { id: string, since: number } } = {}

local function indexOf(id: string): number
	for i, s in STEPS do
		if s.id == id then
			return i
		end
	end
	return 1
end

local function stateOf(data: any): any
	local t = data.progress.tutorial
	if t.step == nil then
		t.step = 1
		t.base = {}
		t.hints = {}
		-- someone who played before the guidance existed keeps their freedom (and still gets the gifts)
		if next(data.creatures) ~= nil and data.player.level >= CONFIG.SkipAtLevel then
			t.step = #STEPS + 1
		end
	end
	t.base = t.base or {}
	t.hints = t.hints or {}
	return t
end

local function satisfied(
	step: Dialogue.Step,
	counters: { [string]: number },
	base: { [string]: number }
): boolean
	for _, key in step.done do
		if (counters[key] or 0) > (base[key] or 0) then
			return true
		end
	end
	return false
end

local function pouch(player: Player)
	local chest = Shop.chest_standard
	local gold = math.max(CONFIG.PouchGold, if chest then chest.price else 0)
	Rewards.give(player, { gold = gold }, "pouch", "tutorial_pouch")
end

local function finish(player: Player, t: any)
	t.done = true
	pouch(player)
	Rewards.give(player, CONFIG.Finish :: any, "tutorial", "tutorial_done")
end

-- No seed left anywhere: fight again. Counters so far no longer count for the fight and the pickup.
local function backToFight(player: Player, data: any, t: any)
	local counters = data.progress.stats
	t.base.kill = counters.kill or 0
	t.base.claim = counters.claim or 0
	t.step = indexOf("fight")
	stepSince[player] = os.clock()
end

local function hasStoredSeed(data: any): boolean
	return next(data.seeds.banked) ~= nil or next(data.hatchery.slots) ~= nil
end

local function forgeUseful(data: any): boolean
	for _, rec in data.weapons do
		if (rec.stars or 1) == 1 and (rec.dupes or 0) >= 1 then
			return true
		end
	end
	return false
end

local function updateHint(player: Player, data: any, t: any): boolean
	local shown = hintShown[player]
	if shown then
		local def = Dialogue.Hints[shown.id]
		if
			not def
			or satisfied(def, data.progress.stats, t.base)
			or os.clock() - shown.since > EventsConfig.HintSeconds
		then
			hintShown[player] = nil
			return true
		end
		return false
	end
	if not t.hints.forge and forgeUseful(data) then
		t.hints.forge = true
		if (data.progress.stats.forge or 0) == 0 then
			hintShown[player] = { id = "forge", since = os.clock() }
			return true
		end
	end
	return false
end

-- Moves the guidance along. Returns true when the client should hear about it.
function Tutorial.update(player: Player, data: any): boolean
	if data.player.class == nil then
		return false -- the class choice comes first
	end
	local t = stateOf(data)
	if t.done then
		return updateHint(player, data, t)
	end
	local before = t.step
	while t.step <= #STEPS and satisfied(STEPS[t.step], data.progress.stats, t.base) do
		t.step += 1
	end
	if t.step > #STEPS then
		finish(player, t)
		return true
	end
	if t.step ~= before or not stepSince[player] then
		stepSince[player] = os.clock()
	end
	local step = STEPS[t.step]
	if step.id == "chest" then
		pouch(player)
	elseif
		step.id == "seed"
		and os.clock() - (stepSince[player] or 0) > CONFIG.SeedWaitSeconds
		and not hasStoredSeed(data)
	then
		backToFight(player, data, t) -- it faded before they picked it up
	end
	return t.step ~= before
end

-- Falling loses carried seeds.
function Tutorial.onDeath(player: Player, data: any): boolean
	local t = stateOf(data)
	local step = if t.done then nil else STEPS[t.step]
	if step and SEED_STEPS[step.id] and not hasStoredSeed(data) then
		backToFight(player, data, t)
		return true
	end
	return false
end

-- Ends the guidance (or the hint on screen). Gifts are given all the same.
function Tutorial.skip(player: Player, data: any)
	local t = stateOf(data)
	if hintShown[player] then
		hintShown[player] = nil
	elseif not t.done then
		finish(player, t)
	end
end

-- What the client shows: { id, hint } or false.
function Tutorial.view(player: Player, data: any): any
	if data.player.class == nil then
		return false
	end
	local t = stateOf(data)
	if not t.done then
		local step = STEPS[t.step]
		return if step then { id = step.id, index = t.step, count = #STEPS, hint = false } else false
	end
	local shown = hintShown[player]
	return if shown then { id = shown.id, index = 0, count = 0, hint = true } else false
end

function Tutorial.forget(player: Player)
	stepSince[player] = nil
	hintShown[player] = nil
end

return Tutorial
