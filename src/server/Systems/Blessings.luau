--!strict
-- What the Heart of the Home Tree gave a player (Config/Heart), saved as data.heart. Whoever pays out XP or gold, or rolls
-- a hatch, asks here; Systems/Heart hands them out. Knows only the save, so every system may use it.

local HeartConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Heart)
local PlayerData = require(script.Parent.PlayerData)

local Blessings = {}

-- The blessing that is still running, and the seconds it has left.
function Blessings.of(player: Player): (string?, number)
	local data = PlayerData.get(player)
	local heart = data and data.heart
	if not heart or not HeartConfig.Blessings[heart.kind] then
		return nil, 0
	end
	local left = math.min(heart.untilAt - os.time(), HeartConfig.Seconds)
	if left <= 0 then
		return nil, 0
	end
	return heart.kind, left
end

-- 1 = no blessing for this
function Blessings.multiplier(player: Player, what: "xp" | "gold" | "luck"): number
	local kind = Blessings.of(player)
	return if kind then (HeartConfig.Blessings[kind] :: any)[what] else 1
end

return Blessings
