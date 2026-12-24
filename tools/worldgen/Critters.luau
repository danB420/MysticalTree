--!strict
-- Builds the skinned creature templates in ServerStorage.Creatures from the critter kit (tools/critterkit: model, texture,
-- bones, clips). Run in Studio Edit mode: require(this).build() for all, or build("Foxcat"). The old template goes to
-- ServerStorage._OldCreatures. Every model faces -Z with its feet on y = 0; Anim/ClipSets says which clips it plays.

type Light = { bone: string, at: Vector3, color: Color3, range: number, brightness: number }
type Spec = {
	mesh: number, -- uploaded FBX
	texture: number,
	glow: number?, -- uploaded FBX of the faces that shine (export.py <name> glow)
	shine: Color3?,
	motion: string, -- kept for sounds and other code that asks what kind of body it is
	root: Vector3,
	y: number, -- height of the root's centre
	fly: boolean?,
	light: Light?,
}

local SPECS: { [string]: Spec } = {
	Foxcat = {
		mesh = 113987382066591,
		texture = 102751352099459,
		motion = "foxcat",
		root = Vector3.new(1.6, 2, 3),
		y = 2.3,
	},
	GiganticRabbit = {
		mesh = 107655122466429,
		texture = 88159965451978,
		motion = "rabbit",
		root = Vector3.new(3, 3, 4),
		y = 3.4,
	},
	StarDeer = {
		mesh = 114440700548714,
		texture = 104511169544836,
		motion = "deer",
		root = Vector3.new(2, 2, 4),
		y = 4.4,
		light = {
			bone = "Star",
			at = Vector3.new(0, 8.3, -1.95),
			color = Color3.fromRGB(255, 222, 150),
			range = 16,
			brightness = 1.1,
		},
	},
	LongTailSquirrel = {
		mesh = 72220229704958,
		texture = 100141753539793,
		motion = "squirrel",
		root = Vector3.new(1.6, 1.6, 2.2),
		y = 1.6,
	},
	WitchFrog = {
		mesh = 111091564912333,
		texture = 82514745329428,
		motion = "frog",
		root = Vector3.new(2.2, 2, 2.4),
		y = 1.5,
	},
	FimbleFeet = {
		mesh = 121932331956363,
		texture = 96623882745079,
		motion = "stagling",
		root = Vector3.new(1.6, 2, 3.4),
		y = 3.4,
	},
	RuneBear = {
		mesh = 120623051135994,
		texture = 98273787721374,
		glow = 118106502772836,
		shine = Color3.fromRGB(176, 104, 255),
		motion = "bear",
		root = Vector3.new(4, 4, 6),
		y = 4.6,
	},
	AncientGuardian = { -- the boss: moved by Systems/Bosses, without a Humanoid
		mesh = 138592697251647,
		texture = 135972970312065,
		glow = 132069979198925,
		shine = Color3.fromRGB(176, 104, 255),
		motion = "guardian",
		root = Vector3.new(10, 12, 8),
		y = 14,
		fly = true,
		light = {
			bone = "Chest",
			at = Vector3.new(0, 18.5, -5.5),
			color = Color3.fromRGB(176, 104, 255),
			range = 34,
			brightness = 1.2,
		},
	},
	GoldenBarnOwl = {
		mesh = 86229065247509,
		texture = 71287705247072,
		motion = "owl",
		root = Vector3.new(2, 2, 2),
		y = 2.6,
		fly = true,
		light = {
			bone = "Chest",
			at = Vector3.new(0, 2.6, -1.6),
			color = Color3.fromRGB(255, 206, 96),
			range = 18,
			brightness = 0.9,
		},
	},
}

local M = {}

