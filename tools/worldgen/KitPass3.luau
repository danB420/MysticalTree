--!strict
-- Forest kit pass 3 (2026-12-22): raised life veins on every trunk, vein-free bark, logs, dead wood, rocks and more
-- plants (tools/forestkit/{kit3,species,veins3d}.py). Run once in Studio Edit mode; it adds to ServerStorage.ForestKit.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local function id(n: string): string
	return "rbxassetid://" .. n
end

local TREES, SPECIES, PROPS, VEINS, TEXTURES =
	122608943986124, 132407569151231, 136709282907013, 105264784334541, 110238388973023
local HALO_TINT = Color3.fromRGB(52, 190, 226)
local ATLAS, GLOW = id("100512499013118"), id("82025688692114")
-- FBX imports are clamped to 2048 studs: the known size of one mesh gives each file's scale
local BARK: { [string]: string } = {
	CrookedA = id("107094256281647"),
	CrookedB = id("113448300088164"),
	Slim = id("97167894441679"),
	Twin = id("134161576257768"),
	Stilt = id("92917386295220"),
	Snag = id("92940170193509"),
	Stump = id("90607932225700"),
	LogA = id("132093077514653"),
	LogB = id("96014505963690"),
	ArchC = id("86208070387526"),
	Tangle = id("108540405945711"),
}
local NEW: { string } = { "WillowGrand", "Oak", "Ash", "Hawthorn", "Rowan", "Yew", "Cedar", "Hazel" }
local OLD_BARK: { [string]: string } = { -- bark without the painted veins of pass 2
	AncientTree = id("140464756250839"),
	BroadA = id("136504087837238"),
	BroadB = id("90576205267724"),
	RootArchA = id("91167029453892"),
	RootArchB = id("122965984605001"),
	WillowA = id("77110595152201"),
	WillowB = id("76060010488893"),
}

-- Studio uploads a texture pack for every new SurfaceAppearance and refuses when too many come at once; a surface
-- whose pack failed renders plain grey, in all its clones too. So publish them one by one, and again where it failed.
local function publish(kit: Instance)
	local failed = 0
	local log = game:GetService("LogService").MessageOut:Connect(function(text)
		if string.find(text, "Failed to upload TexturePack", 1, true) then
			failed += 1
		end
	end)
	local seen: { [string]: SurfaceAppearance } = {}
	for _, old in kit:GetDescendants() do
		if old:IsA("SurfaceAppearance") then
			local mask = (old :: any).EmissiveMaskContent
			local key = old.ColorMap .. "|" .. tostring(mask and mask.Uri)
			local parent = old.Parent
			if not seen[key] then
				for try = 1, 6 do
					local before = failed
					local new: any = Instance.new("SurfaceAppearance")
					new.ColorMap = old.ColorMap
					new.EmissiveMaskContent = mask
					new.EmissiveTint = (old :: any).EmissiveTint
					new.EmissiveStrength = (old :: any).EmissiveStrength
					new.Color = old.Color
					new.Parent = parent
					old.Parent = nil
					old = new
					task.wait(1.2)
					if failed == before then
						break
					end
					new.Parent = nil
					task.wait(12 * try)
				end
				old.Parent = parent
				seen[key] = old
			else
				local copy = seen[key]:Clone()
				old:Destroy()
				copy.Parent = parent
			end
		end
	end
	log:Disconnect()
	print("texture packs left ungenerated after retries:", failed)
end

