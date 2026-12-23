--!strict
-- The Home Tree hub: one place for its layout, shared by the world builder (tools/worldgen/Hub), the server and
-- the UI. Angles in degrees, 0 = +X (the Enchanted Forest bridge); y is found by raycast, except for the plots, which
-- the tree carries at their own heights (docs/HUB_DESIGN.md).

local Hub = {}

Hub.GroundY = 2 -- the tree stands this high; everything measured on it counts from here
Hub.SafeRadius = 262 -- the ring river (248-278) is the border of the safe zone
Hub.StationReach = 14
Hub.PlotCount = 6 -- APPROVED: one protected plot per player, six players
Hub.PlotSize = 34 -- the claim pad; the ground round it is walkable to PlotFlat
Hub.PlotFlat = 22 -- usable flat radius
Hub.PlotRoam = 17 -- how far stationed creatures stroll from the middle
Hub.PlotStep = 4 -- the ground of a plot lies this close to the height of its pad
Hub.StationHeight = 14 -- studs above or below a station that still count as standing at it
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

export type PlotDef = { deg: number, r: number, y: number }

-- Six places grown by the tree itself (y in the world, GroundY included), joined by one winding root path (1 to 5 upwards, 5 to 6 and back down).
Hub.Plots = table.freeze({
	table.freeze({ deg = 42, r = 122, y = 11 }), -- broad root terrace
	table.freeze({ deg = 97, r = 118, y = 23 }), -- platform of intertwined roots
	table.freeze({ deg = 152, r = 96, y = 36 }), -- hollow in the trunk
	table.freeze({ deg = 207, r = 106, y = 49 }), -- ledge in the bark
	table.freeze({ deg = 262, r = 104, y = 62 }), -- saddle between two limbs
	table.freeze({ deg = 318, r = 122, y = 15 }), -- opening in curved growth
}) :: { PlotDef }

-- Plot i (1..6): the middle of its floor, and the angle it faces (away from the tree).
function Hub.plotCentre(i: number): Vector3
	local p = Hub.Plots[i]
	return polar(p.r, p.deg) + Vector3.new(0, p.y, 0)
end
function Hub.plotAngle(i: number): number
	return Hub.Plots[i].deg
end

return table.freeze(Hub)
