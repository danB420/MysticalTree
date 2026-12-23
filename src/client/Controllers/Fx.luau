--!strict
-- Shared feedback toolkit (polish pass 2026-12-20): sounds, pooled effect parts, light trails, spark bursts,
-- hit-stop, camera shake, damage numbers, the "!" alert pop and the pickup feed. Presentation only; other controllers call it.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FxConfig = require(ReplicatedStorage.Shared.Config.Fx)
local SoundPack = require(ReplicatedStorage.Shared.Config.SoundPack)
local VfxArt = require(ReplicatedStorage.Shared.Config.VfxArt)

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
local lastPick: { [string]: number } = {}
function Fx.sound(key: string, pos: Vector3?, volumeScale: number?, index: number?, pitchScale: number?)
	local bendBy = pitchScale or 1
	local pk = SoundPack.Keys[key]
	if pk then
		local n = #pk.clips
		local pick = if index then (index - 1) % n + 1 else rng:NextInteger(1, n)
		if not index and n > 1 and pick == lastPick[key] then
			pick = pick % n + 1 -- never the same take twice in a row
		end
		lastPick[key] = pick
		local name = pk.clips[pick]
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

-- Parts can wear a model (VfxArt.Prop). The mesh is a child, so the pool takes it off again before the next use.
local function undress(p: Part)
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh:Destroy()
		p.Material = Enum.Material.SmoothPlastic
	end
end

function Fx.wear(p: Part, prop: VfxArt.Prop, scale: number): SpecialMesh
	local mesh = p:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = prop.mesh
	mesh.TextureId = prop.tex
	mesh.VertexColor = prop.tint
	mesh.Scale = prop.size / prop.native * scale
	mesh.Parent = p
	p.Material = if prop.neon then Enum.Material.Neon else Enum.Material.Fabric
	return mesh
end

-- A pooled part that shows a model. `foot` is where the whole model stands; use Fx.poseProp to move or grow it.
function Fx.prop(prop: VfxArt.Prop, foot: CFrame, scale: number, life: number): Part
	local p = Fx.part({ color = Color3.new(1, 1, 1), size = Vector3.one, cf = foot, life = life })
	Fx.wear(p, prop, scale)
	Fx.poseProp(p, prop, foot, scale)
	return p
end

-- girth: thickness against the height (1 = as modelled).
function Fx.poseProp(p: Part, prop: VfxArt.Prop, foot: CFrame, scale: number, girth: number?)
	local wide = scale * (girth or 1)
	local shape = Vector3.new(wide, scale, wide)
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.Scale = prop.size / prop.native * shape
	end
	p.CFrame = foot * CFrame.new(prop.at * shape)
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
	undress(part)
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
export type Streamer = {
	part: Part,
	a0: Attachment,
	a1: Attachment,
	trail: Trail,
	halo: ParticleEmitter, -- soft light around the head (Fx.dress)
	bits: ParticleEmitter, -- little shapes left behind (Fx.dress)
}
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
		trail.Texture = VfxArt.Tex.ribbon
		trail.TextureMode = Enum.TextureMode.Stretch
		trail.LightEmission = 0.4
		trail.LightInfluence = 0
		trail.MinLength = 0.05
		trail.Enabled = false
		trail.Parent = part
		local halo = Instance.new("ParticleEmitter")
		halo.Enabled = false
		halo.Texture = VfxArt.Tex.glow
		halo.LightEmission = 0.5
		halo.LightInfluence = 0
		halo.Lifetime = NumberRange.new(0.1)
		halo.Rate = 30
		halo.Speed = NumberRange.new(0)
		halo.LockedToPart = true
		halo.Transparency = NumberSequence.new(0.45)
		halo.Parent = part
		local bits = Instance.new("ParticleEmitter")
		bits.Enabled = false
		bits.LightEmission = 0.25
		bits.LightInfluence = 0.15
		bits.Lifetime = NumberRange.new(0.3, 0.6)
		bits.Speed = NumberRange.new(1, 4)
		bits.SpreadAngle = Vector2.new(180, 180)
		bits.Rotation = NumberRange.new(0, 360)
		bits.RotSpeed = NumberRange.new(-200, 200)
		bits.Parent = part
		part.Parent = folderOf()
		s = { part = part, a0 = a0, a1 = a1, trail = trail, halo = halo, bits = bits }
	end
	local st = s :: Streamer
	undress(st.part)
	st.trail.Enabled = false
	st.part.Shape = shape or Enum.PartType.Block
	st.part.Size = size or Vector3.new(0.1, 0.1, 0.1)
	st.part.Color = color:Lerp(Color3.new(1, 1, 1), 0.25)
	st.part.Transparency = if size then 0.1 else 1
	st.part.CFrame = cf
	st.a0.Position = offset0
	st.a1.Position = offset1
	st.trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color)
	st.trail.Transparency = NumberSequence.new(0.05, 0.7)
	st.trail.WidthScale = NumberSequence.new(1, 0.5)
	st.trail.FaceCamera = false
	st.trail.Lifetime = life
	st.trail:Clear()
	st.trail.Enabled = true
	return st
