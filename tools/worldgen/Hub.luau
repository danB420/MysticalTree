--!strict
-- The Home Tree hub (docs/HUB_DESIGN.md). Run in Studio Edit mode:
--   Hub.kit()        uploaded meshes -> ServerStorage.HubKit (HomeTree template and props)
--   Hub.build(log)   replaces World.HomeTreeHub: ground, tree, stations, plots, bridge, woods, plants
-- Needs ServerStorage.ForestKit (prepared by EnchantedForest) and the shared Config/Hub. Same seed, same hub.
-- Rule: the tree is the architecture. Nothing here is a house, a deck or a stair.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Terrain = workspace.Terrain

local Data = require(script.Parent.HomeTreeData)
local HubProps = require(script.Parent.HubPropsData)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Hub)

-- uploads of 2026-12-23
local TREE_FBX, PROPS_FBX = 119783616811914, 96547110772913
local MOSS, PROPS_ATLAS = "rbxassetid://103016782008614", "rbxassetid://137829135933406"
local BARK, LEAVES = "rbxassetid://135150275185745", "rbxassetid://112561600399782"

local Y = Config.GroundY
local RNG = Random.new(20261223)
local M = Enum.Material

local Hub = {}

local function polar(r: number, deg: number, y: number?): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, y or 0, math.sin(a) * r)
end
local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end
local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function angleOf(x: number, z: number): number -- -180..180, 0 = the forest side
	return math.deg(math.atan2(z, x))
end

-- Lines on the ground ----------------------------------------------------------------------------------------
type Line = { Vector3 }
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function lineDist(x: number, z: number, line: Line): number
	local best = math.huge
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / math.max(dx * dx + dz * dz, 1e-6), 0, 1)
		best = math.min(best, math.sqrt((x - a.X - dx * t) ^ 2 + (z - a.Z - dz * t) ^ 2))
	end
	return best
