--!strict
-- World blockout generator. Run in Studio Edit mode. Builds Workspace.World + terrain.
-- World map schema (Game Design Bible): one circle. Mother Tree hub at the centre; inner blue zone = regions 1-4,
-- middle yellow zone = regions 5-11, outer red zone = regions 12-15 (future). Each ring is split into equal wedges.
-- Region 1 Enchanted Forest = inner wedge centred on +X (angle -45..45 deg).
-- Provisional radii (studs), owner asked for a large map and a wide open hub (2026-12-18):
--   hub 0..350, inner 350..2000, middle 2000..4000, outer 4000..5600 (owner: 2.5x was too large).
-- Props: if ServerStorage.PropLibrary holds a Model named after a prop kind (Willow, BroadTree, RockLarge, RuneArch),
-- clones of it are placed; otherwise a part placeholder is built. Trees get an invisible trunk-only collider (D036).

local Blockout = {}

local ServerStorage = game:GetService("ServerStorage")
local Terrain = workspace.Terrain
local RNG = Random.new(1842)

local HUB_R = 262
local RIVER_IN, RIVER_OUT = 248, 278 -- the ring river IS the hub border: safe zone inside, biomes outside
local INNER_R = 1500
local MIDDLE_R = 3000
local OUTER_R = 4200
local FOREST_MIN_R = RIVER_OUT + 30
Blockout.radii = { hub = HUB_R, inner = INNER_R, middle = MIDDLE_R, outer = OUTER_R }

-- Subregions of the Enchanted Forest (polar: radius, degrees)
local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end
local LAKE = polar(788, 22)
local LAKE_R = 120
-- Irregular, elongated lake: radius varies with angle (long axis LAKE_AXIS) plus noise lobes
local LAKE_AXIS = 30
local function lakeR(deg: number): number
	local a = math.rad(deg)
	local stretch = 1 + 0.32 * math.cos(2 * math.rad(deg - LAKE_AXIS))
	local lobes = math.noise(math.cos(a) * 1.3, math.sin(a) * 1.3, 4.2) * 0.32
		+ math.noise(math.cos(a) * 3.1, math.sin(a) * 3.1, 9.7) * 0.1
	return LAKE_R * stretch * (1 + lobes)
end
local function lakeAngle(p: Vector3): number
	return math.deg(math.atan2(p.Z - LAKE.Z, p.X - LAKE.X))
end
-- Signed horizontal distance from the shoreline (negative = in the water)
local function lakeDist(p: Vector3): number
	return math.sqrt((p.X - LAKE.X) ^ 2 + (p.Z - LAKE.Z) ^ 2) - lakeR(lakeAngle(p))
end
local function lakeEdge(deg: number, pad: number): Vector3
	return LAKE + polar(lakeR(deg) + pad, deg)
end
local RUINS = polar(712, -24)
local GROVE = polar(1275, -4)
local GROVE_R = 70
local BRIDGE_X = RIVER_OUT

local function placeholder(inst: Instance)
	inst:SetAttribute("Placeholder", true)
end

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	placeholder(p)
	p.Parent = parent
	return p
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function inForestWedge(x: number, z: number, margin: number): boolean
	local r = math.sqrt(x * x + z * z)
	if r < FOREST_MIN_R + margin or r > INNER_R - margin then
		return false
	end
	return math.abs(math.deg(math.atan2(z, x))) < 45 - math.deg(margin / r)
end
Blockout.inForestWedge = inForestWedge

-- Gentle hills only (GDD: small hills/groves, minimal elevation)
local function forestHeight(x: number, z: number): number
	local n = math.noise(x / 420, z / 420, 0.37) * 14 + math.noise(x / 120, z / 120, 2.1) * 3
	return math.max(n, -2)
end
Blockout.forestHeight = forestHeight

-- Tree density 0..1: groves with clearings between them
local function groveDensity(x: number, z: number): number
	return math.clamp(math.noise(x / 260, z / 260, 7.7) * 1.4 + 0.45, 0, 1)
end

function Blockout.clear()
	local old = workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	for x = -INNER_R - 200, INNER_R + 200, 800 do
		Terrain:FillBlock(
			CFrame.new(x + 400, -10, 0),
			Vector3.new(800, 140, (INNER_R + 200) * 2),
			Enum.Material.Air
		)
		task.wait()
	end
end

-- Path network (quadratic curves): bridge -> crossroads -> lake / ruins / guardian gate, plus a loop past the grove
local CROSS = polar(562, 0)
local function edgeToward(center: Vector3, radius: number, from: Vector3): Vector3
	return center + (from - center).Unit * radius
end
local GATE = Vector3.new(GROVE.X - GROVE_R - 50, 0, GROVE.Z)
local PATHS: { { Vector3 } } = {
	{ Vector3.new(BRIDGE_X + 10, 0, 0), polar(420, -6), CROSS },
	{ CROSS, polar(660, 14), lakeEdge(lakeAngle(CROSS), 30) },
	{ CROSS, polar(638, -12), edgeToward(RUINS, 75, CROSS) },
	{ CROSS, polar(938, 8), GATE },
	{ lakeEdge(lakeAngle(GROVE), 30), polar(1065, 20), GATE + Vector3.new(0, 0, 40) },
	{ edgeToward(RUINS, 75, GROVE), polar(998, -22), GATE - Vector3.new(0, 0, 40) },
}
local function bezier(pth: { Vector3 }, t: number): Vector3
	return pth[1] * (1 - t) ^ 2 + pth[2] * (2 * (1 - t) * t) + pth[3] * t ^ 2
end
local PATH_PTS: { Vector3 } = {}
local PATH_GRID: { [string]: { Vector3 } } = {}
local CELL = 40
for _, pth in PATHS do
	local n = math.ceil(((pth[2] - pth[1]).Magnitude + (pth[3] - pth[2]).Magnitude) / 8)
	for i = 0, n do
		local p = bezier(pth, i / n)
		table.insert(PATH_PTS, p)
		local k = `{p.X // CELL},{p.Z // CELL}`
		PATH_GRID[k] = PATH_GRID[k] or {}
		table.insert(PATH_GRID[k], p)
	end
end
-- Horizontal distance to the nearest path point (math.huge when farther than ~CELL)
local function distToPath(p: Vector3): number
	local best = math.huge
	local cx, cz = p.X // CELL, p.Z // CELL
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = PATH_GRID[`{cx + dx},{cz + dz}`]
			if list then
				for _, q in list do
					local d = math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
					if d < best then
						best = d
					end
				end
			end
		end
	end
	return best
end

-- Sunlit clearings: POIs plus four Golden Apple glades
local APPLE_CLEARINGS = { polar(922, 31), polar(1095, -12), polar(480, -30), polar(862, -37) }
local CLEARINGS: { { any } } = { { CROSS, 70 }, { RUINS, 115 }, { GROVE, GROVE_R + 45 } }
for _, c in APPLE_CLEARINGS do
	table.insert(CLEARINGS, { c, 50 })
end
local function inClearing(p: Vector3, pad: number): boolean
	if lakeDist(p) < 40 + pad then
		return true
	end
	for _, c in CLEARINGS do
		local q = c[1] :: Vector3
		if math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2) < (c[2] :: number) + pad then
			return true
		end
	end
	return false
end

