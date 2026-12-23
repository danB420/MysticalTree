--!strict
-- Sends attack requests and plays combat feedback. Presentation only: the server decides hits.
-- Our own basic attacks are drawn the moment we fire (prediction); the server's copy of them is skipped.
-- Everything else (signatures, other players, creatures) is drawn from CombatEvent. Each effect wears the
-- weapon's fxColor; parts and light trails come from the pools in Controllers/Fx, poses from WeaponAnim.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local WeaponDefs = require(Shared.Content.Weapons)
local CombatConfig = require(Shared.Config.Combat)
local FxConfig = require(Shared.Config.Fx)
local Damage = require(Shared.Logic.Damage)
local Stats = require(Shared.Logic.Stats)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local Targeting = require(script.Parent.Targeting)
local WeaponAnim = require(script.Parent.WeaponAnim)

type WeaponDef = WeaponDefs.WeaponDef
type AbilityDef = WeaponDefs.AbilityDef

local player = Players.LocalPlayer :: Player
local WHITE = Color3.new(1, 1, 1)
local BARK = Color3.fromRGB(86, 62, 48)
local FEET = Vector3.new(0, 2.6, 0) -- root to ground
local MUZZLE = Vector3.new(0, 1.5, 0) -- shots leave from the chest (same as the server)
local rng = Random.new()

-- The weapon a character holds (server sets attribute WeaponId), for colours and sounds.
local function weaponOfChar(char: Instance?): WeaponDef
	local id = char and char:GetAttribute("WeaponId")
	return WeaponDefs[id :: any] or WeaponDefs.w_sword_starter
end

local CombatClient = {}
-- Other controllers (hint, hatchery crack mode) set these to take over a verb.
CombatClient.blocked = { Attack = false, Signature = false } :: { [string]: boolean }
-- Fires with each kill reward event (Hud tallies the trip summary from it).
CombatClient.Rewarded = Instance.new("BindableEvent")
-- How far a held attack is drawn or charged, 0..1 (nil = nothing held); Aim shows it at the crosshair.
CombatClient.charge = nil :: number?

local function rootOf(model: Instance?): BasePart?
	if not model or not model:IsA("Model") then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function pitchOf(from: Vector3, to: Vector3): number
	local d = to - from
	return if d.Magnitude > 0.1 then math.asin(math.clamp(d.Unit.Y, -1, 1)) else 0
end

-- One white (or status-coloured) flash per model; a new hit restarts it instead of adding another Highlight.
local flashes: { [Instance]: { h: Highlight, untilT: number } } = {}
local function flash(model: Instance, color: Color3, seconds: number)
	local now = os.clock()
	local f = flashes[model]
	if not f or not f.h.Parent then
		local h = Instance.new("Highlight")
		h.FillTransparency = 0.45
		h.OutlineTransparency = 0.2
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		f = { h = h, untilT = 0 }
		flashes[model] = f
		h.Parent = model
	end
	local cur = f :: { h: Highlight, untilT: number }
	cur.h.FillColor = color
	cur.h.OutlineColor = color
	cur.untilT = now + seconds
	task.delay(seconds, function()
		if flashes[model] == cur and os.clock() >= cur.untilT - 0.005 then
			flashes[model] = nil
			cur.h:Destroy()
		end
	end)
end

local function fadeOut(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
		end
	end
end

-- Telegraph markers (GDD: readable, heavy attacks more pronounced, no generic red circles):
-- a dim gold area shows where it lands, a brighter fill grows to the edge as the windup runs out.
local TELL_COLOR = Color3.fromRGB(255, 186, 72)
local TELL_FILL = Color3.fromRGB(255, 225, 140)

local function groundY(pos: Vector3): number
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
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else pos.Y
end

local LAID = CFrame.Angles(0, 0, math.pi / 2) -- turns a cylinder into a flat disc

local function disc(pos: Vector3, radius: number, color: Color3, transparency: number, life: number): Part
	return Fx.part({
		color = color,
		transparency = transparency,
		shape = Enum.PartType.Cylinder,
		size = Vector3.new(0.1, radius * 2, radius * 2),
		cf = CFrame.new(pos) * LAID,
		life = life,
	})
end

local function ringMarker(
	pos: Vector3,
	radius: number,
	duration: number,
	areaColor: Color3?,
	fillColor: Color3?
)
	local at = Vector3.new(pos.X, groundY(pos) + 0.12, pos.Z)
	disc(at, radius, areaColor or TELL_COLOR, 0.55, duration + 0.1)
	local fill = disc(at + Vector3.new(0, 0.02, 0), 0.1, fillColor or TELL_FILL, 0.3, duration + 0.1)
	Fx.tween(fill, duration, { Size = Vector3.new(0.12, radius * 2, radius * 2) }, Enum.EasingStyle.Linear)
end

local function laneMarker(
	pos: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	duration: number,
	areaColor: Color3?,
	fillColor: Color3?
)
	local y = groundY(pos) + 0.12
	local origin = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X + dir.X, y, pos.Z + dir.Z))
	Fx.part({
		color = areaColor or TELL_COLOR,
		transparency = 0.55,
		size = Vector3.new(width, 0.1, length),
		cf = origin * CFrame.new(0, 0, -length / 2),
		life = duration + 0.1,
	})
	local fill = Fx.part({
		color = fillColor or TELL_FILL,
		transparency = 0.3,
		size = Vector3.new(width, 0.12, 0.2),
		cf = origin * CFrame.new(0, 0.01, -0.1),
		life = duration + 0.1,
	})
	Fx.tween(fill, duration, {
		Size = Vector3.new(width, 0.12, length),
		CFrame = origin * CFrame.new(0, 0.01, -length / 2),
	}, Enum.EasingStyle.Linear)
end

local function impactFx(pos: Vector3, radius: number)
	Fx.groundRing(Vector3.new(pos.X, groundY(pos), pos.Z), radius * 1.1, Color3.fromRGB(255, 240, 200), 0.3)
end

local function beamFx(from: Vector3, to: Vector3)
	Fx.streak(from, to, Color3.fromRGB(235, 110, 170), 0.8, 0.25)
end

local function projectileFx(from: Vector3, to: Vector3, duration: number, radius: number)
	ringMarker(to, radius, duration)
	local color = Color3.fromRGB(120, 230, 90)
	local s = Fx.streamer(
		color,
		Vector3.new(0, 0.5, 0),
		Vector3.new(0, -0.5, 0),
		0.25,
		CFrame.new(from),
		Vector3.new(1.4, 1.4, 1.4),
		Enum.PartType.Ball
	)
	if s then
		s.trail.FaceCamera = true
	end
	Fx.run(duration, function(a)
		if s then
			s.part.CFrame = CFrame.new(from:Lerp(to, a) + Vector3.new(0, 24 * a * (1 - a), 0))
		end
		return true
	end, function()
		if s then
			Fx.endStreamer(s)
		end
		impactFx(to, radius)
	end)
end

local STATUS_TEXT: { [string]: { text: string, color: Color3 } } = {
	Stun = { text = "Stunned", color = Color3.fromRGB(255, 225, 90) },
	Slow = { text = "Slowed", color = Color3.fromRGB(120, 190, 255) },
	Poison = { text = "Poisoned", color = Color3.fromRGB(130, 230, 90) },
	Interrupt = { text = "Interrupted!", color = Color3.fromRGB(255, 255, 255) },
}

local function floatText(model: Instance, text: string, color: Color3, seconds: number)
	local anchor = rootOf(model) or (model:IsA("Model") and model.PrimaryPart) or nil
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	Debris:AddItem(gui, math.max(0.6, seconds))
end

