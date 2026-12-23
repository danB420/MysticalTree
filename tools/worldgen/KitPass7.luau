--!strict
-- Forest kit pass 7 (2026-12-23): the tree materials of dan's material board. Faceted bark tile (forestkit/barkfacet.py),
-- species colours, light roots, dark crevices and moss in the mesh corners (forestkit/barkuv.py), leaves that change from
-- clump to clump between forest green, sage and olive (forestkit/leafboard.py), conduits from turquoise at the roots over
-- cyan to a little lavender in the crown, like the Home Tree. Changes the kit and the built World in place; shapes,
-- sizes and positions stay. Replaces KitPass6. Run in Studio Edit mode.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local TRUNKS, LEAFMESH, CORES = 125044044614680, 117720183284204, 124581104379282
-- the same tile neutral, warmer and cooler, so that neighbours of one kind differ a little
local BARK = { "rbxassetid://135150275185745", "rbxassetid://121225526149254", "rbxassetid://77782445180445" }
local LEAVES = "rbxassetid://111555468863760"
local OLD_BARK = "rbxassetid://74376771935799"
local OLD_LEAVES = {
	["rbxassetid://101356920561726"] = true,
	["rbxassetid://111032253011996"] = true,
	["rbxassetid://112561600399782"] = true,
}
-- Vein01 (root tips) .. Vein10 (crown), the veinColors of HomeTreeData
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
-- bark colour of each kind over the mean of the ridge texture
local RIDGE_TINT: { [string]: Vector3 } = {
	AncientTree = Vector3.new(0.95, 0.76, 0.99),
	ArchC = Vector3.new(0.96, 0.80, 1.04),
	Ash = Vector3.new(1.06, 0.92, 1.26),
	BroadA = Vector3.new(0.96, 0.76, 0.98),
	BroadB = Vector3.new(1.07, 0.88, 1.10),
	Cedar = Vector3.new(1.03, 0.72, 1.01),
	CrookedA = Vector3.new(1.02, 0.83, 1.14),
	CrookedB = Vector3.new(1.00, 0.79, 1.03),
	Hawthorn = Vector3.new(1.09, 0.89, 1.16),
	LogA = Vector3.new(0.94, 0.80, 1.02),
	Oak = Vector3.new(0.92, 0.72, 0.92),
	RootArchA = Vector3.new(0.94, 0.76, 0.99),
	RootArchB = Vector3.new(1.02, 0.84, 1.09),
	Rowan = Vector3.new(1.10, 0.75, 0.99),
	Slim = Vector3.new(1.30, 1.15, 1.30),
	Snag = Vector3.new(1.12, 1.01, 1.30),
	Stilt = Vector3.new(1.03, 0.85, 1.05),
	Stump = Vector3.new(1.00, 0.83, 1.06),
	Tangle = Vector3.new(0.96, 0.76, 1.02),
	Twin = Vector3.new(1.21, 0.97, 1.18),
	WillowA = Vector3.new(1.08, 0.91, 1.24),
	WillowB = Vector3.new(0.98, 0.81, 1.12),
	WillowGrand = Vector3.new(1.04, 0.87, 1.23),
	Yew = Vector3.new(0.79, 0.58, 0.87),
}
local PART = { T = "Trunk", L = "Leaves", U = "Under" }

return function(): string
	-- mesh["Oak"].Trunk ..; the collision must be asked for while the part is made
	local mesh: { [string]: { [string]: MeshPart } } = {}
	for _, id in { TRUNKS, LEAFMESH, CORES } do
		local pack = AssetService:LoadAssetAsync(id)
		for _, d in pack:GetDescendants() do
			local name, sort = string.match(d.Name, "^(%a+)_([TLU])$")
			local vein, band = string.match(d.Name, "^(%a+)_V(%d+)$")
			if vein and d:IsA("MeshPart") then
				mesh[vein] = mesh[vein] or {}
				mesh[vein]["Vein" .. band] = d:Clone()
			elseif name and sort and d:IsA("MeshPart") then
				mesh[name] = mesh[name] or {}
				mesh[name][PART[sort]] = AssetService:CreateMeshPartAsync(
					d.MeshContent,
					{
						CollisionFidelity = if sort == "T"
							then Enum.CollisionFidelity.PreciseConvexDecomposition
							else Enum.CollisionFidelity.Box,
					} :: any
				)
			end
		end
		pack:Destroy()
	end
	local n = { Trunk = 0, Leaves = 0, Under = 0, vein = 0, ridge = 0, other = 0 }
	local missing: { [string]: boolean } = {}
	for _, top in { ServerStorage:FindFirstChild("ForestKit"), workspace:FindFirstChild("World") } do
		for i, p in top:GetDescendants() do
			if i % 500 == 0 then
				task.wait()
			end
			if not p:IsA("MeshPart") or not p.Parent then
				continue
			end
			local kind = p.Parent.Name
			local src = mesh[kind] and mesh[kind][p.Name]
			local band = tonumber(string.match(p.Name, "^Vein(%d+)$"))
			local sa: any = p:FindFirstChildOfClass("SurfaceAppearance")
			if src and (p.Name == "Trunk" or p.Name == "Leaves" or p.Name == "Under") then
				local size, cf = p.Size, p.CFrame
				p:ApplyMesh(src)
				p.Size, p.CFrame = size, cf
				p.Color = Color3.new(1, 1, 1)
				p.Material = Enum.Material.Fabric
				if p.Name == "Trunk" then
					local at = p.Position
					p.TextureID = BARK[math.floor(math.abs(at.X * 0.37 + at.Z * 0.73)) % #BARK + 1]
				else
					p.TextureID = LEAVES
				end
				(n :: any)[p.Name] += 1
			elseif band and VEIN[band] and p.Parent:FindFirstChild("Trunk") then
				-- a plain unlit part instead of a surface: the painted core could only glow green
				if sa then
					sa:Destroy()
				end
				if src then
					local size, cf = p.Size, p.CFrame
					p:ApplyMesh(src)
					p.Size, p.CFrame = size, cf
				end
				local c = VEIN[band]:Lerp(Color3.new(1, 1, 1), 0.18)
				p:SetAttribute("VeinColor", c)
				p.TextureID = ""
				p.Material = Enum.Material.Neon
				p.Color = Color3.new(c.R * 0.4, c.G * 0.4, c.B * 0.4)
				n.vein += 1
			elseif p.Name == "Ridge" and sa and RIDGE_TINT[kind] then
				local t = RIDGE_TINT[kind]
				p:SetAttribute("Tint", t)
				-- the same reckoning as in EnchantedForest
				sa.Color = Color3.fromRGB(
					math.min(215 * t.X, 255),
					math.min(225 * t.Y, 255),
					math.min(225 * t.Z, 255)
				)
				sa.EmissiveTint = VEIN[4]
				n.ridge += 1
			elseif OLD_LEAVES[p.TextureID] then
				p.TextureID = LEAVES
				n.other += 1
			elseif p.TextureID == OLD_BARK then
				p.TextureID = BARK[1]
				n.other += 1
				if p.Name == "Trunk" then
					missing[kind] = true
				end
			end
		end
	end
	local left = {}
	for name in missing do
		table.insert(left, name)
	end
	return `trunks={n.Trunk} leaves={n.Leaves} under={n.Under} veins={n.vein} ridges={n.ridge} other={n.other} no mesh for: {table.concat(
		left,
		" "
	)}`
end