function Blockout.terrain()
	-- Inner disc (hub + regions 1-4) as flat ground, built from 400-stud tiles
	local tile = 400
	for x = -INNER_R, INNER_R - tile, tile do
		for z = -INNER_R, INNER_R - tile, tile do
			local c = Vector3.new(x + tile / 2, 0, z + tile / 2)
			if c.Magnitude < INNER_R + tile * 0.4 then
				Terrain:FillBlock(CFrame.new(c.X, -12, c.Z), Vector3.new(tile, 24, tile), Enum.Material.Grass)
			end
		end
		task.wait()
	end
	-- Hub: wide open meadow around the Mother Tree; the ring river at its edge is the safe-zone border
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 10, RIVER_OUT, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(0, -8, 0), 2, RIVER_OUT, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 6, RIVER_OUT, Enum.Material.Water)
	Terrain:FillCylinder(CFrame.new(0, -5, 0), 10, RIVER_IN, Enum.Material.Grass)
	task.wait()
	-- Forest wedge: gentle height field in 50-stud columns
	local step = 50
	for x = FOREST_MIN_R - step, INNER_R, step do
		for z = -INNER_R, INNER_R, step do
			local cx, cz = x + step / 2, z + step / 2
			if inForestWedge(cx, cz, 0) then
				local top = forestHeight(cx, cz)
				if top > 0.5 then
					Terrain:FillBlock(
						CFrame.new(cx, (top - 30) / 2, cz),
						Vector3.new(step, top + 30, step),
						Enum.Material.Grass
					)
				end
			end
		end
		task.wait()
	end
	for _ = 1, 160 do
		local x, z = RNG:NextNumber(FOREST_MIN_R, INNER_R), RNG:NextNumber(-INNER_R, INNER_R)
		local r = RNG:NextNumber(40, 110)
		if inForestWedge(x, z, r + 30) and lakeDist(Vector3.new(x, 0, z)) > r + 40 then
			Terrain:FillBall(Vector3.new(x, forestHeight(x, z) - r * 0.8, z), r, Enum.Material.Grass)
		end
	end
	task.wait()
	-- Leafy grass (forest floor) under the groves, plain grass stays in the glades
	for _ = 1, 700 do
		local x, z = RNG:NextNumber(FOREST_MIN_R, INNER_R), RNG:NextNumber(-INNER_R, INNER_R)
		if inForestWedge(x, z, 20) and groveDensity(x, z) > 0.4 then
			Terrain:FillCylinder(
				CFrame.new(x, forestHeight(x, z) - 1, z),
				2,
				RNG:NextNumber(25, 55),
				Enum.Material.LeafyGrass
			)
		end
	end
	task.wait()
	-- Lake: irregular elongated basin, mossy earth shore (no beach), water surface at y=0, deeper in the middle.
	-- Two passes so the shore ring never overwrites water. The column is cleared to Air first, otherwise the
	-- top 4-stud voxel layer keeps the shore material over the water.
	local reach = LAKE_R * 1.9 + 24
	for pass = 1, 2 do
		for gx = -reach, reach, 7 do
			for gz = -reach, reach, 7 do
				local p = LAKE + Vector3.new(gx, 0, gz)
				local d = lakeDist(p)
				-- square 7x7 columns tile exactly, so the water has no seams or dots
				if pass == 1 and d >= 0 and d < 16 then
					Terrain:FillBlock(CFrame.new(p.X, -1, p.Z), Vector3.new(7, 2, 7), Enum.Material.Ground)
				elseif pass == 2 and d < 0 then
					local depth = math.clamp(-d / 4, 4, 14)
					Terrain:FillBlock(
						CFrame.new(p.X, 12 - depth / 2, p.Z),
						Vector3.new(7, 24 + depth, 7),
						Enum.Material.Air
					)
					Terrain:FillBlock(
						CFrame.new(p.X, -depth - 2, p.Z),
						Vector3.new(7, 4, 7),
						Enum.Material.Mud
					)
					Terrain:FillBlock(
						CFrame.new(p.X, -depth / 2, p.Z),
						Vector3.new(7, depth, 7),
						Enum.Material.Water
					)
				end
			end
			task.wait()
		end
	end
	for deg = 0, 359, 6 do
		local p = lakeEdge(deg, RNG:NextNumber(4, 14))
		Terrain:FillCylinder(CFrame.new(p.X, -0.6, p.Z), 1.5, RNG:NextNumber(6, 12), Enum.Material.LeafyGrass)
	end
	task.wait()
	-- Worn stone paths: dirt border, stone tiles in the middle
	for i, p in PATH_PTS do
		local y = forestHeight(p.X, p.Z)
		Terrain:FillCylinder(CFrame.new(p.X, y - 0.6, p.Z), 1.5, 10, Enum.Material.Ground)
		Terrain:FillCylinder(CFrame.new(p.X, y - 0.5, p.Z), 1.6, 6.5, Enum.Material.Pavement)
		if i % 100 == 0 then
			task.wait()
		end
	end
	for _, c in CLEARINGS do
		local q = c[1] :: Vector3
		if q ~= LAKE then
			Terrain:FillCylinder(
				CFrame.new(q.X, forestHeight(q.X, q.Z) - 1, q.Z),
				2,
				(c[2] :: number) * 0.7,
				Enum.Material.Grass
			)
		end
	end
end

-- Prop placement from ServerStorage.PropLibrary (Model named after the prop kind)
local function libraryModel(kind: string): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local m = lib and lib:FindFirstChild(kind)
	return if m and m:IsA("Model") then m else nil
end

local function addTrunkCollider(m: Model, base: CFrame, radius: number, height: number)
	part({
		Name = "TrunkCollider",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanCollide = true,
		CanQuery = true,
	}, m)
end

-- Collision per prop kind (D036): "trunk" = mesh non-colliding + invisible trunk collider,
-- "none" = walk-through foliage, anything else = full mesh collision.
local COLLISION: { [string]: string } = {
	Willow = "trunk",
	EnchantedWillow = "trunk",
	BroadTree = "trunk",
	GoldenAppleTree = "trunk",
	Bush = "none",
	Fern = "none",
	Lotus = "none",
	Moonweaver = "trunk",
	Starbloom = "trunk",
	Shadewarden = "trunk",
	Rootspire = "trunk",
	CrystalMushroom = "none",
	GlowFlowers = "none",
	GlowPod = "none",
	Cattails = "none",
	LilyPads = "none",
}

-- kind = a Model name in ServerStorage.PropLibrary. base = ground contact frame. scale = 1 nominal.
-- Library attributes: NominalHeight (studs), Stretch (horizontal factor: <1 = slimmer, taller-looking),
-- TrunkRadius / TrunkHeight (trunk collider at scale 1), Sink (fraction of height pushed below ground,
-- hides the dirt discs some generated models stand on).
local function placeProp(kind: string, base: CFrame, scale: number, parent: Instance): Model
	local src = libraryModel(kind)
	local m: Model
	if src then
		m = src:Clone()
		local target = (src:GetAttribute("NominalHeight") :: number?) or 40
		local _, size = src:GetBoundingBox()
		m:ScaleTo(m:GetScale() * (target * scale) / size.Y)
		m:PivotTo(base.Rotation + base.Position)
		local stretch = (src:GetAttribute("Stretch") :: number?) or 1
		if stretch ~= 1 then
			local piv = m:GetPivot()
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					local rel = piv:ToObjectSpace(d.CFrame)
					d.Size = Vector3.new(d.Size.X * stretch, d.Size.Y, d.Size.Z * stretch)
					d.CFrame = piv * CFrame.new(rel.X * stretch, rel.Y, rel.Z * stretch) * rel.Rotation
				end
			end
		end
		local cf, s2 = m:GetBoundingBox()
		local bottom = Vector3.new(cf.Position.X, cf.Position.Y - s2.Y / 2 + 0.5, cf.Position.Z)
		local sink = ((src:GetAttribute("Sink") :: number?) or 0) * s2.Y
		m:PivotTo(m:GetPivot() + (base.Position - bottom) - Vector3.new(0, sink, 0))
		local mode = COLLISION[kind] or "full"
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if mode ~= "full" then
					d.CanCollide = false -- D036: tree meshes include leaves; trunk collider added below
					d.CanTouch = false
				end
			end
		end
		if mode == "trunk" then
			local tr = ((src:GetAttribute("TrunkRadius") :: number?) or 2.5) * scale
			local th = ((src:GetAttribute("TrunkHeight") :: number?) or 20) * scale
			addTrunkCollider(m, base, tr, th)
			-- Exact trunk collision (dan 2026-12-19: "colliders should match the model"). PropLibrary trees hold a
			-- "TrunkMesh": the tree's own mesh cut to trunk, roots and base rocks (TrunkFit.buildMesh), published
			-- with PreciseConvexDecomposition. Its vertices share the tree mesh's space, so it takes the tree
			-- mesh's CFrame and scale. The cylinder above stays as a non-colliding reference for later dressing.
			local srcCol = src:FindFirstChild("TrunkMesh") :: MeshPart?
			local cloned = m:FindFirstChild("TrunkMesh")
			if cloned then
				cloned:Destroy()
			end
			local fitter = script.Parent:FindFirstChild("TrunkFit")
			local mp = if fitter then (require :: any)(fitter).mainMesh(m) :: MeshPart? else nil
			if srcCol and mp then
				local col = srcCol:Clone()
				col.Size = srcCol.MeshSize * (mp.Size / mp.MeshSize)
				col.CFrame = mp.CFrame
				col.Anchored = true
				col.CanCollide = true
				col.CanQuery = true
				col.CanTouch = false
				col.Transparency = 1
				col.Parent = m
				local ref = m:FindFirstChild("TrunkCollider") :: BasePart
				ref.CanCollide = false
				ref.CanQuery = false
			end
		end
	else
		m = Instance.new("Model")
		placeholder(m)
	end
	m.Name = kind
	m.Parent = parent
	return m
end
Blockout.placeProp = placeProp

