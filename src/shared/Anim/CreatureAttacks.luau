--!strict
-- What a creature's body does in an attack. Every blow has three parts: it gathers itself (Windup, exactly as long as
-- the mark on the ground says), it lets go in the last moment so that the hit lands when the server says it does, and
-- it follows through and pays for it (Recover). Movement by kind of attack works for any four-legged body; the special
-- moves (AttackDef.move) have their own. Lays its pose over the one that CreatureMotion made.

local Pose = require(script.Parent.Pose)

type Pose = Pose.Pose
type Leg = { name: string, front: boolean, side: number }
type Body = { size: number, height: number, hind: Vector3, legs: { Leg }, names: { [string]: boolean } }
type Mind = {
	state: string,
	since: number,
	seconds: number?,
	attack: string?,
	move: string?,
	clock: number,
	speed: number,
	dashSide: number,
}
export type Beat = {
	t: number, -- seconds in this state
	d: number, -- how long it lasts
	left: number, -- until it ends
	clock: number,
	L: number,
	b: Body,
	up: number, -- vertical speed
	speed: number,
	side: number,
}
type Move = {
	Windup: ((q: Beat, o: Pose) -> ())?,
	Strike: ((q: Beat, o: Pose) -> ())?,
	Recover: ((q: Beat, o: Pose) -> ())?,
}

local sin, max, min, clamp = math.sin, math.max, math.min, math.clamp
local TAU = math.pi * 2
local smooth, lerp = Pose.smooth, Pose.lerp

local CreatureAttacks = {}

-- Feet of the front or hind legs: height, reach ahead, sideways, and whether they go with the body.
local function feet(q: Beat, o: Pose, front: boolean, y: number, z: number, with: number?, wide: number?)
	for _, leg in q.b.legs do
		if leg.front == front then
			local n = leg.name
			o[n .. "Y"], o[n .. "Z"] = y * q.L, z * q.L
			o[n .. "X"] = (wide or 0) * leg.side * q.L
			o[n .. "F"] = with or 0
		end
	end
end

local function foot(q: Beat, o: Pose, name: string, x: number, y: number, z: number, with: number)
	if q.b.names[name] then
		o[name .. "X"], o[name .. "Y"], o[name .. "Z"], o[name .. "F"] = x * q.L, y * q.L, z * q.L, with
	end
end

-- Up on the hind legs: turns round the hind hips, so these stay over their feet.
local function rear(q: Beat, o: Pose, degrees: number, sink: number)
	local a = math.rad(degrees)
	local h = q.b.hind
	local back, high = -h.Z, h.Y -- ahead and up
	o.rP = degrees
	o.rZ = back - (back * math.cos(a) - high * sin(a))
	o.rY = high - (back * sin(a) + high * math.cos(a)) - sink * q.L
end

local function head(o: Pose, pitch: number, yaw: number?, roll: number?)
	o.HeadP, o.HeadYaw, o.HeadR = pitch, yaw or 0, roll or 0
end

-- Tail or mane as one curve, from the root to the tip.
local function chain(o: Pose, name: string, pitch: number, yaw: number, wave: number, clock: number)
	for i = 1, 4 do
		o[name .. i .. "P"] = pitch
		o[name .. i .. "Yaw"] = yaw + wave * sin(clock - i * 0.9)
		o[name .. i .. "R"] = 0
	end
end

-- 0..1 how far it has gathered itself, and 0..1 how far it has let go: that takes the last `snap` seconds.
local function build(q: Beat, snap: number): (number, number)
	local snapped = min(snap, q.d * 0.45)
	local go = 1 - smooth(q.left, 0, snapped)
	return smooth(q.t, 0, max(0.08, (q.d - snapped) * 0.75)), go
end

-- Spent after a big attack: sides heaving, head low. The moment to hit it.
local function pant(q: Beat, o: Pose, from: number)
	local k = smooth(q.t, from, from + 0.35) * smooth(q.left, 0, 0.3)
	if q.d < 1.1 or k <= 0 then
		return
	end
	local b = sin(q.clock * 8.5)
	o.rY = lerp(o.rY or 0, (-0.05 + 0.018 * b) * q.L, k)
	o.rP = lerp(o.rP or 0, -2 + 1.6 * b, k)
	o.HeadP = lerp(o.HeadP or 0, -27 + 5 * b, k)
	o.JawP = lerp(o.JawP or 0, -20 - 5 * b, k)
	o.EarsP = lerp(o.EarsP or 0, 16, k)
