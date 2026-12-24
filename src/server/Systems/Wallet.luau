--!strict
-- Gold and Rubies. The only module that changes data.currency. Every spend is one synchronous step, so a
-- purchase either fully happens or doesn't.

local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

export type Currency = "gold" | "rubies"

local Wallet = {}

local function whole(n: number): number
	if n ~= n or n == math.huge or n < 0 then
		return 0
	end
	return math.floor(n + 0.5)
end

function Wallet.get(player: Player, currency: Currency): number
	local data = PlayerData.get(player)
	return if data then data.currency[currency] or 0 else 0
end

-- Returns the amount really added.
function Wallet.add(player: Player, currency: Currency, amount: number): number
	local data = PlayerData.get(player)
	local n = whole(amount)
	if not data or n <= 0 then
		return 0
	end
	data.currency[currency] = (data.currency[currency] or 0) + n
	Sync.push(player)
	return n
end

-- True when the player could pay and has paid. Never goes below zero.
function Wallet.spend(player: Player, currency: Currency, amount: number): boolean
	local data = PlayerData.get(player)
	if not data or amount ~= amount or amount < 0 or amount == math.huge then
		return false
	end
	local n = whole(amount)
	local have = data.currency[currency] or 0
	if have < n then
		return false
	end
	data.currency[currency] = have - n
	Sync.push(player)
	return true
end

function Wallet.init()
	Sync.register("wallet", function(player)
		local data = PlayerData.get(player)
		return if data then { gold = data.currency.gold, rubies = data.currency.rubies } else nil
	end)
end

return Wallet
