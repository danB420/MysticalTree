--!strict
-- Procedural weapon poses for every player's R15 character: how each weapon type is carried, drawn, swung and
-- cast. Joint transforms are written after the Animator in every simulation step and blended over whatever
-- the default animations are doing, so walking, jumping and the controller library keep working. Local only.
-- Works with Motor6D and AnimationConstraint joints alike; a joint that is missing is simply skipped.
--
-- CombatClient calls it: WeaponAnim.basic / signature / play for one-shot moves, WeaponAnim.hold while a bow is
-- drawn or a heavy blow is charged, WeaponAnim.freeze for hit-stop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponDefs = require(ReplicatedStorage.Shared.Content.Weapons)

local MAX_DIST = 160
local BLEND_IN = 0.045
local BLEND_OUT = 0.16
local HOLD_BLEND = 14 -- how fast a hold pose fades in and out (1/s)

type JointName = "rs" | "re" | "rw" | "ls" | "le" | "lw" | "waist" | "neck" | "root"
type Pose = { [string]: CFrame }
type Key = { t: number, pose: Pose }
type Move = { len: number, keys: { Key }, turns: number? }
type Playing = { move: Move, start: number, len: number, pitch: number }
type Joint = { inst: any, base: CFrame, written: CFrame? }
type Rig = {
	char: Model,
	joints: { [string]: Joint },
	nextLook: number, -- when to look for missing joints again
	complete: boolean,
	playing: Playing?,
	hold: string?,
	holdAmount: number,
	holdWeight: number,
	lastHold: string?,
	frozenUntil: number,
	phase: number,
}

local WeaponAnim = {}
local rigs: { [Model]: Rig } = {}

-- Poses --------------------------------------------------------------------------------------------------
-- Angles in degrees. Arms: pitch 0 = hanging, 90 = straight ahead, 180 = up; yaw turns the raised arm to the
-- left (+) or right (-). A weapon points forward at a total arm + elbow + wrist pitch of 0 and up at 90.

local rad = math.rad

local function arm(pitch: number, yaw: number?): CFrame
	return CFrame.Angles(0, rad(yaw or 0), 0) * CFrame.Angles(rad(pitch), 0, 0)
end

local function bend(deg: number): CFrame
	return CFrame.Angles(rad(deg), 0, 0)
end

-- lean: + backwards, - forwards; turn: + left, - right
local function torso(turn: number, lean: number?): CFrame
	return CFrame.Angles(0, rad(turn), 0) * CFrame.Angles(rad(lean or 0), 0, 0)
end

-- Right arm (shoulder pitch, yaw, elbow, wrist) and torso.
local function oneHand(p: number, yaw: number, e: number, w: number, turn: number, lean: number?): Pose
	return {
		rs = arm(p, yaw),
		re = bend(e),
		rw = bend(w),
		waist = torso(turn, lean),
		neck = torso(-turn * 0.7),
	}
end

-- The same with the left hand following the grip.
local function twoHand(p: number, yaw: number, e: number, w: number, turn: number, lean: number?): Pose
	local pose = oneHand(p, yaw, e, w, turn, lean)
	pose.ls = arm(p * 0.95, math.clamp(yaw - 38, -75, 30))
	pose.le = bend(math.max(12, e * 0.9))
	return pose
end

local function move(len: number, ...: any): Move
	local list = { ... }
	local keys: { Key } = {}
	for i = 1, #list, 2 do
		table.insert(keys, { t = list[i], pose = list[i + 1] })
	end
	return { len = len, keys = keys }
end

local BOW_AIM: Pose = {
	ls = arm(90, 52),
	le = bend(2),
	lw = bend(0),
	rs = arm(86, 38),
	re = bend(35),
	waist = torso(-50),
	neck = torso(45),
}
local BOW_FULL: Pose = {
	ls = arm(90, 52),
	le = bend(0),
	lw = bend(0),
	rs = arm(88, -52),
	re = bend(128),
	waist = torso(-56, 4),
	neck = torso(50),
}
local BOW_LOOSED: Pose = {
	ls = arm(92, 50),
	le = bend(4),
	lw = bend(0),
	rs = arm(84, -88),
	re = bend(70),
	waist = torso(-52, 3),
	neck = torso(48),
}