-- True when this creature hasn't shown this status for a little while.
local statusShown: { [Instance]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local function due(model: Instance, what: string, gap: number): boolean
	local shown = statusShown[model]
	if not shown then
		shown = {}
		statusShown[model] = shown
	end
	local now = os.clock()
	if now - (shown[what] or -math.huge) < gap then
		return false
	end
	shown[what] = now
	return true
end

local function statusTextDue(model: Instance, text: string): boolean
	return due(model, text, 2.5)
end

local function pinnedSoundDue(model: Instance): boolean
	return due(model, "sound", 2.5)
end

local function onTelegraph(target: Instance, ev: any)
	local duration = tonumber(ev.duration) or 0.5
	flash(target, TELL_COLOR, duration)
	local body = rootOf(target)
	Fx.sound("telegraph", if body then body.Position else nil)
	if typeof(ev.name) == "string" then
		task.delay(duration, function()
			if target.Parent then
				Fx.creature(target, ev.name)
			end
		end)
	end
	local pos = ev.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	if ev.shape == "ring" then
		ringMarker(pos, tonumber(ev.radius) or 6, duration)
	elseif ev.shape == "lane" and typeof(ev.dir) == "Vector3" then
		laneMarker(pos, ev.dir, tonumber(ev.length) or 10, tonumber(ev.width) or 4, duration)
	end
end

-- Swings --------------------------------------------------------------------------------------------------

type SwingLook = { time: number, blade: number, pitch: number, volume: number }

-- A crescent of light swept by an invisible blade. Every type has its own reach, arc, speed and tilt; mace
-- finishers and heavy blows come straight down instead.
local function swingFx(char: Model, combo: number, last: boolean, heavy: boolean)
	local root = rootOf(char)
	if not root then
		return
	end
	local w = weaponOfChar(char)
	local look: SwingLook = FxConfig.Swing[w.weaponType] or FxConfig.Swing.sword
	local color = w.fxColor
	local big = last or heavy
	local len = math.min(w.basic.range, 14)
	local mine = char == player.Character
	Fx.sound(
		"swing",
		root.Position,
		look.volume * (if big then 1.25 else 1) * (if mine then 1 else 0.7),
		nil,
		look.pitch * (if big then 0.92 else 1)
	)
	local down = heavy or (last and (w.weaponType == "mace" or w.weaponType == "sword"))
	local half = math.rad((w.arcDegrees or 110) / 2)
	local dir = if combo % 2 == 1 then -1 else 1 -- odd swings go right to left
	local tilt = CFrame.Angles(0, 0, if down then 0 else math.rad(dir * 9))
	local function at(a: number): CFrame
		local r = rootOf(char)
		local base = (if r then r.CFrame else (root :: BasePart).CFrame) * CFrame.new(0, 0.4, 0)
		local e = 1 - (1 - a) ^ 2
		if down then
			return base * CFrame.Angles(math.rad(115 - 145 * e), 0, 0)
		end
		return base * tilt * CFrame.Angles(0, dir * (half - 2 * half * e), 0)
	end
	local seconds = look.time * (if heavy then 1.25 else 1)
	local edge = look.blade * (if big then 0.9 else 0.5)
	-- seen from behind, a blow straight down needs its width sideways
	local inner = if down then Vector3.new(-edge * 1.4, 0, -len) else Vector3.new(0, 0, -len * 0.42)
	local outer = if down then Vector3.new(edge * 1.4, 0, -len) else Vector3.new(0, 0, -len)
	local rimA = if down then Vector3.new(0, 0, -len * 0.6) else Vector3.new(0, edge, -len)
	local rimB = if down then Vector3.new(0, 0, -len) else Vector3.new(0, -edge, -len)
	local arc = Fx.streamer(color, inner, outer, 0.13 + seconds * 0.35, at(0))
	-- a brighter rim along the edge
	local rim = if Fx.reduced()
		then nil
		else Fx.streamer(color:Lerp(WHITE, 0.45), rimA, rimB, 0.1 + seconds * 0.3, at(0))
	Fx.run(seconds, function(a)
		local cf = at(a)
		if arc then
			arc.part.CFrame = cf
		end
		if rim then
			rim.part.CFrame = cf
		end
		return true
	end, function()
		if arc then
			Fx.endStreamer(arc)
		end
		if rim then
			Fx.endStreamer(rim)
		end
	end)
	if big then
		local thump = w.basic.thump
		if thump then
			task.delay(seconds * 0.6, function()
				local r = rootOf(char)
				if r then
					local spot = r.Position + r.CFrame.LookVector * w.basic.range * 0.8
					spot = Vector3.new(spot.X, groundY(spot), spot.Z)
					Fx.groundRing(spot, thump, color, 0.4)
					Fx.sparks(spot + Vector3.new(0, 0.6, 0), color, 12, 18)
				end
			end)
		elseif heavy then
			Fx.groundRing(root.Position - FEET, len * 0.9, color, 0.35)
		end
	end
end

-- Shots ---------------------------------------------------------------------------------------------------

type ShotLook = { size: Vector3, shape: Enum.PartType, trail: number, life: number }
local BALL, BLOCK = Enum.PartType.Ball, Enum.PartType.Block
local SHOTS: { [string]: ShotLook } = {
	wand = { size = Vector3.new(0.65, 0.65, 0.65), shape = BALL, trail = 0.3, life = 0.16 },
	staff = { size = Vector3.new(1.25, 1.25, 1.25), shape = BALL, trail = 0.6, life = 0.26 },
	warstaff = { size = Vector3.new(0.7, 0.7, 0.7), shape = BALL, trail = 0.35, life = 0.14 },
	bow = { size = Vector3.new(0.14, 0.14, 2.2), shape = BLOCK, trail = 0.12, life = 0.14 },
	greatbow = { size = Vector3.new(0.24, 0.24, 3.6), shape = BLOCK, trail = 0.3, life = 0.24 },
	crossbow = { size = Vector3.new(0.16, 0.16, 1.4), shape = BLOCK, trail = 0.12, life = 0.09 },
	note = { size = Vector3.new(0.6, 0.6, 0.6), shape = BALL, trail = 0.35, life = 0.35 },
	blade = { size = Vector3.new(0.12, 0.4, 2), shape = BLOCK, trail = 0.3, life = 0.16 },
	hornet = { size = Vector3.new(0.35, 0.35, 0.7), shape = BLOCK, trail = 0.18, life = 0.2 },
	star = { size = Vector3.new(1, 1, 1), shape = BLOCK, trail = 0.5, life = 0.22 },
}

-- Something small that flies with a ribbon behind it. path(0..1) gives its position.
local function flyer(
	look: string,
	color: Color3,
	seconds: number,
	path: (a: number) -> Vector3,
	done: (() -> ())?
)
	local l = SHOTS[look] or SHOTS.wand
	local s = Fx.streamer(
		color,
		Vector3.new(0, l.trail, 0),
		Vector3.new(0, -l.trail, 0),
		l.life,
		CFrame.new(path(0)),
		l.size,
		l.shape
	)
	if s then
		s.trail.FaceCamera = true
	end
	local prev = path(0)
	local facing = CFrame.lookAt(prev, path(0.1) + Vector3.new(0, 0, 1e-3)).Rotation
	Fx.run(math.max(seconds, 0.03), function(a)
		local p = path(a)
		if s then
			if (p - prev).Magnitude > 0.02 then
				facing = CFrame.lookAt(prev, p).Rotation
			end
			s.part.CFrame = CFrame.new(p) * facing
		end
		prev = p
		return true
	end, function()
		if s then
			Fx.endStreamer(s)
		end
		if done then
			done()
		end
	end)
end

local function splashFx(pos: Vector3, radius: number, color: Color3)
	Fx.groundRing(Vector3.new(pos.X, groundY(pos), pos.Z), radius, color, 0.35)
	Fx.sparks(pos, color, 12, 20)
end

local function shotFx(
	char: Instance?,
	w: WeaponDef,
	from: Vector3,
	to: Vector3,
	seconds: number,
	look: string?,
	mute: boolean?
)
	local splash = w.basic.splash
	flyer(look or w.weaponType, w.fxColor, seconds, function(a)
		return from:Lerp(to, a)
	end, function()
		if splash and not look then
			splashFx(to, splash, w.fxColor)
		end
	end)
	if not mute then
		local s = FxConfig.Shot[w.weaponType]
		local key = if w.class == "Ranger" then "shoot_arrow" else "shoot_bolt"
		local quiet = if char == player.Character then 1 else 0.65
		Fx.sound(key, from, (if s then s.volume else 1) * quiet, nil, if s then s.pitch else 1)
	end
end

-- Ability input ----------------------------------------------------------------------------------------

local pressedAt: { [string]: number } = {}
-- Hold-to-charge kinds fire on release; the rest fire on press.
local HOLD_KINDS: { [string]: boolean } = { Combo = true, Arrow = true }
local cooldownUntil: { [string]: number } = {}
CombatClient.Cooldown = {} :: { [string]: { untilT: number, duration: number } }

local function equippedWeapon(): WeaponDef
	return weaponOfChar(player.Character)
end

-- Point under the mouse (or screen centre on touch/gamepad), ignoring characters and effects.
-- With a highlighted target (Controllers/Targeting) shots go to its centre.
local function aimPoint(): Vector3?
	local target = Targeting.current
	if target and target.Parent then
		return Targeting.centre(target)
	end
	local cam = workspace.CurrentCamera
	local pos = Targeting.cursor()
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local wisps = workspace:FindFirstChild("SpiritWisps")
	if wisps then
		table.insert(ignore, wisps)
	end
	params.FilterDescendantsInstances = ignore
	-- only solid things count (leaves, bushes and effects don't), and the ray starts level with the player:
	-- with the shift-lock shoulder camera, anything between the camera and the player gave an aim point
	-- behind the player (dan 2026-12-20)
	params.RespectCanCollide = true
	local origin = ray.Origin
	local root = rootOf(player.Character)
	if root then
		origin += ray.Direction * math.max(0, (root.Position - ray.Origin):Dot(ray.Direction))
	end
	local hit = workspace:Raycast(origin, ray.Direction * 400, params)
	return if hit then hit.Position else origin + ray.Direction * 120
end

-- Unit direction from the chest to the point under the cursor (3D: the server flattens it for melee).
local function aimDir(): Vector3?
	local root = rootOf(player.Character)
	if not root then
		return nil
	end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local point = aimPoint()
	local dir = if point then point - origin else Vector3.zero
	if Vector3.new(dir.X, 0, dir.Z).Magnitude < 1 then
		local look = workspace.CurrentCamera.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	return dir.Unit
end

local function alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

-- Basic-attack spacing as the server counts it (weapon cooldown / Agility speed).
local function basicCooldown(ab: AbilityDef): number
	local p = State.current and State.current.player
	local speed = 1
	if p and type(p.stats) == "table" then
		local ok, d = pcall(Stats.derive, p.stats, CombatConfig.PlayerBaseHP)
		if ok then
			speed = d.speedMult
		end
	end
	return Stats.basicInterval(ab.cooldown, speed)
end

-- Where a shot that meets no creature ends: the first solid thing in its way.
local function freeFlight(origin: Vector3, dir: Vector3, range: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(origin, dir * range, params)
	return if hit then hit.Distance else range
end

-- Our own basic attacks are drawn here at once (no wait for the server); the server's copy of the same
-- effect is skipped for our character. Hits, damage numbers and hit sounds still come from the server.
local lastBasicAt = -math.huge
local predictedCombo = 0

local function predictBasic(w: WeaponDef, dir: Vector3, hold: number?)
	local char = player.Character
	local root = rootOf(char)
	if not char or not root then
		return
	end
	local ab = w.basic
	local kind = ab.kind
	local interval = basicCooldown(ab)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.05 then
		return
	end
	flatDir = flatDir.Unit
	local pitch = math.clamp(dir.Y, -0.866, 0.866)
	local aim3 = (flatDir * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)).Unit
	local origin = root.Position + MUZZLE
	if kind == "Combo" or kind == "Sweep" then
		local mults = w.comboMultipliers or { 1 }
		predictedCombo = if os.clock() - lastBasicAt <= (w.comboWindow or 1)
			then predictedCombo % #mults + 1
			else 1
		local heavy = kind == "Combo" and (hold or 0) >= (ab.duration or CombatConfig.HeavyHold)
		local last = heavy or predictedCombo == #mults
		swingFx(char, predictedCombo, last, heavy)
		WeaponAnim.basic(char, predictedCombo, last, heavy, interval)
		if kind == "Combo" then
			return
		end
	else
		WeaponAnim.basic(char, 1, false, false, interval, math.asin(pitch))
	end
	local reach = 1
	if kind == "Arrow" then
		reach = Damage.drawReach(Damage.drawAmount(hold or 9, ab.minDraw or 0, ab.duration or 1))
	end
	local range = (if kind == "Sweep" then 34 else ab.range) * reach
	local target = Targeting.current
	local function endPoint(): Vector3
		if target and target.Parent and not ab.pierce then
			return origin + aim3 * math.min(range, (Targeting.centre(target) - origin).Magnitude)
		end
		return origin + aim3 * freeFlight(origin, aim3, range)
	end
	local speed = Damage.projectileSpeed(ab.speed or 90, reach)
	if kind == "Mark" then
		Fx.streak(origin, endPoint(), w.fxColor, 0.5, 0.3)
		Fx.sound("shoot_spirit", origin)
	elseif kind == "Repeater" then
		task.spawn(function()
			for i = 1, ab.count or 3 do
				local r = rootOf(player.Character)
				if not r or not alive() then
					return
				end
				origin = r.Position + MUZZLE
				local to = endPoint()
				shotFx(char, w, origin, to, (to - origin).Magnitude / speed)
				task.wait(ab.interval or 0.1)
			end
		end)
	else
		local to = endPoint()
		shotFx(char, w, origin, to, (to - origin).Magnitude / speed, nil, kind == "Sweep")
	end
end

local function use(slot: string, extra: any): boolean
	local dir = aimDir()
	local char = player.Character
	if not dir or not char or not alive() or char:GetAttribute("Stunned") then
		return false
	end
	-- face the attack (we own our character, so turning here is instant)
	local root = rootOf(char)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if root and flatDir.Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flatDir)
	end
	Net.fire("UseAbility", slot, dir, extra)
	local w = equippedWeapon()
	if slot == "basic" then
		predictBasic(w, dir, if type(extra) == "number" then extra else nil)
		lastBasicAt = os.clock()
	else
		local ab = w.signature
		local seconds = if ab.count and ab.interval then ab.count * ab.interval else nil
		WeaponAnim.signature(char, ab.kind, seconds, math.asin(math.clamp(dir.Y, -0.866, 0.866)))
	end
	return true
end

-- Press kinds (wand, staff, crossbow, skull): a click always gives one shot as soon as the cooldown allows,
-- and holding keeps firing. Clicks during the cooldown are queued, not dropped.
local basicQueued = false
local basicLoop = false
local function queueBasic()
	basicQueued = true
	if basicLoop then
		return
	end
	basicLoop = true
	task.spawn(function()
		while alive() and not CombatClient.blocked.Attack do
			local w = equippedWeapon()
			if HOLD_KINDS[w.basic.kind] or not (basicQueued or pressedAt.Attack ~= nil) then
				break
			end
			if os.clock() >= lastBasicAt + basicCooldown(w.basic) then
				basicQueued = false
				use("basic", nil)
			end
			RunService.Heartbeat:Wait()
		end
		basicQueued = false
		basicLoop = false
	end)
end

-- Hold kinds (melee, bows) fire on release; a release during the cooldown fires the moment it ends.
local releaseQueued = false
local function releaseBasic(hold: number)
	local w = equippedWeapon()
	local wait = lastBasicAt + basicCooldown(w.basic) - os.clock()
	if wait <= 0 then
		use("basic", hold)
	elseif wait < 0.6 and not releaseQueued then
		releaseQueued = true
		task.delay(wait, function()
			releaseQueued = false
			if equippedWeapon().id == w.id and not CombatClient.blocked.Attack then
				use("basic", hold)
			end
		end)
	end
end

-- Follows a held attack: the draw of a bow, or a melee blow being charged. Drives the crosshair meter and the
-- pose (no sound at full draw: dan found the chime too much).
local CHARGE_SHOWS_AFTER = 0.18 -- a normal click never flashes the meter
local function followHold(w: WeaponDef, startedAt: number)
	local bow = w.basic.kind == "Arrow"
	local full = w.basic.duration or (if bow then 1 else CombatConfig.HeavyHold)
	local two = w.weaponType ~= "sword" and w.weaponType ~= "dagger"
	local pose = if bow then "bow" elseif two then "charge_two" else "charge_one"
	task.spawn(function()
		local char = player.Character
		while pressedAt.Attack == startedAt and alive() and player.Character == char do
			local held = os.clock() - startedAt
			if bow or held > CHARGE_SHOWS_AFTER then
				local amount = math.clamp(held / full, 0, 1)
				CombatClient.charge = amount
				WeaponAnim.hold(char, pose, amount)
			end
			RunService.RenderStepped:Wait()
		end
		if pressedAt.Attack == nil or pressedAt.Attack == startedAt then
			CombatClient.charge = nil
			WeaponAnim.hold(char, nil)
		end
	end)
end

local function onPressed(verb: string)
	if CombatClient.blocked[verb] then
		return
	end
	local w = equippedWeapon()
	local now = os.clock()
	if verb == "Attack" then
		pressedAt.Attack = now
		if not HOLD_KINDS[w.basic.kind] then
			queueBasic()
		else
			if w.basic.kind == "Arrow" then
				Fx.sound("bow_draw", nil, nil, nil, if w.weaponType == "greatbow" then 0.75 else 1)
			end
			followHold(w, now)
		end
	elseif verb == "Signature" then
		if now < (cooldownUntil.signature or 0) then
			Fx.sound("denied")
			return
		end
		use("signature", if w.signature.ground then aimPoint() else nil)
	end
end

local function onReleased(verb: string)
	if verb ~= "Attack" then
		return
	end
	CombatClient.charge = nil
	WeaponAnim.hold(player.Character, nil)
	local startedAt = pressedAt.Attack
	pressedAt.Attack = nil
	local w = equippedWeapon()
	if CombatClient.blocked.Attack or not startedAt or not HOLD_KINDS[w.basic.kind] then
		return
	end
	local hold = math.min(os.clock() - startedAt, 9)
	-- the bow fires on the draw: a tap shorter than minDraw doesn't loose an arrow
	if w.basic.kind == "Arrow" and hold < (w.basic.minDraw or 0) then
		return
	end
	releaseBasic(hold)
end

-- Signature effects ----------------------------------------------------------------------------------------

local function shakeNear(pos: Vector3, degrees: number, seconds: number)
	local root = rootOf(player.Character)
	if root and (root.Position - pos).Magnitude < 45 then
		Fx.shake(degrees, seconds)
	end
end

-- Roots bursting out of the ground, then sinking back.
local function spikes(pos: Vector3, color: Color3, count: number, height: number, radius: number)
	if Fx.reduced() then
		count = math.ceil(count / 2)
	end
	for i = 1, count do
		local a = i / count * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local r = rng:NextNumber(0.1, 0.75) * radius
		local spot = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local h = height * rng:NextNumber(0.7, 1.2)
		local lean = CFrame.Angles(math.sin(a) * 0.35, a, -math.cos(a) * 0.35)
		local up = CFrame.new(spot) * lean * CFrame.new(0, h * 0.3, 0)
		local p = Fx.part({
			color = BARK:Lerp(color, rng:NextNumber(0.15, 0.55)),
			size = Vector3.new(0.7, h, 0.7),
			cf = up * CFrame.new(0, -h, 0),
			life = 0.95,
		})
		local name = p.Name
		Fx.tween(p, 0.1, { CFrame = up })
		task.delay(0.45, function()
			if Fx.owns(p, name) then
				Fx.tween(p, 0.45, { CFrame = up * CFrame.new(0, -h, 0) })
			end
		end)
	end
end

-- Lights circling a character (blades, phantom moons, a rallied summoner).
local function orbitFx(
	char: Model,
	count: number,
	radius: number,
	height: number,
	seconds: number,
	look: string,
	color: Color3,
	turnsPerSecond: number
)
	local l = SHOTS[look] or SHOTS.wand
	for i = 1, count do
		local root = rootOf(char)
		if not root then
			return
		end
		local s = Fx.streamer(
			color,
			Vector3.new(0, l.trail, 0),
			Vector3.new(0, -l.trail, 0),
			0.22,
			root.CFrame,
			l.size,
			l.shape
		)
		if not s then
			return
		end
		s.trail.FaceCamera = true
		local phase = i / count * math.pi * 2
		local start = os.clock()
		Fx.run(seconds, function()
			local r = rootOf(char)
			if not r then
				return false
			end
			local t = os.clock() - start
			local a = phase + t * turnsPerSecond * math.pi * 2
			local out = radius * math.min(1, t * 4)
			local offset =
				Vector3.new(math.cos(a) * out, height + math.sin(a * 2 + t) * 0.35, math.sin(a) * out)
			s.part.CFrame = CFrame.new(r.Position + offset) * CFrame.Angles(0, -a, 0)
			return true
		end, function()
			Fx.endStreamer(s)
		end)
	end
end

type ZoneLook = { color: Color3?, rate: number, speed: number, rise: number, size: number, inward: boolean? }
local ZONES: { [string]: ZoneLook } = {
	spore = { rate = 26, speed = 1.5, rise = 0.6, size = 1.6 },
	dew = { rate = 22, speed = 2, rise = 3, size = 0.45 },
	well = { rate = 26, speed = 3, rise = 1.5, size = 0.5, inward = true },
	grove = { color = Color3.fromRGB(165, 230, 140), rate = 24, speed = 2, rise = 3, size = 0.5 },
	oak = { rate = 10, speed = 2, rise = 2, size = 0.4 },
}
local zones: { [number]: () -> () } = {} -- by server id: ends a zone early

-- Ground that keeps doing something for a while.
local function zoneFx(
	pos: Vector3,
	radius: number,
	seconds: number,
	look: string,
	weaponColor: Color3,
	id: number?
)
	local def = ZONES[look]
	local at = Vector3.new(pos.X, groundY(pos) + 0.14, pos.Z)
	if not def then
		disc(at, radius, weaponColor, 0.7, seconds)
		return
	end
	local color = def.color or weaponColor
	local ground = disc(at, 0.5, color, 0.68, seconds + 0.3)
	local groundName = ground.Name
	Fx.tween(ground, 0.3, { Size = Vector3.new(0.1, radius * 2, radius * 2) })
	local over = false
	local area = Instance.new("Part")
	area.Anchored = true
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	area.CastShadow = false
	area.Transparency = 1
	area.Size = Vector3.new(radius * 1.5, if look == "spore" then 4 else 1, radius * 1.5)
	area.Position = at + Vector3.new(0, area.Size.Y / 2, 0)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	if look == "spore" then
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	e.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color)
	e.LightEmission = if look == "spore" then 0.1 else 0.5
	e.LightInfluence = if look == "spore" then 0.5 else 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, def.size * 0.4),
		NumberSequenceKeypoint.new(0.3, def.size * (if look == "spore" then 2 else 1)),
		NumberSequenceKeypoint.new(1, if look == "spore" then def.size * 2.6 else 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, if look == "spore" then 0.72 else 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rate = def.rate * (if Fx.reduced() then 0.35 else 1)
	e.Lifetime = NumberRange.new(0.9, 1.6)
	e.Speed = NumberRange.new(def.speed * 0.5, def.speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, def.rise, 0)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = area
	area.Parent = workspace
	if def.inward then
		-- ribbons that spiral into the well
		for i = 1, 4 do
			local phase = i / 4 * math.pi * 2
			flyer("wand", color, seconds, function(a)
				local ang = phase + a * 9
				local r = radius * (1 - (a * 2.2 % 1)) * 0.95
				return at + Vector3.new(math.cos(ang) * r, 0.6 + (1 - r / radius) * 1.4, math.sin(ang) * r)
			end)
		end
	elseif look == "oak" then
		-- the sapling: a trunk and three blocks of leaves that shoot up
		local trunk = Fx.part({
			color = BARK,
			size = Vector3.new(1, 0.5, 1),
			cf = CFrame.new(at),
			life = seconds + 0.2,
		})
		Fx.tween(
			trunk,
			0.25,
			{ Size = Vector3.new(1, 8, 1), CFrame = CFrame.new(at + Vector3.new(0, 4, 0)) },
			Enum.EasingStyle.Back
		)
		for i = 1, 3 do
			local a = i / 3 * math.pi * 2
			local leaf = Fx.part({
				color = Color3.fromRGB(110, 150, 84):Lerp(color, 0.35),
				size = Vector3.new(0.5, 0.5, 0.5),
				cf = CFrame.new(at + Vector3.new(0, 1, 0)),
				life = seconds + 0.2,
			})
			Fx.tween(leaf, 0.32, {
				Size = Vector3.new(3.6, 2.6, 3.6),
				CFrame = CFrame.new(at + Vector3.new(math.cos(a) * 1.5, 7.4 + i * 0.7, math.sin(a) * 1.5))
					* CFrame.Angles(0.2 * i, a, 0.15),
			}, Enum.EasingStyle.Back)
		end
		spikes(at, color, 9, 4.5, radius)
	end
	local function finish()
		if over then
			return
		end
		over = true
		if id then
			zones[id] = nil
		end
		e.Enabled = false
		if Fx.owns(ground, groundName) then
			Fx.tween(ground, 0.25, { Transparency = 1 })
		end
		Debris:AddItem(area, 1.7)
	end
	if id then
		zones[id] = finish
	end
	task.delay(seconds, finish)
end

local function burstFx(pos: Vector3, radius: number, color: Color3, volume: number, pitch: number?)
	local at = Vector3.new(pos.X, groundY(pos), pos.Z)
	Fx.groundRing(at, radius * 1.15, color, 0.45)
	Fx.groundRing(at + Vector3.new(0, 0.1, 0), radius * 0.7, color:Lerp(WHITE, 0.4), 0.3)
	Fx.sparks(pos + Vector3.new(0, 1, 0), color, 30, 30)
	Fx.motes(pos, color, 14)
	Fx.sound("arcane", pos, volume, nil, pitch)
end

-- A great branch that topples along the lane.
local function boughFx(from: Vector3, to: Vector3, width: number, delay: number, color: Color3)
	local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = dir.Magnitude
	if length < 1 then
		return
	end
	dir = dir.Unit
	laneMarker(from, dir, length, width, delay, color, color:Lerp(WHITE, 0.4))
	local fall = math.min(0.42, delay * 0.6)
	task.delay(math.max(0, delay - fall), function()
		local hinge = CFrame.lookAt(from, from + dir)
		local lie = math.asin(math.clamp((to.Y - from.Y) / length, -0.6, 0.6))
		local life = fall + 1.5
		type Limb = { part: Part, name: string, at: CFrame }
		local limbs: { Limb } = {}
		local function limb(c: Color3, size: Vector3, at: CFrame)
			local p = Fx.part({ color = c, size = size, cf = hinge, transparency = 1, life = life })
			table.insert(limbs, { part = p, name = p.Name, at = at })
		end
		limb(BARK, Vector3.new(width * 0.22, width * 0.22, length), CFrame.new(0, 1, -length / 2))
		for i = 1, 6 do
			local side = if i % 2 == 0 then 1 else -1
			local along = -length * (0.28 + i * 0.115)
			limb(
				Color3.fromRGB(98, 142, 90):Lerp(color, 0.3 + 0.05 * i),
				Vector3.new(width * 0.5, width * 0.34, width * 0.55),
				CFrame.new(side * width * 0.2, 1.5, along) * CFrame.Angles(0.2 * i, 0.5 * i, 0.1 * side)
			)
		end
		Fx.run(fall, function(a)
			local angle = (math.pi / 2) * (1 - a ^ 2.4) + lie * a
			local cf = hinge * CFrame.Angles(angle, 0, 0)
			for _, l in limbs do
				if Fx.owns(l.part, l.name) then
					l.part.CFrame = cf * l.at
					l.part.Transparency = 0
				end
			end
			return true
		end, function()
			for i = 1, 4 do
				local p = from:Lerp(to, i / 4)
				Fx.groundRing(p, width * 0.75, color, 0.5)
				Fx.sparks(p + Vector3.new(0, 1.5, 0), color, 12, 26)
			end
			Fx.sound("arcane", from:Lerp(to, 0.5), 1.3, nil, 0.6)
			shakeNear(from:Lerp(to, 0.5), FxConfig.ShakeHeavy * 2.4, 0.4)
			task.delay(0.9, function()
				for _, l in limbs do
					if Fx.owns(l.part, l.name) then
						Fx.tween(l.part, 0.55, { Transparency = 1 })
					end
				end
			end)
		end)
	end)
end

-- The channelled beam: one Beam per caster, moved every frame with the character.
local rays: { [Instance]: { untilT: number } } = {}
local function rayFx(char: Model, range: number, width: number, pitch: number, seconds: number, color: Color3)
	local mine = char == player.Character
	local entry = { untilT = os.clock() + seconds }
	rays[char] = entry
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = workspace.Terrain
	a1.Parent = workspace.Terrain
	local function ribbon(c: Color3, w: number, transparency: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = true
		b.LightInfluence = 0
		b.LightEmission = 0.35
		b.Segments = 1
		b.Color = ColorSequence.new(c)
		b.Transparency = NumberSequence.new(transparency, transparency + 0.25)
		b.Width0 = w * 0.5
		b.Width1 = w
		b.Parent = a0
		return b
	end
	local outer = ribbon(color, width * 1.1, 0.45)
	local core = ribbon(color:Lerp(Color3.fromRGB(255, 235, 190), 0.6), width * 0.4, 0.2)
	local nextSpark = 0
	Fx.run(seconds, function(alpha)
		local root = rootOf(char)
		if not root or rays[char] ~= entry then
			return false
		end
		if mine then
			-- keep facing the crosshair, so the beam can be steered
			local dir = aimDir()
			local flatDir = if dir then Vector3.new(dir.X, 0, dir.Z) else Vector3.zero
			if flatDir.Magnitude > 0.1 then
				local want = CFrame.lookAt(root.Position, root.Position + flatDir)
				root.CFrame = root.CFrame:Lerp(want, 0.25)
			end
		end
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		flatLook = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.zAxis
		local dir = (flatLook * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)).Unit
		local from = root.Position + MUZZLE + flatLook * 2.5
		local tip = from + dir * freeFlight(from, dir, range - 2.5)
		a0.WorldPosition = from
		a1.WorldPosition = tip
		local heat = 0.75 + 0.5 * alpha + math.sin(os.clock() * 40) * 0.08
		outer.Width1 = width * 1.1 * heat
		core.Width1 = width * 0.4 * heat
		local now = os.clock()
		if now >= nextSpark then
			nextSpark = now + 0.12
			Fx.sparks(tip, color, 6, 18)
		end
		return true
	end, function()
		if rays[char] == entry then
			rays[char] = nil
		end
		a0:Destroy()
		a1:Destroy()
	end)
end

-- A small sun drifting along its path.
local function orbFx(from: Vector3, to: Vector3, seconds: number, radius: number, color: Color3)
	local p = Instance.new("Part")
	p.Name = "FirstLight"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = 0.15
	p.Size = Vector3.new(1, 1, 1)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 2
	light.Brightness = 1.4
	light.Parent = p
	p.CFrame = CFrame.new(from)
	p.Parent = workspace
	local nextPulse = 0
	Fx.run(seconds, function(a)
		local pos = from:Lerp(to, a)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(a * 6, a * 9, 0)
		local size = 1 + 3.4 * math.min(1, a * 5) + math.sin(a * 60) * 0.15
		p.Size = Vector3.new(size, size, size)
		local now = os.clock()
		if now >= nextPulse then
			nextPulse = now + 0.3
			Fx.groundRing(Vector3.new(pos.X, groundY(pos), pos.Z), radius, color, 0.5)
			Fx.sparks(pos, color, 8, 24)
		end
		return true
	end, function()
		p:Destroy()
	end)
end

-- Something that hunts its victim along a curve (hornets, thrown blades).
local function seekFx(
	from: Vector3,
	victim: Instance?,
	to: Vector3?,
	seconds: number,
	look: string,
	color: Color3
)
	local goal = to or (from + Vector3.new(0, 4, 0))
	local side = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(2, 9), rng:NextNumber(-9, 9))
	if look == "blade" then
		side *= 0.3
	end
	flyer(look, color, seconds, function(a)
		local root = rootOf(victim)
		if root then
			goal = root.Position
		end
		local mid = from:Lerp(goal, 0.5) + side
		local p = from:Lerp(mid, a):Lerp(mid:Lerp(goal, a), a)
		if look == "hornet" then
			p += Vector3.new(math.sin(a * 31), math.cos(a * 27), math.sin(a * 23)) * 0.5 * (1 - a)
		end
		return p
	end)
