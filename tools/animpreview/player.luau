-- lune run tools/animpreview/player.luau <out.json> <scene> ...
-- Plays scenes with the real animation code on a standard R15 body and writes where every part is, frame by frame.
-- A scene: type:what[:variant]  (what = idle run sprint walk back strafe start jump dash turn combo heavy hold sig=<Kind>
--   crawl breast tread = swimming, lying flat as the engine lays it; swimhit = an attack in the water)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local load = require("./load")

local Rig = load("PlayerRig")
local Animator = load("PlayerAnimator")
local Motion = load("PlayerMotion")
local Sets = load("WeaponSets").Sets
-- the body of a real character in the game: sizes, rig attachments and outlines of its parts (BODY=box: a standard one)
local BODY = serde.decode("json", fs.readFile("tools/animpreview/body.json"))
local function vec(v)
	return Vector3.new(v[1], v[2], v[3])
end
local function joint(part, name)
	return vec(BODY[part].at[name])
end
local D
do
	local two = function(f) return { f("Left", 1), f("Right", 2) } end
	local function bone(part, from, to) return two(function(s) return joint(s .. part, s .. to) - joint(s .. part, s .. from) end) end
	D = {
		rootJoint = joint("HumanoidRootPart", "Root"), ltRoot = joint("LowerTorso", "Root"), ltWaist = joint("LowerTorso", "Waist"),
		hip = two(function(s) return joint("LowerTorso", s .. "Hip") end), utWaist = joint("UpperTorso", "Waist"), neck = joint("UpperTorso", "Neck"),
		shoulder = two(function(s) return joint("UpperTorso", s .. "Shoulder") end),
		upperArm = bone("UpperArm", "Shoulder", "Elbow"), foreArm = bone("LowerArm", "Elbow", "Wrist"),
		handGrip = two(function(s) return Vector3.new(0, -0.2, 0) - joint(s .. "Hand", s .. "Wrist") end),
		upperLeg = bone("UpperLeg", "Hip", "Knee"), lowerLeg = bone("LowerLeg", "Knee", "Ankle"),
		ankle = joint("RightFoot", "RightAnkle").Y + BODY.RightFoot.size[2] / 2, footLength = BODY.RightFoot.size[3],
		torso = vec(BODY.UpperTorso.size) / 2, head = vec(BODY.Head.size) / 2, headUp = -joint("Head", "Neck").Y,
	}
	D.sole = (D.rootJoint - D.ltRoot + D.hip[2]).Y + D.upperLeg[2].Y + D.lowerLeg[2].Y - D.ankle
	D.armScale = (D.upperArm[2].Magnitude + D.foreArm[2].Magnitude + D.handGrip[2].Magnitude) / 1.968
	D.legScale = (D.upperLeg[2].Magnitude + D.lowerLeg[2].Magnitude) / 1.748
	if process.env.BODY == "box" then D = Rig.Standard end
end
local SIZE = {}
for k, v in BODY do SIZE[k] = v end
local function at(x, y, z)
	return CFrame.new(x, y, z)
end

-- forward kinematics: exactly what the joints do in the game
local function bodies(t)
	local b = { }
	local root = CFrame.new()
	local function hang(part, parent, name, jointName)
		local from = if parent == "HumanoidRootPart" then root else b[parent]
		b[part] = from * CFrame.new(joint(parent, name)) * t[jointName] * CFrame.new(-joint(part, name))
	end
	hang("LowerTorso", "HumanoidRootPart", "Root", "Root")
	hang("UpperTorso", "LowerTorso", "Waist", "Waist")
	hang("Head", "UpperTorso", "Neck", "Neck")
	for _, s in { "Left", "Right" } do
		hang(s .. "UpperArm", "UpperTorso", s .. "Shoulder", s .. "Shoulder")
		hang(s .. "LowerArm", s .. "UpperArm", s .. "Elbow", s .. "Elbow")
		hang(s .. "Hand", s .. "LowerArm", s .. "Wrist", s .. "Wrist")
		hang(s .. "UpperLeg", "LowerTorso", s .. "Hip", s .. "Hip")
		hang(s .. "LowerLeg", s .. "UpperLeg", s .. "Knee", s .. "Knee")
		hang(s .. "Foot", s .. "LowerLeg", s .. "Ankle", s .. "Ankle")
	end
	return b
end

