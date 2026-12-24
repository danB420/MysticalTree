--!strict
-- How creatures move: standing about, walking, running, hopping, flying, every attack, being hit, dying. Pure and
-- without names of parts or species: a body plan (STYLES) says how a kind of animal goes, CreatureRig measures the
-- model, and all distances are shares of its leg length. New models and companions of any size use the same code.
--
-- Steps are driven by the distance the creature really covers, never by a clock. A foot on the ground goes back
-- exactly as fast as the body goes forward, so it neither slides nor races, whatever the speed.
-- update() returns a flat pose (keys in CreatureRig).

local Pose = require(script.Parent.Pose)
local CreatureAttacks = require(script.Parent.CreatureAttacks)

type Pose = Pose.Pose

local CreatureMotion = {}

local sin, cos, clamp, abs, max, min = math.sin, math.cos, math.clamp, math.abs, math.max, math.min
local TAU = math.pi * 2
local smooth, lerp, follow = Pose.smooth, Pose.lerp, Pose.follow

-- The frog's hop is a rule of the game: the server only moves it while it is in the air (Creatures/Mover).
CreatureMotion.FROG_HOP_PERIOD = 0.85
local HOP_UP, HOP_DOWN = 0.22, 0.78

type Offsets = { [string]: number }
-- when each foot lands, as a share of the stride
local WALK: Offsets =
	{ LegHL = 0, LegFL = 0.25, LegHR = 0.5, LegFR = 0.75, LegsH = 0, LegsF = 0.5, LegL = 0, LegR = 0.5 }
local TROT: Offsets = { LegHL = 0, LegFL = 0.46, LegHR = 0.5, LegFR = 0.96, LegsH = 0, LegsF = 0.5 }
local GALLOP: Offsets = { LegHL = 0, LegHR = 0.11, LegFL = 0.5, LegFR = 0.63, LegsH = 0, LegsF = 0.55 }
local BOUND: Offsets = { LegHL = 0, LegHR = 0.05, LegFL = 0.6, LegFR = 0.68, LegsH = 0, LegsF = 0.62 }

export type Style = {
	slow: Offsets,
	fast: Offsets,
	walk: number, -- speeds (studs/s at full size) at which it walks and runs
	run: number,
	hops: number, -- 0 stays low .. 1 leaves the ground with every stride
	lift: number, -- how high the feet come, share of the leg
	roll: number, -- heavy bodies roll from side to side when walking
	pace: number, -- strides for its size: 1 normal, less = ponderous
	graze: number, -- how far the head goes down to the ground (degrees)
	alert: number, -- how often it looks around
	tail: { name: string, n: number, sway: number, raise: number, carry: number }?,
	mane: string?,
	weight: number, -- 1 = light and quick to turn and lean, less = heavy
}

local STYLES: { [string]: Style } = {
	deer = {
		slow = WALK,
		fast = GALLOP,
		walk = 8,
		run = 17,
		hops = 0.35,
		lift = 0.17,
		roll = 1.2,
		pace = 1,
		graze = 60,
		alert = 1,
		weight = 0.9,
	},
	stagling = {
		slow = TROT,
		fast = GALLOP,
		walk = 8,
		run = 20,
		hops = 0.45,
		lift = 0.24,
		roll = 0.6,
		pace = 0.95,
		graze = 54,
		alert = 0.8,
		weight = 0.9,
		mane = "Mane",
		tail = { name = "Tail", n = 4, sway = 13, raise = 22, carry = 0 },
	},
	foxcat = {
		slow = WALK,
		fast = GALLOP,
		walk = 8,
		run = 19,
		hops = 0.4,
		lift = 0.16,
		roll = 1.6,
		pace = 0.95,
		graze = 24,
		alert = 1.6,
		weight = 1.2,
		tail = { name = "Tail", n = 3, sway = 13, raise = -36, carry = 0 },
	},
	squirrel = {
		slow = BOUND,
		fast = BOUND,
		walk = 6,
		run = 14,
		hops = 0.85,
		lift = 0.2,
		roll = 0,
		pace = 0.95,
		graze = 16,
		alert = 2.2,
		weight = 1.3,
		tail = { name = "Tail", n = 4, sway = 8, raise = -24, carry = 0 },
	},
	rabbit = {
		slow = BOUND,
		fast = BOUND,
		walk = 8,
		run = 18,
		hops = 1,
		lift = 0.12,
		roll = 0,
		pace = 0.85,
		graze = 18,
		alert = 1.6,
		weight = 0.9,
	},
	bear = {
		slow = WALK,
		fast = GALLOP,
		walk = 6,
		run = 13,
		hops = 0.2,
		lift = 0.15,
		roll = 3.4,
		pace = 0.95,
		graze = 32,
		alert = 0.6,
		weight = 0.55,
	},
	guardian = {
		slow = WALK,
		fast = WALK,
		walk = 6,
		run = 30,
		hops = 0,
		lift = 0.16,
		roll = 2.6,
		pace = 0.75,
		graze = 6,
		alert = 0.4,
		weight = 0.4,
	},
	frog = {
		slow = BOUND,
		fast = BOUND,
		walk = 6,
		run = 13,
		hops = 1,
		lift = 0,
		roll = 0,
		pace = 1,
		graze = 0,
		alert = 1.2,
		weight = 1,
	},
	owl = {
		slow = WALK,
		fast = WALK,
		walk = 18,
		run = 30,
		hops = 0,
		lift = 0,
		roll = 0,
		pace = 1,
		graze = 0,
		alert = 1.6,
		weight = 1.1,
	},
}
CreatureMotion.STYLES = STYLES

