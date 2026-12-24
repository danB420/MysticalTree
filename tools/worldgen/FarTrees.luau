--!strict
-- Light stand-ins for trees far away, drawn on phones only (client Controllers/FarTrees): one mesh for trunk and crown
-- instead of up to fourteen, about a sixth of the triangles. The crown keeps every k-th leaf, grown so that the crown
-- covers as much as before; the trunk is melted together to a coarse one. Both use the leaf atlas: the trunk lies on the
-- pale blossom cell and gets its bark colour from the mesh corners.
-- Run in Studio Edit mode after the last KitPass: publishes one mesh per kind and fills ReplicatedStorage.FarTrees.
-- Each part there: attributes Trunk (size of the trunk it was made for) and Offset (from the trunk to the part).
-- Trees are scaled evenly, so one trunk size is enough to fit the stand-in to any of them.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LEAVES = "rbxassetid://111555468863760" -- LeafAtlas3, 8 x 8 cells
local BLOSSOM = Vector2.new(2.6 / 8, 5.5 / 8)
local BARK = Vector3.new(0.715, 0.745, 0.764) -- mean of the bark tile over the colour of the blossom cell
local CROWN, TRUNK = 1100, 260 -- triangles
local LEAST = 0.25 -- of the leaves stay, else they grow too coarse
local GROW = 0.9 -- of the size that would keep the leaf area
local CORE = 12 -- triangles: bigger pieces are the dark inside of a crown, they stay as they are

local FarTrees = {}

type Corner = { p: Vector3, uv: Vector2, c: Color3 }
type Face = { Corner }

-- the triangles of a mesh, in studs round the middle of the trunk
local function read(part: MeshPart, trunk: MeshPart): { Face }
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local scale = part.Size / part.MeshSize
	local at = trunk.CFrame:ToObjectSpace(part.CFrame)
	local faces: { Face } = {}
	for i, f in em:GetFaces() do
		if i % 2000 == 0 then
			task.wait()
		end
		local vs, us, cs = em:GetFaceVertices(f), em:GetFaceUVs(f), em:GetFaceColors(f)
		local face: Face = {}
		for k = 1, 3 do
			face[k] = {
				p = at * (em:GetPosition(vs[k]) * scale),
				uv = if us[k] then em:GetUV(us[k]) or BLOSSOM else BLOSSOM,
				c = if cs[k] then em:GetColor(cs[k]) or Color3.new(1, 1, 1) else Color3.new(1, 1, 1),
			}
		end
		table.insert(faces, face)
	end
	em:Destroy()
	return faces
end

local function key(p: Vector3, cell: number): Vector3
	return Vector3.new(math.round(p.X / cell), math.round(p.Y / cell), math.round(p.Z / cell))
end

