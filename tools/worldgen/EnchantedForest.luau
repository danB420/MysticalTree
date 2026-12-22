--!strict
-- Enchanted Forest biome generator (2026-12-22 rebuild, dan's approved references). Run in Studio Edit mode.
-- Uses ServerStorage.ForestKit (models from tools/forestkit, origin on the ground). One continuous forest on the
-- wedge +X +-45 deg, r 300..1060, with seven areas joined by winding paths and a waterway:
-- Willow Woods, Flower Meadow, Lotus Lake (centre), Waterfall Glade, Mushroom Hollow, Root Passage, Ancient Grove.
-- Leaves never collide (owner rule); trunks, arches and rocks do. The hub is not touched.

local ServerStorage = game:GetService("ServerStorage")
local Terrain = workspace.Terrain
local RNG = Random.new(20261222)

local EF = {}

local R_IN, R_OUT, HALF = 296, 1060, 45
local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end
local AREAS = {
	Willow = { c = polar(455, 20), r = 125 },
	Meadow = { c = polar(500, -25), r = 82 },
	Lake = { c = polar(655, 1), r = 112 },
	Falls = { c = polar(812, 27), r = 78 },
	Hollow = { c = polar(765, -31), r = 70 },
	Passage = { c = polar(880, -21), r = 70 },
	Grove = { c = polar(945, 2), r = 120 },
}
EF.areas = AREAS
local LAKE = AREAS.Lake.c

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function flatDist(ax: number, az: number, b: Vector3): number
	return math.sqrt((ax - b.X) ^ 2 + (az - b.Z) ^ 2)
end

-- Polylines ------------------------------------------------------------------------------------------------
local function curve(pts: { Vector3 }, step: number): { Vector3 }
	local out = {}
	for i = 1, #pts - 1 do
		local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, #pts)]
		local n = math.max(2, math.ceil((p2 - p1).Magnitude / step))
		for k = 0, n - 1 do
			local t = k / n
			table.insert(
				out,
				0.5
					* (
						2 * p1
						+ (p2 - p0) * t
						+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
						+ (3 * p1 - p0 - 3 * p2 + p3) * t ^ 3
					)
			)
		end
	end
	table.insert(out, pts[#pts])
	return out
end
local PATHS = {
	-- entrance -> Willow Woods -> lake north shore -> Waterfall Glade -> Ancient Grove
	{
		polar(282, 0),
		polar(330, 3),
		polar(385, 12),
		polar(440, 13),
		polar(490, 22),
		polar(560, 20),
		polar(620, 16),
		polar(690, 17),
		polar(745, 21),
		polar(790, 21),
		polar(835, 14),
		polar(880, 10),
		polar(925, 4),
	},
	-- entrance -> Flower Meadow -> Mushroom Hollow -> Root Passage -> Ancient Grove
	{
		polar(330, 3),
		polar(375, -9),
		polar(430, -20),
		polar(490, -23),
		polar(560, -28),
		polar(630, -25),
		polar(700, -30),
		polar(765, -30),
		polar(820, -26),
		polar(870, -21),
		polar(905, -14),
		polar(925, -6),
		polar(925, 4),
	},
	-- meadow -> lake south shore; lake shore walk -> Root Passage
	{
		polar(490, -23),
		polar(520, -14),
		polar(545, -7),
		polar(572, -13),
		polar(640, -14),
		polar(720, -12),
		polar(790, -14),
		polar(870, -21),
	},
	-- west lake landing between the two shore paths
	{ polar(440, 13), polar(480, 6), polar(535, 1), polar(545, -7) },
}
-- waterway: falls pool -> lake -> hub river, all at water level 0
local STREAMS = {
	{
		polar(850, 29),
		polar(832, 29),
		polar(800, 27),
		polar(770, 25),
		polar(742, 14),
		polar(720, 7),
		polar(690, 4),
	},
	{
		polar(590, 4),
		polar(520, 9),
		polar(470, 1),
		polar(415, -3),
		polar(350, -11),
		polar(300, -13),
		polar(268, -13),
	},
}
type Grid = { [number]: { Vector3 } }
local CELL = 32
local function key(x: number, z: number): number
	return (x // CELL) * 4096 + (z // CELL)
end
local function gridOf(lines: { { Vector3 } }): Grid
	local g: Grid = {}
	for _, line in lines do
		for _, p in curve(line, 5) do
			local k = key(p.X, p.Z)
			g[k] = g[k] or {}
			table.insert(g[k], p)
		end
	end
	return g
end
local pathGrid, streamGrid = gridOf(PATHS), gridOf(STREAMS)
local function gridDist(g: Grid, x: number, z: number): number
	local best = 1e9
	for dx = -1, 1 do
		for dz = -1, 1 do
			local l = g[key(x + dx * CELL, z + dz * CELL)]
			if l then
				for _, p in l do
					local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
					if d < best then
						best = d
					end
				end
			end
		end
	end
	return math.min(math.sqrt(best), 64)
end
local function pathDist(x: number, z: number): number
	return gridDist(pathGrid, x, z)
end
local function streamDist(x: number, z: number): number
	return gridDist(streamGrid, x, z)
end
EF.pathDist = pathDist

-- Signed distance to the lake shore (negative = water): elongated, lobed
local function lakeDist(x: number, z: number): number
	local dx, dz = x - LAKE.X, z - LAKE.Z
	local a = math.atan2(dz, dx)
	local r = AREAS.Lake.r
		* (1 + 0.22 * math.cos(2 * (a - 1.2)) + 0.30 * math.noise(math.cos(a) * 1.4, math.sin(a) * 1.4, 4.2))
	return math.sqrt(dx * dx + dz * dz) - r
end
EF.lakeDist = lakeDist
local function edgeIn(x: number, z: number): number -- studs inside the wedge border (negative = outside)
	local r = math.sqrt(x * x + z * z)
	local side = (math.rad(HALF) - math.abs(math.atan2(z, x))) * r
	return math.min(R_OUT - r, side)
end
EF.edgeIn = edgeIn

-- Height field ---------------------------------------------------------------------------------------------
local FALLS_DIR = polar(1, 29)
local FALLS = polar(852, 29) -- foot of the main fall
local function cliffLift(x: number, z: number): number -- two rock steps behind the falls pool
	local dx, dz = x - FALLS.X, z - FALLS.Z
	local along = dx * FALLS_DIR.X + dz * FALLS_DIR.Z
	local across = -dx * FALLS_DIR.Z + dz * FALLS_DIR.X
	local curl = across * across / 230 + math.noise(across / 26, 3.1) * 5 -- the wall wraps round the pool
	local fade = 1 - smooth(75, 125, math.abs(across))
	if along < 2 then
		fade *= smooth(11, 24, streamDist(x, z)) -- keep the pool and the stream open
	end
	return (18 * smooth(-1, 4, along + curl) + 19 * smooth(15, 20, along + curl)) * fade
end
local function height(x: number, z: number): number
	local n = math.noise(x / 210, z / 210, 0.37) * 15 + math.noise(x / 85, z / 85, 2.1) * 8
	local hum = math.abs(math.noise(x / 34, z / 34, 9.3)) * 9 -- mossy hummocks
	local pd = pathDist(x, z)
	local h = 6 + n * smooth(4, 60, pd) * 0.75 + n * 0.25 + hum * smooth(7, 26, pd)
	local dm = flatDist(x, z, AREAS.Meadow.c)
	h += (6 + math.noise(x / 60, z / 60, 5) * 3 - h) * (1 - smooth(
		AREAS.Meadow.r * 0.7,
		AREAS.Meadow.r * 1.25,
		dm
	))
	local dh = flatDist(x, z, AREAS.Hollow.c) -- the hollow is a bowl
	h += 10 * smooth(AREAS.Hollow.r * 0.75, AREAS.Hollow.r * 1.15, dh) * (1 - smooth(
		AREAS.Hollow.r * 1.3,
		AREAS.Hollow.r * 1.9,
		dh
	)) * smooth(6, 24, pd)
	h = math.max(h, 2.6)
	h += cliffLift(x, z)
	-- border ridge hides the unbuilt regions
	local e = edgeIn(x, z)
	h += (46 + math.noise(x / 70, z / 70, 6.6) * 26) * (1 - smooth(
		4,
		62,
		e + math.noise(x / 45, z / 45, 1.2) * 16
	))
	-- hub side fades down to the river bank
	h = 2.4 + (h - 2.4) * smooth(R_IN - 6, R_IN + 55, math.sqrt(x * x + z * z))
	-- water cuts
	local ld = lakeDist(x, z)
	local shore = 1 - smooth(0, 26, ld)
	h += (2.2 - h) * shore
	if ld < 3 then
		h = math.min(h, 2.2 - smooth(3, -26, ld) * 13)
	end
	local sd = streamDist(x, z)
	if cliffLift(x, z) < 1 then
		h += (2.2 - h) * (1 - smooth(12, 28, sd)) * smooth(-2, 5, ld) -- banks, but not through the lake
		if sd < 16 then
			-- banks a swimmer can climb; where a path crosses, a shallow ford to wade through
			local bed = -4.6 + 6.8 * smooth(3, 16, sd)
			local ford = 1 - smooth(6, 15, pd)
			local wade = -2.8 + 5 * smooth(3, 16, sd)
			h = math.min(h, bed + math.max(0, wade - bed) * ford)
		end
	end
	return h
end
EF.height = height

local Y0, Y1 = -24, 104
function EF.terrain(progress: ((string) -> ())?)
	local M = Enum.Material
	local step = 64
	for x0 = 192, 1152, step do
		for z0 = -832, 768, step do
			-- skip tiles well outside the wedge
			local cx, cz = x0 + 32, z0 + 32
			if edgeIn(cx, cz) > -110 and math.sqrt(cx * cx + cz * cz) > 262 then
				local region = Region3.new(Vector3.new(x0, Y0, z0), Vector3.new(x0 + step, Y1, z0 + step))
				-- solid and liquid share a voxel, so banks stay smooth under the water line
				local ch = Terrain:ReadVoxelChannels(
					region,
					4,
					{ "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
				)
				local mats, occ, liquid = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
				local size = (ch :: any).Size
				for i = 1, size.X do
					local x = x0 + (i - 0.5) * 4
					for k = 1, size.Z do
						local z = z0 + (k - 0.5) * 4
						local r = math.sqrt(x * x + z * z)
						if r > 282 and edgeIn(x, z) > -95 then
							local h = height(x, z)
							local slope = math.abs(height(x + 4, z) - h) + math.abs(height(x, z + 4) - h)
							local pd = pathDist(x, z)
							local wet = lakeDist(x, z) < 4 or (streamDist(x, z) < 14 and cliffLift(x, z) < 1)
							local n = math.noise(x / 26, z / 26, 3.3)
							local top = if wet and h < -2.5
								then M.Mud
								elseif slope > 7.5 then M.Rock
								elseif pd < 4.6 + n * 1.6 then M.Ground
								else M.Grass
							for j = 1, size.Y do
								local y = Y0 + (j - 0.5) * 4
								local o = math.clamp((h - (y - 2)) / 4, 0, 1)
								mats[i][j][k] = if o <= 0 then M.Air elseif h - y > 7 then M.Rock else top
								occ[i][j][k] = o
								liquid[i][j][k] = if wet and y < 0 and o < 1 then 1 else 0
							end
						end
					end
				end
				Terrain:WriteVoxelChannels(
					region,
					4,
					{ SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liquid }
				)
				task.wait()
			end
		end
		if progress then
			progress(`terrain x={x0}`)
		end
	end
	Terrain:SetMaterialColor(M.Grass, Color3.fromRGB(84, 124, 66))
	Terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(54, 78, 46))
	Terrain:SetMaterialColor(M.Ground, Color3.fromRGB(178, 132, 112))
	Terrain:SetMaterialColor(M.Rock, Color3.fromRGB(98, 90, 114))
	Terrain:SetMaterialColor(M.Mud, Color3.fromRGB(52, 58, 92))
	Terrain.WaterColor = Color3.fromRGB(40, 150, 235)
	Terrain.WaterTransparency = 0.5
	Terrain.WaterReflectance = 0.15
	Terrain.WaterWaveSize = 0.06
	Terrain.WaterWaveSpeed = 6
	Terrain.Decoration = false
end

-- Props ----------------------------------------------------------------------------------------------------
local kit: Folder
local root: Folder
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { Terrain }
rp.IgnoreWater = true

local function ground(x: number, z: number): (Vector3, Vector3)
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -300, 0), rp)
	if hit then
		return hit.Position, hit.Normal
	end
	return Vector3.new(x, height(x, z), z), Vector3.yAxis
end
EF.ground = ground

local folders: { [string]: Folder } = {}
local function into(name: string): Folder
	local f = folders[name]
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		folders[name] = f
	end
	return f
end
local placed = 0
local function place(kind: string, cf: CFrame, scale: number, folder: string): Model
	local m = (kit:FindFirstChild(kind) :: Model):Clone()
	m:ScaleTo(scale)
	m:PivotTo(cf)
	m.Parent = into(folder)
	placed += 1
	if placed % 60 == 0 then
		task.wait()
	end
	return m
end
local SOLID = { Trunk = true }
local ROCKS = { MossRockA = true, MossRockB = true, MossMound = true, MossCliff = true }
local SMALL = {
	Mushrooms = true,
	MushroomsSmall = true,
	FlowersPink = true,
	FlowersViolet = true,
	Fern = true,
	GrassTuft = true,
	Lotus = true,
	LilyPads = true,
	Bush = true,
}
-- Tints over the shared atlas: dusky greens like the references, saturated glow colours that do not wash to white
local GREEN = Color3.fromRGB(206, 216, 196)
local TINT: { [string]: { any } } = { -- { surface tint, emissive tint, emissive strength }
	Mushrooms = { Color3.fromRGB(196, 230, 255), Color3.fromRGB(110, 200, 255), 0.42 },
	MushroomsSmall = { Color3.fromRGB(196, 230, 255), Color3.fromRGB(110, 200, 255), 0.42 },
	MushroomGiant = { Color3.fromRGB(186, 222, 255), Color3.fromRGB(110, 200, 255), 0.36 },
	FlowersPink = { Color3.fromRGB(255, 176, 226), Color3.fromRGB(255, 120, 210), 0.4 },
	FlowersViolet = { Color3.fromRGB(226, 182, 255), Color3.fromRGB(190, 120, 255), 0.4 },
	Lotus = { Color3.fromRGB(246, 218, 232), Color3.fromRGB(255, 96, 190), 0.7 },
	WaterSheet = { Color3.fromRGB(150, 200, 255), Color3.fromRGB(90, 160, 255), 0.6 },
}
local function prepareKit()
	kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	for _, m in kit:GetChildren() do
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") then
				local solid = SOLID[p.Name] or ROCKS[m.Name] or false
				p.CanCollide = solid
				p.CanQuery = solid
				p.CanTouch = false
				p.CastShadow = not SMALL[m.Name] or m.Name == "Bush"
				p.Material = Enum.Material.SmoothPlastic
				local sa: any = p:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					local t = TINT[m.Name]
					sa.Color = if t then t[1] else GREEN
					sa.EmissiveStrength = 0
					if t then
						sa.EmissiveTint = t[2]
						sa.EmissiveStrength = t[3]
					end
				elseif p.TextureID ~= "" then -- bark: same map through a SurfaceAppearance, cooled down a little
					sa = Instance.new("SurfaceAppearance")
					sa.ColorMap = p.TextureID
					sa.Color = Color3.fromRGB(196, 200, 220)
					sa.Parent = p
				end
			end
		end
	end
end

local function light(parent: Instance, at: Vector3, color: Color3, range: number, brightness: number)
	local a = Instance.new("Part")
	a.Name = "GlowLight"
	a.Size = Vector3.one * 0.2
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide, a.CanQuery, a.CanTouch, a.CastShadow = false, false, false, false
	a.Position = at
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range * 0.85
	l.Brightness = brightness * 0.42
	l.Shadows = false
	l.Parent = a
	a.Parent = parent
end
local CYAN, PINK, BLUE =
	Color3.fromRGB(96, 206, 255), Color3.fromRGB(255, 150, 226), Color3.fromRGB(70, 140, 255)

local occ: { [number]: { { any } } } = {}
local function free(x: number, z: number, r: number): boolean
	for dx = -2, 2 do
		for dz = -2, 2 do
			local l = occ[key(x + dx * CELL, z + dz * CELL)]
			if l then
				for _, o in l do
					if (o[1] - x) ^ 2 + (o[2] - z) ^ 2 < (o[3] + r) ^ 2 then
						return false
					end
				end
			end
		end
	end
	return true
end
local function claim(x: number, z: number, r: number)
	local k = key(x, z)
	occ[k] = occ[k] or {}
	table.insert(occ[k], { x, z, r })
end
local trees: { { any } } = {}
local PERCH = { AncientTree = 93, BroadA = 66, BroadB = 82, WillowA = 51, WillowB = 46.5 }
local FOOT = { AncientTree = 25, BroadA = 13, BroadB = 14, WillowA = 12, WillowB = 13 } -- root spread radius
local function tree(kind: string, x: number, z: number, scale: number, gap: number, yaw: number?): Model?
	local foot = (FOOT :: any)[kind] * scale
	if
		not free(x, z, foot * 0.5 + gap)
		or pathDist(x, z) < foot * 1.05 + 5
		or lakeDist(x, z) < foot * 0.45
		or streamDist(x, z) < foot * 0.5 + 9
	then
		return nil
	end
	local g = ground(x, z)
	-- sit at the lowest ground under the roots so no root end floats
	local low = g.Y
	for a = 0, 5 do
		local q = ground(x + math.cos(a * 1.05) * foot * 0.7, z + math.sin(a * 1.05) * foot * 0.7)
		low = math.min(low, q.Y)
	end
	if g.Y - low > foot * 0.8 then
		return nil
	end
	claim(x, z, foot * 0.5)
	local y = math.max(low, g.Y - 3.2 * scale)
	local m = place(
		kind,
		CFrame.new(x, y, z) * CFrame.Angles(0, yaw or RNG:NextNumber(0, 6.283), 0),
		scale,
		"Trees"
	)
	m:SetAttribute("PerchHeight", (PERCH :: any)[kind] * scale)
	table.insert(trees, { x, z, foot, kind, y, scale })
	return m
end
local function randIn(c: Vector3, r: number): (number, number)
	local a, d = RNG:NextNumber(0, 6.283), math.sqrt(RNG:NextNumber()) * r
	return c.X + math.cos(a) * d, c.Z + math.sin(a) * d
end
local function randWedge(): (number, number)
	local r = math.sqrt(RNG:NextNumber(R_IN ^ 2, R_OUT ^ 2))
	local p = polar(r, RNG:NextNumber(-HALF, HALF))
	return p.X, p.Z
end
local function near(name: string, x: number, z: number): number -- 0 at the centre, 1 at the area radius
	local a = (AREAS :: any)[name]
	return flatDist(x, z, a.c) / a.r
end

function EF.trees()
	-- keep the creatures' spawn points open
	for _, s in require(game:GetService("ReplicatedStorage").Shared.Content.SpawnPools) :: any do
		claim(s.x, s.z, 12)
	end
	-- hero trees that frame the views (kind, r, deg, scale, yaw deg)
	local hero = {
		{ "AncientTree", 352, 11, 0.95, 200 },
		{ "AncientTree", 372, -20, 1.0, 20 },
		{ "AncientTree", 548, 11.5, 1.05, 190 },
		{ "AncientTree", 548, -17.5, 0.95, 10 },
		{ "AncientTree", 778, 5, 1.15, 120 },
		{ "AncientTree", 742, -20, 1.0, 60 },
		{ "AncientTree", 902, 12, 1.35, 300 },
		{ "AncientTree", 975, 8, 1.5, 30 },
		{ "AncientTree", 990, -5, 1.45, 160 },
		{ "AncientTree", 905, -7, 1.25, 80 },
		{ "AncientTree", 1010, 1.5, 1.6, 240 },
		{ "AncientTree", 855, 3, 1.2, 0 },
		{ "AncientTree", 590, -34, 1.1, 90 },
		{ "AncientTree", 455, -34, 1.0, 45 },
		{ "AncientTree", 700, 28, 1.05, 250 },
		{ "AncientTree", 690, -38, 1.1, 130 },
	}
	for _, h in hero do
		local p = polar(h[2] :: number, h[3] :: number)
		for _ = 1, 14 do
			local x, z = p.X + RNG:NextNumber(-10, 10), p.Z + RNG:NextNumber(-10, 10)
			if tree(h[1] :: string, x, z, h[4] :: number, 2, math.rad(h[5] :: number)) then
				break
			end
		end
	end
	-- willows round the lake, leaning over the water
	for deg = 0, 359, 5 do
		local a = math.rad(deg + RNG:NextNumber(-2, 2))
		local r = 60
		while lakeDist(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < 9 do
			r += 3
		end
		local x, z = LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r
		-- WillowB leans along its local +X: turn it to the water
		local yaw = math.atan2(z - LAKE.Z, -(x - LAKE.X))
		tree(if RNG:NextNumber() < 0.6 then "WillowB" else "WillowA", x, z, RNG:NextNumber(0.95, 1.3), 9, yaw)
	end
	-- Willow Woods: enormous willows, close together
	for _ = 1, 900 do
		local x, z = randIn(AREAS.Willow.c, AREAS.Willow.r)
		tree(if RNG:NextNumber() < 0.7 then "WillowA" else "WillowB", x, z, RNG:NextNumber(1.05, 1.75), 9)
	end
	-- the forest itself: broad trees in stands, a few willows and giants
	local n = 0
	for _ = 1, 26000 do
		if n >= 350 then
			break
		end
		local x, z = randWedge()
		local e = edgeIn(x, z)
		if
			e > 6
			and near("Meadow", x, z) > 1.05
			and near("Hollow", x, z) > 0.95
			and near("Falls", x, z) > 0.42
			and near("Lake", x, z) > 1
			and cliffLift(x, z) < 24
		then
			local stand = math.noise(x / 150, z / 150, 5.31) + math.noise(x / 60, z / 60, 1.7) * 0.4
			if stand > -0.18 or e < 90 or RNG:NextNumber() < 0.25 then
				local roll = RNG:NextNumber()
				local kind = if roll < 0.46
					then "BroadA"
					elseif roll < 0.88 then "BroadB"
					elseif roll < 0.96 then "WillowA"
					else "AncientTree"
				if
					tree(
						kind,
						x,
						z,
						RNG:NextNumber(0.72, 1.35) * (if kind == "AncientTree" then 0.75 else 1),
						if e < 90 then 5 else 16
					)
				then
					n += 1
				end
			end
		end
	end
	return #trees
end

-- Root Passage: arches and leaning trunks straddle the path
function EF.arches()
	local function arch(kind: string, r: number, deg: number, scale: number)
		local p = polar(r, deg)
		local best, bd, dir = p, 1e9, Vector3.xAxis
		for _, line in PATHS do
			local c = curve(line, 4)
			for i = 2, #c - 1 do
				local d = flatDist(p.X, p.Z, c[i])
				if d < bd then
					best, bd, dir = c[i], d, (c[i + 1] - c[i - 1]).Unit
				end
			end
		end
		local g = ground(best.X, best.Z)
		place(
			kind,
			CFrame.lookAt(
				g - Vector3.new(0, 1.5 * scale, 0),
				g - Vector3.new(0, 1.5 * scale, 0) + Vector3.new(dir.X, 0, dir.Z)
			) * CFrame.Angles(0, RNG:NextNumber(-0.18, 0.18), 0),
			scale,
			"RootArches"
		)
		claim(best.X + dir.Z * 24 * scale, best.Z - dir.X * 24 * scale, 13 * scale)
		claim(best.X - dir.Z * 24 * scale, best.Z + dir.X * 24 * scale, 13 * scale)
	end
	arch("RootArchA", 822, -26, 1.1)
	arch("RootArchB", 845, -23.5, 1.35)
	arch("RootArchA", 868, -21, 1.25)
	arch("RootArchB", 886, -18, 1.4)
	arch("RootArchA", 905, -14, 1.15)
	arch("RootArchA", 408, 13, 1.1) -- gate into the Willow Woods
	arch("RootArchB", 660, -14, 1.35)
	arch("RootArchB", 742, 21, 1.4)
	-- fallen-trunk bridges over the stream
	for _, b in
		{ { "RootArchB", 505, 9, 1.0 }, { "RootArchB", 385, -6, 0.95 }, { "RootArchA", 756, 20, 0.8 } }
	do
		local p = polar(b[2] :: number, b[3] :: number)
		local best, bd, dir = p, 1e9, Vector3.xAxis
		for _, line in STREAMS do
			local c = curve(line, 4)
			for i = 2, #c - 1 do
				local d = flatDist(p.X, p.Z, c[i])
				if d < bd then
					best, bd, dir = c[i], d, (c[i + 1] - c[i - 1]).Unit
				end
			end
		end
		place(
			b[1] :: string,
			CFrame.lookAt(Vector3.new(best.X, -5, best.Z), Vector3.new(best.X, -5, best.Z) + dir),
			b[4] :: number,
			"RootArches"
		)
	end
end

-- Waterfall Glade: rock steps, two falls, spray
function EF.falls()
	local f = into("Waterfalls")
	local side = Vector3.new(-FALLS_DIR.Z, 0, FALLS_DIR.X)
	-- falling water: scrolling beams from the lip down to the foot, a body layer and two streak layers in front
	local function water(lip: Vector3, foot: Vector3, w: number, spray: boolean, bulge: number)
		local p = Instance.new("Part")
		p.Name = "Fall"
		p.Size = Vector3.one
		p.Position = (lip + foot) / 2
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = f
		local out = -FALLS_DIR
		for k, L in
			{
				{
					width = 1.0,
					tr = 0.1,
					speed = 0.55,
					len = 26,
					color = Color3.fromRGB(86, 142, 228),
					glow = 0.15,
					z = 0,
				},
				{
					width = 0.92,
					tr = 0.25,
					speed = 0.9,
					len = 19,
					color = Color3.fromRGB(150, 205, 255),
					glow = 0.35,
					z = 0.5,
				},
				{
					width = 0.7,
					tr = 0.35,
					speed = 1.25,
					len = 14,
					color = Color3.fromRGB(222, 242, 255),
					glow = 0.45,
					z = 1,
				},
			}
		do
			local function att(pos: Vector3): Attachment
				local a = Instance.new("Attachment")
				a.Name = `W{k}`
				a.Parent = p
				-- the beam curves along the attachment's X axis; its flat side faces the pool
				a.WorldCFrame =
					CFrame.fromMatrix(pos + out * L.z + side * RNG:NextNumber(-0.4, 0.4), out, side)
				return a
			end
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = att(lip), att(foot)
			b.CurveSize0, b.CurveSize1 = bulge, -bulge * 0.2
			b.Width0, b.Width1 = w * L.width, w * L.width * 1.12
			b.Texture = "rbxassetid://135572724793000"
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = L.len
			b.TextureSpeed = L.speed
			b.Color = ColorSequence.new(L.color)
			b.Transparency = NumberSequence.new(L.tr)
			b.LightEmission = L.glow
			b.LightInfluence = 0.5
			b.Segments = 12
			b.FaceCamera = false
			b.Parent = p
		end
		if not spray then
			return
		end
		local cf = CFrame.lookAt(foot, foot + out)
		local base = Instance.new("Part")
		base.Name = "Spray"
		base.Size = Vector3.new(w, 1, 5)
		base.CFrame = cf * CFrame.new(0, 1, -2)
		base.Transparency = 1
		base.Anchored = true
		base.CanCollide, base.CanQuery, base.CanTouch = false, false, false
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = 16
		e.Lifetime = NumberRange.new(1.6, 3)
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
		e.Color = ColorSequence.new(Color3.fromRGB(170, 218, 255))
		e.LightEmission = 0.5
		e.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = base
		base.Parent = f
		light(f, (cf * CFrame.new(0, 4, -8)).Position, BLUE, 40, 1.8)
	end
	local function at(across: number, along: number, y: number): Vector3
		local p = FALLS + side * across + FALLS_DIR * along
		return Vector3.new(p.X, y, p.Z)
	end
	-- highest ground across the sheet between two distances, so the water always clears the rock
	local function top(a0: number, a1: number): number
		local y = -10
		for a = a0, a1, 1.5 do
			for _, c in { -6, 0, 6 } do
				local p = at(c, a, 0)
				y = math.max(y, (ground(p.X, p.Z)).Y)
			end
		end
		return y + 0.9
	end
	local ledge, crest = top(3, 12), top(20, 40)
	water(at(0, 1.5, ledge), at(0, -5, -0.4), 18, true, 5) -- lower fall into the pool
	water(at(2, 12.5, ledge + 0.2), at(0, 1.5, ledge), 17, false, 0.5) -- the ledge between the two
	water(at(2, 18.5, crest), at(2, 12.5, ledge + 0.2), 14, true, 4) -- upper fall
	water(at(3, 44, crest + 0.4), at(2, 18.5, crest), 13, false, 0.5) -- brook above it
	for _, s in
		{
			{ -26, 2, 1.0 },
			{ 25, 3, 1.1 },
			{ -17, 20, 0.8 },
			{ 19, 19, 0.85 },
			{ -44, -8, 0.9 },
			{ 44, -6, 0.95 },
		}
	do
		local p = FALLS + side * s[1] + FALLS_DIR * s[2]
		local g = ground(p.X, p.Z)
		place(
			"MossCliff",
			CFrame.lookAt(g - Vector3.new(0, 5, 0), g - Vector3.new(0, 5, 0) - FALLS_DIR)
				* CFrame.Angles(0, RNG:NextNumber(-0.4, 0.4), 0),
			s[3],
			"Rocks"
		)
	end
end

-- Glowing lake bed, lotus, pads, shore rocks
function EF.lake()
	local f = into("LakeGlow")
	for gx = -200, 200, 20 do
		for gz = -200, 200, 20 do
			local x, z = LAKE.X + gx, LAKE.Z + gz
			if lakeDist(x, z) < -16 then
				local p = Instance.new("Part")
				p.Name = "BedGlow"
				p.Size = Vector3.new(20, 0.4, 20)
				p.Position = Vector3.new(x, -6.4, z)
				p.Color = Color3.fromRGB(20, 66, 170)
				p.Material = Enum.Material.Neon
				p.Transparency = 0.45
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
				p.Parent = f
			end
		end
	end
	for k = 0, 17 do
		local a = k / 18 * 6.283
		for _, t in { 0.3, 0.68 } do
			local r = 40
			while lakeDist(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < 0 do
				r += 4
			end
			if t > 0.5 or k % 3 == 0 then
				light(
					f,
					Vector3.new(LAKE.X + math.cos(a) * r * t, 3, LAKE.Z + math.sin(a) * r * t),
					BLUE,
					40,
					1.5
				)
			end
		end
	end
	local spots: { { number } } = {}
	local function water(n: number, kind: string, s0: number, s1: number, gap: number, y: number)
		local c = 0
		for _ = 1, 3000 do
			if c >= n then
				break
			end
			local x, z = randIn(LAKE, 160)
			local d = lakeDist(x, z)
			local ok = d < -7 and (d > -60 or RNG:NextNumber() < 0.3)
			for _, q in spots do
				if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < (q[3] + gap) ^ 2 then
					ok = false
				end
			end
			if ok then
				c += 1
				table.insert(spots, { x, z, gap })
				place(
					kind,
					CFrame.new(x, y, z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
					RNG:NextNumber(s0, s1),
					"LakeLife"
				)
				if kind == "Lotus" and c % 3 == 0 then
					light(f, Vector3.new(x, 2.5, z), PINK, 16, 1.6)
				end
			end
		end
	end
	water(46, "Lotus", 0.9, 1.9, 6, 0.12)
	water(60, "LilyPads", 0.8, 1.5, 6.5, 0.02)
	for deg = 0, 359, 7 do
		local a = math.rad(deg + RNG:NextNumber(-3, 3))
		local r = 40
		while lakeDist(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < RNG:NextNumber(-3, 4) do
			r += 2
		end
		local x, z = LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r
		if pathDist(x, z) > 15 and streamDist(x, z) > 9 and RNG:NextNumber() < 0.8 then
			local kind = if RNG:NextNumber() < 0.5 then "MossRockA" else "MossRockB"
			place(
				kind,
				CFrame.new(x, RNG:NextNumber(-1, 0.6), z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
				RNG:NextNumber(0.7, 1.5),
				"Rocks"
			)
		end
	end
end

-- Forest floor
function EF.floor()
	local count: { [string]: number } = {}
	local function scatter(
		n: number,
		kinds: { string },
		s0: number,
		s1: number,
		folder: string,
		where: () -> (number, number),
		ok: (number, number) -> boolean,
		opts: any?
	)
		local o = opts or {}
		local c = 0
		for _ = 1, n * 14 do
			if c >= n then
				break
			end
			local x, z = where()
			if
				edgeIn(x, z) > 4
				and pathDist(x, z) > (o.path or 6)
				and lakeDist(x, z) > (o.lake or 3)
				and streamDist(x, z) > (o.stream or 10)
				and ok(x, z)
			then
				local s = RNG:NextNumber(s0, s1)
				if not o.clear or free(x, z, o.clear * s) then
					local g, nrm = ground(x, z)
					if nrm.Y > (o.flat or 0.72) then
						local up = Vector3.yAxis:Lerp(nrm, o.tilt or 0.7).Unit
						local cf = CFrame.new(g - up * ((o.sink or 0.05) * s))
							* CFrame.fromRotationBetweenVectors(Vector3.yAxis, up)
							* CFrame.Angles(0, RNG:NextNumber(0, 6.283), 0)
						local m = place(kinds[RNG:NextInteger(1, #kinds)], cf, s, folder)
						if o.claim then
							claim(x, z, o.claim * s)
						end
						c += 1
						if o.light and c % o.light == 0 then
							light(
								into("Lights"),
								g + Vector3.new(0, 2.6 * s, 0),
								o.color,
								o.range * math.sqrt(s),
								o.bright or 1.8
							)
						end
						m:SetAttribute("Floor", true)
					end
				end
			end
		end
		count[folder] = (count[folder] or 0) + c
	end
	local any = function()
		return true
	end
	local function area(name: string, k: number): () -> (number, number)
		return function()
			return randIn((AREAS :: any)[name].c, (AREAS :: any)[name].r * k)
		end
	end
	-- a band beside the paths: this is what the player sees up close
	local pts: { Vector3 } = {}
	for _, l in PATHS do
		for _, p in curve(l, 5) do
			table.insert(pts, p)
		end
	end
	local function verge(w0: number, w1: number): () -> (number, number)
		return function()
			local p = pts[RNG:NextInteger(1, #pts)]
			local a, d = RNG:NextNumber(0, 6.283), RNG:NextNumber(w0, w1)
			return p.X + math.cos(a) * d, p.Z + math.sin(a) * d
		end
	end
	local lakeShore = function()
		local a = RNG:NextNumber(0, 6.283)
		local r = 40
		while lakeDist(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < 5 do
			r += 4
		end
		r += RNG:NextNumber(0, 26)
		return LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r
	end
	-- moss mounds and boulders first (they claim ground)
	scatter(
		210,
		{ "MossMound" },
		0.6,
		1.5,
		"Rocks",
		randWedge,
		any,
		{ path = 13, clear = 8, claim = 7, sink = 1.2, stream = 14 }
	)
	scatter(
		120,
		{ "MossMound", "MossRockA" },
		0.55,
		1.1,
		"Rocks",
		verge(12, 28),
		any,
		{ path = 11, clear = 6, claim = 6, sink = 1.0, stream = 14 }
	)
	scatter(
		210,
		{ "MossRockA", "MossRockB" },
		0.6,
		1.9,
		"Rocks",
		randWedge,
		any,
		{ path = 10, clear = 5, claim = 5, sink = 0.9 }
	)
	-- Mushroom Hollow
	scatter(17, { "MushroomGiant" }, 0.55, 1.35, "Mushrooms", area("Hollow", 1.05), any, {
		path = 13,
		clear = 7,
		claim = 6,
		sink = 0.6,
		tilt = 0.2,
		light = 1,
		color = CYAN,
		range = 44,
		bright = 2.2,
	})
	scatter(
		52,
		{ "Mushrooms" },
		0.8,
		1.9,
		"Mushrooms",
		area("Hollow", 1.1),
		any,
		{ path = 6.5, tilt = 0.4, light = 3, color = CYAN, range = 20 }
	)
	-- mushrooms everywhere: at tree roots and path edges
	scatter(
		230,
		{ "Mushrooms", "MushroomsSmall", "Mushrooms" },
		0.7,
		1.5,
		"Mushrooms",
		verge(6.5, 26),
		any,
		{ path = 6.5, tilt = 0.4, light = 2, color = CYAN, range = 22 }
	)
	scatter(200, { "Mushrooms", "MushroomsSmall" }, 0.8, 1.6, "Mushrooms", function()
		local t = trees[RNG:NextInteger(1, #trees)]
		local a = RNG:NextNumber(0, 6.283)
		return t[1] + math.cos(a) * t[3] * 1.05, t[2] + math.sin(a) * t[3] * 1.05
	end, any, { path = 6.5, tilt = 0.4, light = 3, color = CYAN, range = 22 })
	-- flowers: the meadow, path edges, shore, drifts
	local FL = { "FlowersPink", "FlowersViolet" }
	scatter(
		560,
		FL,
		0.6,
		1.25,
		"Flowers",
		area("Meadow", 1.15),
		any,
		{ path = 5.5, light = 26, color = PINK, range = 18, bright = 1.1 }
	)
	scatter(
		520,
		FL,
		0.6,
		1.2,
		"Flowers",
		verge(5.5, 22),
		any,
		{ path = 5.5, light = 22, color = PINK, range = 16, bright = 1.1 }
	)
	scatter(170, FL, 0.6, 1.1, "Flowers", lakeShore, any, {})
	scatter(420, FL, 0.6, 1.3, "Flowers", randWedge, function(x, z)
		return math.noise(x / 40, z / 40, 8.8) > 0.12
	end, {})
	-- the glade round the falls: moss, flowers and mushrooms up the rock steps
	local ar = area("Falls", 0.95)
	scatter(
		34,
		{ "MossMound", "MossRockA" },
		0.5,
		1.15,
		"Rocks",
		ar,
		any,
		{ path = 9, clear = 4, claim = 5, sink = 1.0, stream = 13, flat = 0.55 }
	)
	scatter(
		150,
		FL,
		0.6,
		1.15,
		"Flowers",
		ar,
		any,
		{ flat = 0.55, light = 20, color = PINK, range = 16, bright = 1.1, stream = 13 }
	)
	scatter(
		46,
		{ "Mushrooms", "MushroomsSmall" },
		0.7,
		1.5,
		"Mushrooms",
		ar,
		any,
		{ flat = 0.6, tilt = 0.4, light = 2, color = CYAN, range = 22, stream = 13 }
	)
	scatter(260, { "GrassTuft", "Fern" }, 0.6, 1.2, "Greens", ar, any, { flat = 0.5, stream = 13 })
	-- greens
	scatter(
		1900,
		{ "GrassTuft", "GrassTuft", "Fern" },
		0.45,
		0.95,
		"Greens",
		verge(5.2, 34),
		any,
		{ path = 5.2 }
	)
	scatter(1700, { "GrassTuft", "Fern", "GrassTuft" }, 0.6, 1.3, "Greens", randWedge, any, {})
	scatter(330, { "GrassTuft", "Fern" }, 0.7, 1.4, "Greens", lakeShore, any, {})
	scatter(620, { "Bush" }, 0.7, 1.7, "Greens", randWedge, function(x, z)
		return near("Meadow", x, z) > 0.9
	end, { path = 9, sink = 0.5, clear = 2 })
	scatter(260, { "Bush" }, 0.6, 1.15, "Greens", verge(9, 30), any, { path = 8.5, sink = 0.5, clear = 2 })
	return count
end

-- Fireflies in the willows, mist on the water, area markers (client Controllers/ForestSky drives day and night)
function EF.ambience()
	local f = into("Ambience")
	local function box(name: string, pos: Vector3, size: Vector3): (Part, ParticleEmitter)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = pos
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Shape = Enum.ParticleEmitterShape.Box
		e.LightInfluence = 0
		e.LightEmission = 1
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = p
		p.Parent = f
		return p, e
	end
	local n = 0
	for i, t in trees do
		if (t[4] == "WillowA" or t[4] == "WillowB" or t[4] == "AncientTree") and i % 2 == 0 and n < 70 then
			n += 1
			local s = t[6] :: number
			local _, e = box("Fireflies", Vector3.new(t[1], t[5] + 22 * s, t[2]), Vector3.new(44, 26, 44) * s)
			e.Rate = 7
			e.Lifetime = NumberRange.new(4, 7)
			e.Speed = NumberRange.new(0.3, 1.2)
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, 0.34),
				NumberSequenceKeypoint.new(0.7, 0.34),
				NumberSequenceKeypoint.new(1, 0),
			})
			e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150))
			e.Brightness = 3
		end
	end
	for k = 0, 5 do
		local p = LAKE + polar(55, k * 60)
		local _, e = box("Mist", Vector3.new(p.X, 1.5, p.Z), Vector3.new(80, 1, 80))
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Rate = 1.6
		e.Lifetime = NumberRange.new(9, 13)
		e.Speed = NumberRange.new(0.3, 1)
		e.SpreadAngle = Vector2.new(180, 8)
		e.Size = NumberSequence.new(20)
		e.Color = ColorSequence.new(Color3.fromRGB(150, 170, 255))
		e.LightEmission = 0.3
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 0.9),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	-- places on the shore where the fairies' light circles open (server Systems/FairyRitual)
	local spots = into("RitualSpots")
	local found: { Vector3 } = {}
	for _ = 1, 2500 do
		if #found >= 12 then
			break
		end
		local x, z = randIn(LAKE, 210)
		local d = lakeDist(x, z)
		if d > 9 and d < 24 and streamDist(x, z) > 16 and free(x, z, 7) then
			local g, nrm = ground(x, z)
			local ok = nrm.Y > 0.9
			for _, q in found do
				if (q - g).Magnitude < 34 then
					ok = false
				end
			end
			if ok then
				table.insert(found, g)
				local p = Instance.new("Part")
				p.Name = "RitualSpot"
				p.Size = Vector3.new(14, 0.2, 14)
				p.Position = g + Vector3.new(0, 0.3, 0)
				p.Transparency = 1
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
				p.Parent = spots
			end
		end
	end
	local zones = into("Areas")
	for name, a in AREAS :: any do
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(a.r * 2, 80, a.r * 2)
		p.Position = Vector3.new(a.c.X, 25, a.c.Z)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = zones
	end
end

function EF.build(progress: ((string) -> ())?)
	local say = progress or function() end
	local world = workspace:FindFirstChild("World") :: Folder
	local old = world:FindFirstChild("EnchantedForest")
	if old then
		for _, c in old:GetChildren() do
			for i, d in c:GetChildren() do
				d:Destroy()
				if i % 400 == 0 then
					task.wait()
				end
			end
		end
		old:Destroy()
	end
	prepareKit()
	root = Instance.new("Folder")
	root.Name = "EnchantedForest"
	root.Parent = world
	table.clear(folders)
	table.clear(occ)
	table.clear(trees)
	say("terrain")
	EF.terrain(progress)
	say("arches")
	EF.arches()
	EF.falls()
	say("trees")
	say(`trees {EF.trees()}`)
	say("lake")
	EF.lake()
	say("floor")
	local c = EF.floor()
	EF.ambience()
	local s = ""
	for k, v in c do
		s ..= ` {k}={v}`
	end
	say(`done placed={placed}{s}`)
end

return EF