end

local function settle(q: Beat, hold: number, seconds: number): number
	return 1 - smooth(q.t, hold, hold + min(seconds, max(0.1, q.d - hold)))
end

-- By kind of attack ------------------------------------------------------------------------------------------

local KINDS: { [string]: Move } = {}

-- A quick one: rocks back, then the whole body goes into the bite, jab or claw.
KINDS.Melee = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.11)
		o.rZ = lerp(-0.13 * k, 0.24, go) * q.L
		o.rY = lerp(-0.07 * k, -0.02, go) * q.L
		o.rP = lerp(5 * k, -7, go)
		head(o, lerp(-20 * k, 12, go))
		o.JawP = lerp(-6, -24, max(k, go))
		o.EarsP = 24 * k
		feet(q, o, true, 0.2 * go, 0.24 * go)
		feet(q, o, false, 0, 0)
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.05, 0.28)
		o.rZ = 0.24 * k * q.L
		o.rP = -7 * k
		head(o, lerp(-6, 16, k))
		feet(q, o, true, 0, 0.24 * k)
	end,
}

-- How each kind of animal does it.
local MELEE: { [string]: Move } = {}

-- deer: chin to the chest, then the antlers go up through whatever stands there
MELEE.deer = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.12)
		o.rZ = lerp(-0.16 * k, 0.26, go) * q.L
		o.rY = lerp(-0.12 * k, 0, go) * q.L
		o.rP = lerp(-9 * k, 8, go)
		head(o, lerp(-48 * k, 20, go), 0, lerp(9 * k, -8, go))
		o.EarsP = 26 * k
		feet(q, o, true, 0.14 * go, 0.05 * k + 0.26 * go)
		feet(q, o, false, 0, -0.06 * k)
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.06, 0.3)
		o.rZ, o.rP = 0.26 * k * q.L, 8 * k
		head(o, 20 * k, 0, -8 * k)
		feet(q, o, true, 0, 0.3 * k)
	end,
}
MELEE.stagling = MELEE.deer

-- rabbit: sits up like a boxing hare and lets both paws go
MELEE.rabbit = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.12)
		rear(q, o, lerp(30 * k, 12, go), 0.04 * k)
		o.rZ += 0.24 * go * q.L
		feet(q, o, true, lerp(0.42 * k, 0.4, go), lerp(0.02, 0.75, go), k)
		feet(q, o, false, 0, 0)
		head(o, lerp(-8 * k, 4, go))
		o.EarsP = 32 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.05, 0.28)
		rear(q, o, 12 * k, 0)
		o.rZ += 0.24 * k * q.L
		feet(q, o, true, 0.4 * k, 0.75 * k, k)
		o.EarsP = 20 * k
	end,
}

-- foxcat, squirrel: one paw up beside the ear, and down across
MELEE.foxcat = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.11)
		rear(q, o, lerp(17 * k, 3, go), 0.05 * k)
		o.rZ += lerp(-0.1 * k, 0.26, go) * q.L
		o.rYaw = lerp(-14 * k, 18, go)
		o.rR = lerp(-7 * k, 6, go)
		feet(q, o, false, 0, 0)
		foot(q, o, "LegFL", 0, 0.1 * k * (1 - go), 0.1 * k, 0.4 * k * (1 - go))
		foot(
			q,
			o,
			"LegFR",
			lerp(0.2 * k, -0.3, go),
			lerp(0.62 * k, 0.3, go),
			lerp(0.4 * k, 0.8, go),
			max(k, go)
		)
		head(o, lerp(-10 * k, 2, go), lerp(10 * k, -12, go))
		o.JawP, o.EarsP = -22 * k, 24 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.05, 0.28)
		o.rZ, o.rYaw, o.rR = 0.26 * k * q.L, 18 * k, 6 * k
		foot(q, o, "LegFR", -0.3 * k, 0.2 * k, 0.6 * k, k)
		head(o, 0, -12 * k)
		o.JawP = -18 * k
	end,
}
MELEE.squirrel = MELEE.foxcat

