--!strict
-- Enchanted Forest tuning (dense ancient woodland, dan 2026-12-20). Every density, spacing, size and
-- ground-cover number the generator (Blockout.forest / glow / dress / mood) uses lives here.
-- Spacing is TRUNK based: canopies are meant to overlap. "clear" = free ground kept around a trunk.

export type Layer = {
	kinds: { { any } }, -- { kind, weight }
	scale: { number }, -- { min, max } x NominalHeight
	clear: number, -- studs of free ground around the trunk (added to trunk radius)
	attempts: number,
	max: number,
	pathClear: number, -- trunk centre distance from a path centre line
	clearingPad: number,
	lean: number, -- max tilt, degrees
}

local ForestConfig = {
	-- Natural palette: one recoloured ColorMap per species (brown bark, green leaves), from the original
	-- purple textures (EditableImage hue remap, 2026-12-20). Replaces the per-species teal/gold/pink set.
	ColorMaps = {
		BroadTree = "rbxassetid://109247976776295",
		Shadewarden = "rbxassetid://132861397174977",
		Rootspire = "rbxassetid://127952522760559",
		Moonweaver = "rbxassetid://99508689550913",
		EnchantedWillow = "rbxassetid://78199776757304",
		Starbloom = "rbxassetid://136956048910914",
		Willow = "rbxassetid://82089490523479",
		Fern = "rbxassetid://111976125215455",
		Bush = "rbxassetid://109630113287512",
		LogMossy = "rbxassetid://140201511238100",
		Cattails = "rbxassetid://102441901499184",
		RockLarge = "rbxassetid://70978373139007",
	} :: { [string]: string },
	-- Collision: false = cylinder trunk collider only (roots and base rocks are walk-over). true = the mesh-cut
	-- TrunkMesh, whose root plates block ~60% of the floor in a dense forest (2026-12-20).
	PreciseTrunkColliders = false,
	TrunkColliderScale = 1.1,
	TreeSink = 0.05, -- extra fraction of tree height pushed underground (buries base rock discs)
	-- Per-tree leaf tint (multiplies the ColorMap): hue range, saturation range, value range
	Tint = { hue = { 0.16, 0.36 }, sat = { 0.0, 0.16 }, val = { 0.86, 1.0 } },

	-- Ancient landmark trees: fixed spots (framing paths/landmarks) plus random extras
	Ancient = {
		kind = "BroadTree",
		scale = { 1.7, 2.3 },
		extra = 26, -- random ancient trees beyond the fixed spots
		spacing = 140, -- min distance between two ancient trees
		luminous = 0.6, -- chance of violet glowing roots
	},
	-- Canopy-forming secondary trees: the bulk of the forest
	Secondary = {
		kinds = {
			{ "BroadTree", 0.34 },
			{ "Shadewarden", 0.3 },
			{ "EnchantedWillow", 0.2 },
			{ "Moonweaver", 0.16 },
		},
		scale = { 0.85, 1.45 },
		clear = 22,
		attempts = 160000,
		max = 950,
		pathClear = 8,
		clearingPad = 4,
		lean = 5,
	} :: Layer,
	-- Small trees filling the gaps under the canopy
	Understory = {
		kinds = { { "Starbloom", 0.55 }, { "Shadewarden", 0.25 }, { "BroadTree", 0.2 } },
		scale = { 0.3, 0.55 },
		clear = 9,
		attempts = 60000,
		max = 450,
		pathClear = 6,
		clearingPad = 2,
		lean = 7,
	} :: Layer,
	-- Density field: clusters = low-frequency noise; values under `gap` leave natural openings
	Density = {
		scale = 210, -- noise wavelength (studs)
		gap = -0.32, -- noise below this = sparse (openings, small meadows)
		sparse = 0.12, -- acceptance inside openings
		core = 0.95, -- acceptance in a stand
		edgeBoost = 40, -- studs around clearings/paths that are always dense (woodland walls)
		hubFade = { 330, 470 }, -- thinner right at the forest entrance (r from origin)
	},
	-- Ground layer counts
	Ground = {
		ferns = 3600,
		bushes = 1800,
		logs = 180,
		rocks = 160,
		flowers = 140, -- natural (non-glowing) flower beds
		mossPatches = 1400, -- terrain LeafyGrass/moss discs
		crystalMushrooms = 0.3, -- share of trees with a crystal mushroom cluster at the roots
		fireflies = 110,
	},
	-- Magic stays local: violet only on crystal mushrooms, selected roots, runes
	Violet = Color3.fromRGB(176, 110, 255),
	LuminousShare = 0.1, -- secondary trees with violet vein glow + root light
}

return ForestConfig
