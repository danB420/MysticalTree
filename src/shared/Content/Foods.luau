--!strict
-- Biome foods: names, where they grow, and the spots for stand-in trees when the world has no tagged FoodNode.
-- Creature XP per food lives in Config/Creature.FoodXp.

export type FoodDef = {
	id: string,
	name: string,
	plural: string,
	biome: string,
	color: Color3,
	icon: string,
	spots: { Vector3 }, -- near these points (y ignored); the server looks for dry, level, open ground around each
}

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local Foods: { [string]: FoodDef } = {
	GoldenApple = {
		id = "GoldenApple",
		name = "Golden Apple",
		plural = "Golden Apples",
		biome = "EnchantedForest",
		color = Color3.fromRGB(240, 190, 72),
		icon = "apple",
		spots = {
			polar(372, 6), -- first trees after the bridge
			polar(405, 24),
			polar(450, -12), -- meadow
			polar(475, -31),
			polar(520, 27), -- Willow Woods
			polar(500, -4),
			polar(575, -34),
			polar(610, 21), -- lake north shore
			polar(620, -19), -- lake south shore
			polar(715, 24), -- near the falls
			polar(735, -21),
			polar(815, 14), -- east woods
			polar(845, -26),
			polar(900, -6), -- Guardian's Grove
		},
	},
}

for _, f in Foods do
	table.freeze(f.spots)
	table.freeze(f)
end

return table.freeze(Foods)
