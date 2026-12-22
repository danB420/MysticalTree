--!strict
-- Procedural locomotion for segmented creature meshes (no skeleton).
-- A creature model is a "body" part with Motor6D joints to its moving segments (built by tools/worldgen/CreatureRig).
-- Body space: forward -Z, up +Y, right +X (2026-12-22 models, tools/worldgen/ForestCreatures). Each style returns
-- joint transforms; +angle about X lifts the nose or swings a foot forward. Pure functions of (state, t): no
-- instances touched here.

local CreatureMotion = {}

export type Pose = {
	joints: { [string]: CFrame },
	body: CFrame, -- offset applied to the body relative to its root
	travel: number, -- 0..1 share of forward speed to apply this frame (frog only moves while airborne)
}

local rad = math.rad
local sin = math.sin
local cos = math.cos
local TAU = 2 * math.pi

local function wings(angle: number): { [string]: CFrame }
	-- wings hang down from the shoulder; positive angle swings both outward/up (mirrored)
	return {
		leftwing = CFrame.Angles(0, 0, -angle),
		rightwing = CFrame.Angles(0, 0, angle),
	}
end

-- Owl: "Perch" (idle, head turns), "Fly" (flapping), "Glide" (wings held out), "Land" (braking flaps, body upright).
-- Never hops: on the ground it stands; it only travels in the air.
function CreatureMotion.owl(state: string, t: number): Pose
	local j: { [string]: CFrame }
	local body = CFrame.identity
	if state == "Fly" then
		local s = sin(t * TAU * 2.6)
		j = wings(rad(65 + 50 * s))
		-- flapping lifts the body on the downstroke
		body = CFrame.new(0, -0.25 * s, 0) * CFrame.Angles(rad(-55), 0, 0)
		j.tail = CFrame.Angles(rad(25 + 6 * s), 0, 0)
		j.head = CFrame.Angles(rad(40), 0, 0)
	elseif state == "Glide" then
		local s = sin(t * TAU * 0.4)
		j = wings(rad(88 + 4 * s))
		body = CFrame.Angles(rad(-58), 0, rad(6 * s))
		j.tail = CFrame.Angles(rad(28), 0, 0)
		j.head = CFrame.Angles(rad(42), 0, 0)
	elseif state == "Land" then
		local s = sin(t * TAU * 3.4)
		j = wings(rad(80 + 40 * s))
		body = CFrame.Angles(rad(-15), 0, 0)
		j.tail = CFrame.Angles(rad(-10), 0, 0)
		j.head = CFrame.Angles(rad(10), 0, 0)
	else -- Perch
		local turn = sin(t * 0.7) * sin(t * 0.23)
		j = wings(rad(2 + 2 * sin(t * 1.3)))
		body = CFrame.new(0, 0.03 * sin(t * 1.3), 0)
		j.head = CFrame.Angles(0, rad(70 * math.clamp(turn * 2, -1, 1)), 0)
		j.tail = CFrame.Angles(rad(2 * sin(t * 1.1)), 0, 0)
	end
	return { joints = j, body = body, travel = if state == "Perch" then 0 else 1 }
end

