--!strict
-- Plays baked clips on a skinned creature: one MeshPart "Body" with Bones, and sometimes a second one, "Glow", with the
-- same bones for the parts that shine. The clips are made outside the game
-- (tools/critterkit) and live as text in Anim/Clips/<model>; Anim/ClipSets says which clip belongs to which state.
-- Steps follow the distance really covered, so a planted foot stays planted at every speed.

local ClipSets = require(script.Parent.ClipSets)

local REST: CFrame = CFrame.identity

type Set = ClipSets.Set
type Part = ClipSets.Part
type RawClip = {
	seconds: number,
	frames: number,
	loop: boolean,
	stride: number?,
	turn: { [string]: string },
	move: { [string]: string },
}
type Clip = { seconds: number, frames: number, loop: boolean, stride: number, tracks: { { CFrame } | false } }
type Pose = { CFrame }
type Playing = { part: Part, clip: Clip, from: number, to: number, seconds: number }

export type Input = {
	forward: number, -- studs/s, as the creature sees it
	right: number,
	up: number,
	yawRate: number, -- radians/s, + = left
	state: string,
	attack: string?,
	move: string?,
	seconds: number?,
	serverTime: number, -- of its hopping clock
	hopping: boolean,
}
export type Rig = {
	root: Motor6D,
	joints: { any }, -- none: a skinned creature has no joints of its own
	legs: { any },
	height: number, -- of the HumanoidRootPart over the ground
	set: Set,
	raw: { [string]: RawClip },
	clips: { [string]: Clip },
	bones: { Bone },
	glow: { [number]: Bone }, -- those of them that the Glow mesh has too
	index: { [string]: number },
	scale: number,
	clock: number,
	state: string,
	seconds: number?,
	since: number, -- time in this state
	queue: { Playing },
	speed: number,
	ahead: number, -- 1 forwards, -1 backwards
	phase: number,
	air: number, -- 0 on its perch, 1 on its wings; or how much it hops
	hopLag: number, -- how far what we see is behind the server's hop
	wasFast: boolean,
	glide: number,
	moving: number,
	turn: number,
	hurtAt: number,
	hurtSize: number,
	side: boolean,
	rested: number, -- time spent standing still
	pose: Pose, -- what is shown
	fade: Pose, -- what was shown when the state changed
	fadeAt: number,
	fadeLen: number,
	pace: string?, -- the gait of a strike that runs
	left: number, -- how long ago the gait stopped or began to turn round on the spot, 0..1
	stomp: boolean, -- a heavy foot came down in this frame
	a: Pose,
	b: Pose,
}

local ClipRig = {}

local rad, clamp, min, max, abs, sqrt = math.rad, math.clamp, math.min, math.max, math.abs, math.sqrt

local HOP_START = 0.22 -- share of the hop at which the server lets it go (Creatures/Mover)