export type Body = { -- what CreatureRig.measure found out
	size: number,
	height: number,
	hind: Vector3,
	fore: Vector3,
	half: number,
	bodyY: number,
	names: { [string]: boolean },
	legs: { { name: string, front: boolean, side: number } },
}

export type Input = {
	right: number, -- velocity in the creature's own axes, studs/s
	forward: number,
	up: number,
	yawRate: number, -- radians/s, + = left
	state: string,
	attack: string?, -- AttackKind
	move: string?, -- special move
	seconds: number?, -- how long this state lasts
	serverTime: number, -- frog: the clock of its hops
	hopping: boolean,
}

export type Mind = {
	clock: number,
	phase: number,
	gallop: number, -- 0 walking .. 1 running
	moving: number,
	speed: number,
	dirF: number,
	dirR: number,
	accel: number,
	turn: number,
	shuffle: number,
	state: string,
	since: number,
	seconds: number?,
	attack: string?,
	move: string?,
	fade: Pose,
	fadeAt: number,
	fadeLen: number,
	pose: Pose,
	gazeYaw: number,
	gazePitch: number,
	wantYaw: number,
	wantPitch: number,
	nextGaze: number,
	grazing: boolean,
	wag: { number }, -- each piece of the tail comes after the one before
	hitAt: number,
	hitSide: number,
	hitSize: number,
	dashSide: number, -- several dashes in a row roll to alternate sides
	flap: number,
	glide: number,
	glideAt: number,
	air: number,
	hopLag: number, -- how far what we see is behind the server's hop
	wasFast: boolean,
	hopWeight: number,
	bounce: number, -- loose things on top (hat, ears) lag behind the body
	bounceV: number,
	lastY: number,
	random: Random,
}

function CreatureMotion.new(seed: number): Mind
	local random = Random.new(seed)
	return {
		clock = random:NextNumber(0, 60),
		phase = random:NextNumber(),
		gallop = 0,
		moving = 0,
		speed = 0,
		dirF = 1,
		dirR = 0,
		accel = 0,
		turn = 0,
		shuffle = 0,
		state = "",
		since = 0,
		seconds = nil,
		attack = nil,
		move = nil,
		fade = {},
		fadeAt = 0,
		fadeLen = 0,
		pose = {},
		gazeYaw = 0,
		gazePitch = 0,
		wantYaw = 0,
		wantPitch = 0,
		nextGaze = 0,
		grazing = false,
		wag = { 0, 0, 0, 0 },
		hitAt = math.huge,
		hitSide = 1,
		hitSize = 1,
		dashSide = 1,
		flap = random:NextNumber(),
		glide = 0,
		glideAt = 0,
		air = 0,
		hopLag = 0.12,
		wasFast = false,
		hopWeight = 0,
		bounce = 0,
		bounceV = 0,
		lastY = 0,
		random = random,
	}
end

-- A blow landed on it. `size` 1 = an ordinary one.
function CreatureMotion.hit(m: Mind, size: number)
	if m.hitAt < 0.12 then
		m.hitSize = max(m.hitSize, size)
		return
	end
	m.hitAt, m.hitSize = 0, size
	m.hitSide = if m.random:NextNumber() < 0.5 then -1 else 1