end

local markHighlight: Highlight? = nil
local function showMark(model: Instance)
	if markHighlight then
		markHighlight:Destroy()
	end
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = equippedWeapon().fxColor
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = model
	markHighlight = h
	local root = rootOf(model)
	if root then
		Fx.motes(root.Position + Vector3.new(0, 2, 0), h.OutlineColor, 10)
	end
end

local function clearMark(model: Instance)
	if markHighlight and markHighlight.Parent == model then
		markHighlight:Destroy()
		markHighlight = nil
	end
end

-- Red edge flash when the local player is hurt.
local hurtGui: ScreenGui? = nil
local function hurtFlash(strength: number)
	if not hurtGui or not hurtGui.Parent then
		local g = Instance.new("ScreenGui")
		g.Name = "HurtFlash"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = -1
		g.Parent = player:WaitForChild("PlayerGui")
		for i = 0, 3 do
			local f = Instance.new("Frame")
			f.Name = "Edge"
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(200, 20, 30)
			f.BackgroundTransparency = 1
			local horiz = i < 2
			f.Size = if horiz then UDim2.fromScale(1, 0.22) else UDim2.fromScale(0.16, 1)
			f.Position = if i == 0
				then UDim2.fromScale(0, 0)
				elseif i == 1 then UDim2.fromScale(0, 0.78)
				elseif i == 2 then UDim2.fromScale(0, 0)
				else UDim2.fromScale(0.84, 0)
			local grad = Instance.new("UIGradient")
			grad.Rotation = if i == 0 then 90 elseif i == 1 then -90 elseif i == 2 then 0 else 180
			grad.Transparency = NumberSequence.new(0, 1)
			grad.Parent = f
			f.Parent = g
		end
		hurtGui = g
	end
	for _, f in (hurtGui :: ScreenGui):GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundTransparency = 1 - math.clamp(strength, 0.25, 0.7)
			TweenService:Create(f, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		end
	end
end

-- Little XP orbs that pop out of a fallen creature and fly into the player.
local function xpOrbs(pos: Vector3, count: number)
	for i = 1, if Fx.reduced() then math.ceil(count / 2) else count do
		local start = pos + Vector3.new(0, 1.5, 0)
		local pop = start
			+ Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(2.5, 4.5), rng:NextNumber(-3, 3))
		local life = 0.75 + i * 0.05
		flyer("hornet", Color3.fromRGB(255, 215, 110), life, function(a)
			-- first third: burst out; then home in on the player
			if a < 0.35 then
				return start:Lerp(pop, math.sin(a / 0.35 * math.pi / 2))
			end
			local r = rootOf(player.Character)
			return pop:Lerp(if r then r.Position else pop, ((a - 0.35) / 0.65) ^ 2)
		end, function()
			if i == 1 then
				Fx.sound("xp")
			end
		end)
	end
