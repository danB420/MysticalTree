--!strict
-- Quests (GDD §17): Main Story, biome quests and three daily quests. Content/Quests holds the quests, Logic/QuestLogic
-- the rules. Systems only fire Bus events; this module turns them into lifetime counters (progress.stats), quest
-- progress (progress.quests[id] = {s = "active"|"ready"|"done", p = {n, ...}}) and guidance steps (Systems/Tutorial).
-- Story steps start by themselves and are handed in to Elder Rowan; biome quests are offered once unlocked and can be
-- accepted and claimed from the journal; daily quests are drawn per UTC day. A claim marks the quest done before the
-- reward is given, and story and biome rewards also carry a once-ever key: nothing pays twice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EventsConfig = require(Shared.Config.Events)
local PlayerConfig = require(Shared.Config.Player)
local Dialogue = require(Shared.Content.Dialogue)
local QuestDefs = require(Shared.Content.Quests)
local SpeciesDefs = require(Shared.Content.Species)
local QuestLogic = require(Shared.Logic.QuestLogic)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)
local Rewards = require(script.Parent.Rewards)
local Stations = require(script.Parent.Stations)
local Sync = require(script.Parent.Sync)
local Tutorial = require(script.Parent.Tutorial)

local TICK = 1

local Quests = {}

local told: { [Player]: { [string]: boolean } } = {} -- biome quests already announced as available this session

local function viewOf(data: any): QuestLogic.View
	local best = 0
	for _, c in data.creatures do
		best = math.max(best, c.l or 1)
	end
	return {
		level = data.player.level,
		team = #data.team.activeIds,
		creatureLevel = best,
		station = #data.plot.stationedIds,
		discovered = data.progress.discovered,
	}
end

local function announce(player: Player, id: string, state: string)
	Net.fireClient("GameEvent", player, { t = "quest", id = id, state = state })
end

-- Marks finished quests ready. Returns true when something changed.
local function settle(player: Player, data: any): boolean
	local records = data.progress.quests
	local view = viewOf(data)
	local changed = false
	for id, rec in records do
		local def = QuestDefs.ById[id]
		if def and rec.s == "active" then
			if QuestLogic.refresh(def, rec, view) then
				changed = true
			end
			if QuestLogic.isComplete(def, rec.p) then
				rec.s = "ready"
				changed = true
				announce(player, id, "ready")
			end
		end
	end
	return changed
end

local function begin(player: Player, data: any, def: QuestDefs.QuestDef)
	data.progress.quests[def.id] = QuestLogic.fresh(def, data.progress.stats)
	announce(player, def.id, "active")
end

-- The next story step starts by itself.
local function continueStory(player: Player, data: any): boolean
	local records = data.progress.quests
	for _, def in QuestDefs.Main do
		if records[def.id] == nil then
			if QuestLogic.isUnlocked(def, records, data.player.level) then
				begin(player, data, def)
				return true
			end
			return false
		end
	end
	return false
end

local function offered(data: any): { string }
	local out = {}
	for _, def in QuestDefs.Biome do
		if
			data.progress.quests[def.id] == nil
			and QuestLogic.isUnlocked(def, data.progress.quests, data.player.level)
		then
			table.insert(out, def.id)
		end
	end
	return out
end

-- Tells the player once per session when Elder Rowan has a new request.
local function announceOffers(player: Player, data: any): boolean
	local seen = told[player]
	if not seen then
		return false
	end
	local new = false
	for _, id in offered(data) do
		if not seen[id] then
			seen[id] = true
			new = true
			announce(player, id, "offered")
		end
	end
	return new
end

local function rollDaily(data: any): boolean
	local progress = data.progress
	local day = QuestLogic.dayOf(os.time())
	if day <= progress.daily.day and #progress.daily.ids > 0 then
		return false
	end
	for _, def in QuestDefs.Daily do
		progress.quests[def.id] = nil
	end
	local ids = QuestLogic.drawDaily(
		QuestDefs.Daily,
		day,
		EventsConfig.DailyCount,
		progress.quests,
		data.player.level
	)
	progress.daily = { day = day, ids = ids }
	for _, id in ids do
		progress.quests[id] = QuestLogic.fresh(QuestDefs.ById[id], progress.stats)
	end
	return true
end