-- Frog: every move is a hop. "Idle" breathes; "Hop" cycles crouch -> leap (legs kick back) -> land.
CreatureMotion.FROG_HOP_PERIOD = 0.85
CreatureMotion.FROG_HOP_HEIGHT = 2.2
function CreatureMotion.frog(state: string, t: number): Pose
	if state ~= "Hop" then
		local b = sin(t * 2.2)
		return {
			joints = {
				hat = CFrame.Angles(rad(1.5 * b), 0, 0),
				frontlegs = CFrame.identity,
				backlegs = CFrame.identity,
			},
			body = CFrame.new(0, 0.03 * b, 0) * CFrame.Angles(rad(1 * b), 0, 0),
			travel = 0,
		}
	end
	local p = (t % CreatureMotion.FROG_HOP_PERIOD) / CreatureMotion.FROG_HOP_PERIOD
	local CROUCH, AIR_END = 0.22, 0.78
	local y, pitch, back, front, hat, travel = 0, 0, 0, 0, 0, 0
	if p < CROUCH then -- squash down, nose up a touch
		local k = sin(p / CROUCH * math.pi * 0.5)
		y, pitch, back, front, hat = -0.25 * k, 8 * k, 10 * k, -5 * k, -4 * k
	elseif p < AIR_END then -- airborne: parabola, hind legs kick back then tuck
		local a = (p - CROUCH) / (AIR_END - CROUCH)
		y = CreatureMotion.FROG_HOP_HEIGHT * 4 * a * (1 - a)
		pitch = 22 * (1 - a) - 14 * a
		back = -75 * sin(math.min(a * 1.6, 1) * math.pi * 0.5) * (1 - a * 0.6)
		front = 35 * sin(a * math.pi)
		hat = -14 * cos(a * math.pi)
		travel = 1
	else -- landing squash
		local k = sin((p - AIR_END) / (1 - AIR_END) * math.pi)
		y, pitch, back, front, hat = -0.2 * k, -6 * k, 0, -8 * k, 8 * k
	end
	return {
		joints = {
			hat = CFrame.Angles(rad(hat), 0, 0),
			frontlegs = CFrame.Angles(rad(front), 0, 0),
			backlegs = CFrame.Angles(rad(back), 0, 0),
		},
		body = CFrame.new(0, y, 0) * CFrame.Angles(rad(pitch), 0, 0),
		travel = travel,
	}
end

-- Star Deer (body space forward -Z; +angle about X swings a foot forward / lifts the nose).
-- Joints: Root (HRP -> Body, bob/pitch), LegFL/LegFR/LegHL/LegHR. `speed` in studs/s picks walk or bound.
CreatureMotion.DEER_RUN_SPEED = 12
-- Looking around: slow head turns, and now and then a dip to graze (`dip` degrees).
local function look(t: number, dip: number): CFrame
	local g = math.clamp(sin(t * 0.31) * 3 - 1.7, 0, 1)
	g = g * g * (3 - 2 * g)
	return CFrame.Angles(rad(-dip * g + 2 * sin(t * 1.3)), rad(26 * sin(t * 0.47) * (1 - g)), 0)
end
local DEER_WALK_PHASE = { LegHL = 0, LegFL = 0.25, LegHR = 0.5, LegFR = 0.75 } -- lateral-sequence walk
-- `size` scales the vertical motion for smaller four-legged creatures that share this gait.
function CreatureMotion.deer(state: string, t: number, speed: number, size: number?): Pose
	local k0 = size or 1
	local j: { [string]: CFrame } = {}
	local body = CFrame.identity
	if state == "Dead" then
		j.Root = CFrame.new(0, -3.4 * k0, 0) * CFrame.Angles(0, 0, rad(82))
		for name in DEER_WALK_PHASE do
			j[name] = CFrame.Angles(rad(if name:sub(4, 4) == "F" then 25 else -25), 0, 0)
		end
		return { joints = j, body = body, travel = 0 }
	end
	if state == "Windup" then
		-- lowers the antlers and digs in, trembling: the telegraph before the charge
		local k = sin(t * TAU * 9) * 1.5
		j.Root = CFrame.new(0, -0.35, 0.2) * CFrame.Angles(rad(-16 + k), 0, 0)
		j.LegFL, j.LegFR = CFrame.Angles(rad(22), 0, 0), CFrame.Angles(rad(18), 0, 0)
		j.LegHL, j.LegHR = CFrame.Angles(rad(-18), 0, 0), CFrame.Angles(rad(-22), 0, 0)
		j.Head = CFrame.Angles(rad(-38), 0, 0)
		return { joints = j, body = body, travel = 0 }
	end
	if speed < 0.6 then -- idle: breathing, weight shifts
		local b = sin(t * 1.6)
		j.Root = CFrame.new(0, 0.04 * b, 0) * CFrame.Angles(rad(1.2 * b), 0, 0)
		j.Head = look(t, 62)
		for name in DEER_WALK_PHASE do
			j[name] = CFrame.identity
		end
		return { joints = j, body = body, travel = 0 }
	end
	if speed < CreatureMotion.DEER_RUN_SPEED then
		local f = speed / (5.5 * math.sqrt(k0)) -- strides per second
		for name, ph in DEER_WALK_PHASE do
			local a = (t * f + ph) % 1
			j[name] = CFrame.Angles(rad(24 * sin(a * TAU)), 0, 0)
		end
		local bob = sin(t * f * TAU * 2)
		j.Root = CFrame.new(0, 0.08 * bob * k0, 0) * CFrame.Angles(rad(1.5 * bob), 0, 0)
		j.Head = CFrame.Angles(rad(-6 - 4 * bob), rad(8 * sin(t * 0.6)), 0)
	else
		-- bound: front pair and hind pair reach together, the body rocks and lifts each stride
		local f = speed / (11 * math.sqrt(k0))
		local a = (t * f) % 1
		local front = sin(a * TAU)
		local hind = sin((a + 0.45) * TAU)
		j.LegFL = CFrame.Angles(rad(40 * front + 4), 0, 0)
		j.LegFR = CFrame.Angles(rad(40 * sin((a + 0.06) * TAU) + 4), 0, 0)
		j.LegHL = CFrame.Angles(rad(42 * hind - 6), 0, 0)
		j.LegHR = CFrame.Angles(rad(42 * sin((a + 0.51) * TAU) - 6), 0, 0)
		j.Root = CFrame.new(0, 0.6 * k0 * math.max(0, sin(a * TAU + 0.6)), 0)
			* CFrame.Angles(rad(7 * cos(a * TAU)), 0, 0)
		j.Head = CFrame.Angles(rad(-22 - 8 * cos(a * TAU)), 0, 0)
	end
	return { joints = j, body = body, travel = 1 }