end

-- Server events --------------------------------------------------------------------------------------------

-- Moves our own character (it is client-owned, so the server asks us to).
local function pushSelf(ev: any)
	local root = rootOf(player.Character)
	if not root then
		return
	end
	if ev.t == "push" and typeof(ev.vel) == "Vector3" then
		root.AssemblyLinearVelocity = ev.vel
	elseif ev.t == "dash" and typeof(ev.dir) == "Vector3" then
		local att = Instance.new("Attachment")
		att.Parent = root
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.PlaneVelocity = Vector2.new(ev.dir.X, ev.dir.Z) * (tonumber(ev.speed) or 70)
		lv.MaxForce = 1e6
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.Parent = root
		local seconds = math.clamp(tonumber(ev.duration) or 0.2, 0, 1)
		Debris:AddItem(lv, seconds)
		Debris:AddItem(att, seconds)
	end
end

local lastHitSound = 0
local function onHit(target: Instance, ev: any, from: Vector3?)
	local onMe = target == player.Character
	local amount = tonumber(ev.amount) or 0
	if amount <= 0 then
		floatText(target, "Blocked", Color3.fromRGB(200, 220, 255), 0.6)
		return
	end
	if onMe then
		flash(target, Color3.fromRGB(255, 60, 60), 0.12)
		local hum = target:FindFirstChildOfClass("Humanoid")
		local frac = amount / math.max(1, if hum then hum.MaxHealth else 100)
		Fx.damageNumber(target, amount, "hurt")
		Fx.shake(FxConfig.ShakeHurt * math.clamp(frac * 6, 0.4, 1.5), 0.25)
		Fx.sound("hurt")
		hurtFlash(frac * 4)
		return
	end
	local def = WeaponDefs[ev.w :: any]
	local color: Color3 = if typeof(ev.color) == "Color3" then ev.color elseif def then def.fxColor else WHITE
	local loud = ev.style == "heavy" or ev.style == "sig"
	local mine = ev.by == player.UserId and ev.companion ~= true
	local crit = ev.crit == true
	Fx.creature(target, "hurt")
	if not mine then
		-- companions and other players: a small number, a few sparks, a soft tick for our own team
		Fx.damageNumber(target, amount, "quiet")
	elseif crit then
		Fx.damageNumber(target, amount, "crit")
	else
		Fx.damageNumber(
			target,
			amount,
			if ev.style == "heavy" then "heavy" elseif loud then "sig" else "normal",
			color
		)
	end
	local anchor = rootOf(target)
	local hitPos = if anchor then anchor.Position + Vector3.new(0, 1, 0) else nil
	if hitPos then
		if from and (from - hitPos).Magnitude > 0.1 then
			hitPos += (from - hitPos).Unit * 1.2 -- on the side facing the attacker
		end
		if mine then
			Fx.sparks(hitPos, color, if loud then 22 else 10)
			if crit then
				Fx.sparks(hitPos, FxConfig.DamageColors.crit, 16, 34)
			end
		else
			Fx.sparks(hitPos, color, if loud then 8 else 4)
		end
	end
	local now = os.clock()
	if mine then
		flash(target, WHITE, 0.12)
		-- one hit sound for every weapon (dan 2026-12-20); heavy and ability hits play it deeper. An area
		-- that strikes six creatures at once still sounds like one hit.
		if now - lastHitSound > 0.045 then
			lastHitSound = now
			Fx.sound(
				if loud or crit then "hit_heavy" else "hit",
				hitPos,
				if crit then 1.15 else 1,
				nil,
				if crit then 1.12 else 1
			)
		end
		local stop = if loud or crit then FxConfig.HitStopHeavy else FxConfig.HitStop
		Fx.hitStop(target, stop)
		WeaponAnim.freeze(player.Character, stop)
		if loud or crit then
			Fx.shake(FxConfig.ShakeHeavy, 0.18)
		end
	elseif ev.companion == true and ev.by == player.UserId and now - lastHitSound > 0.12 then
		lastHitSound = now
		Fx.sound("hit", hitPos, 0.35, nil, 1.15)
	end
