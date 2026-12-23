--!strict
-- Gold from kills, the Mossy Market and weapon chests (GDD 11/15). Everything costs Gold only. Every purchase and
-- every opened chest is one synchronous step on the profile: it happens once, completely, or not at all.
-- Chests are rolled here from Logic/ChestOdds, the same list the shop shows.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local RarityConfig = require(Shared.Config.Rarity)
local Chests = require(Shared.Content.Chests)
local Shop = require(Shared.Content.Shop)
local WeaponDefs = require(Shared.Content.Weapons)
local ChestOdds = require(Shared.Logic.ChestOdds)
local ForgeLogic = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local Stations = require(script.Parent.Stations)
local Sync = require(script.Parent.Sync)
local Travel = require(script.Parent.Travel)
local Wallet = require(script.Parent.Wallet)
local Weapons = require(script.Parent.Weapons)

local MAX_QUANTITY = 10
local POLICY_TRIES = 4
local ANNOUNCE_DELAY = 4 -- the server hears about a Mythic after its owner has seen the reveal

local Economy = {}

local rng = Random.new()

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

-- Kill gold --------------------------------------------------------------------------------------------------

local function killGold(maxHp: number, level: number): number
	local k = EconomyConfig.KillGold
	local raw = maxHp * k.PerHp * (1 + k.PerLevel * (math.max(1, level) - 1))
	return math.clamp(math.floor(raw + 0.5), k.Min, k.Max)
end

local function onDefeated(agent: any, killer: Player?)
	local speciesId: string = agent.species.id
	if speciesId:sub(1, 5) == "boss_" then
		return -- bosses pay through their own rewards
	end
	local maxHp = tonumber(agent.maxHp) or agent.species.hp
	-- the unscaled HP and the level: a tougher creature is worth more once, not twice
	local gold = killGold(agent.species.hp, tonumber(agent.level) or 1)
	if killer and killer.Parent == Players then
		Rewards.give(killer, { gold = gold }, "kill")
	end
	local share = math.max(1, math.floor(gold * EconomyConfig.KillGold.HelperShare + 0.5))
	for player: Player, dealt: number in agent.contributors or agent.threat or {} do
		if
			player ~= killer
			and player.Parent == Players
			and dealt >= maxHp * EconomyConfig.KillGold.HelperMinDamage
		then
			Rewards.give(player, { gold = share }, "kill")
		end
	end
end

-- Random items policy ------------------------------------------------------------------------------------------
-- Some regions don't allow buying random items with an in-game currency. Asked once per player; until (and
-- unless) Roblox says it's fine, random goods are not for sale. Earned chests can always be opened.

local randomAllowed: { [Player]: boolean } = {}

local function askPolicy(player: Player)
	for try = 1, POLICY_TRIES do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent ~= Players then
			return
		end
		if ok and type(info) == "table" then
			randomAllowed[player] = (info :: any).ArePaidRandomItemsRestricted == false
			Sync.push(player)
			return
		end
		task.wait(2 ^ try)
	end
	randomAllowed[player] = RunService:IsStudio() -- local test sessions may have no policy to ask
	Sync.push(player)
end

-- Chests -------------------------------------------------------------------------------------------------------

-- The weapon a chest gives this class. The odds are Logic/ChestOdds; nil only for an unknown chest or class.
function Economy.rollChest(chestId: string, class: string): string?
	local entry = ChestOdds.roll(chestId, class, rng:NextNumber())
	return entry and entry.weaponId
end