end

-- Strides per second and the share of a stride a foot is on the ground, for a leg of this length.
function CreatureMotion.cadence(style: Style, size: number, speed: number, gallop: number): (number, number)
	local v = max(speed, 0.3)
	local strides = clamp(0.85 * style.pace * math.sqrt(v / size), 0.25, 3)
	local reach = size * lerp(0.95, 1.3, gallop) -- ground a stiff leg can pass over while it stands
	local duty = lerp(0.62, 0.4, max(gallop, style.hops * 0.9))
	return strides, min(duty, reach * strides / v)
end

local STEADY: { [string]: boolean } = { Windup = true, Strike = true, Recover = true, Dead = true }

-- Where it looks: at nothing in particular, at the ground for a while, or straight at its enemy.
local function gaze(m: Mind, s: Style, dt: number, input: Input)
	local r = m.random
	if input.state == "Idle" or input.state == "Wander" or input.state == "Return" then
		if m.clock >= m.nextGaze then
			local still = m.moving < 0.3
			m.grazing = still and not m.grazing and s.graze > 0 and r:NextNumber() < 0.36
			if m.grazing then
				m.wantPitch, m.wantYaw = -s.graze, r:NextNumber(-12, 12)
				m.nextGaze = m.clock + r:NextNumber(2.2, 4.6)
			else
				m.wantPitch = r:NextNumber(-6, 9)
				m.wantYaw = if r:NextNumber() < 0.3
					then 0
					else r:NextNumber(-44, 44) * (if still then 1 else 0.4)
				m.nextGaze = m.clock + r:NextNumber(0.9, 3.4) / s.alert
			end
		end
	else
		m.grazing, m.wantYaw, m.wantPitch, m.nextGaze = false, 0, 0, m.clock + 0.4
	end
	-- the head goes down slowly and turns quickly
	m.gazePitch = lerp(m.gazePitch, m.wantPitch, follow(if m.grazing then 3.2 else 6, dt))
	m.gazeYaw = lerp(m.gazeYaw, m.wantYaw, follow(7 * min(s.weight, 1), dt))
end