return function(): string
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	-- textures come as one GLB: a small quad per picture, named after it
	local tex: { [string]: string } = {}
	local sheet = AssetService:LoadAssetAsync(TEXTURES)
	for _, d in sheet:GetDescendants() do
		if d:IsA("MeshPart") then
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			tex[d.Name] = if sa and sa.ColorMap ~= "" then sa.ColorMap else d.TextureID
		end
	end
	sheet:Destroy()
	local function part(src: MeshPart, scale: number, name: string): MeshPart
		local solid = name == "Trunk"
		local p = if solid
			then AssetService:CreateMeshPartAsync(
				src.MeshContent,
				{ CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition } :: any
			)
			else src:Clone()
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		p.Name = name
		p.Size = src.Size / scale
		p.PivotOffset = CFrame.identity
		p.CFrame = CFrame.new(src.Position / scale) -- mesh origin = the point on the ground
		p.Anchored = true
		return p
	end
	local function model(name: string): Model
		local m = kit:FindFirstChild(name) :: Model?
		if m then
			return m
		end
		local new = Instance.new("Model")
		new.Name = name
		new.WorldPivot = CFrame.identity
		new.Parent = kit
		return new
	end
	local function dress(p: MeshPart, map: string, glow: string?)
		p.TextureID = map
		local sa: any = Instance.new("SurfaceAppearance")
		sa.ColorMap = map
		if glow then
			sa.EmissiveMaskContent = Content.fromUri(glow)
			sa.EmissiveStrength = 0
		end
		sa.Parent = p
	end
	local n = 0
	-- trees, logs, arches: <Name>_Trunk + <Name>_Leaves
	local function trees(
		asset: number,
		ref: string,
		height: number,
		names: { [string]: string },
		atlas: string
	)
		local pack = AssetService:LoadAssetAsync(asset)
		local scale = (pack:FindFirstChild(ref, true) :: MeshPart).Size.Y / height
		for name, bark in names do
			local old = kit:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local m = model(name)
			local trunk = part(pack:FindFirstChild(name .. "_Trunk", true) :: MeshPart, scale, "Trunk")
			dress(trunk, bark)
			trunk.Parent = m
			local leaves = part(pack:FindFirstChild(name .. "_Leaves", true) :: MeshPart, scale, "Leaves")
			dress(leaves, atlas, GLOW)
			leaves.Parent = m
			m.WorldPivot = CFrame.identity
			n += 1
		end
		pack:Destroy()
	end
	trees(TREES, "Stilt_Trunk", 88.7, BARK, ATLAS)
	local species: { [string]: string } = {}
	for _, name in NEW do
		species[name] = tex[name .. "_Bark"]
	end
	trees(SPECIES, "Cedar_Trunk", 90, species, tex.KitAtlas2)
	local pack = AssetService:LoadAssetAsync(PROPS)
	local scale = (pack:FindFirstChild("BoulderBig", true) :: MeshPart).Size.X / 25.7
	for _, src in pack:GetDescendants() do
		if src:IsA("MeshPart") then
			local old = kit:FindFirstChild(src.Name)
			if old then
				old:Destroy()
			end
			local m = model(src.Name)
			local p = part(src, scale, "Mesh")
			dress(p, ATLAS, GLOW)
			p.Parent = m
			m.WorldPivot = CFrame.identity
			n += 1
		end
	end
	pack:Destroy()
	for name, map in OLD_BARK do
		local trunk = (kit:FindFirstChild(name) :: any).Trunk :: MeshPart
		for _, c in trunk:GetChildren() do
			c:Destroy()
		end
		dress(trunk, map)
	end
	-- raised veins: Vein01..Vein10 turquoise, Lav1..Lav5 lavender, the bands the light passes through one after the
	-- other; the halo is the light they throw into the bark
	pack = AssetService:LoadAssetAsync(VEINS)
	scale = (pack:FindFirstChild("GroundVein_V01", true) :: MeshPart).Size.X / 6.6
	for _, m in kit:GetChildren() do
		for _, c in m:GetChildren() do
			if string.match(c.Name, "^Vein%d+$") or string.match(c.Name, "^Lav%d$") then
				c:Destroy()
			end
		end
	end
	local bands, halos = 0, 0
	for _, src in pack:GetDescendants() do
		local name, sort, band = string.match(src.Name, "^(%a+)_([VL])(%d+)$")
		if name and src:IsA("MeshPart") and (name == "GroundVein" or kit:FindFirstChild(name)) then
			local m = model(name)
			local p = part(src, scale, (if sort == "V" then "Vein" else "Lav") .. band)
			p.Material = Enum.Material.Neon
			p.Color = if sort == "V" then Color3.fromRGB(74, 96, 84) else Color3.fromRGB(92, 88, 104)
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.CFrame = m.WorldPivot * p.CFrame
			p.Parent = m
			bands += 1
		end
	end
	pack:Destroy()
	for _, m in kit:GetChildren() do
		local halo = tex[m.Name .. "_Halo"]
		local trunk = m:FindFirstChild("Trunk")
		local sa: any = trunk and trunk:FindFirstChildOfClass("SurfaceAppearance")
		if halo and sa then
			sa.EmissiveMaskContent = Content.fromUri(halo)
			sa.EmissiveTint = HALO_TINT
			sa.EmissiveStrength = 0
			halos += 1
		end
	end
	publish(kit)
	return `models={n} vein bands={bands} halos={halos}`
end
