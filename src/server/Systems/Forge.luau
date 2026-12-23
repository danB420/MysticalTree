--!strict
-- The Rootfire Forge: turns duplicates of a weapon (and some gold) into its next star (GDD 11). Always the
-- player's own decision: copies wait on the weapon until they come here. Rules and costs: Logic/Forge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local WeaponDefs = require(Shared.Content.Weapons)
local ForgeLogic = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local PlayerData = require(script.Parent.PlayerData)
local Stations = require(script.Parent.Stations)
local Sync = require(script.Parent.Sync)
local Wallet = require(script.Parent.Wallet)

local Forge = {}

local function upgrade(player: Player, weaponId: string)
	local data = PlayerData.get(player)
	local def = WeaponDefs[weaponId]
	local rec = data and data.weapons[weaponId]
	if not rec or not def or not Stations.near(player, "forge") then
		return
	end
	local state = ForgeLogic.check(rec.stars, rec.dupes, Wallet.get(player, "gold"), def.rarity)
	if state ~= "ready" then
		if state == "gold" then
			Net.fireClient("GameEvent", player, { t = "toast", text = "Not enough gold for the forge." })
		end
		return
	end
	local copies = ForgeLogic.duplicatesFor(rec.stars) :: number
	local gold = ForgeLogic.goldFor(rec.stars, def.rarity) :: number
	if not Wallet.spend(player, "gold", gold) then
		return
	end
	rec.dupes -= copies
	rec.stars += 1
	Net.fireClient("GameEvent", player, { t = "forged", weaponId = weaponId, stars = rec.stars })
	Bus.fire("weaponUpgraded", player, weaponId, rec.stars)
	Sync.push(player)
end

function Forge.init()
	Net.on("ForgeAction", function(action, arg)
		return type(action) == "string" and #action <= 16 and type(arg) == "string" and #arg <= 48
	end, function(player, action, arg)
		if action == "upgrade" then
			upgrade(player, arg)
		end
	end)
end

return Forge