local function quadruped(m: Mind, s: Style, b: Body, dt: number, out: Pose)
	local L, t = b.size, m.clock
	local mv, g = m.moving, m.gallop
	local strides, duty = CreatureMotion.cadence(s, L, m.speed, g)
	local stride = m.speed / strides
	m.phase = (m.phase + strides * dt * (if m.speed > 0.25 then 1 else 0)) % 1
	if mv < 0.4 then
		m.phase = (m.phase + 1.5 * m.shuffle * dt) % 1
	end
	local a = m.phase
	local still = 1 - mv

	-- standing: breath, and the weight goes from one side to the other
	local breath = sin(t * (1.1 + 0.6 * s.weight))
	local shift = sin(t * 0.43) + 0.5 * sin(t * 0.71 + 1)
	out.rX = 0.012 * L * shift * still
	out.rY = (0.008 * breath - 0.008) * L * still
	out.rZ = 0
	out.rP, out.rYaw, out.rR = 0.7 * breath * still, 0, -0.7 * shift * still

	-- steps
	local lift = s.lift * lerp(0.75, 1.55, g) * L
	for _, leg in b.legs do
		local n = leg.name
		local ph = (a - lerp(s.slow[n] or 0, s.fast[n] or 0, g)) % 1
		local f, up = Pose.step(ph, duty)
		local along = f * stride * mv
		-- running: the hind feet work further back, so that the thighs don't stand up out of the back
		out[n .. "Z"] = along * m.dirF - (if leg.front then 0 else 0.13 * L * g * mv)
		out[n .. "X"] = along * m.dirR
		out[n .. "Y"] = up * lift * mv
		-- a jumping body takes its swinging feet with it
		out[n .. "F"] = up * s.hops * 0.8 * mv
		if m.shuffle > 0.01 then
			local w = (a + (WALK[n] or 0)) % 1
			out[n .. "Y"] += 0.12 * L * max(0, sin(w * TAU)) * m.shuffle
		end
	end

	-- what the steps do to the body
	local wave = (a - duty * 0.5) * TAU
	local walkW, runW = mv * (1 - g) * (1 - s.hops), mv * max(g, s.hops)
	out.rY += (0.022 * L * -cos(wave * 2) - 0.02 * L) * walkW
	out.rX += 0.014 * L * s.roll * sin(wave + math.pi / 2) * walkW
	out.rR += s.roll * sin(wave + math.pi / 2) * walkW
	out.rYaw += 1.6 * sin(wave) * walkW
	out.rP += 0.8 * sin(wave * 2) * walkW
	-- running: pushed off by the hind legs (nose up), caught by the front ones (nose down)
	local rock = cos((a - 0.24) * TAU)
	local flight = max(0, sin((a - 0.26) * TAU / 0.84)) * (if a > 0.26 and a < 0.68 then 1 else 0)
	local gather = max(0, sin((a - 0.72) * TAU / 0.56)) * (if a > 0.72 then 1 else 0)
	out.rP += lerp(5.5, 11, s.hops) * rock * runW
	out.rY += (flight * lerp(0.07, 0.42, s.hops) + gather * 0.04 - 0.055) * L * runW
	out.rZ += 0.03 * L * sin((a - 0.1) * TAU) * runW

	-- weight: leans into turns, dips when it brakes
	local lean = clamp(m.turn * m.speed * 0.32, -13, 13) * s.weight
	out.rR += lean
	out.rP += clamp(m.accel * 0.11, -8, 6)
	out.rZ += clamp(m.accel * 0.0016, -0.06, 0.06) * L

	-- the head stays calm above it all
	local headP, headYaw = m.gazePitch, m.gazeYaw
	if m.grazing and m.gazePitch < -s.graze * 0.7 then
		headP += 3.5 * sin(t * 7.5) * max(0, sin(t * 1.9)) -- plucks and chews
	end
	headP -= out.rP * 0.75
	headP += (-3 * cos(wave * 2 - 0.6)) * walkW - (8 + 5 * cos((a - 0.36) * TAU)) * runW * (1 - 0.5 * s.hops)
	out.HeadP = headP
	out.HeadYaw = headYaw + clamp(m.turn * 9, -24, 24) - out.rYaw
	out.HeadR = -lean * 0.6
	out.JawP = -3 - 2 * breath - 7 * g * mv

	-- ears: a twitch now and then, laid back at speed
	local twitch = max(0, sin(t * 0.9) * sin(t * 3.7)) ^ 5
	out.EarsP = -14 * twitch * still + 26 * runW + m.bounce * 40
	out.EarsYaw = 7 * sin(t * 0.5) * still
	out.BowP = m.bounce * 26 + 1.5 * breath
	out.TailP = 6 * twitch - m.bounce * 20

	local tail = s.tail
	if tail then
		for i = 1, tail.n do
			local delay = i * 0.8
			local w = t * (1.5 + 0.35 * s.weight + 2.2 * mv) - delay
			local calm = lerp(1, 0.5, mv)
			local n = tail.name .. i
			out[n .. "P"] = (tail.carry + tail.raise * runW) / tail.n
				+ tail.sway * 0.45 * calm * sin(w * 0.8 + 1)
				- m.bounce * 16
				+ 4 * runW * sin((a * TAU) - delay)
			out[n .. "Yaw"] = tail.sway * calm * sin(w) - (m.wag[i] or 0) * 9
			out[n .. "R"] = tail.sway * 0.3 * calm * sin(w * 1.3)
		end
	end
	if s.mane then -- streams in a wind that never stops
		local gust = 1 + 0.5 * sin(t * 0.6) * sin(t * 0.23)
		for i = 1, 3 do
			local w = t * (2.2 + 1.6 * mv) - i * 0.8
			local n = s.mane .. i
			out[n .. "P"] = (7 + 18 * runW) * gust + 5 * sin(w) + m.bounce * 24
			out[n .. "Yaw"] = 8 * gust * sin(w * 0.9) - (m.wag[i] or 0) * 6
			out[n .. "R"] = 4 * sin(w * 1.2)
		end
	end

	if b.names.ArmL then -- walks upright: arms against the legs
		local swing = cos(a * TAU)
		out.ArmLP, out.ArmRP = -20 * swing * mv + 3 * breath * still, 20 * swing * mv - 3 * breath * still
		out.ArmLR, out.ArmRR = -2 - breath, 2 + breath
		out.ForearmLP, out.ForearmRP = 8 * mv, 8 * mv
		out.rP -= 4 * mv
		out.rYaw += 3 * swing * mv
	end
