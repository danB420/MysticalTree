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
}

return table.freeze(RemoteNames)
