-- lune run tools/animpreview/player.luau <out.json> <scene> ...
-- Plays scenes with the real animation code on a standard R15 body and writes where every part is, frame by frame.
-- A scene: type:what[:variant]  (what = idle run sprint walk back strafe jump dash turn combo heavy hold sig=<Kind>)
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
local D = Rig.Standard

local SIZE = {
	Head = { 1.2, 1.2, 1.2 },
	UpperTorso = { 2, 1.6, 1 },
	LowerTorso = { 2, 0.4, 1 },
	UpperArm = { 1, 1.169, 1 },
	LowerArm = { 1, 1.052, 1 },
	Hand = { 1, 0.3, 1 },
	UpperLeg = { 1, 1.217, 1 },
	LowerLeg = { 1, 1.193, 1 },
	Foot = { 1, 0.3, 1 },
}
local function at(x, y, z)
	return CFrame.new(x, y, z)
end

-- forward kinematics: exactly what the joints do in the game
local function bodies(t)
	local b = {}
	local hrp = at(0, 0, 0)
	b.LowerTorso = hrp * at(0, -1, 0) * t.Root * at(0, 0.2, 0)
	b.UpperTorso = b.LowerTorso * at(0, 0.2, 0) * t.Waist * at(0, 0.8, 0)
	b.Head = b.UpperTorso * at(0, 0.8, 0) * t.Neck * at(0, 0.6, 0)
	for i, s in { "Left", "Right" } do
		local o = if i == 1 then -1 else 1
		b[s .. "UpperArm"] = b.UpperTorso * at(o, 0.563, 0) * t[s .. "Shoulder"] * at(o * 0.5, -0.394, 0)
		b[s .. "LowerArm"] = b[s .. "UpperArm"] * at(0, -0.334, 0) * t[s .. "Elbow"] * at(0, -0.259, 0)
		b[s .. "Hand"] = b[s .. "LowerArm"] * at(0, -0.501, 0) * t[s .. "Wrist"] * at(0, -0.125, 0)
		b[s .. "UpperLeg"] = b.LowerTorso * at(o * 0.5, -0.2, 0) * t[s .. "Hip"] * at(0, -0.421, 0)
		b[s .. "LowerLeg"] = b[s .. "UpperLeg"] * at(0, -0.401, 0) * t[s .. "Knee"] * at(0, -0.379, 0)
		b[s .. "Foot"] = b[s .. "LowerLeg"] * at(0, -0.547, 0) * t[s .. "Ankle"] * at(0, -0.102, 0)
	end
	return b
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
		if t >= shot * len / (count - 1) - 1e-6 then
			local b = bodies(out)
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
			f.weapon = pack(hand * at(0, -0.2, 0) * CFrame.Angles(math.rad(-90), 0, 0))
			table.insert(frames, f)
			shot += 1
		end
		t += dt
	end
	table.insert(
		scenes,
		{ name = args[n], kind = kind, frames = frames, rest = if set.string then set.string.rest else nil }
	)
end
fs.writeFile(args[1], serde.encode("json", { size = SIZE, scenes = scenes }))
