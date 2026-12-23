--!strict
-- Parts of the game that are finished in code but switched off. Off means gone for the player: nothing runs, no quest,
-- place, menu or text leads there.

local Features = {
	-- dan 2026-12-23: "ditch the boss and hidden cave for now"
	Boss = false, -- Systems/Bosses, BossHud, BossFx, quest ms_guardian, the gate in the old grove
	Cave = false, -- Systems/Cave, CaveFx, quest bq_hollow, place ef_hidden_cave, the Sunken Chest
}

-- Modules (server systems and client controllers) that only run while their feature is on.
local OWNERS: { [string]: "Boss" | "Cave" } = {
	Bosses = "Boss",
	BossHud = "Boss",
	BossFx = "Boss",
	Cave = "Cave",
	CaveFx = "Cave",
}

function Features.runs(module: string): boolean
	local owner = OWNERS[module]
	return owner == nil or (Features :: any)[owner] == true
end

return table.freeze(Features)