local MOVES: { [string]: Move } = {
	-- one hand
	slash_left = move(
		0.36,
		0,
		oneHand(82, -72, 45, -35, -28),
		0.4,
		oneHand(78, 58, 6, -74, 26),
		1,
		oneHand(60, 50, 20, -60, 14)
	),
	slash_right = move(
		0.36,
		0,
		oneHand(82, 68, 40, -40, 26),
		0.4,
		oneHand(78, -62, 6, -74, -26),
		1,
		oneHand(60, -50, 20, -60, -12)
	),
	overhead = move(
		0.44,
		0,
		oneHand(168, -12, 60, -20, -14, 8),
		0.38,
		oneHand(52, 14, 4, -72, 14, -18),
		1,
		oneHand(46, 14, 12, -62, 8, -8)
	),
	stab = move(
		0.26,
		0,
		oneHand(38, -14, 105, -130, -26),
		0.35,
		oneHand(90, 10, 2, -86, 28, -5),
		1,
		oneHand(62, 4, 40, -90, 6)
	),
	stab_low = move(
		0.26,
		0,
		oneHand(30, -40, 100, -115, -30),
		0.35,
		oneHand(74, 30, 4, -72, 26, -8),
		1,
		oneHand(50, 20, 40, -80, 6)
	),
	-- two hands
	heavy_left = move(
		0.56,
		0,
		twoHand(88, -78, 40, -40, -42, 4),
		0.42,
		twoHand(74, 66, 6, -74, 40, -6),
		1,
		twoHand(58, 56, 20, -62, 20)
	),
	heavy_right = move(
		0.56,
		0,
		twoHand(88, 72, 40, -40, 40, 4),
		0.42,
		twoHand(74, -66, 6, -74, -40, -6),
		1,
		twoHand(58, -54, 20, -62, -20)
	),
	slam = move(
		0.6,
		0,
		twoHand(172, 4, 55, -15, 0, 16),
		0.36,
		twoHand(44, 14, 2, -66, 0, -28),
		0.7,
		twoHand(44, 14, 2, -66, 0, -26),
		1,
		twoHand(40, 12, 14, -54, 0, -10)
	),
	-- casting
	flick = move(
		0.32,
		0,
		oneHand(118, -14, 62, -70, -10),
		0.35,
		oneHand(88, 6, 4, -80, 14),
		1,
		oneHand(66, 4, 24, -80, 6)
	),
	push = move(
		0.46,
		0,
		twoHand(46, -4, 82, -30, -12, 4),
		0.35,
		twoHand(84, 12, 6, -6, 12, -8),
		1,
		twoHand(58, 8, 34, -4, 4)
	),
	raise = move(
		0.7,
		0,
		twoHand(70, 0, 40, -20, 0),
		0.3,
		twoHand(164, 8, 8, -82, 0, 10),
		0.75,
		twoHand(166, 8, 8, -84, 0, 12),
		1,
		twoHand(80, 6, 20, -30, 0)
	),
	raise_one = move(
		0.6,
		0,
		oneHand(80, 0, 40, -30, 0),
		0.3,
		oneHand(170, -6, 6, -86, 0, 9),
		0.75,
		oneHand(170, -6, 6, -86, 0, 10),
		1,
		oneHand(80, 0, 30, -40, 0)
	),
	channel = move(1, 0, twoHand(82, 8, 6, -82, 8, -6), 1, twoHand(84, 8, 6, -84, 6, -8)),
	-- shooting
	loose = move(0.34, 0, BOW_FULL, 0.25, BOW_LOOSED, 1, BOW_AIM),
	loose_quick = move(0.42, 0, BOW_AIM, 0.2, BOW_FULL, 0.45, BOW_LOOSED, 1, BOW_AIM),
	recoil = move(
		0.6,
		0,
		twoHand(84, 12, 4, -84, 8),
		0.14,
		twoHand(94, 12, 14, -88, 4, 5),
		0.32,
		twoHand(85, 12, 5, -85, 8),
		0.46,
		twoHand(94, 12, 14, -88, 4, 5),
		0.64,
		twoHand(85, 12, 5, -85, 8),
		0.78,
		twoHand(93, 12, 12, -88, 4, 5),
		1,
		twoHand(84, 12, 6, -84, 8)
	),
	-- skull: held out, and lifted high
	present = move(
		0.42,
		0,
		oneHand(40, -6, 80, -30, -8),
		0.35,
		oneHand(86, 4, 6, 0, 14, -4),
		1,
		oneHand(60, 0, 34, -4, 4)
	),
	exalt = move(
		1,
		0,
		oneHand(70, 0, 40, -20, 0),
		0.22,
		oneHand(166, -8, 4, -80, 0, 12),
		0.8,
		oneHand(168, -8, 4, -82, 0, 12),
		1,
		oneHand(80, 0, 30, -20, 0)
	),
	-- body turns with the weapon held out
	spin = move(1, 0, twoHand(80, -70, 6, -80, -20), 1, twoHand(80, -70, 6, -80, -20)),
}
MOVES.spin.turns = 2

