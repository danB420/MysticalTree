--!strict
-- Under the Home Tree (dan 2026-12-24): what players touch on the tree, and the Heart in the hollow between its roots.
-- Run in Studio Edit mode, on a fresh clone; every step replaces its own result (Hub.build runs both):
--   HeartKit.solid() -- HomeTreeSolid: the bark itself as invisible collision (tools/hubkit/hometree_solid.py) + paths, plots
--   HeartKit.heart() -- HomeTree.TreeHeart and HomeTreeHub.HeartGrowth (tools/hubkit/heart.py, HeartData)

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.Hub)
local HeartConfig = require(Shared.Config.Heart)
local Data = require(script.Parent.HeartData)
local TreeData = require(script.Parent.HomeTreeData) :: any

local SOLID_FBX, HEART_FBX = 95366778448193, 114626399283470
local BARK = "rbxassetid://135150275185745"
local BASE = CFrame.new(0, Config.GroundY, 0)
-- Vein01 (at the earth) .. Vein10, as on the trees (KitPass7)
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
local CORE = { Color3.fromRGB(58, 206, 186), Color3.fromRGB(84, 200, 230), Color3.fromRGB(160, 164, 250) }
local GLOW: { [string]: Color3 } = {
	Teal = Color3.fromRGB(120, 232, 210),
	Cyan = Color3.fromRGB(130, 210, 255),
	Violet = Color3.fromRGB(190, 160, 255),
	Amber = Color3.fromRGB(255, 200, 140),
}
local ROCKS = { MossRockA = true, MossRockB = true, MossMound = true }
local MAX_LIGHTS, LIGHT_GAP = 14, 24

local HeartKit = {}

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
	assert(o and x and y, "RefO/RefX/RefY are missing")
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

-- One mesh of an upload at its own place on the tree. solid = it collides with its true shape.
local function piece(pack: Pack, key: string, solid: boolean): MeshPart
	local src = pack.parts[key]
	local p = AssetService:CreateMeshPartAsync(
		src.MeshContent,
		{
			CollisionFidelity = if solid
				then Enum.CollisionFidelity.PreciseConvexDecomposition
				else Enum.CollisionFidelity.Box,
		} :: any
	)
	local rel = pack.frame:ToObjectSpace(src.CFrame)
	p.Name = key
	p.Size = src.Size / pack.scale
	p.CFrame = BASE * CFrame.new(rel.Position / pack.scale) * rel.Rotation
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
	p.Color = Color3.new(1, 1, 1)
	p.Material = Enum.Material.Fabric -- matt: smooth facets would mirror the sky
	return p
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

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function hubOf(): Instance
	return (Workspace :: any).World.HomeTreeHub
end

local function replace(parent: Instance, name: string)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

function HeartKit.solid(): string
	local pack = load(SOLID_FBX)
	local solid = Instance.new("Model")
	solid.Name = "HomeTreeSolid"
	solid.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, c in TreeData.collision do -- smooth ground on the paths and plots
		local at, size = vec(c.at), vec(c.size)
		if c.kind == "Cylinder" then
			local p =
				ghost(solid, c.name, size, BASE * CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), true)
			p.Shape = Enum.PartType.Cylinder
		elseif c.name ~= "Wall" then -- the bark shell stands where the old upright panels stood
			ghost(solid, c.name, size, BASE * CFrame.fromMatrix(at, vec(c.right), vec(c.up)), true)
		end
	end
	-- every piece is a request of its own: side by side it takes seconds instead of minutes
	local keys: { string } = {}
	for key in pack.parts do
		if key:match("^S%d+$") then
			table.insert(keys, key)
		end
	end
	local next, made, failed = 0, 0, {}
	local running = 16
	for _ = 1, running do
		task.spawn(function()
			while next < #keys do
				next += 1
				local key = keys[next]
				local done = false
				for _ = 1, 3 do
					local ok, p = pcall(piece, pack, key, true)
					if ok then
						p.Name = "Bark"
						p.Transparency = 1
						p.CastShadow = false
						p.Parent = solid
						made += 1
						done = true
						break
					end
					task.wait(1)
				end
				if not done then
					table.insert(failed, key)
				end
			end
			running -= 1
		end)
	end
	while running > 0 do
		task.wait()
	end
	pack.root:Destroy()
	assert(#failed == 0, `pieces that could not be made: {table.concat(failed, " ")}`)
	local hub = hubOf()
	replace(hub, "HomeTreeSolid")
	solid.Parent = hub
	return `solid: {made} pieces of bark, {#solid:GetChildren() - made} boxes`
end

local function light(parent: Instance, at: Vector3, color: Color3, range: number, brightness: number)
	local p = ghost(parent, "GlowLight", Vector3.one * 0.2, CFrame.new(at))
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
	l.Parent = p
end

local function fireflies(parent: Instance, at: Vector3)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(VEIN[3], VEIN[9])
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.26),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission, e.LightInfluence = 0.7, 0
	e.Lifetime = NumberRange.new(5, 9)
	e.Rate = 6
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 0.15, 0)
	e.Parent = ghost(parent, "Motes", Vector3.new(44, 24, 44), CFrame.new(at + Vector3.new(0, 4, 0)))
