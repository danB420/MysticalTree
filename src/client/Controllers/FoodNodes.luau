--!strict
-- Golden Apple trees on this client: the "[F] Gather" hint, picked apples disappearing for you alone, and growing
-- back when their time is up. The server decides what was gathered (Systems/Gathering, section "gather").

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local Foods = require(Shared.Content.Foods)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)

local TAG = "FoodNode"
local ASK_AGAIN = 1.5 -- seconds before the same tree can be asked again
local FLY_SECONDS = 0.45

local FoodNodes = {}

local player = Players.LocalPlayer :: Player
local readyAt: { [string]: number } = {} -- nodeId -> os.clock() when the apples are back
local askedAt: { [string]: number } = {}
local looksEmpty: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local fullSize: { [BasePart]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

local function nodeId(inst: Instance): string?
	local id = inst:GetAttribute("NodeId")
	return if type(id) == "string" then id else nil
end

local function positionOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function isReady(id: string): boolean
	return os.clock() >= (readyAt[id] or 0)
end

local function apples(inst: Instance): { BasePart }
	local out: { BasePart } = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and d.Name:sub(1, 5) == "Apple" then
			table.insert(out, d)
		end
	end
	return out
end

-- A picked apple hops off its branch and into your hands.
local function flyToPlayer(apple: BasePart)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local copy = apple:Clone()
	copy:ClearAllChildren()
	copy.Transparency = 0
	copy.Parent = Workspace
	Debris:AddItem(copy, FLY_SECONDS + 0.1)
	local mid = apple.Position:Lerp(root.Position, 0.35) + Vector3.new(0, 2.5, 0)
	TweenService:Create(copy, TweenInfo.new(FLY_SECONDS * 0.45, Enum.EasingStyle.Quad), { Position = mid })
		:Play()
	task.delay(FLY_SECONDS * 0.45, function()
		if copy.Parent and root.Parent then
			TweenService
				:Create(
					copy,
					TweenInfo.new(FLY_SECONDS * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{
						Position = root.Position,
						Size = copy.Size * 0.4,
					}
				)
				:Play()
		end
	end)
end

local function show(inst: Instance, empty: boolean, justPicked: boolean)
	looksEmpty[inst] = empty
	local flown = 0
	for _, a in apples(inst) do
		if empty then
			fullSize[a] = fullSize[a] or a.Size
			if justPicked and a.Name == "Apple" and flown < 3 then
				flown += 1
				flyToPlayer(a)
			end
			a.Transparency = 1
		else
			a.Transparency = 0
			local size = fullSize[a]
			if size then
				a.Size = size * 0.2
				TweenService:Create(
					a,
					TweenInfo.new(1.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Size = size }
				):Play()
			end
		end
	end
	if justPicked then
		local at = positionOf(inst)
		if at then
			Fx.motes(at + Vector3.new(0, 6, 0), Foods.GoldenApple.color, 14)
			Fx.sound("pickup", at)
		end
	end
end

local function refresh(picked: { [string]: boolean }?)
	for _, inst in CollectionService:GetTagged(TAG) do
		local id = nodeId(inst)
		if id then
			local empty = not isReady(id)
			-- parts can stream in late, so an empty tree is hidden again on every sweep
			if empty ~= (looksEmpty[inst] == true) or empty then
				show(inst, empty, empty and picked ~= nil and picked[id] == true)
			end
		end
	end
end

local function onState(snap: any)
	local gather = snap.gather
	if type(gather) ~= "table" then
		return
	end
	local now = os.clock()
	local picked: { [string]: boolean } = {}
	for id, left in gather do
		if type(id) == "string" and type(left) == "number" then
			if isReady(id) and askedAt[id] and now - askedAt[id] < 5 then
				picked[id] = true
			end
			readyAt[id] = now + left
		end
	end
	if next(gather) or next(picked) then
		refresh(picked)
	end
end

local function interact(at: Vector3): (string?, (() -> ())?, number?, string?)
	local bestId: string? = nil
	local bestD, bestFood = EconomyConfig.Gather.ReachStuds, "GoldenApple"
	for _, inst in CollectionService:GetTagged(TAG) do
		local id = nodeId(inst)
		local pos = positionOf(inst)
		if id and pos and isReady(id) then
			local d = Vector3.new(pos.X - at.X, 0, pos.Z - at.Z).Magnitude
			if d <= bestD and math.abs(pos.Y - at.Y) < 30 then
				local food = inst:GetAttribute("FoodId")
				bestId, bestD = id, d
				bestFood = if type(food) == "string" and Foods[food] then food else "GoldenApple"
			end
		end
	end
	local id = bestId
	if not id then
		return nil, nil, nil, nil
	end
	return `Gather {Foods[bestFood].plural}`,
		function()
			local now = os.clock()
			if now - (askedAt[id] or -math.huge) >= ASK_AGAIN then
				askedAt[id] = now
				Net.fire("WorldAction", "gather", id)
			end
		end,
		bestD,
		"F"
end

-- True while this tree has apples for you (Controllers/Interactables outlines only those).
function FoodNodes.ready(inst: Instance): boolean
	local id = nodeId(inst)
	return id ~= nil and isReady(id)
end

function FoodNodes.start()
	Menus.addInteractSource(interact)
	State.Changed:Connect(onState)
	while true do
		task.wait(1)
		refresh(nil)
	end
end

return FoodNodes
