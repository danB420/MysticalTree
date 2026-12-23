--!strict
-- The Guardian's court: a round ruin in an ancient grove. One copy per party, built when first needed and kept.
-- Uses ServerStorage.HubKit.BossArena (origin = middle of the floor) when it exists; otherwise the court is made here from
-- facets and forest kit pieces. An invisible wall keeps everyone inside either way.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Boss)
local LowPoly = require(script.Parent.LowPoly)

export type Arena = { site: number, model: Model, floor: Vector3 }

local Arena = {}

local TAU = math.pi * 2
local STONE = Color3.fromRGB(104, 98, 126)
local STONE_DARK = Color3.fromRGB(74, 68, 98)
local MOSS = Color3.fromRGB(70, 104, 66)
local SOIL = Color3.fromRGB(58, 62, 58)
local BARK = Color3.fromRGB(78, 58, 66)
local RUNE = Color3.fromRGB(178, 112, 255)
local TEAL = Color3.fromRGB(96, 226, 172)

local arenas: { [number]: Arena } = {}
local building: { [number]: boolean } = {}

function Arena.centre(site: number): Vector3
	return Config.SiteOrigin + Config.SiteStep * (site - 1)
end

-- Where fighter i of n appears, facing the boss in the middle.
function Arena.entry(arena: Arena, i: number, n: number): CFrame
	local a = math.pi + (i - (n + 1) / 2) * 0.16
	local at = arena.floor
		+ Vector3.new(math.cos(a), 0, math.sin(a)) * Config.EntryDistance
		+ Vector3.new(0, 4, 0)
	return CFrame.lookAt(at, Vector3.new(arena.floor.X, at.Y, arena.floor.Z))
end

local function ring(c: Vector3, r: number, a: number, y: number): Vector3
	return c + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

local function invisibleWall(m: Model, c: Vector3)
	local n = 32
	local r = Config.CourtRadius + 2
	for i = 1, n do
		local a = i / n * TAU
		local p = LowPoly.part(
			m,
			Vector3.new(TAU * r / n + 3, 130, 4),
			CFrame.lookAt(ring(c, r, a, 60), c + Vector3.new(0, 60, 0)),
			{ color = STONE, solid = true }
		)
		p.Name = "Bound"
		p.Transparency = 1
		p.CanQuery = false
		p.CastShadow = false
	end
end

