--!strict
-- Swimming: a front crawl on the surface, a breaststroke under water (diving and rising), and treading water.
-- The engine lays the whole body flat in the direction it swims, so here "up" (y) is the way ahead and "forward" (z)
-- points down to the lake bed. Pure; PlayerMotion lays the pose over everything else. Keys: see PlayerRig.

local Pose = require(script.Parent.Pose)

type Pose = Pose.Pose
type Key = { number } -- when (0..1), then the values

export type Swim = {
	weight: number, -- 0 out of the water .. 1 swimming
	go: number, -- 0 treading water .. 1 on the way
	under: number, -- 0 surface .. 1 under water
	phase: number,
	clock: number,
}

local SwimMotion = {}

local TAU = math.pi * 2
local sin, cos = math.sin, math.cos
local lerp, smooth, follow = Pose.lerp, Pose.smooth, Pose.follow

-- A closed curve through the keys, smooth everywhere.
local function cycle(keys: { Key }, phase: number, n: number): number
	local count = #keys
	local p = phase % 1
	local i = count
	for k = 1, count do
		if keys[k][1] <= p then
			i = k
		end
	end
	local function at(k: number): (number, number)
		local turns = math.floor((k - 1) / count)
		local key = keys[(k - 1) % count + 1]
		return key[1] + turns, key[n + 1]
	end
	if p < keys[1][1] then
		p += 1
	end
	local t0, v0 = at(i - 1)
	local t1, v1 = at(i)
	local t2, v2 = at(i + 1)
	local t3, v3 = at(i + 2)
	local span = t2 - t1
	local m1 = (v2 - v0) / (t2 - t0) * span
	local m2 = (v3 - v1) / (t3 - t1) * span
	local s = (p - t1) / span
	local s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * v1 + (s3 - 2 * s2 + s) * m1 + (3 * s2 - 2 * s3) * v2 + (s3 - s2) * m2
end
SwimMotion.cycle = cycle

-- when, x outward, y ahead, z down, elbow lift
local CRAWL_ARM: { Key } = {
	{ 0, 0.0, 1.72, 0.3, 0.5 }, -- slides in ahead
	{ 0.15, 0.1, 1.4, 0.95, 0.7 }, -- takes hold of the water
	{ 0.33, -0.1, 0.15, 1.35, 0.6 }, -- pulls under the chest
	{ 0.5, 0.05, -1.2, 0.7, 0.3 },
	{ 0.61, 0.3, -1.35, -0.15, 0.9 }, -- leaves it beside the hip
	{ 0.77, 0.4, 0.1, -0.85, 1.3 }, -- comes over with a high elbow
	{ 0.91, 0.45, 1.3, -0.3, 1.1 },
}
local BREAST_ARM: { Key } = {
	{ 0, -0.4, 1.78, 0.2, 0.3 }, -- glides
	{ 0.24, -0.35, 1.76, 0.2, 0.3 },
	{ 0.4, 0.7, 1.15, 0.4, 0.6 }, -- sweeps out
	{ 0.54, 0.35, -0.05, 0.85, 0.5 }, -- and in under the chest
	{ 0.67, -0.3, 0.25, 0.9, 0.2 },
	{ 0.82, -0.42, 1.25, 0.5, 0.2 }, -- shoots ahead
}
-- when, x outward, y drawn up, z towards the belly, toe pitch
local BREAST_LEG: { Key } = {
	{ 0, -0.08, -0.02, -0.05, -66 },
	{ 0.36, -0.06, 0.02, -0.08, -64 },
	{ 0.54, 0.12, 0.5, -0.3, -50 }, -- heels come up
	{ 0.67, 0.35, 1.0, -0.45, -22 },
	{ 0.8, 0.8, 0.5, -0.2, -24 }, -- kicks round
	{ 0.91, 0.35, 0.05, -0.05, -56 },
}

function SwimMotion.new(seed: number?): Swim
	return { weight = 0, go = 0, under = 0, phase = 0, clock = (seed or 0) % 100 }
end

local RIDE = 0.85 -- how much higher the crawl lies than the engine floats the body, or the water hides all of it

local ARMS, FEET = { "L", "R" }, { "Lf", "Rf" }

local function crawl(p: number, out: Pose)
	local roll = cos((p - 0.04) * TAU) -- + = the right arm is ahead, its shoulder rolls down
	out.hipX, out.hipY, out.hipZ = 0, 0, -RIDE
	out.hipP, out.hipYaw, out.hipR = 2, 10 * roll, 0
	out.cP, out.cYaw, out.cR = 5, 24 * roll, 3 * sin(p * TAU)
	out.nP, out.nYaw, out.nR = 36, 8 * roll, 0
	for n = 1, 2 do
		local o = if n == 1 then -1 else 1
		local arm = p + (if n == 1 then 0.5 else 0)
		local s, f = ARMS[n], FEET[n]
		out[s .. "x"] = o * cycle(CRAWL_ARM, arm, 1)
		out[s .. "y"] = cycle(CRAWL_ARM, arm, 2)
		out[s .. "z"] = cycle(CRAWL_ARM, arm, 3)
		out[s .. "k"] = cycle(CRAWL_ARM, arm, 4)
		-- three kicks to an arm, loose in the knee on the way up
		local kick = p * 3 + (if n == 1 then 0.5 else 0)
		local swing = sin(kick * TAU)
		out[f .. "X"] = -o * 0.1
		out[f .. "Y"] = 0.02 + 0.13 * math.max(0, sin((kick + 0.12) * TAU + math.pi))
		out[f .. "Z"] = -0.05 - RIDE + 0.36 * swing
		out[f .. "P"] = -66 + 10 * cos(kick * TAU)
		out[f .. "Yaw"] = o * 6
	end
