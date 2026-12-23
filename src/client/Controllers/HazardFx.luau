--!strict
-- Toxic mushrooms on screen: a slow breath while ready, a swelling, creaking warning, the burst, the poison cloud with a
-- clear edge on the ground, and the new mushroom growing back. State comes from attributes (Systems/Hazards), so a
-- mushroom that streams in late shows the right thing. HazardFx.cloud is shared with the boss's spores.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Hazards)
local Fx = require(script.Parent.Fx)

local TAG = "ToxicMushroom"
local LIME = Color3.fromRGB(168, 236, 64)
local DEEP = Color3.fromRGB(96, 168, 52)
local SHOW_DISTANCE = 260
local GROW_SECONDS = 2.5

local HazardFx = {}

type Entry = { inst: Instance, scale: number, ground: Vector3, state: string, since: number, shown: number }
local entries: { [Instance]: Entry } = {}
local rng = Random.new()

local function plain(size: Vector3, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	p.Size = size
	return p
end

-- A bank of poison: round puffs that swell and drift, a haze between them, and the danger area marked on the ground.
function HazardFx.cloud(at: Vector3, radius: number, seconds: number, puffs: number?)
	local folder = Instance.new("Folder")
	folder.Name = "ToxicCloud"
	local edge = plain(Vector3.new(0.12, radius * 2, radius * 2), DEEP, 0.62, Enum.PartType.Cylinder)
	edge.CFrame = CFrame.new(at + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	edge.Parent = folder
	local core = plain(Vector3.new(0.14, radius * 1.84, radius * 1.84), LIME, 0.72, Enum.PartType.Cylinder)
	core.CFrame = CFrame.new(at + Vector3.new(0, 0.17, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	core.Parent = folder
	local light = Instance.new("PointLight")
	light.Color = LIME
	light.Range = radius * 1.7
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = core
	local haze = plain(Vector3.new(radius * 1.6, radius * 0.7, radius * 1.6), LIME, 1)
	haze.CFrame = CFrame.new(at + Vector3.new(0, radius * 0.35, 0))
	haze.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Color = ColorSequence.new(LIME, DEEP)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.25),
		NumberSequenceKeypoint.new(1, radius * 0.7),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Rate = 12
	e.Speed = NumberRange.new(0.5, 2)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.LightInfluence = 0.4
	e.Parent = haze
	type Puff = { part: Part, at: Vector3, size: number, phase: number }
	local list: { Puff } = {}
	for i = 1, puffs or 13 do
		local a, r = i * 2.4, radius * math.sqrt(i / (puffs or 13)) * 0.84
		local size = radius * rng:NextNumber(0.34, 0.6)
		local p = plain(Vector3.one * 0.2, if i % 3 == 0 then DEEP else LIME, 0.42, Enum.PartType.Ball)
		p.Parent = folder
		table.insert(list, {
			part = p,
			at = at + Vector3.new(math.cos(a) * r, size * rng:NextNumber(0.2, 0.75), math.sin(a) * r),
			size = size,
			phase = rng:NextNumber(0, 6),
		})
	end
	folder.Parent = Workspace
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t >= seconds then
			conn:Disconnect()
			folder:Destroy()
			return
		end
		local grow = 1 - (1 - math.clamp(t / 0.35, 0, 1)) ^ 3
		local fade = math.clamp((seconds - t) / 0.9, 0, 1)
		for _, p in list do
			local s = p.size * grow * (0.94 + 0.08 * math.sin(t * 2 + p.phase)) * (0.6 + 0.4 * fade)
			p.part.Size = Vector3.one * math.max(0.2, s)
			p.part.CFrame = CFrame.new(
				at:Lerp(p.at, grow)
					+ Vector3.new(
						math.sin(t * 0.7 + p.phase) * 0.6,
						math.sin(t * 1.1 + p.phase) * 0.4 + t * 0.12,
						0
					)
			)
			p.part.Transparency = 1 - 0.56 * fade
		end
		edge.Transparency = 1 - 0.38 * fade
		core.Transparency = 1 - 0.28 * fade
		light.Brightness = 0.9 * fade
		e.Enabled = fade >= 1
	end)
end

-- Mushrooms ------------------------------------------------------------------------------------------------

local function eachPart(inst: Instance, fn: (BasePart) -> ())
	if inst:IsA("BasePart") then
		fn(inst)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			fn(d)
		end
	end
end

local function setHidden(e: Entry, hidden: boolean)
	eachPart(e.inst, function(p)
		p.LocalTransparencyModifier = if hidden then 1 else 0
	end)
	for _, d in e.inst:GetDescendants() do
		if d:IsA("PointLight") then
			d.Range = if hidden then 0 else (d:GetAttribute("FullRange") :: number?) or d.Range
		end
	end
end

local function setScale(e: Entry, k: number)
	if math.abs(k - e.shown) < 0.012 then
		return
	end
	e.shown = k
	if e.inst:IsA("Model") then
		local pivot = e.inst:GetPivot()
		e.inst:ScaleTo(math.max(0.05, e.scale * k))
		e.inst:PivotTo(pivot)
	end
end

local function apply(e: Entry, live: boolean)
	local state = tostring(e.inst:GetAttribute("Toxic") or "Ready")
	if state == e.state then
		return
	end
	local before = e.state
	e.state = state
	e.since = os.clock()
	local at = e.ground
	if state == "Swell" then
		setHidden(e, false)
		if live then
			Fx.clip("frog_bog_spit", at, 0.7, 0.55)
			Fx.sound("telegraph", at)
			-- the ground shows how far the burst will reach
			local mark = plain(Vector3.new(0.12, 1, 1), LIME, 0.55, Enum.PartType.Cylinder)
			mark.CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			mark.Parent = Workspace
			local d = Config.CloudRadius * 2
			TweenService:Create(mark, TweenInfo.new(Config.SwellSeconds, Enum.EasingStyle.Linear), {
				Size = Vector3.new(0.12, d, d),
			}):Play()
			task.delay(Config.SwellSeconds + 0.1, function()
				mark:Destroy()
			end)
		end
	elseif state == "Cloud" then
		setHidden(e, true)
		if live then
			Fx.clip("hatch_shell_burst", at, 0.8, 0.8)
			Fx.clip("frog_spit_splat", at, 0.8, 0.6)
			Fx.sparks(at + Vector3.new(0, 2.5, 0), LIME, 46, 40)
			Fx.motes(at + Vector3.new(0, 2, 0), LIME, 26)
			Fx.groundRing(at, Config.CloudRadius * 1.15, LIME, 0.4)
			-- torn pieces of the cap
			for i = 1, 7 do
				local bit = plain(Vector3.new(0.9, 0.3, 0.7), Color3.fromRGB(112, 66, 196), 0)
				bit.Anchored = false
				bit.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0)) * CFrame.Angles(i, i * 2, 0)
				bit.Parent = Workspace
				bit.AssemblyLinearVelocity =
					Vector3.new(rng:NextNumber(-22, 22), rng:NextNumber(18, 34), rng:NextNumber(-22, 22))
				bit.AssemblyAngularVelocity = Vector3.new(i * 3, 8, -i * 2)
				task.delay(0.9, function()
					bit:Destroy()
				end)
			end
			local cam = Workspace.CurrentCamera.CFrame.Position
			if (cam - at).Magnitude < 50 then
				Fx.shake(0.6, 0.3)
			end
		end
		local since = tonumber(e.inst:GetAttribute("ToxicSince")) or Workspace:GetServerTimeNow()
		local left = Config.CloudSeconds - (Workspace:GetServerTimeNow() - since)
		if left > 0.4 then
			HazardFx.cloud(at, Config.CloudRadius, left)
		end
	elseif state == "Gone" then
		setHidden(e, true)
	else -- Ready
		setHidden(e, false)
		if live and (before == "Gone" or before == "Cloud") then
			setScale(e, 0.1)
			Fx.motes(at + Vector3.new(0, 1, 0), LIME, 10)
		else
			e.since = -math.huge -- fully grown
		end
	end