end

-- Events that draw a player's weapon. `char` may have streamed out: positions still come with the event.
local lastBurstAnim: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
type WeaponEvent = (ev: any, char: Model?, w: WeaponDef, mine: boolean) -> ()

local function number(v: any, default: number): number
	return if type(v) == "number" and v == v then v else default
end

local WEAPON_EVENTS: { [string]: WeaponEvent } = {}

WEAPON_EVENTS.swing = function(ev: any, char: Model?)
	if char then
		local combo, last, heavy = number(ev.combo, 1), ev.last == true, ev.heavy == true
		swingFx(char, combo, last, heavy)
		if not ev.sig then
			WeaponAnim.basic(char, combo, last, heavy, weaponOfChar(char).basic.cooldown)
		end
	end
end

local function onShot(ev: any, char: Model?, w: WeaponDef)
	if typeof(ev.from) ~= "Vector3" or typeof(ev.to) ~= "Vector3" then
		return
	end
	local look = if type(ev.look) == "string" then ev.look else nil
	shotFx(char, w, ev.from, ev.to, number(ev.duration, 0.2), look, ev.mute == true)
	if char and not ev.sig and not ev.mute then
		-- a crossbow burst is three shots but one movement
		local now = os.clock()
		if now - (lastBurstAnim[char] or 0) > 0.3 then
			lastBurstAnim[char] = now
			WeaponAnim.basic(char, 1, false, false, w.basic.cooldown, pitchOf(ev.from, ev.to))
		end
	end
