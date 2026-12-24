--!strict
-- How big a Soul Seed hangs on its strand: it starts at Config PodHeight.new and is at PodHeight.ripe when it can hatch.
-- slot = the snapshot's hatchery slot (Systems/Seeds): grown 0..1 at the snapshot, left = real seconds still to go then
-- (the x5 event is already in both), done.

local SeedConfig = require(script.Parent.Parent.Config.SoulSeeds)

local SeedGrowth = {}

-- 0..1, elapsed = seconds since the snapshot
function SeedGrowth.share(slot: { [string]: any }, elapsed: number): number
	if slot.done then
		return 1
	end
	local grown = math.clamp(tonumber(slot.grown) or 0, 0, 1)
	local left = tonumber(slot.left) or 0
	if left <= 0 then
		return 1
	end
	return grown + (1 - grown) * math.clamp(elapsed / left, 0, 1)
end

function SeedGrowth.height(share: number): number
	local h = SeedConfig.PodHeight
	return h.new + (h.ripe - h.new) * math.clamp(share, 0, 1)
end

return table.freeze(SeedGrowth)
