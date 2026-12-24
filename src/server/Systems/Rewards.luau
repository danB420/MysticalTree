--!strict
-- One way to hand out rewards (quests, bosses, chests, events, discoveries). Applies a reward table to the
-- profile and tells the client what arrived (GameEvent "reward"). onceKey makes a reward claimable only once ever.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local Blessings = require(script.Parent.Blessings)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)
local Sync = require(script.Parent.Sync)
local Wallet = require(script.Parent.Wallet)
local Weapons = require(script.Parent.Weapons)

export type Reward = {
	gold: number?,
	rubies: number?,
	xp: number?,
	food: { [string]: number }?, -- foodId -> amount
	chests: { [string]: number }?, -- chestId -> amount (unopened chests in the bag)
	weapon: string?, -- weaponId
	seeds: { string }?, -- speciesIds, banked directly (safe)
}

local Rewards = {}

-- Returns false when nothing was given (no profile, or onceKey already claimed).
function Rewards.give(player: Player, reward: Reward, reason: string, onceKey: string?): boolean
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	if onceKey then
		if data.progress.claimedOnce[onceKey] then
			return false
		end
		data.progress.claimedOnce[onceKey] = true
	end
	-- a blessing of the Heart raises what is paid, and the client is told the raised numbers
	local gold, xp = Blessings.multiplier(player, "gold"), Blessings.multiplier(player, "xp")
	if (reward.gold and gold > 1) or (reward.xp and xp > 1) then
		reward = table.clone(reward)
		reward.gold = if reward.gold then math.floor(reward.gold * gold + 0.5) else nil
		reward.xp = if reward.xp then math.floor(reward.xp * xp + 0.5) else nil
	end
	if reward.gold then
		Wallet.add(player, "gold", reward.gold)
	end
	if reward.rubies then
		Wallet.add(player, "rubies", reward.rubies)
	end
	for _, kind in { "food", "chests" } do
		local list = (reward :: any)[kind]
		if list then
			local bag = data.inventory[kind]
			for id, n in list do
				bag[id] = (bag[id] or 0) + n
			end
		end
	end
	if reward.weapon then
		Weapons.grant(player, reward.weapon)
	end
	if reward.seeds then
		for _, speciesId in reward.seeds do
			local id = HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 16)
			data.seeds.banked[id] =
				{ id = id, speciesId = speciesId, source = "reward", createdAt = os.time() }
		end
	end
	Net.fireClient("GameEvent", player, { t = "reward", reward = reward, reason = reason })
	if reward.xp then
		Progression.addXp(player, reward.xp)
	end
	Sync.push(player)
	return true
end

return Rewards