end

-- Hops by the clock the server moves it with, put back by as much as its picture lags behind.
local function frog(m: Mind, b: Body, input: Input, dt: number, out: Pose)
	local L, t = b.size, m.clock
	local period = CreatureMotion.FROG_HOP_PERIOD
	local server = (input.serverTime % period) / period
	local fast = m.speed > 3
	if fast and not m.wasFast and input.hopping then
		local late = (server - HOP_UP + 0.5) % 1 - 0.5
		m.hopLag = lerp(m.hopLag, clamp(late, 0, 0.45), 0.5)
	end
	m.wasFast = fast
	m.hopWeight = lerp(m.hopWeight, if input.hopping then 1 else 0, follow(14, dt))
	local p = (server - m.hopLag) % 1

	local breath = sin(t * 2.2)
	local gulp = max(0, sin(t * 0.8)) ^ 8
	out.rX, out.rZ = 0, 0
	out.rY = 0.04 * L * breath
	out.rP = 1.2 * breath + 2 * gulp + 4 * max(0, m.gazePitch / 9)
	out.rYaw = m.gazeYaw * 0.18
	out.rR = 0
	out.hatP = 1.6 * breath - 3 * gulp
	out.hatYaw = m.gazeYaw * 0.3

	local w = m.hopWeight
	if w > 0.01 then
		local y, pitch, fly, back, front, reach = 0, 0, 0, 0, 0, 0
		if p < HOP_UP then -- sinks into its legs, then throws itself up
			local k = p / HOP_UP
			local down = smooth(k, 0, 0.6) * (1 - smooth(k, 0.72, 1))
			y, pitch = -0.42 * down + 0.2 * smooth(k, 0.72, 1), 5 * down + 16 * smooth(k, 0.7, 1)
			back = -0.35 * smooth(k, 0.75, 1)
		elseif p < HOP_DOWN then
			local a = (p - HOP_UP) / (HOP_DOWN - HOP_UP)
			y = 0.2 * (1 - a) + 2.6 * 4 * a * (1 - a)
			pitch = lerp(20, -16, smooth(a, 0.1, 0.95))
			fly = smooth(a, 0, 0.12) * (1 - smooth(a, 0.92, 1))
			back = -1.15 * (1 - smooth(a, 0.25, 0.7)) + 0.3 * smooth(a, 0.6, 1)
			front = -0.3 * sin(a * math.pi) + 0.55 * smooth(a, 0.5, 0.95)
			reach = 0.25 * sin(a * math.pi)
		else -- caught by the front legs, squashed, up again
			local k = (p - HOP_DOWN) / (1 - HOP_DOWN)
			y = -0.45 * sin(min(1, k * 1.25) * math.pi) * (1 - 0.4 * k)
			pitch = -12 * (1 - smooth(k, 0, 0.5))
		end
		out.rY = lerp(out.rY, y * L, w)
		out.rP = lerp(out.rP, pitch, w)
		out.fly = fly * w
		out.backlegsZ, out.backlegsY = back * L * w, reach * L * w
		out.frontlegsZ, out.frontlegsY = front * L * w, 0
	end
	out.hatP += m.bounce * 34
	out.hatU = max(0, m.bounce) * 0.35 * L
end

