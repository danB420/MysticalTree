--!strict
-- The fairies of Lotus Lake. At night a few drift over the water; during the ritual (Systems/FairyRitual) the whole
-- flight dances in circles, eights and spirals, the lake glows brighter and light circles open on the shore.
-- Purely visual: positions are a function of the server clock, so every player sees the same dance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.FairyRitual)
local DayCycle = require(Shared.Logic.DayCycle)
local ForestSky = require(script.Parent.ForestSky)
local Net = require(Shared.Net.Net)
local Menus = require(script.Parent.Menus)

local FLIGHT = 24 -- fairies in the dance
local STROLL = 9 -- of them, out on an ordinary night
local PATTERN_SECONDS = 24
local SHOW_DIST = 420
local GOLD = Color3.fromRGB(255, 232, 160)
local TAU = 2 * math.pi

local FairyDance = {}

type Fairy = { part: BasePart, light: PointLight?, trail: Trail, pos: Vector3, seen: number }

-- Dance figures: u = 0..1 place in the flight, t = seconds. Offsets from the lake centre.
local FIGURES: { (u: number, t: number) -> Vector3 } = {
	function(u, t) -- two counter-turning rings
		local inner = u < 0.4
		local a = u * TAU * 2.5 + t * (if inner then -0.55 else 0.4)
		local r = if inner then 20 else 40
		return Vector3.new(math.cos(a) * r, 9 + 3 * math.sin(a * 3 + t * 1.4), math.sin(a) * r)
	end,
	function(u, t) -- figure of eight
		local a = u * TAU + t * 0.42
		return Vector3.new(math.sin(a) * 52, 9 + 4 * math.cos(a * 2 + t * 0.3), math.sin(a * 2) * 24)
	end,
	function(u, t) -- rising spiral
		local k = (u + t * 0.045) % 1
		local a = k * TAU * 3 + t * 0.5
		local r = 38 * (1 - k * 0.72)
		return Vector3.new(math.cos(a) * r, 4 + k * 30, math.sin(a) * r)
	end,
	function(u, t) -- five-petalled flower
		local a = u * TAU + t * 0.25
		local r = 26 + 20 * math.cos(a * 5)
		return Vector3.new(math.cos(a) * r, 8 + 2.5 * math.sin(t * 1.2 + u * 12), math.sin(a) * r)
	end,
}

local function stroll(i: number, t: number): Vector3
	local s = i * 2.399
	local r = 34 + 22 * math.sin(t * 0.05 + s * 3)
	local a = s + t * 0.06 * (if i % 2 == 0 then 1 else -1)
	return Vector3.new(
		math.cos(a) * r,
		6 + 3 * math.sin(t * 0.5 + s) + math.sin(t * 1.7 + s),
		math.sin(a) * r
	)
end

local function makeFairy(folder: Folder, i: number): Fairy?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local tpl = assets and assets:FindFirstChild("Fairy")
	if not tpl or not tpl:IsA("BasePart") then
		return nil
	end
	local p = tpl:Clone()
	p.Size *= 2.2
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local look: any = p:FindFirstChildOfClass("SurfaceAppearance")
	if look then -- warm golden light, as in the references
		look.Color = Color3.fromRGB(255, 236, 190)
		look.EmissiveTint = Color3.fromRGB(255, 214, 130)
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 1.3
	trail.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 160, 230))
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.WidthScale = NumberSequence.new(1, 0.1)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Parent = p
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = "rbxassetid://133095730784250"
	spark.Rate = 7
	spark.Lifetime = NumberRange.new(0.8, 1.6)
	spark.Speed = NumberRange.new(0.2, 0.8)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.Size = NumberSequence.new(0.35, 0)
	spark.Color = ColorSequence.new(GOLD)
	spark.LightEmission = 1
	spark.LightInfluence = 0
	spark.Brightness = 2
	spark.Parent = p
	local light: PointLight? = nil
	if i % 4 == 1 then
		local l = Instance.new("PointLight")
		l.Color = GOLD
		l.Range = 22
		l.Brightness = 1.2
		l.Parent = p
		light = l
	end
	p.Parent = folder
	return { part = p, light = light, trail = trail, pos = Vector3.zero, seen = 0 }
end

