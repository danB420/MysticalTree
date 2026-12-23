--!strict
-- The Drowned Hollow (2026-12-23, second build): the cave under Lotus Lake and the well in the lake bed that leads to it.
-- Meshes and measurements: tools/cavekit/cave.py (CaveData). Plants, bark, conduits and water are the forest's own.
-- Run in Studio Edit mode, on a fresh clone; every step replaces its own result:
--   CaveKit.cave() -- World.HiddenCave with its lake
--   CaveKit.entrance() -- World.CaveEntrance and the hole in the lake bed

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Data = require(script.Parent.CaveData)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Cave)

local MESHES = 101338161653179
local STONE = "rbxassetid://88515340530919"
local BARK = { "rbxassetid://135150275185745", "rbxassetid://121225526149254", "rbxassetid://77782445180445" }
-- Vein01 (root tips) .. Vein10, as on the trees (KitPass7)
local VEIN = {
	Color3.fromRGB(52, 208, 188),
	Color3.fromRGB(54, 206, 200),
	Color3.fromRGB(58, 204, 214),
	Color3.fromRGB(66, 202, 228),
	Color3.fromRGB(78, 200, 240),
	Color3.fromRGB(92, 192, 250),
	Color3.fromRGB(112, 180, 255),
	Color3.fromRGB(134, 168, 255),
	Color3.fromRGB(154, 160, 255),
	Color3.fromRGB(174, 156, 255),
}
local WORM = Color3.fromRGB(126, 236, 222)
local PALE = Color3.new(1, 1, 1)
local SKY = Color3.fromRGB(226, 244, 236) -- daylight that came down through the lake
local GLOW: { [string]: Color3 } = {
	Teal = Color3.fromRGB(70, 220, 190),
	Cyan = Color3.fromRGB(90, 190, 255),
	Violet = Color3.fromRGB(176, 130, 255),
	Amber = Color3.fromRGB(255, 176, 96),
}
local ROCKS = { MossRockA = true, MossRockB = true, MossMound = true, BoulderBig = true, RockSlabs = true }
local WATER_LEVEL = -0.8
local BED = 10.5 -- radius of the hole in the lake bed

local CaveKit = {}

type Pack = { parts: { [string]: MeshPart }, frame: CFrame, scale: number, root: Instance }