end

-- A soft halo round the head, and the weapon's little shapes drifting off behind it.
function Fx.dress(
	s: Streamer,
	color: Color3,
	halo: number,
	bitTexture: string?,
	accent: Color3?,
	falls: number?
)
	s.halo.Color = ColorSequence.new(color)
	s.halo.Size = NumberSequence.new(halo)
	s.halo.Enabled = halo > 0
	if bitTexture and not Fx.reduced() then
		s.bits.Texture = bitTexture
		s.bits.Color = ColorSequence.new(accent or color, color)
		s.bits.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2 + halo * 0.12),
			NumberSequenceKeypoint.new(1, 0),
		})
		s.bits.Acceleration = Vector3.new(0, -(falls or 0), 0)
		s.bits.Rate = 34
		s.bits.Enabled = true
	end
end

-- Hides the carrier and gives it back once its ribbon has faded.
function Fx.endStreamer(s: Streamer)
	s.trail.Enabled = false
	s.halo.Enabled = false
	s.bits.Enabled = false
	s.part.Transparency = 1
	task.delay(math.max(s.trail.Lifetime + 0.05, 0.6), function()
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
	b.Width0 = width * 1.5
	b.Width1 = width * 0.7
	b.FaceCamera = true
	b.Segments = 1
	b.LightEmission = 0.4
	b.LightInfluence = 0
	b.Texture = VfxArt.Tex.ribbon
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureSpeed = 0
	b.Attachment0 = a1 -- the ribbon's bright head is where it struck
	b.Attachment1 = a0
	b.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	b.Transparency = NumberSequence.new(0, 0.2)
	b.Parent = a0
	Fx.run(life, function(alpha)
		b.Transparency = NumberSequence.new(alpha, math.min(1, 0.2 + 1.4 * alpha))
		b.Width0 = width * 1.5 * (1 - alpha * 0.7)
		b.Width1 = width * 0.7 * (1 - alpha * 0.7)
		return true
	end, function()
		a0:Destroy()
		a1:Destroy()
	end)
end

-- Flat textured ribbons (Beams): crescents, ground rings, cast circles ------------------------------------

export type Ribbon = { a0: Attachment, a1: Attachment, beam: Beam }
local freeRibbons: { Ribbon } = {}
local ribbons = 0

-- A beam whose image hasn't arrived is painted as a solid block, so ribbons wait until theirs was fetched.
-- Preloading a bare id reports a failure for newer images; as a Decal the same image loads.
local fetched: { [string]: boolean } = {}
local function preload()
	for _, tex in VfxArt.Tex :: any do
		task.spawn(function()
			local decal = Instance.new("Decal")
			decal.Texture = tex
			ContentProvider:PreloadAsync({ decal })
			fetched[tex] = true
			decal:Destroy()
		end)
	end
	-- the models too, or the first roots of a fight come up unseen
	local props: { VfxArt.Prop } = { VfxArt.LightBlade }
	table.move(VfxArt.Roots, 1, #VfxArt.Roots, #props + 1, props)
	table.move(VfxArt.Tree, 1, #VfxArt.Tree, #props + 1, props)
	for _, prop in props do
		task.spawn(function()
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = prop.mesh
			mesh.TextureId = prop.tex
			ContentProvider:PreloadAsync({ mesh })
			mesh:Destroy()
		end)
	end
	for _, id in SoundPack.Atlases :: any do -- else the first swing is silent
		if id ~= 0 then
			task.spawn(function()
				local sound = Instance.new("Sound")
				sound.SoundId = `rbxassetid://{id}`
				ContentProvider:PreloadAsync({ sound })
				sound:Destroy()
			end)
		end
	end
end

-- A beam lies across its attachments' Y axis and its images run lengthwise from top to bottom. This turn lays it
-- flat: with `* Fx.Flat` the attachment's old Y axis is the flat side's normal and -Z the image's left edge.
Fx.Flat = CFrame.Angles(-math.pi / 2, 0, 0)

-- A pooled Beam between two attachments (tex "" = plain colour). Nil when too many are showing. Give it back with Fx.endRibbon.
function Fx.ribbon(tex: string, emission: number): Ribbon?
	local limit = if Fx.reduced() then FxConfig.MaxRibbons // 2 else FxConfig.MaxRibbons
	if ribbons >= limit or (tex ~= "" and not fetched[tex]) then
		return nil
	end
	ribbons += 1
	local r = table.remove(freeRibbons)
	if not r or not r.beam.Parent then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name = "FxRibbon"
		a1.Name = "FxRibbon"
		a0.Parent = workspace.Terrain
		a1.Parent = workspace.Terrain
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = false
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureLength = 1
		b.TextureSpeed = 0
		b.Parent = a0
		r = { a0 = a0, a1 = a1, beam = b }
	end
	local got = r :: Ribbon
	got.beam.Texture = tex
	got.beam.LightEmission = emission
	got.beam.LightInfluence = 0
	got.beam.CurveSize0 = 0
	got.beam.CurveSize1 = 0
	got.beam.Segments = 1
	got.beam.ZOffset = 0
	got.beam.Transparency = NumberSequence.new(1)
	got.beam.Enabled = true
	return got
end

function Fx.endRibbon(r: Ribbon)
	ribbons -= 1
	r.beam.Enabled = false
	if r.beam.Parent then
		table.insert(freeRibbons, r)
	end
end

export type QuadSpec = {
	tex: string,
	cf: CFrame, -- centre; its Y axis points away from the flat side
	size: number, -- edge length in studs
	to: number?, -- grows or shrinks to this
	color: Color3,
	life: number,
	alpha: number?, -- 1 = opaque
	hold: number?, -- part of the life before it starts to fade
	spin: number?, -- radians per second
	linear: boolean?, -- even growth instead of a burst
	emission: number?,
	still: boolean?, -- `follow` only says how long it lasts: it stays where it is
	influence: number?, -- 1 = lit by the world (cracks), 0 = shines
	follow: (() -> CFrame?)?, -- keeps it under something that moves
}

-- How the ground lies under a flat picture: turned with the slope, lifted over half of what still sticks out, and
-- drawn in front of the rest (second result, a Beam.ZOffset), so that hollows and humps don't cut pieces off.
function Fx.lieOn(cf: CFrame, reach: number): (CFrame, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local world = workspace:FindFirstChild("World")
	local creatures = world and world:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	params.FilterDescendantsInstances = ignore
	local at = cf.Position
	local function height(dx: number, dz: number): number
		local hit = workspace:Raycast(at + Vector3.new(dx, 4, dz), Vector3.new(0, -9, 0), params)
		-- trunks, rocks and drops don't count
		return if hit and hit.Normal.Y > 0.6 then hit.Position.Y - at.Y else 0
	end
	local tiltX, tiltZ, mean, top = 0, 0, 0, 0
	local spots: { Vector3 } = {}
	for ring = 1, 2 do
		local d = reach * (if ring == 1 then 0.5 else 0.92)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local x, z = math.cos(a) * d, math.sin(a) * d
			local h = height(x, z)
			table.insert(spots, Vector3.new(x, h, z))
			tiltX += h * x
			tiltZ += h * z
			mean += h / 16
		end
	end
	-- least squares: the plane that fits the sixteen spots best
	local spread = 4 * reach * reach * (0.5 ^ 2 + 0.92 ^ 2)
	tiltX /= spread
	tiltZ /= spread
	for _, s in spots do
		top = math.max(top, s.Y - (mean + tiltX * s.X + tiltZ * s.Z))
	end
	top = math.max(top, -mean) -- the middle itself is a spot too
	local up = Vector3.new(-tiltX, 1, -tiltZ).Unit
	local turn = CFrame.fromMatrix(Vector3.zero, up:Cross(cf.ZVector).Unit, up)
	return CFrame.new(at + Vector3.new(0, mean + top * 0.5, 0)) * turn, math.min(top * 1.6, 5)
end

-- A textured square lying in the world: any size, unlike a particle.
function Fx.quad(q: QuadSpec)
	local r = Fx.ribbon(q.tex, q.emission or 0.35)
	if not r then
		return
	end
	r.beam.Color = ColorSequence.new(q.color)
	r.beam.LightInfluence = q.influence or 0
	local alpha, hold, to = q.alpha or 1, q.hold or 0, q.to or q.size
	local widest = math.max(q.size, to)
	r.beam.ZOffset = math.min(0.6 + widest * 0.05, 2) -- drawn over small bumps in the ground
	local lying: CFrame? = nil
	if widest >= 5 and q.cf.UpVector.Y > 0.98 and (not q.follow or q.still) then
		local laid, front = Fx.lieOn(q.cf, widest / 2)
		lying = laid
		r.beam.ZOffset += front
	end
	Fx.run(q.life, function(a)
		local cf = q.cf
		if q.follow then
			local now = q.follow()
			if not now then
				return false
			end
			cf = now
		end
		cf = lying or cf
		local e = if q.linear then a else 1 - (1 - a) ^ 3
		local half = (q.size + (to - q.size) * e) / 2
		cf *= CFrame.Angles(0, (q.spin or 0) * a * q.life, 0)
		r.a0.WorldCFrame = cf * CFrame.new(-half, 0, 0) * Fx.Flat
		r.a1.WorldCFrame = cf * CFrame.new(half, 0, 0) * Fx.Flat
		r.beam.Width0 = half * 2
		r.beam.Width1 = half * 2
		local fade = if a <= hold then 1 else 1 - ((a - hold) / math.max(1 - hold, 1e-3)) ^ 1.5
		r.beam.Transparency = NumberSequence.new(1 - alpha * fade)
		return true
	end, function()
		Fx.endRibbon(r)
	end)
end

-- Particles ----------------------------------------------------------------------------------------------

local Tex = VfxArt.Tex

-- fewer particles with reduced effects
function Fx.scaled(count: number): number
	return if Fx.reduced() then math.ceil(count * 0.35) else count
end

local emitters = 0

-- A silent one-off emitter at a point: set it up and call Emit. `dir` = where its front (and default emission)
-- points. It cleans itself up `life` seconds after now. Nil when the screen is already full of them.
function Fx.emitter(pos: Vector3, life: number, dir: Vector3?): ParticleEmitter?
	local limit = if Fx.reduced() then FxConfig.MaxEmitters // 2 else FxConfig.MaxEmitters
	if emitters >= limit then
		return nil
	end
	emitters += 1
	local a = Instance.new("Attachment")
	a.Name = "FxEmitter"
	a.Parent = workspace.Terrain
	if dir and dir.Magnitude > 0.01 then
		local up = if math.abs(dir.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		a.WorldCFrame = CFrame.lookAt(pos, pos + dir, up)
	else
		a.WorldPosition = pos
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightEmission = 0.4
	e.LightInfluence = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.Parent = a
	task.delay(life + 0.2, function()
		emitters -= 1
		a:Destroy()
	end)
	return e
end

-- Sparks in the weapon's colour that point where they fly: a burst, or a spray along `dir`.
function Fx.sparks(pos: Vector3, color: Color3, count: number, speed: number?, dir: Vector3?)
	local e = Fx.emitter(pos, 0.5, dir)
	if not e then
		return
	end
	local sp = speed or 22
	e.Texture = Tex.needle
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.65), color)
	e.LightEmission = 0.55
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.7, 0.5),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	e.Transparency = NumberSequence.new(0, 0.25)
	e.Lifetime = NumberRange.new(0.14, 0.34)
	e.Speed = NumberRange.new(sp * 0.45, sp * 1.25)
	e.SpreadAngle = if dir then Vector2.new(38, 38) else Vector2.new(180, 180)
	e.Drag = 5
	e:Emit(Fx.scaled(count))
end

-- Soft rising motes (deaths, level ups, seed drops).
function Fx.motes(pos: Vector3, color: Color3, count: number)
	local e = Fx.emitter(pos, 1.6)
	if not e then
		return
	end
	e.Texture = Tex.spore
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.4), color)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.15, 0.55, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0.05, 0.6)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, 4, 0)
	e.Drag = 1.5
	e.EmissionDirection = Enum.NormalId.Top
	e:Emit(Fx.scaled(count))
