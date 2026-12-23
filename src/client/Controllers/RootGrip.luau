--!strict
-- What the forest does with a fallen player (dan 2026-12-23): roots break out of the earth, wind around the body and
-- pull it under. Every client plays it for every player it can see. The real body is only hidden; a still copy of it
-- is what sinks, so physics and the network have no say in it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VfxArt = require(ReplicatedStorage:WaitForChild("Shared").Config.VfxArt)
local Fx = require(script.Parent.Fx)
local Vfx = require(script.Parent.Vfx)

local RootGrip = {}

-- seconds after the death
local CLAWS_AT, CLAWS_UP = 0.02, 0.3 -- the big curled roots break out
local COILS_AT, COILS_UP = 0.12, 0.62 -- thin ones wind up the body
local PULL_AT, PULL_TIME = 0.95, 1.05
RootGrip.Seconds = PULL_AT + PULL_TIME

local FAR = 220 -- studs from the camera: not worth playing beyond
local CLAWS = 6
local COILS, LINKS = 3, 24
local BARK = { Color3.fromRGB(92, 62, 50), Color3.fromRGB(112, 76, 58), Color3.fromRGB(78, 54, 46) }
local VEIN = Color3.fromRGB(58, 150, 146) -- the Home Tree's own light

local rng = Random.new()

type Link = { part: Part, from: number, to: number, thick: number }
type Coil = { links: { Link }, start: number, turns: number, reach: number, lift: number }
type Claw = { part: Part, prop: VfxArt.Prop, foot: CFrame, scale: number, late: number }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function backOut(a: number): number
	a = math.clamp(a, 0, 1) - 1
	return 1 + 2.4 * a * a * a + 1.4 * a * a
end

local function groundUnder(pos: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local world = Workspace:FindFirstChild("World")
	local creatures = world and world:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 1.5, 0), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position else nil
end