end

local function breast(p: number, out: Pose)
	local pull = math.max(0, sin((p - 0.3) / 0.5 * math.pi)) * (if p > 0.3 and p < 0.8 then 1 else 0)
	out.hipX, out.hipY, out.hipZ = 0, 0, 0
	out.hipP, out.hipYaw, out.hipR = -3 - 5 * pull, 0, 0
	out.cP, out.cYaw, out.cR = 2 + 13 * pull, 0, 0
	out.nP, out.nYaw, out.nR = 16 + 22 * pull, 0, 0
	for n = 1, 2 do
		local o = if n == 1 then -1 else 1
		local s, f = ARMS[n], FEET[n]
		out[s .. "x"] = o * cycle(BREAST_ARM, p, 1)
		out[s .. "y"] = cycle(BREAST_ARM, p, 2)
		out[s .. "z"] = cycle(BREAST_ARM, p, 3)
		out[s .. "k"] = cycle(BREAST_ARM, p, 4)
		out[f .. "X"] = o * cycle(BREAST_LEG, p, 1)
		out[f .. "Y"] = cycle(BREAST_LEG, p, 2)
		out[f .. "Z"] = cycle(BREAST_LEG, p, 3)
		out[f .. "P"] = cycle(BREAST_LEG, p, 4)
		out[f .. "Yaw"] = -o * 24 * math.max(0, cycle(BREAST_LEG, p, 1))
	end
end

local function tread(t: number, out: Pose)
	local slow = sin(t * 1.5)
	out.hipX, out.hipY, out.hipZ = 0.05 * sin(t * 1.1), 0.05 * slow, 0
	out.hipP, out.hipYaw, out.hipR = -7, 4 * sin(t * 1.1), 0
	out.cP, out.cYaw, out.cR = -4 + 1.5 * slow, -3 * sin(t * 1.1), 2 * sin(t * 1.1)
	out.nP, out.nYaw, out.nR = 4, 5 * sin(t * 0.6), 0
	for n = 1, 2 do
		local o = if n == 1 then -1 else 1
		local s, f = ARMS[n], FEET[n]
		-- hands scull flat eights, legs take turns
		local a = t * 3.4 + (if n == 1 then 0.5 else 0)
		out[s .. "x"] = o * (0.5 + 0.32 * sin(a))
		out[s .. "y"] = -0.62 + 0.1 * sin(a * 2)
		out[s .. "z"] = 0.62 + 0.14 * cos(a)
		out[s .. "k"] = 0.55
		local b = t * 4.2 + (if n == 1 then math.pi else 0)
		out[f .. "X"] = o * (0.16 + 0.14 * cos(b))
		out[f .. "Y"] = 0.38 + 0.3 * sin(b)
		out[f .. "Z"] = -0.05 + 0.34 * cos(b)
		out[f .. "P"] = -30 - 16 * sin(b)
		out[f .. "Yaw"] = -o * 10
	end
end

local a: Pose, b: Pose, c: Pose, d: Pose = {}, {}, {}, {}

-- `speed` in studs/s, `flat` 0 upright .. 1 lying in the water, `burst` 0..1 = how much of a dash shows.
function SwimMotion.update(
	m: Swim,
	on: boolean,
	speed: number,
	flat: number,
	under: boolean,
	burst: number,
	dt: number,
	out: Pose
)
	m.weight = lerp(m.weight, if on then 1 else 0, follow(if on then 9 else 16, dt))
	if m.weight < 0.002 then
		m.weight = 0
		return
	end
	m.clock += dt
	if on then
		local going = math.max(smooth(speed, 1.5, 6), smooth(flat, 0.2, 0.7))
		m.go = lerp(m.go, going, follow(8, dt))
		m.under = lerp(m.under, if under then 1 else 0, follow(5, dt))
		m.phase = (m.phase + (0.5 + 0.045 * math.min(speed, 16)) * dt * m.go) % 1
	end
	crawl(m.phase, a)
	breast(m.phase, b)
	Pose.mix(a, b, m.under, c)
	if burst > 0 then -- a dash: long and narrow, arms ahead
		breast(0.1, b)
		Pose.lay(c, b, burst)
	end
	tread(m.clock, a)
	Pose.mix(a, c, m.go, d)
	for _, s in ARMS do
		d[s .. "W"], d[s .. "P"], d[s .. "R"] = 0, 30, 0
	end
	Pose.lay(out, d, m.weight)
end

return SwimMotion
