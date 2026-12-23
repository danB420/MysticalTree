--!strict
-- The single list of remotes. Server creates them; clients only look them up.

export type RemoteName =
	"RequestAttack"
	| "CombatEvent"
	| "StateSnapshot"
	| "UseAbility"
	| "ChooseClass"
	| "Dash"
	| "AllocateStat"
	| "EquipWeapon"
	| "SeedEvent"
	| "ClaimSeed"
	| "HomeAction"
	| "DevCommand"
	| "SaveSettings"
	| "CreatureAction"
	| "EconomyAction"
	| "ForgeAction"
	| "PlotAction"
	| "QuestAction"
	| "PartyAction"
	| "BossAction"
	| "WorldAction"
	| "GameEvent"

local RemoteNames: { RemoteName } = {
	"RequestAttack",
	"CombatEvent",
	"StateSnapshot",
	"UseAbility",
	"ChooseClass",
	"Dash",
	"AllocateStat",
	"EquipWeapon",
	"SeedEvent",
	"ClaimSeed",
	"HomeAction",
	"DevCommand",
	"SaveSettings",
	"CreatureAction",
	"EconomyAction",
	"ForgeAction",
	"PlotAction",
	"QuestAction",
	"PartyAction",
	"BossAction",
	"WorldAction",
	"GameEvent",
}

return table.freeze(RemoteNames)