local function newPart(parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Fabric
	p.Size = Vector3.one * 0.05
	p.Parent = parent
	return p
end

-- A copy of the body as it stands right now: nothing in it runs, collides or falls apart.
local function stillCopy(char: Model): (Model?, { BasePart }, { CFrame })
	local was = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = was
	local parts: { BasePart }, places: { CFrame } = {}, {}
	if not copy then
		return nil, parts, places
	end
	copy.Name = "Fallen"
	for _, d in copy:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("JointInstance")
			or d:IsA("WeldConstraint")
			or d:IsA("Constraint")
			or d:IsA("Sound")
			or d:IsA("Highlight")
			or d:IsA("BillboardGui")
			or d:IsA("Actor")
		then
			d:Destroy()
		end
	end
	for _, d in copy:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			table.insert(parts, d)
			table.insert(places, d.CFrame)
		end
	end
	for _, tag in CollectionService:GetTags(copy) do
		CollectionService:RemoveTag(copy, tag)
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then -- it stays because clothes need one
		hum.EvaluateStateMachine = false
		hum.BreakJointsOnDeath = false
		hum.RequiresNeck = false
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.Health = hum.MaxHealth
	end
	return copy, parts, places
end

local function hide(char: Model)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.Transparency = 1
		elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Light") then
			d.Enabled = false
		end
	end
end

local function buildClaws(folder: Instance, foot: Vector3, height: number): { Claw }
	local out: { Claw } = {}
	local turn = rng:NextNumber(0, 6)
	for i = 1, CLAWS do
		local a = turn + i / CLAWS * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local spot = foot + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(2, 2.7)
		local prop = VfxArt.Roots[rng:NextInteger(1, #VfxArt.Roots)]
		local p = newPart(folder)
		Fx.wear(p, prop, 1)
		table.insert(out, {
			part = p,
			prop = prop,
			-- they bend towards +X, so +X looks at the body
			foot = CFrame.new((groundUnder(spot) or spot))
				* CFrame.Angles(0, math.pi - a + rng:NextNumber(-0.35, 0.35), 0)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.3, -0.12)),
			scale = height * rng:NextNumber(0.55, 0.85) / prop.size.Y,
			late = rng:NextNumber(0, 0.12),
		})
	end
	return out
end

local function buildCoils(folder: Instance): { Coil }
	local out: { Coil } = {}
	local turn = rng:NextNumber(0, 6)
	for i = 1, COILS do
		local links: { Link } = {}
		local vein = i == 1 -- one of them carries the tree's light
		for n = 1, LINKS do
			local p = newPart(folder)
			p.Color = BARK[(i + n // 5) % #BARK + 1]
			local along = (n - 1) / LINKS
			table.insert(links, {
				part = p,
				from = along,
				to = n / LINKS,
				thick = 0.62 - 0.42 * along,
			})
			if vein then
				local core = newPart(folder)
				core.Material = Enum.Material.Neon
				core.Color = VEIN
				core.CastShadow = false
				-- the same stretch of the coil, thinner and standing a little proud of the bark
				table.insert(
					links,
					{ part = core, from = along, to = n / LINKS, thick = -(0.13 - 0.07 * along) }
				)
			end
		end
		table.insert(out, {
			links = links,
			start = turn + i / COILS * math.pi * 2,
			turns = (if i % 2 == 0 then -1 else 1) * rng:NextNumber(1.35, 1.75),
			reach = rng:NextNumber(0.8, 0.98),
			lift = rng:NextNumber(-0.15, 0.15),
		})
	end
	return out
end

-- Where a coil runs: out of the earth beside the feet, then around the body, closer and closer.
local function onCoil(c: Coil, s: number, height: number, tight: number): Vector3
	local a = c.start + s * c.turns * math.pi * 2
	local wide = 1.25 * tight + 1.5 * (1 - s) ^ 3
	return Vector3.new(
		math.cos(a) * wide,
		-0.5 + s * (height * c.reach + 0.5) + math.sin(s * 9 + c.start) * 0.16 + c.lift,
		math.sin(a) * wide
	)
end

-- Plays it for this body. Returns the spot the camera should rest on, or nil when there is no ground to be pulled into.
function RootGrip.take(char: Model): Vector3?
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	if (root.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then
		return nil
	end
	local ground = groundUnder(root.Position)
	if not ground then
		return nil
	end
	local copy, parts, places = stillCopy(char)
	if not copy then
		return nil
	end
	local foot = ground :: Vector3
	local head = copy:FindFirstChild("Head")
	local low = root.Position.Y - 3
	local height = 5.2
	if head and head:IsA("BasePart") then
		local hum = char:FindFirstChildOfClass("Humanoid")
		low = root.Position.Y - root.Size.Y / 2 - (if hum then hum.HipHeight else 2)
		height = math.clamp(head.Position.Y + head.Size.Y / 2 - low, 3, 8)
	end
	local fall = math.max(0, low - foot.Y) -- caught in the air: down to the ground first
	local base = CFrame.new(root.Position.X, low, root.Position.Z)
	for i, cf in places do
		places[i] = base:ToObjectSpace(cf)
	end

	local folder = Instance.new("Folder")
	folder.Name = "RootGrip"
	folder.Parent = Workspace
	hide(char)
	copy.Parent = folder
	local claws = buildClaws(folder, foot, height)
	local coils = buildCoils(folder)
	local look = root.CFrame.Rotation

	Fx.quad({
		tex = VfxArt.Tex.crack,
		cf = CFrame.new(foot + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
		size = 4,
		to = 9,
		color = Color3.fromRGB(44, 32, 28),
		life = RootGrip.Seconds + 0.6,
		alpha = 0.9,
		hold = 0.8,
		emission = 0,
		influence = 1,
	})
	Vfx.dust(foot, 10, 4)
	Fx.sound("root_burst", foot, 1, nil, 0.85)
	task.delay(PULL_AT, function()
		Vfx.dust(foot, 14, 5)
		Fx.sound("root_burst", foot, 0.9, nil, 0.62)
	end)
	task.delay(PULL_AT + PULL_TIME * 0.62, Vfx.dust, foot, 10, 3)

	local seconds = RootGrip.Seconds
	Fx.run(seconds, function(alpha)
		if not folder.Parent then
			return false
		end
		local t = alpha * seconds
		local pull = math.clamp((t - PULL_AT) / PULL_TIME, 0, 1)
		-- one hard tug, a breath, then all the way down
		local sunk = (0.2 * smooth(pull / 0.22) + 0.8 * smooth((pull - 0.3) / 0.7) ^ 1.25) * (height + 1.4)
		local tight = 1 - 0.24 * smooth((t - COILS_UP) / 0.3)
		local held = smooth((t - COILS_AT) / COILS_UP)
		local drop = fall * (1 - smooth(t / 0.3))

		-- the body strains against them, then goes limp as it sinks
		local fight = held * (1 - pull) * 0.055
		local pose = CFrame.new(foot.X, foot.Y + drop - sunk, foot.Z)
			* look
			* CFrame.Angles(math.sin(t * 17) * fight + 0.12 * held, 0, math.sin(t * 13 + 1) * fight)
			* look:Inverse()
		local now = table.create(#places, CFrame.identity)
		for i, cf in places do
			now[i] = pose * cf
		end
		Workspace:BulkMoveTo(parts, now, Enum.BulkMoveMode.FireCFrameChanged)

		for _, c in claws do
			local up = backOut((t - CLAWS_AT - c.late) / CLAWS_UP)
			local tall = c.prop.size.Y * c.scale
			-- they lean in with the pull and follow the body down
			local cf = c.foot
				* CFrame.new(0, -tall * 1.15 * (1 - up) - smooth((pull - 0.35) / 0.65) * tall * 1.2, 0)
				* CFrame.Angles(0, 0, -0.35 * smooth(held * 0.5 + pull))
			Fx.poseProp(c.part, c.prop, cf, c.scale)
		end

		local grown = math.clamp((t - COILS_AT) / COILS_UP, 0, 1)
		grown = 1 - (1 - grown) ^ 1.6
		local origin = Vector3.new(foot.X, foot.Y - sunk, foot.Z)
		for _, c in coils do
			for _, l in c.links do
				local tip = math.min(l.to, grown)
				if tip <= l.from + 1e-3 then
					l.part.Transparency = 1
					continue
				end
				local a = origin + onCoil(c, l.from, height, tight)
				local b = origin + onCoil(c, tip, height, tight)
				local mid = (a + b) / 2
				local thick, core = l.thick, false
				if thick < 0 then
					thick = -thick
					core = true
					local out = Vector3.new(mid.X - foot.X, 0, mid.Z - foot.Z)
					if out.Magnitude > 0.01 then
						mid += out.Unit * (0.29 - 0.19 * l.from) -- just out of the bark
						-- stays parallel to its link
						local shift = mid - (a + b) / 2
						a += shift
						b += shift
					end
				end
				-- still thin where it is still growing
				thick *= math.clamp((grown - l.from) * 5, 0.25, 1)
				l.part.Transparency = 0
				l.part.Size =
					Vector3.new(thick, thick, (b - a).Magnitude * (if core then 1.3 else 1) + thick * 0.45)
				l.part.CFrame = CFrame.lookAt(mid, b) * CFrame.Angles(0, 0, l.from * 7)
			end
		end
		return true
	end, function()
		folder:Destroy()
	end)
	return foot + Vector3.new(0, 2.2, 0)
end

return RootGrip
