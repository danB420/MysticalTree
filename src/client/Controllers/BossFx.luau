--!strict
-- What the Guardian does to the ground, on screen: warnings that fill up until the blow lands (amber = leave, green =
-- safe), erupting roots, the running shock wave, spores, vine cages, pods, the great call, and the light that leaves the
-- husk at the end. Fed by GameEvent "boss" with phase "fx" (Systems/Bosses/Guardian). Presentation only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local HazardFx = require(script.Parent.HazardFx)

local WARN = Color3.fromRGB(255, 176, 84)
local FILL = Color3.fromRGB(236, 96, 58)
local SAFE = Color3.fromRGB(112, 228, 172)
local ROOT = Color3.fromRGB(104, 74, 54)
local ROOT_LIGHT = Color3.fromRGB(142, 104, 74)
local EARTH = Color3.fromRGB(122, 98, 72)
local THORN = Color3.fromRGB(86, 112, 62)
local LIME = Color3.fromRGB(168, 236, 64)
local GOLD = Color3.fromRGB(255, 214, 132)
local HOT = Color3.fromRGB(255, 150, 235)
local RING = 66 -- the court's wall; nothing is drawn behind it
local TAU = math.pi * 2
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- lays a cylinder down
local AWAY = CFrame.new(0, -9000, 0)

local BossFx = {}

local rng = Random.new()
local holder: Folder? = nil
local centre = Vector3.zero

type Zone = { folder: Folder, kind: string, at: Vector3 }
local zones: { Zone } = {}

local function open(kind: string, at: Vector3): Folder
	local root = holder
	if not root or not root.Parent then
		root = Instance.new("Folder")
		root.Name = "BossFx"
		root.Parent = Workspace
		holder = root
	end
	local f = Instance.new("Folder")
	f.Name = kind
	f.Parent = root
	table.insert(zones, { folder = f, kind = kind, at = at })
	return f
end

local function close(f: Folder)
	for i, z in zones do
		if z.folder == f then
			table.remove(zones, i)
			break
		end
	end
	f:Destroy()
end

local function closeWhere(test: (Zone) -> boolean)
	for i = #zones, 1, -1 do
		local z = zones[i]
		if test(z) then
			table.remove(zones, i)
			z.folder:Destroy()
		end
	end
end

local function dress(
	p: BasePart,
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	transparency: number
)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = transparency
	p.Parent = parent
end

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, transparency: number?): Part
	local p = Instance.new("Part")
	dress(p, parent, size, cf, color, transparency or 0)
	return p
end

local function wedge(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	transparency: number?
): WedgePart
	local p = Instance.new("WedgePart")
	dress(p, parent, size, cf, color, transparency or 0)
	return p
end

local function disc(
	parent: Instance,
	at: Vector3,
	radius: number,
	lift: number,
	color: Color3,
	t: number
): Part
	local d = math.max(0.1, radius * 2)
	local p =
		block(parent, Vector3.new(0.08, d, d), CFrame.new(at + Vector3.new(0, lift, 0)) * FLAT, color, t)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function onFloor(v: any, floor: number): Vector3
	return if typeof(v) == "Vector3"
		then Vector3.new(v.X, floor, v.Z)
		else Vector3.new(centre.X, floor, centre.Z)
end

local function points(list: any, floor: number): { Vector3 }
	local out: { Vector3 } = {}
	if type(list) == "table" then
		for _, p in list do
			if typeof(p) == "Vector3" then
				table.insert(out, onFloor(p, floor))
			end
		end
	end
	return out
end

-- Warnings ---------------------------------------------------------------------------------------------------------

