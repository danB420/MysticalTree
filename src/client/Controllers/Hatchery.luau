--!strict
-- Soul Strands (client side): strand sway, seeds hanging on the strands, the attach picker, F to hatch,
-- crack mode (LMB presses, count by rarity) and the reveal screen. Presentation only: the server owns
-- attach, timers, the crack count and every stat roll. Strand geometry is PLACEHOLDER (Mother Tree later).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local SeedConfig = require(Shared.Config.SoulSeeds)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local Menus = require(script.Parent.Menus)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local SoundPack = require(Shared.Config.SoundPack)

local player = Players.LocalPlayer :: Player

local Hatchery = {}

local GLOW = Color3.fromRGB(170, 130, 255)
local POD_HEIGHT = 2.6
local SFX = {
	crack = { "rbxassetid://9113959343", "rbxassetid://9113959332", "rbxassetid://9113959071" },
	burst = "rbxassetid://72362587639567",
	reveal = "rbxassetid://77246536805921",
	tick = "rbxassetid://99102731755541",
}
local STAT_LABEL: { [string]: string } = {
	HP = "Health",
	Attack = "Attack",
	AttackSpeed = "Attack speed",
	MovementSpeed = "Move speed",
	Defense = "Defense",
	Income = "Income",
}
local MUTATION_TINT: { [string]: Color3 } = {
	Fire = Color3.fromRGB(255, 140, 90),
	Ice = Color3.fromRGB(150, 210, 255),
	Poison = Color3.fromRGB(150, 255, 120),
	Electric = Color3.fromRGB(255, 240, 120),
}

type Strand = {
	index: number,
	model: Model,
	base: CFrame,
	tip: BasePart,
	phase: number,
	orb: BasePart?,
	light: PointLight?,
	cracks: { Part },
	board: BillboardGui?,
	text: TextLabel?,
}

local strands: { [number]: Strand } = {}
local crack: { slot: number, count: number, lastSend: number, lastPress: number }? = nil
local revealOpen = false
local gui: ScreenGui

local function playSound(id: string, volume: number?, speed: number?)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = speed or 1
	s.SoundGroup = SoundService:FindFirstChild("SFX") :: SoundGroup?
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 6)
end

local function slots(): { any }
	local seeds = State.current.seeds
	return if seeds and type(seeds.slots) == "table" then seeds.slots else {}
end

local function availableSeeds(): { any }
	local seeds = State.current.seeds
	local list = {}
	if not seeds then
		return list
	end
	for _, s in seeds.banked or {} do
		table.insert(list, { id = s.id, speciesId = s.speciesId, where = "vault" })
	end
	for _, s in seeds.carried or {} do
		table.insert(list, { id = s.id, speciesId = s.speciesId, where = "bag" })
	end
	return list
end

-- Strand visuals ------------------------------------------------------------------------------------------

local function ensureOrb(st: Strand): BasePart
	local orb = st.orb
	if orb then
		return orb
	end
	local o = Menus.makeSeedPod(POD_HEIGHT)
	o.Name = "SoulSeedOrb"
	o:SetAttribute("BaseSize", o.Size)
	o.Parent = workspace
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 10
	light.Brightness = 0.4
	light.Parent = o
	st.orb = o
	st.light = light
	return o
end

local function clearOrb(st: Strand)
	if st.orb then
		st.orb:Destroy()
	end
	st.orb = nil
	st.light = nil
	for _, c in st.cracks do
		c:Destroy()
	end
	table.clear(st.cracks)
end

local function ensureBoard(st: Strand): TextLabel
	local text = st.text
	if text then
		return text
	end
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(180, 34)
	b.StudsOffset = Vector3.new(0, 2.6, 0)
	b.AlwaysOnTop = false
	b.MaxDistance = 60
	b.LightInfluence = 0
	b.Adornee = st.tip
	b.Parent = st.tip
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextSize = 15
	t.TextColor3 = Color3.fromRGB(230, 220, 255)
	t.TextStrokeTransparency = 0.4
	t.Parent = b
	st.board = b
	st.text = t
	return t
end