-- A circle of light on the shore: ring of sparkles, soft column, glow on the ground.
local function dressCircle(c: Instance)
	if not c:IsA("BasePart") then
		return
	end
	local r = Config.CircleRadius
	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Size = Vector3.one * 0.2
	ring.CFrame = CFrame.new(c.Position)
	ring.Transparency = 1
	ring.Anchored = true
	ring.CanCollide, ring.CanQuery, ring.CanTouch = false, false, false
	local n = 20
	for i = 1, n do
		local a = i / n * TAU
		local at = Instance.new("Attachment")
		at.Position = Vector3.new(math.cos(a) * r, 0.3, math.sin(a) * r)
		at.Parent = ring
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxassetid://133095730784250"
		e.Rate = 5
		e.Lifetime = NumberRange.new(1, 2)
		e.Speed = NumberRange.new(1.5, 3)
		e.SpreadAngle = Vector2.new(6, 6)
		e.Size = NumberSequence.new(0.7, 0)
		e.Color = ColorSequence.new(if i % 2 == 0 then GOLD else Color3.fromRGB(130, 210, 255))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Brightness = 2.5
		e.Parent = at
	end
	local l = Instance.new("PointLight")
	l.Color = GOLD
	l.Range = 26
	l.Brightness = 0.8
	l.Parent = ring
	ring.Parent = c
end

function FairyDance.start()
	local folder = Instance.new("Folder")
	folder.Name = "Fairies"
	folder.Parent = workspace
	local flight: { Fairy } = {}
	Net.listen("SeedEvent", function(ev)
		if type(ev) ~= "table" then
			return
		end
		if ev.t == "ritualstart" then
			local root = workspace.CurrentCamera.CFrame.Position
			if root.X > 280 then -- only told to players out in the forest
				Menus.toast(
					"The fairies are dancing over Lotus Lake. Join them in the circles of light.",
					GOLD,
					6
				)
			end
		elseif ev.t == "ritual" then
			if ev.count >= ev.needed then
				Menus.toast("The fairies trust you. They leave you a Soul Seed.", GOLD, 5)
			else
				Menus.toast(`The fairies welcome you ({ev.count}/{ev.needed})`, GOLD, 3)
			end
		end
	end)
	local world = workspace:WaitForChild("World", 30)
	if world then
		task.spawn(function()
			local circles = world:WaitForChild("RitualCircles", 60)
			if circles then
				for _, c in circles:GetChildren() do
					dressCircle(c)
				end
				circles.ChildAdded:Connect(dressCircle)
			end
		end)
	end
	RunService.Heartbeat:Connect(function(dt)
		local _, _, dark = DayCycle.now()
		local start = workspace:GetAttribute("RitualStart")
		local dancing = type(start) == "number" and start > 0
		ForestSky.Ritual = math.clamp(ForestSky.Ritual + (if dancing then dt else -dt) / 4, 0, 1)
		local cam = workspace.CurrentCamera.CFrame.Position
		local far = (cam - Config.LakeCenter).Magnitude > SHOW_DIST
		local want = if far or dark < 0.7 then 0 elseif dancing then FLIGHT else STROLL
		while #flight < want do
			local f = makeFairy(folder, #flight + 1)
			if not f then
				return
			end
			table.insert(flight, f)
		end
		while #flight > want do
			local f = table.remove(flight) :: Fairy
			f.part:Destroy()
		end
		if want == 0 then
			return
		end
		local now = workspace:GetServerTimeNow()
		local t = if dancing then now - (start :: number) else now % 10000
		local step = t / PATTERN_SECONDS
		local fig, nextFig =
			FIGURES[math.floor(step) % #FIGURES + 1], FIGURES[(math.floor(step) + 1) % #FIGURES + 1]
		local mix = math.clamp((step % 1 - 0.82) / 0.18, 0, 1) -- glide into the next figure
		mix = mix * mix * (3 - 2 * mix)
		for i, f in flight do
			local target: Vector3
			if dancing then
				local u = (i - 1) / FLIGHT
				target = fig(u, t):Lerp(nextFig(u, t), mix)
			else
				target = stroll(i, t)
			end
			target += Config.LakeCenter
			if f.seen == 0 then
				f.pos = target
				f.seen = 1
			end
			local before = f.pos
			f.pos = before:Lerp(target, 1 - math.exp(-dt * 3))
			local d = f.pos - before
			local flat = Vector3.new(d.X, 0, d.Z)
			local cf = if flat.Magnitude > 1e-3 then CFrame.lookAt(f.pos, f.pos + flat) else CFrame.new(f.pos)
			f.part.CFrame = cf * CFrame.Angles(0.3 * math.sin(now * 16 + i), math.pi / 2, 0) -- the mesh faces +X; quick wing shimmer
		end
	end)
end

return FairyDance