local function paving(m: Model, c: Vector3, rng: Random)
	-- the floor everyone stands on is one flat slab; the paving is thin dressing on top of it
	LowPoly.part(
		m,
		Vector3.new(8, 176, 176),
		CFrame.new(c - Vector3.new(0, 4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		{ color = SOIL, solid = true, material = Enum.Material.SmoothPlastic },
		Enum.PartType.Cylinder
	).Name =
		"Floor"
	local radii = { 9, 17, 25.5, 34.5, 44, 54 }
	for k = 2, #radii do
		local r0, r1 = radii[k - 1], radii[k]
		local mid = (r0 + r1) / 2
		local n = math.floor(TAU * mid / 9.5)
		for i = 1, n do
			-- the older the ring, the more stones are missing and moss shows
			if rng:NextNumber() > 0.1 + 0.055 * k then
				local a = (i + (k % 2) * 0.5) / n * TAU
				local w = TAU * mid / n - rng:NextNumber(0.4, 1)
				local color = if rng:NextNumber() < 0.16
					then MOSS
					else STONE:Lerp(STONE_DARK, rng:NextNumber(0, 0.8))
				LowPoly.part(
					m,
					Vector3.new(w, 0.5, r1 - r0 - 0.6),
					CFrame.lookAt(ring(c, mid, a, -0.17), c - Vector3.new(0, 0.17, 0))
						* CFrame.Angles(rng:NextNumber(-0.01, 0.01), rng:NextNumber(-0.05, 0.05), 0),
					{ color = color, vary = 0.05 }
				)
			end
		end
		task.wait()
	end
	-- the seal in the middle
	LowPoly.part(
		m,
		Vector3.new(0.5, 17, 17),
		CFrame.new(c - Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		{ color = STONE },
		Enum.PartType.Cylinder
	)
	for k = 0, 3 do
		LowPoly.part(
			m,
			Vector3.new(7.6, 0.16, 0.7),
			CFrame.new(c + Vector3.new(0, 0.06, 0))
				* CFrame.Angles(0, math.rad(45 + 90 * k), 0)
				* CFrame.new(0, 0, 3.8),
			{ color = RUNE }
		)
	end
	LowPoly.light(m, c + Vector3.new(0, 3, 0), RUNE, 26, 0.6)
end

local function cliffs(m: Model, c: Vector3, rng: Random)
	local n, rows = 30, 4
	local heights = { -1, 9, 20, 30, 38 } -- by row, from the ground up
	local outs = { 73, 75, 78, 84, 98 }
	local pts: { [number]: { [number]: Vector3 } } = {}
	for j = 0, rows do
		pts[j] = {}
		for i = 0, n - 1 do
			local a = i / n * TAU
			local r = outs[j + 1] + (if j == 0 then rng:NextNumber(0, 2) else rng:NextNumber(0, 6))
			pts[j][i] = ring(
				c,
				r,
				a + rng:NextNumber(-0.03, 0.03),
				heights[j + 1] + rng:NextNumber(-2.5, 2.5) * j / 2
			)
		end
	end
	LowPoly.skin(m, n, rows, function(i, j)
		return pts[j][i]
	end, function(_, j)
		local color = if j == rows - 1 then MOSS elseif rng:NextNumber() < 0.14 * j then MOSS else STONE_DARK
		return { color = color, vary = 0.1, thick = 1.5 }
	end)
end

local function grove(m: Model, c: Vector3, rng: Random)
	-- eight rune stones, some broken; they stand outside the ring the boss fights in
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * TAU
		local cf = CFrame.lookAt(ring(c, 64, a, 0), c)
			* CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.1, 0.1))
		if not LowPoly.prop("RuneStone", cf, m, { height = 13, solid = true }) then
			LowPoly.runeStone(m, cf, rng:NextNumber(11, 15), i % 3 == 0, STONE, RUNE)
		end
	end
	-- great roots come down over the cliffs
	for i = 1, 10 do
		local a = i / 10 * TAU + 0.12
		local side = rng:NextNumber(-0.12, 0.12)
		LowPoly.root(m, {
			ring(c, 96, a, 41),
			ring(c, 84, a + side * 0.3, 37),
			ring(c, 77, a + side * 0.6, 24),
			ring(c, 74.5, a + side, 11),
			ring(c, 71, a + side * 1.5, 2),
			ring(c, 64, a + side * 2.4, -0.6),
		}, rng:NextNumber(4, 6.5), 1.6, { color = BARK, vary = 0.08 })
	end
	for i = 1, 4 do
		local a = i / 4 * TAU + 0.45
		local s = rng:NextNumber(0.55, 0.75)
		LowPoly.kit(
			if i % 2 == 0 then "RootArchA" else "RootArchB",
			CFrame.new(ring(c, 74, a, -1.5)) * CFrame.Angles(0, -a + math.pi / 2, 0),
			m,
			{ scale = s, solid = false, veins = 0.9 }
		)
	end
	-- old trees look down from the rim
	local trees = { "AncientTree", "Oak", "WillowGrand", "Yew", "Cedar", "Stilt" }
	for i = 1, 9 do
		local a = i / 9 * TAU + 0.2
		LowPoly.kit(
			trees[(i - 1) % #trees + 1],
			CFrame.new(ring(c, rng:NextNumber(94, 106), a, 33)) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0),
			m,
			{ scale = rng:NextNumber(0.75, 1), solid = false, veins = 0.8 }
		)
	end
	task.wait()
	-- boulders and plants soften the foot of the cliff
	local rocks = { "BoulderBig", "MossRockA", "MossRockB", "RockSlabs" }
	for i = 1, 14 do
		local a = i / 14 * TAU + rng:NextNumber(-0.1, 0.1)
		local cf = CFrame.new(ring(c, rng:NextNumber(70, 74), a, -0.8))
			* CFrame.Angles(0, rng:NextNumber(0, TAU), 0)
		if
			not LowPoly.kit(rocks[i % #rocks + 1], cf, m, { scale = rng:NextNumber(0.3, 0.6), solid = false })
		then
			local s = rng:NextNumber(5, 9)
			LowPoly.part(
				m,
				Vector3.new(s, s * 0.7, s * 0.8),
				cf * CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)),
				{ color = STONE_DARK, vary = 0.1 }
			)
		end
	end
	local plants = {
		"Fern",
		"FernBig",
		"GrassTuft",
		"FlowersViolet",
		"MushBellViolet",
		"MushTrumpetTeal",
		"MossPatch",
		"Clover",
	}
	for i = 1, 46 do
		local a = rng:NextNumber(0, TAU)
		LowPoly.kit(
			plants[i % #plants + 1],
			CFrame.new(ring(c, rng:NextNumber(57, 71), a, 0)) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0),
			m,
			{ scale = rng:NextNumber(0.7, 1.2), solid = false }
		)
	end
	-- the way in: the shrine arch behind the fighters
	local gate = CFrame.lookAt(ring(c, 69, math.pi, 0), c)
	if not LowPoly.prop("GuardianShrine", gate, m, { height = 26, solid = false }) then
		LowPoly.kit("ArchC", gate, m, { scale = 1.1, solid = false, veins = 1 })
	end
	-- light: violet from the runes, green-teal from the living roots
	for i = 1, 6 do
		local a = i / 6 * TAU
		LowPoly.light(m, ring(c, 66, a, 12), if i % 2 == 0 then TEAL else RUNE, 44, 0.65)
	end
end

local function motes(m: Model, c: Vector3)
	local p =
		LowPoly.part(m, Vector3.new(130, 26, 130), CFrame.new(c + Vector3.new(0, 14, 0)), { color = RUNE })
	p.Name = "Motes"
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Name = "ArenaMotes"
	e.Texture = "rbxassetid://133095730784250"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 26
	e.Lifetime = NumberRange.new(4, 8)
	e.Speed = NumberRange.new(0.3, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Color = ColorSequence.new(RUNE, TEAL)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = p
end

local function floorAt(m: Model, c: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { m }
	params.RespectCanCollide = true
	-- beside the middle: a kit may carry an ornament on the seal itself
	local hit = Workspace:Raycast(c + Vector3.new(20, 60, 6), Vector3.new(0, -120, 0), params)
	return Vector3.new(c.X, if hit then hit.Position.Y else c.Y, c.Z)
end

-- The arena of this site; builds it on first use (yields a few frames).
function Arena.get(site: number): Arena
	while building[site] do
		task.wait()
	end
	local have = arenas[site]
	if have then
		return have
	end
	building[site] = true
	local c = Arena.centre(site)
	local model: Model
	local walled = false -- the kit's court brings its own ring wall
	local hub = ServerStorage:FindFirstChild("HubKit")
	local src = hub and hub:FindFirstChild("BossArena")
	local world = Workspace:FindFirstChild("World") or Workspace
	if src and src:IsA("Model") then
		model = src:Clone()
		model:PivotTo(CFrame.new(c))
		model.Parent = world
		walled = model:FindFirstChild("RingWall") ~= nil
	else
		model = Instance.new("Model")
		model.Parent = world
		local rng = Random.new(site * 7 + 3)
		local ok, err = pcall(function()
			paving(model, c, rng)
			cliffs(model, c, rng)
			grove(model, c, rng)
			motes(model, c)
		end)
		if not ok then
			warn(`[Bosses] arena dressing: {err}`)
		end
	end
	model.Name = `BossArena{site}`
	if not walled then
		invisibleWall(model, c)
	end
	for _, d in model:GetChildren() do
		if d.Name == "RingWall" and d:IsA("BasePart") then
			local out = (d.Position - c) * Vector3.new(1, 0, 1)
			if out.Magnitude > 1 then
				d.Position += out.Unit * (Config.CourtRadius + d.Size.Z / 2 - out.Magnitude)
			end
		end
	end
	for _, d in model:GetDescendants() do
		-- world tags that only make sense on the map (discoveries, gates) must not repeat in every copy
		for _, tag in CollectionService:GetTags(d) do
			if tag == "BossGate" or tag == "Discovery" or tag == "Station" then
				CollectionService:RemoveTag(d, tag)
			end
		end
	end
	local arena: Arena = { site = site, model = model, floor = floorAt(model, c) }
	arenas[site] = arena
	building[site] = nil
	return arena
end

return Arena
