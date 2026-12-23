--!strict
-- One quiet outline for everything a player can use: stations and Elder Rowan, apple trees with apples, Soul Strands,
-- your own grove's sign and bowl, creatures you may meet in open groves, seeds on the ground, chests
-- (dan 2026-12-23). It fades in as you come closer and is a little clearer on what is within reach.
-- Anything new only needs the tag "Interactable" on its model.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FoodNodes = require(script.Parent.FoodNodes)
local Hatchery = require(script.Parent.Hatchery)
local Menus = require(script.Parent.Menus)
local UiKit = require(script.Parent.UiKit)

local POOL = 8 -- outlines cost a render pass each, so only the nearest few get one
local LOOK_EVERY = 0.25
local SEEN_FROM = 60 -- studs: the first hint of an outline
local CLEAR_AT = 14 -- studs: as clear as it gets
local FAINT, CLEAR = 0.86, 0.52 -- outline transparency
local FILL = 0.95 -- a breath of warmth on what is within reach
local FADE_SPEED = 6

local OUTLINE = Color3.fromRGB(255, 226, 160)

local Interactables = {}

local player = Players.LocalPlayer :: Player

type Slot = { h: Highlight, target: Instance?, outline: number, wantOutline: number, wantFill: number }
type Found = { inst: Instance, d: number }

local slots: { Slot } = {}

local function positionOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

-- The thing a player sees: a station is an invisible spot inside its model.
local function bodyOf(part: Instance): Instance
	local parent = part.Parent
	return if parent and parent ~= Workspace and parent:IsA("Model") then parent else part
end

-- Everything usable near `at`, nearest first.
function Interactables.near(at: Vector3): { Found }
	local out: { Found } = {}
	local function add(inst: Instance, spot: Vector3?)
		local p = spot or positionOf(inst)
		if p then
			local d = (p - at).Magnitude
			if d <= SEEN_FROM then
				table.insert(out, { inst = inst, d = d })
			end
		end
	end
	for _, s in CollectionService:GetTagged("Station") do
		if s:IsA("BasePart") and s:IsDescendantOf(Workspace) then
			add(bodyOf(s), s.Position)
		end
	end
	for _, tree in CollectionService:GetTagged("FoodNode") do
		if FoodNodes.ready(tree) then
			add(tree)
		end
	end
	for _, tag in { "WorldChest", "Interactable" } do
		for _, inst in CollectionService:GetTagged(tag) do
			add(inst)
		end
	end
	for strand, tip in Hatchery.strandTips() do
		add(strand, tip.Position)
	end
	for _, seed in Menus.seedDrops() do
		add(seed)
	end
	local world = Workspace:FindFirstChild("World")
	local groves = (world and world:FindFirstChild("GroveLife")) or Workspace:FindFirstChild("GroveLife")
	for _, g in if groves then groves:GetChildren() else {} do
		local owner = tonumber(g:GetAttribute("OwnerId")) or 0
		if owner == player.UserId then
			for _, name in { "NameSign", "GoldBowl" } do
				local thing = g:FindFirstChild(name)
				if thing then
					add(thing)
				end
			end
		elseif owner ~= 0 and g:GetAttribute("Visitors") ~= "closed" then
			local creatures = g:FindFirstChild("Creatures")
			for _, c in if creatures then creatures:GetChildren() else {} do
				add(c)
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	return out
end

local function look()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local found = if root
			and root:IsA("BasePart")
			and not UiKit.anyOpen()
		then Interactables.near(root.Position)
		else {}
	local wanted: { [Instance]: number } = {}
	for i = 1, math.min(POOL, #found) do
		wanted[found[i].inst] = wanted[found[i].inst] or found[i].d
	end
	local function aim(s: Slot, d: number)
		local near = math.clamp((SEEN_FROM - d) / (SEEN_FROM - CLEAR_AT), 0, 1)
		s.wantOutline = FAINT + (CLEAR - FAINT) * near
		s.wantFill = if d <= CLEAR_AT then FILL else 1
	end
	for _, s in slots do -- keep what is already shown in its slot, so nothing flickers
		local d = s.target and wanted[s.target]
		if s.target and d then
			aim(s, d)
			wanted[s.target] = nil
		else
			s.wantOutline, s.wantFill = 1, 1
		end
	end
	for inst, d in wanted do
		for _, s in slots do
			if not s.target then
				s.target = inst
				s.outline = 1
				aim(s, d)
				s.h.OutlineTransparency, s.h.FillTransparency = 1, 1
				s.h.Adornee = inst
				s.h.Enabled = true
				break
			end
		end
	end
end

local function fade(dt: number)
	local k = math.min(1, dt * FADE_SPEED)
	for _, s in slots do
		local target = s.target
		if not target then
			continue
		end
		s.outline += (s.wantOutline - s.outline) * k
		s.h.OutlineTransparency = s.outline
		s.h.FillTransparency += (s.wantFill - s.h.FillTransparency) * k
		if not target.Parent or (s.wantOutline >= 1 and s.outline > 0.98) then
			-- a Highlight without an Adornee would outline its parent: switch it off as well
			s.h.Enabled = false
			s.h.Adornee = nil
			s.target = nil
		end
	end
end

function Interactables.start()
	local holder = Instance.new("Folder")
	holder.Name = "InteractableOutlines"
	holder.Parent = Workspace
	for _ = 1, POOL do
		local h = Instance.new("Highlight")
		h.Name = "InteractableOutline"
		h.OutlineColor = OUTLINE
		h.FillColor = OUTLINE
		h.OutlineTransparency, h.FillTransparency = 1, 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Enabled = false
		h.Parent = holder
		table.insert(slots, { h = h, target = nil, outline = 1, wantOutline = 1, wantFill = 1 })
	end
	RunService.RenderStepped:Connect(fade)
	while true do
		look()
		task.wait(LOOK_EVERY)
	end
end

return Interactables
