--!strict
-- What companions look like in the world: rarity auras, mutation circles, attacks, signatures, healing and wards.
-- Presentation only: the server (Systems/Companions) sends CombatEvent "companion*" and tags models "Companion".
-- Up to thirty companions can fight at once, so basic hits stay small, numbers show only for your own team, and
-- the louder effects belong to the signatures.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local VfxArt = require(ReplicatedStorage.Shared.Config.VfxArt)
local CreatureView = require(script.Parent.CreatureView)
local Fx = require(script.Parent.Fx)
local UiKit = require(script.Parent.UiKit)
local Vfx = require(script.Parent.Vfx)

local player = Players.LocalPlayer :: Player
local TAG = "Companion"
local Tex = VfxArt.Tex
local WHITE = Color3.new(1, 1, 1)
local HEAL = Color3.fromRGB(150, 255, 170)
local PHANTOM = Color3.fromRGB(150, 255, 210)

-- Rarity layer, separate from the model. Common shows none; Epic and up also wear an outline, Legendary and up light.
type Aura = { rate: number, size: number, rise: number, outline: number?, light: number? }
local AURAS: { [string]: Aura } = {
	Uncommon = { rate = 2, size = 0.22, rise = 0.8 },
	Rare = { rate = 4, size = 0.28, rise = 1 },
	Epic = { rate = 7, size = 0.34, rise = 1.4, outline = 0.45 },
	Legendary = { rate = 10, size = 0.4, rise = 1.8, outline = 0.3, light = 0.5 },
	Mythic = { rate = 14, size = 0.44, rise = 2.2, outline = 0.2, light = 0.7 },
	Secret = { rate = 18, size = 0.5, rise = 2.6, outline = 0.1, light = 0.9 },
}

local CompanionFx = {}

local rng = Random.new()
local circles: { [Model]: { part: Part, root: BasePart, hip: number, spinner: Frame } } = {}
local wards: { [Instance]: BasePart } = {}
local dressed: { [Model]: boolean } = {}

-- Parts --------------------------------------------------------------------------------------------------