end
local firstWay, lastWay = Data.ways[1], Data.ways[#Data.ways]
local FOOT_A, FOOT_B = flat(vec(firstWay[1])), flat(vec(lastWay[#lastWay]))
if FOOT_B.Magnitude < FOOT_A.Magnitude - 15 then -- the last way may be listed from the ground upwards
	FOOT_B = flat(vec(lastWay[1]))
end
local PATHS: { Line } = {
	{
		polar(290, 0),
		polar(244, 0),
		polar(222, 1.5),
		polar(196, 0),
		polar(168, -2.5),
		polar(135, 0),
		polar(100, 0),
	},
	{ polar(200, 0), polar(196, 12), polar(188, 26), polar(188, 40), polar(192, 52) }, -- market
	{ polar(200, 0), polar(196, -12), polar(188, -26), polar(188, -40), polar(192, -52) }, -- forge
	{ polar(190, 19), polar(168, 21), FOOT_A }, -- to the root path
	{ polar(190, -19), polar(168, -21), FOOT_B },
	{ polar(138, 2), polar(132, 12), polar(128, 17) }, -- vault
}
local function pathDist(x: number, z: number): number
	local d = math.huge
	for _, p in PATHS do
		d = math.min(d, lineDist(x, z, p))
	end
	return d
end
-- small streams from a cascade to the ring river
local BROOKS: { any } = {
	{
		head = polar(176, -108),
		line = { polar(170, -108), polar(192, -104), polar(215, -109), polar(256, -106) },
	},
	{ head = polar(180, 128), line = { polar(174, 128), polar(198, 131), polar(220, 126), polar(256, 129) } },
}
local function brookDist(x: number, z: number): number
	local d = math.huge
	for _, b in BROOKS do
		d = math.min(d, lineDist(x, z, b.line))
	end
	return d
end

-- Ground -----------------------------------------------------------------------------------------------------
local function height(x: number, z: number): number
	local r = math.sqrt(x * x + z * z)
	local pd = pathDist(x, z)
	if r < 262 then
		local out = smooth(150, 178, r) * (1 - smooth(226, 243, r)) * smooth(7, 24, pd)
		local h = Y
			+ out * (1.6 + math.noise(x / 46, z / 46, 4.2) * 5 + math.noise(x / 19, z / 19, 8.8) * 1.6)
		for _, id in { "forge", "shop", "guide", "travel", "vault" } do -- level ground for the stations
			local s = Config.Stations[id].at
			h = Y + (h - Y) * smooth(14, 26, math.sqrt((x - s.X) ^ 2 + (z - s.Z) ^ 2))
		end
		h = math.max(h, 1.6)
		local bd = brookDist(x, z)
		for _, b in BROOKS do -- a mossy hump the cascade falls from
			local head: Vector3 = b.head
			local back = head - head.Unit * 11
			h += 6.5 * math.exp(-((x - back.X) ^ 2 + (z - back.Z) ^ 2) / 90) * smooth(4, 9, bd)
		end
		if bd < 13 then
			h = math.min(h, -2.4 + 4.4 * smooth(2.5, 10, bd) + math.max(0, h - 2) * smooth(8, 13, bd))
		end
		return h
	end
	-- beyond the river: a wooded rise hides the lands that are not there yet
	local a = math.abs(angleOf(x, z))
	local rise = smooth(290, 338, r) * smooth(47, 60, a)
	return Y
		+ rise * (30 + math.noise(x / 60, z / 60, 3.1) * 16)
		+ smooth(284, 300, r) * smooth(47, 60, a) * 1.5
end

local function terrain(log: (string) -> ())
	local step = 64
	for x0 = -448, 384, step do
		for z0 = -448, 384, step do
			local region = Region3.new(Vector3.new(x0, -16, z0), Vector3.new(x0 + step, 64, z0 + step))
			local ch: any =
				Terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
			local mats, occ, liquid = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
			local touched = false
			for i = 1, ch.Size.X do
				local x = x0 + (i - 0.5) * 4
				for k = 1, ch.Size.Z do
					local z = z0 + (k - 0.5) * 4
					local r = math.sqrt(x * x + z * z)
					local bd = if r < 262 then brookDist(x, z) else math.huge
					local inner = r < 241 or (r < 254 and bd < 11)
					local outer = r > 286 and r < 440 and math.abs(angleOf(x, z)) > 49
					if not inner and not outer then
						continue
					end
					touched = true
					local h = height(x, z)
					local slope = math.abs(height(x + 4, z) - h) + math.abs(height(x, z + 4) - h)
					local pd = pathDist(x, z) + math.noise(x / 17, z / 17, 3.3) * 2.4
					local wet = bd < 11
					local top = if wet and h < -1
						then M.Mud
						elseif slope > 8.5 then M.Rock
						elseif inner and pd < 6 then M.Ground
						elseif math.noise(x / 40, z / 40, 11.9) > 0.18 then M.LeafyGrass
						else M.Grass
					for j = 1, ch.Size.Y do
						local y = -16 + (j - 0.5) * 4
						local o = math.clamp((h - (y - 2)) / 4, 0, 1)
						mats[i][j][k] = if o <= 0 then M.Air elseif h - y > 7 then M.Rock else top
						occ[i][j][k] = o
						liquid[i][j][k] = if wet and y < 0 and o < 1 then 1 else 0
					end
				end
			end
			if touched then
				Terrain:WriteVoxelChannels(
					region,
					4,
					{ SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liquid }
				)
			end
		end
		task.wait()
	end
	log("ground done")
end

-- Kit --------------------------------------------------------------------------------------------------------
function Hub.kit(): string
	HubProps.kit({ fbx = PROPS_FBX, atlas = PROPS_ATLAS })
	local lib = ServerStorage:FindFirstChild("HubKit") :: Folder
	local old = lib:FindFirstChild("HomeTreeParts")
	if old then
		old:Destroy()
	end
	local pack = AssetService:LoadAssetAsync(TREE_FBX)
	local find: { [string]: MeshPart } = {}
	for _, d in pack:GetDescendants() do
		if d:IsA("MeshPart") then
			find[d.Name] = d
		end
	end
	local o, rx, rz = find.RefO, find.RefX, find.RefZ
	assert(o and rx and rz, "RefO/RefX/RefZ are missing: is this HomeTree.fbx?")
	local ex, ez = (rx.Position - o.Position).Unit, (rz.Position - o.Position).Unit
	local turn = CFrame.fromMatrix(Vector3.zero, ex, ez:Cross(ex), ez)
	local box = Instance.new("Folder")
	box.Name = "HomeTreeParts"
	local worst = 0
	for name, info in Data.meshes do
		local src = find[name]
		assert(src, `mesh {name} is missing in the upload`)
		local p = src:Clone()
		p:ClearAllChildren()
		local rotation = turn:ToObjectSpace(src.CFrame).Rotation
		local size = vec(info.size)
		p.Size = Vector3.new(
			math.abs(rotation.RightVector:Dot(size)),
			math.abs(rotation.UpVector:Dot(size)),
			math.abs(rotation.LookVector:Dot(size))
		)
		worst = math.max(
			worst,
			math.abs(src.Size.X / math.max(p.Size.X, 0.01) - src.Size.Z / math.max(p.Size.Z, 0.01))
		)
		p.CFrame = CFrame.new(vec(info.center)) * rotation
		p.Name = name
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Reflectance = 0
		p.Material = M.Fabric
		p.Color = Color3.new(1, 1, 1)
		local vein = tonumber(string.match(name, "^Vein(%d+)$"))
		if vein then
			local c = Data.veinColors[vein]
			local color = Color3.fromRGB(c[1], c[2], c[3]):Lerp(Color3.new(1, 1, 1), 0.2) -- soft, not neon
			p.TextureID = ""
			p.Material = M.Neon
			p:SetAttribute("VeinColor", color)
			p.Color = Color3.new(color.R * 0.65, color.G * 0.65, color.B * 0.65)
			p.CastShadow = false
		elseif string.find(name, "^Moss") then
			p.TextureID = MOSS
			p.CastShadow = false
		elseif string.find(name, "^Clump") or string.find(name, "^Vine") then
			p.TextureID = LEAVES
			p.DoubleSided = true
			p.CastShadow = string.find(name, "^Clump") ~= nil
		else
			p.TextureID = BARK
		end
		pcall(function()
			(p :: any).RenderingFidelity = Enum.RenderingFidelity.Precise
		end)
		p.Parent = box
	end
	box.Parent = lib
	pack:Destroy()
	return `kit ready, scale mismatch {math.floor(worst * 1000) / 1000}`
end

-- Building blocks --------------------------------------------------------------------------------------------
local hub: Folder
local folders: { [string]: Folder } = {}
local function into(name: string): Folder
	local f = folders[name]
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = hub
		folders[name] = f
	end
	return f
end
local function ghost(parent: Instance, name: string, size: Vector3, cf: CFrame, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.CanCollide, p.CanQuery, p.CanTouch = collide == true, collide == true, false
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { Terrain }
rp.IgnoreWater = true
local function ground(x: number, z: number): (Vector3, Vector3)
	local hit = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), rp)
	if hit then
		return hit.Position, hit.Normal
	end
	return Vector3.new(x, height(x, z), z), Vector3.yAxis
end
local solidOverlap = OverlapParams.new()
solidOverlap.FilterType = Enum.RaycastFilterType.Include

local taken: { { number } } = {}
local function free(x: number, z: number, r: number): boolean
	for _, t in taken do
		if (x - t[1]) ^ 2 + (z - t[2]) ^ 2 < (r + t[3]) ^ 2 then
			return false
		end
	end
	return true
end
local function claim(x: number, z: number, r: number)
	table.insert(taken, { x, z, r })
end

-- The tree ---------------------------------------------------------------------------------------------------
local function buildTree(log: (string) -> ())
	local parts = (ServerStorage :: any).HubKit.HomeTreeParts :: Folder
	local tree = Instance.new("Model")
	tree.Name = "HomeTree"
	tree.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- the landmark never streams out
	local base = CFrame.new(0, Y, 0)
	for _, p in parts:GetChildren() do
		if p:IsA("MeshPart") and not string.find(p.Name, "^Clump") and not string.find(p.Name, "^Vine") then
			local c = p:Clone()
			c.CFrame = base * p.CFrame
			c.Parent = tree
		end
	end
	for _, i in Data.instances do
		local src = parts:FindFirstChild(i.mesh) :: MeshPart
		local c = src:Clone()
		c.Size = src.Size * i.scale
		c.CFrame = base
			* CFrame.new(vec(i.at))
			* CFrame.Angles(0, math.rad(i.yaw), 0)
			* CFrame.new(src.Position * i.scale)
			* src.CFrame.Rotation
		c.Parent = tree
	end
	for _, l in Data.lights do
		local a = ghost(tree, l.name .. "Light", Vector3.one * 0.2, base * CFrame.new(vec(l.at)))
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(l.color[1], l.color[2], l.color[3])
		light.Range = l.range
		light.Brightness = l.brightness
		light.Shadows = false
		light:SetAttribute("Base", l.brightness)
		light.Parent = a
	end
	tree.Parent = hub
	task.wait()
	local solid = Instance.new("Model")
	solid.Name = "HomeTreeSolid"
	solid.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, c in Data.collision do
		local at, size = vec(c.at), vec(c.size)
		if c.kind == "Cylinder" then
			local p =
				ghost(solid, c.name, size, base * CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), true)
			p.Shape = Enum.PartType.Cylinder
		else
			local right, up = vec(c.right), vec(c.up)
			ghost(solid, c.name, size, base * CFrame.fromMatrix(at, right, up), true)
		end
	end
	solid.Parent = hub
	solidOverlap.FilterDescendantsInstances = { solid }
	for _, a in Data.anchors do
		local p = ghost(tree, `StrandAnchor{a.slot}`, Vector3.one * 0.4, base * CFrame.new(vec(a.at)))
		p:SetAttribute("Slot", a.slot)
		CollectionService:AddTag(p, "StrandAnchor")
	end
	for i, plot in Data.plots do
		local at = vec(plot.at)
		local cf = base * CFrame.new(at - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, -math.rad(plot.angle), 0)
		local pad = ghost(tree, `Plot{i}`, Vector3.new(Config.PlotSize, 1, Config.PlotSize), cf)
		pad:SetAttribute("Index", plot.index)
		CollectionService:AddTag(pad, "Plot")
	end
	log(`tree done: {#tree:GetChildren()} parts, {#solid:GetChildren()} solids`)
end

-- Stations, bridge, spawn ------------------------------------------------------------------------------------
local function prop(
	name: string,
	x: number,
	z: number,
	faceAt: Vector3?,
	folder: string,
	scale: number?,
	sink: number?
): Model
	local m = ((ServerStorage :: any).HubKit[name] :: Model):Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	local g = ground(x, z)
	local at = Vector3.new(x, g.Y - (sink or 0), z)
	local cf = if faceAt
		then CFrame.lookAt(at, Vector3.new(faceAt.X, at.Y, faceAt.Z))
		else CFrame.new(at) * CFrame.Angles(0, RNG:NextNumber(0, 6.283), 0)
	m:PivotTo(cf)
	m.Parent = into(folder)
	return m
end

local STATION_PROP = {
	vault = { "Vault", 1 },
	guide = { "ElderRowan", 1 },
	forge = { "Forge", 1.25 },
	shop = { "Market", 1.2 },
	travel = { "Wayfinder", 1.1 },
}
local STATION_FACE = {
	vault = polar(140, 6),
	guide = polar(182, 1),
	forge = polar(188, -38),
	shop = polar(188, 38),
	travel = polar(214, 0),
}
local function buildStations()
	for panel, def in Config.Stations do
		local art = (STATION_PROP :: any)[panel]
		local at = def.at
		local m = prop(art[1], at.X, at.Z, (STATION_FACE :: any)[panel], "Stations", art[2], 0.15)
		claim(at.X, at.Z, if panel == "guide" then 6 else 17)
		local spot = m:FindFirstChild("Interact", true) :: Attachment
		local p = ghost(m, "Station_" .. panel, Vector3.new(2, 2, 2), CFrame.new(spot.WorldPosition))
		p:SetAttribute("Panel", panel)
		p:SetAttribute("Prompt", def.prompt)
		p:SetAttribute("Label", def.label)
		CollectionService:AddTag(p, "Station")
	end
	local bridge = ((ServerStorage :: any).HubKit.RootBridge :: Model):Clone()
	bridge:PivotTo(CFrame.new(265, Y, 0) * CFrame.Angles(0, math.pi / 2, 0))
	bridge.Parent = into("Stations")

	local safe = ghost(
		hub,
		"SafeZone",
		Vector3.new(300, Config.SafeRadius * 2, Config.SafeRadius * 2),
		CFrame.new(0, 120, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	safe.Shape = Enum.PartType.Cylinder
	safe.CanTouch = true
	safe:SetAttribute("Zone", "Hub")
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.CFrame = CFrame.lookAt(Vector3.new(196, Y - 0.4, 0), Vector3.new(0, Y - 0.4, 0))
	for _, c in spawn:GetChildren() do
		c:Destroy()
	end
	spawn.Parent = hub
	claim(196, 0, 10)
	-- nobody walks into the lands that are not there yet
	local R, n = 350, 40
	for i = 0, n - 1 do
		local a = 52 + (360 - 104) * (i + 0.5) / n
		local w = math.rad(256 / n) * R + 4
		local at = polar(R, a, 80)
		ghost(
			into("Border"),
			"Border",
			Vector3.new(w, 220, 2),
			CFrame.lookAt(at, Vector3.new(0, 80, 0)),
			true
		)
	end
end

-- Nature -----------------------------------------------------------------------------------------------------
local TREES: { [string]: { any } } = { -- foot radius, weight, chance of life veins, their force
	BroadA = { 9, 1, 0.2, 0.5 },
	BroadB = { 11, 1.1, 0.25, 0.5 },
	Oak = { 17, 0.6, 0.5, 0.9 },
	Ash = { 10, 0.8, 0.15, 0.35 },
	Twin = { 13, 0.4, 0.4, 0.7 },
	CrookedA = { 12, 0.6, 0.25, 0.55 },
	CrookedB = { 15, 0.45, 0.3, 0.6 },
	Cedar = { 20, 0.25, 0.4, 0.8 },
	Slim = { 5, 0.6, 0, 0.3 },
	WillowA = { 13, 0.5, 0.4, 0.65 },
	Rowan = { 6, 0.4, 0, 0.3 },
}
local function pickTree(): string
	local sum = 0
	for _, t in TREES do
		sum += t[2]
	end
	local names = {}
	for n in TREES do
		table.insert(names, n)
	end
	table.sort(names)
	local r = RNG:NextNumber(0, sum)
	for _, n in names do
		r -= TREES[n][2]
		if r <= 0 then
			return n
		end
	end
	return "BroadA"
end
local planted = 0
local function plant(
	kind: string,
	x: number,
	z: number,
	scale: number,
	folder: string,
	sink: number?,
	tilt: number?
): Model?
	local src = (ServerStorage :: any).ForestKit:FindFirstChild(kind)
	if not src then
		return nil
	end
	local g, n = ground(x, z)
	local m = src:Clone() :: Model
	m:ScaleTo(scale)
	local up = Vector3.yAxis:Lerp(n, tilt or 0).Unit
	local right = up:Cross(Vector3.zAxis).Unit
	m:PivotTo(
		CFrame.fromMatrix(g - Vector3.new(0, sink or 0, 0), right, up)
			* CFrame.Angles(0, RNG:NextNumber(0, 6.283), 0)
	)
	m.Parent = into(folder)
	planted += 1
	if planted % 40 == 0 then
		task.wait()
	end
	return m
end
local function tree(kind: string, x: number, z: number, scale: number, gap: number): boolean
	local t = TREES[kind]
	local foot = t[1] * scale
	if
		not free(x, z, foot * 0.6 + gap)
		or pathDist(x, z) < foot + 7
		or brookDist(x, z) < foot * 0.5 + 9
		or (flat(FOOT_A) - Vector3.new(x, 0, z)).Magnitude < 34
		or (flat(FOOT_B) - Vector3.new(x, 0, z)).Magnitude < 34
	then
		return false
	end
	local g = ground(x, z)
	if #workspace:GetPartBoundsInRadius(g + Vector3.new(0, 4, 0), foot * 0.8 + 4, solidOverlap) > 0 then
		return false
	end
	claim(x, z, foot * 0.6)
	local m = plant(kind, x, z, scale, "Trees", 1.6 * scale)
	if m then
		if RNG:NextNumber() < t[3] then
			m:SetAttribute("Veins", t[4] * RNG:NextNumber(0.75, 1.1))
		else
			for _, c in m:GetChildren() do
				if c.Name == "Ridge" or string.match(c.Name, "^Vein%d+$") then
					c:Destroy()
				end
			end
		end
	end
	return true
end

local function woods(log: (string) -> ())
	local n, far = 0, 0
	-- a loose ring of woodland inside the river, open towards the forest gate
	for _ = 1, 900 do
		local deg = RNG:NextNumber(-180, 180)
		local a = math.abs(deg)
		local r = RNG:NextNumber(190, 238)
		if a < 34 or (a > 42 and a < 62) then
			continue
		end
		local density = 0.55 + math.noise(deg / 23, 5.3) * 1.1
		if RNG:NextNumber() > density then
			continue
		end
		if
			tree(
				pickTree(),
				math.cos(math.rad(deg)) * r,
				math.sin(math.rad(deg)) * r,
				RNG:NextNumber(0.7, 1.05),
				5
			)
		then
			n += 1
			if n >= 44 then
				break
			end
		end
	end
	-- deep woods on the rise beyond the water
	for _ = 1, 2600 do
		local deg = RNG:NextNumber(50, 310)
		local r = 292 + 88 * RNG:NextNumber() ^ 0.8
		if
			tree(
				pickTree(),
				math.cos(math.rad(deg)) * r,
				math.sin(math.rad(deg)) * r,
				RNG:NextNumber(0.95, 1.4),
				1
			)
		then
			far += 1
			if far >= 105 then
				break
			end
		end
	end
	log(`trees: {n} inside, {far} beyond the river`)
end

local HUES = { "Cyan", "Cyan", "Cyan", "Teal", "Violet" }
local SHAPES = { "MushBell", "MushParasol", "MushSprout", "MushTrumpet", "MushPuff" }
local function glowLight(at: Vector3, hue: string, range: number)
	local a = ghost(into("Lights"), "GlowLight", Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color = if hue == "Violet" then Color3.fromRGB(176, 140, 255) else Color3.fromRGB(100, 214, 245)
	l.Range = range
	l.Brightness = 0.5
	l.Shadows = false
	l.Parent = a
end
-- plants on the tree itself stand at given heights, not on the terrain
local function onTree(kind: string, at: Vector3, scale: number, folder: string)
	local src = (ServerStorage :: any).ForestKit:FindFirstChild(kind)
	if not src then
		return
	end
	local m = src:Clone() :: Model
	m:ScaleTo(scale)
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, RNG:NextNumber(0, 6.283), 0))
	m.Parent = into(folder)
end

local function clear(x: number, z: number, r: number, path: number): boolean
	if pathDist(x, z) < path or brookDist(x, z) < 5.5 or not free(x, z, r) then
		return false
	end
	local g = ground(x, z)
	return #workspace:GetPartBoundsInRadius(g + Vector3.new(0, 1.5, 0), r + 0.6, solidOverlap) == 0
end

local function undergrowth(log: (string) -> ())
	local count = 0
	local function anywhere(minR: number, maxR: number): (number, number, number)
		local a = RNG:NextNumber(0, 2 * math.pi)
		local r = math.sqrt(RNG:NextNumber(minR * minR, maxR * maxR))
		return math.cos(a) * r, math.sin(a) * r, r
	end
	-- rocks, some big, most half sunk in moss
	local rocks =
		{ "MossRockA", "MossRockA", "MossRockB", "MossRockB", "BoulderBig", "RockSlabs", "MossMound" }
	local n = 0
	for _ = 1, 700 do
		local x, z = anywhere(112, 238)
		local kind = rocks[RNG:NextInteger(1, #rocks)]
		local big = kind == "BoulderBig" or kind == "MossMound" or kind == "RockSlabs"
		local s = RNG:NextNumber(0.6, 1.25)
		local size = (if big then 9 else 5) * s
		if
			clear(x, z, size, size + 8)
			and not (big and math.abs(angleOf(x, z)) < 38) -- the view from the spawn to the tree stays open
			and (flat(FOOT_A) - Vector3.new(x, 0, z)).Magnitude > 22
			and (flat(FOOT_B) - Vector3.new(x, 0, z)).Magnitude > 22
		then
			plant(kind, x, z, s, "Rocks", 1.2 * s, 0.6)
			claim(x, z, size * 0.7)
			n += 1
			if n >= 62 then
				break
			end
		end
	end
	-- plants in uneven drifts: lush under the woods and at the water, bare round the great roots
	local greens = {
		{ "Fern", "Greens", 0.8, 1.4, 1.2 },
		{ "FernBig", "Greens", 0.6, 1, 0.5 },
		{ "GrassTuft", "Greens", 0.8, 1.3, 1.6 },
		{ "TallGrass", "Greens", 0.6, 1, 0.5 },
		{ "Clover", "Greens", 0.7, 1.2, 0.8 },
		{ "MossPatch", "Greens", 0.8, 1.5, 0.7 },
		{ "Bush", "Greens", 0.8, 1.3, 0.5 },
		{ "FlowersViolet", "Flowers", 0.8, 1.2, 0.9 },
		{ "FlowersPink", "Flowers", 0.7, 1.1, 0.45 },
		{ "FlowersWhite", "Flowers", 0.7, 1.1, 0.5 },
		{ "FlowersBells", "Flowers", 0.8, 1.2, 0.6 },
	}
	local sum = 0
	for _, g in greens do
		sum += g[5] :: number
	end
	for _ = 1, 9000 do
		if count >= 900 then
			break
		end
		local x, z, r = anywhere(104, 242)
		local lush = 0.3
			+ 0.45 * smooth(160, 225, r)
			+ math.noise(x / 24, z / 24, 17.7) * 1.1
			+ 0.5 * (1 - smooth(8, 22, brookDist(x, z)))
		if RNG:NextNumber() > lush then
			continue
		end
		local pick = RNG:NextNumber(0, sum)
		local g: any = greens[1]
		for _, q in greens do
			pick -= q[5] :: number
			if pick <= 0 then
				g = q
				break
			end
		end
		for _ = 1, RNG:NextInteger(1, 3) do
			local px, pz = x + RNG:NextNumber(-7, 7), z + RNG:NextNumber(-7, 7)
			if px * px + pz * pz < 242 * 242 and clear(px, pz, 0.6, 7.5) then
				plant(g[1], px, pz, RNG:NextNumber(g[3], g[4]), g[2], 0.15, 0.7)
				count += 1
			end
		end
	end
	-- few glowing mushrooms, in families
	local families = 0
	for _ = 1, 500 do
		if families >= 20 then
			break
		end
		local x, z = anywhere(112, 236)
		if clear(x, z, 3, 9) and math.abs(angleOf(x, z)) > 14 then
			families += 1
			local hue, shape = HUES[RNG:NextInteger(1, #HUES)], SHAPES[RNG:NextInteger(1, 4)]
			for i = 1, RNG:NextInteger(2, 4) do
				local px, pz = x + RNG:NextNumber(-3, 3), z + RNG:NextNumber(-3, 3)
				plant(
					(if i == 1 then shape else "MushSprout") .. hue,
					px,
					pz,
					if i == 1 then RNG:NextNumber(0.9, 1.6) else RNG:NextNumber(0.6, 1),
					"Mushrooms",
					0.1
				)
			end
			glowLight((ground(x, z)) + Vector3.new(0, 3, 0), hue, 16)
		end
	end
	-- on the tree: flowers in crevices, small mushrooms at the rims of the plots
	for i, m in Data.mushrooms do
		local at = vec(m.at) + Vector3.new(0, Y, 0)
		onTree(SHAPES[i % 4 + 1] .. "Cyan", at, RNG:NextNumber(0.45, 0.8), "Mushrooms")
		if i % 3 == 1 then
			glowLight(at + Vector3.new(0, 2, 0), "Cyan", 11)
		end
	end
	for i, f in Data.flowers do
		onTree(
			if i % 5 == 0 then "FlowersWhite" elseif i % 3 == 0 then "Fern" else "FlowersViolet",
			vec(f.at) + Vector3.new(0, Y, 0),
			RNG:NextNumber(0.5, 0.85),
			"Flowers"
		)
	end
	log(`{n} rocks, {count} plants, {families} mushroom families`)
end

local function details()
	for _, b in BROOKS do -- the cascades, facing down their brook
		local head: Vector3 = b.head
		local m = ((ServerStorage :: any).HubKit.Cascade :: Model):Clone()
		m:PivotTo(CFrame.lookAt(head, head + flat(b.line[2] - b.line[1])))
		m.Parent = into("Water")
		claim(head.X, head.Z, 14)
	end
	-- lanterns grow where people walk
	local spots = {
		{ 236, 6.5 },
		{ 236, -6.5 },
		{ 206, 7 },
		{ 206, -7 },
		{ 176, 27 },
		{ 176, -27 },
		{ 150, 7.5 },
		{ 150, -8 },
		{ 180, 41 },
		{ 180, -41 },
	}
	for i, s in spots do
		local at = polar(s[1], s[2])
		local toPath = polar(s[1], 0)
		if math.abs(s[2]) > 20 then
			toPath = polar(s[1] + 8, s[2])
		end
		prop(if i % 2 == 0 then "LanternA" else "LanternB", at.X, at.Z, toPath, "Lanterns", 1.15, 0.2)
		claim(at.X, at.Z, 4)
	end
	-- arches: one frames the way in, others are found
	prop("ArchRoot", 224, 0, polar(300, 0), "Arches", 1.25, 0.8)
	for _, a in
		{
			{ "ArchStone", 206, -86, 0.9 },
			{ "ArchRoot", 212, 96, 0.9 },
			{ "ArchStone", 204, 168, 1 },
			{ "ArchRoot", 210, -150, 1 },
		}
	do
		local at = polar(a[2] :: number, a[3] :: number)
		prop(a[1] :: string, at.X, at.Z, at + polar(20, (a[3] :: number) + 65), "Arches", a[4] :: number, 0.8)
		claim(at.X, at.Z, 13)
	end
end

local function motes() -- floating magical particles
	for i = 1, 12 do
		local at = polar(RNG:NextNumber(70, 200), i * 30 + RNG:NextNumber(-10, 10), Y + RNG:NextNumber(8, 40))
		local p = ghost(into("Ambience"), "Motes", Vector3.new(60, 36, 60), CFrame.new(at))
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(
			if i % 3 == 0 then Color3.fromRGB(196, 176, 255) else Color3.fromRGB(150, 236, 240)
		)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.28),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(6, 11)
		e.Rate = 2.2
		e.Speed = NumberRange.new(0.3, 1)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 0.12, 0)
		e.LightEmission = 0.7
		e.LightInfluence = 0
		e.Parent = p
	end
end

function Hub.build(progress: ((string) -> ())?): string
	local lines: { string } = {}
	local function log(s: string)
		table.insert(lines, s)
		if progress then
			progress(s)
		end
	end
	local world = workspace:FindFirstChild("World") :: Instance
	local old = world:FindFirstChild("HomeTreeHub")
	if old then
		old:Destroy()
	end
	table.clear(folders)
	table.clear(taken)
	planted = 0
	RNG = Random.new(20261223)
	hub = Instance.new("Folder")
	hub.Name = "HomeTreeHub"
	hub.Parent = world
	terrain(log)
	buildTree(log)
	buildStations()
	details()
	woods(log)
	undergrowth(log)
	motes()
	log(`done: {#hub:GetDescendants()} instances`)
	return table.concat(lines, "\n")
end
Hub.height = height

return Hub
