--!strict
-- The Heart of the Home Tree (Config/Heart): one touch per player and UTC day gives a random blessing. The day is saved
-- before anything is handed out, so a repeated request never gives a second one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Heart)
local Odds = require(Shared.Logic.Odds)
local Net = require(Shared.Net.Net)
local Blessings = require(script.Parent.Blessings)
local Character = require(script.Parent.Character)
local Gathering = require(script.Parent.Gathering)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

local DAY = 86400

local Heart = {}

local rng = Random.new()
local weights: Odds.Weights = {}
for id, b in Config.Blessings do
	weights[id] = b.weight
end

local function today(): number
	return math.floor(os.time() / DAY)
end

local function near(player: Player): boolean
	local _, _, root = Character.getAlive(player)
	if not root then
		return false
	end
	local d = root.Position - Config.At
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Config.Reach + Config.ReachSlack
		and math.abs(d.Y) <= Config.Height
end

local function touch(player: Player)
	local data = PlayerData.get(player)
	if not data or not data.player.class or data.heart.day == today() or not near(player) then
		return
	end
	local kind = Odds.roll(weights, Config.Order, rng)
	data.heart.day = today()
	data.heart.kind = kind
	data.heart.untilAt = os.time() + Config.Seconds
	Net.fireAll("GameEvent", { t = "heartpulse" }) -- everyone sees the light run through the tree
	Net.fireClient("GameEvent", player, { t = "blessing", kind = kind })
	Sync.push(player)
end

function Heart.init()
	Gathering.addAction("touchHeart", touch)
	Sync.register("heart", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local kind, left = Blessings.of(player)
		return {
			ready = data.heart.day ~= today(),
			wakes = DAY - os.time() % DAY, -- seconds until it can be touched again
			kind = kind,
			left = left,
		}
	end)
end

return Heart