end

local function add(inst: Instance)
	if entries[inst] or not inst:IsDescendantOf(Workspace) then
		return
	end
	local scale, ground = 1, Vector3.zero
	if inst:IsA("Model") then
		scale = inst:GetScale()
		local cf, size = inst:GetBoundingBox()
		ground = cf.Position - Vector3.new(0, size.Y / 2, 0)
	elseif inst:IsA("BasePart") then
		ground = inst.Position - Vector3.new(0, inst.Size.Y / 2, 0)
	else
		return
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("PointLight") and not d:GetAttribute("FullRange") then
			d:SetAttribute("FullRange", d.Range)
		end
	end
	local e: Entry =
		{ inst = inst, scale = scale, ground = ground, state = "", since = -math.huge, shown = 1 }
	entries[inst] = e
	inst:GetAttributeChangedSignal("Toxic"):Connect(function()
		if entries[inst] == e then
			apply(e, true)
		end
	end)
	-- parts of a streamed model arrive in pieces: settle once they are here
	inst.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and (e.state == "Gone" or e.state == "Cloud") then
			d.LocalTransparencyModifier = 1
		end
	end)
	apply(e, false)
end

function HazardFx.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		task.defer(add, inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		task.defer(add, inst)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		entries[inst] = nil
	end)
	while true do
		task.wait(1 / 20)
		local eye = Workspace.CurrentCamera.CFrame.Position
		local now = os.clock()
		for inst, e in entries do
			if not inst.Parent then
				entries[inst] = nil
			elseif (e.ground - eye).Magnitude < SHOW_DISTANCE then
				local t = now - e.since
				if e.state == "Swell" then
					local k = math.clamp(t / Config.SwellSeconds, 0, 1)
					setScale(e, 1 + 0.34 * k * k + 0.05 * k * math.sin(now * 46))
				elseif e.state == "Ready" then
					local grown = math.clamp(t / GROW_SECONDS, 0, 1)
					local pop = 1 + 0.12 * math.sin(grown * math.pi) -- overshoots a little
					setScale(e, (1 - (1 - grown) ^ 3) * pop + 0.02 * math.sin(now * 1.6 + e.ground.X))
				end
			end
		end
	end
end

return HazardFx
