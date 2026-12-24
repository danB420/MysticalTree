--!strict
-- Gameplay event bus (server). Systems announce what happened; quests, tutorials and statistics listen.
-- Keeps systems from requiring each other. Event list and arguments: docs/CONTRACTS.md.

local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)

export type EventName =
	"kill" -- player, speciesId, isFinalBlow
	| "seedClaimed" -- player, speciesId
	| "seedBanked" -- player, count
	| "seedAttached" -- player, speciesId
	| "hatched" -- player, speciesId, tierName
	| "teamChanged" -- player, activeCount
	| "fed" -- player, speciesId, amount
	| "creatureLevel" -- player, speciesId, level
	| "levelUp" -- player, level
	| "gathered" -- player, foodId, amount
	| "chestOpened" -- player, chestId, weaponId
	| "weaponUpgraded" -- player, weaponId, stars
	| "weaponEquipped" -- player, weaponId
	| "weaponLent" -- player (test tools only: a weapon to try, ready at once)
	| "stationed" -- player, count
	| "incomeCollected" -- player, gold
	| "discovered" -- player, placeId
	| "talked" -- player, npcId
	| "bossDefeated" -- player, bossId
	| "ritual" -- player
	| "classChosen" -- player, className
	| "strike" -- player, position, radius (every weapon hit area; world hazards listen)

local Bus = {}
local signals: { [string]: any } = {}

local function signalOf(name: string): any
	local s = signals[name]
	if not s then
		s = Signal.new()
		signals[name] = s
	end
	return s
end

function Bus.fire(name: EventName, player: Player, ...: any)
	signalOf(name):Fire(player, ...)
end

function Bus.on(name: EventName, handler: (Player, ...any) -> ())
	signalOf(name):Connect(handler)
end

return Bus
