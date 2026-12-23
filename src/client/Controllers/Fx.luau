--!strict
-- Shared feedback toolkit (polish pass 2026-12-20): sounds, pooled effect parts, light trails, spark bursts,
-- hit-stop, camera shake, damage numbers, the "!" alert pop and the pickup feed. Presentation only; other controllers call it.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FxConfig = require(ReplicatedStorage.Shared.Config.Fx)
local SoundPack = require(ReplicatedStorage.Shared.Config.SoundPack)

local player = Players.LocalPlayer :: Player
local rng = Random.new()
local NUMBER_FONT =
	Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy, Enum.FontStyle.Normal)

local Fx = {}
Fx.NumberFont = NUMBER_FONT -- every number and word that floats in the world

-- Accessibility settings (Controllers/Settings writes these attributes on the LocalPlayer).
function Fx.reduced(): boolean
	return player:GetAttribute("ReducedEffects") == true
end

local function playerGui(): PlayerGui
	return player:WaitForChild("PlayerGui") :: PlayerGui
end

-- Sounds -------------------------------------------------------------------------------------------------

local soundFolder: Folder? = nil

local function emit(s: Sound, pos: Vector3?, life: number)
	s.SoundGroup = SoundService:FindFirstChild("SFX") :: SoundGroup? -- volume slider (Controllers/Settings)
	if pos then
		local a = Instance.new("Attachment")
		a.WorldPosition = pos
		a.Parent = workspace.Terrain
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 120
		s.Parent = a
		s:Play()
		Debris:AddItem(a, life)
	else
		if not soundFolder then
			local f = Instance.new("Folder")
			f.Name = "FxSounds"
			f.Parent = SoundService
			soundFolder = f
		end
		s.Parent = soundFolder
		s:Play()
		Debris:AddItem(s, life)
	end
end

-- Plays one clip of our sound pack (an audio atlas region). Returns false while its atlas isn't uploaded.
function Fx.clip(name: string, pos: Vector3?, volume: number?, pitch: number?): boolean
	local c = SoundPack.Clips[name]
	local atlas = c and (SoundPack.Atlases :: any)[c.atlas]
	if not c or not atlas or atlas == 0 then
		return false
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{atlas}`
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(c.start, c.start + c.length)
	s.Volume = volume or 0.5
	s.PlaybackSpeed = pitch or 1
	emit(s, pos, c.length / (pitch or 1) + 0.5)
	return true
end

-- Plays a sound key: our sound pack first (SoundPack.Keys), else the older FxConfig.Sounds entry.
-- `index` picks a clip in order (hatch cracks); otherwise a random clip of the key is used.
-- `pitchScale` bends it (a dagger and a greatsword share one swing sound).
function Fx.sound(key: string, pos: Vector3?, volumeScale: number?, index: number?, pitchScale: number?)
	local bendBy = pitchScale or 1
	local pk = SoundPack.Keys[key]
	if pk then
		local n = #pk.clips
		local name = pk.clips[if index then (index - 1) % n + 1 else rng:NextInteger(1, n)]
		local pitch = if pk.pitch then rng:NextNumber(pk.pitch[1], pk.pitch[2]) else 1
		if Fx.clip(name, pos, pk.volume * (volumeScale or 1), pitch * bendBy) then
			return
		end
		if not pk.fallback then
			return
		end
		key = pk.fallback
	end
	local def = (FxConfig.Sounds :: any)[key]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{def.id}`
	s.Volume = def.volume * (volumeScale or 1)
	s.PlaybackSpeed = rng:NextNumber(def.pitch[1], def.pitch[2]) * bendBy
	if def.cut then
		-- trim long clips: fade out and stop after `cut` seconds
		task.delay(def.cut, function()
			TweenService:Create(s, TweenInfo.new(0.12), { Volume = 0 }):Play()
		end)
	end
	emit(s, pos, 4)
end