-- Opens one chest from the bag: the player's own click, or a chest that opens where it is found (Systems/Cave).
function Economy.openChest(player: Player, chestId: string)
	local data = PlayerData.get(player)
	local chest = Chests[chestId]
	if not data or not chest then
		return
	end
	local bag = data.inventory.chests
	local have = bag[chestId] or 0
	if have < 1 then
		return
	end
	local class = data.player.class
	if not class then
		toast(player, "Choose your class first.")
		return
	end
	local weaponId = Economy.rollChest(chestId, class)
	local def = weaponId and WeaponDefs[weaponId]
	if not weaponId or not def then
		return
	end
	-- one step: the chest is gone and the weapon is there
	bag[chestId] = if have > 1 then have - 1 else nil
	local isNew, spare = Weapons.grant(player, weaponId)
	local rec = data.weapons[weaponId]
	Net.fireClient("GameEvent", player, {
		t = "chest",
		chestId = chestId,
		weaponId = weaponId,
		rarity = def.rarity,
		isNew = isNew,
		stars = rec.stars,
		dupes = rec.dupes,
		gold = spare, -- more than 0: no star needs this copy, it became gold
	})
	Bus.fire("chestOpened", player, chestId, weaponId)
	Sync.push(player)
	local rank = table.find(RarityConfig.Tiers :: any, def.rarity) or 1
	local from = table.find(RarityConfig.Tiers :: any, RarityConfig.ServerAnnounceFrom) or 99
	if rank >= from then
		local name = player.DisplayName
		task.delay(ANNOUNCE_DELAY, function()
			Net.fireAll("GameEvent", {
				t = "announce",
				title = def.displayName,
				text = `{name} found a {def.rarity} weapon in a {chest.name}.`,
				kind = "mythic",
				seconds = 6,
			})
		end)
	end
end

-- Mossy Market -------------------------------------------------------------------------------------------------

-- The class's weapons of a rarity that are sold directly.
local function weaponFor(class: string?, rarity: string?): string?
	local best: string? = nil
	for id, w in WeaponDefs :: any do
		if w.class == class and w.rarity == rarity and (best == nil or id < best) then
			best = id
		end
	end
	return best
end

local function buy(player: Player, itemId: string, quantity: number)
	local data = PlayerData.get(player)
	local item = Shop[itemId]
	if not data or not item or not Stations.near(player, "shop") then
		return
	end
	if item.random and randomAllowed[player] ~= true then
		return -- not shown to this player either
	end
	local qty = if item.kind == "weapon" then 1 else math.clamp(math.floor(quantity), 1, MAX_QUANTITY)
	local reward: Rewards.Reward = {}
	if item.kind == "food" and item.food then
		reward.food = { [item.food] = (item.amount or 1) * qty }
	elseif item.kind == "bag" and item.food and item.range then
		local n = 0
		for _ = 1, qty do
			n += rng:NextInteger(item.range[1], item.range[2])
		end
		reward.food = { [item.food] = n }
	elseif item.kind == "chest" and item.chest then
		if not data.player.class then
			toast(player, "Choose your class first.")
			return
		end
		reward.chests = { [item.chest] = qty }
	elseif item.kind == "weapon" then
		local weaponId = weaponFor(data.player.class, item.rarity)
		if not weaponId then
			return
		end
		local rec = data.weapons[weaponId]
		if rec and ForgeLogic.copiesLeft(rec.stars, rec.dupes) == 0 then
			toast(player, "You have every copy of that weapon you can use.")
			return
		end
		reward.weapon = weaponId
	else
		return
	end
	if not Wallet.spend(player, "gold", item.price * qty) then
		toast(player, "Not enough gold.")
		return
	end
	Rewards.give(player, reward, "shop")
end

-- Lifecycle ----------------------------------------------------------------------------------------------------

local function onAction(player: Player, action: string, id: string, quantity: number?)
	if action == "buy" then
		buy(player, id, quantity or 1)
	elseif action == "openChest" then
		Economy.openChest(player, id)
	elseif action == "travel" then
		Travel.request(player, id)
	end
end

function Economy.init()
	Net.on("EconomyAction", function(action, id, quantity)
		return type(action) == "string"
			and #action <= 16
			and type(id) == "string"
			and #id <= 48
			and (
				quantity == nil
				or (type(quantity) == "number" and quantity == quantity and math.abs(quantity) < 1e6)
			)
	end, onAction)
	Sync.register("bag", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		return {
			food = table.clone(data.inventory.food),
			chests = table.clone(data.inventory.chests),
			randomGoods = randomAllowed[player] == true, -- may this player buy random items?
		}
	end)
	Sync.register("weapons", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local out = {}
		for id, rec in data.weapons do
			out[id] = { stars = rec.stars, dupes = rec.dupes }
		end
		return out
	end)
	Creatures.Defeated:Connect(onDefeated)
	PlayerData.Loaded:Connect(function(player)
		task.spawn(askPolicy, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		randomAllowed[player] = nil
	end)
end

return Economy
