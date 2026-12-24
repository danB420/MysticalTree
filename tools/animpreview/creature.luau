-- lune run tools/animpreview/creature.luau <out.json> <scene> ...
-- Plays creatures with the real animation code on rigs built from the tables of the world generators.
-- A scene: Model:what[:frames[:arg]]   what = idle | go (arg = studs/s) | turn | hit | die | hop | <attack id>
-- Also prints how far feet slide while they stand (studs per step) and how fast the legs go round.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local load = require("./load")
local CreatureRig, CreatureMotion = load("CreatureRig"), load("CreatureMotion")

local INFO = {
	StarDeer = { "deer", 4.4 }, GiganticRabbit = { "rabbit", 3.4 }, WitchFrog = { "frog", 1.5 }, GoldenBarnOwl = { "owl", 2.6 },
	Foxcat = { "foxcat", 2.3 }, LongTailSquirrel = { "squirrel", 1.6 }, EtherealStagling = { "stagling", 4.4 }, RuneBear = { "bear", 7 },
}
-- kind, move, windup, strike, recover, speed, repeats
local ATTACKS = {
	starfall = { "Volley", "starcall", 0.8, 0, 1.6 }, antler_charge = { "Charge", nil, 0.9, 0.7, 0.9, 42 }, antler_jab = { "Melee", nil, 0.55, 0, 0.3 },
	burrow_stomp = { "Burrow", "burrow", 0.65, 1, 1.7 }, rear_stomp = { "Slam", nil, 1.1, 0, 1 }, pounce = { "Leap", nil, 0.7, 0.7, 0.8, 24 }, kick = { "Melee", nil, 0.6, 0, 0.35 },
	hex_hop = { "Leap", "hexhop", 0.85, 0.7, 1.5, 20 }, bog_spit = { "Projectile", nil, 0.7, 0, 0.4 }, tongue_lash = { "Beam", nil, 0.6, 0, 0.3 },
	golden_flash = { "Nova", "flash", 1.15, 0, 1.9 }, talon_dive = { "Swoop", nil, 0.9, 0.5, 1.6, 45 },
	foxfire_flurry = { "Charge", "flurry", 0.75, 0.33, 1.8, 58 }, agile_jump = { "Leap", nil, 0.55, 0.6, 0.7, 26 }, claw_swipe = { "Melee", nil, 0.45, 0, 0.3 },
	tail_cyclone = { "Spin", "cyclone", 0.9, 2, 2.2, 12 }, branch_swipe = { "Slam", nil, 0.85, 0, 0.9 }, nip = { "Melee", nil, 0.45, 0, 0.3 },
	mane_gust = { "Wave", "gust", 0.95, 0, 1.5 }, rune_rear = { "Slam", "rear", 1.2, 0, 1.4 }, swipe = { "Melee", "swipe", 0.6, 0, 0.5 },
	bear_charge = { "Charge", nil, 0.9, 0.8, 1.5, 44 }, stun = { nil, nil, 0, 0, 1.2 },
}

local function vec(s) local p = string.split(s, ",") return Vector3.new(tonumber(p[1]), tonumber(p[2]), tonumber(p[3])) end
local function rowsOf(name)
	local out = {}
	for _, file in { "ForestCreatures", "BeastCreatures" } do
		for line in string.gmatch(fs.readFile(`tools/worldgen/{file}.luau`), "[^\n]+") do
			local c = string.split(line, "|")
			if c[1] == name and #c >= 6 and c[#c] ~= "Glow" then table.insert(out, c) end
		end
	end
	return out
end

local function build(name)
	local info, scale = INFO[name], 1
	local root = Instance.new("Part") root.Name = "HumanoidRootPart" root.CFrame = CFrame.new(0, info[2], 0)
	local parts, rest = { [""] = root }, {}
	local rows = rowsOf(name)
	local function joint(jname, p0, p1, at, holder)
		local j = Instance.new("Motor6D") j.Name = jname j.Part0 = p0 j.Part1 = p1
		j.C0 = p0.CFrame:ToObjectSpace(CFrame.new(at)) j.C1 = p1.CFrame:ToObjectSpace(CFrame.new(at)) j.Parent = holder
	end
	for _, c in rows do
		local p = Instance.new("Part") p.Name = c[2] p.Size = vec(c[6]) p.CFrame = CFrame.new(vec(c[5])) * CFrame.Angles(0, math.pi, 0)
		parts[c[2]], rest[c[2]] = p, p.CFrame
	end
	joint("Root", root, parts.Body, root.CFrame.Position, root)
	for _, c in rows do if c[2] ~= "Body" then joint(c[2], parts[c[3]], parts[c[2]], vec(c[4]), parts.Body) end end
	return info[1], assert(CreatureRig.measure(root, parts.Body)), rows, info[2]