-- A deed: raises the lifetime counters and every quest that asks for it.
function Quests.note(player: Player, kind: string, target: string?, amount: number?)
	local data = PlayerData.get(player)
	local n = amount or 1
	if not data or n <= 0 or n ~= n then
		return
	end
	local counters = data.progress.stats
	counters[kind] = (counters[kind] or 0) + n
	if target then
		local key = QuestLogic.counterKey(kind, target)
		counters[key] = (counters[key] or 0) + n
	end
	local changed = false
	for id, rec in data.progress.quests do
		local def = QuestDefs.ById[id]
		if def and QuestLogic.advance(def, rec, kind, target, n) then
			changed = true
		end
	end
	changed = settle(player, data) or changed
	changed = Tutorial.update(player, data) or changed
	if changed then
		Sync.push(player)
	end
end

-- Player requests --------------------------------------------------------------------------------------------

local function accept(player: Player, data: any, id: string)
	local def = QuestDefs.ById[id]
	if
		not def
		or def.category ~= "biome"
		or data.progress.quests[id] ~= nil
		or not QuestLogic.isUnlocked(def, data.progress.quests, data.player.level)
	then
		return
	end
	begin(player, data, def)
	settle(player, data)
end

local function claim(player: Player, data: any, id: string)
	local def = QuestDefs.ById[id]
	local rec = data.progress.quests[id]
	if not def or not rec or rec.s ~= "ready" then
		return
	end
	if def.turnIn and not Stations.near(player, def.turnIn) then
		return
	end
	-- one step: done first, then the reward
	rec.s = "done"
	if data.progress.tracked == id then
		data.progress.tracked = ""
	end
	local once = if def.category == "daily" then nil else `quest_{id}`
	Rewards.give(player, def.rewards :: any, "quest", once)
	announce(player, id, "done")
	continueStory(player, data)
	settle(player, data)
	announceOffers(player, data)
end

local function track(data: any, id: string)
	local rec = data.progress.quests[id]
	data.progress.tracked = if QuestDefs.ById[id] and rec and rec.s ~= "done" then id else ""
end

local function onAction(player: Player, action: string, arg: any)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if action == "skipTutorial" then
		Tutorial.skip(player, data)
	elseif action == "respec" then
		Progression.respec(player)
	elseif action == "rebirth" then
		Progression.rebirth(player)
	elseif type(arg) ~= "string" then
		return
	elseif action == "talk" then
		if arg == "guide" and Stations.near(player, "guide") then
			Bus.fire("talked", player, "guide")
		end
	elseif action == "accept" then
		accept(player, data, arg)
	elseif action == "claim" then
		claim(player, data, arg)
	elseif action == "track" then
		track(data, arg)
	end
	Sync.push(player)
end

-- Snapshot ---------------------------------------------------------------------------------------------------

local function snapshot(player: Player): any
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local active, ready, done = {}, {}, {}
	for id, rec in data.progress.quests do
		if QuestDefs.ById[id] then
			if rec.s == "done" then
				table.insert(done, id)
			else
				table.insert(if rec.s == "ready" then ready else active, { id = id, p = rec.p })
			end
		end
	end
	return {
		active = active,
		ready = ready,
		done = done,
		offered = offered(data),
		tracked = QuestLogic.pickTracked(data.progress.quests, data.progress.tracked) or "",
		chosen = data.progress.tracked,
		daily = data.progress.daily.ids,
		dailyEnds = os.time() + QuestLogic.secondsLeftInDay(os.time()),
		tutorial = Tutorial.view(player, data),
	}
end

-- Gifts and notes for levels reached --------------------------------------------------------------------------

local function giveMilestones(player: Player, data: any)
	for level, reward in PlayerConfig.Milestones do
		if data.player.level >= level then
			Rewards.give(player, reward, "milestone", `milestone_{level}`)
		end
	end
end

local function onLevelUp(player: Player, level: number, from: number?)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	giveMilestones(player, data)
	for l = (from or level - 1) + 1, level do
		local note = Dialogue.LevelNotes[l]
		if note then
			Net.fireClient("GameEvent", player, { t = "toast", text = note })
		end
	end
	settle(player, data)
	announceOffers(player, data)
	Sync.push(player)
end

-- Test tools ---------------------------------------------------------------------------------------------------

