--!strict
-- Looking after owned creatures: feeding, naming, favourites and release (GDD §7). XP comes only from the food of
-- the creature's own biome, up to level 50. Releasing is the only way a creature is ever lost, so favourites,
-- team members and creatures working on the plot can't be released.
-- Every change is one synchronous step on the profile; only the name filter yields, and re-checks afterwards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.Creature)
local CompanionDefs = require(Shared.Content.Companions)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureStats = require(Shared.Logic.CreatureStats)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

local GOOD = Color3.fromRGB(150, 206, 120)
local BAD = Color3.fromRGB(226, 140, 120)
local MAX_FEED = 100000

local CreatureCare = {}
local renamedAt: { [Player]: number } = {}

local function toast(player: Player, text: string, color: Color3?)
	Net.fireClient("GameEvent", player, { t = "toast", text = text, color = color or BAD })
end

-- What the owner calls it: its given name, or its species.
local function nameOf(rec: any): string
	local species = (SpeciesDefs :: any)[rec.s]
	return rec.n or (species and species.displayName) or "Your creature"
end

function CreatureCare.isStationed(data: any, id: string): boolean
	for _, stationed in data.plot.stationedIds do
		if stationed == id then
			return true
		end
	end
	return false
end

-- Feeds up to `count` of the creature's food (nil: as much as it can use). Never wastes food past the cap.
local function feed(player: Player, data: any, id: string, count: number?)
	local rec = data.creatures[id]
	if not rec then
		return
	end
	local foodId = CompanionDefs.get(rec.s).food
	local perUnit = CreatureStats.foodXp(rec.s, foodId)
	local usable = CreatureStats.foodToCap(rec.l, rec.x or 0, perUnit)
	if usable <= 0 then
		toast(player, `{nameOf(rec)} is already full grown.`)
		return
	end
	local have = math.max(0, math.floor(tonumber(data.inventory.food[foodId]) or 0))
	if have <= 0 then
		toast(player, "You have no Golden Apples. They grow in the Enchanted Forest.")
		return
	end
	local amount = math.min(have, usable, count or usable)
	if amount <= 0 then
		return
	end
	local before = rec.l
	data.inventory.food[foodId] = have - amount
	local level, xp, used = CreatureStats.addXp(rec.l, rec.x or 0, amount * perUnit)
	rec.l, rec.x = level, xp
	Net.fireClient("GameEvent", player, {
		t = "fed",
		id = id,
		level = level,
		gained = used,
		levels = level - before,
		amount = amount,
	})
	Bus.fire("fed", player, rec.s, amount)
	if level > before then
		Bus.fire("creatureLevel", player, rec.s, level)
	end
	Sync.push(player)
end

local function rename(player: Player, data: any, id: string, raw: string)
	local rec = data.creatures[id]
	if not rec then
		return
	end
	-- one line, no control characters, no doubled spaces
	local text = raw:gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if text == "" then
		rec.n = nil -- back to the species name
		Sync.push(player)
		return
	end
	local length = utf8.len(text)
	if not length or length > CreatureConfig.NameMaxLength then
		toast(player, `Names can be up to {CreatureConfig.NameMaxLength} letters long.`)
		return
	end
	local now = os.clock()
	local last = renamedAt[player]
	if last and now - last < CreatureConfig.RenameCooldownSeconds then
		local left = math.ceil(CreatureConfig.RenameCooldownSeconds - (now - last))
		toast(player, `You can choose another name in {left} seconds.`)
		return
	end
	renamedAt[player] = now -- set before the filter call yields, so requests can't pile up
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if player.Parent ~= Players then
		return
	end
	if not ok or type(filtered) ~= "string" then
		renamedAt[player] = nil
		toast(player, "The name couldn't be checked. Try again in a moment.")
		return
	end
	if filtered ~= text then
		toast(player, "That name isn't allowed. Try another one.")
		return
	end
	-- the filter yielded: the creature may have been released, or the session ended, in the meantime
	local current = PlayerData.get(player)
	local record = current and current.creatures[id]
	if not record then
		return
	end
	record.n = filtered
	toast(player, `Say hello to {filtered}.`, GOOD)
	Sync.push(player)
end

local function favorite(player: Player, data: any, id: string)
	local rec = data.creatures[id]
	if rec then
		rec.f = if rec.f then nil else true
		Sync.push(player)
	end
end

-- Lets a creature go for good. Returns true when it was released.
function CreatureCare.release(player: Player, id: string): boolean
	local data = PlayerData.get(player)
	local rec = data and data.creatures[id]
	if not data or not rec then
		return false
	end
	if rec.f then
		toast(player, `{nameOf(rec)} is a favourite. Remove the star first.`)
		return false
	elseif table.find(data.team.activeIds, id) then
		toast(player, `{nameOf(rec)} is on your team. Take it off the team first.`)
		return false
	elseif CreatureCare.isStationed(data, id) then
		toast(player, `{nameOf(rec)} is working on your plot. Call it back first.`)
		return false
	end
	data.creatures[id] = nil
	Sync.push(player)
	return true
end

local ACTIONS: { [string]: boolean } =
	{ feed = true, feedAll = true, rename = true, favorite = true, release = true }

function CreatureCare.init()
	Net.on("CreatureAction", function(action, id, arg)
		if type(action) ~= "string" or not ACTIONS[action] or type(id) ~= "string" or #id > 32 then
			return false
		end
		if action == "feed" then
			return type(arg) == "number" and arg == arg and arg >= 1 and arg <= MAX_FEED
		elseif action == "rename" then
			return type(arg) == "string" and #arg <= 200
		end
		return true
	end, function(player: Player, action: string, id: string, arg: any)
		local data = PlayerData.get(player)
		if not data then
			return
		end
		if action == "feed" then
			feed(player, data, id, math.floor(arg))
		elseif action == "feedAll" then
			feed(player, data, id, nil)
		elseif action == "rename" then
			rename(player, data, id, arg)
		elseif action == "favorite" then
			favorite(player, data, id)
		elseif action == "release" then
			CreatureCare.release(player, id)
		end
	end)
end

function CreatureCare.start()
	Players.PlayerRemoving:Connect(function(player)
		renamedAt[player] = nil
	end)
end

return CreatureCare
