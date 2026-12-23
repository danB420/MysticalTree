--!strict
-- Forest kit pass 5 (2026-12-23): leaves under the crowns (tools/forestkit/undercrown.py). From the ground the dark
-- core of every leaf clump lay bare; each tree gets a part Under that hangs below its Leaves.
-- Run in Studio Edit mode after KitPass4, once its surfaces are published.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local UNDER = 132044754244047
local LEAVES = "rbxassetid://111032253011996" -- KitAtlas2 with the leaf tint, finer veins and rims (forestkit/leafdetail.py)
local CEDAR = 61.298 -- height in studs of Cedar_U: gives the scale of the file

return function(): string
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	local pack = AssetService:LoadAssetAsync(UNDER)
	local scale = (pack:FindFirstChild("Cedar_U", true) :: MeshPart).Size.Y / CEDAR
	local n = 0
	for _, src in pack:GetDescendants() do
		local name = string.match(src.Name, "^(%a+)_U$")
		local m = if name then kit:FindFirstChild(name) :: Model? else nil
		local leaves = m and m:FindFirstChild("Leaves")
		if m and leaves and leaves:IsA("MeshPart") and src:IsA("MeshPart") then
			local old = m:FindFirstChild("Under")
			if old then
				old:Destroy()
			end
			local p = src:Clone()
			for _, c in p:GetChildren() do
				c:Destroy()
			end
			p.Name = "Under"
			p.Size = src.Size / scale
			p.PivotOffset = CFrame.identity
			p.CFrame = m.WorldPivot * CFrame.new(src.Position / scale)
			p.DoubleSided = true
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Parent = m
			n += 1
		end
	end
	pack:Destroy()
	-- Leaves of trees, logs and arches: a plain texture like the bark. The surface they had before shone white where a
	-- leaf mirrored the sky, and its texture pack could fail to load.
	for _, m in kit:GetChildren() do
		for _, p in m:GetChildren() do
			if p:IsA("MeshPart") and (p.Name == "Leaves" or p.Name == "Under") then
				p.TextureID = LEAVES
				p:ClearAllChildren()
			end
		end
	end
	return `under={n} scale={scale}`
end