local function addCrackLine(st: Strand)
	local orb = st.orb
	if not orb then
		return
	end
	local line = Instance.new("Part")
	line.Anchored = true
	line.CanCollide = false
	line.CanQuery = false
	line.CanTouch = false
	line.CastShadow = false
	line.Material = Enum.Material.SmoothPlastic
	line.Color = Color3.fromRGB(235, 215, 255)
	line.Size = Vector3.new(0.08, 0.9 + math.random() * 0.6, 0.08)
	-- remember an offset on the surface; positioned every frame with the orb
	local yaw = math.random() * math.pi * 2
	local tilt = (math.random() - 0.5) * 1.2
	line:SetAttribute("Yaw", yaw)
	line:SetAttribute("Tilt", tilt)
	line.Parent = orb
	table.insert(st.cracks, line)
end

local function render(dt: number)
	local now = os.clock()
	local data = slots()
	for i, st in strands do
		-- sway around the anchor where the strand hangs from the root
		local sw = math.sin(now * 0.9 + st.phase) * 0.05
		local sw2 = math.cos(now * 0.7 + st.phase * 1.3) * 0.035
		local cracking = crack and crack.slot == i
		local shake = if cracking then 0.012 else 0
		st.model:PivotTo(
			st.base
				* CFrame.Angles(sw + (math.random() - 0.5) * shake, 0, sw2 + (math.random() - 0.5) * shake)
		)
		local slot = data[i]
		if type(slot) == "table" then
			local orb = ensureOrb(st)
			local pulse = if slot.done then 0.5 + 0.5 * math.sin(now * 3) else 0.5 + 0.5 * math.sin(now * 1.2)
			local hang = st.tip.CFrame * CFrame.new(0, -POD_HEIGHT / 2 - 0.2, 0)
			local jitter = if cracking
				then CFrame.Angles((math.random() - 0.5) * 0.12, 0, (math.random() - 0.5) * 0.12)
				else CFrame.identity
			orb.CFrame = hang * CFrame.Angles(0, now * 0.4, 0) * jitter
			if st.light then
				st.light.Brightness = if slot.done then 0.5 + 0.4 * pulse else 0.25 + 0.1 * pulse
			end
			for _, line in st.cracks do
				local yaw = line:GetAttribute("Yaw") :: number
				local tilt = line:GetAttribute("Tilt") :: number
				line.CFrame = orb.CFrame
					* CFrame.Angles(0, yaw, 0)
					* CFrame.new(0, 0, -orb.Size.X * 0.45)
					* CFrame.Angles(0, 0, tilt)
			end
			local text = ensureBoard(st)
			if cracking then
				text.Text = ""
			elseif slot.done then
				text.Text = "Ready to hatch"
				text.TextColor3 = Color3.fromRGB(255, 225, 140)
			else
				local left = math.max(0, (tonumber(slot.left) or 0) - (now - (State.current._at or now)))
				text.Text = `Hatching  {Menus.fmtTime(left)}`
				text.TextColor3 = Color3.fromRGB(220, 210, 255)
			end
		else
			clearOrb(st)
			if st.text then
				st.text.Text = ""
			end
		end
	end
	local _ = dt
end

-- Attach picker -------------------------------------------------------------------------------------------

local function openPicker(index: number)
	Menus.openCustom(`Soul Strand {index}: choose a seed`, function(body)
		local list = availableSeeds()
		if #list == 0 then
			Menus.label(body, "No Soul Seeds. Claim one from a defeated creature first.", 15)
			return
		end
		for _, s in list do
			Menus.rowWithButton(
				body,
				`Soul Seed: {Menus.speciesName(s.speciesId)}   ({if s.where == "vault" then "vault" else "bag"})`,
				nil,
				"Attach",
				function()
					Net.fire("HomeAction", "attach", `{s.id}|{index}`)
					Fx.sound("hatch_attach")
					Menus.close()
				end
			)
		end
	end)
end

-- Interact hint: nearest strand within reach -----------------------------------------------------------------