-- Rears up and comes down with both front feet.
KINDS.Slam = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.13)
		local up = k * (1 - go)
		rear(q, o, 40 * up - 4 * go + 0.7 * sin(q.clock * 50) * up, 0.02 * up + 0.12 * go)
		feet(q, o, true, lerp(0.24 * k, 0, go), lerp(0.1 * k, 0.12, go), up)
		feet(q, o, false, 0, 0)
		head(o, lerp(-16 * k, -8, go))
		o.EarsP, o.JawP = -12 * k, -20 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.08, 0.45)
		o.rY = (-0.16 * k + 0.03 * sin(q.t * 20) * k) * q.L
		o.rP = -7 * k
		feet(q, o, true, 0, 0.12 * k, 0, 0.06 * k)
		head(o, -14 * k)
		o.EarsP = 30 * k
		pant(q, o, 0.35)
	end,
}

-- Scrapes the ground, head down, then all of it goes forward; at the end the front feet dig in.
KINDS.Charge = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.12)
		local scrape = q.t * 2.1 % 1
		local paw = if q.left > 0.3 and q.d > 0.5 then max(0, sin(scrape * TAU)) else 0
		o.rZ = lerp(-0.12 * k, 0.12, go) * q.L
		o.rY = -0.1 * k * q.L
		o.rP = lerp(-7 * k, -10, go) + 0.6 * sin(q.clock * 46) * k
		head(o, -34 * k)
		o.JawP, o.EarsP = -22 * k, 26 * k
		feet(q, o, true, 0, 0.1 * k)
		feet(q, o, false, 0, -0.12 * k)
		foot(q, o, "LegFR", 0, 0.16 * paw, 0.1 * k + 0.2 * math.cos(scrape * TAU) * k, 0)
	end,
	Strike = function(_: Beat, o: Pose)
		head(o, -26 + (o.HeadP or 0) * 0.3)
		o.rP = (o.rP or 0) * 0.7 - 4
		o.JawP, o.EarsP = -24, 32
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.12, 0.4)
		if q.t < 0.6 then
			o.rZ = -0.12 * k * q.L
			o.rY = -0.12 * k * q.L
			o.rP = 9 * k
			head(o, 12 * k)
			feet(q, o, true, 0, 0.36 * k, 0, 0.05 * k)
			feet(q, o, false, 0, 0.18 * k)
		end
		pant(q, o, 0.45)
	end,
}

-- Down on its haunches, a long arc with the legs stretched, and a landing that goes through the whole body.
KINDS.Leap = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.08)
		o.rY = lerp(-0.26 * k, 0.02, go) * q.L
		o.rZ = lerp(-0.14 * k, 0.12, go) * q.L
		o.rP = lerp(-3 * k, 16, go) + 0.6 * sin(q.clock * 48) * k * (1 - go)
		head(o, 8 * k)
		o.EarsP = 20 * k
		feet(q, o, true, 0, 0.04)
		feet(q, o, false, 0, 0)
	end,
	Strike = function(q: Beat, o: Pose)
		local a = clamp(q.t / q.d, 0, 1)
		local kick = 1 - smooth(a, 0.3, 0.75)
		o.fly = 1
		o.rY, o.rZ = 0, 0
		o.rP = lerp(20, -20, smooth(a, 0.05, 0.95))
		feet(q, o, true, lerp(0.3, 0.02, smooth(a, 0.45, 0.95)), lerp(0.1, 0.42, smooth(a, 0.3, 0.9)), 1)
		feet(q, o, false, 0.2 + 0.1 * sin(a * math.pi), lerp(0.2, -0.62, kick), 1)
		head(o, lerp(-10, 14, a))
		o.EarsP = 34 - 40 * smooth(a, 0.5, 1)
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0, 0.34)
		local low = sin(min(1, q.t / 0.24) * math.pi * 0.75)
		o.rY = -0.28 * low * k * q.L
		o.rP = -8 * k
		head(o, -16 * k)
		o.EarsP = -20 * k
		feet(q, o, true, 0, 0.14 * k, 0, 0.05 * k)
		feet(q, o, false, 0, 0.14 * k)
		pant(q, o, 0.4)
	end,
}