-- Creature voice/attack sounds by species id (SoundPack.Creatures). part: "aggro" | "hurt" | "death" | "idle"
-- | "land" | an attack's display name.
local lastHurt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
function Fx.creature(model: Instance, part: string, pos: Vector3?)
	local voice = SoundPack.Creatures[tostring(model:GetAttribute("SpeciesId"))]
	if not voice then
		return
	end
	local name: string?
	if part == "hurt" then
		local now = os.clock()
		if now - (lastHurt[model] or 0) < 0.4 then
			return
		end
		lastHurt[model] = now
		local list = voice.hurt
		if not list or #list == 0 then
			return
		end
		name = list[rng:NextInteger(1, #list)]
	elseif part == "aggro" or part == "death" or part == "idle" or part == "land" then
		name = (voice :: any)[part]
	else
		name = voice.attacks[part]
	end
	if not name then
		return
	end
	if not pos and model:IsA("Model") then
		pos = model:GetPivot().Position
	end
	Fx.clip(name, pos, SoundPack.CreatureVolume, rng:NextNumber(0.96, 1.04))
end

-- Per-frame animation ------------------------------------------------------------------------------------

type Runner = { start: number, len: number, step: (alpha: number) -> boolean?, done: (() -> ())? }
local runners: { Runner } = {}

-- Calls step(0..1) every frame for `seconds`, then done(). step may return false to stop early.
function Fx.run(seconds: number, step: (alpha: number) -> boolean?, done: (() -> ())?)
	if step(0) == false then
		if done then
			done()
		end
		return
	end
	table.insert(runners, { start = os.clock(), len = math.max(seconds, 1e-3), step = step, done = done })
end

local function stepRunners()
	local now = os.clock()
	for i = #runners, 1, -1 do
		local r = runners[i]
		local a = math.min(1, (now - r.start) / r.len)
		local ok, keep = pcall(r.step, a)
		if not ok or keep == false or a >= 1 then
			table.remove(runners, i)
			if r.done then
				r.done()
			end
		end
	end
end

-- Pooled effect parts ------------------------------------------------------------------------------------
-- Matte, never Neon: bloom turns Neon white and glaring at night. Brightness comes from trails, beams and
-- particles, which ignore scene light without blooming.

local AWAY = CFrame.new(0, 9000, 0)
local fxFolder: Folder? = nil
local freeParts: { Part } = {}
local busy: { Part } = {} -- oldest first
local lease: { [Part]: number } = {}
local leases = 0

local function folderOf(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "CombatFx"
	f.Parent = workspace
	fxFolder = f
	return f
end

local function plain(): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	return p
end

export type PartSpec = {
	color: Color3,
	size: Vector3,
	cf: CFrame,
	life: number, -- seconds until it goes back to the pool
	transparency: number?,
	shape: Enum.PartType?,
}

local function release(p: Part, id: number)
	if lease[p] ~= id then
		return -- already reused for something else
	end
	lease[p] = nil
	local i = table.find(busy, p)
	if i then
		table.remove(busy, i)
	end
	p.CFrame = AWAY
	p.Transparency = 1
	if p.Parent then
		table.insert(freeParts, p)
	end
end

-- Moves a pooled part; stops by itself when the part is handed to another effect.
function Fx.tween(p: Part, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(p, info, props)
	local id = lease[p]
	tween:Play()
	p:GetPropertyChangedSignal("Name"):Once(function() -- renamed on every new lease
		if lease[p] ~= id then
			tween:Cancel()
		end
	end)
end

-- A plain effect part from the pool. It goes back by itself after spec.life seconds; never Destroy it.
function Fx.part(spec: PartSpec): Part
	local limit = if Fx.reduced() then FxConfig.MaxParts // 2 else FxConfig.MaxParts
	local p: Part? = nil
	if #busy >= limit then
		p = table.remove(busy, 1)
	end
	while not p and #freeParts > 0 do
		local candidate = table.remove(freeParts) :: Part
		if candidate.Parent then
			p = candidate
		end
	end
	local part = p or plain()
	leases += 1
	local id = leases
	lease[part] = id
	part.Name = `Fx{id}`
	part.Shape = spec.shape or Enum.PartType.Block
	part.Color = spec.color
	part.Size = spec.size
	part.CFrame = spec.cf
	part.Transparency = spec.transparency or 0
	if not part.Parent then
		part.Parent = folderOf()
	end
	table.insert(busy, part)
	task.delay(spec.life, release, part, id)
	return part
end

-- True while the part still belongs to the effect that asked for it (compare with the name it had then).
function Fx.owns(p: Part, name: string): boolean
	return p.Name == name and lease[p] ~= nil
end

-- Light trails: a small carrier with a Trail between two points. Used for blades, bolts and arrows.
export type Streamer = { part: Part, a0: Attachment, a1: Attachment, trail: Trail, used: number }
local freeStreamers: { Streamer } = {}
local streamers = 0

-- offset0/offset1: the two edges of the ribbon, in the carrier's space. Nil when too many are flying.
function Fx.streamer(
	color: Color3,
	offset0: Vector3,
	offset1: Vector3,
	life: number,
	cf: CFrame,
	size: Vector3?,
	shape: Enum.PartType?
): Streamer?
	local limit = if Fx.reduced() then FxConfig.MaxTrails // 2 else FxConfig.MaxTrails
	if streamers >= limit then
		return nil
	end
	streamers += 1
	local s = table.remove(freeStreamers)
	if not s or not s.part.Parent then
		local part = plain()
		part.Name = "Streamer"
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent = part
		a1.Parent = part
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.LightEmission = 0.35
		trail.LightInfluence = 0
		trail.MinLength = 0.05
		trail.Enabled = false
		trail.Parent = part
		part.Parent = folderOf()
		s = { part = part, a0 = a0, a1 = a1, trail = trail, used = 0 }
	end
	local st = s :: Streamer
	st.trail.Enabled = false
	st.part.Shape = shape or Enum.PartType.Block
	st.part.Size = size or Vector3.new(0.1, 0.1, 0.1)
	st.part.Color = color:Lerp(Color3.new(1, 1, 1), 0.25)
	st.part.Transparency = if size then 0.1 else 1
	st.part.CFrame = cf
	st.a0.Position = offset0
	st.a1.Position = offset1
	st.trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color)
	st.trail.Transparency = NumberSequence.new(0.25, 1)
	st.trail.WidthScale = NumberSequence.new(1, 0.25)
	st.trail.FaceCamera = false
	st.trail.Lifetime = life
	st.trail:Clear()
	st.trail.Enabled = true
	return st
end

-- Hides the carrier and gives it back once its ribbon has faded.
function Fx.endStreamer(s: Streamer)
	s.trail.Enabled = false
	s.part.Transparency = 1
	task.delay(s.trail.Lifetime + 0.05, function()
		streamers -= 1
		s.part.CFrame = AWAY
		if s.part.Parent then
			table.insert(freeStreamers, s)
		end
	end)
end

-- A straight ribbon of light from a to b that fades (piercing shots, zaps, tongues of fire).
function Fx.streak(from: Vector3, to: Vector3, color: Color3, width: number, life: number)
	if (to - from).Magnitude < 0.3 then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.WorldPosition = from
	a1.WorldPosition = to
	a0.Parent = workspace.Terrain
	a1.Parent = workspace.Terrain
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = width * 0.6
	b.Width1 = width
	b.FaceCamera = true
	b.Segments = 1
	b.LightEmission = 0.35
	b.LightInfluence = 0
	b.Color = ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.35))
	b.Transparency = NumberSequence.new(0.35, 0.1)
	b.Parent = a0
	Fx.run(life, function(alpha)
		b.Transparency = NumberSequence.new(0.35 + 0.65 * alpha, 0.1 + 0.9 * alpha)
		b.Width0 = width * 0.6 * (1 - alpha * 0.7)
		b.Width1 = width * (1 - alpha * 0.7)
		return true
	end, function()
		a0:Destroy()
		a1:Destroy()
	end)
end

-- Particles ----------------------------------------------------------------------------------------------

local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"

-- fewer particles with reduced effects
local function scaled(count: number): number
	return if Fx.reduced() then math.ceil(count * 0.35) else count
end

local function emitterAt(pos: Vector3, life: number): (Attachment, ParticleEmitter)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARK_TEX
	e.Enabled = false
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.Parent = a
	Debris:AddItem(a, life + 0.2)
	return a, e
end

-- Radial burst of sparks in the weapon's colour.
function Fx.sparks(pos: Vector3, color: Color3, count: number, speed: number?)
	local _, e = emitterAt(pos, 0.6)
	local sp = speed or 22
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0, 0.2)
	e.Lifetime = NumberRange.new(0.18, 0.4)
	e.Speed = NumberRange.new(sp * 0.5, sp)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 6
	e:Emit(scaled(count))
