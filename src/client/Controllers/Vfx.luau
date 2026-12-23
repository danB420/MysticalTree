--!strict
-- What weapons look like in use: crescents, muzzle flashes, impacts, dust and flying lights, built from our own
-- textures (Config/VfxArt). Everything is local and short-lived. Rules (dan): stylized low poly, restrained
-- glow, readable by day and at night, each weapon with its own little shapes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local VfxArt = require(Shared.Config.VfxArt)
local Fx = require(script.Parent.Fx)
local WeaponAnim = require(script.Parent.WeaponAnim)

local Tex = VfxArt.Tex
local WHITE = Color3.new(1, 1, 1)
local DUST = Color3.fromRGB(196, 178, 150)
local rng = Random.new()

type Style = VfxArt.Style

local Vfx = {}

function Vfx.styleOf(weaponId: string): Style
	return VfxArt.Weapons[weaponId] or VfxArt.Default
end

-- One loose texture as a particle burst ------------------------------------------------------------------

-- A flash that stands still and faces the camera.
function Vfx.flash(pos: Vector3, tex: string, color: Color3, size: number, life: number, emission: number?)
	local e = Fx.emitter(pos, life)
	if not e then
		return
	end
	-- a creature right in front of the camera must not white out the screen
	local camera = workspace.CurrentCamera
	if camera then
		size *= math.clamp((camera.CFrame.Position - pos).Magnitude / 12, 0.15, 1)
	end
	e.Texture = tex
	e.Color = ColorSequence.new(color:Lerp(WHITE, 0.6), color)
	e.LightEmission = emission or 0.6
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.45),
		NumberSequenceKeypoint.new(0.3, size),
		NumberSequenceKeypoint.new(1, size * 0.8),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(life)
	e.Speed = NumberRange.new(0)
	e.Rotation = NumberRange.new(0, 360)
	e.ZOffset = 1
	e:Emit(1)
end

-- The weapon's own little shapes, tumbling away. `dir` sends them one way; without it they scatter.
function Vfx.bits(pos: Vector3, style: Style, color: Color3, count: number, speed: number, dir: Vector3?)
	local e = Fx.emitter(pos, 0.9, dir)
	if not e then
		return
	end
	e.Texture = (Tex :: any)[style.bit]
	e.Color = ColorSequence.new(style.accent, color)
	e.LightEmission = 0.25
	e.LightInfluence = 0.15
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62, 0.2),
		NumberSequenceKeypoint.new(0.6, 0.5, 0.15),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(0.4, 0.85)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = if dir then Vector2.new(48, 48) else Vector2.new(180, 180)
	e.Drag = 4
	e.Acceleration = Vector3.new(0, -style.falls, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-260, 260)
	e:Emit(Fx.scaled(count))
end

-- Faceted dust rolling outwards along the ground.
function Vfx.dust(pos: Vector3, count: number, spread: number)
	local e = Fx.emitter(pos + Vector3.new(0, 0.5, 0), 0.9)
	if not e then
		return
	end
	e.Texture = Tex.puff
	e.Color = ColorSequence.new(DUST)
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6, 0.2),
		NumberSequenceKeypoint.new(0.35, 1.7, 0.4),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(spread * 1.2, spread * 2.4)
	e.SpreadAngle = Vector2.new(180, 12)
	e.EmissionDirection = Enum.NormalId.Front
	e.Drag = 5
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-60, 60)
	e:Emit(Fx.scaled(count))
end

-- Slashes ------------------------------------------------------------------------------------------------

export type Slash = {
	color: Color3,
	accent: Color3,
	radius: number, -- outer edge
	width: number, -- how far the crescent reaches inwards
	half: number, -- half the arc, radians
	leftward: boolean, -- swings from right to left
	roll: number, -- tilt of the swing, radians
	time: number, -- seconds until the tip has passed
	bold: boolean, -- finishers and heavy blows: thicker rim, longer afterglow
}

-- Which part of the crescent shows: from `tail` to `head` along the swing, both soft.
local function window(tail: number, head: number, clear: number): NumberSequence
	local soft = 0.16
	local keys = { NumberSequenceKeypoint.new(0, if tail <= 0 then clear else 1) }
	local last = 0
	local function key(at: number, value: number)
		if at > last + 0.004 and at < 0.996 then
			table.insert(keys, NumberSequenceKeypoint.new(at, value))
			last = at
		end
	end
	key(tail, 1)
	key(math.min(tail + soft * 2, head), clear)
	key(head, clear)
	key(head + soft * 0.4, 1)
	table.insert(keys, NumberSequenceKeypoint.new(1, if head >= 1 then clear else 1))
	return NumberSequence.new(keys)
end