local function ghost(color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	return p
end

local function rootOf(model: Instance?): BasePart?
	if not model or not model:IsA("Model") then
		return nil
	end
	local r = model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else model.PrimaryPart
end

local function near(pos: Vector3, range: number): boolean
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude <= range
end

-- A small glowing seed of colour that flies to its target, straight or in an arc.
local function shot(from: Vector3, to: Vector3, seconds: number, color: Color3, size: number, arc: number)
	local orb = ghost(color, 0.1, Enum.PartType.Ball)
	orb.Size = Vector3.one * size
	orb.CFrame = CFrame.new(from)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, size * 0.4, 0), Vector3.new(0, -size * 0.4, 0)
	a0.Parent, a1.Parent = orb, orb
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(color:Lerp(WHITE, 0.4), color)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.18
	trail.FaceCamera = true
	trail.Parent = orb
	orb.Parent = Workspace
	local t = math.max(seconds, 0.05)
	if arc <= 0 then
		TweenService:Create(orb, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
			:Play()
	else
		local k = Instance.new("NumberValue")
		k.Changed:Connect(function(f)
			orb.CFrame = CFrame.new(from:Lerp(to, f) + Vector3.new(0, arc * 4 * f * (1 - f), 0))
		end)
		TweenService:Create(k, TweenInfo.new(t, Enum.EasingStyle.Linear), { Value = 1 }):Play()
		Debris:AddItem(k, t + 0.1)
	end
	Debris:AddItem(orb, t + 0.02)
end

-- Two or three quick claw marks across the target, side by side.
local function claws(at: Vector3, from: Vector3, color: Color3, count: number)
	local dir = at - from
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.1 then
		return
	end
	local face = CFrame.lookAt(at - dir.Unit * 1.4, at)
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local tilt = side * rng:NextNumber(24, 48)
	for i = 1, count do
		local off = (i - (count + 1) / 2) * 0.75
		task.delay((i - 1) * 0.03, function()
			local e = Fx.emitter((face * CFrame.new(off, 0.3 + off * 0.3 * side, 0)).Position, 0.2)
			if not e then
				return
			end
			e.Texture = Tex.needle
			e.Color = ColorSequence.new(color:Lerp(WHITE, 0.55), color)
			e.LightEmission = 0.35
			e.Size = NumberSequence.new(3.4, 2.4)
			e.Transparency = NumberSequence.new(0, 1)
			e.Lifetime = NumberRange.new(0.2)
			e.Speed = NumberRange.new(0)
			e.Rotation = NumberRange.new(tilt)
			e.ZOffset = 1.2
			e:Emit(1)
		end)
	end
end

-- A toxic or elemental puddle that lingers a moment on the ground.
local function puddle(pos: Vector3, radius: number, color: Color3, seconds: number)
	local at = pos + Vector3.new(0, 0.12, 0)
	Fx.quad({
		tex = Tex.glow,
		cf = CFrame.new(at),
		size = radius,
		to = radius * 2.2,
		color = color:Lerp(Color3.new(), 0.25),
		life = seconds,
		alpha = 0.85,
		hold = 0.7,
		emission = 0.05,
	})
	Fx.quad({
		tex = Tex.ring,
		cf = CFrame.new(at + Vector3.new(0, 0.05, 0)),
		size = radius * 0.6,
		to = radius * 2,
		color = color,
		life = seconds,
		alpha = 0.8,
		hold = 0.6,
		spin = 0.3,
		emission = 0.2,
	})
	Vfx.dust(pos, 6, radius * 0.8)
end

-- Numbers and words ----------------------------------------------------------------------------------------

local function floater(
	anchor: BasePart,
	text: string,
	color: Color3,
	size: number,
	rise: number,
	life: number
)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size * 6, size * 1.4)
	local side = rng:NextNumber(-2.2, 2.2)
	gui.StudsOffsetWorldSpace = Vector3.new(side, rise, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.Adornee = anchor
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.FontFace = Fx.NumberFont
	l.TextSize = size
	l.Text = text
	l.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Color = Color3.fromRGB(25, 16, 34)
	s.Parent = l
	l.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(gui, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(side * 1.2, rise + 1.8, 0),
	}):Play()
	local fade =
		TweenInfo.new(life * 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, life * 0.6)
	TweenService:Create(l, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(s, fade, { Transparency = 1 }):Play()
	Debris:AddItem(gui, life + 0.05)
end

local lastHitSound = 0
local function hitSound(pos: Vector3, heavy: boolean)
	local now = os.clock()
	if now - lastHitSound > 0.09 then
		lastHitSound = now
		Fx.sound(if heavy then "hit_heavy" else "hit", pos, if heavy then 0.55 else 0.32)
	end
end

-- Phantom copies (skull signatures): pale doubles that mirror a companion's pose beside it -----------------------

type Phantom = { from: { BasePart }, to: { BasePart }, frames: { CFrame }, folder: Folder, count: number }
local phantoms: { [Model]: Phantom } = {}
local PHANTOM_RANGE = 90

local function endPhantom(model: Model)
	local ph = phantoms[model]
	if ph then
		phantoms[model] = nil
		ph.folder:Destroy()
	end
end

local function beginPhantom(model: Model, count: number)
	endPhantom(model)
	local folder = Instance.new("Folder")
	folder.Name = "CompanionPhantom"
	local ph: Phantom = { from = {}, to = {}, frames = {}, folder = folder, count = count }
	for copy = 1, count do
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				local p = d:Clone()
				p:ClearAllChildren()
				p.Anchored = true
				p.CastShadow = false
				p.Material = Enum.Material.SmoothPlastic
				p.Color = PHANTOM
				p.Transparency = 0.55 + copy * 0.1
				p.Parent = folder
				table.insert(ph.from, d)
				table.insert(ph.to, p)
				table.insert(ph.frames, p.CFrame)
			end
		end
	end
	folder.Parent = Workspace
	phantoms[model] = ph
end

local function stepPhantoms()
	for model, ph in phantoms do
		local root = rootOf(model)
		if not root or not model:IsDescendantOf(Workspace) then
			endPhantom(model)
		elseif near(root.Position, PHANTOM_RANGE) then
			local each = #ph.from / ph.count
			local right = root.CFrame.RightVector
			local back = root.CFrame.LookVector * -1.2
			for i, source in ph.from do
				local side = if i <= each then 1 else -1 -- the second copy stands on the other side
				ph.frames[i] = source.CFrame + right * (3.2 * side) + back
			end
			Workspace:BulkMoveTo(ph.to, ph.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- Dressing a companion: aura, outline, element circle, given name -------------------------------------------

local function elementCircle(model: Model, root: BasePart, element: string)
	local color = CreatureView.MutationTint[element]
	if not color then
		return
	end
	local hip = tonumber(model:GetAttribute("Hip")) or 2
	local size = math.clamp(hip * 3.4, 5, 9)
	local part = ghost(color, 1)
	part.Name = "ElementCircle"
	part.Size = Vector3.new(size, 0.05, size)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 130
	gui.Parent = part
	local px = size * 40
	local spinner = Instance.new("Frame")
	spinner.BackgroundTransparency = 1
	spinner.Size = UDim2.fromScale(1, 1)
	spinner.Parent = gui
	for i, share in { 0.92, 0.7 } do
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(share, share)
		ring.BackgroundColor3 = color
		ring.BackgroundTransparency = if i == 1 then 0.86 else 1
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = ring
		local line = UiKit.stroke(ring, color, if i == 1 then 7 else 3)
		line.Transparency = 0.25
		ring.Parent = spinner
	end
	-- little runes between the two rings
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local rune = Instance.new("Frame")
		rune.AnchorPoint = Vector2.new(0.5, 0.5)
		rune.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.405, 0.5 + math.sin(a) * 0.405)
		rune.Size = UDim2.fromOffset(px * 0.045, px * (if i % 2 == 0 then 0.045 else 0.09))
		rune.Rotation = math.deg(a) + 45
		rune.BorderSizePixel = 0
		rune.BackgroundColor3 = color
		rune.BackgroundTransparency = 0.15
		rune.Parent = spinner
	end
	part.Parent = Workspace
	circles[model] = { part = part, root = root, hip = hip, spinner = spinner }
end

local function dress(model: Model)
	local root = rootOf(model)
	if dressed[model] or not root then
		return
	end
	dressed[model] = true
	local tier = tostring(model:GetAttribute("Rarity") or "Common")
	local color = UiKit.Rarity[tier] or WHITE
	local aura = AURAS[tier]
	local hip = tonumber(model:GetAttribute("Hip")) or 2
	if aura then
		local holder = Instance.new("Attachment")
		holder.Name = "RarityAura"
		holder.Position = Vector3.new(0, -hip * 0.6, 0)
		holder.Parent = root
		local e = Instance.new("ParticleEmitter")
		e.Texture = Tex.flare
		e.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color)
		e.LightEmission = 0.5
		e.LightInfluence = 0
		e.Rate = aura.rate
		e.Lifetime = NumberRange.new(1, 1.8)
		e.Speed = NumberRange.new(aura.rise * 0.6, aura.rise)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Acceleration = Vector3.new(0, 1.2, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, aura.size),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Transparency = NumberSequence.new(0.15, 0.7)
		e.Parent = holder
		if aura.light then
			local l = Instance.new("PointLight")
			l.Color = color
			l.Range = 10
			l.Brightness = aura.light
			l.Shadows = false
			l.Parent = holder
		end
		if aura.outline then
			local h = Instance.new("Highlight")
			h.Name = "RarityOutline"
			h.FillTransparency = 1
			h.OutlineColor = color
			h.OutlineTransparency = aura.outline
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = model
		end
	end
	model:GetAttributeChangedSignal("Echo"):Connect(function()
		local n = tonumber(model:GetAttribute("Echo")) or 0
		if n > 0 then
			beginPhantom(model, math.min(n, 2))
		else
			endPhantom(model)
		end
	end)
	local element = model:GetAttribute("Mutation")
	if type(element) == "string" then
		elementCircle(model, root, element)
	end
	-- a name its owner chose is worth showing; species names would only clutter
	local tag: BillboardGui? = nil
	local function nameTag()
		if tag then
			tag:Destroy()
			tag = nil
		end
		local given = model:GetAttribute("GivenName")
		if type(given) ~= "string" then
			return
		end
		local b = Instance.new("BillboardGui")
		b.Name = "GivenName"
		b.Size = UDim2.fromOffset(170, 22)
		b.StudsOffsetWorldSpace = Vector3.new(0, hip * 1.9 + 1, 0)
		b.MaxDistance = 45
		b.LightInfluence = 0
		b.Adornee = root
		local l = UiKit.text(b, given, {
			size = 16,
			title = true,
			color = color,
			align = Enum.TextXAlignment.Center,
			wrap = false,
		})
		l.Size = UDim2.fromScale(1, 1)
		l.TextStrokeTransparency = 0.5
		b.Parent = model
		tag = b
	end
	model:GetAttributeChangedSignal("GivenName"):Connect(nameTag)
	nameTag()
	-- hurt: a few warm sparks, whoever it belongs to
	local lastHp = tonumber(model:GetAttribute("HP")) or 0
	local lastSpark = 0
	model:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = tonumber(model:GetAttribute("HP")) or 0
		local now = os.clock()
		if hp < lastHp and now - lastSpark > 0.25 and near(root.Position, 120) then
			lastSpark = now
			Fx.sparks(root.Position, Color3.fromRGB(255, 140, 110), 5, 14)
		end
		lastHp = hp
	end)
	if near(root.Position, 150) then
		Fx.motes(root.Position, color, 12)
	end
