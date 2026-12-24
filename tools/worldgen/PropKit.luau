--!strict
-- Prop kit (2026-12-23): 28 weapons, chests, the Guardian's Grove gate, the boss arena, the hidden cave, the toxic
-- mushroom and the cave entrance (tools/propkit/{weapons,world}.py). Run in Studio Edit mode, once:
--   PropKit.kit() -- the uploads in IDS below, or a table with other asset ids
--   PropKit.place() -- after the forest is built: gate, cave entrance, toxic mushrooms
--   PropKit.placeCave() -- the cave itself, far under the lake
-- Every FBX carries three tiny marks (RefO, RefX, RefY), 40 studs apart: size, turn and origin of the import are read
-- from them, so it does not matter how Studio scales or rotates the file.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PropKit = {}

export type Ids = {
	weapons: number, -- Weapons.fbx
	bows: number?, -- Bows.fbx: the five bows without a string (NAME=Bows weapons.py build bow_... greatbow_...)
	props: number, -- Props2.fbx
	arena: number, -- Arena.fbx
	cave: number, -- Cave.fbx
	textures: number?, -- PropTextures.glb (both atlases) ...
	weaponAtlas: number?, -- ... or the two pictures by themselves
	propAtlas: number?,
}
-- uploads of 2026-12-23; PropKit.kit() without arguments uses these
local IDS: Ids = {
	weapons = 109215638070055,
	bows = 103255927282462,
	props = 104775399889615,
	arena = 112568300736272,
	cave = 79995841776390,
	weaponAtlas = 117398043067018,
	propAtlas = 106022219550004,
}
type Pack = { parts: { [string]: MeshPart }, frame: CFrame, scale: number, root: Instance }

local MATTE = Enum.Material.Fabric -- SmoothPlastic facets mirror the sky and turn white
-- Textured Neon is only unlit, it does not bloom into a white blob; the grey tint keeps it calm at night.
local GLOW = Enum.Material.Neon
local GLOW_TINT = Color3.fromRGB(190, 190, 190)
local VIOLET = Color3.fromRGB(172, 120, 255)
local LAVENDER = Color3.fromRGB(206, 180, 255)
local AQUA = Color3.fromRGB(120, 210, 225)

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

-- light colour of the weapons that have a luminous part
--#WEAPONS
local WEAPON_LIGHT: { [string]: Color3 } = {
	w_mace_stagsong = Color3.fromRGB(255, 217, 138),
	w_sword_dawnheart = Color3.fromRGB(255, 217, 138),
	w_greatsword_worldbough = Color3.fromRGB(127, 232, 160),
	w_staff_dewlight = Color3.fromRGB(127, 230, 238),
	w_wand_sporecaller = Color3.fromRGB(102, 224, 192),
	w_staff_moonwell = Color3.fromRGB(127, 188, 245),
	w_warstaff_emberroot = Color3.fromRGB(255, 138, 58),
	w_wand_starfall = Color3.fromRGB(207, 234, 255),
	w_staff_firstlight = Color3.fromRGB(255, 217, 138),
	w_greatbow_oakheart = Color3.fromRGB(255, 190, 85),
	w_bow_moonthread = Color3.fromRGB(207, 234, 255),
	w_greatbow_skyroot = Color3.fromRGB(166, 220, 246),
	w_crossbow_hornet = Color3.fromRGB(255, 190, 85),
	w_skull_starter = Color3.fromRGB(127, 232, 160),
	w_skull_mosscrown = Color3.fromRGB(255, 190, 85),
	w_skull_foxfire = Color3.fromRGB(127, 230, 238),
	w_skull_antlered = Color3.fromRGB(180, 147, 255),
	w_skull_owlking = Color3.fromRGB(255, 190, 85),
	w_skull_rootmother = Color3.fromRGB(255, 159, 208),
	w_skull_worldbeast = Color3.fromRGB(127, 232, 160),
}
--#END
local WEAPONS = {
	"w_sword_starter",
	"w_axe_mossbite",
	"w_dagger_thornfang",
	"w_greatsword_rootcleaver",
	"w_mace_stagsong",
	"w_sword_dawnheart",
	"w_greatsword_worldbough",
	"w_wand_starter",
	"w_staff_dewlight",
	"w_wand_sporecaller",
	"w_staff_moonwell",
	"w_warstaff_emberroot",
	"w_wand_starfall",
	"w_staff_firstlight",
	"w_bow_starter",
	"w_crossbow_briar",
	"w_bow_willowsong",
	"w_greatbow_oakheart",
	"w_crossbow_hornet",
	"w_bow_moonthread",
	"w_greatbow_skyroot",
	"w_skull_starter",
	"w_skull_mosscrown",
	"w_skull_foxfire",
	"w_skull_antlered",
	"w_skull_owlking",
	"w_skull_rootmother",
	"w_skull_worldbeast",
}
-- Where each prop stands inside Props2.fbx (studs, Roblox axes)
local OFFSET: { [string]: Vector3 } = {
	BossGate = Vector3.zero,
	ToxicMushroom = Vector3.new(60, 0, 0),
	CaveEntrance = Vector3.new(100, 0, 0),
	chest_standard = Vector3.new(60, 0, -40),
	chest_guardian = Vector3.new(74, 0, -40),
	chest_secret1 = Vector3.new(88, 0, -40),
}
local HINGE: { [string]: Vector3 } = { -- lids turn round this line (along X); positive angles open
	chest_standard = Vector3.new(0, 2.14, 1.65),
	chest_guardian = Vector3.new(0, 2.39, 1.9),
	chest_secret1 = Vector3.new(0, 2.14, 1.65),
}