local function make(name: string, spec: Spec): string
	local InsertService = game:GetService("InsertService")
	local ServerStorage = game:GetService("ServerStorage")
	local lib = ServerStorage:FindFirstChild("Creatures") :: Folder
	local got = InsertService:LoadAsset(spec.mesh)
	local body = got:FindFirstChildWhichIsA("MeshPart", true)
	assert(body, "no mesh in the asset")
	local human = lib:FindFirstChildWhichIsA("Humanoid", true)
	assert(human, "no humanoid to copy")

	local m = Instance.new("Model")
	m.Name = name
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = spec.root
	hrp.CFrame = CFrame.new(0, spec.y, 0)
	hrp.Transparency = 1
	hrp.CanCollide = not spec.fly
	hrp.Parent = m
	m.PrimaryPart = hrp

	local bones = 0
	for _, d in body:GetDescendants() do
		if d:IsA("Bone") then
			bones += 1
		elseif not d:IsA("Attachment") then
			d:Destroy()
		end
	end
	body.Name = "Body"
	body.CFrame = CFrame.Angles(0, math.pi, 0) * body.CFrame -- the import faces +Z
	body.TextureID = `rbxassetid://{spec.texture}`
	body.Material = Enum.Material.Fabric -- matt: smooth plastic mirrors the sky on every facet
	body.Color = Color3.new(1, 1, 1)
	body.Anchored = false
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = true
	body.Massless = true
	body.Parent = m
	if spec.glow then -- same bones, its own neon mesh
		local gotGlow = InsertService:LoadAsset(spec.glow)
		local glow = gotGlow:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
		for _, d in glow:GetDescendants() do
			if not d:IsA("Bone") and not d:IsA("Attachment") then
				d:Destroy()
			end
		end
		glow.Name = "Glow"
		glow.CFrame = CFrame.Angles(0, math.pi, 0) * glow.CFrame
		local a, b = glow:FindFirstChildWhichIsA("Bone", true) :: Bone, nil :: Bone?
		b = body:FindFirstChild(a.Name, true) :: Bone
		glow.CFrame += b.WorldPosition - a.WorldPosition -- each import is centred on its own faces
		glow.Material = Enum.Material.Neon
		glow.Color = spec.shine or Color3.fromRGB(190, 120, 255)
		glow.CastShadow = false
		glow.Anchored, glow.CanCollide, glow.CanTouch, glow.CanQuery, glow.Massless =
			false, false, false, false, true
		glow.Parent = m
		local weld = Instance.new("Weld")
		weld.Name = "GlowWeld"
		weld.Part0, weld.Part1 = body, glow
		weld.C0 = body.CFrame:ToObjectSpace(glow.CFrame)
		weld.Parent = body
		gotGlow:Destroy()
		local shining = 0
		for _, d in glow:GetDescendants() do
			shining += if d:IsA("Bone") then 1 else 0
		end
		m:SetAttribute("GlowBones", shining)
	end
	-- only used for mutated ones: a tint needs a SurfaceAppearance, whose colour map scripts can't set
	local skin = Instance.new("SurfaceAppearance")
	skin.Name = "TintSkin"
	skin.ColorMap = `rbxassetid://{spec.texture}`
	skin.Parent = m

	local j = Instance.new("Motor6D")
	j.Name = "Root"
	j.Part0, j.Part1 = hrp, body
	j.C1 = body.CFrame:ToObjectSpace(hrp.CFrame)
	j.Parent = hrp
	if not spec.fly then
		local h = human:Clone()
		h.HipHeight = spec.y - spec.root.Y / 2
		h.Parent = m
	end
	local L = spec.light
	if L then
		local bone = body:FindFirstChild(L.bone, true) :: Bone
		local at = Instance.new("Attachment")
		at.Name = "GlowLight"
		at.Parent = bone
		at.WorldPosition = L.at
		local pl = Instance.new("PointLight")
		pl.Color = L.color
		pl.Range = L.range
		pl.Brightness = L.brightness
		pl.Shadows = false
		pl.Parent = at
	end
	m:SetAttribute("Motion", spec.motion)
	m:SetAttribute("Clips", name)
	m:SetAttribute("Bones", bones)
	m:SetAttribute("StandHeight", spec.y)
	m:SetAttribute("RootHeight", spec.y) -- Systems/Bosses

	local attic = ServerStorage:FindFirstChild("_OldCreatures")
	if not attic then
		attic = Instance.new("Folder")
		attic.Name = "_OldCreatures"
		attic.Parent = ServerStorage
	end
	for _, n in { name, `{name}_B` } do
		local old = lib:FindFirstChild(n)
		if old then
			if old:GetAttribute("Clips") then
				old:Destroy()
			else
				old.Parent = attic
			end
		end
	end
	m.Parent = lib
	got:Destroy()
	return `{name}: {bones} bones, {tostring(body.Size)}`
end

function M.build(only: string?): string
	local out = {}
	for name, spec in SPECS do
		if not only or only == name then
			table.insert(out, make(name, spec))
		end
	end
	return table.concat(out, "\n")
end

return M