end

-- Gigantic Rabbit (same space as the deer: forward -Z). Moves only in bounds: hind legs kick back, forelegs
-- reach, the body arcs; ears trail. Joints: Root, LegsF, LegsH, Ears, Tail.
function CreatureMotion.rabbit(state: string, t: number, speed: number): Pose
	local j: { [string]: CFrame } = {}
	if state == "Dead" then
		j.Root = CFrame.new(0, -1.8, 0) * CFrame.Angles(0, 0, rad(85))
		j.Ears = CFrame.Angles(rad(-50), 0, 0)
		return { joints = j, body = CFrame.identity, travel = 0 }
	end
	if state == "Windup" then -- rears up on the hind legs before the stomp
		local k = sin(t * TAU * 8) * 2
		j.Root = CFrame.new(0, 0.9, 0.6) * CFrame.Angles(rad(28 + k), 0, 0)
		j.LegsF = CFrame.Angles(rad(35), 0, 0)
		j.LegsH = CFrame.Angles(rad(-20), 0, 0)
		j.Ears = CFrame.Angles(rad(-15), 0, 0)
		return { joints = j, body = CFrame.identity, travel = 0 }
	end
	if speed < 0.6 then -- sitting: breathing, ear twitches, a sniff now and then
		local b = sin(t * 2)
		local twitch = math.max(0, sin(t * 0.9) * sin(t * 3.7)) ^ 4
		j.Root = CFrame.new(0, 0.03 * b, 0) * CFrame.Angles(rad(1.5 * b), 0, 0)
		j.Ears = CFrame.Angles(rad(-12 * twitch), rad(8 * sin(t * 0.5)), 0)
		j.Head = CFrame.Angles(rad(3 * sin(t * 1.1) - 5 * twitch), rad(20 * sin(t * 0.37)), 0)
		j.Bow = CFrame.Angles(rad(2 * b), 0, 0)
		j.LegsF, j.LegsH = CFrame.identity, CFrame.identity
		j.Tail = CFrame.Angles(rad(6 * twitch), 0, 0)
		return { joints = j, body = CFrame.identity, travel = 0 }
	end
	local f = math.max(1.4, speed / 6) -- bounds per second
	local a = (t * f) % 1
	local air = math.max(0, sin(a * TAU)) -- airborne half of the cycle
	local push = sin(a * TAU)
	j.Root = CFrame.new(0, (1 + speed * 0.06) * air, 0) * CFrame.Angles(rad(-12 * cos(a * TAU)), 0, 0)
	j.LegsH = CFrame.Angles(rad(-55 * math.max(0, push) + 15 * math.max(0, -push)), 0, 0)
	j.LegsF = CFrame.Angles(rad(45 * math.max(0, push) - 20 * math.max(0, -push)), 0, 0)
	j.Ears = CFrame.Angles(rad(25 + 14 * air), 0, 0)
	j.Head = CFrame.Angles(rad(8 * cos(a * TAU)), 0, 0)
	j.Bow = CFrame.Angles(rad(10 * air), 0, 0)
	j.Tail = CFrame.Angles(rad(10 * air), 0, 0)
	return { joints = j, body = CFrame.identity, travel = air }