-- How deep the arms are inside the chest or the head (studs), and how far the wrists are bent (degrees).
local function depth(box, half, p, r)
	local q = box:PointToObjectSpace(p)
	local dx, dy, dz = math.abs(q.X) - half.X, math.abs(q.Y) - half.Y, math.abs(q.Z) - half.Z
	local out = Vector3.new(math.max(dx, 0), math.max(dy, 0), math.max(dz, 0)).Magnitude + math.min(0, math.max(dx, dy, dz))
	return math.max(0, r - out)
end
local function check(b)
	local res = {}
	for _, s in { "Left", "Right" } do
		local up, low, hand = b[s .. "UpperArm"], b[s .. "LowerArm"], b[s .. "Hand"]
		local elbow = low * joint(s .. "LowerArm", s .. "Elbow")
		local wrist = hand * joint(s .. "Hand", s .. "Wrist")
		local tip = hand * Vector3.new(0, -0.4, 0)
		local worst = 0
		for _, p in { { elbow, 0.22 }, { elbow:Lerp(wrist, 0.5), 0.24 }, { wrist, 0.22 }, { wrist:Lerp(tip, 0.5), 0.26 }, { tip, 0.2 } } do
			worst = math.max(worst, depth(b.UpperTorso, D.torso * 0.9, p[1], p[2]), depth(b.Head, D.head * 0.95, p[1], p[2]))
		end
		local fore = (wrist - elbow).Unit
		res[s] = { worst, math.deg(math.acos(math.clamp(fore:Dot(-hand.UpVector), -1, 1))) }
	end
	return res
end

local function round(v)
	return math.floor(v * 1000 + 0.5) / 1000
end
local function pack(cf)
	local o = {}
	for i, v in { cf:GetComponents() } do
		o[i] = round(v)
	end
	return o
end