end

local function round(v) return math.floor(v * 1000 + 0.5) / 1000 end
local function pack(cf) local o = {} for i, v in { cf:GetComponents() } do o[i] = round(v) end return o end

local scenes = {}
for n = 2, #process.args do
	local a = string.split(process.args[n], ":")
	local name, what, count, arg = a[1], a[2], tonumber(a[3] or "") or 12, tonumber(a[4] or "")
	local style, rig, rows, rootY = build(name)
	local mind = CreatureMotion.new(n * 7 + 3)
	local input = { right = 0, forward = 0, up = 0, yawRate = 0, state = "Idle", serverTime = 0, hopping = false }
	local len, warm = 4, 3
	local plan = {}
	local atk = ATTACKS[what]
	if what == "go" then
		input.forward = arg or 10 input.state = "Chase"
		local s = CreatureMotion.STYLES[style]
		len = if style == "frog" then 0.85 elseif style == "owl" then 1.6 else 1 / (CreatureMotion.cadence(s, rig.size, input.forward, if input.forward > (s.walk + s.run) / 2 then 1 else 0))
		input.hopping = style == "frog"
	elseif what == "turn" then input.yawRate = arg or 4 input.state = "Chase" len = 0.7
	elseif what == "hit" then len = 0.6 table.insert(plan, { 0, function() CreatureMotion.hit(mind, arg or 1) end })
	elseif what == "die" then len = 1.1 table.insert(plan, { 0, function() input.state = "Dead" end })
	elseif atk then
		len = atk[3] + atk[4] + atk[5] + 0.15
		local function phase(at, state, seconds, speed)
			table.insert(plan, { at, function() input.state, input.seconds, input.attack, input.move, input.forward = state, seconds, atk[1], atk[2], speed or 0 end })
		end
		if atk[3] > 0 then phase(0, "Windup", atk[3]) end
		if atk[4] > 0 then phase(atk[3], "Strike", atk[4], atk[6]) end
		phase(atk[3] + atk[4], "Recover", atk[5])
		table.insert(plan, { len - 0.15, function() input.state, input.attack = "Chase", nil end })
	end
	local dt, t, x, shot = 1 / 60, 0, 0, 0
	local frames, planted, slip, land = {}, {}, 0, 0
	local out = {}
	local function tick()
		local v = input.forward
		if input.hopping then -- moved by the server: only in the air
			local p = ((input.serverTime - 0.1) % 0.85) / 0.85
			input.forward = if p >= 0.22 and p < 0.78 then v / 0.56 else 0
		end
		x += input.forward * dt
		input.serverTime += dt
		CreatureMotion.update(mind, style, rig, input, dt)
		input.forward = v
		CreatureRig.solve(rig, mind.pose, CFrame.identity, out)
	end
	for _ = 1, warm / dt do tick() end
	local x0 = x
	while t <= len + 1e-6 do
		for _, e in plan do if not e.done and t >= e[1] - 1e-6 then e.done = true e[2]() end end
		tick()
		-- parts in the world: the same maths the joints do
		local X = { Body = CFrame.new(0, rootY, 0) * out.Root * CFrame.new(0, -rootY, 0) }
		for _ = 1, 5 do for _, c in rows do
			if not X[c[2]] and X[c[3]] and out[c[2]] then local at = vec(c[4]) X[c[2]] = X[c[3]] * CFrame.new(at) * out[c[2]] * CFrame.new(-at) end
		end end
		for _, leg in rig.legs do
			local f = X[leg.name] * (leg.foot + Vector3.new(0, rootY, 0))
			local wz = f.Z - x
			if f.Y < 0.04 * rig.size and planted[leg.name] then slip += math.abs(wz - planted[leg.name]) land += dt end
			planted[leg.name] = if f.Y < 0.04 * rig.size then wz else nil
		end
		if t >= shot * len / (count - 1) - 1e-6 then
			local f = { t = round(t), x = round(x), parts = {}, y = 0 }
			if input.state == "Strike" and atk and atk[1] == "Leap" then local k = (t - atk[3]) / atk[4] f.y = round(math.max(0, 4 * k * (1 - k) * 196 * atk[4] ^ 2 / 8)) end
			for k, cf in X do f.parts[k] = pack(cf) end
			table.insert(frames, f) shot += 1
		end
		t += dt
	end
	if what == "go" and land > 0 then print(string.format("%-18s %5.1f studs/s  %.2f strides/s  feet on the ground slip %.2f studs/s", name, input.forward, 1 / len, slip / land)) end
	table.insert(scenes, { name = process.args[n], model = name, size = rig.size, height = rootY, frames = frames })
end
fs.writeFile(process.args[1], serde.encode("json", { scenes = scenes }))