end

-- Soft rising motes (deaths, level ups, seed drops).
function Fx.motes(pos: Vector3, color: Color3, count: number)
	local _, e = emitterAt(pos, 1.6)
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(3, 8)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, 4, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e:Emit(scaled(count))
end

-- Flat expanding ring on the ground (ability decals, impacts). Matte, not Neon (bloom washes it white).
function Fx.groundRing(pos: Vector3, radius: number, color: Color3, life: number?)
	local t = life or 0.45
	local p = Fx.part({
		color = color,
		transparency = 0.25,
		shape = Enum.PartType.Cylinder,
		size = Vector3.new(0.12, 1, 1),
		cf = CFrame.new(pos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		life = t + 0.05,
	})
	Fx.tween(
		p,
		t,
		{ Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 },
		Enum.EasingStyle.Quart
	)
end

-- Hit-stop -----------------------------------------------------------------------------------------------

-- Freezes the local character's animations for a moment, and the struck creature's procedural pose
-- (CreatureAnimator reads the local attribute FreezeUntil).
local frozen: { [AnimationTrack]: number } = {}
local frozenUntil = 0

function Fx.hitStop(target: Instance?, seconds: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		-- several hits can overlap: remember each track's real speed once and restore after the last one
		for _, track in animator:GetPlayingAnimationTracks() do
			if frozen[track] == nil then
				frozen[track] = track.Speed
				track:AdjustSpeed(0)
			end
		end
		frozenUntil = math.max(frozenUntil, os.clock() + seconds)
		task.delay(seconds + 0.005, function()
			if os.clock() < frozenUntil then
				return
			end
			for track, speed in frozen do
				if track.IsPlaying then
					track:AdjustSpeed(speed)
				end
			end
			table.clear(frozen)
		end)
	end
	if target then
		target:SetAttribute("FreezeUntil", os.clock() + seconds)
		target:SetAttribute("FlinchAt", os.clock())
	end
end

-- Camera shake -------------------------------------------------------------------------------------------

local shakeAmp = 0
local shakeUntil = 0
local shakeLen = 0.0001

function Fx.shake(degrees: number, seconds: number)
	if player:GetAttribute("ReducedShake") == true then
		return
	end
	local now = os.clock()
	if degrees >= shakeAmp * math.max(0, (shakeUntil - now) / shakeLen) then
		shakeAmp = degrees
		shakeUntil = now + seconds
		shakeLen = seconds
	end
end

-- Damage numbers -----------------------------------------------------------------------------------------

local function anchorOf(model: Instance): BasePart?
	if model:IsA("BasePart") then
		return model
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return if model:IsA("Model") then model.PrimaryPart else nil
end

export type NumberStyle = "normal" | "heavy" | "sig" | "hurt" | "crit" | "quiet" | "heal"

local numbers = 0 -- on screen now

-- Bouncy number: pops in large, settles, drifts up and sideways, fades. Abilities use the weapon colour.
function Fx.damageNumber(model: Instance, amount: number, style: NumberStyle, color: Color3?)
	local anchor = anchorOf(model)
	if not anchor then
		return
	end
	-- in a big fight the small numbers give way first
	local quiet = style == "quiet"
	if numbers >= FxConfig.MaxNumbers or (quiet and numbers >= FxConfig.MaxNumbers // 2) then
		return
	end
	numbers += 1
	local crit = style == "crit"
	local big = style == "heavy" or style == "sig" or crit
	local gui = Instance.new("BillboardGui")
	gui.Size = if crit
		then UDim2.fromOffset(210, 68)
		elseif big then UDim2.fromOffset(170, 56)
		elseif quiet then UDim2.fromOffset(80, 24)
		else UDim2.fromOffset(120, 40)
	local side = rng:NextNumber(-1.4, 1.4)
	gui.StudsOffsetWorldSpace = Vector3.new(side, 3.6, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = NUMBER_FONT
	label.TextScaled = true
	local n = tostring(math.max(1, math.round(amount)))
	label.Text = if style == "heavy"
		then `{n}!`
		elseif crit then `{n}!!`
		elseif style == "hurt" then `-{n}`
		elseif style == "heal" then `+{n}`
		else n
	label.TextColor3 = if style == "hurt"
		then FxConfig.DamageColors.hurt
		elseif style == "heavy" then FxConfig.DamageColors.heavy
		elseif crit then FxConfig.DamageColors.crit
		elseif quiet then FxConfig.DamageColors.quiet
		elseif style == "heal" then FxConfig.HealColor
		elseif style == "sig" and color then color
		else FxConfig.DamageColors.normal
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if big then 3 else 2
	stroke.Color = Color3.fromRGB(25, 12, 40)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = if crit then 2.3 elseif big then 1.9 elseif quiet then 1.1 else 1.5
	label.Rotation = if crit then rng:NextNumber(-9, 9) else 0
	scale.Parent = label
	label.Parent = gui
	gui.Parent = playerGui()
	TweenService
		:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local life = if big then 1.0 elseif quiet then 0.55 else 0.75
	TweenService:Create(gui, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(side * 1.6, 6, 0),
	}):Play()
	task.delay(life * 0.55, function()
		TweenService:Create(label, TweenInfo.new(life * 0.45), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(life * 0.45), { Transparency = 1 }):Play()
	end)
	task.delay(life + 0.05, function()
		numbers -= 1
		gui:Destroy()
	end)
end

-- "!" when a creature notices you.
function Fx.alert(model: Instance)
	local anchor = anchorOf(model)
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(40, 52)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 1)
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = NUMBER_FONT
	label.TextScaled = true
	label.Text = "!"
	label.TextColor3 = Color3.fromRGB(255, 210, 80)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 20, 10)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = label
	label.Parent = gui
	gui.Parent = playerGui()
	TweenService
		:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(0.8, function()
		TweenService:Create(label, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.25), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(gui, 1.1)
end

-- Pickup feed --------------------------------------------------------------------------------------------
-- Stacked lines right of centre: "XP ×5", "Star Deer Seed". Repeats within a few seconds merge.

type FeedLine = { frame: Frame, label: TextLabel, count: number, amount: number, text: string, last: number }

local feedFrame: Frame? = nil
local feedLines: { [string]: FeedLine } = {}
local FEED_LIFE = 3

local function feedGui(): Frame
	if feedFrame and feedFrame.Parent then
		return feedFrame
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PickupFeed"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui()
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0, 0.5)
	f.Position = UDim2.new(0.5, 90, 0.55, 0)
	f.Size = UDim2.fromOffset(260, 200)
	f.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = f
	feedFrame = f
	return f
end

local feedOrder = 0

-- key merges lines; amount adds up (XP), otherwise the count does ("×3").
function Fx.feed(key: string, text: string, color: Color3, amount: number?)
	local now = os.clock()
	local line = feedLines[key]
	if line and line.frame.Parent then
		line.count += 1
		line.amount += amount or 0
		line.last = now
	else
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, 24)
		feedOrder += 1
		f.LayoutOrder = feedOrder
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.FontFace = NUMBER_FONT
		l.TextSize = 20
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(20, 10, 35)
		stroke.Parent = l
		l.Parent = f
		f.Parent = feedGui()
		line = { frame = f, label = l, count = 1, amount = amount or 0, text = text, last = now }
		feedLines[key] = line
		l.Position = UDim2.fromOffset(-30, 0)
		TweenService
			:Create(l, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Position = UDim2.fromOffset(0, 0) })
			:Play()
	end
	local ln = line :: FeedLine
	ln.label.Text = if amount
		then `+{ln.amount} {ln.text}`
		elseif ln.count > 1 then `{ln.text} ×{ln.count}`
		else ln.text
	ln.label.TextTransparency = 0
	local pop = ln.label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	pop.Scale = 1.25
	pop.Parent = ln.label
	TweenService:Create(pop, TweenInfo.new(0.15), { Scale = 1 }):Play()