local function labelOn(p: BasePart, text: string, color: Color3, size: UDim2, maxDist: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.MaxDistance = maxDist
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.Text = text
	t.Parent = bb
	bb.Parent = p
end

function Blockout.hub(world: Instance)
	local hub = folder("HomeTreeHub", world)
	-- Mother Tree: huge trunk, glowing roots, canopy without collision
	local tree = Instance.new("Model")
	tree.Name = "PH_MotherTree"
	placeholder(tree)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(340, 120, 120),
		CFrame = CFrame.new(0, 168, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(118, 78, 58),
		Material = Enum.Material.Wood,
	}, tree)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2 + 0.2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local cf = CFrame.lookAt(dir * 80 + Vector3.new(0, 3, 0), dir * 160)
			* CFrame.Angles(math.rad(-6), 0, 0)
		part({
			Name = "Root",
			Size = Vector3.new(14, 10, 80),
			CFrame = cf,
			Color = Color3.fromRGB(104, 70, 52),
			Material = Enum.Material.Wood,
		}, tree)
		part({
			Name = "RootGlow",
			Size = Vector3.new(1.6, 0.8, 70),
			CFrame = cf * CFrame.new(0, 5.2, 0),
			Color = Color3.fromRGB(170, 110, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, tree)
	end
	for _ = 1, 26 do
		local off = Vector3.new(RNG:NextNumber(-150, 150), RNG:NextNumber(-20, 50), RNG:NextNumber(-150, 150))
		part({
			Name = "Foliage",
			Size = Vector3.new(RNG:NextNumber(80, 130), RNG:NextNumber(40, 60), RNG:NextNumber(80, 130)),
			CFrame = CFrame.new(Vector3.new(0, 350, 0) + off)
				* CFrame.Angles(RNG:NextNumber(-0.3, 0.3), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(84, 140, 96),
			CanCollide = false,
			CanTouch = false,
		}, tree)
	end
	tree.Parent = hub
	-- 4 bridges over the border river, one toward each inner region (EF = +X)
	for i = 0, 3 do
		local dir = polar(1, i * 90)
		part({
			Name = "RingBridge",
			Size = Vector3.new(28, 1.6, RIVER_OUT - RIVER_IN + 30),
			CFrame = CFrame.lookAt(
				dir * ((RIVER_IN + RIVER_OUT) / 2) + Vector3.new(0, 0.8, 0),
				dir * 1000 + Vector3.new(0, 0.8, 0)
			),
			Color = Color3.fromRGB(150, 110, 76),
			Material = Enum.Material.WoodPlanks,
		}, hub)
	end
	-- Plots close around the Mother Tree, facilities spread across the open meadow
	for i = 0, 5 do
		local a = i * 60 + 30
		part({
			Name = "PlotPad_" .. (i + 1),
			Size = Vector3.new(44, 0.6, 44),
			CFrame = CFrame.new(polar(140, a) + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, -math.rad(a), 0),
			Color = Color3.fromRGB(120, 165, 92),
			Material = Enum.Material.LeafyGrass,
		}, hub)
	end
	local facilities =
		{ "Hatchery", "SoulSeedStorage", "Forge", "Shop", "QuestNPC", "TravelNPC", "FoodVendor" }
	for i, name in facilities do
		local a = -160 + (i - 1) * 48
		local pad = part({
			Name = "Facility_" .. name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, 40, 40),
			CFrame = CFrame.new(polar(200, a) + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(205, 188, 150),
			Material = Enum.Material.Cobblestone,
		}, hub)
		labelOn(pad, name, Color3.new(1, 1, 1), UDim2.fromOffset(180, 40), 400)
	end
	-- Lanterns ringing the meadow edge, with gateway gaps toward each inner region
	for i = 0, 47 do
		local deg = i * 7.5
		local gap = deg % 90
		if gap > 9 and gap < 81 then
			local p = polar(RIVER_IN - 15, deg)
			part({
				Name = "LanternPost",
				Size = Vector3.new(1, 9, 1),
				Position = p + Vector3.new(0, 4.5, 0),
				Color = Color3.fromRGB(90, 70, 60),
				Material = Enum.Material.Wood,
			}, hub)
			local lamp = part({
				Name = "Lantern",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.4, 2.4, 2.4),
				Position = p + Vector3.new(0, 9.6, 0),
				Color = Color3.fromRGB(255, 210, 140),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, hub)
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 200, 140)
			l.Range = 18
			l.Brightness = 1
			l.Parent = lamp
		end
	end
	-- Safe zone volume: server combat/AI systems read it (no creatures, no PvE damage)
	local safe = part({
		Name = "SafeZone",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(200, RIVER_IN * 2, RIVER_IN * 2),
		CFrame = CFrame.new(0, 90, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = true,
	}, hub)
	safe:SetAttribute("Zone", "Hub")
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.Position = Vector3.new(180, 1, 0)
	spawn.Transparency = 0.6
	spawn.Neutral = true
	spawn.Duration = 0
	placeholder(spawn)
	spawn.Parent = hub
end

-- Enchanted Forest layout (owner, pass 4): an ancient closed canopy you walk under.
-- Deep old groves (overlapping crowns hide the sky), tree-lined avenues arching over the stone paths,
-- sunlit clearings at every POI, elder landmark trees, willows ringing the lake, thinner trees near the hub.
function Blockout.forest(world: Instance)
	local forest = folder("EnchantedForest", world)
	local props = folder("Props", forest)
	local trees = folder("Trees", forest)
	local cavePos = lakeEdge(40, 45)

	-- Trees: every tree reserves its crown footprint, so crowns never touch (owner, 2026-12-19)
	local crownCache: { [string]: number } = {}
	local function crownR(kind: string, scale: number): number
		local base = crownCache[kind]
		if not base then
			local src = libraryModel(kind)
			if src then
				local _, s = src:GetBoundingBox()
				local nh = (src:GetAttribute("NominalHeight") :: number?) or 40
				local st = (src:GetAttribute("Stretch") :: number?) or 1
				base = math.max(s.X, s.Z) / s.Y * nh * st / 2
			else
				base = 20
			end
			crownCache[kind] = base
		end
		return (base :: number) * scale
	end
	local occ: { [string]: { { any } } } = {}
	local OCELL = 60
	local function free(p: Vector3, rad: number): boolean
		local cx, cz = p.X // OCELL, p.Z // OCELL
		for dx = -3, 3 do
			for dz = -3, 3 do
				local l = occ[`{cx + dx},{cz + dz}`]
				if l then
					for _, o in l do
						local q = o[1] :: Vector3
						if math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2) < rad + (o[2] :: number) then
							return false
						end
					end
				end
			end
		end
		return true
	end
	local placedTrees: { { any } } = {}
	local function tree(kind: string, p: Vector3, scale: number, rad: number): Model?
		if not free(p, rad) then
			return nil
		end
		local k = `{p.X // OCELL},{p.Z // OCELL}`
		occ[k] = occ[k] or {}
		table.insert(occ[k], { p, rad })
		local m = placeProp(
			kind,
			CFrame.new(p.X, forestHeight(p.X, p.Z), p.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			scale,
			trees
		)
		table.insert(placedTrees, { p, scale })
		if #placedTrees % 30 == 0 then
			task.wait()
		end
		return m
	end
	local function have(kind: string): string
		return if libraryModel(kind) then kind else "BroadTree"
	end

	-- 1. Elder trees: huge landmarks framing the crossroads, ruins, lake and the guardian gate
	local ELDERS = {
		CROSS + Vector3.new(40, 0, 95),
		CROSS + Vector3.new(-30, 0, -100),
		RUINS + polar(150, 200),
		lakeEdge(150, 95),
		GATE + Vector3.new(-20, 0, 115),
		GATE + Vector3.new(-20, 0, -115),
		polar(998, -4),
		polar(1238, 30),
		polar(1215, -32),
		polar(690, 37),
	}
	for _, p in ELDERS do
		if inForestWedge(p.X, p.Z, 40) and distToPath(p) > 30 and not inClearing(p, 10) then
			local sc = RNG:NextNumber(1.55, 1.75)
			local m = tree("BroadTree", p, sc, crownR("BroadTree", sc) * 0.8)
			if m then
				m:SetAttribute("Elder", true)
			end
		end
	end
	-- 2. Willows along the lake shore (leave the path end and the cave mouth open)
	local willowKind = have("EnchantedWillow")
	willowKind = if willowKind == "BroadTree" then "Willow" else willowKind
	for deg = 0, 359, 9 do
		local p = lakeEdge(deg + RNG:NextNumber(-4, 4), RNG:NextNumber(14, 40))
		if distToPath(p) > 16 and (p - cavePos).Magnitude > 55 and inForestWedge(p.X, p.Z, 20) then
			local sc = RNG:NextNumber(0.85, 1.2)
			tree(willowKind, p, sc, crownR(willowKind, sc) * 0.8)
		end
	end
	-- 3. The forest itself: Poisson-disc darts. A low-frequency stand field decides where trees grow
	-- (dense stands, thinning edges, open meadows on purpose); species grow in patches like real woods.
	local function speciesAt(p: Vector3): string
		local v = math.noise(p.X / 320, p.Z / 320, 11.3) + RNG:NextNumber(-0.12, 0.12)
		if v < -0.22 then
			return have("Rootspire")
		elseif v > 0.22 then
			return have("Shadewarden")
		end
		return "BroadTree"
	end
	-- Forest rework 2026-12-20 (old-map look): dense and enclosed, crowns overlap, few meadows
	local function stand(p: Vector3): number
		local g = groveDensity(p.X, p.Z)
		local edge = math.clamp((p.Magnitude - 380) / 160, 0.45, 1) -- a little thinner close to the hub
		return math.clamp((g + 0.25) / 0.45, 0, 1) * edge
	end
	for _ = 1, 110000 do
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(p.X, p.Z, 25) and RNG:NextNumber() < stand(p) then
			local kind = speciesAt(p)
			local sc = RNG:NextNumber(0.85, 1.2) * (if RNG:NextNumber() < 0.08 then 1.25 else 1)
			local cr = crownR(kind, sc)
			-- crowns may overhang a path a little, never fill a clearing
			if distToPath(p) > cr * 0.45 + 8 and not inClearing(p, cr * 0.5) then
				tree(kind, p, sc, cr * 0.4)
			end
		end
	end
	task.wait()
	-- 4. Young understory trees: in the gaps of the stands, never under a crown
	local young = 0
	for _ = 1, 20000 do
		if young >= 480 then
			break
		end
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if
			inForestWedge(p.X, p.Z, 15)
			and stand(p) > 0.1
			and not inClearing(p, 5)
			and distToPath(p) > 12
			and p.Magnitude > 450
		then
			local kind = have("Starbloom")
			local sc = RNG:NextNumber(0.45, 0.65)
			if tree(kind, p, sc, crownR(kind, sc) * 0.8) then
				young += 1
			end
		end
	end
	task.wait()

	local food = folder("GoldenAppleTrees", forest)
	for _, c in APPLE_CLEARINGS do
		for k = 0, 2 do
			local p = c + polar(RNG:NextNumber(14, 26), k * 120 + RNG:NextNumber(-20, 20))
			local m = placeProp(
				"GoldenAppleTree",
				CFrame.new(p.X, forestHeight(p.X, p.Z), p.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
				RNG:NextNumber(0.9, 1.1),
				food
			)
			m:SetAttribute("GatherNode", "GoldenApple")
		end
	end

	-- Undergrowth and floor props
	local function scatter(
		kind: string,
		n: number,
		attempts: number,
		minScale: number,
		maxScale: number,
		accept: (Vector3) -> boolean,
		into: Instance
	): { Model }
		local out = {}
		for _ = 1, attempts do
			if #out >= n then
				break
			end
			local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
			if
				inForestWedge(p.X, p.Z, 12)
				and distToPath(p) > 9
				and lakeDist(p) > 8
				and (p - GROVE).Magnitude > GROVE_R + 10
				and accept(p)
			then
				table.insert(
					out,
					placeProp(
						kind,
						CFrame.new(p.X, forestHeight(p.X, p.Z), p.Z)
							* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
						RNG:NextNumber(minScale, maxScale),
						into
					)
				)
				if #out % 50 == 0 then
					task.wait()
				end
			end
		end
		return out
	end
	local function deep(p: Vector3): boolean
		return groveDensity(p.X, p.Z) > 0.3 and not inClearing(p, 0)
	end
	local function groveEdge(p: Vector3): boolean
		local g = groveDensity(p.X, p.Z)
		return (g > 0.12 and g < 0.45) or distToPath(p) < 30
	end
	scatter("Fern", 2600, 40000, 0.8, 1.8, function(p)
		return deep(p) or groveEdge(p)
	end, props)
	scatter("Bush", 1400, 30000, 0.7, 1.5, function(p)
		return groveEdge(p) or RNG:NextNumber() < 0.5
	end, props)
	scatter("LogMossy", 140, 8000, 0.9, 1.8, deep, props)
	scatter("RockLarge", 110, 4000, 0.5, 1.5, function(p)
		return not inClearing(p, 0) or RNG:NextNumber() < 0.2
	end, props)
	for deg = 0, 359, 23 do
		local p = lakeEdge(deg + RNG:NextNumber(-6, 6), RNG:NextNumber(2, 10))
		if distToPath(p) > 14 then
			placeProp(
				"RockLarge",
				CFrame.new(p.X, -0.5, p.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
				RNG:NextNumber(0.3, 0.7),
				props
			)
		end
	end
	local hazards = folder("ToxicMushrooms", forest)
	for _, m in
		scatter("ToxicMushroom", 24, 4000, 0.8, 1.3, function(p)
			return deep(p) and (p - Vector3.new(BRIDGE_X, 0, 0)).Magnitude > 190 -- none at the entrance
		end, hazards)
	do
		m:SetAttribute("Hazard", "ToxicGas")
	end
	task.wait()

	-- Glow mushrooms clustered at the roots of ~35% of the trees (1 in 6 carries a light)
	local SHROOM_COLORS = {
		Color3.fromRGB(110, 230, 255),
		Color3.fromRGB(255, 130, 190),
		Color3.fromRGB(255, 205, 100),
		Color3.fromRGB(200, 235, 255),
		Color3.fromRGB(176, 110, 255),
	}
	local shrooms = folder("Mushrooms", forest)
	local count = 0
	for i, t in placedTrees do
		if RNG:NextNumber() < 0.35 then
			local p0 = t[1] :: Vector3
			local sc = t[2] :: number
			local ang = RNG:NextNumber(0, 6.28)
			for _ = 1, RNG:NextInteger(3, 6) do
				local a = ang + RNG:NextNumber(-0.6, 0.6)
				local d = 6.5 * sc + RNG:NextNumber(0, 6)
				local p = p0 + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				local y = forestHeight(p.X, p.Z)
				local h = RNG:NextNumber(1.5, 4)
				part({
					Name = "Stem",
					Size = Vector3.new(0.25 * h + 0.2, h, 0.25 * h + 0.2),
					Position = Vector3.new(p.X, y + h / 2, p.Z),
					Color = Color3.fromRGB(235, 220, 245),
					CanCollide = false,
					CastShadow = false,
				}, shrooms)
				local capColor = SHROOM_COLORS[RNG:NextInteger(1, #SHROOM_COLORS)]
				local cap = part({
					Name = "Cap",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(1.4 * h, 0.6 * h, 1.4 * h),
					Position = Vector3.new(p.X, y + h, p.Z),
					Color = capColor,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CastShadow = false,
				}, shrooms)
				count += 1
				if count % 2 == 0 then
					local l = Instance.new("PointLight")
					l.Color = capColor
					l.Range = 10
					l.Brightness = 1
					l.Parent = cap
				end
			end
		end
		if i % 100 == 0 then
			task.wait()
		end
	end

	-- Sun shafts through the canopy gaps (camera-facing beams, angled along the sun)
	local shafts = folder("LightShafts", forest)
	local holder = part({
		Name = "ShaftAnchor",
		Size = Vector3.one,
		Position = Vector3.zero,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, shafts)
	local sun = game:GetService("Lighting"):GetSunDirection()
	if sun.Y < 0.35 then
		sun = Vector3.new(sun.X, 0.35, sun.Z).Unit
	end
	local function shaft(p: Vector3, w: number)
		local y = forestHeight(p.X, p.Z)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(p.X, y, p.Z)
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(p.X, y, p.Z) + sun * (115 / sun.Y)
		a1.Parent = holder
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = w * 0.8
		b.Width1 = w
		b.FaceCamera = true
		b.Segments = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170))
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0.7),
			NumberSequenceKeypoint.new(0.75, 0.76),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.Parent = holder
	end
	local nShafts = 0
	for _ = 1, 4000 do
		if nShafts >= 110 then
			break
		end
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(p.X, p.Z, 30) and deep(p) and p.Magnitude > 450 then
			shaft(p, RNG:NextNumber(10, 20))
			nShafts += 1
		end
	end
	for _, c in CLEARINGS do
		local q = c[1] :: Vector3
		if q ~= LAKE then
			for _ = 1, 2 do
				shaft(
					q + polar(RNG:NextNumber(0, (c[2] :: number) * 0.5), RNG:NextNumber(0, 360)),
					RNG:NextNumber(16, 26)
				)
			end
		end
	end

	-- Ambience: fireflies under the canopy, rune sparkles at ruins and grove, mist on the lake
	local fx = folder("Ambience", forest)
	local function emitter(p: Vector3, size: Vector3, kind: string)
		local box = part({
			Name = kind,
			Size = size,
			Position = p,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}, fx)
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box
		e.LightInfluence = 0
		if kind == "Fireflies" then
			e.Rate = 4
			e.Lifetime = NumberRange.new(4, 8)
			e.Speed = NumberRange.new(0.3, 1)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Size = NumberSequence.new(0.35)
			e.Color = ColorSequence.new(Color3.fromRGB(230, 255, 140))
			e.LightEmission = 1
			e.Brightness = 6
			e.Acceleration = Vector3.new(0, 0.2, 0)
		elseif kind == "Sparkles" then
			e.Rate = 5
			e.Lifetime = NumberRange.new(3, 6)
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Size = NumberSequence.new(0.5)
			e.Color = ColorSequence.new(Color3.fromRGB(190, 130, 255))
			e.LightEmission = 1
			e.Brightness = 3
			e.Acceleration = Vector3.new(0, 0.6, 0)
		else -- Mist
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Rate = 5
			e.Lifetime = NumberRange.new(10, 14)
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(180, 10)
			e.Size = NumberSequence.new(24)
			e.Color = ColorSequence.new(Color3.fromRGB(222, 212, 242))
			e.LightEmission = 0.2
			e.LightInfluence = 1
			e.RotSpeed = NumberRange.new(-5, 5)
		end
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, if kind == "Mist" then 0.85 else 0),
			NumberSequenceKeypoint.new(0.8, if kind == "Mist" then 0.85 else 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = box
	end
	local nFlies = 0
	for _ = 1, 3000 do
		if nFlies >= 240 then
			break
		end
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(p.X, p.Z, 30) and (deep(p) or groveEdge(p)) then
			emitter(Vector3.new(p.X, forestHeight(p.X, p.Z) + 7, p.Z), Vector3.new(60, 10, 60), "Fireflies")
			nFlies += 1
		end
	end
	emitter(RUINS + Vector3.new(0, 8, 0), Vector3.new(140, 10, 140), "Sparkles")
	emitter(
		Vector3.new(GROVE.X, forestHeight(GROVE.X, GROVE.Z) + 8, GROVE.Z),
		Vector3.new(160, 12, 160),
		"Sparkles"
	)
	emitter(LAKE + Vector3.new(0, 2, 0), Vector3.new(LAKE_R * 2.4, 2, LAKE_R * 2.4), "Mist")

	-- Lotus floating on the lake (surface y = 0)
	for _ = 1, 80 do
		local a = RNG:NextNumber(0, 6.28)
		local r = RNG:NextNumber(15, lakeR(math.deg(a)) - 15)
		placeProp(
			"Lotus",
			CFrame.new(LAKE.X + math.cos(a) * r, -0.3, LAKE.Z + math.sin(a) * r)
				* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			RNG:NextNumber(0.7, 1.4),
			props
		)
	end
	-- Hidden lake cave entrance on the far shore, facing the lake (subregion POI)
	local cy = forestHeight(cavePos.X, cavePos.Z)
	local cave = placeProp(
		"CaveEntrance",
		CFrame.lookAt(Vector3.new(cavePos.X, cy, cavePos.Z), Vector3.new(LAKE.X, cy, LAKE.Z)),
		1,
		forest
	)
	cave:SetAttribute("POI", "HiddenLakeCave")
	-- Tier 1 secret chest tucked behind the ruins
	local chestPos = RUINS + polar(95, -60)
	local chest = placeProp(
		"ChestT1",
		CFrame.new(chestPos.X, forestHeight(chestPos.X, chestPos.Z), chestPos.Z)
			* CFrame.Angles(0, math.rad(120), 0),
		1,
		forest
	)
	chest:SetAttribute("ChestTier", 1)
	-- Ruins: a small cluster of rune arches plus 3 lone arches elsewhere
	local ruins = folder("Ruins", forest)
	for i = 0, 2 do -- 2026-12-20: few, half-sunk and overgrown (no man-made look)
		local p = RUINS + polar(RNG:NextNumber(20, 70), i * 120 + RNG:NextNumber(-15, 15))
		placeProp(
			"RuneArch",
			CFrame.new(p.X, forestHeight(p.X, p.Z) - 3, p.Z)
				* CFrame.Angles(
					RNG:NextNumber(-0.12, 0.12),
					RNG:NextNumber(0, 6.28),
					RNG:NextNumber(-0.12, 0.12)
				),
			1,
			ruins
		)
	end
	-- Guardian grove: boss arena ring with a west-facing gate
	local grove = folder("GuardianGrove", forest)
	local gy = forestHeight(GROVE.X, GROVE.Z)
	for i = 0, 23 do
		if i ~= 12 then
			local p = GROVE + polar(GROVE_R, i * 15)
			part({
				Name = "ArenaStone",
				Size = Vector3.new(8, RNG:NextNumber(14, 24), 8),
				Position = Vector3.new(p.X, gy + 6, p.Z),
				Color = Color3.fromRGB(112, 108, 120),
				Material = Enum.Material.Slate,
			}, grove)
		end
	end
	part({
		Name = "BossGate",
		Size = Vector3.new(2, 20, 30),
		Position = Vector3.new(GROVE.X - GROVE_R, gy + 10, GROVE.Z),
		Color = Color3.fromRGB(170, 110, 255),
		Material = Enum.Material.ForceField,
		CanCollide = false,
		Transparency = 0.4,
	}, grove)
	-- Discovery zones for the three subregions
	local discovery = folder("DiscoveryZones", forest)
	for _, z in
		{
			{ "Subregion_Lake", LAKE, LAKE_R * 2 + 200 },
			{ "Subregion_Ruins", RUINS, 300 },
			{ "Subregion_GuardianGrove", GROVE, GROVE_R * 2 + 120 },
		}
	do
		local c = z[2] :: Vector3
		local s = z[3] :: number
		part({
			Name = z[1],
			Size = Vector3.new(s, 60, s),
			Position = c + Vector3.new(0, 20, 0),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = true,
		}, discovery)
	end
	-- Creature spawn points (radius deg): species from the Creature Database
	local spawns = folder("SpawnPoints", forest)
	local plan = {
		{ "ef_gigantic_rabbit", 480, 15 },
		{ "ef_gigantic_rabbit", 525, -28 },
		{ "ef_gigantic_rabbit", 682, 34 },
		{ "ef_star_deer", 660, 8 },
		{ "ef_star_deer", 892, -12 },
		{ "ef_star_deer", 1050, 30 },
		{ "ef_witch_frog", 765, 32 },
		{ "ef_witch_frog", 892, 20 },
		{ "ef_foxcat", 998, -25 },
		{ "ef_foxcat", 1208, 12 },
		{ "ef_mutated_tail_squirrel", 600, 38 },
		{ "ef_mutated_tail_squirrel", 1155, -36 },
		{ "ef_prancy", 840, -38 },
		{ "ef_prancy", 1312, 30 },
		{ "ef_golden_barn_owl", 1342, 18 },
		{ "ef_rune_bear", 735, -32 },
	}
	for i, s in plan do
		local p = polar(s[2] :: number, s[3] :: number)
		local marker = part({
			Name = "Spawn_" .. i,
			Size = Vector3.new(6, 0.4, 6),
			Position = Vector3.new(p.X, forestHeight(p.X, p.Z) + 0.3, p.Z),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, spawns)
		marker:SetAttribute("SpeciesPool", s[1])
	end
end

-- Glow pass (EnchantedForestReference1): violet root light, glyph standing stones, lake glow, dock lantern, motes
function Blockout.glow(world: Instance)
	local forest = world:FindFirstChild("EnchantedForest") :: Instance
	local glow = folder("Glow", forest)
	local VIOLET = Color3.fromRGB(176, 110, 255)
	local function anchor(p: Vector3, name: string): Part
		return part({
			Name = name,
			Size = Vector3.one,
			Position = p,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}, glow)
	end
	local function light(p: BasePart, color: Color3, range: number, brightness: number)
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Parent = p
	end
	-- Light pooling at the roots of a third of the trees (all elders): warm amber or teal, not violet
	local ROOT_COLORS = { Color3.fromRGB(255, 190, 120), Color3.fromRGB(110, 220, 230) }
	local trees = forest:FindFirstChild("Trees")
	if trees then
		for i, m in trees:GetChildren() do
			local tc = m:FindFirstChild("TrunkCollider")
			if tc and tc:IsA("BasePart") and (m:GetAttribute("Elder") or RNG:NextNumber() < 0.3) then
				local base = tc.Position - Vector3.new(0, tc.Size.X / 2 - 4, 0)
				light(
					anchor(base, "RootGlow"),
					ROOT_COLORS[RNG:NextInteger(1, #ROOT_COLORS)],
					if m:GetAttribute("Elder") then 40 else 22,
					2
				)
			end
			if i % 100 == 0 then
				task.wait()
			end
		end
	end
	-- Rune standing stones with glowing glyphs (placeholder until the owner's prop sheet)
	local stones = folder("RuneStones", forest)
	local function monolith(p: Vector3, h: number)
		local y = forestHeight(p.X, p.Z)
		local cf = CFrame.new(p.X, y + h / 2 - 1, p.Z)
			* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0)
			* CFrame.Angles(RNG:NextNumber(-0.06, 0.06), 0, RNG:NextNumber(-0.06, 0.06))
		local m = Instance.new("Model")
		m.Name = "RuneStone"
		placeholder(m)
		part({
			Name = "Stone",
			Size = Vector3.new(h * 0.38, h, h * 0.22),
			CFrame = cf,
			Color = Color3.fromRGB(118, 108, 140),
			Material = Enum.Material.Slate,
		}, m)
		for _, side in { 1, -1 } do
			local face = h * 0.11 + 0.05
			local g = part({
				Name = "Glyph",
				Size = Vector3.new(h * 0.21, h * 0.21, 0.2),
				CFrame = cf * CFrame.new(0, h * 0.14, side * face) * CFrame.Angles(0, 0, math.rad(45)),
				Color = VIOLET,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			}, m)
			part({
				Name = "GlyphCore",
				Size = Vector3.new(h * 0.1, h * 0.1, 0.3),
				CFrame = cf * CFrame.new(0, h * 0.14, side * face) * CFrame.Angles(0, 0, math.rad(45)),
				Color = Color3.fromRGB(60, 40, 90),
				CanCollide = false,
				CastShadow = false,
			}, m)
			part({
				Name = "GlyphLine",
				Size = Vector3.new(h * 0.025, h * 0.34, 0.2),
				CFrame = cf * CFrame.new(0, -h * 0.16, side * face),
				Color = VIOLET,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			}, m)
			if side == 1 then
				light(g, VIOLET, h * 1.4, 3)
			end
		end
		m.Parent = stones
	end
	for k = 0, 3 do
		monolith(
			RUINS + polar(RNG:NextNumber(85, 105), k * 90 + RNG:NextNumber(-10, 10)),
			RNG:NextNumber(12, 22)
		)
	end
	for k = 0, 2 do
		monolith(GATE + Vector3.new(-k * 45, 0, 30), RNG:NextNumber(16, 24))
		monolith(GATE + Vector3.new(-k * 45, 0, -30), RNG:NextNumber(16, 24))
	end
	-- Lake (2026-12-20: ancient and overgrown, nothing built): soft blue glow at the water's edge and a fallen
	-- giant trunk reaching into the water where the path arrives, moss and glowing fungi on it
	for deg = 0, 359, 45 do
		light(
			anchor(lakeEdge(deg, -10) + Vector3.new(0, 2, 0), "LakeGlow"),
			Color3.fromRGB(90, 170, 255),
			36,
			1.5
		)
	end
	local dir = (CROSS - LAKE).Unit
	local log = Instance.new("Model")
	log.Name = "FallenTrunk"
	placeholder(log)
	local dang = math.deg(math.atan2(dir.Z, dir.X))
	local d0 = lakeEdge(dang, 22)
	local d1 = lakeEdge(dang, -30)
	local len = (d0 - d1).Magnitude
	local mid = (d0 + d1) / 2
	local axis = CFrame.lookAt(mid + Vector3.new(0, 1.4, 0), d1 + Vector3.new(0, 0.2, 0))
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len, 6, 6),
		CFrame = axis * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(86, 62, 48),
		Material = Enum.Material.Wood,
	}, log)
	-- root plate at the shore end
	for k = 0, 5 do
		local a = k * 60 + RNG:NextNumber(-15, 15)
		part({
			Name = "Root",
			Size = Vector3.new(1.6, 1.6, RNG:NextNumber(7, 11)),
			CFrame = CFrame.new(d0 + Vector3.new(0, 2, 0))
				* CFrame.lookAt(Vector3.zero, -dir)
				* CFrame.Angles(math.rad(a), 0, 0)
				* CFrame.Angles(math.rad(55), 0, 0)
				* CFrame.new(0, 0, -4),
			Color = Color3.fromRGB(78, 56, 44),
			Material = Enum.Material.Wood,
		}, log)
	end
	-- moss along the top and glowing shelf fungi on the sides
	for t = 0.08, 0.92, 0.12 do
		local c = axis * CFrame.new(0, 2.9, -len / 2 + t * len)
		part({
			Name = "Moss",
			Size = Vector3.new(RNG:NextNumber(3, 4.6), 0.5, RNG:NextNumber(3, 6)),
			CFrame = c,
			Color = Color3.fromRGB(70, 110, 55),
			Material = Enum.Material.Grass,
			CanCollide = false,
		}, log)
		if RNG:NextNumber() < 0.6 then
			local side = if RNG:NextNumber() < 0.5 then 1 else -1
			local f = part({
				Name = "Fungus",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.4, 2.2, 2.2),
				CFrame = axis
					* CFrame.new(side * 3, RNG:NextNumber(-1, 1), -len / 2 + t * len)
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(120, 230, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			}, log)
			if t > 0.4 and t < 0.6 then
				light(f, Color3.fromRGB(120, 220, 255), 18, 1.2)
			end
		end
	end
	log.Parent = forest
	-- Floating glow motes everywhere in the forest (violet and gold)
	-- Hanging glow pods under the crowns (cyan and violet), one light per tree
	local CYAN = Color3.fromRGB(110, 232, 255)
	local pods = folder("GlowPods", forest)
	if trees then
		for i, m in trees:GetChildren() do
			local tc = m:FindFirstChild("TrunkCollider")
			if m:IsA("Model") and tc and tc:IsA("BasePart") and RNG:NextNumber() < 0.55 then
				local _, sz = m:GetBoundingBox()
				local ground = tc.Position.Y - tc.Size.X / 2
				local col = if RNG:NextNumber() < 0.6 then CYAN else Color3.fromRGB(255, 205, 110)
				local first: BasePart? = nil
				for _ = 1, RNG:NextInteger(2, 4) do
					local a = RNG:NextNumber(0, 6.28)
					local r = sz.X * RNG:NextNumber(0.12, 0.35)
					local top = ground + sz.Y * RNG:NextNumber(0.45, 0.55)
					local len = RNG:NextNumber(4, 12)
					local x, z = tc.Position.X + math.cos(a) * r, tc.Position.Z + math.sin(a) * r
					part({
						Name = "Vine",
						Size = Vector3.new(0.18, len, 0.18),
						Position = Vector3.new(x, top - len / 2, z),
						Color = Color3.fromRGB(40, 70, 60),
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
					}, pods)
					local d = RNG:NextNumber(1, 2.2)
					local pod = part({
						Name = "Pod",
						Shape = Enum.PartType.Ball,
						Size = Vector3.new(d, d * 1.3, d),
						Position = Vector3.new(x, top - len - d * 0.5, z),
						Color = col,
						Material = Enum.Material.Neon,
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
					}, pods)
					first = first or pod
				end
				if first then
					light(first, col, 26, 1.6)
				end
			end
			if i % 80 == 0 then
				task.wait()
			end
		end
	end
	-- Glowing flower beds on the forest floor
	local flowers = folder("GlowFlowers", forest)
	local FLOWER = {
		Color3.fromRGB(150, 110, 255),
		Color3.fromRGB(110, 200, 255),
		Color3.fromRGB(255, 140, 230),
		Color3.fromRGB(255, 205, 100),
		Color3.fromRGB(255, 120, 110),
	}
	local beds = 0
	for _ = 1, 3000 do
		if beds >= 170 then
			break
		end
		local c = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(c.X, c.Z, 15) and distToPath(c) > 8 and lakeDist(c) > 4 then
			beds += 1
			local col = FLOWER[RNG:NextInteger(1, #FLOWER)]
			local firstF: BasePart? = nil
			for _ = 1, RNG:NextInteger(6, 12) do
				local p = c + Vector3.new(RNG:NextNumber(-7, 7), 0, RNG:NextNumber(-7, 7))
				local y = forestHeight(p.X, p.Z)
				local h = RNG:NextNumber(0.6, 1.6)
				part({
					Name = "Stem",
					Size = Vector3.new(0.12, h, 0.12),
					Position = Vector3.new(p.X, y + h / 2, p.Z),
					Color = Color3.fromRGB(60, 110, 80),
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					CastShadow = false,
				}, flowers)
				local f = part({
					Name = "Bloom",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(0.7, 0.45, 0.7),
					Position = Vector3.new(p.X, y + h, p.Z),
					Color = col,
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					CastShadow = false,
				}, flowers)
				firstF = firstF or f
			end
			if firstF and beds % 3 == 0 then
				light(firstF, col, 14, 1.2)
			end
			if beds % 30 == 0 then
				task.wait()
			end
		end
	end
	-- Lotus glow on the lake
	local propsF = forest:FindFirstChild("Props")
	if propsF then
		for _, m in propsF:GetChildren() do
			if m:IsA("Model") and m.Name == "Lotus" then
				light(
					anchor(m:GetPivot().Position + Vector3.new(0, 1.5, 0), "LotusGlow"),
					Color3.fromRGB(255, 150, 230),
					12,
					1.5
				)
			end
		end
	end
	for k = 1, 140 do
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(p.X, p.Z, 30) then
			local box = anchor(Vector3.new(p.X, forestHeight(p.X, p.Z) + 14, p.Z), "Motes")
			box.Size = Vector3.new(80, 24, 80)
			local e = Instance.new("ParticleEmitter")
			e.Shape = Enum.ParticleEmitterShape.Box
			e.Rate = 3
			e.Lifetime = NumberRange.new(5, 9)
			e.Speed = NumberRange.new(0.2, 0.8)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(0.5, 0.45),
				NumberSequenceKeypoint.new(1, 0.2),
			})
			e.Color = ColorSequence.new(
				if k % 3 == 0 then Color3.fromRGB(196, 140, 255) else Color3.fromRGB(255, 214, 140)
			)
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Brightness = 5
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0),
				NumberSequenceKeypoint.new(0.75, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			e.Parent = box
		end
	end
end

-- Pass 7 (owner prop sheets 2026-12-18): swap placeholders for library props, mix tree species
-- (elders stay BroadTree: the canopy roof),
-- cliff ridge with a waterfall behind the forest. Every swap is skipped when its prop is missing.
function Blockout.dress(world: Instance)
	local forest = world:FindFirstChild("EnchantedForest") :: Instance
	local VIOLET = Color3.fromRGB(176, 110, 255)
	local FLOWER =
		{ Color3.fromRGB(150, 110, 255), Color3.fromRGB(110, 200, 255), Color3.fromRGB(255, 140, 230) }
	local function has(kind: string): boolean
		return libraryModel(kind) ~= nil
	end
	local function nominal(kind: string): number
		return ((libraryModel(kind) :: Model):GetAttribute("NominalHeight") :: number?) or 40
	end
	local function lightIn(m: Model, color: Color3, range: number, brightness: number)
		local p = m:FindFirstChildWhichIsA("BasePart", true)
		if p then
			local l = Instance.new("PointLight")
			l.Color = color
			l.Range = range
			l.Brightness = brightness
			l.Parent = p
		end
	end
	local function at(kind: string, p: Vector3, y: number, scale: number, into: Instance): Model
		return placeProp(
			kind,
			CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			scale,
			into
		)
	end
	local function replaceFolder(name: string): Folder
		local old = forest:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		return folder(name, forest)
	end

	-- 1. Tree species: willows -> Moonweaver, young trees -> Starbloom, the rest mixed
	local trees = forest:FindFirstChild("Trees") :: Instance
	local MIX = { { "BroadTree", 0.35 }, { "Starbloom", 0.2 }, { "Shadewarden", 0.2 }, { "Rootspire", 0.25 } }
	local function pick(): string
		local r = RNG:NextNumber()
		for _, t in MIX do
			r -= t[2] :: number
			if r <= 0 then
				return t[1] :: string
			end
		end
		return "BroadTree"
	end
	for i, m in trees:GetChildren() do
		local tc = m:FindFirstChild("TrunkCollider")
		if m:IsA("Model") and tc and tc:IsA("BasePart") and m.Name == "Willow" then
			local _, sz = m:GetBoundingBox()
			local scale = sz.Y / (if m.Name == "Willow" then 75 else 110)
			local kind = if m.Name == "Willow"
				then "Moonweaver"
				elseif m:GetAttribute("Elder") then "BroadTree"
				elseif scale < 0.6 then "Starbloom"
				else pick()
			if kind ~= m.Name and has(kind) then
				local base = Vector3.new(tc.Position.X, tc.Position.Y - tc.Size.X / 2, tc.Position.Z)
				local n = at(kind, base, base.Y, scale, trees)
				if m:GetAttribute("Elder") then
					n:SetAttribute("Elder", true)
				end
				m:Destroy()
			end
		end
		if i % 40 == 0 then
			task.wait()
		end
	end

	-- 2. Crystal mushroom clusters at the roots of half the trees (every 2nd carries a light)
	if has("CrystalMushroom") then
		local f = replaceFolder("Mushrooms")
		local n = 0
		for i, m in trees:GetChildren() do
			local tc = m:FindFirstChild("TrunkCollider")
			if tc and tc:IsA("BasePart") and RNG:NextNumber() < 0.5 then
				for _ = 1, RNG:NextInteger(1, 3) do
					local a = RNG:NextNumber(0, 6.28)
					local r = tc.Size.Y / 2 + RNG:NextNumber(2, 7)
					local p = tc.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
					local mm = at("CrystalMushroom", p, forestHeight(p.X, p.Z), RNG:NextNumber(0.6, 1.4), f)
					n += 1
					if n % 2 == 0 then
						lightIn(mm, if n % 4 == 0 then VIOLET else Color3.fromRGB(110, 220, 255), 16, 1.5)
					end
				end
			end
			if i % 40 == 0 then
				task.wait()
			end
		end
	end

	-- 3. Glowing flower clumps on the forest floor (every 3rd carries a light)
	if has("GlowFlowers") then
		local f = replaceFolder("GlowFlowers")
		local n = 0
		for _ = 1, 4000 do
			if n >= 260 then
				break
			end
			local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
			if inForestWedge(p.X, p.Z, 15) and distToPath(p) > 7 and lakeDist(p) > 4 then
				local m = at("GlowFlowers", p, forestHeight(p.X, p.Z), RNG:NextNumber(0.7, 1.6), f)
				n += 1
				if n % 3 == 0 then
					lightIn(m, FLOWER[RNG:NextInteger(1, #FLOWER)], 14, 1.2)
				end
				if n % 50 == 0 then
					task.wait()
				end
			end
		end
	end

	-- 4. Hanging vines (2026-12-20, old-map look): teal strands curtain the crowns of the bigger trees; a few
	-- carry a soft cyan glow tip. No lights (performance). (Glow pods stay Soul-Seed-only, dan 2026-12-19.)
	do
		local vines = replaceFolder("Vines")
		local STRAND =
			{ Color3.fromRGB(60, 120, 100), Color3.fromRGB(70, 140, 120), Color3.fromRGB(50, 100, 90) }
		for i, m in trees:GetChildren() do
			local tc = m:FindFirstChild("TrunkCollider")
			if
				m:IsA("Model")
				and tc
				and tc:IsA("BasePart")
				and m.Name ~= "Starbloom"
				and RNG:NextNumber() < 0.6
			then
				local _, sz = m:GetBoundingBox()
				local ground = tc.Position.Y - tc.Size.X / 2
				for _ = 1, RNG:NextInteger(5, 10) do
					local a = RNG:NextNumber(0, 6.28)
					local r = sz.X * RNG:NextNumber(0.15, 0.42)
					local top = ground + sz.Y * RNG:NextNumber(0.5, 0.7)
					local len = RNG:NextNumber(6, math.max(8, sz.Y * 0.45))
					local x, z = tc.Position.X + math.cos(a) * r, tc.Position.Z + math.sin(a) * r
					part({
						Name = "Vine",
						Size = Vector3.new(0.22, len, 0.22),
						CFrame = CFrame.new(x, top - len / 2, z)
							* CFrame.Angles(RNG:NextNumber(-0.05, 0.05), 0, RNG:NextNumber(-0.05, 0.05)),
						Color = STRAND[RNG:NextInteger(1, #STRAND)],
						Material = Enum.Material.Grass,
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
					}, vines)
					if RNG:NextNumber() < 0.18 then
						part({
							Name = "VineGlow",
							Shape = Enum.PartType.Ball,
							Size = Vector3.new(0.5, 0.7, 0.5),
							Position = Vector3.new(x, top - len - 0.3, z),
							Color = Color3.fromRGB(130, 235, 255),
							Material = Enum.Material.Neon,
							CanCollide = false,
							CanQuery = false,
							CanTouch = false,
							CastShadow = false,
						}, vines)
					end
				end
			end
			if i % 60 == 0 then
				task.wait()
			end
		end
	end

	-- 5. Rune standing stones replace the placeholder monoliths (same spots)
	local stones = forest:FindFirstChild("RuneStones")
	if stones and has("RuneStone") then
		local spots = {}
		for _, m in stones:GetChildren() do
			local s = m:FindFirstChild("Stone")
			if s and s:IsA("BasePart") then
				table.insert(spots, { s.Position - Vector3.new(0, s.Size.Y / 2, 0), s.Size.Y })
			end
		end
		local f = replaceFolder("RuneStones")
		for _, sp in spots do
			local p = sp[1] :: Vector3
			local m = at("RuneStone", p, forestHeight(p.X, p.Z), (sp[2] :: number) / nominal("RuneStone"), f)
			lightIn(m, Color3.fromRGB(110, 220, 230), 22, 2)
		end
	end

	-- 6. Guardian shrine at the centre of the boss arena, facing the west gate
	if has("GuardianShrine") then
		local gy = forestHeight(GROVE.X, GROVE.Z)
		local shrine = placeProp(
			"GuardianShrine",
			CFrame.lookAt(Vector3.new(GROVE.X, gy, GROVE.Z), Vector3.new(GROVE.X - 100, gy, GROVE.Z)),
			1,
			forest
		)
		shrine:SetAttribute("POI", "GuardianShrine")
		lightIn(shrine, VIOLET, 50, 2.5)
	end
	-- Arena ring: placeholder slate pillars become rune standing stones facing the shrine
	local grove = forest:FindFirstChild("GuardianGrove")
	if grove and has("RuneStone") then
		for _, p in grove:GetChildren() do
			if p.Name == "ArenaStone" and p:IsA("BasePart") then
				local base = Vector3.new(p.Position.X, p.Position.Y - p.Size.Y / 2, p.Position.Z)
				local cf = CFrame.lookAt(base, Vector3.new(GROVE.X, base.Y, GROVE.Z))
				local m = placeProp("RuneStone", cf, p.Size.Y / nominal("RuneStone"), grove)
				m.Name = "ArenaStone"
				p:Destroy()
			end
		end
	end

	-- 7. Lake (2026-12-20: nothing built; the fallen trunk from glow() is the way onto the water):
	-- thick cattails along the shore, lily pads on the water
	local dir = (CROSS - LAKE).Unit
	local dockPos = lakeEdge(math.deg(math.atan2(dir.Z, dir.X)), -8)
	local shore = folder("LakeShore", forest)
	if has("Cattails") then
		for deg = 0, 359, 4 do
			local p = lakeEdge(deg + RNG:NextNumber(-3, 3), RNG:NextNumber(-5, 6))
			if (p - dockPos).Magnitude > 22 and distToPath(p) > 10 then
				at("Cattails", p, -0.5, RNG:NextNumber(0.8, 1.4), shore)
			end
		end
	end
	if has("LilyPads") then
		for _ = 1, 70 do
			local a = RNG:NextNumber(0, 360)
			local p = LAKE + polar(RNG:NextNumber(20, lakeR(a) - 14), a)
			if (p - dockPos).Magnitude > 20 then
				at("LilyPads", p, -0.4, RNG:NextNumber(0.8, 1.6), shore)
			end
		end
	end
	task.wait()

	-- 8. Cliff ridge along the outer edge of the forest, with a waterfall into a glowing pool
	local cliffR = INNER_R - 30
	local heights: { [number]: number } = {}
	for k = -28, 28 do
		local deg = k * 1.5
		local h = 75 + math.noise(deg / 9, 3.3) * 45 + math.noise(deg / 3, 7.1) * 10
		heights[k] = h
		local p = polar(cliffR + 40 + math.noise(deg / 4, 1.7) * 18, deg)
		local cf = CFrame.new(p.X, h / 2 - 12, p.Z) * CFrame.Angles(0, -math.rad(deg), 0)
		Terrain:FillBlock(cf, Vector3.new(80, h + 24, 52), Enum.Material.Rock)
		Terrain:FillBlock(
			CFrame.new(p.X, h - 12, p.Z) * CFrame.Angles(0, -math.rad(deg), 0),
			Vector3.new(86, 5, 56),
			Enum.Material.LeafyGrass
		)
		if k % 8 == 0 then
			task.wait()
		end
	end
	Terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(92, 86, 80))
	-- Boulders along the cliff foot break up the wall
	if has("RockLarge") then
		local rocks = folder("CliffRocks", forest)
		for deg = -42, 42, 2.2 do
			local p = polar(cliffR - RNG:NextNumber(2, 16), deg + RNG:NextNumber(-0.8, 0.8))
			if math.abs(deg - 9) > 2.5 then
				at("RockLarge", p, forestHeight(p.X, p.Z) - 2, RNG:NextNumber(1.4, 3.2), rocks)
			end
		end
	end
	local wfDeg = 9
	local wh = heights[6] - 12
	local faceR = cliffR + math.noise(wfDeg / 4, 1.7) * 18
	-- carve a notch into the irregular wall so the falling sheet is always in the open
	local notch = polar(faceR + 3, wfDeg)
	Terrain:FillBlock(
		CFrame.new(notch.X, wh / 2 + 12, notch.Z) * CFrame.Angles(0, -math.rad(wfDeg), 0),
		Vector3.new(16, wh + 24, 26),
		Enum.Material.Air
	)
	-- find the actual rock surface (the wall is jittered and voxel-smoothed) and hang the sheet just in front
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { Terrain }
	local out = polar(1, wfDeg)
	local hit = workspace:Raycast(polar(faceR - 60, wfDeg) + Vector3.new(0, wh / 2, 0), out * 140, rp)
	local face = if hit then hit.Position - out * 3 else polar(faceR - 2, wfDeg)
	local fx = folder("Waterfall", forest)
	local sheet = part({
		Name = "Fall",
		Size = Vector3.new(20, wh, 1.2),
		CFrame = CFrame.lookAt(Vector3.new(face.X, wh / 2, face.Z), Vector3.new(0, wh / 2, 0)),
		Color = Color3.fromRGB(140, 180, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		CastShadow = false,
	}, fx)
	local spray = Instance.new("ParticleEmitter")
	spray.Shape = Enum.ParticleEmitterShape.Box
	spray.Rate = 90
	spray.Lifetime = NumberRange.new(1, 1.6)
	spray.Speed = NumberRange.new(2, 4)
	spray.Acceleration = Vector3.new(0, -40, 0)
	spray.Size = NumberSequence.new(1.6)
	spray.Color = ColorSequence.new(Color3.fromRGB(210, 225, 255))
	spray.LightEmission = 0.6
	spray.Transparency = NumberSequence.new(0.4)
	spray.Parent = sheet
	local pool = polar(faceR - 22, wfDeg)
	Terrain:FillCylinder(CFrame.new(pool.X, 2, pool.Z), 20, 30, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(pool.X, -10, pool.Z), 4, 30, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(pool.X, -5, pool.Z), 8, 30, Enum.Material.Water)
	local mist = part({
		Name = "Mist",
		Size = Vector3.new(40, 2, 40),
		Position = Vector3.new(pool.X, 1, pool.Z),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, fx)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 8
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(1, 3)
	e.Size = NumberSequence.new(14)
	e.Color = ColorSequence.new(Color3.fromRGB(220, 215, 250))
	e.Transparency = NumberSequence.new(0.8)
	e.Parent = mist
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(120, 210, 255)
	l.Range = 40
	l.Brightness = 2
	l.Parent = mist
end

function Blockout.mapSchema(world: Instance)
	local schema = folder("MapSchema", world)
	local blue, yellow, red =
		Color3.fromRGB(90, 150, 255), Color3.fromRGB(255, 215, 80), Color3.fromRGB(255, 90, 90)
	local function post(p: Vector3, color: Color3)
		part({
			Name = "BorderPost",
			Size = Vector3.new(4, 20, 4),
			Position = p + Vector3.new(0, 9, 0),
			Color = color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Transparency = 0.3,
		}, schema)
	end
	local function label(p: Vector3, text: string, color: Color3)
		local anchor = part({
			Name = "Label",
			Size = Vector3.new(2, 2, 2),
			Position = p + Vector3.new(0, 80, 0),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		}, schema)
		labelOn(anchor, text, color, UDim2.fromOffset(280, 50), 12000)
	end
	for i = 0, 89 do
		post(polar(INNER_R, i * 4), blue)
		post(polar(MIDDLE_R, i * 4), yellow)
		post(polar(OUTER_R, i * 4), red)
	end
	local function rays(n: number, r0: number, r1: number, color: Color3)
		for k = 0, n - 1 do
			for r = r0, r1, 120 do
				post(polar(r, -45 + k * 360 / n), color)
			end
		end
	end
	rays(4, HUB_R + 60, INNER_R, blue)
	rays(7, INNER_R, MIDDLE_R, yellow)
	rays(4, MIDDLE_R, OUTER_R, red)
	label(polar(900, 0), "1  Enchanted Forest", Color3.fromRGB(160, 255, 160))
	for k = 1, 3 do
		label(polar(900, k * 90), `Region {k + 1} (inner)`, blue)
	end
	for k = 0, 6 do
		label(polar((INNER_R + MIDDLE_R) / 2, -45 + (k + 0.5) * 360 / 7), `Region {k + 5} (middle)`, yellow)
	end
	for k = 0, 3 do
		label(polar((MIDDLE_R + OUTER_R) / 2, k * 90), `Region {k + 12} (future)`, red)
	end
end

function Blockout.lighting()
	local Lighting = game:GetService("Lighting")
	-- Forest rework 2026-12-20 (old project map): lavender-peach twilight, many colours, purple only as an accent.
	-- Supersedes the violet moonlit night of passes 8-10.
	Terrain.Decoration = true
	Terrain.GrassLength = 1
	Terrain.WaterColor = Color3.fromRGB(100, 120, 210)
	Terrain.WaterReflectance = 0.45
	Terrain.WaterTransparency = 0.25
	Terrain.WaterWaveSize = 0.08
	Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(42, 64, 36))
	Terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(48, 72, 40))
	Terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(62, 48, 40))
	Terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(80, 76, 72))
	Terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(110, 98, 84))
	Lighting.ClockTime = 16.8
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.4
	Lighting.ExposureCompensation = 0.4
	Lighting.Ambient = Color3.fromRGB(110, 100, 115)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 135, 150)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 200, 190)
	Lighting.ColorShift_Bottom = Color3.fromRGB(60, 70, 80)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.ShadowSoftness = 0.4
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.33
	atm.Offset = 0
	atm.Haze = 1.2
	atm.Glare = 0.3
	atm.Color = Color3.fromRGB(220, 175, 200)
	atm.Decay = Color3.fromRGB(150, 110, 160)
	atm.Parent = Lighting
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	-- generated twilight gradient with soft clouds (Studio EditableImage, published 2026-12-20)
	sky.SkyboxLf = "rbxassetid://130238149605832"
	sky.SkyboxUp = "rbxassetid://91703441179858"
	sky.SkyboxBk = "rbxassetid://110925357473503"
	sky.SkyboxFt = "rbxassetid://71185185215764"
	sky.SkyboxRt = "rbxassetid://104822868837217"
	sky.SkyboxDn = "rbxassetid://79615677774972"
	sky.StarCount = 0
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 8
	sky.MoonAngularSize = 0
	sky.Parent = Lighting
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity = 0.04
		rays.Spread = 0.6
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = 0.5
		bloom.Size = 24
		bloom.Threshold = 0.95
	end
	local cc = (
		Lighting:FindFirstChild("WorldColor") or Instance.new("ColorCorrectionEffect")
	) :: ColorCorrectionEffect
	cc.Name = "WorldColor"
	cc.Saturation = 0.15
	cc.Contrast = 0.08
	cc.Brightness = 0
	cc.TintColor = Color3.fromRGB(255, 248, 245)
	cc.Parent = Lighting
end

-- Mood grade, run last. Forest rework 2026-12-20: textures carry the colour now (recoloured ColorMaps in
-- PropLibrary: teal, green, gold, pink, crimson); variants per tree for the young trees and ferns. Veins glow soft
-- cyan; violet stays only on accents (some mushrooms, flowers, crystals, the shrine).
local LIT_PROPS =
	{ CrystalMushroom = true, GlowPod = true, GlowFlowers = true, RuneStone = true, GuardianShrine = true }
local function topModel(d: Instance): string?
	local m = d:FindFirstAncestorOfClass("Model")
	while m and m.Parent and m.Parent:IsA("Model") do
		m = m.Parent :: Model
	end
	return m and m.Name
end
local VARIANTS: { [string]: { string } } = {
	Starbloom = { -- gold, pink, lime
		"rbxassetid://86948518125939",
		"rbxassetid://137847883642136",
		"rbxassetid://125315260931481",
		"rbxassetid://86948518125939",
		"rbxassetid://125315260931481",
	},
	Fern = { "rbxassetid://107479765342112", "rbxassetid://107896239063834" }, -- gold, green
}
local SPECIES = { Moonweaver = true, Starbloom = true, Shadewarden = true, Rootspire = true }
local function moodKind(d: Instance): string?
	local a = d.Parent
	while a and not a:IsA("Folder") do
		if a:IsA("Model") and (VARIANTS[a.Name] or SPECIES[a.Name]) then
			return a.Name
		end
		a = a.Parent
	end
	return nil
end
function Blockout.mood(world: Instance)
	local variantOf: { [Instance]: string } = {}
	for i, d in world:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			local kind = moodKind(d)
			d.EmissiveStrength = if kind and SPECIES[kind]
				then 1.2
				elseif d.EmissiveStrength > 0 then 1.2
				else 0
			d.EmissiveTint = Color3.fromRGB(110, 200, 255)
			d.Color = Color3.new(1, 1, 1)
			local list = kind and VARIANTS[kind]
			if list then
				local model = d:FindFirstAncestorOfClass("Model") :: Model
				while model.Parent and model.Parent:IsA("Model") do
					model = model.Parent :: Model
				end
				variantOf[model] = variantOf[model] or list[RNG:NextInteger(1, #list)]
				d.ColorMapContent = Content.fromUri(variantOf[model])
			end
		elseif d:IsA("PointLight") then
			if d.Parent and d.Parent.Name == "LakeGlow" then
				d.Color = Color3.fromRGB(90, 170, 255)
				d.Range = 45
				d.Brightness = 2.5
			elseif d.Parent and d.Parent.Name == "RootGlow" then
				d.Range = math.max(d.Range, 30)
				d.Brightness = 0.8
				d.Shadows = false
			else
				d.Brightness *= 0.55
				local top = topModel(d)
				if top and LIT_PROPS[top] then
					d.Range = math.max(d.Range, 22)
					d.Brightness = math.max(d.Brightness, 1.1)
					d.Shadows = false
				end
			end
		elseif d:IsA("Beam") then
			d.Color = ColorSequence.new(Color3.fromRGB(255, 220, 180)) -- warm twilight shafts
		end
		if i % 5000 == 0 then
			task.wait()
		end
	end
end

function Blockout.build()
	Blockout.clear()
	local world = folder("World", workspace)
	Blockout.lighting() -- first: the forest aims its sun shafts along the sun direction
	Blockout.terrain()
	Blockout.hub(world)
	Blockout.forest(world)
	Blockout.glow(world)
	Blockout.dress(world)
	Blockout.mapSchema(world)
	Blockout.mood(world)
	return world
end

return Blockout