-- The owl stands or it is in the air: beats its wings when it climbs, hurries or hovers, glides in between.
local function owl(m: Mind, b: Body, input: Input, dt: number, out: Pose)
	local L, t = b.size, m.clock
	local perched = input.state == "Idle" or (input.state == "Dead" and m.speed < 1)
	m.air = lerp(m.air, if perched and m.speed < 2 and abs(input.up) < 2 then 0 else 1, follow(7, dt))
	local fast = smooth(m.speed, 5, 16)
	local climbing = smooth(input.up, -1, 5)
	if m.clock > m.glideAt then
		m.glide = if m.glide > 0 then 0 else 1
		m.glideAt = m.clock
			+ (if m.glide > 0 then m.random:NextNumber(0.8, 1.7) else m.random:NextNumber(1, 2))
	end
	local gliding = m.glide * fast * (1 - climbing)
	m.bounceV = 0 -- its feathers don't bob
	local beats = lerp(3.1, 2.3, fast) * (1 - 0.85 * gliding) + 0.5 * climbing
	m.flap = (m.flap + beats * dt) % 1
	-- the way down is quicker than the way up
	local shaped = if m.flap < 0.42 then m.flap / 0.42 * 0.5 else 0.5 + (m.flap - 0.42) / 0.58 * 0.5
	local stroke = cos(shaped * TAU) -- 1 = wings up
	local reach = lerp(46, 40, fast) * (1 - gliding)
	local open = lerp(lerp(82, 74, fast), 92, gliding) + reach * stroke
	local air = m.air

	local breath = sin(t * 1.3)
	local folded = 2.5 + 2 * breath
	local wing = lerp(folded, open, air)
	out.leftwingR, out.rightwingR = -wing, wing
	local bank = clamp(m.turn * 16, -34, 34) * fast
	out.leftwingP = lerp(0, -8 * sin(shaped * TAU) * (1 - gliding), air)
	out.rightwingP = out.leftwingP
	out.rX, out.rZ = 0, 0
	out.rY = lerp(0.015 * L * breath, -0.12 * L * stroke * (1 - gliding), air)
	local level = lerp(-14, -56, fast) + clamp(input.up * 1.6, -22, 16) * fast
	out.rP = lerp(0.6 * breath, level, air)
	out.rR = bank * air
	out.rYaw = 0
	out.headP = lerp(m.gazePitch * 0.8, -level * 0.75, air)
	-- an owl turns its head, not its body
	out.headYaw = lerp(m.gazeYaw * 1.7, clamp(m.turn * 10, -30, 30), air)
	out.headR = lerp(m.gazeYaw * 0.12, -bank * 0.7, air)
	out.tailP = lerp(1.5 * breath, lerp(-12, 26, fast) - 6 * stroke, air)
	out.tailR = bank * 0.4 * air
end

local function die(m: Mind, b: Body, style: string, out: Pose)
	local t = m.since
	local L = b.size
	table.clear(out)
	if style == "owl" then -- tumbles down with loose wings
		local k = smooth(t, 0, 0.3)
		out.leftwingR, out.rightwingR =
			-lerp(80, 128 + 8 * sin(t * 14), k), lerp(80, 118 - 9 * sin(t * 12), k)
		out.rP, out.rR = lerp(-30, -84, k), m.hitSide * 80 * smooth(t, 0, 0.9)
		out.headP, out.tailP = -20 * k, 20 * k
		return
	elseif b.names.ArmL then -- sinks to its knees and bows its head
		local k = Pose.ease("in", clamp(t / 0.8, 0, 1))
		out.rY, out.rP = -0.42 * L * k, -24 * k
		out.HeadP, out.ArmLP, out.ArmRP = -35 * k, 24 * k, 20 * k
		return
	end
	-- the legs give way, it goes over on its side, bounces once and lies still
	local side = m.hitSide
	local fall = Pose.ease("in", clamp(t / 0.46, 0, 1))
	local settle = if t > 0.46 then math.exp(-(t - 0.46) * 9) * abs(sin((t - 0.46) * 15)) else 0
	local buckle = smooth(t, 0, 0.16) * (1 - smooth(t, 0.2, 0.46))
	out.rR = side * (84 * fall - 7 * settle)
	out.rY = -(b.height - b.half * 0.92) * fall + 0.05 * L * settle - 0.12 * L * buckle
	out.rP = -8 * buckle
	out.fly = smooth(t, 0.06, 0.3)
	for _, leg in b.legs do
		local n = leg.name
		local ahead = if leg.front then 0.3 else -0.28
		out[n .. "Z"] = (ahead + 0.07 * leg.side * side) * L * fall
		out[n .. "Y"] = 0.1 * L * fall
	end
	out.HeadP, out.HeadR = -14 * fall + 10 * settle, side * 12 * fall
	out.JawP = -14 * fall
	out.EarsP, out.hatR, out.hatU = -34 * fall, side * 22 * fall, 0.3 * L * settle
	for i = 1, 4 do
		out["Tail" .. i .. "P"] = 6 * fall
		out["Tail" .. i .. "Yaw"] = side * 9 * fall
	end
end

