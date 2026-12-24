--!strict
-- Forest kit pass 6 (2026-12-23): bark that stays sharp up close. dan: the old one looked "like a game from 2004", one
-- picture stretched over a whole tree. The same trunks now carry a small tiled bark along their grain
-- (tools/forestkit/barktile.py, barkuv.py); their own colour, moss and shade sit in the corner colours of the mesh.
-- A plain TextureID on purpose: a SurfaceAppearance leaves the corner colours out, and its texture pack can fail.
-- Run in Studio Edit mode after KitPass5. Dresses the kit and the trees already standing in the world.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local TRUNKS = 70464498885932
local BARK = "rbxassetid://74376771935799"
local LEAVES_OLD, LEAVES = "rbxassetid://101356920561726", "rbxassetid://111032253011996"

return function(): string
	local pack = AssetService:LoadAssetAsync(TRUNKS)
	local mesh: { [string]: MeshPart } = {}
	for _, d in pack:GetDescendants() do
		local name = string.match(d.Name, "^(%a+)_T$")
		if name and d:IsA("MeshPart") then
			-- setting CollisionFidelity on the loaded part is ignored: it must be asked for while the part is made
			mesh[name] = AssetService:CreateMeshPartAsync(
				d.MeshContent,
				{ CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition } :: any
			)
		end
	end
	local n, leaves = 0, 0
	local missing: { [string]: boolean } = {}
	for _, top in { ServerStorage:FindFirstChild("ForestKit"), workspace:FindFirstChild("World") } do
		for i, p in top:GetDescendants() do
			if i % 2000 == 0 then
				task.wait()
			end
			if not p:IsA("MeshPart") or not p.Parent then
				continue
			end
			if p.TextureID == LEAVES_OLD then
				p.TextureID = LEAVES
				leaves += 1
			elseif p.Name == "Trunk" then
				local src = mesh[p.Parent.Name]
				if src then
					local size, cf = p.Size, p.CFrame
					p:ApplyMesh(src)
					p.Size, p.CFrame = size, cf
					p.TextureID = BARK
					p.Color = Color3.new(1, 1, 1)
					p.Material = Enum.Material.Fabric
					p.MaterialVariant = ""
					n += 1
				else
					missing[p.Parent.Name] = true
				end
			end
		end
	end
	pack:Destroy()
	local left = {}
	for name in missing do
		table.insert(left, name)
	end
	return `trunks={n} leaves={leaves} no mesh for: {table.concat(left, " ")}`
end