end
WEAPON_EVENTS.bolt = onShot
WEAPON_EVENTS.arrow = onShot

WEAPON_EVENTS.markbolt = function(ev: any, char: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" and typeof(ev.to) == "Vector3" then
		Fx.streak(ev.from, ev.to, w.fxColor, 0.5, 0.3)
		Fx.sound("shoot_spirit", ev.from, if char == player.Character then 1 else 0.6)
		if char and not ev.sig then
			WeaponAnim.basic(char, 1, false, false, w.basic.cooldown, pitchOf(ev.from, ev.to))
		end
	end
end

WEAPON_EVENTS.pierce = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" and typeof(ev.to) == "Vector3" then
		Fx.streak(ev.from, ev.to, w.fxColor, 1.1, 0.45)
		flyer("greatbow", w.fxColor, (ev.to - ev.from).Magnitude / 320, function(a)
			return (ev.from :: Vector3):Lerp(ev.to, a)
		end)
		Fx.sound("shoot_pierce", ev.from)
	end
end

WEAPON_EVENTS.lunge = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" and typeof(ev.to) == "Vector3" then
		Fx.streak(ev.from - Vector3.new(0, 2.2, 0), ev.to - Vector3.new(0, 2.2, 0), w.fxColor, 1.8, 0.45)
		Fx.sound("rising_slash", ev.from)
	end
end

WEAPON_EVENTS.spin = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if not char or not root then
		return
	end
	local seconds, radius = number(ev.duration, 1), number(ev.radius, 9)
	Fx.groundRing(root.Position - FEET, radius, w.fxColor, seconds * 0.6)
	local turns = seconds * 2.4
	for i = 0, 1 do
		local s = Fx.streamer(
			w.fxColor,
			Vector3.new(0, 0, -radius * 0.45),
			Vector3.new(0, 0, -radius),
			0.2,
			root.CFrame
		)
		Fx.run(seconds, function(a)
			local r = rootOf(char)
			if not r then
				return false
			end
			if s then
				local yaw = -a * turns * math.pi * 2 + i * math.pi
				s.part.CFrame = CFrame.new(r.Position + Vector3.new(0, 0.4 - i * 0.8, 0))
					* CFrame.Angles(0, yaw, 0)
			end
			return true
		end, function()
			if s then
				Fx.endStreamer(s)
			end
		end)
	end
	task.spawn(function()
		for i = 1, math.floor(turns + 0.5) do
			local r = rootOf(char)
			if r then
				Fx.sound("swing", r.Position, 0.9, nil, 0.75 + i * 0.05)
			end
			task.wait(seconds / turns)
		end
	end)
end

WEAPON_EVENTS.blink = function(ev: any, char: Model?, w: WeaponDef, mine: boolean)
	local from, to, look = ev.from, ev.to, ev.look
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local root = rootOf(char)
	if mine and root and alive() then
		local face = if typeof(look) == "Vector3" then Vector3.new(look.X, to.Y, look.Z) else to + (to - from)
		root.CFrame = if (face - to).Magnitude > 0.2 then CFrame.lookAt(to, face) else CFrame.new(to)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	Fx.streak(from, to, w.fxColor, 2.2, 0.35)
	Fx.motes(from, w.fxColor, 12)
	Fx.sparks(to, w.fxColor, 14, 20)
	Fx.sound("dash", to, 0.9, nil, 1.15)
	Fx.sound("rising_slash", to, 0.6, nil, 1.3)
end

WEAPON_EVENTS.quake = function(ev: any, _: Model?, w: WeaponDef)
	if type(ev.points) ~= "table" then
		return
	end
	local interval, radius = number(ev.interval, 0.1), number(ev.radius, 6)
	for i, p in ev.points do
		if typeof(p) == "Vector3" then
			task.delay((i - 1) * interval, function()
				spikes(p, w.fxColor, 5, 3 + i * 0.6, radius * 0.8)
				Fx.groundRing(p, radius, w.fxColor, 0.4)
				if i % 2 == 1 then
					Fx.sound("pinned", p, 1, nil, 0.8 + i * 0.03)
				end
				shakeNear(p, FxConfig.ShakeHeavy * 0.8, 0.15)
			end)
		end
	end
end

WEAPON_EVENTS.toll = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if not char or not root then
		return
	end
	local radius, last = number(ev.radius, 12), ev.last == true
	local feet = root.Position - FEET
	Fx.groundRing(feet, radius, w.fxColor, 0.6)
	Fx.groundRing(feet + Vector3.new(0, 0.1, 0), radius * 0.6, w.fxColor:Lerp(WHITE, 0.4), 0.4)
	Fx.motes(root.Position, w.fxColor, if last then 26 else 12)
	Fx.sound("arcane", root.Position, if last then 1.2 else 0.85, nil, if last then 0.55 else 0.7)
	shakeNear(root.Position, FxConfig.ShakeHeavy * (if last then 1.6 else 0.9), 0.22)
	WeaponAnim.signature(char, "Toll", 0.55)
end

WEAPON_EVENTS.orbit = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if char and root then
		orbitFx(char, number(ev.count, 5), 5.5, 0.6, number(ev.duration, 8), "blade", w.fxColor, 0.8)
		Fx.sound("spirit", root.Position, 0.8, nil, 1.2)
		Fx.groundRing(root.Position - FEET, 9, w.fxColor, 0.6)
	end
end

WEAPON_EVENTS.slice = function(ev: any, char: Model?, w: WeaponDef)
	local a = rootOf(char)
	local b = rootOf(if typeof(ev.victim) == "Instance" then ev.victim else nil)
	if a and b then
		local to = b.Position - a.Position
		if to.Magnitude > 1 then
			local start = a.Position + to.Unit * math.min(5.5, to.Magnitude * 0.6)
			Fx.streak(start, b.Position, w.fxColor, 0.8, 0.18)
		end
	end
end

WEAPON_EVENTS.seek = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" then
		local victim = if typeof(ev.victim) == "Instance" then ev.victim else nil
		local to = if typeof(ev.to) == "Vector3" then ev.to else nil
		local look = if ev.look == "blade" then "blade" else "hornet"
		seekFx(ev.from, victim, to, number(ev.duration, 0.5), look, w.fxColor)
		if not ev.mute then
			Fx.sound(
				if look == "blade" then "swing" else "shoot_arrow",
				ev.from,
				if look == "blade" then 0.5 else 0.8,
				nil,
				1.35
			)
		end
	end
end

WEAPON_EVENTS.bough = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" and typeof(ev.to) == "Vector3" then
		boughFx(ev.from, ev.to, number(ev.width, 14), number(ev.duration, 0.9), w.fxColor)
		Fx.sound("cast_burst", ev.from, 1, nil, 0.7)
	end
end

WEAPON_EVENTS.burst = function(ev: any, char: Model?, w: WeaponDef)
	if typeof(ev.pos) ~= "Vector3" then
		return
	end
	-- the player's own area attack wears the weapon colour (gold stays reserved for enemy telegraphs)
	local radius, delay = number(ev.radius, 8), number(ev.duration, 0.9)
	ringMarker(ev.pos, radius, delay, w.fxColor, w.fxColor:Lerp(WHITE, 0.4))
	local caster = rootOf(char)
	Fx.sound("cast_burst", if caster then caster.Position else ev.pos)
	task.delay(delay, function()
		burstFx(ev.pos, radius, w.fxColor, 1.2)
	end)
end

WEAPON_EVENTS.zone = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.pos) == "Vector3" then
		local id = if type(ev.id) == "number" then ev.id else nil
		zoneFx(ev.pos, number(ev.radius, 10), number(ev.duration, 5), tostring(ev.look), w.fxColor, id)
		Fx.sound(
			if ev.look == "oak" then "pinned" else "cast_burst",
			ev.pos,
			0.85,
			nil,
			if ev.look == "well" then 0.75 elseif ev.look == "dew" or ev.look == "grove" then 1.2 else 1
		)
	end