local function load(id: number): Pack
	local root = AssetService:LoadAssetAsync(id)
	local parts: { [string]: MeshPart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			parts[d.Name] = d
		end
	end
	local o, x, y = parts.RefO, parts.RefX, parts.RefY
	local ex = x.Position - o.Position
	local scale = ex.Magnitude / 40
	local ez = -(y.Position - o.Position).Unit
	ex = ex.Unit
	return {
		parts = parts,
		frame = CFrame.fromMatrix(o.Position, ex, ez:Cross(ex), ez),
		scale = scale,
		root = root,
	}
end

local function ghost(parent: Instance, name: string, size: Vector3, cf: CFrame, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch, p.CastShadow = false, false
	p.Parent = parent
	return p
end

local function drum(parent: Instance, name: string, x: number, z: number, r: number, low: number, top: number)
	local p = ghost(
		parent,
		name,
		Vector3.new(top - low, r * 2, r * 2),
		CFrame.new(x, (top + low) / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		true
	)
	p.Shape = Enum.PartType.Cylinder
end

local function light(parent: Instance, at: Vector3, color: Color3, range: number, brightness: number)
	local p = ghost(parent, "GlowLight", Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = color, range, brightness
	l.Parent = p
end

local SOLID = { Wall = true, Roof = true, Teeth = false, Roots = true, Rock = true }

-- One mesh of the upload at its own place. Walls and roof stop the camera, so they collide with their true shape.
local function piece(pack: Pack, key: string, parent: Instance): MeshPart
	local src = pack.parts[key]
	local name = key:gsub("^E_", "")
	local sort = name:gsub("%d", "")
	local solid = SOLID[sort] == true
	local p = AssetService:CreateMeshPartAsync(
		src.MeshContent,
		{
			CollisionFidelity = if solid
				then Enum.CollisionFidelity.PreciseConvexDecomposition
				else Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		} :: any
	)
	local rel = pack.frame:ToObjectSpace(src.CFrame)
	p.Name = name
	p.Size = src.Size / pack.scale
	p.CFrame = CFrame.new(rel.Position / pack.scale) * rel.Rotation
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
	p.Color = Color3.new(1, 1, 1)
	p.Material = Enum.Material.Fabric -- matt: smooth facets would mirror the sky
	local band = tonumber(name:match("^Vein(%d+)$"))
	if band then
		local c = VEIN[band]:Lerp(Color3.new(1, 1, 1), 0.18)
		p:SetAttribute("VeinColor", c)
		p.Material = Enum.Material.Neon
		p.Color = Color3.new(c.R * 0.6, c.G * 0.6, c.B * 0.6)
		p.CastShadow = false
	elseif sort == "Worms" then
		p.Material = Enum.Material.Neon
		p.Color = WORM
		p.CastShadow = false
	elseif sort == "Roots" or sort == "Twigs" then
		p.TextureID = BARK[(tonumber(name:match("%d")) or 1) % #BARK + 1]
	else
		p.TextureID = STONE
	end
	p.Parent = parent
	return p
end

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = CFrame.new()
	return m
end

local function roots(pack: Pack, prefix: string, parent: Instance, strength: number)
	local m = model("LivingRoots")
	m:SetAttribute("Veins", strength) -- Controllers/VeinPulse sends the light along them
	for key in pack.parts do
		if key:match(`^{prefix}Vein`) or key:match(`^{prefix}Roots`) or key:match(`^{prefix}Twigs`) then
			piece(pack, key, m)
		end
	end
	m.Parent = parent
end

local function replace(name: string, m: Model, cf: CFrame)
	local world = Workspace:FindFirstChild("World") or Workspace
	for _, d in world:GetDescendants() do
		if d.Name == name and d:IsA("Model") then
			d:Destroy()
		end
	end
	m:PivotTo(cf)
	m.Parent = world
end

-- Light that falls through the well, wider and fainter towards the island. Beams in each other, as in LeafLight.
local function shaft(m: Model, top: Vector3, foot: Vector3)
	local holder = ghost(m, "WellLight", Vector3.one, CFrame.new())
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = top, foot
	a.Parent, b.Parent = holder, holder
	for _, k in { 1, 0.7, 0.42 } do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Width0, beam.Width1 = 9 * k, 19 * k
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission, beam.LightInfluence = 0.6, 0
		beam.Color = ColorSequence.new(SKY)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(0.6, 0.84),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = holder
	end
	local spot = Instance.new("SpotLight")
	local lamp = ghost(m, "WellLamp", Vector3.one, CFrame.lookAt(top, foot, Vector3.xAxis))
	spot.Face = Enum.NormalId.Front
	spot.Color, spot.Range, spot.Angle, spot.Brightness = SKY, 60, 62, 3
	spot.Shadows = true
	spot.Parent = lamp
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(SKY)
	dust.LightEmission, dust.LightInfluence = 0.7, 0
	dust.Size = NumberSequence.new(0.12)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(7, 11)
	dust.Rate = 9
	dust.Speed = NumberRange.new(0.4, 1)
	dust.SpreadAngle = Vector2.new(30, 30)
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.Parent = ghost(m, "WellDust", Vector3.new(14, 22, 14), CFrame.new(foot + Vector3.new(0, 14, 0)))
end

local function lake(at: Vector3)
	local Terrain = Workspace.Terrain
	local lo, hi = at + Vector3.new(-60, -20, -80), at + Vector3.new(60, 20, 80)
	Terrain:FillBlock(CFrame.new((lo + hi) / 2), hi - lo, Enum.Material.Air)
	-- under the whole floor: it only shows where the ground lies lower
	local region = Region3.new(at + Vector3.new(-52, -8, -68), at + Vector3.new(52, 0, 72)):ExpandToGrid(4)
	local n = region.Size / 4
	local mats: { any }, solid: { any }, liquid: { any } = {}, {}, {}
	for i = 1, n.X do
		mats[i], solid[i], liquid[i] = {}, {}, {}
		for j = 1, n.Y do
			local low = region.CFrame.Position.Y - region.Size.Y / 2 + (j - 1) * 4
			mats[i][j] = table.create(n.Z, Enum.Material.Air)
			solid[i][j] = table.create(n.Z, 0)
			liquid[i][j] = table.create(n.Z, math.clamp((at.Y + WATER_LEVEL - low) / 4, 0, 1))
		end
	end
	Terrain:WriteVoxelChannels(
		region,
		4,
		{ SolidMaterial = mats, SolidOccupancy = solid, LiquidOccupancy = liquid } :: any
	)
end

function CaveKit.cave(): string
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	local pack = load(MESHES)
	local m = model("HiddenCave")
	local n = 0
	for key in pack.parts do
		if
			key:match("^Floor")
			or key:match("^Wall")
			or key:match("^Roof")
			or key:match("^Teeth")
			or key:match("^Worms")
		then
			piece(pack, key, m)
			n += 1
		end
	end
	roots(pack, "", m, 1)
	pack.root:Destroy()

	local solid = Instance.new("Folder")
	solid.Name = "Colliders"
	solid.Parent = m
	for _, p in Data.plates do -- x, height, z, slope along x, slope along z
		local up = Vector3.new(-p[4], 1, -p[5]).Unit
		local cf = CFrame.fromMatrix(Vector3.new(p[1], p[2], p[3]), Vector3.new(1, p[4], 0).Unit, up)
		ghost(
			solid,
			"Ground",
			Vector3.new(5.3 * math.sqrt(1 + p[4] ^ 2), 2, 5.3 * math.sqrt(1 + p[5] ^ 2)),
			cf * CFrame.new(0, -1, 0),
			true
		)
	end
	for _, w in Data.walls do
		local a, b = Vector3.new(w[1], 14, w[2]), Vector3.new(w[3], 14, w[4])
		ghost(solid, "Edge", Vector3.new(1, 44, (b - a).Magnitude + 0.8), CFrame.lookAt((a + b) / 2, b), true)
	end
	for _, s in Data.stalagmites do
		drum(solid, "Stalagmite", s[1], s[2], s[3] * 0.8, -1.5, s[4] * 0.8)
	end
	for _, s in Data.steps do
		drum(solid, "Step", s[1], s[2], s[3], -7, 0.05)
	end

	local plants = Instance.new("Folder")
	plants.Name = "Plants"
	plants.Parent = m
	local lit: { Vector3 } = {}
	for _, d in Data.dress do -- kind, x, height, z, turn, size
		local src = kit:FindFirstChild(d[1])
		assert(src and src:IsA("Model"), `{d[1]} is not in the forest kit`)
		local c = src:Clone()
		c:ScaleTo(d[6])
		c:PivotTo(CFrame.new(d[2], d[3], d[4]) * CFrame.Angles(0, math.rad(d[5]), 0))
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = p.CanCollide and ROCKS[d[1]] == true
			end
		end
		c.Parent = plants
		local at = Vector3.new(d[2], d[3] + 3 * d[6], d[4])
		for hue, color in GLOW do
			if d[1]:match(`^Mush.*{hue}$`) and #lit < 12 then
				local far = true
				for _, l in lit do
					far = far and (l - at).Magnitude > 15
				end
				if far then
					table.insert(lit, at)
					light(m, at, color:Lerp(PALE, 0.5), 23, 0.9)
				end
			end
		end
	end
	for _, l in Data.veinLights do
		light(m, Vector3.new(l[1], l[2], l[3]), VEIN[4]:Lerp(PALE, 0.5), 32, 0.8)
	end

	shaft(m, Vector3.new(0, 57, -37), Vector3.new(0, 0, -38))
	local lens = ghost(
		m,
		"WellSky",
		Vector3.new(0.4, 19, 19),
		CFrame.new(0, 58.5, -37) * CFrame.Angles(0, 0, math.pi / 2)
	)
	lens.Shape = Enum.PartType.Cylinder
	lens.Transparency = 0
	lens.Material = Enum.Material.Neon
	lens.Color = SKY

	ghost(m, "Arrival", Vector3.new(4, 1, 4), CFrame.new(0, 3, 45))
	ghost(m, "ChestSpot", Vector3.new(6, 0.4, 4), CFrame.new(0, 1.75, -38) * CFrame.Angles(0, math.pi, 0))
	local out = ghost(m, "CaveExit", Vector3.new(11, 8, 10), CFrame.new(0, -1, 56))
	light(m, Vector3.new(0, -3, 56), VEIN[3], 18, 1.2)
	local drips = ghost(m, "Drips", Vector3.one, CFrame.new())
	for i, d in Data.drips do
		local a = Instance.new("Attachment")
		a.Name = `Drip{i}`
		a.Position = Vector3.new(d[1], d[2], d[3])
		a.Parent = drips
	end
	replace("HiddenCave", m, CFrame.new(Config.At))
	CollectionService:AddTag(out, "CaveExit")
	lake(Config.At)
	return `cave: {n} rock parts, {#Data.dress} plants, {#lit} mushroom lights`
end

-- The hole itself: earth out, water in, and the glow that lies on the lake bed (EnchantedForest, LakeGlow) kept off it.
local function hollow(at: Vector3)
	local Terrain = Workspace.Terrain
	Terrain:FillCylinder(CFrame.new(at - Vector3.new(0, 8, 0)), 18, BED, Enum.Material.Air)
	-- wider under the bed, where the rock ring hides the ragged edge
	Terrain:FillCylinder(CFrame.new(at - Vector3.new(0, 10.5, 0)), 13, BED + 3, Enum.Material.Air)
	local region = Region3.new(at - Vector3.new(16, 17, 16), at + Vector3.new(16, 4, 16)):ExpandToGrid(4)
	local channels =
		Terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }) :: any
	channels.Size = nil
	local corner = region.CFrame.Position - region.Size / 2
	for i, plane in channels.LiquidOccupancy do
		for j, row in plane do
			for k in row do
				local mid = corner + Vector3.new(i - 0.5, j - 0.5, k - 0.5) * 4
				if mid.Y < 0 and channels.SolidOccupancy[i][j][k] < 0.95 then
					row[k] = 1
				end
			end
		end
	end
	Terrain:WriteVoxelChannels(region, 4, channels)

	local world = Workspace:FindFirstChild("World")
	for _, d in if world then world:GetDescendants() else {} do
		if not d:IsA("BasePart") or d.Name ~= "BedGlow" or d.Size.X < 1 then -- ponds have round ones
			continue
		end
		d.Position = Vector3.new(d.Position.X, at.Y + 0.1, d.Position.Z)
		local off = (d.Position - at) * Vector3.new(1, 0, 1)
		if d.Size.X > 10 and off.Magnitude < d.Size.X * 0.75 + 9 then
			for i = -1.5, 1.5 do
				for k = -1.5, 1.5 do
					local move = Vector3.new(i, 0, k) * d.Size.X / 4
					if (off + move).Magnitude > 9.5 then
						local small = d:Clone()
						small.Size = Vector3.new(d.Size.X / 4, d.Size.Y, d.Size.Z / 4)
						small.Position += move
						small.Parent = d.Parent
					end
				end
			end
			d:Destroy()
		end
	end
end

function CaveKit.entrance(): string
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	-- the bed is measured beside the hole, so that a second run finds the same height
	local bed = 0
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local at = Config.EntranceAt + Vector3.new(math.cos(a) * 16, 50, math.sin(a) * 16)
		local hit = Workspace:Raycast(at, Vector3.new(0, -120, 0), params)
		assert(hit, "no lake bed")
		bed += hit.Position.Y / 8
	end
	local at = Vector3.new(Config.EntranceAt.X, bed, Config.EntranceAt.Z)
	hollow(at)

	local pack = load(MESHES)
	local m = model("CaveEntrance")
	piece(pack, "E_Rock", m)
	roots(pack, "E_", m, 1)
	pack.root:Destroy()
	local glow = ghost(
		m,
		"Below",
		Vector3.new(0.4, 13, 13),
		CFrame.new(0, -12.6, 0) * CFrame.Angles(0, 0, math.pi / 2),
		true
	)
	glow.Shape = Enum.PartType.Cylinder
	glow.Transparency = 0
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromRGB(96, 210, 206)
	light(m, Vector3.new(0, -9, 0), VEIN[2], 24, 1.3)
	light(m, Vector3.new(0, 4, 0), VEIN[3], 28, 1.6) -- the glow that is seen from above the lake
	local spark = Instance.new("ParticleEmitter") -- bubbles and motes that rise out of the well
	spark.Color = ColorSequence.new(VEIN[2], VEIN[5])
	spark.LightEmission, spark.LightInfluence = 0.8, 0
	spark.Size = NumberSequence.new(0.16, 0.34)
	spark.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	spark.Lifetime = NumberRange.new(4, 6)
	spark.Rate = 10
	spark.Speed = NumberRange.new(2.4, 3.6)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.Parent = ghost(m, "Motes", Vector3.new(9, 1, 9), CFrame.new(0, -11.5, 0))
	local shimmer = spark:Clone() -- on the water above, for whoever looks for it
	shimmer.Size = NumberSequence.new(0.2, 0)
	shimmer.Lifetime = NumberRange.new(1.5, 2.5)
	shimmer.Rate = 7
	shimmer.Speed = NumberRange.new(0.6, 1.4)
	shimmer.Parent = ghost(m, "Shimmer", Vector3.new(13, 0.2, 13), CFrame.new(0, 0.2 - at.Y, 0))
	local way = ghost(m, "CaveEntrance", Vector3.new(12, 10, 12), CFrame.new(0, -4, 0))
	replace("CaveEntrance", m, CFrame.new(at))
	CollectionService:AddTag(way, "CaveEntrance")
	return `entrance at {at}`
end

return CaveKit