end

function HeartKit.heart(): string
	local forest = ServerStorage:FindFirstChild("ForestKit") :: Folder
	local treeParts = (ServerStorage :: any).HubKit.HomeTreeParts :: Folder
	local pack = load(HEART_FBX)
	local heart, growth = Instance.new("Model"), Instance.new("Folder")
	heart.Name, growth.Name = "TreeHeart", "HeartGrowth"
	for key in pack.parts do
		if key:match("^Ref") then
			continue
		end
		local core, band = tonumber(key:match("^Worm_Heart(%d)$")), tonumber(key:match("^E_Vein(%d+)$"))
		local cage = key:match("^E_Roots%d$") ~= nil
		local p = piece(pack, key, cage)
		p.CastShadow = cage
		if core then
			p.Name = `HeartCore{core}`
			p.Material = Enum.Material.Neon
			p.Color = CORE[core]
			p:SetAttribute("CoreColor", CORE[core])
		elseif band then
			local c = VEIN[band]:Lerp(Color3.new(1, 1, 1), 0.18)
			p.Name = string.format("Vein%02d", band) -- Controllers/HomeTreePulse lights them with the tree's own
			p:SetAttribute("VeinColor", c)
			p.Material = Enum.Material.Neon
			p.Color = Color3.new(c.R * 0.6, c.G * 0.6, c.B * 0.6)
		else
			p.Name = key:gsub("^E_", "")
			p.TextureID = BARK
		end
		p.Parent = if core or cage then heart else growth
	end
	for _, v in growth:GetChildren() do -- the conduits belong to the tree, or its light would pass them by
		if v.Name:match("^Vein%d") then
			v.Parent = heart
		end
	end
	pack.root:Destroy()

	for _, v in Data.vines do -- x, height, z, kind, turn, size
		local src = treeParts:FindFirstChild(`Vine{v[4]}`) :: MeshPart
		local c = src:Clone()
		c.Name = "Vine"
		c.Size = src.Size * v[6]
		c.CFrame = BASE
			* CFrame.new(v[1], v[2], v[3])
			* CFrame.Angles(0, math.rad(v[5]), 0)
			* CFrame.new(src.Position * v[6])
			* src.CFrame.Rotation
		c.Parent = growth
	end
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	ground.IgnoreWater = true
	local lit: { Vector3 } = {}
	-- the folders ForestDetail knows: small plants are not drawn from far away
	local folders: { [string]: Folder } = {}
	for _, name in { "Greens", "Flowers", "Mushrooms" } do
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = growth
		folders[name] = f
	end
	local function put(kind: string, cf: CFrame, size: number): Model
		local src = forest:FindFirstChild(kind)
		assert(src and src:IsA("Model"), `{kind} is not in the forest kit`)
		local c = src:Clone()
		c:ScaleTo(size)
		c:PivotTo(cf)
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = p.CanCollide and ROCKS[kind] == true
			end
		end
		c.Parent = if kind:match("^Mush")
			then folders.Mushrooms
			elseif kind:match("^Flowers") then folders.Flowers
			else folders.Greens
		local hue = kind:match("(Teal)$")
			or kind:match("(Cyan)$")
			or kind:match("(Violet)$")
			or kind:match("(Amber)$")
		if hue and #lit < MAX_LIGHTS then
			local at = cf.Position + Vector3.new(0, 3 * size, 0)
			for _, l in lit do
				if (l - at).Magnitude < LIGHT_GAP then
					return c
				end
			end
			table.insert(lit, at)
			light(growth, at, GLOW[hue], 18, 0.6)
		end
		return c
	end
	for _, d in Data.plants do -- kind, x, height, z, turn, size (height: over the ground of the model, 2)
		local hit = Workspace:Raycast(Vector3.new(d[2], 12, d[4]), Vector3.new(0, -20, 0), ground)
		if hit then
			local y = hit.Position.Y + d[3] - 2
			put(d[1], CFrame.new(d[2], y, d[4]) * CFrame.Angles(0, math.rad(d[5]), 0), d[6])
		end
	end
	for _, s in Data.shelves do -- kind, x, y, z, normal, size; a bracket grows along the model's +Z
		local at = BASE * Vector3.new(s[2], s[3], s[4])
		local n = Vector3.new(s[5], s[6], s[7])
		put(s[1], CFrame.lookAt(at, at - n) * CFrame.new(0, 0, -0.35), s[8])
	end

	local middle = HeartConfig.At
	light(heart, middle + Vector3.new(0, 5, 0), VEIN[3], 26, 1)
	fireflies(growth, middle)
	heart.WorldPivot = CFrame.new(middle)
	local hub = hubOf()
	local tree = hub:FindFirstChild("HomeTree") :: Instance
	replace(tree, "TreeHeart")
	replace(hub, "HeartGrowth")
	heart.Parent = tree
	growth.Parent = hub
	CollectionService:AddTag(heart, "Interactable")
	CollectionService:AddTag(heart, "TreeHeart")
	return `heart: {#Data.plants} plants, {#Data.shelves} shelf mushrooms, {#Data.vines} vines, {#lit} lights`
end

return HeartKit