-- triangles that share a corner belong to one leaf
local function leaves(faces: { Face }): { { Face } }
	local parent: { number } = {}
	local function root(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	local owner: { [Vector3]: number } = {}
	for i, f in faces do
		parent[i] = i
		for _, c in f do
			local k = key(c.p, 0.004)
			if owner[k] then
				parent[root(i)] = root(owner[k])
			else
				owner[k] = i
			end
		end
	end
	local groups: { [number]: { Face } } = {}
	for i, f in faces do
		local r = root(i)
		groups[r] = groups[r] or {}
		table.insert(groups[r], f)
	end
	local list = {}
	for _, g in groups do
		table.insert(list, g)
	end
	return list
end

local function middle(faces: { Face }): Vector3
	local sum = Vector3.zero
	for _, f in faces do
		sum += f[1].p + f[2].p + f[3].p
	end
	return sum / (#faces * 3)
end

-- every k-th leaf, evenly from the whole crown
local function thin(faces: { Face }, want: number): { Face }
	local groups, out, total = {}, {} :: { Face }, 0
	for _, g in leaves(faces) do
		if #g > CORE then
			table.move(g, 1, #g, #out + 1, out)
		else
			table.insert(groups, g)
			total += #g
		end
	end
	local keep = math.max((want - #out) / total, LEAST)
	if keep >= 1 then
		return faces
	end
	local grow = math.sqrt(1 / keep) * GROW
	local at: { [any]: Vector3 } = {}
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, g in groups do
		local m = middle(g)
		at[g] = m
		lo, hi = lo:Min(m), hi:Max(m)
	end
	local cell = math.max((hi - lo).Magnitude / 12, 0.1)
	local rank: { [any]: number } = {}
	for _, g in groups do
		local k = key(at[g], cell)
		-- neighbours in the crown stay neighbours in the list
		rank[g] = (k.Y * 64 + k.X) * 64 + k.Z + (at[g].X / cell % 1) * 0.5
	end
	table.sort(groups, function(a, b)
		return rank[a] < rank[b]
	end)
	local due = 0
	for _, g in groups do
		due += #g * keep
		if due > 0 then
			due -= #g
			local m = at[g]
			for _, f in g do
				local new: Face = {}
				for i, c in f do
					new[i] = { p = m + (c.p - m) * grow, uv = c.uv, c = c.c }
				end
				table.insert(out, new)
			end
		end
	end
	return out
end

-- corners in the same cell melt together; the cell grows until few enough triangles are left
local function melt(faces: { Face }, want: number, height: number): { Face }
	local cell = height / 60
	while true do
		local sum: { [Vector3]: { p: Vector3, c: Vector3, n: number } } = {}
		for _, f in faces do
			for _, c in f do
				local k = key(c.p, cell)
				local s = sum[k] or { p = Vector3.zero, c = Vector3.zero, n = 0 }
				s.p += c.p
				s.c += Vector3.new(c.c.R, c.c.G, c.c.B)
				s.n += 1
				sum[k] = s
			end
		end
		local out: { Face } = {}
		local seen: { [string]: boolean } = {}
		for _, f in faces do
			local a, b, c = key(f[1].p, cell), key(f[2].p, cell), key(f[3].p, cell)
			if a ~= b and b ~= c and a ~= c then
				local names = { tostring(a), tostring(b), tostring(c) }
				table.sort(names)
				local id = table.concat(names, "|")
				if not seen[id] then
					seen[id] = true
					local new: Face = {}
					for i, k in { a, b, c } do
						local s = sum[k]
						local v = s.c / s.n * BARK
						new[i] = { p = s.p / s.n, uv = BLOSSOM, c = Color3.new(v.X, v.Y, v.Z) }
					end
					table.insert(out, new)
				end
			end
		end
		if #out <= want then
			return out
		end
		cell *= 1.12
		task.wait()
	end
	error("unreachable")
end

local function build(model: Model, crown: number): (MeshPart, number)
	local trunk = model:FindFirstChild("Trunk") :: MeshPart
	local crownFaces = read(model:FindFirstChild("Leaves") :: MeshPart, trunk)
	local under = model:FindFirstChild("Under")
	if under then
		for _, f in read(under :: MeshPart, trunk) do
			table.insert(crownFaces, f)
		end
	end
	local faces = thin(crownFaces, crown)
	for _, f in melt(read(trunk, trunk), TRUNK, trunk.Size.Y) do
		table.insert(faces, f)
	end
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, f in faces do
		for _, c in f do
			lo, hi = lo:Min(c.p), hi:Max(c.p)
		end
	end
	local mid = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	for _, f in faces do
		local v, u, c = {}, {}, {}
		local n = (f[2].p - f[1].p):Cross(f[3].p - f[1].p)
		local normal = em:AddNormal(if n.Magnitude > 0 then n.Unit else Vector3.yAxis)
		for i = 1, 3 do
			v[i] = em:AddVertex(f[i].p - mid)
			u[i] = em:AddUV(f[i].uv)
			c[i] = em:AddColor(f[i].c, 1)
		end
		local t = em:AddTriangle(v[1], v[2], v[3])
		em:SetFaceUVs(t, u)
		em:SetFaceColors(t, c)
		em:SetFaceNormals(t, { normal, normal, normal })
	end
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(em),
		{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic } :: any
	)
	part:SetAttribute("Trunk", trunk.Size)
	part:SetAttribute("Offset", mid)
	return part, #faces
end

-- names: only these kinds, for a look; publish = false keeps the meshes in this session only
function FarTrees.run(world: Instance, publish: boolean, names: { string }?, crown: number?): string
	local folder = Instance.new("Folder")
	folder.Name = "FarTrees"
	local report = {}
	local done: { [string]: boolean } = {}
	for _, m in world:GetDescendants() do
		if
			not m:IsA("Model")
			or not m.Parent
			or m.Parent.Name ~= "Trees"
			or done[m.Name]
			or not m:FindFirstChild("Trunk")
			or not m:FindFirstChild("Leaves")
			or (names and not table.find(names, m.Name))
		then
			continue
		end
		done[m.Name] = true
		local part, n = build(m, crown or CROWN)
		if publish then
			local size, trunk, offset = part.Size, part:GetAttribute("Trunk"), part:GetAttribute("Offset")
			local result, id = AssetService:CreateAssetAsync(
				part,
				Enum.AssetType.Model,
				{ Name = `MT_Far_{m.Name}`, Description = "Mystical Tree far tree" }
			)
			if result ~= Enum.CreateAssetResult.Success then
				error(`{m.Name}: {result}`)
			end
			part = AssetService:LoadAssetAsync(id):FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
			part.Size = size
			part:SetAttribute("Trunk", trunk)
			part:SetAttribute("Offset", offset)
			part:SetAttribute("AssetId", id)
		end
		part.Name = m.Name
		part.TextureID = LEAVES
		part.Material = Enum.Material.Fabric
		part.Color = Color3.new(1, 1, 1)
		part.DoubleSided = true
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = true -- the low moon throws their shadows far
		part.Parent = folder
		table.insert(report, `{m.Name}={n}`)
		task.wait()
	end
	local place = if publish then ReplicatedStorage else ServerStorage
	local old = place:FindFirstChild("FarTrees")
	if old and not names then
		old:Destroy()
	end
	folder.Parent = place
	return table.concat(report, " ")
end

return FarTrees
