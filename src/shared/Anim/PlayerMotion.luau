--!strict
-- How a player's body moves: standing, walking, sprinting, turning, jumping, falling, landing and dashing.
-- Pure: PlayerMotion.update(mind, input, dt, out) writes a pose (keys in PlayerRig). Weapon stances and attacks are
-- laid on top by Controllers/WeaponAnim with the data in WeaponSets.
-- Steps are driven by the distance really covered, not by a clock: the feet stay planted at any speed, slowed,
-- hasted or walking backwards.

local Pose = require(script.Parent.Pose)
local SwimMotion = require(script.Parent.SwimMotion)

type Pose = Pose.Pose

export type Input = {
	right: number, -- velocity in the character's own axes, studs/s
	forward: number,
	up: number,
	yawRate: number, -- radians/s, + = turning left
	grounded: boolean,
	swim: boolean?, -- in the water, with the engine's swim controller at work
	speed: number?, -- while swimming: studs/s in any direction,
	flat: number?, -- 0 upright .. 1 lying in the water,
	under: boolean?, -- and whether that is below the surface
}

export type Mind = {
	phase: number, -- 0..1, the left foot lands at 0
	right: number, -- smoothed velocity
	forward: number,
	leanX: number, -- body lean from speeding up, braking and turning (degrees)
	leanZ: number,
	turn: number,
	moving: number, -- 0 standing .. 1 travelling
	air: number, -- 0 on the ground .. 1 in the air
	airTime: number,
	fallSpeed: number,
	squash: number, -- landing spring
	squashV: number,
	clock: number,
	shuffle: number, -- turning on the spot: small steps
	dashAt: number, -- seconds since the dash began (large = none)
	dashRight: number,
	dashForward: number,
	sprint: number, -- 0..1, how much of a sprint this is (weapon stances read it)
	lead: number, -- which foot jumps
	steps: number, -- feet put down so far, for the sound of it
	swim: SwimMotion.Swim,
}

local PlayerMotion = {}

local sin, cos, clamp, abs = math.sin, math.cos, math.clamp, math.abs
local TAU = math.pi * 2
local smooth, lerp, follow = Pose.smooth, Pose.lerp, Pose.follow

PlayerMotion.WalkSpeed = 16
PlayerMotion.SprintSpeed = 23
PlayerMotion.DashSeconds = 0.2
local DASH_END = 0.46 -- the slide out of it included

function PlayerMotion.new(seed: number?): Mind
	return {
		phase = 0,
		right = 0,
		forward = 0,
		leanX = 0,
		leanZ = 0,
		turn = 0,
		moving = 0,
		air = 0,
		airTime = 0,
		fallSpeed = 0,
		squash = 0,
		squashV = 0,
		clock = (seed or 0) % 100,
		shuffle = 0,
		dashAt = math.huge,
		dashRight = 0,
		dashForward = 1,
		sprint = 0,
		lead = 1,
		steps = 0,
		swim = SwimMotion.new(seed),
	}
end

-- Steps per second (both feet = one stride) and the share of the stride a foot is on the ground.
function PlayerMotion.cadence(speed: number): (number, number)
	local s = math.max(speed, 0.5)
	local strides = 1.72 * (s / 16) ^ 0.5
	-- a leg only reaches about a stud either way: the faster, the longer both feet are off the ground
	local duty = math.min(0.62, 2.05 * strides / s)
	return strides, duty
end

-- Starts a dash towards a direction in the character's own axes.
function PlayerMotion.dash(m: Mind, right: number, forward: number)
	local len = math.max(math.sqrt(right * right + forward * forward), 1e-3)
	m.dashAt, m.dashRight, m.dashForward = 0, right / len, forward / len
end

-- 0..1: how much of a dash shows right now.
function PlayerMotion.dashing(m: Mind): number
	return smooth(m.dashAt, 0, 0.045) * (1 - smooth(m.dashAt, 0.17, 0.3))
end

local function footPitch(p: number, duty: number): number
	if p < duty then
		local s = p / duty
		return lerp(9, 0, smooth(s, 0, 0.35)) - 34 * smooth(s, 0.55, 1)
	end
	local s = (p - duty) / (1 - duty)
	return lerp(lerp(-34, -58, smooth(s, 0, 0.25)), 9, smooth(s, 0.25, 0.95))
end

local SIDES = { "Lf", "Rf" }