end

-- A shockwave running out along the ground.
function Fx.groundRing(pos: Vector3, radius: number, color: Color3, life: number?)
	Fx.quad({
		tex = Tex.ring,
		cf = CFrame.new(pos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
		size = radius * 0.5,
		to = radius * 2,
		color = color,
		life = life or 0.45,
		alpha = 0.9,
		emission = 0.35,
	})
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

-- A short push of the view (degrees: up/down, left/right) that springs back: blows you can feel without the
-- jitter of a shake.
local kickPitch, kickYaw = 0, 0

function Fx.kick(pitch: number, yaw: number)
	if player:GetAttribute("ReducedShake") == true then
		return
	end
	kickPitch = math.clamp(kickPitch + pitch, -2, 2)
	kickYaw = math.clamp(kickYaw + yaw, -2, 2)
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
	preload()
	local pg = playerGui()
	for _, d in pg:GetDescendants() do
		hookButton(d)
	end
	pg.DescendantAdded:Connect(hookButton)
	RunService.RenderStepped:Connect(stepRunners)
	RunService:BindToRenderStep("MysticalShake", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local now = os.clock()
		if math.abs(kickPitch) + math.abs(kickYaw) > 0.01 then
			local cam = workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(kickPitch), math.rad(kickYaw), 0)
			local keep = math.exp(-14 * dt)
			kickPitch *= keep
			kickYaw *= keep
		end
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
