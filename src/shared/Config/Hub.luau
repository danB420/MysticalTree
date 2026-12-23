--!strict
-- The Home Tree hub: one place for its layout, shared by the world builder (tools/worldgen/Hub), the server and
-- the UI. Angles in degrees, 0 = +X (the Enchanted Forest bridge); y is found by raycast.

local Hub = {}

Hub.SafeRadius = 262 -- the ring river (248-278) is the border of the safe zone
Hub.StationReach = 14
Hub.PlotCount = 6 -- APPROVED: one protected plot per player, six players
Hub.PlotRadius = 150 -- plot centres, distance from the Mother Tree
Hub.PlotSize = 44
Hub.StrandRadius = 92 -- the five Soul Strands hang from a great root in front of the trunk
Hub.TrunkRadius = 60

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end
Hub.polar = polar

export type StationDef = { label: string, prompt: string, at: Vector3 }

-- panel id -> where it stands. The world builder puts its models at the same spots.
Hub.Stations = table.freeze({
	vault = table.freeze({ label = "Seed Vault", prompt = "Open the Seed Vault", at = polar(118, 17) }),
	guide = table.freeze({ label = "Elder Rowan", prompt = "Speak with Elder Rowan", at = polar(168, 9) }),
	forge = table.freeze({ label = "Rootfire Forge", prompt = "Open the Forge", at = polar(205, -52) }),
	shop = table.freeze({ label = "Mossy Market", prompt = "Browse the market", at = polar(205, 52) }),
	travel = table.freeze({ label = "Wayfinder", prompt = "Travel", at = polar(226, -9) }),
}) :: { [string]: StationDef }

-- Plot i (1..6): centre and the direction it faces (away from the tree).
function Hub.plotCentre(i: number): Vector3
	return polar(Hub.PlotRadius, i * 60 + 30)
end
function Hub.plotFacing(i: number): Vector3
	return polar(1, i * 60 + 30)
end

return table.freeze(Hub)