-- Draws breath with the head back, and throws it out.
KINDS.Projectile = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.09)
		o.rZ = lerp(-0.1 * k, 0.08, go) * q.L
		o.rY = -0.05 * k * q.L
		o.rP = lerp(14 * k, -11, go)
		head(o, lerp(22 * k, -14, go))
		o.JawP = -30 * go
		o.hatP = lerp(-8 * k, 12, go)
		o.EarsP = 18 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.05, 0.3)
		o.rZ, o.rP = 0.08 * k * q.L, -11 * k
		head(o, -14 * k)
		o.JawP, o.hatP = -26 * k, 12 * k
	end,
}
KINDS.Beam = KINDS.Projectile
KINDS.Wave = KINDS.Slam

-- Lifts itself and calls: stars, light, a blessing.
KINDS.Nova = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.14)
		rear(q, o, 15 * k - 12 * go, 0)
		feet(q, o, true, 0.18 * k * (1 - go), 0.1 * k, k * (1 - go))
		head(o, 26 * k - 10 * go)
		o.EarsP = -14 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.25, 0.4)
		head(o, 16 * k)
	end,
}
KINDS.Volley = KINDS.Nova

KINDS.Swoop = KINDS.Charge
KINDS.Burrow = KINDS.Slam
KINDS.Spin = KINDS.Slam

-- Special moves ----------------------------------------------------------------------------------------------

local MOVES: { [string]: Move } = {}

-- deer: rears, antlers to the sky, and stays to watch the stars fall
MOVES.starcall = {
	Windup = function(q: Beat, o: Pose)
		local k = smooth(q.t, 0, q.d * 0.55)
		rear(q, o, 33 * k + 0.6 * sin(q.clock * 44) * k, 0)
		local tread = sin(q.t * 13)
		feet(q, o, true, 0.22 * k, 0.12 * k, k)
		foot(q, o, "LegFL", 0, (0.22 + 0.07 * tread) * k, (0.12 + 0.05 * tread) * k, k)
		foot(q, o, "LegFR", 0, (0.22 - 0.07 * tread) * k, (0.12 - 0.05 * tread) * k, k)
		feet(q, o, false, 0, 0)
		head(o, 20 * k)
	end,
	Recover = function(q: Beat, o: Pose)
		local k = 1 - Pose.ease("in", clamp(q.t / 0.2, 0, 1))
		local thud = sin(clamp((q.t - 0.17) / 0.35, 0, 1) * math.pi)
		rear(q, o, 33 * k, 0.13 * thud)
		feet(q, o, true, 0.22 * k, 0.12 * k, k)
		local watch = smooth(q.t, 0.25, 0.5) * smooth(q.left, 0, 0.35)
		head(o, lerp(-10 * thud, 27 + 2 * sin(q.clock * 3), watch), 8 * sin(q.clock * 1.4) * watch)
	end,
}

-- foxcat: coiled low, then stretched dashes that roll to alternate sides, then out of breath
MOVES.flurry = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.08)
		o.rY = lerp(-0.3 * k, -0.08, go) * q.L
		o.rZ = lerp(-0.14 * k, 0.15, go) * q.L
		o.rP = lerp(-4 * k, 2, go)
		o.rYaw = 3.5 * sin(q.clock * 17) * k * (1 - go) -- the wiggle before the pounce
		head(o, 10 * k)
		o.EarsP = 24 * k
		chain(o, "Tail", 6 * k, 0, 16 * k, q.clock * 13)
		feet(q, o, true, 0, 0.14 * k)
		feet(q, o, false, 0, -0.05 * k)
	end,
	Strike = function(q: Beat, o: Pose)
		local a = clamp(q.t / q.d, 0, 1)
		local arc = sin(a * math.pi)
		o.fly = smooth(a, 0, 0.12) * (1 - smooth(a, 0.9, 1))
		o.rY = 0.3 * arc * q.L
		o.rZ = 0
		o.rP = lerp(9, -9, a)
		o.rR = 26 * q.side * arc
		o.rYaw = -10 * q.side * arc
		feet(q, o, true, 0.32, lerp(0.75, 0.3, smooth(a, 0.6, 1)))
		feet(q, o, false, 0.32, lerp(-0.8, 0.1, smooth(a, 0.55, 1)))
		head(o, 4, 8 * q.side)
		chain(o, "Tail", -9, -10 * q.side, 5, q.clock * 12)
	end,
	Recover = KINDS.Charge.Recover,
}

