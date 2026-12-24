--!strict
-- Golden Apple trees. A tree is anything tagged "FoodNode" (attribute NodeId); every player has their own apples
-- on every tree, so nobody can pick a tree empty for someone else. If the world has no trees, stand-ins are made
-- on open ground near the spots in Content/Foods. The client hides picked apples (Controllers/FoodNodes).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local Foods = require(Shared.Content.Foods)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local Sync = require(script.Parent.Sync)
local Travel = require(script.Parent.Travel)

local TAG = "FoodNode"
local DEFAULT_FOOD = "GoldenApple"
local REACH_SLACK = 6 -- latency allowance over the client's own reach
local APPLES_PER_TREE = 5

local Gathering = {}

type Node = { id: string, inst: Instance, foodId: string }
local nodes: { [string]: Node } = {}
-- by user id, so leaving and coming back doesn't refill the trees: nodeId -> os.time() when the apples are back
local readyAt: { [number]: { [string]: number } } = {}
local rng = Random.new()

local function positionOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function register(inst: Instance)
	local id = inst:GetAttribute("NodeId")
	if type(id) ~= "string" or (nodes[id] and nodes[id].inst ~= inst) then
		local n = 1
		while nodes[`apple_{n}`] do
			n += 1
		end
		id = `apple_{n}`
		inst:SetAttribute("NodeId", id)
	end
	local food = inst:GetAttribute("FoodId")
	nodes[id :: string] = {
		id = id :: string,
		inst = inst,
		foodId = if type(food) == "string" and Foods[food] then food else DEFAULT_FOOD,
	}
end

local function gather(player: Player, nodeId: any)
	if type(nodeId) ~= "string" then
		return
	end
	local node = nodes[nodeId]
	local at = node and positionOf(node.inst)
	local _, _, root = Character.getAlive(player)
	if not node or not at or not root or not PlayerData.get(player) then
		return
	end
	local d = root.Position - at
	if
		Vector3.new(d.X, 0, d.Z).Magnitude > EconomyConfig.Gather.ReachStuds + REACH_SLACK
		or math.abs(d.Y) > 40
	then
		return
	end
	local mine = readyAt[player.UserId]
	if not mine then
		mine = {}
		readyAt[player.UserId] = mine
	end
	local now = os.time()
	if now < (mine[nodeId] or 0) then
		return
	end
	mine[nodeId] = now + EconomyConfig.Gather.RespawnSeconds
	local n = rng:NextInteger(EconomyConfig.Gather.Min, EconomyConfig.Gather.Max)
	Rewards.give(player, { food = { [node.foodId] = n } }, "gather")
	Bus.fire("gathered", player, node.foodId, n)
	Sync.push(player)
end

-- Everything a player does to the world arrives on one remote (WorldAction). Other systems add their own verbs in init().
type Action = (Player, any) -> ()
local actions: { [string]: Action } = { gather = gather }
function Gathering.addAction(name: string, fn: Action)
	actions[name] = fn
end

-- Stand-in trees ---------------------------------------------------------------------------------------------

local function anchorPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- The best tree art we have: the hub kit's or prop library's apple tree, else a small tree of the forest kit.
local function treeArt(): (Model?, number)
	for _, folderName in { "HubKit", "PropLibrary" } do
		local folder = ServerStorage:FindFirstChild(folderName)
		local art = folder and folder:FindFirstChild("GoldenAppleTree")
		if art and art:IsA("Model") then
			return art, 22
		end
	end
	local kit = ServerStorage:FindFirstChild("ForestKit")
	for _, name in { "Hawthorn", "Hazel", "Rowan" } do
		local art = kit and kit:FindFirstChild(name)
		if art and art:IsA("Model") then
			return art, 20
		end
	end
	return nil, 20
end

local function plainTree(model: Model, ground: Vector3)
	model:SetAttribute("PLACEHOLDER", true)
	local bark, leaf = Color3.fromRGB(110, 80, 56), Color3.fromRGB(112, 140, 70)
	local base = CFrame.new(ground)
	anchorPart(model, "Trunk", Vector3.new(1.8, 9, 1.8), base * CFrame.new(0, 4.2, 0), bark)
	for i, off in
		{
			Vector3.new(0, 12, 0),
			Vector3.new(3.4, 10.4, 1.2),
			Vector3.new(-2.8, 10.8, 2),
			Vector3.new(0.4, 10.2, -3.4),
		}
	do
		local s = if i == 1 then 8 else 6
		anchorPart(
			model,
			"Leaves",
			Vector3.new(s, s * 0.7, s),
			base * CFrame.new(off) * CFrame.Angles(i * 0.4, i * 1.3, i * 0.3),
			leaf
		)
	end
end

local function hasApples(model: Model): boolean
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name:sub(1, 5) == "Apple" then
			return true
		end
	end
	return false
end

