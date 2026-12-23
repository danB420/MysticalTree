--!strict
-- Our own effect textures (drawn by tools/vfxkit/textures.py) and what each weapon throws around when it is
-- used. White shapes on transparent: Controllers/Fx and Controllers/Vfx tint them. Presentation only.

local VfxArt = {}

local function image(id: number): string
	return `rbxassetid://{id}`
end

VfxArt.Tex = table.freeze({
	slash = image(72130652814725), -- crescent body; top to bottom = along the swing, left = the outer edge
	slashEdge = image(98099210694394), -- its bright rim
	ribbon = image(79799435309846), -- tail of anything that flies
	glow = image(96675088065693),
	ring = image(118551759602351), -- shockwave
	impact = image(131574536752512), -- angular flash
	flare = image(134523843669597), -- four-pointed glint
	needle = image(88237713746210), -- sparks that point where they fly
	puff = image(92851688722644), -- faceted dust
	crack = image(117027497344386), -- split ground
	circle = image(119744121559808), -- vine circle under area abilities
	leaf = image(83303137503710),
	petal = image(125572364275164),
	shard = image(126372554509269), -- embers, chips of stone
	feather = image(83135185636036),
	moon = image(121522900769810),
	spore = image(116607824352043), -- soft mote
	fire = image(84836027126970), -- channelled flames, top to bottom = along the stream; repeats
	rays = image(92423601080978), -- a sun's rays, empty where the ball sits
})

-- Models for ability effects (tools/vfxkit/props.py; the tree is one of the forest's own). They are worn by the
-- pooled effect parts as FileMeshes, which can be swapped while the game runs.
export type Prop = {
	mesh: string,
	tex: string,
	native: Vector3, -- size of the mesh as uploaded
	size: Vector3, -- size in studs at scale 1
	at: Vector3, -- its middle, measured from the foot of the whole model
	tint: Vector3,
	neon: boolean?,
}
local BARK_TEX, LEAF_TEX = image(135150275185745), image(111555468863760)
local BARK_TINT = Vector3.new(0.62, 0.42, 0.34) -- the bark tile is painted pale
local function root(mesh: number, size: Vector3, at: Vector3): Prop
	return table.freeze({
		mesh = image(mesh),
		tex = BARK_TEX,
		native = size,
		size = size,
		at = at,
		tint = BARK_TINT,
	})
end

-- curled roots, growing along +Y and bending towards +X
VfxArt.Roots = table.freeze({
	root(134689737548795, Vector3.new(3.263, 5.171, 3.523), Vector3.new(0.38, 2.47, -0.1)),
	root(100654389645264, Vector3.new(2.749, 4.597, 4.139), Vector3.new(0.33, 2.08, 0.03)),
	root(109442357259651, Vector3.new(3.061, 5.924, 3.906), Vector3.new(0.08, 2.76, 0.13)),
})

-- a whole forest tree, 67 studs tall at scale 1
VfxArt.TreeHeight = 67
VfxArt.Tree = table.freeze({
	table.freeze({
		mesh = image(102292460338532),
		tex = BARK_TEX,
		native = Vector3.new(748.989, 1377.194, 667.107),
		size = Vector3.new(32.914, 60.52, 29.316),
		at = Vector3.new(0, 30.26, 0),
		tint = BARK_TINT,
	}),
	table.freeze({
		mesh = image(86538965019392),
		tex = LEAF_TEX,
		native = Vector3.new(984.415, 607.869, 997.851),
		size = Vector3.new(46.862, 28.937, 47.501),
		at = Vector3.new(3.243, 53.168, -0.127),
		tint = Vector3.one,
	}),
	table.freeze({
		mesh = image(97438617929519),
		tex = LEAF_TEX,
		native = Vector3.new(895.964, 494.712, 917.879),
		size = Vector3.new(42.672, 23.562, 43.716),
		at = Vector3.new(4.53, 50.974, 0.323),
		tint = Vector3.one,
	}),
}) :: { Prop }

-- a sword made of light, pointing along +Y
VfxArt.LightBlade = table.freeze({
	mesh = image(129439464171651),
	tex = "",
	native = Vector3.new(1.24, 3.9, 0.26),
	size = Vector3.new(1.24, 3.9, 0.26),
	at = Vector3.zero,
	tint = Vector3.one,
	neon = true,
}) :: Prop

export type Style = {
	bit: string, -- the little shape it throws (a key of Tex)
	accent: Color3, -- second colour: the hot edge and every other bit
	falls: number, -- pull on the bits: positive sinks (chips, leaves), negative rises (embers, light)
}

local rgb = Color3.fromRGB
local function style(bit: string, accent: Color3, falls: number): Style
	return table.freeze({ bit = bit, accent = accent, falls = falls })
end

VfxArt.Weapons = table.freeze({
	w_sword_starter = style("flare", rgb(244, 236, 255), 6),
	w_axe_mossbite = style("leaf", rgb(228, 246, 170), 12),
	w_dagger_thornfang = style("petal", rgb(255, 214, 226), 9),
	w_greatsword_rootcleaver = style("shard", rgb(255, 226, 170), 40),
	w_mace_stagsong = style("leaf", rgb(255, 242, 196), 10),
	w_sword_dawnheart = style("flare", rgb(255, 232, 190), -6),
	w_greatsword_worldbough = style("leaf", rgb(226, 255, 214), 8),
	w_wand_starter = style("flare", rgb(222, 240, 255), 4),
	w_staff_dewlight = style("spore", rgb(226, 255, 246), 18),
	w_wand_sporecaller = style("spore", rgb(240, 246, 178), -3),
	w_staff_moonwell = style("moon", rgb(226, 226, 255), 3),
	w_warstaff_emberroot = style("shard", rgb(255, 214, 130), -14),
	w_wand_starfall = style("flare", rgb(255, 246, 216), 14),
	w_staff_firstlight = style("flare", rgb(255, 250, 232), -5),
	w_bow_starter = style("feather", rgb(236, 250, 212), 8),
	w_crossbow_briar = style("leaf", rgb(238, 176, 196), 14),
	w_bow_willowsong = style("leaf", rgb(214, 255, 236), 6),
	w_greatbow_oakheart = style("leaf", rgb(255, 236, 180), 12),
	w_crossbow_hornet = style("shard", rgb(255, 240, 170), 4),
	w_bow_moonthread = style("moon", rgb(236, 230, 255), 3),
	w_greatbow_skyroot = style("flare", rgb(224, 246, 255), 0),
	w_skull_starter = style("spore", rgb(222, 255, 238), -10),
	w_skull_mosscrown = style("leaf", rgb(230, 250, 190), 6),
	w_skull_foxfire = style("shard", rgb(255, 222, 160), -16),
	w_skull_antlered = style("spore", rgb(224, 220, 255), -10),
	w_skull_owlking = style("feather", rgb(255, 244, 206), 5),
	w_skull_rootmother = style("petal", rgb(255, 218, 234), 6),
	w_skull_worldbeast = style("shard", rgb(222, 255, 255), -8),
}) :: { [string]: Style }

VfxArt.Default = VfxArt.Weapons.w_sword_starter

return table.freeze(VfxArt)
