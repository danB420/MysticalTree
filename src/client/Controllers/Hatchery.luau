--!strict
-- Soul Strands (client side): strand sway, seeds hanging on the strands, the attach picker, F to hatch,
-- crack mode (LMB presses, count by rarity) and the reveal screen. Presentation only: the server owns
-- attach, timers, the crack count and every stat roll. Strands are models "Strand1".."Strand5" (attribute Slot)
-- with a part "Tip" in HomeTreeHub.SoulStrands; they may hang anywhere and may arrive late or be rebuilt.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local SeedConfig = require(Shared.Config.SoulSeeds)
local SeedGrowth = require(Shared.Logic.SeedGrowth)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local Menus = require(script.Parent.Menus)
local CombatClient = require(script.Parent.CombatClient)
local CreatureView = require(script.Parent.CreatureView)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)
local Fx = require(script.Parent.Fx)
local SeedPointer = require(script.Parent.SeedPointer)
local SoundPack = require(Shared.Config.SoundPack)

local player = Players.LocalPlayer :: Player

local Hatchery = {}

local GLOW = Color3.fromRGB(170, 130, 255)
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
local MUTATION_TINT = CreatureView.MutationTint

type Strand = {
	index: number,
	model: Model,
	base: CFrame,
	tip: BasePart,
	phase: number,
	orb: BasePart?,
	height: number, -- of the seed as drawn now; follows its growth
	punch: number, -- a short swell when it is hit, 0 = none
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
	local o = Menus.makeSeedPod(1)
	o.Name = "SoulSeedOrb"
	o:SetAttribute("BaseSize", o.Size)
	o.Parent = workspace
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 12
	light.Brightness = 0.4
	light.Parent = o
	st.orb = o
	st.height = 0.4 -- it swells up when it is hung
	st.punch = 0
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
	t.Font = UiKit.Font.body
	t.TextSize = 16
	t.TextColor3 = UiKit.Color.parchment
	t.TextStrokeColor3 = UiKit.Color.ink
	t.TextStrokeTransparency = 0.25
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
	line.Size = Vector3.new(0.1, 1.4 + math.random(), 0.1)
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
		if not st.tip.Parent or not st.model.Parent then
			continue -- streamed out or being rebuilt: bindStrands picks up the new one
		end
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
			local share = SeedGrowth.share(slot, now - (State.current._at or now))
			st.height += (SeedGrowth.height(share) - st.height) * (1 - math.exp(-6 * dt))
			st.punch *= math.exp(-12 * dt)
			local height = st.height * (1 + st.punch + if slot.done then 0.03 * pulse else 0)
			orb.Size = (orb:GetAttribute("BaseSize") :: Vector3) * height
			local hang = st.tip.CFrame * CFrame.new(0, -height / 2 - 0.2, 0)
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
				text.TextColor3 = UiKit.Color.gold
			else
				local left = math.max(0, (tonumber(slot.left) or 0) - (now - (State.current._at or now)))
				text.Text = `Hatching  {Menus.fmtTime(left)}`
				text.TextColor3 = UiKit.Color.parchment
			end
		else
			clearOrb(st)
			if st.text then
				st.text.Text = ""
			end
		end
	end
end

-- Attach picker -------------------------------------------------------------------------------------------

local function openPicker(index: number)
	Menus.openCustom("Hang a Soul Seed", function(body)
		local list = availableSeeds()
		if #list == 0 then
			UiKit.text(body, "No Soul Seeds. Defeated creatures leave them behind.", { size = 15 })
			return
		end
		UiKit.text(body, "The strand warms it until it is ready to hatch.", {
			size = 14,
			color = UiKit.Color.dim,
		})
		-- one row per species and place; attaching takes one of them
		local rows: { [string]: { first: any, count: number } } = {}
		local keys: { string } = {}
		for _, s in list do
			local key = `{s.where}|{s.speciesId}`
			local r = rows[key]
			if r then
				r.count += 1
			else
				rows[key] = { first = s, count = 1 }
				table.insert(keys, key)
			end
		end
		for i, key in keys do
			local r = rows[key]
			local s = r.first
			local f = UiKit.panel(body, UDim2.new(1, -10, 0, UiKit.tap(60, 68)))
			f.LayoutOrder = i
			UiKit.icon(f, "seed", 44).Position = UDim2.fromOffset(10, 8)
			local name = UiKit.text(f, `{Menus.speciesName(s.speciesId)} Seed`, {
				size = 16,
				bold = true,
				wrap = false,
			})
			name.Position = UDim2.fromOffset(64, 9)
			name.Size = UDim2.new(1, -210, 0, 22)
			local place = if s.where == "vault" then "In the vault" else "Carried with you"
			local sub = UiKit.text(f, if r.count > 1 then `{place}, {r.count} of them` else place, {
				size = 13,
				color = UiKit.Color.dim,
				wrap = false,
			})
			sub.Position = UDim2.fromOffset(64, 32)
			sub.Size = UDim2.new(1, -210, 0, 18)
			local b = UiKit.button(f, "Hang it", function()
				Net.fire("HomeAction", "attach", `{s.id}|{index}`)
				Fx.sound("hatch_attach")
				Menus.close()
			end, "confirm")
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -12, 0.5, 0)
			b.Size = UDim2.fromOffset(120, UiKit.tap(40))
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
		if not st.tip.Parent then
			continue
		end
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

local prompt: Frame
local promptText: TextLabel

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
	local tap = game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch
	promptText.Text = if c.count > 0
		then "It's breaking open... again!"
		elseif tap then "Tap to crack the seed!"
		else "Click to crack the seed!"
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
		st.punch = 0.14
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
	local low, mid, high =
		Color3.fromRGB(226, 122, 104), Color3.fromRGB(236, 200, 116), Color3.fromRGB(150, 214, 128)
	return if q < 0.5 then low:Lerp(mid, q * 2) else mid:Lerp(high, (q - 0.5) * 2)
end

local function fmtStat(name: string, v: number): string
	if name == "AttackSpeed" then
		return string.format("%.2f a second", v)
	elseif name == "MovementSpeed" then
		return string.format("%.1f", v)
	elseif name == "Income" then
		return string.format("%.1f a minute", v)
	end
	return UiKit.number(v)
end

local function reveal(ev: any)
	revealOpen = true
	local tier = tostring(ev.rarity or "Common")
	local rc = Menus.RARITY_COLOR[tier] or GLOW
	local tierIndex = table.find(Menus.TIERS, tier) or 1

	-- Phones: a smaller creature and a lower card, with room round both (dan 2026-12-24: "looks like it's zoomed
	-- in"). Any other view that is too low for the card shrinks both.
	local compact = UiScale.compact()
	local art = if compact then 300 else 420
	local cardSize = Vector2.new(if compact then 420 else 440, if compact then 412 else 566)
	if ev.mutation and compact then
		cardSize += Vector2.new(0, 30)
	end
	local fit = math.min(1, (gui.AbsoluteSize.Y / math.max(UiScale.get(), 0.01) - 40) / cardSize.Y)
	local creatureX, cardX = if compact then 0.27 else 0.32, if compact then 0.49 else 0.58

	local root = Instance.new("Frame")
	root.Name = "Reveal"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = 50
	root.Active = true
	root.Parent = gui
	local night = Instance.new("Frame") -- wider than the safe area: the strips beside a phone's notch go dark too
	night.AnchorPoint = Vector2.new(0.5, 0.5)
	night.Position = UDim2.fromScale(0.5, 0.5)
	night.Size = UDim2.new(1, 400, 1, 100)
	night.BackgroundColor3 = Color3.fromRGB(12, 8, 12)
	night.BackgroundTransparency = 1
	night.BorderSizePixel = 0
	night.ZIndex = 0
	night.Parent = root
	TweenService:Create(night, TweenInfo.new(0.35), { BackgroundTransparency = 0.22 }):Play()

	-- spinning rarity rays behind the creature
	local rays = Instance.new("Frame")
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(creatureX, 0.5)
	rays.Size = UDim2.fromOffset(10, 10)
	rays.BackgroundTransparency = 1
	rays.Parent = root
	local rayCount = 8 + tierIndex * 2
	for k = 1, rayCount do
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.fromOffset(18, if compact then 640 else 900)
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
	glow.Position = UDim2.fromScale(creatureX, 0.5)
	glow.Size = UDim2.fromOffset(40, 40)
	glow.BackgroundColor3 = rc
	glow.BackgroundTransparency = 0.5
	UiKit.corner(glow, 999)
	local gg = Instance.new("UIGradient")
	gg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	gg.Parent = glow
	glow.Parent = root
	TweenService:Create(
		glow,
		TweenInfo.new(0.7, Enum.EasingStyle.Back),
		{ Size = UDim2.fromOffset(art * fit, art * fit) }
	):Play()

	local spin = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 14
	end)

	-- the creature itself
	local view = Instance.new("Frame")
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(creatureX, 0.5)
	view.Size = UDim2.fromOffset(20, 20)
	view.BackgroundTransparency = 1
	view.Parent = root
	CreatureView.build(view, ev.modelName, ev.mutation)
	TweenService:Create(
		view,
		TweenInfo.new(0.6, Enum.EasingStyle.Back),
		{ Size = UDim2.fromOffset(art * fit, art * fit) }
	):Play()

	-- info card
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Size = UDim2.fromOffset(cardSize.X, cardSize.Y)
	local shrink = Instance.new("UIScale")
	shrink.Scale = fit
	shrink.Parent = card
	card.BackgroundColor3 = UiKit.Color.ink
	card.BackgroundTransparency = 0.06
	UiKit.corner(card, 12)
	if not UiKit.frame(card, "window") then
		UiKit.stroke(card, rc, 2.5)
	end
	card.Parent = root
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(28, if compact then 14 else 22)
	info.Size = UDim2.new(1, -56, 1, -40)
	UiKit.list(info, if compact then 2 else 5)
	info.Parent = card

	local centre = Enum.TextXAlignment.Center
	UiKit.text(
		info,
		tier,
		{ size = if compact then 32 else 42, title = true, color = rc, align = centre, order = 1 }
	)
	UiKit.text(
		info,
		tostring(ev.name or "Creature"),
		{ size = if compact then 19 else 23, bold = true, align = centre, order = 2 }
	)
	if ev.mutation then
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = 3
		holder.Size = UDim2.new(1, 0, 0, 28)
		UiKit.list(holder, 0, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
		UiKit.iconText(
			holder,
			tostring(ev.mutation),
			`{ev.mutation} mutation`,
			17,
			MUTATION_TINT[ev.mutation] or GLOW
		)
		holder.Parent = info
	end
	local range = ev.range or { 1, 1 }
	UiKit.text(
		info,
		string.format(
			"Each stat rolled x%.2f to x%.2f    Overall x%.2f",
			range[1],
			range[2],
			tonumber(ev.mult) or 1
		),
		{ size = 14, color = UiKit.Color.dim, align = centre, order = 4 }
	)

	local rows: { Frame } = {}
	for k, s in ev.stats or {} do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, if compact then 38 else 48)
		row.LayoutOrder = 10 + k
		row.Visible = false
		row.Parent = info
		UiKit.icon(row, s.name, if compact then 30 else 34).Position =
			UDim2.fromOffset(0, if compact then 3 else 5)
		local n = UiKit.text(row, STAT_LABEL[s.name] or s.name, { size = 16, bold = true, wrap = false })
		n.Position = UDim2.fromOffset(46, if compact then 0 else 2)
		n.Size = UDim2.new(0.5, -46, 0, 22)
		local v = UiKit.text(row, `{fmtStat(s.name, s.value)}   x{string.format("%.2f", s.mult)}`, {
			size = 16,
			bold = true,
			color = qualityColor(s.quality),
			align = Enum.TextXAlignment.Right,
			wrap = false,
		})
		v.Size = UDim2.new(0.65, 0, 0, 22)
		v.Position = UDim2.fromScale(0.35, 0)
		v.Name = "Value"
		local track = Instance.new("Frame")
		track.Name = "Track"
		track.Position = UDim2.fromOffset(46, if compact then 25 else 29)
		track.Size = UDim2.new(1, -46, 0, if compact then 7 else 9)
		track.BackgroundColor3 = Color3.fromRGB(16, 11, 14)
		track.BorderSizePixel = 0
		UiKit.corner(track, 4)
		UiKit.stroke(track, UiKit.Color.line, 1)
		track.Parent = row
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = qualityColor(s.quality)
		fill.BorderSizePixel = 0
		fill:SetAttribute("Q", math.max(0.04, s.quality))
		UiKit.corner(fill, 4)
		UiKit.shade(fill, 0.7)
		fill.Parent = track
		table.insert(rows, row)
	end

	local btn = UiKit.button(card, "Continue", function()
		spin:Disconnect()
		root:Destroy()
		revealOpen = false
	end, "confirm")
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.new(0.5, 0, 1, if compact then -16 else -22)
	btn.Size = UDim2.fromOffset(260, UiKit.tap(46))
	btn.TextSize = 23
	btn.Visible = false

	-- card slides in, then each stat ticks in one by one
	card.Position = UDim2.fromScale(1.1, 0.5)
	TweenService
		:Create(card, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(cardX, 0.5) })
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
			local track = row:FindFirstChild("Track")
			local fill = track and track:FindFirstChild("Fill")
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
		if game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Gamepad then
			game:GetService("GuiService").SelectedObject = btn
		end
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