end

WEAPON_EVENTS.zoneburst = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.pos) == "Vector3" then
		local finish = if type(ev.id) == "number" then zones[ev.id] else nil
		if finish then
			finish()
		end
		local sun = ev.look == "sun"
		burstFx(ev.pos, number(ev.radius, 10), w.fxColor, 1.2, if sun then 0.8 else 1)
		if sun then
			Fx.motes(ev.pos, w.fxColor, 40)
		end
		shakeNear(ev.pos, FxConfig.ShakeHeavy * 1.3, 0.25)
	end
end

WEAPON_EVENTS.lash = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.pos) == "Vector3" then
		spikes(ev.pos, w.fxColor, 7, 4, number(ev.radius, 10))
		Fx.groundRing(ev.pos, number(ev.radius, 10), w.fxColor, 0.4)
		Fx.sound("pinned", ev.pos, 0.7, nil, 1.1)
	end
end

WEAPON_EVENTS.ray = function(ev: any, char: Model?, w: WeaponDef, mine: boolean)
	if char then
		local seconds, pitch = number(ev.duration, 2), math.clamp(number(ev.pitch, 0), -0.866, 0.866)
		rayFx(char, number(ev.range, 40), number(ev.width, 3), pitch, seconds, w.fxColor)
		local root = rootOf(char)
		Fx.sound("cast_burst", if root then root.Position else nil, 1, nil, 0.85)
		if not mine then
			WeaponAnim.signature(char, "Beam", seconds, math.asin(pitch))
		end
	end
end

WEAPON_EVENTS.rayend = function(_: any, char: Model?)
	if char then
		rays[char] = nil
	end
end

local lastStarSound = 0
WEAPON_EVENTS.star = function(ev: any, _: Model?, w: WeaponDef)
	local pos = ev.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	local radius, seconds = number(ev.radius, 6), number(ev.duration, 0.5)
	disc(pos + Vector3.new(0, 0.14, 0), radius, w.fxColor, 0.75, seconds)
	local from = pos + Vector3.new(rng:NextNumber(-14, 14), 48, rng:NextNumber(-14, 14))
	flyer("star", w.fxColor, seconds, function(a)
		return from:Lerp(pos, a * a)
	end, function()
		Fx.groundRing(pos, radius, w.fxColor, 0.35)
		Fx.sparks(pos + Vector3.new(0, 1, 0), w.fxColor, 14, 26)
		local now = os.clock()
		if now - lastStarSound > 0.12 then
			lastStarSound = now
			Fx.sound("arcane", pos, 0.55, nil, 1.35)
		end
	end)
end

WEAPON_EVENTS.orb = function(ev: any, _: Model?, w: WeaponDef)
	if typeof(ev.from) == "Vector3" and typeof(ev.to) == "Vector3" then
		orbFx(ev.from, ev.to, number(ev.duration, 3), number(ev.radius, 10), w.fxColor)
		Fx.sound("cast_burst", ev.from, 1, nil, 0.9)
	end
end

WEAPON_EVENTS.skyshot = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if root then
		local from = root.Position + MUZZLE
		flyer("greatbow", w.fxColor, 0.35, function(a)
			return from + Vector3.new(0, 90 * a, 0)
		end)
		Fx.sound("shoot_pierce", from, 1, nil, 0.8)
	end
	if typeof(ev.pos) == "Vector3" then
		ringMarker(
			ev.pos,
			number(ev.radius, 24),
			number(ev.duration, 1),
			w.fxColor,
			w.fxColor:Lerp(WHITE, 0.4)
		)
	end
end