-- Poses that last while a button is held (amount 0..1 runs from the first to the second).
local HOLDS: { [string]: { Pose } } = {
	bow = { BOW_AIM, BOW_FULL },
	charge_one = { oneHand(110, -30, 60, -40, -16, 3), oneHand(158, -26, 70, -30, -24, 8) },
	charge_two = { twoHand(100, -50, 50, -40, -26, 3), twoHand(160, -12, 62, -18, -16, 14) },
}

-- How each weapon type is carried when nothing is happening (only the listed joints are touched).
local CARRY: { [string]: { pose: Pose, weight: number } } = {
	axe = { pose = { re = bend(38), rw = bend(8) }, weight = 0.8 },
	mace = { pose = { re = bend(38), rw = bend(8) }, weight = 0.8 },
	greatsword = { pose = { rs = arm(6, -8), re = bend(72), rw = bend(24) }, weight = 0.85 },
	staff = { pose = { rs = arm(12, -10), re = bend(74), rw = bend(0) }, weight = 0.85 },
	warstaff = { pose = { rs = arm(12, -10), re = bend(74), rw = bend(0) }, weight = 0.85 },
	bow = { pose = { le = bend(22) }, weight = 0.7 },
	greatbow = { pose = { ls = arm(4, 10), le = bend(38) }, weight = 0.8 },
	crossbow = { pose = { re = bend(58), rw = bend(-46) }, weight = 0.8 },
	skull = { pose = { rs = arm(18, -6), re = bend(66), rw = bend(4) }, weight = 0.95 },
}

local HEAVY_TYPES = { axe = true, mace = true, greatsword = true, warstaff = true }

-- Rigs ---------------------------------------------------------------------------------------------------

local PARTS: { [string]: { part: string, joint: string } } = {
	rs = { part = "RightUpperArm", joint = "RightShoulder" },
	re = { part = "RightLowerArm", joint = "RightElbow" },
	rw = { part = "RightHand", joint = "RightWrist" },
	ls = { part = "LeftUpperArm", joint = "LeftShoulder" },
	le = { part = "LeftLowerArm", joint = "LeftElbow" },
	lw = { part = "LeftHand", joint = "LeftWrist" },
	waist = { part = "UpperTorso", joint = "Waist" },
	neck = { part = "Head", joint = "Neck" },
	root = { part = "LowerTorso", joint = "Root" },
}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function findJoint(char: Model, part: string, name: string): Instance?
	local p = char:FindFirstChild(part)
	if not p then
		return nil
	end
	local named = p:FindFirstChild(name)
	if isJoint(named) then
		return named
	end
	return p:FindFirstChildWhichIsA("Motor6D") or p:FindFirstChildWhichIsA("AnimationConstraint")
end

local function look(rig: Rig, now: number)
	rig.nextLook = now + 1
	rig.complete = true
	for key, where in PARTS do
		local j = rig.joints[key]
		if not j or not j.inst.Parent then
			local inst = findJoint(rig.char, where.part, where.joint)
			if inst then
				rig.joints[key] = { inst = inst, base = CFrame.identity, written = nil }
			else
				rig.joints[key] = nil
				rig.complete = false
			end
		end
	end
end

local function rigOf(char: Model): Rig
	local rig = rigs[char]
	if not rig then
		rig = {
			char = char,
			joints = {},
			nextLook = 0,
			complete = false,
			playing = nil,
			hold = nil,
			holdAmount = 0,
			holdWeight = 0,
			lastHold = nil,
			frozenUntil = 0,
			phase = math.random() * 6,
		} :: Rig
		rigs[char] = rig
	end
	return rig
end

-- Playing ------------------------------------------------------------------------------------------------

local function ease(t: number): number
	return 1 - (1 - t) * (1 - t)
end

