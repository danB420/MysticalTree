--!strict
-- How dangerous a part of the world is, shown as a colour (level badges of wild creatures). The design bible has
-- three rings around the Home Tree: regions 1-4 inner, 5-11 middle, 12-15 outer. dan 2026-12-23: "blue zone = blue
-- color, orange zone = orange color", so the middle ring, "yellow" in the bible, is orange here.

export type Zone = { name: string, color: Color3 }

local Zones = {}

Zones.List = table.freeze({
	blue = table.freeze({ name = "Blue zone", color = Color3.fromRGB(58, 128, 206) }),
	orange = table.freeze({ name = "Orange zone", color = Color3.fromRGB(226, 126, 44) }),
	red = table.freeze({ name = "Red zone", color = Color3.fromRGB(196, 52, 52) }),
}) :: { [string]: Zone }

-- A new biome only needs its line here.
Zones.OfBiome = table.freeze({
	EnchantedForest = "blue", -- region 1
}) :: { [string]: string }

-- Unknown biomes count as the first ring.
function Zones.of(biome: string?): Zone
	return Zones.List[Zones.OfBiome[biome or ""] or "blue"]
end

return table.freeze(Zones)