local function interact(pos: Vector3): (string?, (() -> ())?, number?, string?)
	if crack or revealOpen then
		return nil
	end
	local best: Strand? = nil
	local bestD = SeedConfig.StrandReachStuds
	for _, st in strands do
		local p = st.tip.Position
		local d = Vector3.new(p.X - pos.X, 0, p.Z - pos.Z).Magnitude
		if d <= bestD then
			best, bestD = st, d
		end
	end
	if not best then
		return nil
	end
	local i = best.index
	local slot = slots()[i]
	if type(slot) ~= "table" then
		if #availableSeeds() == 0 then
			return "Empty Soul Strand (bring a Soul Seed)", nil, bestD, "F"
		end
		return "Attach a Soul Seed", function()
			openPicker(i)
		end, bestD, "F"
	elseif slot.done then
		return "Hatch", function()
			Net.fire("HomeAction", "open", i)
		end, bestD, "F"
	end
	return `Soul Seed hatching ({Menus.fmtTime(
		math.max(0, (tonumber(slot.left) or 0) - (os.clock() - (State.current._at or os.clock())))
	)})`,
		nil,
		bestD,
		"F"
end

-- Crack mode ------------------------------------------------------------------------------------------------

local prompt: TextLabel

local function showPrompt(on: boolean)
	prompt.Visible = on
	CombatClient.blocked.Attack = on
end

local function updatePrompt()
	local c = crack
	if not c then
		return
	end
	-- no count or progress: the number of presses would give the rarity away before the reveal
	prompt.Text = if c.count == 0 then "Click to crack the seed!" else "Keep clicking!"
end

local function onCrackPress()
	local c = crack
	if not c then
		return
	end
	local now = os.clock()
	if now - c.lastSend < SeedConfig.CrackMinIntervalSeconds + 0.02 then
		return
	end
	c.lastSend = now
	c.lastPress = now
	Net.fire("HomeAction", "crack", c.slot)
end

local function crackFx(st: Strand, count: number)
	addCrackLine(st)
	local list = SFX.crack
	-- our pack: three cracks of rising intensity, in order; old Store cracks until it is uploaded
	if not Fx.clip(`hatch_crack_{math.min(count, 3)}`, nil, 0.65, 0.97 + count * 0.01) then
		playSound(list[(count - 1) % #list + 1], 0.7, 0.9 + count * 0.05)
	end
	local orb = st.orb
	if orb then
		local sz = (orb:GetAttribute("BaseSize") :: Vector3?) or orb.Size
		orb.Size = sz * 1.12
		TweenService:Create(orb, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Size = sz }):Play()
		local spark = Instance.new("ParticleEmitter")
		spark.Color = ColorSequence.new(GLOW)
		spark.LightEmission = 0.4
		spark.Size = NumberSequence.new(0.25, 0)
		spark.Speed = NumberRange.new(6, 12)
		spark.SpreadAngle = Vector2.new(180, 180)
		spark.Lifetime = NumberRange.new(0.3, 0.6)
		spark.Rate = 0
		spark.Parent = orb
		spark:Emit(10 + count * 4)
		Debris:AddItem(spark, 1)
	end
	if st.light then
		st.light.Brightness = 1.4
		TweenService:Create(st.light, TweenInfo.new(0.35), { Brightness = 0.6 }):Play()
	end
end

local function burstFx(st: Strand?)
	if not Fx.clip("hatch_shell_burst", nil, 0.7) then
		playSound(SFX.burst, 0.8)
	end
	if not st then
		return
	end
	local orb = st.orb
	local pos = if orb then orb.Position else st.tip.Position
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Ball
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = GLOW
	ring.Transparency = 0.35
	ring.Size = Vector3.one * 2
	ring.CFrame = CFrame.new(pos)
	ring.Parent = workspace
	TweenService
		:Create(
			ring,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad),
			{ Size = Vector3.one * 14, Transparency = 1 }
		)
		:Play()
	Debris:AddItem(ring, 0.7)
	clearOrb(st)
end

-- Reveal screen ---------------------------------------------------------------------------------------------

local function qualityColor(q: number): Color3
	if q < 0.5 then
		return Color3.fromRGB(255, 120, 110):Lerp(Color3.fromRGB(255, 220, 120), q * 2)
	end
	return Color3.fromRGB(255, 220, 120):Lerp(Color3.fromRGB(120, 255, 160), (q - 0.5) * 2)