-- A circle that fills from the middle; full = the blow lands.
local function circle(
	kind: string,
	at: Vector3,
	radius: number,
	seconds: number,
	color: Color3?,
	fillColor: Color3?
)
	local f = open(kind, at)
	local edge = disc(f, at, radius, 0.1, color or WARN, 0.55)
	disc(f, at, radius * 0.955, 0.13, FILL:Lerp(Color3.new(0, 0, 0), 0.55), 0.62)
	local fill = disc(f, at, 0.1, 0.18, fillColor or FILL, 0.45)
	Fx.run(seconds, function(a)
		if not f.Parent then
			return false
		end
		local d = math.max(0.1, radius * 1.91 * a)
		fill.Size = Vector3.new(0.08, d, d)
		edge.Transparency = 0.5 - 0.3 * a * (0.5 + 0.5 * math.sin(a * seconds * 14))
		return nil
	end, function()
		close(f)
	end)
end

-- A fan made of flat wedges, two for each slice.
type Slice = { part: WedgePart, dir: Vector3, side: Vector3, up: Vector3 }
local function fan(
	parent: Instance,
	dir: Vector3,
	angle: number,
	color: Color3,
	t: number
): ({ Slice }, number)
	local n = math.max(2, math.ceil(angle / 20))
	local half = math.rad(angle / n / 2)
	local list: { Slice } = {}
	for i = 1, n do
		local turn = math.rad(-angle / 2) + half * (2 * i - 1)
		local d = CFrame.Angles(0, turn, 0):VectorToWorldSpace(dir)
		for _, s in { -1, 1 } do
			local side = Vector3.new(-d.Z, 0, d.X) * s
			table.insert(list, {
				part = wedge(parent, Vector3.one * 0.1, AWAY, color, t),
				dir = d,
				side = side,
				up = side:Cross(d),
			})
		end
	end
	return list, half
end

local function spread(list: { Slice }, half: number, at: Vector3, radius: number)
	local wide = math.max(0.05, radius * math.tan(half))
	for _, s in list do
		s.part.Size = Vector3.new(0.08, wide, math.max(0.05, radius))
		s.part.CFrame = CFrame.fromMatrix(at + s.dir * radius / 2 + s.side * wide / 2, s.up, s.side, s.dir)
	end
end

local function sector(at: Vector3, dir: Vector3, radius: number, angle: number, seconds: number)
	local f = open("sector", at)
	local back, half = fan(f, dir, angle, WARN, 0.6)
	spread(back, half, at + Vector3.new(0, 0.1, 0), radius)
	local fill = fan(f, dir, angle, FILL, 0.45)
	Fx.run(seconds, function(a)
		if not f.Parent then
			return false
		end
		spread(fill, half, at + Vector3.new(0, 0.18, 0), math.max(0.1, radius * a))
		return nil
	end, function()
		close(f)
		-- the arm goes by: a gust of earth along the rim
		for i = -2, 2 do
			local d = CFrame.Angles(0, math.rad(angle * 0.2 * i), 0):VectorToWorldSpace(dir)
			Fx.sparks(at + d * radius * 0.8 + Vector3.new(0, 1.5, 0), EARTH, 8, 26)
		end
		Fx.sound("swing", at + dir * 8, 1.2, nil, 0.55)
		Fx.shake(0.7, 0.3)
	end)
end

-- Blows ------------------------------------------------------------------------------------------------------------

local function impact(at: Vector3, radius: number, toxic: boolean)
	if toxic then
		Fx.groundRing(at, radius, LIME, 0.6)
		HazardFx.cloud(at, radius, 1.4, 9)
		Fx.sound("arcane", at, 0.8, nil, 0.8)
		return
	end
	Fx.groundRing(at, radius, EARTH, 0.55)
	Fx.groundRing(at, radius * 0.6, GOLD, 0.4)
	Fx.clip("hit_heavy", at, 0.9, 0.55)
	Fx.shake(1.8, 0.55)
	local n = if Fx.reduced() then 6 else 14
	local f = open("impact", at)
	type Rock = { part: WedgePart, out: Vector3, size: number, up: number, spin: number }
	local rocks: { Rock } = {}
	for i = 1, n do -- clods fly up along the rim and fall back
		local a = i / n * TAU + rng:NextNumber(-0.2, 0.2)
		local size = rng:NextNumber(0.9, 2.4)
		table.insert(rocks, {
			part = wedge(
				f,
				Vector3.new(size, size * 0.8, size * 1.2),
				AWAY,
				if i % 3 == 0 then ROOT else EARTH
			),
			out = Vector3.new(math.cos(a), 0, math.sin(a)),
			size = size,
			up = rng:NextNumber(5, 11),
			spin = rng:NextNumber(-7, 7),
		})
	end
	Fx.run(0.95, function(a)
		if not f.Parent then
			return false
		end
		for _, r in rocks do
			local y = r.up * 4 * a * (1 - a) - r.size * a * a
			r.part.CFrame = CFrame.new(at + r.out * radius * (0.35 + 0.65 * a) + Vector3.new(0, y, 0))
				* CFrame.Angles(a * r.spin, r.spin, a * r.spin * 0.6)
		end
		return nil
	end, function()
		close(f)
	end)