-- Hangs separate apples under the crown, so picked ones can disappear.
local function hangApples(model: Model, ground: Vector3)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { model }
	local gold = Foods[DEFAULT_FOOD].color
	for i = 1, APPLES_PER_TREE do
		local a = i / APPLES_PER_TREE * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(3, 4.6)
		local under = ground + Vector3.new(math.cos(a) * r, 4.5, math.sin(a) * r)
		local hit = Workspace:Raycast(under, Vector3.new(0, 14, 0), ray)
		local y =
			math.clamp(if hit then hit.Position.Y - 0.5 else ground.Y + 8, ground.Y + 5.5, ground.Y + 12)
		local at = CFrame.new(under.X, y, under.Z)
		local apple = anchorPart(model, "Apple", Vector3.new(1.1, 1, 1.1), at, gold)
		apple.Shape = Enum.PartType.Ball
		apple.Size = Vector3.one * 1.05
		anchorPart(
			model,
			"AppleStem",
			Vector3.new(0.12, 0.7, 0.12),
			at * CFrame.new(0, 0.7, 0),
			Color3.fromRGB(86, 64, 46)
		)
	end
end

local function plantTree(parent: Instance, ground: Vector3, index: number)
	local model = Instance.new("Model")
	model.Name = "GoldenAppleTree"
	model.Parent = parent
	local art, height = treeArt()
	if art then
		local copy = art:Clone()
		copy.Parent = model
		local _, size = copy:GetBoundingBox()
		copy:ScaleTo(copy:GetScale() * height * rng:NextNumber(0.92, 1.1) / math.max(1, size.Y))
		copy:PivotTo(CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		-- stand it on the ground whatever its origin is, a little sunk so the roots meet the soil
		local cf, s = copy:GetBoundingBox()
		copy:PivotTo(copy:GetPivot() + Vector3.new(0, ground.Y - 0.5 - (cf.Position.Y - s.Y / 2), 0))
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false -- leaves never collide; the trunk gets its own collider below
				d.CanTouch = false
			end
		end
	else
		plainTree(model, ground)
	end
	if not hasApples(model) then
		hangApples(model, ground)
	end
	local trunk = anchorPart(
		model,
		"TrunkCollider",
		Vector3.new(10, 2, 2),
		CFrame.new(ground + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.new()
	)
	trunk.Shape = Enum.PartType.Cylinder
	trunk.Transparency = 1
	trunk.CanCollide = true
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 212, 120)
	light.Range = 16
	light.Brightness = 0.6
	light.Parent = trunk
	model.PrimaryPart = trunk
	model.WorldPivot = CFrame.new(ground)
	trunk.PivotOffset = trunk.CFrame:ToObjectSpace(CFrame.new(ground))
	model:SetAttribute("NodeId", `apple_{index}`)
	model:SetAttribute("FoodId", DEFAULT_FOOD)
	CollectionService:AddTag(model, TAG)
end

local function plantStandIns()
	local world = Workspace:FindFirstChild("World")
	local folder = Instance.new("Folder")
	folder.Name = "GoldenAppleTrees"
	folder.Parent = (world and world:FindFirstChild("EnchantedForest")) or world or Workspace
	local planted = 0
	for i, spot in Foods[DEFAULT_FOOD].spots do
		if planted >= EconomyConfig.Gather.StandInTrees then
			break
		end
		-- start a few steps off the path the spot was picked on
		local side = if i % 2 == 0 then 1 else -1
		local off = Vector3.new(-spot.Z, 0, spot.X).Unit * 14 * side
		local ground = Travel.findGround(spot + off, {
			clear = 4,
			search = 60,
			terrainOnly = true,
			minNormalY = 0.9,
		})
		if ground then
			planted += 1
			plantTree(folder, ground, planted)
		end
		task.wait()
	end
	if planted < EconomyConfig.Gather.StandInTrees then
		warn(`[Gathering] only {planted} of {EconomyConfig.Gather.StandInTrees} apple trees found room`)
	end
end

function Gathering.init()
	Net.on("WorldAction", function(action, arg)
		return type(action) == "string"
			and #action <= 24
			and (
				arg == nil
				or (type(arg) == "string" and #arg <= 64)
				or (type(arg) == "number" and arg == arg)
			)
	end, function(player, action, arg)
		local answer = actions[action]
		if answer then
			answer(player, arg)
		end
	end)
	Sync.register("gather", function(player)
		local mine = readyAt[player.UserId]
		local out = {}
		if mine then
			local now = os.time()
			for id, t in mine do
				if t > now then
					out[id] = t - now -- seconds left; the client counts on from here
				else
					mine[id] = nil
				end
			end
		end
		return out
	end)
end

function Gathering.start()
	if #CollectionService:GetTagged(TAG) == 0 then
		plantStandIns()
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		register(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(register)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		local id = inst:GetAttribute("NodeId")
		if type(id) == "string" and nodes[id] and nodes[id].inst == inst then
			nodes[id] = nil
		end
	end)
	PlayerData.Reset:Connect(function(player)
		readyAt[player.UserId] = nil
	end)
	-- forget players who have been gone long enough for every tree to have grown back
	Players.PlayerRemoving:Connect(function(player)
		local id = player.UserId
		task.delay(EconomyConfig.Gather.RespawnSeconds, function()
			if not Players:GetPlayerByUserId(id) then
				readyAt[id] = nil
			end
		end)
	end)
end

return Gathering