local TAP = {
	sword = 0.45,
	dagger = 0.28,
	axe = 0.75,
	mace = 0.9,
	greatsword = 1.1,
	warstaff = 0.65,
	wand = 0.5,
	staff = 0.95,
	crossbow = 1,
	skull = 0.5,
	bow = 0.35,
	greatbow = 0.6,
}
local scenes = {}
local args = process.args
for n = 2, #args do
	local parts = string.split(args[n], ":")
	local kind, what = parts[1], parts[2]
	local set = Sets[kind]
	local a = Animator.new(3)
	Animator.setWeapon(a, kind)
	local input = { right = 0, forward = 0, up = 0, yawRate = 0, grounded = true }
	local len, warm = 1, 1.2
	local speed = ({ run = 16, sprint = 23, walk = 7, back = -12 })[what]
	if speed then
		input.forward = speed
		len = 1 / Motion.cadence(math.abs(speed))
	end
	if what == "strafe" then
		input.right = 14
		len = 1 / Motion.cadence(14)
	end
	if what == "idle" then
		len = 3.6
	end
	if what == "runhit" then
		input.forward = 16
	end
	if what == "crawl" or what == "breast" or what == "swimhit" then
		input.swim, input.speed, input.flat, input.under = true, 11.7, 1, what == "breast"
		len = 1 / 1.0265
	elseif what == "tread" then
		input.swim, input.speed, input.flat = true, 0, 0
		len = 2
	end
	local events = {}
	local function doAction(t, act, seconds, turns)
		table.insert(events, {
			t = t,
			f = function()
				Animator.play(a, act, seconds, 0, turns)
			end,
		})
	end
	if what == "combo" or what == "runhit" then
		local step = TAP[kind]
		if set.string then
			doAction(0, set.combo[2])
			len = set.combo[2].len
		else
			local t = 0
			for i, act in set.combo do
				doAction(t, act, math.min(act.len, step * 1.6))
				t += step
			end
			len = t + 0.5
		end
	elseif what == "swimhit" then
		doAction(0.1, set.combo[1])
		len = 2.4
	elseif what == "heavy" then
		doAction(0, set.heavy or set.combo[#set.combo])
		len = 1.2
	elseif what == "hold" then
		local full = if set.string then 1 else 0.7
		for i = 0, 60 do
			table.insert(events, {
				t = i / 60 * full,
				f = function()
					Animator.hold(a, true, i / 60)
				end,
			})
		end
		doAction(full + 0.12, set.heavy or (if set.string then set.combo[1] else set.combo[#set.combo]))
		len = full + 0.7
	elseif what == "rundraw" then -- drawing while running, aimed off to one side (variant = degrees)
		input.forward = 16
		local face = tonumber(parts[3]) or 70
		for i = 0, 100 do table.insert(events, { t = i / 100, f = function() Animator.hold(a, true, math.min(1, i / 60), 0, face) end }) end
	elseif what:sub(1, 3) == "sig" then
		local k = what:sub(5)
		local act = set.signature[k]
		local s = if k == "Beam" then 2 else act.len
		doAction(0, act, s, if k == "Spin" then 2 else 0)
		len = s
	elseif what == "jump" then
		len = 1.15
		input.forward = 10
	elseif what == "dash" then
		len = 0.6
		input.forward = 16
		table.insert(events, {
			t = 0.05,
			f = function()
				Motion.dash(a.mind, tonumber(parts[3]) or 0, if tonumber(parts[3] or "") then 0 else 1)
			end,
		})
	elseif what == "start" then -- from standing into a run and back
		len = 1.6
		table.insert(events, { t = 0.2, f = function() input.forward = 16 end })
		table.insert(events, { t = 1, f = function() input.forward = 0 end })
	elseif what == "turn" then
		len = 1
		input.yawRate = 4
	end
	local dt = 1 / 120
	local frames = {}
	local count = tonumber(parts[4] or "") or 10
	local x = 0
	local function tick()
		x += input.forward * dt
		Animator.update(a, input, dt)
	end
	for _ = 1, warm / dt do
		tick()
	end
	local t, shot = 0, 0
	local last, worst = nil, {} -- largest turn (degrees) in 1/60 s, to find twitching
	local track = {}
	while t <= len + 1e-6 do
		for _, e in events do
			if not e.done and t >= e.t - 1e-6 then
				e.done = true
				e.f()
			end
		end
		if what == "jump" then
			local tj = t - 0.05
			local air = tj > 0 and tj < 0.72
			input.grounded = not air
			input.up = if air then 50 - tj * 139 else 0
		end
		tick()
		local out = Rig.solve(D, a.pose, {})
		if process.env.CHECK then
			local b = bodies(out)
			b.Weapon = (if set.string then b.LeftHand else b.RightHand) * out.Grip
			if last then
				for _, k in { "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Weapon" } do
					local _, angle = (last[k]:Inverse() * b[k]):ToAxisAngle()
					worst[k] = math.max(worst[k] or 0, math.deg(math.abs(angle)) * 2)
				end
			end
			last = b
		end
		if t >= shot * len / (count - 1) - 1e-6 then
			local b = bodies(out)
			local c = check(b)
			local f = {
				t = round(t),
				x = round(x),
				y = if what == "jump" and not input.grounded
					then round(math.max(0, 50 * (t - 0.05) - 69.5 * (t - 0.05) ^ 2))
					else 0,
				parts = {},
				pose = { Lg = a.pose.Lg, Sg = a.pose.Sg, Sd = a.pose.Sd },
			}
			for k, v in b do
				f.parts[k] = pack(v)
			end
			local hand = if set.string then b.LeftHand else b.RightHand
			f.weapon = pack(hand * at(0, -0.2, 0) * out.Grip * CFrame.Angles(math.rad(-90), 0, 0))
			if input.swim and Animator.stowed(a) then
				f.weapon = pack(b.UpperTorso * Rig.stowed(D, kind))
				f.stowed = true
			end
			if input.flat == 1 then -- lying in the water, head ahead
				f.flat = true
			end
			f.check = c
			table.insert(frames, f)
			shot += 1
		end
		t += dt
	end
	table.insert(
		scenes,
		{ name = args[n], kind = kind, frames = frames, worst = worst, rest = if set.string then set.string.rest else nil }
	)
end
if process.env.CHECK then
	for _, sc in scenes do
		local m = { Left = { 0, 0 }, Right = { 0, 0 } }
		for _, f in sc.frames do for s, v in f.check do m[s] = { math.max(m[s][1], v[1]), math.max(m[s][2], v[2]) } end end
		print(string.format("%-26s left: %.2f in body, wrist %3.0f   right: %.2f in body, wrist %3.0f", sc.name, m.Left[1], m.Left[2], m.Right[1], m.Right[2]))
		local w = sc.worst
		print(string.format("%-26s turn per frame  left: arm %3.0f fore %3.0f hand %3.0f   right: arm %3.0f fore %3.0f hand %3.0f   weapon %3.0f", "", w.LeftUpperArm, w.LeftLowerArm, w.LeftHand, w.RightUpperArm, w.RightLowerArm, w.RightHand, w.Weapon))
		sc.worst = nil
	end
end
fs.writeFile(args[1], serde.encode("json", { size = SIZE, scenes = scenes }))
