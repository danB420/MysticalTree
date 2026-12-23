--!strict
-- A pose is a flat table of numbers ("hipY", "RP", "LegFL_F" ...). Flat numbers make layering simple: any two poses
-- can be mixed at any weight, a swing can turn further than half a circle, and a key a pose doesn't mention keeps
-- the value of the layer below. Shared by the player animations and the creature animations.

export type Pose = { [string]: number }
export type Ease = "linear" | "in" | "out" | "inout" | "snap"

local Pose = {}

function Pose.smooth(a: number, lo: number?, hi: number?): number
	local from, to = lo or 0, hi or 1
	local t = math.clamp((a - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

function Pose.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Pose.ease(kind: Ease?, t: number): number
	if kind == "in" then
		return t * t
	elseif kind == "out" then
		return 1 - (1 - t) * (1 - t)
	elseif kind == "snap" then -- leaves fast, arrives softly: a blow
		return 1 - (1 - t) ^ 3
	elseif kind == "linear" then
		return t
	end
	return t * t * (3 - 2 * t)
end

-- Frame-rate independent approach: how much of the way to go in dt at `rate` per second.
function Pose.follow(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- Lays `over` onto `base` in place. Keys that `over` doesn't have stay as they are.
function Pose.lay(base: Pose, over: Pose, weight: number)
	if weight <= 0 then
		return
	end
	for k, v in over do
		local b = base[k] or 0
		base[k] = b + (v - b) * weight
	end
end

-- Mixes two complete poses into `out`: a key only one of them has counts as 0 in the other.
function Pose.mix(a: Pose, b: Pose, t: number, out: Pose)
	table.clear(out)
	for k, v in a do
		out[k] = v + ((b[k] or 0) - v) * t
	end
	for k, v in b do
		if a[k] == nil then
			out[k] = v * t
		end
	end
end

function Pose.copy(from: Pose, into: Pose)
	table.clear(into)
	for k, v in from do
		into[k] = v
	end
end

-- Where a foot is in its step. `phase` 0..1 starts when the foot lands; it stays on the ground for `duty` of the
-- cycle. Returns the way forward (in strides: multiply by the stride length) and the lift 0..1.
-- On the ground the foot goes back at exactly the speed the body goes forward, so it never slides.
function Pose.step(phase: number, duty: number): (number, number)
	local p = phase % 1
	local half = duty * 0.5
	if p < duty then
		return half - p, 0
	end
	local s = (p - duty) / (1 - duty)
	local s2, s3 = s * s, s * s * s
	local m = -(1 - duty) * 0.8 -- leaves and lands moving with the ground
	local forward = -half * (2 * s3 - 3 * s2 + 1)
		+ half * (3 * s2 - 2 * s3)
		+ m * (s3 - 2 * s2 + s)
		+ m * (s3 - s2)
	return forward, math.sin(math.pi * s ^ 0.8)
end

return Pose