end

local function fmtStat(name: string, v: number): string
	if name == "AttackSpeed" then
		return string.format("%.2f /s", v)
	elseif name == "MovementSpeed" then
		return string.format("%.1f", v)
	elseif name == "Income" then
		return string.format("%.2f g/min", v)
	end
	return tostring(math.floor(v + 0.5))
end

local function tintModel(model: Instance, tint: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			(d :: any).Color = tint
		elseif d:IsA("BasePart") and not d:FindFirstChildOfClass("SurfaceAppearance") then
			d.Color = d.Color:Lerp(tint, 0.5)
		end
	end
end

local function buildViewport(parent: Frame, modelName: string?, mutation: string?)
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(170, 160, 200)
	vp.LightColor = Color3.fromRGB(255, 245, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = parent
	local folder = ReplicatedStorage:FindFirstChild("CreatureDisplays")
	local src = folder and modelName and folder:FindFirstChild(modelName)
	if not (src and src:IsA("Model")) then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = "?"
		t.TextSize = 80
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = GLOW
		t.Parent = parent
		return
	end
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local m = src:Clone()
	if mutation and MUTATION_TINT[mutation] then
		tintModel(m, MUTATION_TINT[mutation])
	end
	m:PivotTo(CFrame.new())
	m.Parent = world
	local cf, size = m:GetBoundingBox()
	local radius = size.Magnitude / 2
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	local center = cf.Position
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * 1.05
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not vp.Parent then
			conn:Disconnect()
			return
		end
		local a = (os.clock() - start) * 0.6 + math.pi * 0.25
		cam.CFrame =
			CFrame.lookAt(center + Vector3.new(math.cos(a) * dist, radius * 0.35, math.sin(a) * dist), center)
	end)
end

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function text(parent: Instance, s: string, size: number, color: Color3, bold: boolean?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = s
	t.TextSize = size
	t.TextColor3 = color
	t.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	t.Size = UDim2.new(1, 0, 0, size + 6)
	t.Parent = parent
	return t
end

local function reveal(ev: any)
	revealOpen = true
	local tier = tostring(ev.rarity or "Common")
	local rc = Menus.RARITY_COLOR[tier] or GLOW
	local tierIndex = table.find(Menus.TIERS, tier) or 1

	local root = Instance.new("Frame")
	root.Name = "Reveal"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(6, 4, 14)
	root.BackgroundTransparency = 1
	root.ZIndex = 50
	root.Active = true
	root.Parent = gui
	TweenService:Create(root, TweenInfo.new(0.35), { BackgroundTransparency = 0.22 }):Play()

	-- spinning rarity rays behind the creature
	local rays = Instance.new("Frame")
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.32, 0.5)
	rays.Size = UDim2.fromOffset(10, 10)
	rays.BackgroundTransparency = 1
	rays.Parent = root
	local rayCount = 8 + tierIndex * 2
	for k = 1, rayCount do
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.fromOffset(18, 900)
		r.Rotation = k * 180 / rayCount
		r.BorderSizePixel = 0
		r.BackgroundColor3 = rc
		r.BackgroundTransparency = 1
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = r
		r.Parent = rays
		TweenService:Create(r, TweenInfo.new(0.6), { BackgroundTransparency = 0 }):Play()
	end
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.32, 0.5)
	glow.Size = UDim2.fromOffset(40, 40)
	glow.BackgroundColor3 = rc
	glow.BackgroundTransparency = 0.5
	corner(glow, 999)
	local gg = Instance.new("UIGradient")
	gg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	gg.Parent = glow
	glow.Parent = root
	TweenService
		:Create(glow, TweenInfo.new(0.7, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(430, 430) })
		:Play()

	local spin = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 14
	end)

	-- the creature itself
	local view = Instance.new("Frame")
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.32, 0.5)
	view.Size = UDim2.fromOffset(20, 20)
	view.BackgroundTransparency = 1
	view.Parent = root
	buildViewport(view, ev.modelName, ev.mutation)
	TweenService
		:Create(view, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(420, 420) })
		:Play()

	-- info card
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Position = UDim2.fromScale(0.58, 0.5)
	card.Size = UDim2.fromOffset(420, 470)
	card.BackgroundColor3 = Color3.fromRGB(18, 14, 30)
	card.BackgroundTransparency = 0.1
	corner(card, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = rc
	stroke.Thickness = 2
	stroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.PaddingTop = UDim.new(0, 14)
	pad.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = card
	card.Parent = root

	local tierLbl = text(card, string.upper(tier), 30, rc, true)
	tierLbl.LayoutOrder = 1
	local nameLbl = text(card, tostring(ev.name or "Creature"), 22, Color3.fromRGB(240, 235, 255), true)
	nameLbl.LayoutOrder = 2
	if ev.mutation then
		local mut = text(card, `{ev.mutation} mutation`, 16, MUTATION_TINT[ev.mutation] or GLOW, true)
		mut.LayoutOrder = 3
	end
	local range = ev.range or { 1, 1 }
	local sub = text(
		card,
		string.format(
			"Each stat rolled x%.2f to x%.2f    Overall x%.2f",
			range[1],
			range[2],
			tonumber(ev.mult) or 1
		),
		14,
		Color3.fromRGB(170, 160, 200)
	)
	sub.LayoutOrder = 4

	local rows: { Frame } = {}
	for k, s in ev.stats or {} do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 44)
		row.LayoutOrder = 10 + k
		row.Visible = false
		row.Parent = card
		local n = text(row, STAT_LABEL[s.name] or s.name, 16, Color3.fromRGB(220, 215, 240), true)
		n.Size = UDim2.new(0.5, 0, 0, 22)
		n.TextXAlignment = Enum.TextXAlignment.Left
		local v = text(
			row,
			`{fmtStat(s.name, s.value)}   x{string.format("%.2f", s.mult)}`,
			16,
			qualityColor(s.quality),
			true
		)
		v.Size = UDim2.new(0.5, 0, 0, 22)
		v.Position = UDim2.fromScale(0.5, 0)
		v.TextXAlignment = Enum.TextXAlignment.Right
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(0, 26)
		track.Size = UDim2.new(1, 0, 0, 8)
		track.BackgroundColor3 = Color3.fromRGB(45, 38, 66)
		track.BorderSizePixel = 0
		corner(track, 4)
		track.Parent = row
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = qualityColor(s.quality)
		fill.BorderSizePixel = 0
		fill:SetAttribute("Q", math.max(0.04, s.quality))
		corner(fill, 4)
		fill.Parent = track
		table.insert(rows, row)
	end

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 40)
	btn.LayoutOrder = 99
	btn.Text = "Continue"
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 18
	btn.TextColor3 = Color3.fromRGB(20, 14, 30)
	btn.BackgroundColor3 = rc
	btn.Visible = false
	btn.AutoButtonColor = true
	corner(btn, 10)
	btn.Parent = card

	-- card slides in, then each stat ticks in one by one
	card.Position = UDim2.fromScale(1.1, 0.5)
	TweenService
		:Create(card, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.58, 0.5) })
		:Play()
	local revealKey = SoundPack.Keys[`reveal_{tier}`]
	if not (revealKey and Fx.clip(revealKey.clips[1], nil, revealKey.volume)) then
		playSound(SFX.reveal, 0.8)
	end
	task.spawn(function()
		task.wait(0.6)
		for _, row in rows do
			if not root.Parent then
				return
			end
			row.Visible = true
			if not Fx.clip("hatch_tick", nil, 0.45, 1 + 0.05 * #rows) then
				playSound(SFX.tick, 0.5, 1 + 0.05 * #rows)
			end
			local fill = row:FindFirstChild("Frame") and (row :: any).Frame:FindFirstChild("Frame")
			if fill then
				TweenService:Create(
					fill,
					TweenInfo.new(0.35, Enum.EasingStyle.Quad),
					{ Size = UDim2.fromScale(fill:GetAttribute("Q") :: number, 1) }
				):Play()
			end
			task.wait(0.28)
		end
		btn.Visible = true
	end)

	btn.Activated:Connect(function()
		spin:Disconnect()
		TweenService:Create(root, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		root:Destroy()
		revealOpen = false
	end)
end

-- Events -----------------------------------------------------------------------------------------------------

local function onSeedEvent(ev: any)
	if type(ev) ~= "table" then
		return
	end
	if ev.t == "crackstart" then
		local slot = tonumber(ev.slot) or 0
		crack = {
			slot = slot,
			count = 0,
			lastSend = 0,
			lastPress = os.clock(),
		}
		local st = strands[slot]
		if st then
			for _, c in st.cracks do
				c:Destroy()
			end
			table.clear(st.cracks)
		end
		showPrompt(true)
		updatePrompt()
	elseif ev.t == "crack" then
		local c = crack
		if c and c.slot == ev.slot then
			c.count = tonumber(ev.count) or c.count
			updatePrompt()
			local st = strands[c.slot]
			if st then
				crackFx(st, c.count)
			end
		end
	elseif ev.t == "hatched" then
		local slot = tonumber(ev.slot)
		crack = nil
		showPrompt(false)
		burstFx(if slot then strands[slot] else nil)
		task.delay(0.45, reveal, ev)
	elseif ev.t == "attached" then
		if not Fx.clip("hatch_tick", nil, 0.45, 0.8) then
			playSound(SFX.tick, 0.5, 0.8)
		end
	end
end

-- Lifecycle --------------------------------------------------------------------------------------------------

local function bindStrands(folder: Instance)
	for _, m in folder:GetChildren() do
		local idx = m:GetAttribute("Slot")
		if m:IsA("Model") and type(idx) == "number" then
			local tip = m:FindFirstChild("Tip")
			if tip and tip:IsA("BasePart") and m.PrimaryPart then
				strands[idx] = {
					index = idx,
					model = m,
					base = m:GetPivot(),
					tip = tip,
					phase = idx * 1.7,
					orb = nil,
					light = nil,
					cracks = {},
					board = nil,
					text = nil,
				}
			end
		end
	end
end

function Hatchery.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hatchery"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	prompt = Instance.new("TextLabel")
	prompt.AnchorPoint = Vector2.new(0.5, 0)
	prompt.Position = UDim2.fromScale(0.5, 0.62)
	prompt.Size = UDim2.fromOffset(380, 44)
	prompt.BackgroundColor3 = Color3.fromRGB(18, 14, 30)
	prompt.BackgroundTransparency = 0.15
	prompt.Font = Enum.Font.GothamBold
	prompt.TextSize = 18
	prompt.TextColor3 = Color3.fromRGB(240, 230, 255)
	prompt.Visible = false
	corner(prompt, 10)
	prompt.Parent = gui

	Menus.addInteractSource(interact)
	Net.listen("SeedEvent", onSeedEvent)
	State.Changed:Connect(function()
		State.current._at = os.clock()
	end)
	Input.Pressed:Connect(function(verb)
		if crack and verb == "Attack" then
			onCrackPress()
		end
	end)
	-- leave crack mode if the player walks off or stops for a long time; pressing E again restarts it
	RunService.Heartbeat:Connect(function(dt)
		local c = crack
		if c then
			local st = strands[c.slot]
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local far = st
				and hrp
				and Vector3.new(st.tip.Position.X - hrp.Position.X, 0, st.tip.Position.Z - hrp.Position.Z).Magnitude
					> SeedConfig.StrandReachStuds + 4
			if far or os.clock() - c.lastPress > 20 then
				crack = nil
				showPrompt(false)
			end
		end
		render(dt)
	end)

	-- (re)bind whenever the strand folder appears or is rebuilt by the server
	task.spawn(function()
		local bound: Instance? = nil
		while true do
			local world = workspace:FindFirstChild("World")
			local hub = world and world:FindFirstChild("HomeTreeHub")
			local folder = hub and hub:FindFirstChild("SoulStrands")
			local count = 0
			for _ in strands do
				count += 1
			end
			if folder and (folder ~= bound or count < SeedConfig.HatcherySlots) then
				for _, st in strands do
					clearOrb(st)
				end
				table.clear(strands)
				bindStrands(folder) -- with streaming, parts can arrive late: retried until all are bound
				bound = folder
			end
			task.wait(2)
		end
	end)
end

return Hatchery