end

local function undress(model: Model)
	dressed[model] = nil
	local c = circles[model]
	if c then
		c.part:Destroy()
		circles[model] = nil
	end
end

-- With streaming a tagged model can arrive before its parts: tried again until it is complete.
local function sweep()
	for model in dressed do
		if not model:IsDescendantOf(Workspace) or not rootOf(model) then
			undress(model)
		end
	end
	for _, m in CollectionService:GetTagged(TAG) do
		if m:IsA("Model") and not dressed[m] then
			dress(m)
		end
	end
end

-- Wards ----------------------------------------------------------------------------------------------------

local function endWard(char: Instance)
	local bubble = wards[char]
	if bubble then
		wards[char] = nil
		TweenService:Create(bubble, TweenInfo.new(0.2), { Transparency = 1, Size = bubble.Size * 1.25 })
			:Play()
		Debris:AddItem(bubble, 0.25)
	end
end

local function ward(char: Instance, seconds: number, color: Color3)
	local root = rootOf(char)
	if not root then
		return
	end
	endWard(char)
	local b = ghost(color, 0.3, Enum.PartType.Ball)
	b.Name = "RunicWard"
	b.Material = Enum.Material.ForceField
	b.Size = Vector3.one * 3
	b.CFrame = root.CFrame
	b.Parent = Workspace
	wards[char] = b
	TweenService:Create(b, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = Vector3.one * 8 }):Play()
	Fx.groundRing(root.Position - Vector3.new(0, 2.8, 0), 6, color, 0.5)
	Fx.sound("cast_burst", root.Position, 0.6)
	task.delay(seconds, function()
		if wards[char] == b then
			endWard(char)
		end
	end)