WEAPON_EVENTS.bolt_down = function(ev: any, _: Model?, w: WeaponDef)
	local pos = ev.pos
	if typeof(pos) == "Vector3" then
		-- a jagged root of light: three short legs
		local top = pos + Vector3.new(rng:NextNumber(-6, 6), 60, rng:NextNumber(-6, 6))
		local prev = top
		for i = 1, 3 do
			local p = top:Lerp(pos, i / 3)
			if i < 3 then
				p += Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
			end
			Fx.streak(prev, p, w.fxColor, 2.4, 0.3)
			prev = p
		end
		spikes(pos, w.fxColor, 3, 3, 3)
		Fx.groundRing(pos, number(ev.radius, 5), w.fxColor, 0.35)
		Fx.sparks(pos + Vector3.new(0, 1, 0), w.fxColor, 14, 28)
		if not ev.mute then
			Fx.sound("arcane", pos, 0.8, nil, 1.15)
		end
		shakeNear(pos, FxConfig.ShakeHeavy, 0.15)
	end
end

WEAPON_EVENTS.aura = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if char and root then
		orbitFx(char, 2, 2.6, 2, number(ev.duration, 6), "note", w.fxColor, 0.45)
		Fx.motes(root.Position, w.fxColor, 20)
		Fx.sound("spirit", root.Position, 0.9, nil, 1.25)
	end
end

WEAPON_EVENTS.rally = function(ev: any, char: Model?, w: WeaponDef)
	local root = rootOf(char)
	if char and root then
		floatText(char, if type(ev.name) == "string" then ev.name else "Rally", w.fxColor, 1.2)
		orbitFx(char, 3, 2.4, 1.5, number(ev.duration, 6), "note", w.fxColor, 0.5)
		Fx.groundRing(root.Position - FEET, 16, w.fxColor, 0.7)
		Fx.groundRing(root.Position - FEET + Vector3.new(0, 0.1, 0), 9, w.fxColor:Lerp(WHITE, 0.4), 0.5)
		Fx.motes(root.Position, w.fxColor, 24)
		Fx.sound("spirit", root.Position, 1.3)
	end
end

-- Which signature movement another player's character makes for an event (our own plays when we press E).
local EVENT_KIND: { [string]: string } = {
	lunge = "Lunge",
	spin = "Spin",
	blink = "Blink",
	quake = "Quake",
	orbit = "Orbit",
	bough = "Bough",
	burst = "Burst",
	pierce = "Pierce",
	orb = "Orb",
	skyshot = "Skystrike",
	aura = "Echo",
	rally = "Rally",
}

-- Signatures made of zones, arrows or homing shots: which of their events is the cast itself.
local function castKind(ev: any, w: WeaponDef): string?
	local kind = w.signature.kind
	if ev.t == "zone" then
		return if kind == "Bloom" or kind == "Cloud" or kind == "Vortex" or kind == "Rain" then kind else nil
	elseif ev.t == "arrow" and ev.sig and not ev.mute then
		return if kind == "Volley" or kind == "Chain" or kind == "Plant" then kind else nil
	elseif ev.t == "seek" and ev.look == "hornet" and not ev.mute then
		return "Swarm"
	end
	return EVENT_KIND[ev.t]
end

-- Our own basic attacks, already drawn by predictBasic.
local PREDICTED: { [string]: boolean } = { bolt = true, arrow = true, markbolt = true, swing = true }

local lastHealSound = 0
local function onEvent(ev: any)
	if type(ev) ~= "table" then
		return
	end
	local t = ev.t
	local target: Instance? = if typeof(ev.target) == "Instance" then ev.target else nil
	local from: Vector3? = if typeof(ev.from) == "Vector3" then ev.from else nil
	local to: Vector3? = if typeof(ev.to) == "Vector3" then ev.to else nil
	local mine = target ~= nil and target == player.Character
	if t == "dash" or t == "push" then
		pushSelf(ev)
		return
	elseif t == "cooldown" then
		local d = number(ev.duration, 0)
		cooldownUntil[ev.slot] = os.clock() + d
		CombatClient.Cooldown[ev.slot] = { untilT = os.clock() + d, duration = d }
		return
	end
	local draw = WEAPON_EVENTS[t]
	if draw then
		if mine and PREDICTED[t] and not ev.sig then
			return
		end
		local char = if target and target:IsA("Model") then target else nil
		local cast = if char and not mine then castKind(ev, weaponOfChar(char)) else nil
		if cast then
			local pitch = if from and to then pitchOf(from, to) else 0
			WeaponAnim.signature(char, cast, if cast == "Spin" then tonumber(ev.duration) else nil, pitch)
		end
		draw(ev, char, weaponOfChar(char), mine)
		return
	elseif t == "wispzap" and from and to then
		Fx.streak(from, to, WeaponDefs.w_skull_starter.fxColor, 0.4, 0.15)
		Fx.sound("wisp_zap", from, 0.7)
		return
	end
	if not target then
		return
	end
	if t == "hit" then
		onHit(target, ev, from)
	elseif t == "heal" then
		if mine then
			Fx.damageNumber(target, number(ev.amount, 0), "heal")
			local now = os.clock()
			if now - lastHealSound > 0.8 then
				lastHealSound = now
				Fx.sound("pickup", nil, 0.5)
			end
		end
		local r = rootOf(target)
		if r then
			Fx.motes(r.Position, FxConfig.HealColor, 8)
		end
	elseif t == "telegraph" then
		onTelegraph(target, ev)
	elseif t == "impact" and typeof(ev.pos) == "Vector3" then
		impactFx(ev.pos, number(ev.radius, 6))
	elseif t == "beam" and from and to then
		beamFx(from, to)
	elseif t == "projectile" and from and to then
		local seconds = number(ev.duration, 0.5)
		projectileFx(from, to, seconds, number(ev.radius, 4))
		task.delay(seconds, function()
			Fx.creature(target, "land", to)
		end)
	elseif t == "status" or t == "interrupt" then
		local info = STATUS_TEXT[if t == "interrupt" then "Interrupt" else tostring(ev.kind)]
		local onPlayer = Players:GetPlayerFromCharacter(target :: any) ~= nil
		-- a zone refreshes its slow every second: only say it once in a while
		if info and (onPlayer or statusTextDue(target, info.text)) then
			flash(target, info.color, 0.25)
			floatText(target, info.text, info.color, math.min(number(ev.duration, 0.8), 1.2))
		end
		if t == "status" then
			if mine then
				Fx.sound(`status_{ev.kind}`)
			elseif ev.kind == "Slow" and not onPlayer and pinnedSoundDue(target) then
				local r = rootOf(target)
				Fx.sound("pinned", if r then r.Position else nil, 0.7)
			end
		end
	elseif t == "mark" then
		showMark(target)
	elseif t == "levelup" then
		local gold = Color3.fromRGB(255, 220, 120)
		floatText(target, `Level {ev.level}!`, gold, 2)
		local r = rootOf(target)
		if r then
			Fx.motes(r.Position, gold, 40)
			Fx.groundRing(r.Position - FEET, 10, gold, 0.8)
		end
		if mine then
			Fx.sound("level_up")
		end
	elseif t == "alert" then
		Fx.alert(target)
		Fx.creature(target, "aggro")
		if ev.player == player.UserId then
			local r = rootOf(target)
			Fx.sound("alert", if r then r.Position else nil)
		end
	elseif t == "reward" then
		local pos = if typeof(ev.pos) == "Vector3" then ev.pos else nil
		local xp = number(ev.xp, 0)
		if pos then
			xpOrbs(pos, math.clamp(math.floor(xp / 4), 3, 8))
			Fx.sound("kill", pos)
		end
		if xp > 0 then
			Fx.feed("xp", "XP", Color3.fromRGB(255, 215, 110), xp)
		end
		CombatClient.Rewarded:Fire(ev)
	elseif t == "death" then
		clearMark(target)
		fadeOut(target)
		Fx.creature(target, "death")
		local r = rootOf(target)
		if r then
			local soul = Color3.fromRGB(190, 150, 255)
			Fx.motes(r.Position, soul, 24)
			Fx.groundRing(r.Position - Vector3.new(0, 2, 0), 6, soul, 0.5)
		end
	end
end

function CombatClient.start()
	Input.Pressed:Connect(onPressed)
	Input.Released:Connect(onReleased)
	local spawns = 0
	local function onCharacter(char: Model)
		spawns += 1
		if spawns > 1 then
			Fx.sound("player_respawn")
		end
		pressedAt.Attack = nil
		CombatClient.charge = nil
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum then
			hum.Died:Once(function()
				Fx.sound("player_death")
			end)
		end
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	Net.listen("CombatEvent", onEvent)
end

return CombatClient