function PlayerMotion.update(m: Mind, i: Input, dt: number, out: Pose): Pose
	dt = clamp(dt, 1 / 1000, 1 / 10)
	table.clear(out)
	m.clock += dt
	local t = m.clock
	m.dashAt += dt
	local dashing = m.dashAt < PlayerMotion.DashSeconds
	local wet = i.swim == true
	local grounded = i.grounded or wet -- no steps, no falling and no landing in the water
	if wet then
		m.airTime, m.fallSpeed = 0, 0
	end

	-- velocity and what it does to the body
	local k = follow(18, dt)
	local pr, pf = m.right, m.forward
	if not dashing then
		m.right = lerp(m.right, if wet then 0 else i.right, k)
		m.forward = lerp(m.forward, if wet then 0 else i.forward, k)
	end
	local speed = math.sqrt(m.right * m.right + m.forward * m.forward)
	local accelF, accelR = (m.forward - pf) / dt, (m.right - pr) / dt
	m.turn = lerp(m.turn, clamp(i.yawRate, -8, 8), follow(10, dt))
	m.leanX = lerp(m.leanX, clamp(accelF * 0.13, -13, 11), follow(9, dt))
	m.leanZ = lerp(m.leanZ, clamp(accelR * 0.09 - m.turn * speed * 0.055, -12, 12), follow(8, dt))
	m.moving = lerp(m.moving, smooth(speed, 0.4, 4), follow(if speed > 1 then 14 else 9, dt))
	m.sprint =
		lerp(m.sprint, smooth(speed, PlayerMotion.WalkSpeed * 1.08, PlayerMotion.SprintSpeed), follow(7, dt))

	-- air and landing
	if grounded then
		if m.airTime > 0.12 then
			m.squashV -= clamp(1.6 + m.fallSpeed * 0.055, 1.6, 6.5)
		end
		m.airTime, m.fallSpeed = 0, 0
	else
		if m.airTime == 0 then
			m.lead = if m.phase < 0.5 then 1 else 2
		end
		m.airTime += dt
		m.fallSpeed = math.max(m.fallSpeed, -i.up)
	end
	m.air = lerp(m.air, if grounded then 0 else 1, follow(if grounded then 22 else 16, dt))
	m.squashV += (-m.squash * 190 - m.squashV * 19) * dt
	m.squash = clamp(m.squash + m.squashV * dt, -0.75, 0.2)

	local mv, sp, air = m.moving, m.sprint, m.air
	local ground = 1 - air
	local slow = 1 - smooth(speed, 5, 14) -- a stroll rather than a run

	-- steps
	local strides, duty = PlayerMotion.cadence(speed)
	local stride = speed / strides
	local before = math.floor(m.phase * 2)
	m.phase = (m.phase + strides * dt * mv * ground) % 1
	if mv > 0.3 and math.floor(m.phase * 2) ~= before then
		m.steps += 1
	end
	m.shuffle = lerp(m.shuffle, if mv < 0.3 then smooth(abs(m.turn), 0.8, 4) else 0, follow(10, dt))
	if mv < 0.3 then
		m.phase = (m.phase + 1.7 * m.shuffle * dt) % 1
	end
	local a = m.phase
	local dirF, dirR = 1, 0
	if speed > 0.3 then
		dirF, dirR = m.forward / speed, m.right / speed
	end
	-- the hips turn towards a sideways walk, the chest keeps facing ahead
	local side = clamp(
		math.deg(math.atan2(-dirR, math.max(abs(dirF), 0.001))) * (if dirF < -0.2 then -1 else 1),
		-48,
		48
	) * mv

	local breath = sin(t * 1.7)
	local sway = sin(t * 0.83)
	local still = (1 - mv) * ground

	-- standing: weight on one leg, a slow breath, now and then a shift
	local shift = sin(t * 0.31) * 0.05
	out.hipX = shift * still
	out.hipY = (-0.075 + 0.018 * breath) * still
	out.hipZ = 0
	out.hipP, out.hipYaw, out.hipR = 0, 3 * still, 1.2 * shift * 20 * still
	out.cP, out.cYaw, out.cR = (0.8 * breath) * still, 0, -0.6 * sway * still
	out.nP, out.nYaw, out.nR = (-0.5 * breath) * still, 4 * sway * still, 0
	out.LfX, out.LfZ, out.LfYaw = -0.1 * still, 0.12 * still, 9 * still
	out.RfX, out.RfZ, out.RfYaw = 0.1 * still, -0.12 * still, -12 * still
	out.LfY, out.LfP, out.RfY, out.RfP = 0, 0, 0, 0

	-- arms: hanging, or swinging against the legs
	local bend = lerp(0.35, 1, smooth(speed, 5, 15)) -- elbows close up with speed
	for n = 1, 2 do
		local s = if n == 1 then "L" else "R"
		local o = if n == 1 then -1 else 1
		-- the right hand is in front when the left foot is
		local w = cos((a + (if n == 1 then 0.5 else 0)) * TAU)
		local front, back = math.max(w, 0), math.max(-w, 0)
		local reachF = lerp(0.62, 0.95 + 0.15 * sp, bend)
		local z = front * reachF - back * lerp(0.5, 0.78 + 0.12 * sp, bend)
		local y = lerp(-1.66, -1.06, bend)
			+ front * lerp(0.12, 0.62 + 0.15 * sp, bend)
			- back * lerp(0, 0.1, bend)
		local x = o * (0.05 - 0.42 * front * bend + 0.12 * back)
		out[s .. "x"] = lerp(o * 0.08, x, mv)
		out[s .. "y"] = lerp(-1.74 - 0.01 * breath, y, mv)
		out[s .. "z"] = lerp(0.12, z, mv)
		out[s .. "W"] = o * -8 * front * mv
		out[s .. "P"] = lerp(8, lerp(20, 62, bend) + 26 * front - 40 * back, mv)
		out[s .. "R"] = 0
		out[s .. "k"] = 0.12
	end

	if mv > 0.001 then
		local lift = lerp(lerp(0.3, 0.78, smooth(speed, 5, 16)), 0.98, sp)
		local f1 = 0
		for n = 1, 2 do
			local key = SIDES[n]
			local ph = (a + (if n == 2 then 0.5 else 0)) % 1
			local f, up = Pose.step(ph, duty)
			local along = f * stride - 0.12 * bend
			-- both feet run closer to one line than they stand
			local inward = (if n == 1 then 0.14 else -0.14) * lerp(0.6, 1, bend)
			out[key .. "X"] = lerp(out[key .. "X"], along * dirR + inward * abs(dirF), mv)
			out[key .. "Z"] = lerp(out[key .. "Z"], along * dirF, mv)
			out[key .. "Y"] = up * lift * mv
			out[key .. "P"] = footPitch(ph, duty)
				* lerp(0.55, 1, bend)
				* (if dirF < -0.3 then -0.35 else 1)
				* mv
			out[key .. "Yaw"] = lerp(out[key .. "Yaw"], side * 0.9, mv)
			if n == 1 then
				f1 = cos(a * TAU)
			end
		end
		-- lowest in the middle of a stance, highest between two steps
		local bob = -cos((a - duty * 0.5) * TAU * 2)
		local height = lerp(lerp(0.06, 0.15, bend), 0.19, sp)
		out.hipY += (lerp(-0.1, -0.2, bend) - 0.05 * sp + height * bob) * mv
		out.hipZ += 0.1 * bend * mv
		out.hipYaw += (-9 * f1 * dirF * lerp(0.6, 1, bend) + side) * mv
		out.hipR += 3 * sin((a - duty * 0.5) * TAU + math.pi / 2) * mv
		out.hipX += 0.05 * cos((a - duty * 0.5) * TAU) * -1 * mv
		local lean = -(lerp(2, 9, bend) + 8 * sp) * (if dirF > 0.2 then dirF else dirF * 0.4) * mv
		out.hipP += lean * 0.5
		out.cP += lean + 1.6 * bob * mv
		out.cYaw += (9 + 3 * sp) * f1 * dirF * lerp(0.6, 1, bend) * mv + side * 0.15
		out.nP += lean * 0.25 - 1 * bob * mv
		out.cR += -1.5 * sin((a - duty * 0.5) * TAU + math.pi / 2) * mv
		if slow > 0 then
			out.hipP += 0.5 * lean * slow
		end
	end

	if m.shuffle > 0.01 then
		for n = 1, 2 do
			local ph = (a + (if n == 2 then 0.5 else 0)) % 1
			out[SIDES[n] .. "Y"] += 0.28 * math.max(0, sin(ph * TAU)) * m.shuffle
		end
		out.hipYaw += clamp(m.turn * 5, -16, 16) * m.shuffle
		out.nYaw += clamp(m.turn * 5, -20, 20) * m.shuffle
	end

	-- weight: leans into a start and a turn, sits back into a stop
	out.hipP -= m.leanX * 0.7 * ground
	out.cP -= m.leanX * 0.9 * ground
	out.hipZ += -m.leanX * 0.012 * ground
	out.hipR -= m.leanZ * 0.6 * ground
	out.cR -= m.leanZ * ground
	out.hipY += m.squash
	out.cP += m.squash * 20
	out.nP -= m.squash * 8
	for n = 1, 2 do
		local s = if n == 1 then "L" else "R"
		out[s .. "y"] += -m.squash * 0.55
		out[s .. "x"] += (if n == 1 then 1 else -1) * m.squash * 0.35
	end

	-- in the air: one knee up on the way up, legs reaching for the ground on the way down
	if air > 0.001 then
		local rise = smooth(i.up, -14, 26)
		local float = sin(t * 5.2)
		local jump: Pose = {
			hipY = 0.05,
			hipP = lerp(-2, -7, rise),
			cP = lerp(3, -9, rise),
			nP = lerp(-9, 4, rise),
			LfZ = 0,
			RfZ = 0,
			LfYaw = 6,
			RfYaw = -6,
			LfX = -0.12,
			RfX = 0.12,
		}
		local lead, trail = SIDES[m.lead], SIDES[3 - m.lead]
		jump[lead .. "Y"] = lerp(0.22, 0.92, rise)
		jump[lead .. "Z"] = lerp(0.42, 0.62, rise)
		jump[lead .. "P"] = lerp(6, -14, rise)
		jump[trail .. "Y"] = lerp(0.3, 0.18, rise)
		jump[trail .. "Z"] = lerp(-0.42, -0.72, rise)
		jump[trail .. "P"] = lerp(-28, -52, rise)
		for n = 1, 2 do
			local s = if n == 1 then "L" else "R"
			local o = if n == 1 then -1 else 1
			local opposite = (n == m.lead) == false
			jump[s .. "x"] = o * lerp(0.7, 0.12, rise)
			jump[s .. "y"] = lerp(-0.42 + 0.06 * float * o, if opposite then -0.35 else -1.1, rise)
			jump[s .. "z"] = lerp(0.2, if opposite then 0.95 else -0.45, rise)
			jump[s .. "P"] = lerp(40, if opposite then 80 else 10, rise)
			jump[s .. "W"] = lerp(-o * 40, 0, rise)
			jump[s .. "k"] = 0.5
		end
		Pose.lay(out, jump, air)
	end

	-- dash: thrown flat into the direction, limbs trailing, then a short slide onto the front foot
	if m.dashAt < DASH_END and not wet then
		local burst = smooth(m.dashAt, 0, 0.045) * (1 - smooth(m.dashAt, 0.17, 0.27))
		local slide = smooth(m.dashAt, 0.15, 0.24) * (1 - smooth(m.dashAt, 0.27, DASH_END))
		local df, dr = m.dashForward, m.dashRight
		if burst > 0 then
			Pose.lay(out, {
				hipX = dr * 0.35,
				hipY = -0.42,
				hipZ = df * 0.35,
				hipP = -34 * df,
				hipR = -26 * dr,
				hipYaw = -30 * dr,
				cP = -44 * df,
				cR = -30 * dr,
				cYaw = -14 * dr,
				nP = -8 * df,
				LfX = -dr * 0.7 - 0.05,
				LfZ = 0.75 * df + 0.1 * abs(dr),
				LfY = 0.3,
				LfP = -20,
				RfX = -dr * 1.1 + 0.05,
				RfZ = -1.25 * df - 0.25 * abs(dr),
				RfY = 0.42,
				RfP = -62,
				Lx = -0.3 - 0.4 * dr,
				Ly = -0.75,
				Lz = -0.95 * df,
				LP = -30,
				Rx = 0.3 - 0.4 * dr,
				Ry = -0.75,
				Rz = -1.05 * df,
				RP = -38,
				Lk = 0.3,
				Rk = 0.3,
			}, burst)
		end
		if slide > 0 then
			Pose.lay(out, {
				hipY = -0.52,
				hipZ = -0.28 * df,
				hipX = -0.25 * dr,
				hipP = 9 * df,
				hipR = 9 * dr,
				cP = -10 * df,
				cR = 5 * dr,
				LfZ = 0.85 * df,
				LfX = 0.55 * dr - 0.1,
				LfP = 10 * df,
				LfY = 0,
				RfZ = -0.75 * df,
				RfX = -0.75 * dr + 0.1,
				RfP = -34,
				RfY = 0,
			}, slide * ground)
		end
	end

	local rush = if m.dashAt < DASH_END
		then smooth(m.dashAt, 0, 0.06) * (1 - smooth(m.dashAt, 0.25, DASH_END))
		else 0
	SwimMotion.update(m.swim, wet, i.speed or 0, i.flat or 0, i.under == true, rush, dt, out)
	return out
end

return PlayerMotion