-- rabbit: digs with both paws, is gone, and bursts out of the ground
MOVES.burrow = {
	Windup = function(q: Beat, o: Pose)
		local dig = sin(q.t * TAU * 5)
		local start = smooth(q.t, 0, q.d * 0.35)
		local sink = Pose.ease("in", clamp((q.t - q.d * 0.45) / (q.d * 0.55), 0, 1))
		o.fly = sink
		o.rY = -(0.08 * start * q.L + (q.b.height * 2.3) * sink)
		o.rZ = 0.1 * start * q.L
		o.rP = -20 * start - 14 * sink
		o.rR = 3 * dig * start
		feet(q, o, true, 0.18 * max(0, dig) * start, (0.2 + 0.24 * dig) * start, sink)
		feet(q, o, false, 0, 0, sink)
		head(o, -18 * start)
		o.EarsP = 38 * start
	end,
	Strike = function(q: Beat, o: Pose)
		o.fly = 1
		o.rY = -q.b.height * 2.8
	end,
	Recover = function(q: Beat, o: Pose)
		local a = clamp(q.t / 0.62, 0, 1)
		if a < 1 then
			o.fly = 1 - smooth(a, 0.93, 1)
			o.rY = (q.b.height * 1.5) * 4 * a * (1 - a) - q.b.height * 1.6 * (1 - smooth(a, 0, 0.16))
			o.rP = lerp(40, -14, smooth(a, 0.1, 0.9))
			feet(q, o, true, 0.3, lerp(0.1, 0.4, a))
			feet(q, o, false, 0.1, lerp(-0.6, 0.15, smooth(a, 0.35, 0.95)))
			head(o, -10)
			o.EarsP = lerp(38, -24, a)
		else
			local k = settle({ t = q.t - 0.62, d = q.d } :: any, 0, 0.35)
			o.rY = -0.24 * sin(min(1, (q.t - 0.62) / 0.25) * math.pi * 0.75) * k * q.L
			o.EarsP = -24 * k
			pant(q, o, 0.95)
		end
	end,
}

-- frog: flat as a puddle, high up, and a belly flop that lifts the hat
MOVES.hexhop = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.08)
		o.rY = lerp(-0.5 * k, 0.1, go) * q.L
		o.rP = lerp(6 * k + 1.2 * sin(q.clock * 50) * k, 20, go)
		o.hatP, o.hatU = -5 * k, 0
		feet(q, o, false, 0, -0.1 * k)
	end,
	Strike = function(q: Beat, o: Pose)
		local a = clamp(q.t / q.d, 0, 1)
		o.fly = 1
		o.rY = 0
		o.rP = lerp(24, -22, smooth(a, 0.1, 0.9))
		feet(q, o, true, 0.2, 0.7 * sin(a * math.pi), nil)
		feet(q, o, false, 0.3 * a, lerp(-1.1, -0.2, a), nil)
		o.hatU = 0.6 * smooth(a, 0.35, 1) * q.L
		o.hatP = -14
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.18, 0.5)
		o.rY = -0.55 * k * q.L
		o.rP = -3 * k
		feet(q, o, true, 0, 0.35 * k)
		feet(q, o, false, 0, -0.45 * k)
		local drop = clamp(q.t / 0.2, 0, 1)
		o.hatU = 0.6 * (1 - drop * drop) * q.L
		o.hatP = 13 * k * sin(q.t * 11)
	end,
}