local function sample(m: Move, t: number, joint: string): CFrame?
	local keys = m.keys
	local prev = keys[1]
	for i = 2, #keys do
		local k = keys[i]
		if t <= k.t then
			local a, b = prev.pose[joint], k.pose[joint]
			if not a or not b then
				return a or b
			end
			return a:Lerp(b, ease((t - prev.t) / math.max(k.t - prev.t, 1e-3)))
		end
		prev = k
	end
	return prev.pose[joint]
end

-- Current value of a joint as the Animator left it. If nothing animated it this frame it still holds what we
-- wrote last time, and then the pose underneath is the remembered one.
local function readBase(j: Joint): CFrame
	local current = j.inst.Transform :: CFrame
	if j.written and current == j.written then
		return j.base
	end
	j.base = current
	return current
end

local ARMS: { [string]: boolean } = { rs = true, ls = true }

local function weaponType(char: Model): string?
	local def = WeaponDefs[tostring(char:GetAttribute("WeaponId"))]
	return if def then def.weaponType else nil
end

local function update(rig: Rig, now: number, dt: number)
	local carry = CARRY[weaponType(rig.char) or ""]
	local playing = rig.playing
	local t, weight, turns = 0, 0, 0
	if playing then
		local age = now - playing.start
		if age >= playing.len then
			rig.playing = nil
			playing = nil
		else
			t = age / playing.len
			weight = math.min(1, age / BLEND_IN, (playing.len - age) / BLEND_OUT)
			turns = (playing.move.turns or 0) * t
		end
	end
	local want = if rig.hold then 1 else 0
	rig.holdWeight += (want - rig.holdWeight) * math.min(1, dt * HOLD_BLEND)
	local hold = if rig.holdWeight > 0.02 and rig.lastHold then HOLDS[rig.lastHold] else nil
	for key, j in rig.joints do
		if not j.inst.Parent then
			continue
		end
		local base = readBase(j)
		local value = base
		local touched = false
		if carry and carry.pose[key] then
			local pose = carry.pose[key]
			if key == "re" then
				pose *= CFrame.Angles(math.sin(now * 1.6 + rig.phase) * 0.04, 0, 0) -- never quite still
			end
			value = value:Lerp(pose, carry.weight)
			touched = true
		end
		if hold and hold[1][key] and hold[2][key] then
			value = value:Lerp(hold[1][key]:Lerp(hold[2][key], rig.holdAmount), rig.holdWeight)
			touched = true
		end
		if playing then
			local pose = sample(playing.move, t, key)
			if pose then
				if ARMS[key] and playing.pitch ~= 0 then
					pose = CFrame.Angles(playing.pitch, 0, 0) * pose -- raise the arms towards the target
				end
				value = value:Lerp(pose, weight)
				touched = true
			elseif key == "root" and turns ~= 0 then
				value *= CFrame.Angles(0, -turns * math.pi * 2, 0)
				touched = true
			end
		end
		if touched or j.written then
			j.inst.Transform = value
			j.written = if touched then j.inst.Transform else nil
		end
	end
end

-- Plays a move. `seconds` stretches it, `pitch` (radians) tilts the arms up or down.
function WeaponAnim.play(char: Instance?, name: string, seconds: number?, pitch: number?)
	local m = MOVES[name]
	if not m or not char or not char:IsA("Model") then
		return
	end
	rigOf(char).playing = {
		move = m,
		start = os.clock(),
		len = math.max(0.12, seconds or m.len),
		pitch = math.clamp(pitch or 0, -0.9, 0.9),
	}
end

-- A held pose: "bow", "charge_one", "charge_two"; nil lets go. amount 0..1.
function WeaponAnim.hold(char: Instance?, name: string?, amount: number?)
	if not char or not char:IsA("Model") then
		return
	end
	local rig = rigOf(char)
	rig.hold = name
	rig.lastHold = name or rig.lastHold
	rig.holdAmount = math.clamp(amount or rig.holdAmount, 0, 1)
end

-- Hit-stop: the pose stands still for a moment.
function WeaponAnim.freeze(char: Instance?, seconds: number)
	if char and char:IsA("Model") then
		rigOf(char).frozenUntil = os.clock() + seconds
	end
end