local function slotOf(m: Instance): number?
	return tonumber(m:GetAttribute("Slot")) or tonumber(m.Name:match("^Strand(%d+)$"))
end

-- Picks up strands that are new or were rebuilt; the others keep their seed and their place.
local function bindStrands(folder: Instance)
	for _, m in folder:GetChildren() do
		local index = slotOf(m)
		local tip = m:FindFirstChild("Tip")
		if m:IsA("Model") and index and tip and tip:IsA("BasePart") then
			local old = strands[index]
			if not old or old.model ~= m or old.tip ~= tip then
				if old then
					clearOrb(old)
				end
				strands[index] = {
					index = index,
					model = m,
					base = m:GetPivot(),
					tip = tip,
					phase = index * 1.7,
					orb = nil,
					height = 0,
					punch = 0,
					light = nil,
					cracks = {},
					board = nil,
					text = nil,
				}
			end
		end
	end
	for index, st in strands do
		if not st.model:IsDescendantOf(folder) then
			clearOrb(st)
			strands[index] = nil
		end
	end
end

-- The hanging strands: model -> the end where the seed hangs (Controllers/Interactables, Controllers/HubTitles).
function Hatchery.strandTips(): { [Model]: BasePart }
	local out: { [Model]: BasePart } = {}
	for _, st in strands do
		if st.model.Parent and st.tip.Parent then
			out[st.model] = st.tip
		end
	end
	return out
