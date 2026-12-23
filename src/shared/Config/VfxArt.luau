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
})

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