-- The basic attack of this character's weapon. `interval` = time until the next one can come.
function WeaponAnim.basic(
	char: Instance?,
	combo: number,
	last: boolean,
	heavy: boolean,
	interval: number,
	pitch: number?
)
	if not char or not char:IsA("Model") then
		return
	end
	local kind = weaponType(char) or "sword"
	local left = combo % 2 == 1
	local name: string
	if kind == "sword" then
		name = if last or heavy then "overhead" elseif left then "slash_left" else "slash_right"
	elseif kind == "dagger" then
		name = if heavy then "overhead" elseif last then "stab" elseif left then "slash_left" else "stab_low"
	elseif kind == "mace" then
		name = if last or heavy then "slam" else "heavy_left"
	elseif kind == "axe" or kind == "greatsword" or kind == "warstaff" then
		name = if heavy then "slam" elseif left then "heavy_left" else "heavy_right"
	elseif kind == "wand" then
		name = "flick"
	elseif kind == "staff" then
		name = "push"
	elseif kind == "crossbow" then
		name = "recoil"
	elseif kind == "skull" then
		name = "present"
	else
		name = if char == (Players.LocalPlayer :: Player).Character then "loose" else "loose_quick"
	end
	local len = MOVES[name].len
	-- quick attackers (daggers, high Agility) get shorter moves, so the next one never cuts them off early
	WeaponAnim.play(char, name, math.clamp(len, 0.16, math.max(0.16, interval * 1.15)), pitch)
end

-- The signature of a weapon, by ability kind.
function WeaponAnim.signature(char: Instance?, abilityKind: string, seconds: number?, pitch: number?)
	if not char or not char:IsA("Model") then
		return
	end
	local kind = weaponType(char) or "sword"
	local two = HEAVY_TYPES[kind] or kind == "staff"
	if abilityKind == "Lunge" then
		WeaponAnim.play(char, "stab", 0.3)
	elseif abilityKind == "Spin" then
		WeaponAnim.play(char, "spin", seconds or 1)
	elseif abilityKind == "Blink" then
		WeaponAnim.play(char, "stab", 0.34)
	elseif abilityKind == "Quake" or abilityKind == "Toll" then
		WeaponAnim.play(char, "slam", seconds or 0.6)
	elseif abilityKind == "Bough" then
		WeaponAnim.play(char, "raise", 1)
	elseif abilityKind == "Beam" then
		WeaponAnim.play(char, "channel", seconds or 2, pitch)
	elseif abilityKind == "Rally" then
		WeaponAnim.play(char, "exalt")
	elseif abilityKind == "Volley" or abilityKind == "Swarm" then
		WeaponAnim.play(char, "recoil", seconds or 0.8, pitch)
	elseif
		abilityKind == "Pierce"
		or abilityKind == "Chain"
		or abilityKind == "Plant"
		or abilityKind == "Skystrike"
	then
		WeaponAnim.play(char, "loose_quick", 0.5, if abilityKind == "Skystrike" then 0.8 else pitch)
	elseif abilityKind == "Echo" or abilityKind == "Orbit" then
		WeaponAnim.play(char, "raise_one", 0.7)
	elseif abilityKind == "Orb" then
		WeaponAnim.play(char, "push", 0.7)
	else -- Burst, Bloom, Cloud, Vortex, Rain
		WeaponAnim.play(char, if two then "raise" else "raise_one", 0.65)
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hum or hum.Health <= 0 or not char:GetAttribute("WeaponId") then
			continue
		end
		local rig = rigOf(char)
		if not rig.complete and now >= rig.nextLook then
			look(rig, now)
		end
		if (char:GetPivot().Position - eye).Magnitude > MAX_DIST then
			rig.playing = nil
			continue
		end
		if now < rig.frozenUntil and rig.playing then
			rig.playing.start += dt -- the move resumes where it stopped
		end
		update(rig, now, dt)
	end
	for char, rig in rigs do
		if not char.Parent then
			rigs[char] = nil
		elseif rig.complete then
			local any = rig.joints.rs
			if any and not any.inst.Parent then
				rig.complete = false -- limbs streamed out or were rebuilt
			end
		end
	end
end

function WeaponAnim.start()
	-- BindToSimulation is the only place where a pose sticks: limbs here hang on AnimationConstraints and move in
	-- the fixed simulation step, and whatever is written in PreSimulation, Stepped, PreRender ... is reset before
	-- that (measured 2026-12-23). It needs Workspace.UseFixedSimulation; without it the old event is right.
	local bound = pcall(function()
		(RunService :: any):BindToSimulation(step)
	end)
	if not bound then
		RunService.PreSimulation:Connect(step)
	end
end

return WeaponAnim