end

-- UI sounds: every button in our ScreenGuis plays a hover and a click. A button's "Sfx" attribute names
-- the click sound instead ("equip", "release", "error"; "none" for silence).
local lastHover = 0
local hooked: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hookButton(b: Instance)
	if not b:IsA("GuiButton") or hooked[b] then
		return
	end
	hooked[b] = true
	b.MouseEnter:Connect(function()
		local now = os.clock()
		if now - lastHover > 0.06 then
			lastHover = now
			Fx.sound("ui_hover")
		end
	end)
	b.Activated:Connect(function()
		local key = b:GetAttribute("Sfx")
		if key ~= "none" then
			Fx.sound(if type(key) == "string" then `ui_{key}` else "ui_click")
		end
	end)
end

function Fx.start()
	local pg = playerGui()
	for _, d in pg:GetDescendants() do
		hookButton(d)
	end
	pg.DescendantAdded:Connect(hookButton)
	RunService.RenderStepped:Connect(stepRunners)
	RunService:BindToRenderStep("MysticalShake", Enum.RenderPriority.Camera.Value + 2, function()
		local now = os.clock()
		if now < shakeUntil then
			local k = (shakeUntil - now) / shakeLen
			local a = math.rad(shakeAmp * k)
			local cam = workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.Angles(rng:NextNumber(-a, a), rng:NextNumber(-a, a), 0)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for key, line in feedLines do
				if now - line.last > FEED_LIFE then
					feedLines[key] = nil
					local l = line.label
					TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
					local stroke = l:FindFirstChildOfClass("UIStroke")
					if stroke then
						TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
					end
					Debris:AddItem(line.frame, 0.35)
				end
			end
		end
	end)
end

return Fx