local function flinch(m: Mind, b: Body, out: Pose)
	if m.hitAt > 0.7 then
		return
	end
	local x, L = m.hitAt, b.size
	local k = m.hitSize * math.exp(-x * 8.5) * sin(min(x * 26, math.pi * 3))
	if m.state == "Strike" then
		k *= 0.35
	end
	out.rP = (out.rP or 0) + 9 * k
	out.rR = (out.rR or 0) + 10 * k * m.hitSide
	out.rZ = (out.rZ or 0) - 0.16 * L * k
	out.rY = (out.rY or 0) - 0.05 * L * abs(k)
	for _, head in { "Head", "head", "hat" } do
		out[head .. "P"] = (out[head .. "P"] or 0) + 16 * k
		out[head .. "Yaw"] = (out[head .. "Yaw"] or 0) - 20 * k * m.hitSide
	end
	out.EarsP = (out.EarsP or 0) + 18 * k
end

local function blendTime(from: string, to: string): number
	if to == "Dead" then
		return 0.06
	elseif to == "Strike" then
		return 0.05
	elseif to == "Recover" then
		return 0.06
	elseif to == "Windup" then
		return 0.14
	elseif from == "Recover" then
		return 0.3
	end
	return 0.22
end

function CreatureMotion.update(m: Mind, styleName: string, b: Body, input: Input, dt: number): Pose
	dt = clamp(dt, 1 / 1000, 1 / 10)
	local s = STYLES[styleName] or STYLES.deer
	m.clock += dt
	m.hitAt += dt
	m.fadeAt += dt
	m.since += dt
	local state = input.state
	if state ~= m.state or (state == "Windup" and input.seconds ~= m.seconds) then
		if m.state ~= "" then
			Pose.copy(m.pose, m.fade)
			m.fade.spin = nil
			m.fadeAt, m.fadeLen = 0, blendTime(m.state, state)
		end
		m.state, m.since = state, 0
		if state == "Strike" then
			m.dashSide = -m.dashSide
		end
	end
	m.seconds, m.attack, m.move = input.seconds, input.attack, input.move

	-- velocity
	local speed = math.sqrt(input.right * input.right + input.forward * input.forward)
	local k = follow(16, dt)
	local before = m.speed
	m.speed = lerp(m.speed, speed, k)
	if speed > 0.5 then
		m.dirF = lerp(m.dirF, input.forward / speed, k)
		m.dirR = lerp(m.dirR, input.right / speed, k)
	end
	m.accel = lerp(m.accel, (m.speed - before) / dt, follow(8, dt))
	m.turn = lerp(m.turn, clamp(input.yawRate, -9, 9), follow(9, dt))
	m.moving = lerp(m.moving, smooth(m.speed, 0.4, 2.4), follow(14, dt))
	m.shuffle = lerp(m.shuffle, if m.moving < 0.4 then smooth(abs(m.turn), 0.5, 3) else 0, follow(12, dt))
	local scale = math.sqrt(b.size / 4) -- small ones run at lower speeds
	m.gallop = lerp(
		m.gallop,
		smooth(
			m.speed,
			lerp(s.walk, s.run, 0.3) * min(1, scale + 0.25),
			lerp(s.walk, s.run, 0.75) * min(1, scale + 0.25)
		),
		follow(5, dt)
	)
	for i = 1, #m.wag do
		m.wag[i] = lerp(m.wag[i], if i == 1 then m.turn else m.wag[i - 1], follow(9, dt))
	end
	gaze(m, s, dt, input)

	local out: Pose = {}
	if state == "Dead" then
		die(m, b, styleName, out)
	else
		if styleName == "owl" then
			owl(m, b, input, dt, out)
		elseif styleName == "frog" then
			frog(m, b, input, dt, out)
		else
			quadruped(m, s, b, dt, out)
		end
		if STEADY[state] then
			CreatureAttacks.lay(m, styleName, b, input.up, out)
		elseif state == "Chase" or state == "Flee" then
			out.HeadP = (out.HeadP or 0) - 6 -- means it
		end
		flinch(m, b, out)
	end

	-- loose things bob after the body
	local y = (out.rY or 0) / b.size
	local vy = (y - m.lastY) / dt
	m.lastY = y
	m.bounceV += (-m.bounce * 130 - m.bounceV * 13 - clamp(vy, -6, 6) * 9) * dt
	m.bounce = clamp(m.bounce + m.bounceV * dt, -0.6, 0.6)

	if m.fadeAt < m.fadeLen then
		Pose.mix(m.fade, out, smooth(m.fadeAt / m.fadeLen), m.pose)
		m.pose.spin = out.spin
	else
		Pose.copy(out, m.pose)
	end
	return m.pose
end

return CreatureMotion