end

-- Events ---------------------------------------------------------------------------------------------------

local function colorOf(ev: any): Color3
	local element = if type(ev.element) == "string" then CreatureView.MutationTint[ev.element] else nil
	return element or (if typeof(ev.color) == "Color3" then ev.color else Color3.fromRGB(200, 180, 255))
end

local function modelOf(value: any): Model?
	if typeof(value) == "Instance" and value:IsA("Model") then
		return value
	end
	return nil
end

local function fade(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
		elseif d:IsA("ParticleEmitter") or d:IsA("Highlight") then
			(d :: any).Enabled = false
		end
	end
end

local HANDLERS: { [string]: (any) -> () } = {
	companionAttack = function(ev)
		if ev.ranged then
			shot(ev.from, ev.to, tonumber(ev.duration) or 0.2, colorOf(ev), 0.65, 0)
			if near(ev.from, 70) then
				Fx.sound("shoot_bolt", ev.from, 0.22)
			end
		end
	end,
	companionHit = function(ev)
		local target = modelOf(ev.target)
		local anchor = rootOf(target)
		local pos: Vector3 = ev.pos
		local mine = ev.owner == player.UserId
		local heavy = ev.style == "signature"
		local color = if ev.style == "echo" then PHANTOM else colorOf(ev)
		if typeof(ev.from) == "Vector3" and (ev.from - pos).Magnitude < 14 then
			claws(pos, ev.from, color, if heavy then 3 else 2)
		end
		if heavy then
			Vfx.impact(
				pos,
				pos - (if typeof(ev.from) == "Vector3" then ev.from else pos),
				VfxArt.Default,
				color,
				"normal",
				false
			)
		else
			Fx.sparks(pos, color, 5, 16)
		end
		if mine and anchor then
			local n = tostring(math.max(1, math.round(tonumber(ev.amount) or 1)))
			local shade = if heavy then color:Lerp(WHITE, 0.15) else color:Lerp(WHITE, 0.55)
			floater(anchor, n, shade, if heavy then 26 elseif ev.style == "echo" then 14 else 18, 2.4, 0.65)
			if ev.style ~= "echo" then
				hitSound(pos, heavy)
			end
		end
	end,
	companionSignature = function(ev)
		local model = modelOf(ev.model)
		local root = rootOf(model)
		if not model or not root then
			return
		end
		local color = colorOf(ev)
		local hip = tonumber(model:GetAttribute("Hip")) or 2
		Fx.groundRing(root.Position - Vector3.new(0, hip, 0), 4, color, tonumber(ev.duration) or 0.3)
		Fx.motes(root.Position, color, 8)
		if ev.owner == player.UserId then
			floater(root, tostring(ev.name), color:Lerp(WHITE, 0.2), 17, hip + 2, 0.9)
		end
		if ev.kind == "Dive" then
			Fx.clip("owl_talon_dive", root.Position, 0.4)
		elseif ev.kind == "Poison" then
			Fx.clip("frog_bog_spit", root.Position, 0.4)
		elseif ev.kind == "Charge" or ev.kind == "Flurry" then
			Fx.sound("rising_slash", root.Position, 0.45)
		elseif ev.kind == "Heal" then
			Fx.sound("spirit", root.Position, 0.4)
		end
	end,
	companionShot = function(ev)
		local seconds = tonumber(ev.duration) or 0.4
		local color = colorOf(ev)
		shot(ev.from, ev.to, seconds, color, if ev.lob then 1.2 else 1, if ev.lob then 7 else 0)
	end,
	companionImpact = function(ev)
		local color = colorOf(ev)
		local radius = tonumber(ev.radius) or 6
		local pos: Vector3 = ev.pos
		if ev.kind == "Poison" then
			puddle(pos, radius, color, 1.6)
			Fx.sparks(pos + Vector3.new(0, 1, 0), color, 16, 18)
			Fx.clip("frog_spit_splat", pos, 0.45)
			return
		end
		Fx.groundRing(pos, radius, color, 0.4)
		Vfx.dust(pos, 8, radius * 0.8)
		Vfx.flash(pos + Vector3.new(0, 1, 0), Tex.impact, color, math.min(6, radius), 0.16, 0.35)
		Fx.sparks(pos + Vector3.new(0, 1, 0), color, 14, 30)
		Fx.sound("hit_heavy", pos, 0.7)
		local char = player.Character
		local mine = rootOf(char)
		if mine and (mine.Position - pos).Magnitude < 30 then
			Fx.shake(0.2, 0.15)
		end
	end,
	companionHeal = function(ev)
		local target = modelOf(ev.target)
		local root = rootOf(target)
		if not target or not root then
			return
		end
		Fx.motes(root.Position - Vector3.new(0, 1, 0), HEAL, 14)
		if target == player.Character and tonumber(ev.amount) then
			floater(root, `+{math.round(ev.amount)}`, HEAL, 24, 2.6, 0.9)
			Fx.sound("pickup", root.Position, 0.7)
		end
	end,
	companionHaste = function(ev)
		local target = modelOf(ev.target)
		local root = rootOf(target)
		if not target or not root then
			return
		end
		local color = colorOf(ev)
		Fx.motes(root.Position - Vector3.new(0, 1, 0), color, 10)
		if target == player.Character then
			Fx.sound("spirit", root.Position, 0.4, nil, 1.35)
		end
		-- streaks of wind trail behind whoever runs with it
		local until_ = os.clock() + (tonumber(ev.duration) or 6)
		task.spawn(function()
			while os.clock() < until_ and root.Parent do
				local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if v.Magnitude > 8 then
					local side = root.CFrame.RightVector * (math.random() * 3 - 1.5)
					local from = root.Position + side + Vector3.new(0, math.random() * 3 - 1.5, 0)
					Fx.streak(from - v.Unit * 6, from - v.Unit, color, 0.18, 0.28)
				end
				task.wait(0.09)
			end
		end)
	end,
	companionWard = function(ev)
		if typeof(ev.target) == "Instance" then
			ward(ev.target, tonumber(ev.duration) or 6, colorOf(ev))
		end
	end,
	companionWardEnd = function(ev)
		if typeof(ev.target) == "Instance" then
			local root = rootOf(ev.target)
			if root then
				Fx.sparks(root.Position, Color3.fromRGB(150, 240, 225), 18, 24)
			end
			endWard(ev.target)
		end
	end,
	companionGuard = function(ev)
		local root = rootOf(modelOf(ev.model))
		if root then
			Fx.sparks(root.Position + Vector3.new(0, 1, 0), colorOf(ev), 8, 18)
		end
	end,
	companionDown = function(ev)
		local model = modelOf(ev.model)
		local root = rootOf(model)
		if model and root then
			fade(model)
			Fx.motes(root.Position, colorOf(ev), 26)
			if model:GetAttribute("OwnerId") == player.UserId then
				floater(root, "Resting", Color3.fromRGB(240, 228, 204), 18, 3, 1.2)
			end
		end
	end,
	companionLeave = function(ev)
		Fx.motes(ev.pos, colorOf(ev), 10)
	end,
	companionArrive = function(ev)
		Fx.motes(ev.pos, colorOf(ev), 10)
	end,
}

function CompanionFx.start()
	Net.listen("CombatEvent", function(ev: any)
		if type(ev) == "table" then
			local handler = HANDLERS[ev.t]
			if handler then
				handler(ev)
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m)
		if m:IsA("Model") then
			task.defer(dress, m)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(m)
		if m:IsA("Model") then
			undress(m)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		stepPhantoms()
		for model, c in circles do
			if c.root.Parent then
				c.part.CFrame = CFrame.new(c.root.Position - Vector3.new(0, c.hip - 0.12, 0))
				c.spinner.Rotation = (c.spinner.Rotation + dt * 25) % 360
			else
				undress(model)
			end
		end
		for char, bubble in wards do
			local root = rootOf(char)
			if root and root:IsDescendantOf(Workspace) then
				bubble.CFrame = root.CFrame
			else
				endWard(char)
			end
		end
	end)
	while true do
		sweep()
		task.wait(1.5)
	end
end

return CompanionFx