-- squirrel: winds up like a spring, whirls with the tail straight out, then doesn't know where up is
MOVES.cyclone = {
	Windup = function(q: Beat, o: Pose)
		local k = smooth(q.t, 0, q.d * 0.8)
		o.rY = -0.16 * k * q.L
		o.rYaw = -62 * k + 1.5 * sin(q.clock * 40) * k
		head(o, 0, 40 * k)
		chain(o, "Tail", -7 * k, -20 * k, 3, q.clock * 8)
		feet(q, o, true, 0, 0, 0.7)
		feet(q, o, false, 0, 0, 0.7)
	end,
	Strike = function(q: Beat, o: Pose)
		-- gathers speed, whirls at two and a half turns a second, slows down again
		local t = min(q.t, q.d)
		local function turned(at: number): number
			local slow = max(0, at - (q.d - 0.4))
			return 2.6 * (at - 0.12 * (1 - math.exp(-at / 0.12))) - 2.4 * slow * slow
		end
		local whole = turned(q.d) -- ends facing the way it began
		o.spin = turned(t) / whole * max(1, math.round(whole)) * 360
		o.rY = (0.05 + 0.05 * sin(t * 22)) * q.L
		o.rR, o.rP = 9, 4
		o.fly = 0.6
		feet(q, o, true, 0.12, 0.15, 1, 0.2)
		feet(q, o, false, 0.05, -0.1, 1, 0.2)
		chain(o, "Tail", -13, -14, 3, q.clock * 14)
		o.Tail1P = -40
	end,
	Recover = function(q: Beat, o: Pose)
		local k = 1 - smooth(q.t, q.d * 0.5, q.d)
		local t = q.t
		o.rP = 5 * k * sin(t * 5)
		o.rR = 12 * k * sin(t * 4.1)
		o.rX = 0.12 * k * sin(t * 4.1 + 0.6) * q.L
		o.rY = -0.07 * k * q.L
		head(o, 12 * k * sin(t * 5.3) - 8 * k, 20 * k * sin(t * 2.6), 20 * k * math.cos(t * 4.4))
		o.JawP = -14 * k
	end,
}

-- stagling: gathers the wind in its mane and throws it forward
MOVES.gust = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.16)
		o.rZ = lerp(-0.14 * k, 0.12, go) * q.L
		o.rP = lerp(9 * k, -9, go)
		head(o, lerp(26 * k, -32, go), lerp(20 * k, -10, go))
		chain(o, "Mane", lerp(38 * k, -30, go), 14 * k * (1 - go), 7, q.clock * 12)
		feet(q, o, true, 0.15 * k * (1 - go), 0.05 + 0.1 * go)
		feet(q, o, false, 0, 0)
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.25, 0.6)
		o.rZ, o.rP = 0.12 * k * q.L, -9 * k
		head(o, -32 * k, -10 * k)
		chain(o, "Mane", lerp(8, -48, k), 0, 9, q.clock * 14)
		feet(q, o, true, 0, 0.15 * k)
		pant(q, o, 0.7)
	end,
}

-- bear: stands up to its full height, roars, and the whole weight comes down
MOVES.rear = {
	Windup = function(q: Beat, o: Pose)
		local k = smooth(q.t, 0, q.d * 0.5)
		local fall = 1 - smooth(q.left, 0, 0.17)
		fall *= fall
		rear(q, o, 50 * k * (1 - fall) - 5 * fall + 0.8 * sin(q.clock * 38) * k * (1 - fall), 0.1 * fall)
		feet(q, o, true, lerp(0.16 * k, 0, fall), lerp(0.12 * k, 0.16, fall), k * (1 - fall), 0.08 * k)
		feet(q, o, false, 0, 0)
		local roar = smooth(q.t, q.d * 0.35, q.d * 0.6) * (1 - fall)
		head(o, -18 * k + 14 * roar, 7 * sin(q.clock * 6) * roar)
		o.JawP = -6 - 28 * roar
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.14, 0.7)
		o.rY = (-0.14 * k + 0.025 * sin(q.t * 18) * k) * q.L
		o.rP = -6 * k
		feet(q, o, true, 0, 0.16 * k, 0, 0.08 * k)
		head(o, -20 * k)
		o.JawP = -18 * k
		pant(q, o, 0.6)
	end,
}

MOVES.awaken = MOVES.rear

