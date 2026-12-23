--!strict
-- Groves as this client sees them: moves every stationed creature along the walk the server announced (attributes
-- LegFrom/LegTo/LegStart/LegSpeed on the model), shows small name tags, and plays the collect feedback. The root's
-- velocity is set locally so CreatureAnimator picks the matching gait. Presentation only.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CreatureMotion = require(Shared.Anim.CreatureMotion)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local UiKit = require(script.Parent.UiKit)

local TAG = "PlotCreature"
local MAX_DIST = 200
local TAG_DISTANCE = 45
local TURN_SPEED = 6
local HOP_AIR_START, HOP_AIR_END = 0.22, 0.78 -- matches the hop clips and CreatureMotion.frog
local HOP_LAG = 0.12 -- of a hop: how far the animation runs behind the server's clock (ClipRig.hopLag)
local FLY_ARC = 4.5 -- studs a flyer rises on its way
local GOLD = Color3.fromRGB(240, 190, 84)

local PlotView = {}

local player = Players.LocalPlayer :: Player

type Entry = {
	model: Model,
	root: BasePart,
	look: Vector3,
	tag: BillboardGui?,
	name: TextLabel?,
	moving: boolean,
}
local entries: { [Model]: Entry } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function makeTag(e: Entry)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GroveTag"
	gui.Size = UDim2.fromOffset(180, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	gui.MaxDistance = TAG_DISTANCE
	gui.LightInfluence = 0.3
	gui.Adornee = e.root
	local label =
		UiKit.text(gui, "", { size = 17, title = true, align = Enum.TextXAlignment.Center, wrap = false })
	label.Size = UDim2.fromScale(1, 1)
	label.TextStrokeColor3 = Color3.fromRGB(24, 18, 28)
	label.TextStrokeTransparency = 0.35
	gui.Parent = e.root
	e.tag, e.name = gui, label
end

local function refreshTag(e: Entry)
	local label = e.name
	if not label or not label.Parent then
		return
	end
	local m = e.model
	label.Text = `{m:GetAttribute("DisplayName") or ""} · Lv {m:GetAttribute("Level") or 1}`
	label.TextColor3 = UiKit.Rarity[tostring(m:GetAttribute("Rarity"))] or UiKit.Color.parchment
end

-- Models are tagged before their parts stream in, and parts can stream out again: this runs every second.
local function sweep()
	for model, e in entries do
		if not model.Parent or not e.root.Parent then
			entries[model] = nil
		else
			refreshTag(e)
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsA("Model") and not entries[inst] then
			local root = inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart
			if root and root:IsA("BasePart") then
				local e: Entry = {
					model = inst,
					root = root,
					look = root.CFrame.LookVector,
					tag = nil,
					name = nil,
					moving = false,
				}
				entries[inst] = e
				if not root:FindFirstChild("GroveTag") then
					makeTag(e)
				end
				refreshTag(e)
			end
		end
	end
end

-- Seconds of travel a hopper has behind it at server time t: all of a hop's way is made in the air.
local function hopped(t: number): number
	local period = CreatureMotion.FROG_HOP_PERIOD
	local p = t / period - HOP_LAG
	local whole = math.floor(p)
	return (whole + math.clamp((p - whole - HOP_AIR_START) / (HOP_AIR_END - HOP_AIR_START), 0, 1)) * period
end

local function step(dt: number)
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local now = Workspace:GetServerTimeNow()
	for _, e in entries do
		local m = e.model
		local from, to = m:GetAttribute("LegFrom"), m:GetAttribute("LegTo")
		if
			typeof(from) ~= "Vector3"
			or typeof(to) ~= "Vector3"
			or not e.root.Parent
			or (to - eye).Magnitude > MAX_DIST
		then
			continue
		end
		local start = tonumber(m:GetAttribute("LegStart")) or 0
		local speed = math.max(0.5, tonumber(m:GetAttribute("LegSpeed")) or 4)
		local way = flat(to - from)
		local length = way.Magnitude
		local gone = if m:GetAttribute("Motion") == "frog" then hopped(now) - hopped(start) else now - start
		local f = if length > 0.1 then math.clamp(gone * speed / length, 0, 1) else 1
		if f >= 1 and not e.moving then
			continue -- standing where the last frame put it
		end
		e.moving = f < 1
		local pos = from:Lerp(to, f)
		if m:GetAttribute("Flying") == true then
			pos += Vector3.new(0, math.sin(f * math.pi) * FLY_ARC, 0)
		end
		if length > 0.1 then
			local turned = e.look:Lerp(way.Unit, math.clamp(dt * TURN_SPEED, 0, 1))
			-- turning right round: lerping between opposite directions can vanish, so step sideways first
			e.look = if flat(turned).Magnitude > 0.05
				then flat(turned).Unit
				else Vector3.new(-way.Unit.Z, 0, way.Unit.X)
		end
		e.root.CFrame = CFrame.lookAt(pos, pos + e.look)
		e.root.AssemblyLinearVelocity = if e.moving then way.Unit * speed else Vector3.zero
		if m:GetAttribute("Motion") == "frog" and m:GetAttribute("Hopping") ~= e.moving then
			m:SetAttribute("Hopping", e.moving)
		end
	end
end

-- Collecting: nuggets leap from the bowl to you.
local function bowlOf(userId: number): Vector3?
	local world = Workspace:FindFirstChild("World")
	local groves = (world and world:FindFirstChild("GroveLife")) or Workspace:FindFirstChild("GroveLife")
	if groves then
		for _, g in groves:GetChildren() do
			local at = g:GetAttribute("BowlAt")
			if g:GetAttribute("OwnerId") == userId and typeof(at) == "Vector3" then
				return at
			end
		end
	end
	return nil
end

local function collectFx(gold: number)
	Fx.feed("gold", "Gold", GOLD, gold)
	local at = bowlOf(player.UserId)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not at or not root or not root:IsA("BasePart") then
		Fx.sound("pickup")
		return
	end
	Fx.motes(at, GOLD, 18)
	Fx.sparks(at, GOLD, 14, 16)
	local n = math.clamp(math.ceil(gold / 12), 3, 12)
	for i = 1, n do
		task.delay((i - 1) * 0.045, function()
			if not root.Parent then
				return
			end
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = GOLD
			p.Size = Vector3.new(0.6, 0.36, 0.5)
			p.CFrame = CFrame.new(at) * CFrame.Angles(i, i * 2, 0)
			p.Parent = Workspace
			Debris:AddItem(p, 0.7)
			local a = i * 2.4
			local up = at + Vector3.new(math.cos(a) * 1.8, 3 + (i % 3) * 0.7, math.sin(a) * 1.8)
			TweenService:Create(p, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(up) * CFrame.Angles(i * 2, i, 1),
			}):Play()
			task.wait(0.22)
			if root.Parent then
				TweenService:Create(p, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = CFrame.new(root.Position) * CFrame.Angles(i * 3, i, 2),
					Size = Vector3.new(0.2, 0.15, 0.2),
				}):Play()
				task.wait(0.22)
				Fx.sound("pickup", root.Position, 0.7)
			end
		end)
	end
end

function PlotView.start()
	Net.listen("GameEvent", function(ev: any)
		if type(ev) == "table" and ev.t == "income" then
			collectFx(tonumber(ev.gold) or 0)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		if inst:IsA("Model") then
			entries[inst] = nil
		end
	end)
	RunService.PreSimulation:Connect(step)
	while true do
		sweep()
		task.wait(1)
	end
end

return PlotView