-- A crescent that sweeps in front of `at()` (its look direction is the middle of the swing) and burns out from
-- the tail. The texture's rim is the outer edge whichever way the swing goes: a leftward swing is the same
-- plane turned over.
function Vfx.slash(at: () -> CFrame, s: Slash)
	local half = math.min(s.half, math.rad(100))
	local over = if s.leftward then CFrame.Angles(0, 0, math.pi) else CFrame.identity
	local tilt = CFrame.Angles(0, 0, s.roll)
	local after = if s.bold then 1.7 else 1.4
	local total = s.time * (1 + after)
	local function layer(
		tex: string,
		near: Color3,
		far: Color3,
		emission: number,
		clear: number,
		lift: number
	)
		local r = Fx.ribbon(tex, emission)
		if not r then
			return
		end
		r.beam.Color = ColorSequence.new(far, near)
		r.beam.Segments = 26
		Fx.run(total, function(a)
			local t = a * (1 + after)
			local head = 1.08 * (1 - (1 - math.min(1, t)) ^ 2.2)
			local tail = math.clamp((t - 0.45) / (0.55 + after), 0, 1) ^ 0.8
			local grow = 0.94 + 0.09 * a -- it drifts outwards as it fades
			local out = s.radius * grow
			local width = s.width * (1 - 0.45 * a)
			local mid = out - width / 2
			local cf = at() * tilt * over * CFrame.new(0, lift, 0)
			-- Bezier handles that make the ribbon follow the circle
			local handle = 4 / 3 * math.tan(half / 2) * mid
			r.a0.WorldCFrame = cf * CFrame.Angles(0, half, 0) * CFrame.new(0, 0, -mid) * Fx.Flat
			r.a1.WorldCFrame = cf * CFrame.Angles(0, -half, 0) * CFrame.new(0, 0, -mid) * Fx.Flat
			r.beam.CurveSize0 = handle
			r.beam.CurveSize1 = handle
			r.beam.Width0 = width
			r.beam.Width1 = width
			r.beam.Transparency = window(tail, head, clear + (1 - clear) * math.max(0, a - 0.55) / 0.45)
			return true
		end, function()
			Fx.endRibbon(r)
		end)
	end
	layer(Tex.slash, s.color, s.color:Lerp(Color3.new(), 0.2), 0.05, if s.bold then 0.05 else 0.15, 0)
	layer(Tex.slashEdge, s.accent, s.color:Lerp(s.accent, 0.5), 0.55, 0, 0.03)
	if s.bold and not Fx.reduced() then
		layer(Tex.slashEdge, WHITE, s.accent, 0.8, 0.25, -0.03)
	end
end

-- The real blade leaves light behind while it swings.
function Vfx.bladeTrail(char: Model, color: Color3, seconds: number)
	local weapon = char:FindFirstChild("Weapon")
	local tip = weapon and weapon:FindFirstChild("Tip", true)
	if not tip or not tip:IsA("Attachment") or Fx.reduced() then
		return
	end
	local body = tip.Parent :: Instance
	local root = body:FindFirstChild("FxTrailRoot") :: Attachment?
	local trail = body:FindFirstChild("FxTrail") :: Trail?
	if not root or not trail then
		local r = Instance.new("Attachment")
		r.Name = "FxTrailRoot"
		r.Position = tip.Position * 0.45
		r.Parent = body
		local t = Instance.new("Trail")
		t.Name = "FxTrail"
		t.Attachment0 = tip
		t.Attachment1 = r
		t.LightInfluence = 0
		t.LightEmission = 0.4
		t.Lifetime = 0.12
		t.MinLength = 0.05
		t.Transparency = NumberSequence.new(0.55, 1)
		t.Enabled = false
		t.Parent = body
		root, trail = r, t
	end
	local t = trail :: Trail
	t.Color = ColorSequence.new(color)
	t.Enabled = true
	local stamp = os.clock()
	t:SetAttribute("Stamp", stamp)
	task.delay(seconds, function()
		if t:GetAttribute("Stamp") == stamp then
			t.Enabled = false
		end
	end)
end

-- Where the weapon's business end is right now (nil while it isn't there).
function Vfx.tipOf(char: Instance?): Vector3?
	local arrow = WeaponAnim.arrowTip(char)
	if arrow then
		return arrow
	end
	local weapon = char and char:FindFirstChild("Weapon")
	local tip = weapon and weapon:FindFirstChild("Tip", true)
	return if tip and tip:IsA("Attachment") then tip.WorldPosition else nil
end

-- Shots --------------------------------------------------------------------------------------------------

-- A shot or spell leaving the weapon.
function Vfx.muzzle(pos: Vector3, dir: Vector3, style: Style, color: Color3, size: number)
	Vfx.flash(pos, Tex.flare, color:Lerp(style.accent, 0.25), size * 0.8, 0.14, 0.4)
	Fx.sparks(pos, color, math.ceil(size * 1.6), 16, dir)
	if size >= 3 and not Fx.reduced() then
		Vfx.bits(pos, style, color, 3, 10, dir)
	end
end

-- A shot that meets nothing worth a hit: a small fizzle.
function Vfx.fizzle(pos: Vector3, style: Style, color: Color3)
	Vfx.flash(pos, Tex.flare, color, 1.8, 0.14)
	Vfx.bits(pos, style, color, 3, 8)