-- bear: one paw back, then across
MOVES.swipe = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.13)
		o.rYaw = lerp(-17 * k, 20, go)
		o.rR = lerp(-6 * k, 6, go)
		o.rP = lerp(11 * k, 0, go)
		o.rY = 0.02 * k * q.L
		o.rZ = lerp(-0.05 * k, 0.12, go) * q.L
		foot(
			q,
			o,
			"LegFR",
			lerp(0.34 * k, -0.34, go),
			lerp(0.5 * k, 0.3, go),
			lerp(0.2 * k, 0.6, go),
			max(k, go)
		)
		foot(q, o, "LegFL", 0, 0, 0, 0)
		feet(q, o, false, 0, 0)
		head(o, -8 * k, lerp(14 * k, -12, go))
		o.JawP = -24 * k
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.07, 0.4)
		o.rYaw, o.rR, o.rZ = 20 * k, 6 * k, 0.12 * k * q.L
		foot(
			q,
			o,
			"LegFR",
			-0.34 * k,
			0.3 * k * (1 - smooth(q.t, 0.05, 0.3)),
			0.5 * k,
			k * (1 - smooth(q.t, 0.05, 0.3))
		)
		head(o, -10 * k, -12 * k)
		o.JawP = -20 * k
	end,
}

-- Bodies that need their own ---------------------------------------------------------------------------------

local function wings(o: Pose, open: number, sweep: number?)
	o.leftwingR, o.rightwingR = -open, open
	o.leftwingP, o.rightwingP = sweep or 0, sweep or 0
end

local OWL: { [string]: Move } = {
	Swoop = {
		-- hangs in the air with braking beats (from CreatureMotion), eyes on the mark, then folds and falls
		Windup = function(q: Beat, o: Pose)
			local k = smooth(q.t, 0, 0.3)
			local go = 1 - smooth(q.left, 0, 0.14)
			o.rP = lerp(lerp(o.rP or 0, 4, k), -70, go)
			o.headP = lerp(-34 * k, 40, go)
			o.tailP = lerp(-26 * k, 24, go)
			if go > 0 then
				wings(o, lerp(math.abs(o.rightwingR or 90), 40, go), -20 * go)
			end
		end,
		Strike = function(q: Beat, o: Pose)
			local brake = 1 - smooth(q.left, 0.05, 0.3)
			wings(o, lerp(44, 112, brake), lerp(-26, 6, brake))
			o.rP, o.rY, o.rR = lerp(-74, 24, brake), 0, 0
			o.headP, o.headYaw = lerp(46, -10, brake), 0
			o.tailP = lerp(26, -34, brake)
		end,
		Recover = function(q: Beat, o: Pose) -- sits heavily on the air: the moment to hit it
			local k = smooth(q.t, 0, 0.25) * smooth(q.left, 0, 0.3)
			o.rP = lerp(o.rP or 0, 6, k)
			o.headP = lerp(o.headP or 0, -16 + 4 * sin(q.clock * 8), k)
		end,
	},
	Nova = { -- opens its wings wide, holds them, then claps them shut
		Windup = function(q: Beat, o: Pose)
			local k, go = build(q, 0.12)
			wings(o, lerp(62 + 54 * k + 1.5 * sin(q.clock * 50) * k, 20, go), lerp(10 * k, -24, go))
			o.rY = 0.18 * k * (1 - go) * q.L
			o.rP, o.rR = lerp(15 * k, -10, go), 0
			o.headP, o.headYaw = lerp(-14 * k, 8, go), 0
			o.tailP = -20 * k
		end,
		Recover = function(q: Beat, o: Pose)
			local k = settle(q, 0.1, 0.35)
			if k > 0 then
				wings(o, lerp(math.abs(o.rightwingR or 80), 20, k), -24 * k)
				o.rP = lerp(o.rP or 0, -10, k)
			end
		end,
	},
}
OWL.Melee, OWL.Charge, OWL.Slam = OWL.Swoop, OWL.Swoop, OWL.Swoop
OWL.Projectile = OWL.Nova