-- Hidden cave: everything measured from the field that shaped the rock (tools/propkit/world.py), Roblox axes, floor at 0
--#CAVE
local CAVE = {
	arrival = { 0, 3, 45 }, -- facing -Z, towards the altar
	chest = { 0, 3, -47 }, -- top of the altar; the chest looks towards +Z
	exit = { 0, 1, 57 }, -- the small pool in the entry nook
	pools = {
		{ -19, 8, 11.5, 8.5 },
		{ 21, -18, 10.5, 12 },
		{ 0, 57, 6.4, 5.2 },
	},
	rootLights = {
		{ 28.7, 10.8, -12.2 },
		{ 13.6, 10.8, -38.1 },
		{ -18.4, 10.8, -31.8 },
		{ -30.3, 10.8, -17.4 },
		{ -29.9, 10.8, -0.6 },
		{ -19.1, 10.8, 24.2 },
		{ 17.7, 10.8, 12.4 },
		{ 28.7, 10.8, 2.7 },
		{ 0.8, 10.8, -48.4 },
	},
	mossLights = {
		{ 1.4, 9.8, 66.2 },
		{ 8.7, 4.5, 48.6 },
		{ -25.3, 3.4, -15.2 },
		{ 32.9, 3, -4.1 },
		{ -45.4, 3.6, -15.8 },
		{ 17.1, 3.3, 32 },
	},
	drips = {
		{ 8.3, 27.1, -34 },
		{ 33, 24, -26.5 },
		{ 7.7, 35.1, -14.2 },
		{ -0.1, 13.6, 36.1 },
		{ 36.2, 19.1, -4.1 },
		{ -28.4, 24.2, 10 },
		{ 21.6, 29.4, -26 },
		{ 27, 25.6, -32.4 },
		{ 12.6, 11.7, 29.7 },
		{ -1.7, 22.7, 29 },
		{ -35.2, 11.5, 8.1 },
		{ -11, 24.5, -41.8 },
		{ -35, 15.6, 24.2 },
		{ -31.2, 12.8, 20.5 },
		{ -16.8, 30.6, 4.7 },
		{ 24.8, 32.7, -19 },
	},
	stalagmites = {
		{ 14.8, -54.6, 2.4, 10.4 },
		{ -15.6, -14, 1.8, 9.4 },
		{ -23.8, 26, 1.7, 9.7 },
		{ -37.6, 10.6, 1.5, 5.5 },
		{ -28.6, 0.2, 1.1, 4.4 },
		{ 9.1, 7.5, 1.3, 5 },
		{ 35.9, 6.7, 1.9, 9.8 },
		{ -30, -17.2, 1.3, 5.1 },
		{ -18.4, -33.4, 1.3, 4.5 },
		{ -11.5, 23.2, 1.4, 7.2 },
		{ -13.2, 35.7, 2.3, 9.9 },
		{ -9.5, -55.2, 2.1, 9.6 },
		{ -11.1, -39.7, 1, 4 },
		{ 13.7, 11, 1.3, 4.5 },
		{ -23.9, -37.9, 1.1, 3.7 },
		{ 14.5, 35.3, 1, 3.5 },
		{ 15.1, 27.7, 1.2, 4.9 },
		{ 10.5, 39.1, 0.9, 3.5 },
		{ -20.6, -47.5, 1.1, 4.4 },
		{ -10.6, -5.4, 1.4, 7.3 },
		{ -35.9, 5, 2.1, 10.6 },
		{ -29.8, 20.9, 1.7, 7.8 },
		{ -10.6, -33, 2.2, 9.4 },
		{ 11.3, 42.6, 1.7, 9.5 },
		{ 30.5, -29.8, 1.7, 8 },
		{ 11.1, 14.5, 1.6, 5.5 },
		{ -24, -24, 3.6, 40 },
		{ 27, 14, 3.4, 40 },
	},
	floor = {
		{ -12, 68, 12, 72, 0 },
		{ -16, 64, 16, 68, 0 },
		{ -20, 60, 20, 64, 0 },
		{ -20, 52, -4, 60, 0 },
		{ -4, 52, 4, 60, -2.4 },
		{ 4, 52, 20, 60, 0 },
		{ -16, 48, 16, 52, 0 },
		{ -16, 44, 20, 48, 0 },
		{ -28, 40, 20, 44, 0 },
		{ -40, 36, 24, 40, 0 },
		{ -44, 32, 28, 36, 0 },
		{ -48, 24, 32, 32, 0 },
		{ -48, 20, 40, 24, 0 },
		{ -52, 16, 44, 20, 0 },
		{ -52, 12, -24, 16, 0 },
		{ -24, 12, -12, 16, -2.4 },
		{ -12, 12, 44, 16, 0 },
		{ -52, 4, -28, 12, 0 },
		{ -28, 4, -8, 12, -2.4 },
		{ -8, 4, 48, 12, 0 },
		{ -52, 0, -24, 4, 0 },
		{ -24, 0, -12, 4, -2.4 },
		{ -12, 0, 48, 4, 0 },
		{ -52, -4, 48, 0, 0 },
		{ -52, -8, 52, -4, 0 },
		{ -52, -12, 16, -8, 0 },
		{ 16, -12, 28, -8, -2.4 },
		{ 28, -16, 52, -8, 0 },
		{ -52, -16, 12, -12, 0 },
		{ 12, -16, 28, -12, -2.4 },
		{ -56, -24, 12, -16, 0 },
		{ 12, -20, 32, -16, -2.4 },
		{ 32, -20, 52, -16, 0 },
		{ 12, -24, 28, -20, -2.4 },
		{ 28, -28, 52, -20, 0 },
		{ -52, -28, 16, -24, 0 },
		{ 16, -28, 28, -24, -2.4 },
		{ -48, -32, 52, -28, 0 },
		{ -44, -36, 48, -32, 0 },
		{ -36, -40, 48, -36, 0 },
		{ -36, -44, 44, -40, 0 },
		{ -32, -52, 40, -44, 0 },
		{ -24, -56, 32, -52, 0 },
		{ -24, -60, 28, -56, 0 },
		{ -16, -64, 24, -60, 0 },
		{ -8, -68, 16, -64, 0 },
	},
	walls = {
		{ 45.5, -22.3, 42.7, -28.5 },
		{ 42.7, -28.5, 41.9, -36 },
		{ 41.9, -36, 34.5, -41.8 },
		{ 34.5, -41.8, 31.8, -47 },
		{ 31.8, -47, 22.5, -50.9 },
		{ 22.5, -50.9, 15.4, -61 },
		{ 15.4, -61, 9, -63.7 },
		{ 9, -63.7, 3, -64.4 },
		{ 3, -64.4, -6.5, -62.4 },
		{ -6.5, -62.4, -17.5, -54.4 },
		{ -17.5, -54.4, -24, -44.9 },
		{ -24, -44.9, -36.5, -30.5 },
		{ -36.5, -30.5, -46.5, -24 },
		{ -46.5, -24, -49, -21 },
		{ -49, -21, -48.6, -15 },
		{ -48.6, -15, -40.3, -2 },
		{ -40.3, -2, -44, 6 },
		{ -44, 6, -43, 20.9 },
		{ -43, 20.9, -37.6, 26.5 },
		{ -37.6, 26.5, -36.6, 31.5 },
		{ -36.6, 31.5, -35, 33.2 },
		{ -35, 33.2, -10.5, 38.7 },
		{ -10.5, 38.7, -9.4, 59.5 },
		{ -9.4, 59.5, -4.5, 65.3 },
		{ -4.5, 65.3, -1, 66.2 },
		{ -1, 66.2, 7.8, 61 },
		{ 7.8, 61, 14.5, 39 },
		{ 14.5, 39, 28.2, 24 },
		{ 28.2, 24, 37.5, 16.5 },
		{ 37.5, 16.5, 42.8, 4.5 },
		{ 42.8, 4.5, 40.2, -3.5 },
		{ 40.2, -3.5, 45.5, -22.3 },
		{ -18, -25.5, -18.6, -21 },
		{ -18.6, -21, -22, -18.4 },
		{ -22, -18.4, -26.5, -19 },
		{ -26.5, -19, -29.2, -22.5 },
		{ -29.2, -22.5, -28.5, -27 },
		{ -28.5, -27, -25, -29.6 },
		{ -25, -29.6, -20.5, -28.9 },
		{ -20.5, -28.9, -18, -25.5 },
		{ 33, 14, 31.3, 18 },
		{ 31.3, 18, 27.5, 19.6 },
		{ 27.5, 19.6, 23.5, 18 },
		{ 23.5, 18, 21.8, 14 },
		{ 21.8, 14, 23.5, 10 },
		{ 23.5, 10, 27.5, 8.4 },
		{ 27.5, 8.4, 31.3, 10 },
		{ 31.3, 10, 33, 14 },
	},
}
--#END

