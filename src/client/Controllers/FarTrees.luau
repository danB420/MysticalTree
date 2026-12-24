--!strict
-- Phones and tablets: a tree far away is drawn as one light mesh for trunk and crown (ReplicatedStorage.FarTrees, made by
-- tools/worldgen/FarTrees) instead of up to fourteen parts. Measured 2026-12-24: trees beyond 350 studs were two thirds
-- of all triangles in the heaviest views. Numbers: Config/ForestDetail.FarTree. Computers never run any of this.
-- Near trees keep every leaf, but their shadow comes from the Under leaves, a sixth of the triangles.
-- Trees stream in and out piece by piece; a tree whose pieces are missing keeps its stand-in.
-- FarTrees.Range = where trees change (huge while switched off); VeinPulse hides the veins of trees from there on.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.ForestDetail)
local ForestDetail = require(script.Parent.ForestDetail)
local UiScale = require(script.Parent.UiScale)

local FarTrees = {}
FarTrees.Range = math.huge

type Tree = {
	pos: Vector3,
	far: boolean,
	stand: BasePart,
	parts: { [BasePart]: boolean }, -- without the veins, those belong to VeinPulse
}

local BACK = 1 / Config.Hysteresis

local list: { Tree } = {}
local byPlace: { [number]: Tree } = {} -- a tree that streams back in is a new Model in the same place
local byModel: { [Instance]: Tree } = {}
local byPart: { [Instance]: Tree } = {}
local templates: Instance
local home: Folder

local function whole(t: Tree): boolean
	local trunk, leaves = false, false
	for p in t.parts do
		trunk = trunk or p.Name == "Trunk"
		leaves = leaves or p.Name == "Leaves"
	end
	return trunk and leaves
end

local function show(t: Tree)
	t.stand.Parent = if t.far then home else nil
	for p in t.parts do
		p.LocalTransparencyModifier = if t.far then 1 else 0
	end
end

local function shade(m: Instance)
	local leaves, under = m:FindFirstChild("Leaves"), m:FindFirstChild("Under")
	if leaves and under and leaves:IsA("BasePart") and under:IsA("BasePart") and leaves.CastShadow then
		leaves.CastShadow = false
		under.CastShadow = true
	end
end

local function add(p: Instance)
	local m = p.Parent
	if not m or not p:IsA("BasePart") or string.match(p.Name, "^Vein%d") then
		return
	end
	local t = byModel[m]
	if t then
		t.parts[p] = true
		byPart[p] = t
		if t.far then
			p.LocalTransparencyModifier = 1
		end
		shade(m)
		return
	end
	local trunk = m:FindFirstChild("Trunk")
	local template = templates:FindFirstChild(m.Name)
	if not (trunk and trunk:IsA("BasePart") and template and template:IsA("BasePart")) then
		return -- its trunk is still to come, or a kind without a stand-in
	end
	local pos = trunk.Position
	local place = math.round(pos.X * 4) * 65536 + math.round(pos.Z * 4)
	t = byPlace[place]
	if not t then
		local scale = trunk.Size.Y / (template:GetAttribute("Trunk") :: Vector3).Y
		local stand = template:Clone()
		stand.Size = template.Size * scale
		stand.CFrame = trunk.CFrame * CFrame.new((template:GetAttribute("Offset") :: Vector3) * scale)
		t = { pos = pos, far = false, stand = stand, parts = {} }
		byPlace[place] = t :: Tree
		table.insert(list, t :: Tree)
	end
	byModel[m] = t :: Tree
	for _, d in m:GetChildren() do
		add(d)
	end
end

local function remove(d: Instance)
	local t = byPart[d]
	if t then
		t.parts[d :: BasePart] = nil
		byPart[d] = nil
	end
	byModel[d] = nil
end

local function sweep()
	local cursor = 0
	local last = Vector3.one * math.huge
	RunService.Heartbeat:Connect(function(dt)
		FarTrees.Range = Config.FarTree.Range[ForestDetail.Tier]
		local count = #list
		if count == 0 then
			return
		end
		local eye = workspace.CurrentCamera.CFrame.Position
		local jumped = (eye - last).Magnitude > Config.Jump
		last = eye
		local budget = if jumped then math.huge else Config.FarTree.Budget
		for _ = 1, if jumped then count else math.min(count, math.ceil(count * dt / Config.FarTree.Sweep)) do
			cursor = cursor % count + 1
			local t = list[cursor]
			local range = FarTrees.Range * (if t.far then BACK else 1)
			local far = (t.pos - eye).Magnitude > range or not whole(t)
			if far ~= t.far then
				t.far = far
				show(t)
				budget -= 1
				if budget <= 0 then
					break
				end
			end
		end
	end)
end

function FarTrees.start()
	if not UiScale.touch() then
		return
	end
	local found = ReplicatedStorage:WaitForChild("FarTrees", 30)
	local world = workspace:WaitForChild("World", 30)
	if not found or not world then
		return
	end
	templates = found
	-- a stand-in whose mesh is not there yet would leave a hole in the forest
	ContentProvider:PreloadAsync(templates:GetChildren())
	home = Instance.new("Folder")
	home.Name = "FarTrees"
	home.Parent = workspace

	local function watch(folder: Instance)
		if folder.Name ~= "Trees" then
			return
		end
		folder.DescendantAdded:Connect(add)
		folder.DescendantRemoving:Connect(remove)
		for _, d in folder:GetDescendants() do
			add(d)
		end
	end
	local function tend(area: Instance)
		area.ChildAdded:Connect(watch)
		for _, f in area:GetChildren() do
			watch(f)
		end
	end
	world.ChildAdded:Connect(tend)
	for _, area in world:GetChildren() do
		tend(area)
	end
	sweep()
end

return FarTrees