end

-- A tail (or any chain) of `n` jointed segments: a wave that travels down it, `lift` raises it while running.
local function chain(
	j: { [string]: CFrame },
	name: string,
	n: number,
	t: number,
	freq: number,
	amp: number,
	lift: number
)
	for i = 1, n do
		local w = t * freq - i * 0.75
		j[name .. i] = CFrame.Angles(
			rad(lift / n + amp * 0.5 * sin(w * 0.8 + 1)),
			rad(amp * sin(w)),
			rad(amp * 0.35 * sin(w * 1.3))
		)
	end
end

-- Foxcat: the four-legged gait with a flicking brush of a tail.
function CreatureMotion.foxcat(state: string, t: number, speed: number): Pose
	local p = CreatureMotion.deer(state, t, speed, 0.5)
	if state ~= "Dead" then
		local run = math.clamp(speed / 14, 0, 1)
		chain(p.joints, "Tail", 3, t, 2 + 4 * run, 11, -34 * run)
		if speed < 0.6 and state ~= "Windup" then
			p.joints.Head = look(t, 25)
		end
	end
	return p
end

-- Long-tailed squirrel: quick bounds, the huge tail trails and sways behind it.
function CreatureMotion.squirrel(state: string, t: number, speed: number): Pose
	local p = CreatureMotion.deer(
		state,
		t,
		if speed > 3 then math.max(speed, CreatureMotion.DEER_RUN_SPEED) else speed,
		0.45
	)
	if state == "Dead" then
		return p
	end
	if state == "Windup" then -- coils the tail back before the sweep
		chain(p.joints, "Tail", 4, t, 9, 3, -40)
	elseif state == "Recover" then
		chain(p.joints, "Tail", 4, t, 7, 16, 50)
	else
		chain(p.joints, "Tail", 4, t, 1.7 + speed * 0.15, 7, -math.min(speed, 14) * 1.6)
	end
	if speed < 0.6 and state ~= "Windup" then
		local nib = math.max(0, sin(t * 0.8)) -- nibbling
		p.joints.Head =
			CFrame.Angles(rad(-12 * nib + 3 * sin(t * 14) * nib), rad(30 * sin(t * 0.9) * (1 - nib)), 0)
	end
	return p
end

-- Prancy (ethereal stagling): high-stepping gait; mane, ears and tail stream in a wind that never stops.
function CreatureMotion.stagling(state: string, t: number, speed: number): Pose
	local p = CreatureMotion.deer(state, t, speed, 0.95)
	local j = p.joints
	local run = math.clamp(speed / 16, 0, 1)
	if state ~= "Dead" and speed >= 0.6 then
		j.Head = CFrame.Angles(rad(-4 - 14 * run + 3 * sin(t * 4)), rad(4 * sin(t * 0.7)), 0)
	elseif state ~= "Dead" and state ~= "Windup" then
		j.Head = look(t, 58)
	end
	local gust = 1 + 0.5 * sin(t * 0.6) * sin(t * 0.23)
	for i = 1, 3 do
		local w = t * (2.4 + 2 * run) - i * 0.8
		j["Mane" .. i] = CFrame.Angles(
			rad((8 + 16 * run) * gust + 6 * sin(w)),
			rad(9 * gust * sin(w * 0.9)),
			rad(5 * sin(w * 1.2))
		)
	end
	j.Ears = CFrame.Angles(rad(4 * sin(t * 1.9) + 14 * run), 0, rad(3 * sin(t * 1.4)))
	chain(j, "Tail", 4, t, 2.2 + 2 * run, 13 * gust, 22 * run)
	return p
end

-- Applies a pose: joints by Motor6D name under the body (or the HumanoidRootPart, for the Root joint).
function CreatureMotion.apply(body: BasePart, pose: Pose)
	local root = body.Parent and body.Parent:FindFirstChild("HumanoidRootPart")
	for name, cf in pose.joints do
		local m = body:FindFirstChild(name) or (root and root:FindFirstChild(name))
		if m and m:IsA("Motor6D") then
			m.Transform = cf
		end
	end
end

return CreatureMotion