-- Helpers ------------------------------------------------------------------------------------------------------------

local function load(id: number): Pack
	local root = AssetService:LoadAssetAsync(id)
	local parts: { [string]: MeshPart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			parts[d.Name] = d
		end
	end
	local o, x, y = parts.RefO, parts.RefX, parts.RefY
	assert(o and x and y, `asset {id} has no RefO/RefX/RefY marks: is it a file of the prop kit?`)
	local ex = x.Position - o.Position
	local scale = ex.Magnitude / 40
	-- the marks lie on +X and on Blender's +Y, which is Roblox's -Z
	local ez = -(y.Position - o.Position).Unit
	ex = ex.Unit
	return {
		parts = parts,
		frame = CFrame.fromMatrix(o.Position, ex, ez:Cross(ex), ez),
		scale = scale,
		root = root,
	}
end

-- A mesh in true size at its own place, with the pivot on `pivot` (default: the origin of the prop).
local function piece(
	pack: Pack,
	key: string,
	name: string,
	texture: string,
	glow: boolean?,
	offset: Vector3?,
	pivot: Vector3?
): MeshPart
	local src = pack.parts[key]
	assert(src, `mesh {key} is missing in the upload`)
	local p = src:Clone()
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	local rel = pack.frame:ToObjectSpace(src.CFrame)
	p.Name = name
	p.Size = src.Size / pack.scale
	p.CFrame = CFrame.new(rel.Position / pack.scale - (offset or Vector3.zero)) * rel.Rotation
	p.PivotOffset = p.CFrame:ToObjectSpace(CFrame.new(pivot or Vector3.zero))
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = not glow
	p.TextureID = texture
	p.Material = if glow then GLOW else MATTE
	p.Color = if glow then GLOW_TINT else Color3.new(1, 1, 1)
	p.Reflectance = 0
	return p
end

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = CFrame.identity
	return m
end

local function ghost(parent: Instance, name: string, size: Vector3, cf: CFrame, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide, p.CanQuery, p.CanTouch = collide == true, collide == true, false
	p.Parent = parent
	return p
end

-- standing cylinder from y0 to y1
local function drum(parent: Instance, name: string, x: number, z: number, r: number, y0: number, y1: number)
	local p = ghost(
		parent,
		name,
		Vector3.new(y1 - y0, r * 2, r * 2),
		CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		true
	)
	p.Shape = Enum.PartType.Cylinder
end

local function light(parent: Instance, at: Vector3, color: Color3, range: number, brightness: number)
	local p = ghost(parent, "GlowLight", Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if f then
		return f :: Folder
	end
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

local function store(m: Model, parent: Instance)
	local old = parent:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.WorldPivot = CFrame.identity
	m.Parent = parent
end

-- Every mesh of the pack whose name starts with `prefix`, as parts named by what follows it.
local function gather(pack: Pack, prefix: string, m: Model, texture: string, offset: Vector3?)
	for key in pack.parts do
		if key == prefix or string.sub(key, 1, #prefix + 1) == prefix .. "_" then
			local name = if key == prefix then "Stone" else string.sub(key, #prefix + 2)
			local low = string.lower(name)
			local glow = false
			for _, word in { "glow", "vein", "flame", "rune", "portal" } do
				glow = glow or string.find(low, word, 1, true) ~= nil
			end
			piece(pack, key, name, texture, glow, offset).Parent = m
		end
	end
end

-- Models --------------------------------------------------------------------------------------------------------------

-- The string of a bow is not in its mesh, because it bends: this thin straight part shows it at rest, and
-- Controllers/BowString hides it and draws the bent one between the two attachments. { top, bottom, behind the grip }
local BOWSTRING: { [string]: { any } } = {
	w_bow_starter = { 2.3, -2.3, 0.6, Color3.fromRGB(190, 166, 130) },
	w_bow_willowsong = { 2.6, -2.05, 0.68, Color3.fromRGB(205, 215, 235) },
	w_greatbow_oakheart = { 2.92, -2.92, 0.8, Color3.fromRGB(190, 166, 130) },
	w_bow_moonthread = { 2.52, -2.52, 0.86, Color3.fromRGB(207, 234, 255) },
	w_greatbow_skyroot = { 2.98, -2.98, 0.9, Color3.fromRGB(166, 220, 246) },
}
local function bowstring(m: Model, body: BasePart)
	local at = BOWSTRING[m.Name]
	if not at then
		return
	end
	for name, y in { StringTop = at[1], StringBottom = at[2] } do
		local a = Instance.new("Attachment")
		a.Name = name
		a.CFrame = body.CFrame:ToObjectSpace(CFrame.new(0, y, at[3]))
		a.Parent = body
	end
	local p = Instance.new("Part")
	p.Name = "String"
	p.Size = Vector3.new(0.05, at[1] - at[2], 0.05)
	p.CFrame = CFrame.new(0, (at[1] + at[2]) / 2, at[3])
	p.Color = at[4]
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = m
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = body, p
	w.Parent = body
end

-- Weapons: Body (primary, pivot in the grip) and, for the luminous ones, Glow. +Y along blade or shaft, edge and aim -Z.
local function weapons(pack: Pack, texture: string, onlyBows: boolean?): number
	local lib = folder(folder(ReplicatedStorage, "Assets"), "Weapons")
	for _, id in WEAPONS do
		if onlyBows and not BOWSTRING[id] then
			continue
		end
		local m = newModel(id)
		local body = piece(pack, id, "Body", texture)
		body.Parent = m
		m.PrimaryPart = body
		local tip = 0
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = body.CFrame * (body.Size / 2 * Vector3.new(sx, sy, sz))
					tip = math.max(tip, corner.Y)
				end
			end
		end
		local at = Instance.new("Attachment") -- end of the blade or staff, for trails and spell effects
		at.Name = "Tip"
		at.CFrame = body.CFrame:ToObjectSpace(CFrame.new(0, tip, 0))
		at.Parent = body
		if pack.parts[id .. "_Glow"] then
			local glow = piece(pack, id .. "_Glow", "Glow", texture, true)
			glow.Parent = m
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = body, glow
			w.Parent = body
			local l = Instance.new("PointLight")
			l.Color = WEAPON_LIGHT[id] or VIOLET
			l.Range = 8
			l.Brightness = 0.5
			l.Shadows = false
			l.Parent = glow
		end
		bowstring(m, body)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Massless = true
				d.Anchored = false
			end
		end
		local old = lib:FindFirstChild(id)
		if old then
			old:Destroy()
		end
		m.Parent = lib
	end
	return #WEAPONS
end

-- Chests: Body, BodyGlow, Collider and a model Lid whose pivot is the hinge: lid:PivotTo(hinge * CFrame.Angles(rad, 0, 0))
local function chest(pack: Pack, id: string, texture: string)
	local lib = folder(folder(ReplicatedStorage, "Assets"), "Chests")
	local m = newModel(id)
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	for _, name in { "Body", "BodyGlow", "Lid", "LidGlow" } do
		local key = `{id}_{name}`
		if pack.parts[key] then
			local top = string.sub(name, 1, 3) == "Lid"
			local glow = string.sub(name, -4) == "Glow"
			local p =
				piece(pack, key, name, texture, glow, OFFSET[id], if top then HINGE[id] else Vector3.zero)
			p.Parent = if top then lid else m
		end
	end
	lid.WorldPivot = CFrame.new(HINGE[id])
	lid.Parent = m
	ghost(m, "Collider", Vector3.new(5.8, 3.9, 3.8), CFrame.new(0, 1.95, 0), true)
	m:SetAttribute("Hinge", HINGE[id])
	store(m, lib)
end

local function bossGate(pack: Pack, texture: string, hub: Folder)
	local m = newModel("BossGate")
	gather(pack, "BossGate", m, texture, OFFSET.BossGate)
	for k = 0, 4 do -- the round stairs
		drum(m, "Step", 0, 0, 21.3 - 2.1 * k, -2, 1.05 * (k + 1))
	end
	drum(m, "Altar", 0, 0, 3.1, 5, 7.25)
	for _, s in { -1, 1 } do
		ghost(m, "Pier", Vector3.new(4.4, 13.5, 4.4), CFrame.new(s * 8.9, 11.6, 1.5), true)
		ghost(m, "Tower", Vector3.new(5.2, 23, 4.8), CFrame.new(s * 14.1, 15.5, 2.4), true)
		ghost(
			m,
			"Plinth",
			Vector3.new(5.6, 6.2, 5.6),
			CFrame.new(s * 17.6, 3.1, -8.2) * CFrame.Angles(0, math.rad(20 * s), 0),
			true
		)
		light(m, Vector3.new(s * 17.2, 11.5, -10.8), VIOLET, 26, 1)
	end
	light(m, Vector3.new(0, 13, -5), LAVENDER, 22, 0.8)
	-- the spot that counts as the gate lies on the stairs, so that people who come back stand in front of them
	ghost(m, "BossGate", Vector3.new(12, 12, 4), CFrame.new(0, 9, -9)):SetAttribute("PlaceTag", "BossGate")
	store(m, hub)
end

local function bossArena(pack: Pack, texture: string, hub: Folder)
	local m = newModel("BossArena")
	gather(pack, "BossArena", m, texture)
	ghost(m, "FloorCollider", Vector3.new(172, 6, 172), CFrame.new(0, -3, 0), true)
	for i = 0, 27 do -- ring wall: inner face at 66 studs
		local a = i * math.pi * 2 / 28
		ghost(
			m,
			"RingWall",
			Vector3.new(15.6, 70, 3),
			CFrame.Angles(0, a, 0) * CFrame.new(0, 34, -67.5),
			true
		).CanQuery =
			false
	end
	for i = 0, 5 do
		local at = CFrame.Angles(0, i * math.pi / 3, 0) * Vector3.new(0, 12, -64)
		light(m, at, if i % 2 == 0 then VIOLET else LAVENDER, 46, 0.7)
	end
	light(m, Vector3.new(0, 5, 0), VIOLET, 30, 0.6)
	store(m, hub)
end

local function hiddenCave(pack: Pack, texture: string, hub: Folder)
	local m = newModel("HiddenCave")
	gather(pack, "HiddenCave", m, texture)
	local water = m:FindFirstChild("Water") :: MeshPart
	water.TextureID = ""
	water.Material = Enum.Material.SmoothPlastic -- Glass mirrors the pink sky, even down here
	water.Color = Color3.fromRGB(58, 64, 140)
	water.Transparency = 0.25
	water.CastShadow = false
	local solid = folder(m, "Colliders")
	for _, f in CAVE.floor do -- x0, z0, x1, z1, top
		ghost(
			solid,
			"Floor",
			Vector3.new(f[3] - f[1], 4, f[4] - f[2]),
			CFrame.new((f[1] + f[3]) / 2, f[5] - 2, (f[2] + f[4]) / 2),
			true
		)
	end
	for _, w in CAVE.walls do -- x0, z0, x1, z1
		local a, b = Vector3.new(w[1], 18, w[2]), Vector3.new(w[3], 18, w[4])
		if (b - a).Magnitude > 0.1 then
			ghost(
				solid,
				"Wall",
				Vector3.new(1.6, 46, (b - a).Magnitude + 1.2),
				CFrame.lookAt((a + b) / 2, b),
				true
			)
		end
	end
	for _, s in CAVE.stalagmites do -- x, z, radius, height
		drum(solid, "Stalagmite", s[1], s[2], s[3] * 0.85, -1, s[4])
	end
	for i, r in { 9.2, 7.0, 5.0 } do
		drum(solid, "Altar", CAVE.chest[1], CAVE.chest[3], r, -1, i)
	end
	ghost(m, "Arrival", Vector3.new(4, 1, 4), CFrame.new(CAVE.arrival[1], CAVE.arrival[2], CAVE.arrival[3]))
	ghost(
		m,
		"ChestSpot",
		Vector3.new(6, 0.4, 4),
		CFrame.new(CAVE.chest[1], CAVE.chest[2] + 0.2, CAVE.chest[3]) * CFrame.Angles(0, math.pi, 0)
	)
	ghost(m, "CaveExit", Vector3.new(11, 8, 9), CFrame.new(CAVE.exit[1], CAVE.exit[2], CAVE.exit[3])):SetAttribute(
		"PlaceTag",
		"CaveExit"
	)
	for _, l in CAVE.rootLights do
		light(m, Vector3.new(l[1], l[2], l[3]), VIOLET, 38, 1.1)
	end
	for _, l in CAVE.mossLights do
		light(m, Vector3.new(l[1], l[2], l[3]), AQUA, 20, 0.7)
	end
	light(m, Vector3.new(0, 12, -44), LAVENDER, 30, 1.3)
	local drips = ghost(m, "Drips", Vector3.one, CFrame.new())
	for i, d in CAVE.drips do -- tips of stalactites; let drops fall from here
		local a = Instance.new("Attachment")
		a.Name = `Drip{i}`
		a.Position = Vector3.new(d[1], d[2], d[3])
		a.Parent = drips
	end
	store(m, hub)
end

local function smallProps(pack: Pack, texture: string, hub: Folder)
	-- toxic mushroom: Cap and CapGlow share a pivot on top of the stem, so they can swell together
	local toxic = newModel("ToxicMushroom")
	gather(pack, "ToxicMushroom", toxic, texture, OFFSET.ToxicMushroom)
	local top = Vector3.new(0, 3.8, 0)
	for _, name in { "Cap", "CapGlow" } do
		local p = toxic:FindFirstChild(name) :: MeshPart
		p.PivotOffset = p.CFrame:ToObjectSpace(CFrame.new(top))
	end
	drum(toxic, "Collider", 0, 0, 1.3, 0, 4)
	light(toxic, Vector3.new(0, 2.6, -2.6), Color3.fromRGB(176, 240, 72), 11, 0.6)
	store(toxic, hub)

	local hollow = newModel("CaveEntrance")
	gather(pack, "CaveEntrance", hollow, texture, OFFSET.CaveEntrance)
	light(hollow, Vector3.new(0, 4, 5), VIOLET, 26, 1.2)
	ghost(hollow, "CaveEntrance", Vector3.new(14, 9, 12), CFrame.new(0, 4.5, 3)):SetAttribute(
		"PlaceTag",
		"CaveEntrance"
	)
	store(hollow, hub)
end

-- Only the bows: PropKit.bows() replaces them in Assets.Weapons.
function PropKit.bows(id: number?): number
	local pack = load(assert(id or IDS.bows, "no Bows.fbx uploaded"))
	local n = weapons(pack, `rbxassetid://{IDS.weaponAtlas}`, true)
	pack.root:Destroy()
	return n
end

function PropKit.kit(given: Ids?): string
	local ids = given or IDS
	local weaponAtlas = if ids.weaponAtlas then `rbxassetid://{ids.weaponAtlas}` else ""
	local propAtlas = if ids.propAtlas then `rbxassetid://{ids.propAtlas}` else ""
	if ids.textures then
		local sheet = AssetService:LoadAssetAsync(ids.textures)
		for _, d in sheet:GetDescendants() do
			if d:IsA("MeshPart") then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				local map = if sa and sa.ColorMap ~= "" then sa.ColorMap else d.TextureID
				if d.Name == "WeaponAtlas" then
					weaponAtlas = map
				elseif d.Name == "PropAtlas" then
					propAtlas = map
				end
			end
		end
		sheet:Destroy()
	end
	assert(
		weaponAtlas ~= "" and propAtlas ~= "",
		"both atlases are needed: ids.textures, or weaponAtlas and propAtlas"
	)
	local hub = folder(ServerStorage, "HubKit")

	local pack = load(ids.weapons)
	local n = weapons(pack, weaponAtlas)
	pack.root:Destroy()
	if ids.bows then
		pack = load(ids.bows)
		weapons(pack, weaponAtlas, true)
		pack.root:Destroy()
	end

	pack = load(ids.props)
	bossGate(pack, propAtlas, hub)
	smallProps(pack, propAtlas, hub)
	for _, id in { "chest_standard", "chest_guardian", "chest_secret1" } do
		chest(pack, id, propAtlas)
	end
	pack.root:Destroy()

	pack = load(ids.arena)
	bossArena(pack, propAtlas, hub)
	pack.root:Destroy()

	pack = load(ids.cave)
	hiddenCave(pack, propAtlas, hub)
	pack.root:Destroy()
	return `weapons={n}, chests=3, gate, arena, cave, toxic mushroom and cave entrance`
end

-- Placing -------------------------------------------------------------------------------------------------------------

local onTerrain = RaycastParams.new()
onTerrain.FilterType = Enum.RaycastFilterType.Include
onTerrain.FilterDescendantsInstances = { workspace.Terrain }
onTerrain.IgnoreWater = true

local function down(x: number, z: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), onTerrain)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Puts a copy of a kit model into the world and gives its marked parts their tags.
local function put(name: string, cf: CFrame, parent: Instance, scale: number?): Model
	local hub = ServerStorage:FindFirstChild("HubKit") :: Folder
	local src = hub and hub:FindFirstChild(name) :: Model?
	assert(src, `{name} is not in the kit yet: run PropKit.kit first`)
	local m = src:Clone()
	if scale then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	m.Parent = parent
	for _, d in m:GetDescendants() do
		local tag = d:GetAttribute("PlaceTag")
		if type(tag) == "string" then
			CollectionService:AddTag(d, tag)
		end
	end
	return m
end

local function clean(world: Instance): Folder
	local old = world:FindFirstChild("ForestProps")
	if old then
		old:Destroy()
	end
	return folder(world, "ForestProps")
end

-- opts.pathDist: distance to the nearest path (EnchantedForest.pathDist), else the path is told by its terrain material
function PropKit.place(opts: { pathDist: ((number, number) -> number)?, mushrooms: number? }?): string
	local world = workspace:FindFirstChild("World") or workspace
	local root = clean(world)
	local pathDist = opts and opts.pathDist

	-- the gate looks at the lake; it stands on the lowest ground under its stairs
	local at = polar(930, 5)
	local ys = {}
	for i = 0, 11 do
		local a = i * math.pi / 6
		for _, r in { 8, 19 } do
			local hit = down(at.X + math.cos(a) * r, at.Z + math.sin(a) * r)
			if hit then
				table.insert(ys, hit.Position.Y)
			end
		end
	end
	assert(#ys > 0, "no terrain at the gate: build the forest first")
	table.sort(ys)
	local y = ys[math.ceil(#ys / 4)]
	local face = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(0, y, 0))
	put("BossGate", face, root)
	-- trees and plants that stand where the stairs are
	local inside: { [Instance]: boolean } = {}
	for _, p in workspace:GetPartBoundsInRadius(Vector3.new(at.X, y + 4, at.Z), 20) do
		if not p:IsDescendantOf(root) then
			inside[p.Parent :: Instance] = true
		end
	end
	local blocked: { string } = {}
	for i in inside do
		table.insert(blocked, i.Name)
	end

	-- the cave mouth hides under water: never taller than the lake is deep
	local bedAt = polar(690, -3)
	local bed = down(bedAt.X, bedAt.Z)
	assert(bed, "no lake bed at the cave entrance")
	local depth = math.max(0, -bed.Position.Y)
	local size = math.clamp((depth - 1.5) / 14.5, 0.45, 1)
	local lake = polar(655, 1)
	put(
		"CaveEntrance",
		CFrame.lookAt(
			bed.Position - Vector3.new(0, 0.6, 0),
			Vector3.new(lake.X, bed.Position.Y - 0.6, lake.Z)
		),
		root,
		size
	)

	-- toxic mushrooms: off the paths, apart from each other, on fairly level ground
	local rng = Random.new(4711)
	local want = (opts and opts.mushrooms) or 18
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	local found: { Vector3 } = {}
	for _ = 1, 4000 do
		if #found >= want then
			break
		end
		local r, deg = math.sqrt(rng:NextNumber(360 ^ 2, 1000 ^ 2)), rng:NextNumber(-39, 39)
		local spot = polar(r, deg)
		local hit = down(spot.X, spot.Z)
		if not hit or hit.Normal.Y < 0.9 or hit.Position.Y < 2 then
			continue
		end
		if flat(spot - at).Magnitude < 60 or flat(spot - polar(765, -30)).Magnitude < 45 then
			continue
		end
		local clear = true
		if pathDist then
			local d = pathDist(spot.X, spot.Z)
			clear = d > 12 and d < 75
		else
			for i = 0, 7 do
				local side =
					down(spot.X + math.cos(i * math.pi / 4) * 11, spot.Z + math.sin(i * math.pi / 4) * 11)
				clear = clear and side ~= nil and side.Material ~= Enum.Material.Ground
			end
			clear = clear and hit.Material ~= Enum.Material.Ground
		end
		for _, q in found do
			clear = clear and flat(q - spot).Magnitude > 48
		end
		local over = hit.Position + Vector3.new(0, 4.6, 0)
		if not clear or #workspace:GetPartBoundsInRadius(over, 4, overlap) > 0 then
			continue
		end
		table.insert(found, spot)
		local m = put(
			"ToxicMushroom",
			CFrame.new(hit.Position - Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			root,
			rng:NextNumber(0.6, 0.95)
		)
		m:SetAttribute("NodeId", `toxic{#found}`)
		CollectionService:AddTag(m, "ToxicMushroom")
	end
	return `gate y={math.round(y * 10) / 10} (ground {math.round(ys[1])}..{math.round(ys[#ys])}), entrance depth={math.round(
		depth
	)} scale={math.round(size * 100) / 100}, toxic mushrooms={#found}, stands in the gate: {table.concat(
		blocked,
		" "
	)}`
end

-- The cave lies far below the lake (contract: 655, -400, 0).
function PropKit.placeCave(): string
	local world = workspace:FindFirstChild("World") or workspace
	local old = world:FindFirstChild("HiddenCave")
	if old then
		old:Destroy()
	end
	put("HiddenCave", CFrame.new(655, -400, 0), world)
	return "cave placed"
end

return PropKit
