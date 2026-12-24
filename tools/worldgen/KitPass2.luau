--!strict
-- Forest kit pass 2 (2026-12-22): luminous mushrooms in 8 shapes x 5 colours, bark with sap veins, brighter petals.
-- Run once in Studio Edit mode; it rewrites the matching models in ServerStorage.ForestKit.
-- The FBX import is clamped to 2048 studs, so meshes are scaled back by the known height of MushGiantBell.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local function id(n: string): string
	return "rbxassetid://" .. n
end

local MESHES = 77830946888253 -- KitMushrooms.fbx
local IMPORT_SCALE = 28 / 2048
local MUSH_GLOW, PETAL_GLOW = id("88186799231055"), id("95462261635578")
local COLOURS: { [string]: string } = {
	Cyan = id("104945712231264"),
	Violet = id("136304747648453"),
	Pink = id("139479065615628"),
	Teal = id("131034353024455"),
	Amber = id("140094380805289"),
}
local BARK: { [string]: { string } } = { -- { bark with pale sap channels, vein mask }
	AncientTree = { id("115709516706835"), id("100428115835520") },
	BroadA = { id("102605915067605"), id("108865045206065") },
	BroadB = { id("92657331368915"), id("116536235097712") },
	WillowA = { id("128362213362668"), id("79485323782918") },
	WillowB = { id("97515704049587"), id("117067271028511") },
	RootArchA = { id("74994952259892"), id("88691495626020") },
	RootArchB = { id("122112494799676"), id("75322144038372") },
}
local PETALS = { "FlowersPink", "FlowersViolet", "Lotus" }

return function(): number
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	local pack = AssetService:LoadAssetAsync(MESHES)
	local n = 0
	for _, mesh in pack:GetDescendants() do
		if mesh:IsA("MeshPart") then
			for colour, map in COLOURS do
				local name = mesh.Name .. colour
				local old = kit:FindFirstChild(name)
				if old then
					old:Destroy()
				end
				local model = Instance.new("Model")
				model.Name = name
				local p = mesh:Clone()
				p.Name = "Mesh"
				p.Size = mesh.Size * IMPORT_SCALE
				p.PivotOffset = CFrame.identity
				p.CFrame = CFrame.new(mesh.Position * IMPORT_SCALE) -- mesh origin = the point on the ground
				p.Anchored = true
				for _, c in p:GetChildren() do
					c:Destroy()
				end
				local sa: any = Instance.new("SurfaceAppearance")
				sa.ColorMap = map
				sa.EmissiveMaskContent = Content.fromUri(MUSH_GLOW)
				sa.Parent = p
				p.Parent = model
				model.WorldPivot = CFrame.identity
				model.Parent = kit
				n += 1
			end
		end
	end
	pack:Destroy()
	for name, maps in BARK do
		local trunk = (kit:FindFirstChild(name) :: any).Trunk :: MeshPart
		local sa: any = trunk:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
		sa.ColorMap = maps[1]
		sa.EmissiveMaskContent = Content.fromUri(maps[2])
		sa.Parent = trunk
		trunk.TextureID = maps[1]
	end
	for _, name in PETALS do
		local sa: any = (kit:FindFirstChild(name) :: any).Mesh:FindFirstChildOfClass("SurfaceAppearance")
		sa.EmissiveMaskContent = Content.fromUri(PETAL_GLOW)
	end
	return n
end