end

local function wave(at: Vector3, radius: number, speed: number, width: number, reach: number)
	local last = math.min(reach, (at - centre).Magnitude + RING)
	local seconds = (last - radius) / math.max(1, speed)
	if seconds <= 0 then
		return
	end
	local n = if Fx.reduced() then 24 else 36
	local f = open("wave", at)
	local crest: { BasePart } = {}
	local cfs: { CFrame } = table.create(n, AWAY)
	for i = 1, n do
		crest[i] = wedge(f, Vector3.one, AWAY, if i % 2 == 0 then WARN else GOLD:Lerp(EARTH, 0.45), 0.12)
	end
	local resized = -1
	Fx.run(seconds, function(a)
		if not f.Parent then
			return false
		end
		local r = radius + speed * seconds * a
		if os.clock() - resized > 0.08 then
			resized = os.clock()
			local size = Vector3.new(TAU * r / n * 1.12, 2.4, width)
			for _, p in crest do
				p.Size = size
			end
		end
		for i = 1, n do
			local turn = i / n * TAU
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local p = at + out * r
			if (p - centre).Magnitude > RING then
				cfs[i] = AWAY
			else -- the tall side leads
				cfs[i] = CFrame.lookAlong(p + Vector3.new(0, 1.1, 0), -out)
			end
		end
		Workspace:BulkMoveTo(crest, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		return nil
	end, function()
		close(f)
	end)
end

-- Roots break through the floor along a line, one after another from the boss outwards, and sink again.
local function erupt(at: Vector3, dir: Vector3, length: number, width: number)
	local f = open("roots", at)
	local n = math.floor(length / (if Fx.reduced() then 9 else 5.5))
	type Spike = { part: WedgePart, at: Vector3, turn: CFrame, tall: number, delay: number }
	local spikes: { Spike } = {}
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for i = 1, n do
		local tall = rng:NextNumber(4.5, 8.5)
		local w = rng:NextNumber(1.6, 2.8)
		table.insert(spikes, {
			part = wedge(f, Vector3.new(w, tall, w * 1.2), AWAY, if i % 2 == 0 then ROOT else ROOT_LIGHT),
			at = at + dir * (i / n * length) + side * rng:NextNumber(-0.32, 0.32) * width,
			turn = CFrame.Angles(
				rng:NextNumber(-0.35, 0.35),
				rng:NextNumber(0, TAU),
				rng:NextNumber(-0.35, 0.35)
			),
			tall = tall,
			delay = i / n * 0.16,
		})
	end
	Fx.run(1.25, function(a)
		if not f.Parent then
			return false
		end
		local t = a * 1.25
		for _, s in spikes do
			local up = math.clamp((t - s.delay) / 0.1, 0, 1)
			local down = math.clamp((t - 0.75 - s.delay) / 0.35, 0, 1)
			local y = s.tall * (0.42 * up * (1 - down) - 0.55 * (1 - up) - 0.55 * down)
			s.part.CFrame = CFrame.new(s.at + Vector3.new(0, y, 0)) * s.turn
		end
		return nil
	end, function()
		close(f)
	end)
	Fx.sparks(at + dir * length * 0.5 + Vector3.new(0, 1, 0), EARTH, 14, 30)
end

local function lanes(ev: any, at: Vector3, seconds: number)
	local length, width = tonumber(ev.length) or 60, tonumber(ev.width) or 7
	local f = open("lanes", at)
	local dirs: { Vector3 } = {}
	local fills: { Part } = {}
	for _, d in if type(ev.dirs) == "table" then ev.dirs else {} do
		if typeof(d) == "Vector3" and d.Magnitude > 0.1 then
			local dir = d.Unit
			table.insert(dirs, dir)
			local mid = CFrame.lookAlong(at + dir * length / 2 + Vector3.new(0, 0.1, 0), dir)
			block(f, Vector3.new(width, 0.08, length), mid, WARN, 0.58)
			table.insert(fills, block(f, Vector3.new(width * 0.9, 0.08, 0.1), AWAY, FILL, 0.42))
			if ev.charge then -- arrows on the floor: it is coming this way
				for i = 1, 3 do
					local tip = at + dir * length * i / 4 + Vector3.new(0, 0.24, 0)
					for _, s in { -1, 1 } do
						block(
							f,
							Vector3.new(0.9, 0.08, width * 0.55),
							CFrame.lookAlong(tip, dir)
								* CFrame.Angles(0, s * math.rad(48), 0)
								* CFrame.new(0, 0, width * 0.24),
							GOLD,
							0.25
						)
					end
				end
			end
		end
	end
	Fx.run(seconds, function(a)
		if not f.Parent then
			return false
		end
		for i, p in fills do
			local l = math.max(0.1, length * a)
			p.Size = Vector3.new(width * 0.9, 0.08, l)
			p.CFrame = CFrame.lookAlong(at + dirs[i] * l / 2 + Vector3.new(0, 0.17, 0), dirs[i])
		end
		return nil
	end, function()
		close(f)
		if ev.erupt then
			for _, dir in dirs do
				erupt(at, dir, length, width)
			end
			Fx.clip("hit_heavy", at, 0.8, 0.7)
			Fx.shake(1.2, 0.45)
		elseif ev.charge then
			Fx.shake(1, 0.8)
		end
	end)
end

-- Spores fly in high arcs; where they land the poison stays a while.
local function spores(ev: any, floor: number)
	local from = if typeof(ev.from) == "Vector3" then ev.from else centre
	local radius, seconds = tonumber(ev.radius) or 7, tonumber(ev.seconds) or 1.2
	local linger = tonumber(ev.linger) or 4
	Fx.sound("cast_burst", from, 1, nil, 0.8)
	for _, at in points(ev.points, floor) do
		circle("spores", at, radius, seconds, LIME, Color3.fromRGB(120, 176, 52))
		local f = open("spore", at)
		local ball = block(f, Vector3.one * 2.6, CFrame.new(from), LIME, 0.1)
		ball.Shape = Enum.PartType.Ball
		Fx.run(seconds, function(a)
			if not f.Parent then
				return false
			end
			ball.CFrame = CFrame.new(from:Lerp(at, a) + Vector3.new(0, 20 * 4 * a * (1 - a), 0))
			return nil
		end, function()
			close(f)
			Fx.sound("arcane", at, 0.5, nil, 1.2)
			HazardFx.cloud(at, radius, linger, if Fx.reduced() then 6 else 9)
		end)
	end
end

-- Vines rise round a spot, close, and burst into thorns.
local function vines(ev: any, floor: number)
	local radius, seconds = tonumber(ev.radius) or 7, tonumber(ev.seconds) or 1
	local thorns = tonumber(ev.thorns) or 1.35
	for _, at in points(ev.points, floor) do
		circle("vines", at, radius, seconds)
		local f = open("cage", at)
		local n = if Fx.reduced() then 6 else 9
		local bars: { WedgePart } = {}
		for i = 1, n do
			bars[i] = wedge(f, Vector3.new(1.1, 7, 1.5), AWAY, if i % 2 == 0 then THORN else ROOT)
		end
		local total = seconds + thorns
		Fx.run(total, function(a)
			if not f.Parent then
				return false
			end
			local t = a * total
			local up = math.clamp((t - seconds * 0.75) / (seconds * 0.25 + 0.05), 0, 1)
			local tight = math.clamp((t - seconds) / thorns, 0, 1)
			for i, bar in bars do
				local turn = i / n * TAU
				local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
				local foot = at + out * radius * 0.95
				bar.CFrame = CFrame.lookAt(foot, at)
					* CFrame.new(0, -4 + 7 * up, 0)
					* CFrame.Angles(-math.rad(14 + 34 * tight), 0, math.sin(t * 9 + i) * 0.05)
			end
			return nil
		end, function()
			close(f)
			Fx.groundRing(at, radius, THORN, 0.4)
			Fx.sparks(at + Vector3.new(0, 1.5, 0), Color3.fromRGB(188, 214, 118), 22, 34)
			Fx.clip("bow_pinned_root", at, 0.5, 1.1)
		end)
	end
end

local function podfall(ev: any, floor: number)
	local seconds = tonumber(ev.seconds) or 1.5
	for _, at in points(ev.points, floor) do
		circle("podfall", at, tonumber(ev.radius) or 5, seconds)
		local f = open("falling", at)
		local pod = block(f, Vector3.new(4, 5, 4), AWAY, LIME:Lerp(THORN, 0.4))
		pod.Shape = Enum.PartType.Ball
		Fx.run(seconds, function(a)
			if not f.Parent then
				return false
			end
			local k = math.clamp((a - 0.6) / 0.4, 0, 1)
			pod.CFrame = CFrame.new(at + Vector3.new(0, 60 * (1 - k * k) + 2, 0))
			return nil
		end, function()
			close(f)
			Fx.groundRing(at, 7, EARTH, 0.4)
			Fx.sparks(at + Vector3.new(0, 1, 0), LIME, 12, 20)
			Fx.clip("frog_spit_splat", at, 0.6, 0.7)
			Fx.shake(0.5, 0.25)
		end)
	end
end

-- The great call: the whole court lights up except the circles of its own spirit light.
local function call(ev: any, floor: number, seconds: number)
	local at = onFloor(ev.pos, floor)
	circle("call", at, RING, seconds)
	Fx.clip("creature_telegraph", nil, 0.6, 0.6)
	local radius = tonumber(ev.safeRadius) or 9
	for _, p in points(ev.safe, floor) do
		local f = open("call", p)
		disc(f, p, radius, 0.24, SAFE, 0.25)
		disc(f, p, radius * 0.9, 0.28, SAFE:Lerp(Color3.new(1, 1, 1), 0.35), 0.45)
		local veil = disc(f, p + Vector3.new(0, 9, 0), radius * 0.96, 0, SAFE, 0.86)
		veil.Size = Vector3.new(18, radius * 1.92, radius * 1.92)
		local light = Instance.new("PointLight")
		light.Color = SAFE
		light.Range = 26
		light.Brightness = 1.1
		light.Shadows = false
		light.Parent = veil
		Fx.run(seconds + 0.5, function(a)
			if not f.Parent then
				return false
			end
			veil.Transparency = 0.85 + 0.05 * math.sin(a * seconds * 5)
			return nil
		end, function()
			close(f)
		end)
	end
end

local function nova(at: Vector3)
	Fx.clip("hit_heavy", nil, 0.9, 0.45)
	Fx.shake(2.4, 0.9)
	local f = open("nova", at)
	local dome = block(f, Vector3.one, CFrame.new(at), GOLD, 0.35)
	dome.Shape = Enum.PartType.Ball
	Fx.run(0.6, function(a)
		if not f.Parent then
			return false
		end
		local k = 1 - (1 - a) ^ 2
		dome.Size = Vector3.one * math.max(1, RING * 2 * k)
		dome.Transparency = 0.4 + 0.6 * a
		return nil
	end, function()
		close(f)
	end)
end

-- The boss itself ----------------------------------------------------------------------------------------------------

-- Its heart: the rune on its chest, wherever the animation has taken it.
local function topOf(model: any): Vector3?
	if typeof(model) ~= "Instance" or not model:IsA("Model") or not model.Parent then
		return nil
	end
	local lamp = model:FindFirstChild("GlowLight", true)
	local bone = lamp and lamp.Parent
	if lamp and lamp:IsA("Attachment") and bone and bone:IsA("Bone") then
		return (bone.TransformedWorldCFrame * lamp.CFrame).Position
	end
	local cf, size = model:GetBoundingBox()
	return cf.Position + Vector3.new(0, size.Y * 0.35, 0)
end

-- Its runes tell how it is: bright and golden while it calls, dim while its guard is down, hotter as the fight goes on.
local function runes(model: any, fight: any)
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		-- not streamed in yet when the fight began
		for _, m in CollectionService:GetTagged("Creature") do
			if m:GetAttribute("FightId") == fight and m:GetAttribute("Boss") then
				model = m
			end
		end
	end
	local glow = typeof(model) == "Instance" and model:FindFirstChild("Glow")
	if not glow or not glow:IsA("BasePart") then
		return
	end
	local lamp = model:FindFirstChild("GlowLight", true)
	local light = lamp and lamp:FindFirstChildWhichIsA("Light")
	local base = glow.Color
	local shown: string? = nil
	local function refresh()
		local phase = tonumber(model:GetAttribute("Phase")) or 1
		local calling = model:GetAttribute("Attack") == "call" and model:GetAttribute("State") == "Windup"
		local color, brightness = base:Lerp(HOT, (phase - 1) * 0.28), 0.9 + 0.35 * phase
		local mood = `calm{phase}`
		if calling then
			color, brightness, mood = GOLD, 4, "call"
		elseif model:GetAttribute("Open") == true then
			color, brightness, mood = base:Lerp(Color3.new(0.12, 0.1, 0.16), 0.6), 0.3, "open"
		elseif model:GetAttribute("Enraged") == true then
			color, mood = FILL, "enraged"
		end
		if mood == shown then
			return
		end
		shown = mood
		local pace = TweenInfo.new(if calling then 1.2 else 0.4)
		TweenService:Create(glow, pace, { Color = color }):Play()
		if light then
			TweenService:Create(light, pace, { Color = color, Brightness = brightness }):Play()
		end
	end
	for _, name in { "Phase", "Attack", "State", "Open", "Enraged" } do
		model:GetAttributeChangedSignal(name):Connect(refresh) -- gone with the model
	end
	refresh()
end

-- The light goes home: its runes go out, it falls apart, and the heap pales to nothing while motes rise.
local function release(ev: any, at: Vector3)
	Fx.clip("kill_soul_release", nil, 0.7, 0.8)
	local f = open("release", at)
	local lamp = block(f, Vector3.one, CFrame.new(at + Vector3.new(0, 14, 0)), GOLD, 1)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lamp
	local husk = ev.model
	type Piece = { part: BasePart, from: number }
	local pieces: { Piece } = {}
	if typeof(husk) == "Instance" then
		for _, d in husk:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(pieces, { part = d, from = d.Transparency })
			elseif d:IsA("Light") then
				TweenService:Create(d, TweenInfo.new(4), { Brightness = 0 }):Play()
			end
		end
	end
	local glow = if typeof(husk) == "Instance" then husk:FindFirstChild("Glow") else nil
	if glow and glow:IsA("BasePart") then
		glow.Color = GOLD
		TweenService:Create(glow, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Color = Color3.fromRGB(58, 52, 66),
		}):Play()
	end
	task.delay(2.85, function() -- the blocks reach the ground (guardian_clips.death)
		if f.Parent then
			impact(at, 13, false)
		end
	end)
	local nextMotes = 0
	Fx.run(6.5, function(a)
		if not f.Parent then
			return false
		end
		local t = a * 6.5
		light.Brightness = 1.6 * math.sin(math.min(1, t / 6) * math.pi)
		if t >= nextMotes and t < 5.6 then
			nextMotes = t + 0.3
			for _ = 1, 3 do
				Fx.motes(
					at + Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(1, 22), rng:NextNumber(-9, 9)),
					if rng:NextNumber() < 0.6 then GOLD else SAFE,
					8
				)
			end
		end
		local fade = math.clamp((t - 3.9) / 2.4, 0, 1)
		if fade > 0 then
			for _, p in pieces do
				p.part.Transparency = p.from + (1 - p.from) * fade
			end
		end
		return nil
	end, function()
		close(f)
	end)