local function devTools()
	Progression.addDevCommand("quest", function(player, data) -- finishes the tracked quest's objectives
		local id = QuestLogic.pickTracked(data.progress.quests, data.progress.tracked)
		local def = id and QuestDefs.ById[id]
		if id and def then
			local rec = data.progress.quests[id]
			for i, o in def.objectives do
				rec.p[i] = o.count
			end
			settle(player, data)
		end
	end)
	Progression.addDevCommand("food", function(player, _data, n)
		Rewards.give(player, { food = { GoldenApple = math.clamp(math.floor(n or 10), 1, 9999) } }, "test")
	end)
	Progression.addDevCommand("chest", function(player, _data, n)
		Rewards.give(player, { chests = { chest_standard = math.clamp(math.floor(n or 1), 1, 50) } }, "test")
	end)
	Progression.addDevCommand("seed", function(player)
		local ids = {}
		for id, def in SpeciesDefs :: any do
			if def.biome == "EnchantedForest" and not id:find("^boss_") then
				table.insert(ids, id)
			end
		end
		Rewards.give(player, { seeds = { ids[math.random(1, #ids)] } }, "test")
	end)
end

-- Lifecycle --------------------------------------------------------------------------------------------------

function Quests.init()
	Net.on("QuestAction", function(action, arg)
		return type(action) == "string"
			and #action <= 16
			and (arg == nil or (type(arg) == "string" and #arg <= 40))
	end, onAction)
	Sync.register("quests", snapshot)

	Bus.on("kill", function(player, speciesId)
		local data = PlayerData.get(player)
		Quests.note(player, "kill", speciesId)
		if data and #data.team.activeIds > 0 then
			Quests.note(player, "killTogether")
		end
	end)
	Bus.on("seedClaimed", function(player, speciesId)
		Quests.note(player, "claim", speciesId)
	end)
	Bus.on("seedBanked", function(player, count)
		Quests.note(player, "bank", nil, count)
	end)
	Bus.on("seedAttached", function(player, speciesId)
		Quests.note(player, "attach", speciesId)
	end)
	Bus.on("hatched", function(player, speciesId)
		Quests.note(player, "hatch", speciesId)
	end)
	Bus.on("teamChanged", function(player, count)
		if (tonumber(count) or 0) > 0 then
			Quests.note(player, "team")
		end
	end)
	Bus.on("fed", function(player, speciesId, amount)
		Quests.note(player, "feed", speciesId, amount)
	end)
	Bus.on("gathered", function(player, foodId, amount)
		Quests.note(player, "gather", foodId, amount)
	end)
	Bus.on("chestOpened", function(player, chestId)
		Quests.note(player, "chest", chestId)
	end)
	Bus.on("weaponUpgraded", function(player, weaponId)
		Quests.note(player, "forge", weaponId)
	end)
	Bus.on("incomeCollected", function(player, gold)
		Quests.note(player, "income", nil, gold)
	end)
	Bus.on("discovered", function(player, placeId)
		Quests.note(player, "discover", placeId)
	end)
	Bus.on("talked", function(player, npcId)
		Quests.note(player, "talk", npcId)
	end)
	Bus.on("bossDefeated", function(player, bossId)
		Quests.note(player, "boss", bossId)
	end)
	Bus.on("ritual", function(player)
		Quests.note(player, "ritual")
	end)
	Bus.on("levelUp", onLevelUp)
	Bus.on("classChosen", function(player)
		local data = PlayerData.get(player)
		if data and Tutorial.update(player, data) then
			Sync.push(player)
		end
	end)
	devTools()
end

local function onLoaded(player: Player, data: any)
	-- quests that no longer exist leave the save
	for id in data.progress.quests do
		if not QuestDefs.ById[id] then
			data.progress.quests[id] = nil
		end
	end
	continueStory(player, data)
	rollDaily(data)
	settle(player, data)
	local seen = {}
	for _, id in offered(data) do
		seen[id] = true
	end
	told[player] = seen
	Tutorial.update(player, data)
	Sync.push(player)
end

function Quests.start()
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do -- anyone whose profile was quicker than this thread
		local data = PlayerData.get(player)
		if data and not told[player] then
			onLoaded(player, data)
		end
	end
	local function forget(player: Player)
		told[player] = nil
		Tutorial.forget(player)
	end
	Players.PlayerRemoving:Connect(forget)
	PlayerData.Reset:Connect(forget)
	local function hookDeath(player: Player)
		local function hook(char: Model)
			local hum = char:WaitForChild("Humanoid", 20)
			if hum and hum:IsA("Humanoid") then
				hum.Died:Once(function()
					local data = PlayerData.get(player)
					if data and Tutorial.onDeath(player, data) then
						Sync.push(player)
					end
				end)
			end
		end
		player.CharacterAdded:Connect(hook)
		if player.Character then
			task.spawn(hook, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hookDeath)
	for _, player in Players:GetPlayers() do
		hookDeath(player)
	end
	-- state that no event announces (team, companion levels), the day change and the guidance timers
	while true do
		task.wait(TICK)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data and told[player] then
				local counters = data.progress.stats
				if #data.team.activeIds > 0 and (counters.team or 0) == 0 then
					counters.team = 1
				end
				local changed = rollDaily(data)
				changed = settle(player, data) or changed
				changed = Tutorial.update(player, data) or changed
				if changed then
					Sync.push(player)
				end
			end
		end
	end
end

return Quests