end

-- Impacts ------------------------------------------------------------------------------------------------

export type Weight = "light" | "normal" | "heavy"

-- Something was struck. `dir` = the way the blow travelled; `cut` draws the line of a blade across it.
function Vfx.impact(pos: Vector3, dir: Vector3, style: Style, color: Color3, weight: Weight, cut: boolean)
	if weight == "light" then
		Vfx.flash(pos, Tex.flare, color, 1.6, 0.12)
		Fx.sparks(pos, color, 3, 18, dir)
		return
	end
	local heavy = weight == "heavy"
	Vfx.flash(
		pos,
		Tex.impact,
		color:Lerp(style.accent, 0.55),
		if heavy then 6.5 else 4,
		if heavy then 0.18 else 0.13
	)
	Fx.sparks(pos, color, if heavy then 16 else 8, if heavy then 46 else 32, dir)
	Vfx.bits(pos, style, color, if heavy then 9 else 4, if heavy then 26 else 18, dir)
	if cut then
		local e = Fx.emitter(pos, 0.16)
		if e then
			e.Texture = Tex.needle
			e.Color = ColorSequence.new(style.accent, color)
			e.LightEmission = 0.45
			e.Size = NumberSequence.new(if heavy then 6.5 else 4.2, if heavy then 5 else 3.2)
			e.Transparency = NumberSequence.new(0, 1)
			e.Lifetime = NumberRange.new(0.16)
			e.Speed = NumberRange.new(0)
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			e.Rotation = NumberRange.new(side * rng:NextNumber(50, 80))
			e.ZOffset = 1.5
			e:Emit(1)
		end
	end
	if heavy then
		Vfx.flash(pos, Tex.ring, color, 7.5, 0.24, 0.35)
	end
end

-- A blow that shakes the ground: split earth, a wave, dust and chips.
function Vfx.slam(at: Vector3, radius: number, style: Style, color: Color3)
	Fx.quad({
		tex = Tex.crack,
		cf = CFrame.new(at + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
		size = radius * 1.1,
		to = radius * 1.7,
		color = Color3.fromRGB(44, 32, 28),
		life = 1.1,
		alpha = 0.85,
		hold = 0.6,
		emission = 0,
		influence = 1,
	})
	Fx.groundRing(at, radius, color, 0.42)
	Vfx.dust(at, 12, radius)
	Vfx.bits(at + Vector3.new(0, 0.6, 0), style, color, 10, 26, Vector3.yAxis)
	Vfx.flash(at + Vector3.new(0, 1, 0), Tex.impact, color:Lerp(style.accent, 0.4), math.min(9, radius), 0.16)
end

-- An area ability goes off.
function Vfx.burst(pos: Vector3, at: Vector3, radius: number, style: Style, color: Color3)
	Fx.groundRing(at, radius * 1.15, color, 0.5)
	Fx.groundRing(at + Vector3.new(0, 0.15, 0), radius * 0.75, style.accent, 0.34)
	Fx.quad({
		tex = Tex.glow,
		cf = CFrame.new(at + Vector3.new(0, 0.12, 0)),
		size = radius * 2,
		to = radius * 2.2,
		color = color,
		life = 0.45,
		alpha = 0.7,
		emission = 0.4,
	})
	local top = pos + Vector3.new(0, 1.5, 0)
	Vfx.flash(top, Tex.impact, color:Lerp(style.accent, 0.5), 10, 0.2)
	Fx.sparks(top, color, 20, 44)
	Vfx.bits(top, style, color, 18, 34)
	Vfx.dust(at, 10, radius * 0.9)
end

-- The vine circle that shows where the player's own spell lands. It turns slowly and closes as time runs out.
function Vfx.castCircle(at: Vector3, radius: number, seconds: number, color: Color3, accent: Color3)
	local cf = CFrame.new(at + Vector3.new(0, 0.14, 0))
	Fx.quad({
		tex = Tex.circle,
		cf = cf,
		size = radius * 1.5,
		to = radius * 2,
		color = color,
		life = seconds + 0.15,
		alpha = 0.9,
		hold = 0.8,
		spin = 0.9,
		emission = 0.35,
	})
	Fx.quad({
		tex = Tex.ring,
		cf = cf * CFrame.new(0, 0.06, 0),
		size = radius * 2,
		to = radius * 0.3,
		color = accent,
		life = seconds,
		alpha = 0.8,
		hold = 0.9,
		linear = true,
		emission = 0.4,
	})
end

-- The bow is fully drawn / the blow fully charged: one glint at the tip (no sound: dan found a chime too much).
function Vfx.ready(char: Instance?, style: Style, color: Color3)
	local tip = Vfx.tipOf(char)
	if tip then
		Vfx.flash(tip, Tex.flare, color:Lerp(style.accent, 0.4), 2, 0.2, 0.5)
		Vfx.bits(tip, style, color, 3, 7)
	end
end

return Vfx