end

local function draw(ev: any)
	local floor = tonumber(ev.floor) or centre.Y
	local at = onFloor(ev.pos, floor)
	local radius = tonumber(ev.radius) or 16
	local seconds = math.clamp(tonumber(ev.seconds) or 1, 0.1, 20)
	local fx = ev.fx
	if fx == "sector" then
		local dir = if typeof(ev.dir) == "Vector3" and ev.dir.Magnitude > 0.1
			then ev.dir.Unit
			else Vector3.xAxis
		sector(at, dir, radius, math.clamp(tonumber(ev.angle) or 200, 10, 360), seconds)
	elseif fx == "ring" then
		circle(if ev.id then "pod" else "ring", at, radius, seconds)
	elseif fx == "impact" then
		impact(at, radius, ev.toxic == true)
	elseif fx == "wave" then
		wave(at, radius, tonumber(ev.speed) or 27, tonumber(ev.width) or 5, tonumber(ev.reach) or RING * 2)
	elseif fx == "lanes" then
		lanes(ev, at, seconds)
	elseif fx == "cast" then
		local top = topOf(ev.model)
		if top then
			Fx.motes(top, LIME, 26)
			Fx.clip("creature_telegraph", top, 0.6, 0.8)
		end
	elseif fx == "spores" then
		spores(ev, floor)
	elseif fx == "vines" then
		vines(ev, floor)
	elseif fx == "podfall" then
		podfall(ev, floor)
	elseif fx == "podbroken" then
		closeWhere(function(z)
			return z.kind == "pod" and (z.at - at).Magnitude < 4
		end)
		Fx.groundRing(at, radius, SAFE, 0.7)
		Fx.motes(at + Vector3.new(0, 2, 0), SAFE, 30)
		Fx.sound("pickup", at, 1.2)
	elseif fx == "bossheal" then
		local top = topOf(ev.model)
		if top and typeof(ev.from) == "Vector3" then
			for i = 0, 4 do
				task.delay(i * 0.09, Fx.streak, ev.from + Vector3.new(0, 3, 0), top, LIME, 0.9, 0.4)
			end
		end
	elseif fx == "call" then
		call(ev, floor, seconds)
	elseif fx == "nova" then
		nova(at)
	elseif fx == "heartbreak" then
		local top = topOf(ev.model)
		if top then
			Fx.sparks(top, GOLD, 40, 46)
			Fx.motes(top, GOLD, 24)
			Fx.clip("hit_heavy", top, 1, 0.9)
		end
		Fx.shake(1.6, 0.5)
		closeWhere(function(z)
			return z.kind == "call"
		end)
	elseif fx == "crash" then
		impact(at, 12, false)
	elseif fx == "stagger" then
		closeWhere(function(z)
			return z.kind == "sector" or z.kind == "ring" or z.kind == "lanes" or z.kind == "call"
		end)
		local top = topOf(ev.model)
		if top then
			Fx.motes(top, GOLD, 20)
			Fx.sound("stun", top)
		end
	elseif fx == "release" then
		release(ev, at)
	end
end

function BossFx.start()
	Net.listen("GameEvent", function(ev: any)
		if type(ev) ~= "table" or ev.t ~= "boss" then
			return
		end
		if ev.phase == "start" and typeof(ev.centre) == "Vector3" then
			centre = ev.centre
			task.delay(0.5, runes, ev.model, ev.fight)
		elseif ev.phase == "fx" then
			draw(ev)
		elseif ev.phase == "out" or ev.phase == "end" then
			closeWhere(function(z)
				return z.kind ~= "release"
			end)
		end
	end)
end

return BossFx
