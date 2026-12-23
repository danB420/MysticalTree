--!strict
-- Toxic mushrooms on screen: a slow breath while ready, a swelling, creaking warning, the burst, the poison cloud with a
-- clear edge on the ground, and the new mushroom growing back. State comes from attributes (Systems/Hazards), so a
-- mushroom that streams in late shows the right thing. HazardFx.cloud is shared with the boss's spores.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Hazards)
local VfxArt = require(ReplicatedStorage.Shared.Config.VfxArt)
local Fx = require(script.Parent.Fx)

local TAG = "ToxicMushroom"
local Tex = VfxArt.Tex
local LIME = Color3.fromRGB(168, 236, 64)
local DEEP = Color3.fromRGB(96, 168, 52)
local SHOW_DISTANCE = 260
local GROW_SECONDS = 2.5

local HazardFx = {}
local rng = Random.new()

type Entry = { inst: Instance, scale: number, ground: Vector3, state: string, since: number, shown: number }
local entries: { [Instance]: Entry } = {}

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

-- A bank of poison: faceted puffs that swell and drift, spores rising out of it, and the danger area on the ground.
-- `puffs` = how many hang in the air at once.
function HazardFx.cloud(at: Vector3, radius: number, seconds: number, puffs: number?)
	local flat = CFrame.new(at + Vector3.new(0, 0.14, 0))
	-- the edge of the ring is exactly where it hurts
	for i, tex in { Tex.glow, Tex.ring } do
		Fx.quad({
			tex = tex,
			cf = flat * CFrame.new(0, i * 0.04, 0),
			size = radius,
			to = radius * 2,
			color = if i == 1 then DEEP else LIME,
			life = seconds,
			alpha = if i == 1 then 0.75 else 0.9,
			hold = 0.8,
			spin = if i == 2 then 0.12 else 0,
			emission = 0.1,
		})
	end
	local area = plain(Vector3.new(radius * 1.35, radius * 0.45, radius * 1.35), LIME, 1)
	area.Name = "ToxicCloud"
	area.CFrame = CFrame.new(at + Vector3.new(0, radius * 0.28, 0))
	local light = Instance.new("PointLight")
	light.Color = LIME
	light.Range = radius * 1.7
	light.Brightness = 0.6
	light.Shadows = false
	light.Parent = area
	local count = math.ceil((puffs or 13) * (if Fx.reduced() then 0.6 else 1.4))
	local bank = Instance.new("ParticleEmitter")
	bank.Texture = Tex.puff
	bank.Shape = Enum.ParticleEmitterShape.Box
	bank.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	bank.Color = ColorSequence.new(LIME, DEEP)
	bank.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.12),
		NumberSequenceKeypoint.new(0.25, radius * 0.42, radius * 0.1),
		NumberSequenceKeypoint.new(1, radius * 0.56, radius * 0.1),
	})
	bank.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.3),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	bank.Lifetime = NumberRange.new(1.3, 1.9)
	bank.Rate = count / 1.6
	bank.Speed = NumberRange.new(0.3, 1.2)
	bank.SpreadAngle = Vector2.new(180, 180)
	bank.Rotation = NumberRange.new(-30, 30)
	bank.RotSpeed = NumberRange.new(-14, 14)
	bank.LightInfluence = 0.55
	bank.LightEmission = 0.05
	bank.Parent = area
	local spores = Instance.new("ParticleEmitter")
	spores.Texture = Tex.spore
	spores.Shape = Enum.ParticleEmitterShape.Box
	spores.Color = ColorSequence.new(LIME:Lerp(Color3.new(1, 1, 1), 0.4), LIME)
	spores.Size = NumberSequence.new(0.45, 0)
	spores.Lifetime = NumberRange.new(1, 1.8)
	spores.Rate = Fx.scaled(14)
	spores.Speed = NumberRange.new(0.5, 2)
	spores.Acceleration = Vector3.new(0, 1.4, 0)
	spores.LightInfluence = 0.2
	spores.LightEmission = 0.3
	spores.Parent = area
	area.Parent = Workspace
	bank:Emit(count) -- it bursts out instead of fading in
	spores:Emit(Fx.scaled(16))
	task.delay(math.max(0, seconds - 1.2), function() -- the last puffs thin out as the area ends
		bank.Enabled = false
		spores.Enabled = false
		TweenService:Create(light, TweenInfo.new(1), { Brightness = 0 }):Play()
	end)
	Debris:AddItem(area, seconds + 0.6)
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
			local flat = CFrame.new(at + Vector3.new(0, 0.15, 0))
			local d = Config.CloudRadius * 2
			Fx.quad({
				tex = Tex.ring,
				cf = flat,
				size = d,
				color = LIME,
				life = Config.SwellSeconds + 0.1,
				alpha = 0.75,
				hold = 0.95,
				emission = 0.2,
			})
			Fx.quad({
				tex = Tex.glow,
				cf = flat,
				size = 1,
				to = d,
				color = LIME,
				life = Config.SwellSeconds + 0.1,
				alpha = 0.6,
				hold = 0.95,
				linear = true,
				emission = 0.2,
			})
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