local function follow(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Reading the clips -----------------------------------------------------------------------------------------

local DIGIT: { [number]: number } = {}
do
	local n = 0
	for c = 35, 126 do
		if c ~= 92 and c ~= 93 then
			DIGIT[c] = n
			n += 1
		end
	end
end

local function read(text: string, span: number): { number }
	local out = table.create(#text // 2)
	for i = 1, #text, 2 do
		local hi, lo = string.byte(text, i, i + 1)
		table.insert(out, ((DIGIT[hi] * 90 + DIGIT[lo]) / 8099 * 2 - 1) * span)
	end
	return out
end

-- Copies of a species share what is read, except that bone offsets grow with the model.
local shared: { [any]: { [number]: Clip } } = setmetatable({}, { __mode = "k" }) :: any

local function clipOf(rig: Rig, name: string): Clip
	local have = rig.clips[name]
	if have then
		return have
	end
	local raw = rig.raw[name] or error(`no clip {name}`)
	local known = shared[raw]
	if not known then
		known = {}
		shared[raw] = known
	end
	local key = math.round(rig.scale * 100)
	local clip = known[key]
	if not clip then
		local tracks: { { CFrame } | false } = table.create(#rig.bones, false) :: any
		for bone, i in rig.index do
			local turn, move = raw.turn[bone], raw.move[bone]
			if turn or move then
				local q = if turn then read(turn, 1) else nil
				local p = if move then read(move, 16) else nil
				local keys = table.create(raw.frames)
				for f = 0, raw.frames - 1 do
					local x, y, z = 0, 0, 0
					if p then
						x, y, z = p[f * 3 + 1] * rig.scale, p[f * 3 + 2] * rig.scale, p[f * 3 + 3] * rig.scale
					end
					if q then
						local a, b, c = q[f * 3 + 1], q[f * 3 + 2], q[f * 3 + 3]
						keys[f + 1] = CFrame.new(x, y, z, a, b, c, sqrt(max(0, 1 - a * a - b * b - c * c)))
					else
						keys[f + 1] = CFrame.new(x, y, z)
					end
				end
				tracks[i] = keys
			end
		end
		clip = {
			seconds = raw.seconds,
			frames = raw.frames,
			loop = raw.loop,
			stride = (raw.stride or 0) * rig.scale,
			tracks = tracks,
		}
		known[key] = clip
	end
	rig.clips[name] = clip
	return clip
end

-- `at` = 0..1 through the clip
local function sample(clip: Clip, at: number, out: Pose)
	at = if clip.loop then at % 1 else clamp(at, 0, 1)
	local f = at * (clip.frames - 1)
	local i = min(math.floor(f), clip.frames - 2)
	local k = f - i
	for n, keys in clip.tracks do
		out[n] = if keys then keys[i + 1]:Lerp(keys[i + 2], k) else CFrame.identity
	end
end

local function mix(a: Pose, b: Pose, k: number, out: Pose)
	for i, cf in a do
		out[i] = cf:Lerp(b[i], k)
	end
end

-- A long set of clips is spread over modules named <Model>, <Model>_2, ...
local joined: { [Instance]: { [string]: RawClip } } = {}
local function readAll(module: Instance): { [string]: RawClip }
	local all = joined[module]
	if not all then
		all = table.clone((require :: any)(module))
		local i = 2
		local more = (module.Parent :: Instance):FindFirstChild(`{module.Name}_{i}`)
		while more do
			for name, clip in (require :: any)(more) do
				all[name] = clip
			end
			i += 1
			more = (module.Parent :: Instance):FindFirstChild(`{module.Name}_{i}`)
		end
		joined[module] = all
	end
	return all
end

-- Making one ------------------------------------------------------------------------------------------------

function ClipRig.measure(model: Model, root: BasePart, body: BasePart): Rig?
	local name = model:GetAttribute("Clips")
	local set = if type(name) == "string" then ClipSets.sets[name] else nil
	local motor = root:FindFirstChild("Root")
	if not set or not motor or not motor:IsA("Motor6D") then
		return nil
	end
	local bones: { Bone }, index: { [string]: number } = {}, {}
	for _, d in body:GetDescendants() do
		if d:IsA("Bone") then
			table.insert(bones, d)
			index[d.Name] = #bones
		end
	end
	if #bones < (tonumber(model:GetAttribute("Bones")) or 1) then
		return nil -- still streaming in
	end
	-- the import leaves out bones that no shining face hangs on
	local glow: { [number]: Bone } = {}
	local shining = 0
	local shine = model:FindFirstChild("Glow")
	for _, d in if shine then shine:GetDescendants() else {} do
		if d:IsA("Bone") and index[d.Name] then
			glow[index[d.Name]] = d
			shining += 1
		end
	end
	if shining < (tonumber(model:GetAttribute("GlowBones")) or 0) then
		return nil
	end
	local function still(): Pose
		return table.create(#bones, CFrame.identity)
	end
	local scale = model:GetScale()
	local module = script.Parent:FindFirstChild("Clips"):FindFirstChild(name :: string)
	return {
		root = motor,
		joints = {},
		legs = {},
		height = (tonumber(model:GetAttribute("StandHeight")) or 3) * scale,
		set = set,
		raw = readAll(module :: Instance),
		clips = {},
		bones = bones,
		glow = glow,
		index = index,
		scale = scale,
		clock = math.random() * 60,
		state = "",
		seconds = nil,
		since = 0,
		queue = {},
		speed = 0,
		ahead = 1,
		phase = math.random(),
		air = 0,
		hopLag = 0.12,
		wasFast = false,
		glide = 0,
		moving = 0,
		turn = 0,
		hurtAt = 1e6,
		hurtSize = 0,
		side = false,
		rested = math.random() * 14,
		pose = still(),
		fade = still(),
		fadeAt = 1,
		fadeLen = 0,
		pace = nil,
		left = 0,
		stomp = false,
		a = still(),
		b = still(),
	}
end

-- A body that takes the place of a living one goes on from the pose that one had.
function ClipRig.follow(rig: Rig, old: Rig)
	if #old.pose == #rig.pose then
		table.move(old.pose, 1, #old.pose, 1, rig.pose)
		rig.state = old.state
	end
end

function ClipRig.hit(rig: Rig, size: number)
	if rig.hurtAt > 0.25 then
		rig.hurtAt, rig.hurtSize = 0, clamp(size, 0.5, 1.2)
	end
end

-- What it does ----------------------------------------------------------------------------------------------

local function startFade(rig: Rig, seconds: number)
	table.move(rig.pose, 1, #rig.pose, 1, rig.fade)
	rig.fadeAt, rig.fadeLen = 0, seconds
end

local function queueParts(rig: Rig, parts: { Part }, fit: number?)
	local total = 0
	local list: { Playing } = {}
	for _, part in parts do
		local clip = clipOf(rig, part[1])
		local from, to = part[2] or 0, part[3] or clip.seconds
		local seconds = max(to - from, 0.001)
		total += seconds
		table.insert(list, { part = part, clip = clip, from = from, to = to, seconds = seconds })
	end
	for _, p in list do
		p.seconds *= if fit then fit / total else 1
	end
	rig.queue = list
end

-- The acts of an attack: Windup and Strike are fitted to the time the server gives them, Recover runs at its own pace.
local function begin(rig: Rig, input: Input)
	local set = rig.set
	local state = input.state
	rig.queue = {}
	rig.pace = nil
	if state == "Dead" then
		queueParts(rig, { { set.death } }, set.deathSeconds or 1.05) -- the server takes it away after 1.2 s
		return
	end
	if state ~= "Windup" and state ~= "Strike" and state ~= "Recover" then
		return
	end
	local act = (input.move and set.moves[input.move]) or (input.attack and set.moves[input.attack]) or nil
	if not act then
		return
	end
	if state == "Windup" then
		queueParts(rig, if act.again and rig.state == "Strike" then act.again else act.windup, input.seconds)
	elseif state == "Strike" and act.gait then
		rig.pace = act.gait
	elseif state == "Strike" and act.strike then
		rig.side = not rig.side
		local parts = if act.other and rig.side then act.other else act.strike
		queueParts(rig, parts, if act.loose then nil else input.seconds)
	elseif state == "Recover" then
		local parts = {}
		if act.through and act.strike and rig.state == "Windup" then
			table.move(act.strike, 1, #act.strike, 1, parts)
		end
		if act.recover then
			table.move(act.recover, 1, #act.recover, #parts + 1, parts)
		end
		if #parts > 0 then
			queueParts(rig, parts)
		end
	end
end

local function fadeTime(from: string, to: string): number
	if from == "" then
		return 0
	elseif to == "Dead" then
		return 0.1
	elseif to == "Strike" or to == "Recover" then
		return 0.05
	elseif to == "Windup" then
		return 0.12
	end
	return 0.28
end

local function stomped(set: Set, from: number, to: number): boolean
	for _, at in set.stomps or {} do
		if (to - at) % 1 < 0.5 and (from - at) % 1 >= 0.5 and (to - from) % 1 < 0.5 then
			return true
		end
	end
	return false
end

local function locomotion(rig: Rig, input: Input, dt: number, out: Pose)
	local set = rig.set
	if set.fly then
		local fly = set.fly
		local perched = input.state == "Idle" and rig.speed < 2 and abs(input.up) < 2
		rig.air += ((if perched then 0 else 1) - rig.air) * follow(7, dt)
		if rig.air < 0.99 then
			local idle = clipOf(rig, set.idle)
			sample(idle, rig.clock / idle.seconds, out)
			if rig.air < 0.01 then
				return
			end
		end
		-- upright while it is slow, stretched out when it is fast, and now and then it just hangs on its wings
		local fast = smooth((rig.speed - 4) / 12)
		local calm = smooth(math.sin(rig.clock * 1.1) * 2 + 0.2) * fast * (1 - smooth((input.up - 1) / 4))
		rig.glide += (calm - rig.glide) * follow(5, dt)
		rig.phase = (rig.phase + dt / clipOf(rig, fly.hover).seconds * (1 - 0.15 * fast)) % 1
		sample(clipOf(rig, fly.hover), rig.phase, rig.a)
		if fast > 0.01 then
			sample(clipOf(rig, fly.fast), rig.phase, rig.b)
			mix(rig.a, rig.b, fast, rig.a)
		end
		if rig.glide > 0.01 then
			local clip = clipOf(rig, fly.glide)
			sample(clip, rig.clock / clip.seconds, rig.b)
			mix(rig.a, rig.b, rig.glide, rig.a)
		end
		local body = rig.index.Root
		rig.a[body] *= CFrame.Angles(
			clamp(input.up * 0.03, -0.45, 0.3) * fast,
			-clamp(rig.turn * 0.28, -0.6, 0.6) * fast,
			0
		)
		if rig.air < 0.99 then
			mix(out, rig.a, rig.air, out)
		else
			table.move(rig.a, 1, #rig.a, 1, out)
		end
		return
	end
	-- standing: now and then it sits down to rest
	rig.rested = if rig.moving > 0.1 or input.state ~= "Idle" then 0 else rig.rested + dt
	local idle = clipOf(rig, set.idle)
	sample(idle, rig.clock / idle.seconds, out)
	local rest = set.rest
	if rest and rig.rested > 9 then
		local t = (rig.rested - 9) % 26
		local k = smooth(t / 0.7) * (1 - smooth((t - 14) / 0.7))
		if k > 0 then
			local clip = clipOf(rig, rest)
			sample(clip, rig.clock / clip.seconds, rig.a)
			mix(out, rig.a, k, out)
		end
	end
	if set.hop then
		-- by the clock the server moves it with, put back by as much as its picture lags behind
		local clip = clipOf(rig, set.hop)
		if input.hopping then
			local server = (input.serverTime / clip.seconds) % 1
			local fast = rig.speed > 3
			if fast and not rig.wasFast then
				local late = (server - HOP_START + 0.5) % 1 - 0.5
				rig.hopLag += (clamp(late, 0, 0.45) - rig.hopLag) * 0.5
			end
			rig.wasFast = fast
			rig.phase = (server - rig.hopLag) % 1
		else
			rig.phase = (rig.phase + dt / clip.seconds) % 1
		end
		rig.air += ((if input.hopping then 1 else 0) - rig.air) * follow(24, dt)
		if rig.air > 0.01 then
			sample(clip, rig.phase, rig.a)
			mix(out, rig.a, rig.air, out)
		end
		return
	end
	local round = set.turn
	if round then
		local want = if rig.moving < 0.3 and abs(rig.turn) > 0.25 then 1 else 0
		rig.left += (want - rig.left) * follow(7, dt)
		if rig.left > 0.01 then
			local clip = clipOf(rig, round.clip)
			local was = rig.phase
			rig.phase = (rig.phase + abs(input.yawRate) * dt / rad(round.degrees)) % 1
			sample(clip, rig.phase, rig.a)
			mix(out, rig.a, rig.left, out)
			-- a foot is down again half a loop after it was lifted
			rig.stomp = rig.left > 0.6 and stomped(set, was, rig.phase)
		end
	end
	if rig.moving < 0.01 and not rig.pace then
		return
	end
	local before = rig.phase
	if rig.pace then
		local clip = clipOf(rig, rig.pace)
		rig.phase = (rig.phase + rig.speed * dt / max(clip.stride, 0.1)) % 1
		sample(clip, rig.phase, out)
		rig.stomp = stomped(set, before, rig.phase)
		return
	end
	local gaits = set.gaits
	local i = 1
	while i < #gaits and rig.speed > gaits[i + 1].speed * rig.scale do
		i += 1
	end
	local first, second = gaits[i], gaits[i + 1]
	local low = clipOf(rig, first.clip)
	local stride = low.stride
	local k = 0
	if second then
		k = smooth((rig.speed / rig.scale - first.speed) / (second.speed - first.speed) * 1.6 - 0.3)
		stride += (clipOf(rig, second.clip).stride - stride) * k
	end
	rig.phase = (rig.phase + rig.speed * dt / max(stride, 0.1) * rig.ahead) % 1
	rig.stomp = rig.moving > 0.6 and stomped(set, before, rig.phase)
	sample(low, rig.phase, rig.a)
	if second and k > 0 then
		sample(clipOf(rig, second.clip), rig.phase, rig.b)
		mix(rig.a, rig.b, k, rig.a)
	end
	mix(out, rig.a, rig.moving, out)
end

function ClipRig.update(rig: Rig, input: Input, dt: number)
	local set = rig.set
	rig.stomp = false
	rig.clock += dt
	rig.since += dt
	rig.fadeAt += dt
	rig.hurtAt += dt
	local speed = sqrt(input.forward * input.forward + input.right * input.right)
	rig.speed += (speed - rig.speed) * follow(16, dt)
	if speed > 0.6 then
		rig.ahead = if input.forward < -0.35 * speed then -1 else 1
	end
	rig.moving += (smooth((rig.speed - 0.4) / 1.8) - rig.moving) * follow(13, dt)
	rig.turn += (clamp(input.yawRate, -6, 6) - rig.turn) * follow(8, dt)

	if input.state ~= rig.state or (input.state == "Windup" and input.seconds ~= rig.seconds) then
		startFade(rig, fadeTime(rig.state, input.state) * (set.heavy or 1))
		begin(rig, input)
		rig.state, rig.since = input.state, 0
	end
	rig.seconds = input.seconds

	local out = rig.pose
	local busy = rig.queue[1]
	if busy then
		local t, last = rig.since, nil :: Playing?
		for i, p in rig.queue do
			last = p
			if t <= p.seconds or i == #rig.queue then
				break -- the last one keeps its time: past its end it holds its last pose
			end
			t -= p.seconds
		end
		local p = last :: Playing
		local past = p == rig.queue[#rig.queue] and t > p.seconds
		local at = (p.from + (p.to - p.from) * min(t / p.seconds, 1)) / p.clip.seconds
		sample(p.clip, at, out)
		if input.state == "Recover" and past then
			-- out of breath for as long as it stays open to attack, then on its feet again
			local left = (input.seconds or 0) - rig.since
			local tired = clipOf(rig, set.tired)
			locomotion(rig, input, dt, rig.fade)
			if (input.seconds or 0) > 1.1 then
				local act = if input.attack then set.moves[input.attack] else nil
				local k = if act and act.stay then 1 else smooth(left / (set.rise or 0.35))
				sample(tired, (t - p.seconds) / tired.seconds, rig.b)
				mix(rig.fade, rig.b, k, rig.fade)
			end
			mix(out, rig.fade, smooth((t - p.seconds) / 0.25), out)
		end
	elseif input.state == "Recover" then
		-- staggered or stunned
		locomotion(rig, input, dt, out)
		local tired = clipOf(rig, set.tired)
		sample(tired, rig.since / tired.seconds, rig.b)
		mix(out, rig.b, smooth(rig.since / 0.15) * smooth(((input.seconds or 1) - rig.since) / 0.3), out)
	else
		locomotion(rig, input, dt, out)
	end

	if input.state ~= "Dead" and input.state ~= "Strike" then
		local lean = clamp(rig.turn * 5, -16, 16)
		if abs(lean) > 0.2 then
			for _, name in set.steer do
				local i = rig.index[name]
				if i then
					out[i] *= CFrame.Angles(0, 0, -rad(lean) / #set.steer * 1.4)
				end
			end
		end
		local hurt = clipOf(rig, set.hurt)
		if rig.hurtAt < hurt.seconds then
			local size = rig.hurtSize * (if input.state == "Windup" then 0.4 else 1)
			sample(hurt, rig.hurtAt / hurt.seconds, rig.b)
			for i, cf in rig.b do
				out[i] *= REST:Lerp(cf, size)
			end
		end
	end
	if rig.fadeAt < rig.fadeLen and not (busy and input.state == "Recover" and rig.since > rig.fadeLen) then
		mix(rig.fade, out, smooth(rig.fadeAt / rig.fadeLen), out)
	end
end

function ClipRig.apply(rig: Rig, frame: CFrame)
	rig.root.Transform = frame
	for i, bone in rig.bones do
		bone.Transform = rig.pose[i]
	end
	for i, bone in rig.glow do
		bone.Transform = rig.pose[i]
	end
end

return ClipRig