end

function Hatchery.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hatchery"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	prompt = UiKit.panel(gui, UDim2.fromOffset(400, 54), UiKit.Color.gold)
	prompt.AnchorPoint = Vector2.new(0.5, 0)
	prompt.Position = UDim2.fromScale(0.5, 0.62)
	prompt.BackgroundTransparency = 0.1
	prompt.Visible = false
	promptText = UiKit.text(prompt, "", {
		size = 24,
		title = true,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	promptText.Size = UDim2.fromScale(1, 1)

	Menus.addInteractSource(interact)
	SeedPointer.add(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local out = {}
		for i, st in if hrp and not revealOpen then strands else {} do
			local slot = slots()[i]
			local gap = st.tip.Position - (hrp :: BasePart).Position
			if
				st.orb
				and type(slot) == "table"
				and slot.done
				and (gap * Vector3.new(1, 0, 1)).Magnitude <= SeedConfig.StrandReachStuds
			then
				table.insert(out, {
					part = st.orb,
					act = function()
						local c = crack
						if not c then
							Net.fire("HomeAction", "open", i)
						elseif c.slot == i then
							onCrackPress()
						end
					end,
				})
			end
		end
		return out
	end)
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

	-- strands may stream in late, hang somewhere else after a rebuild, or be replaced: look again now and then
	task.spawn(function()
		while true do
			local world = workspace:FindFirstChild("World")
			local hub = world and world:FindFirstChild("HomeTreeHub")
			local folder = hub and hub:FindFirstChild("SoulStrands")
			if folder then
				bindStrands(folder)
			end
			task.wait(2)
		end
	end)
end

return Hatchery