-- Fills itself up until it is round, then everything goes out of its mouth.
local SPIT: Move = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.09)
		o.rZ = lerp(-0.22 * k, 0.3, go) * q.L
		o.rY = lerp(0.1 * k, 0.05, go) * q.L
		o.rP = lerp(24 * k + 1.2 * sin(q.clock * 40) * k, -15, go)
		o.hatP = lerp(-12 * k, 20, go)
		o.hatU = 0.12 * go * q.L
	end,
	Recover = function(q: Beat, o: Pose)
		local k = settle(q, 0.05, 0.32)
		o.rZ, o.rP = 0.3 * k * q.L, -15 * k
		o.hatP = 20 * k
	end,
}

local FROG: { [string]: Move } = {
	Leap = MOVES.hexhop,
	Slam = MOVES.hexhop,
	Melee = SPIT, -- its tongue
	Projectile = SPIT,
	Beam = SPIT,
	Charge = MOVES.hexhop,
}

local function giant(o: Pose, arm: number, forearm: number, lean: number, headP: number)
	o.ArmLP, o.ArmRP, o.ArmLR, o.ArmRR = arm, arm, -6, 6
	o.ForearmLP, o.ForearmRP = forearm, forearm
	o.rP = lean
	head(o, headP)
end
local GIANT: Move = {
	Windup = function(q: Beat, o: Pose)
		local k, go = build(q, 0.2)
		local creak = sin(q.clock * 38) * k
		giant(
			o,
			lerp(150 * k + creak, 58, go),
			lerp(32 * k, 8, go),
			lerp(9 * k, -16, go),
			lerp(12 * k, 8, go)
		)
		o.JawP = -16 * k
	end,
	Strike = function(_: Beat, o: Pose)
		giant(o, 62, 8, -16, 8)
		o.JawP = -20
	end,
	Recover = function(q: Beat, o: Pose)
		local k, b = smooth(q.t, 0, 0.3) * smooth(q.left, 0, 0.4), sin(q.clock * 2.4)
		giant(o, lerp(58, 20 + 2 * b, k), lerp(8, 26 + 2 * b, k), -15 + 1.5 * b, -14 * k + 2 * b)
		o.rY = -0.09 * k * q.L
	end,
}

-- A stagger or a stun: knocked out of whatever it was doing.
local function dazed(q: Beat, o: Pose)
	local k = smooth(q.t, 0, 0.1) * smooth(q.left, 0, 0.25)
	local t = q.clock
	o.rY = -0.12 * k * q.L
	o.rR = (o.rR or 0) + 5 * k * sin(t * 3.4)
	o.rP = (o.rP or 0) - 3 * k
	o.rX = 0.06 * k * sin(t * 3.4 + 0.7) * q.L
	head(o, -24 * k, 14 * k * sin(t * 2.7), 10 * k * sin(t * 3.4 + 1))
	o.headP, o.headR = -24 * k, 14 * k * sin(t * 3.4)
	o.hatR = 10 * k * sin(t * 3.4 + 1)
	o.EarsP = 30 * k
end

-- Writes the attack over a finished pose. Keys a move doesn't name keep what the creature was doing.
function CreatureAttacks.lay(m: Mind, style: string, b: Body, up: number, out: Pose)
	local state = m.state
	local attack = m.attack
	local d = m.seconds or (if state == "Windup" then 0.35 elseif state == "Strike" then 0.4 else 0.35)
	local q: Beat = {
		t = m.since,
		d = d,
		left = max(0, d - m.since),
		clock = m.clock,
		L = b.size,
		b = b,
		up = up,
		speed = m.speed,
		side = m.dashSide,
	}
	if not attack then
		if state == "Recover" then
			dazed(q, out)
		end
		return
	end
	local move: Move?
	if b.names.ArmL then
		move = GIANT
	elseif style == "owl" then
		move = OWL[attack] or OWL.Nova
	elseif style == "frog" then
		move = (m.move and MOVES[m.move]) or FROG[attack] or KINDS[attack]
	else
		move = (m.move and MOVES[m.move])
			or (if attack == "Melee" then MELEE[style] else nil)
			or KINDS[attack]
			or KINDS.Melee
	end
	if not move then
		return
	end
	local part = if state == "Windup"
		then move.Windup
		elseif state == "Strike" then move.Strike
		else move.Recover
	if part then
		part(q, out)
	end
end

return CreatureAttacks
