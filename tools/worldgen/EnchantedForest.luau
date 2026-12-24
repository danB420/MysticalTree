--!strict
-- Enchanted Forest biome generator (2026-12-22 rebuild, dan's approved references). Run in Studio Edit mode.
-- Uses ServerStorage.ForestKit (models from tools/forestkit, origin on the ground). One continuous forest on the
-- wedge +X +-45 deg, r 300..1060. No themed zones (dan's composition rules): soft fields for density, moisture and
-- light decide what grows where, small compositions are scattered unevenly and a few landmarks grow out of the land.
-- Fixed places are only the water (lake, ponds, brooks, falls) and the paths.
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
local CaveConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Cave)
local LAKE, LAKE_R = polar(655, 1), 112
-- ponds: centre, radius; most feed a brook
local PONDS = {
	{ c = polar(700, -39), r = 20 },
	{ c = polar(962, -13), r = 23 },
	{ c = polar(415, 34), r = 17 },
	{ c = polar(560, -35), r = 13 },
	{ c = polar(905, 21), r = 25 },
	{ c = polar(392, -29), r = 12 },
	{ c = polar(1000, 31), r = 15 },
}
-- clearings of very different size and shape; trees thin out towards them
local CLEARINGS = {
	{ c = polar(492, -24), r = 64, long = 1.5, turn = 0.6 },
	{ c = polar(930, 5), r = 46, long = 1.2, turn = 2.0 },
	{ c = polar(765, -30), r = 38, long = 1.4, turn = 1.1 },
	{ c = polar(405, 22), r = 30, long = 1.7, turn = 2.6 },
	{ c = polar(745, 33), r = 27, long = 1.3, turn = 0.2 },
	{ c = polar(850, -36), r = 34, long = 1.6, turn = 1.7 },
	{ c = polar(1010, 14), r = 24, long = 1.1, turn = 0.9 },
	{ c = polar(600, 33), r = 22, long = 1.8, turn = 2.2 },
	{ c = polar(455, -8), r = 18, long = 1.4, turn = 0.4 },
	{ c = polar(985, -27), r = 26, long = 1.3, turn = 1.4 },
}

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
	-- entrance -> north woods -> lake north shore -> falls -> eastern clearing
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
	-- entrance -> south woods -> eastern clearing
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
	-- southern clearing -> lake south shore -> east woods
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
-- narrow brooks from the ponds, shallow enough to wade anywhere
local BROOKS = {
	{ polar(700, -38), polar(688, -31), polar(668, -25), polar(655, -17), polar(640, -10), polar(642, -6) },
	{
		polar(960, -13),
		polar(925, -11),
		polar(890, -13),
		polar(850, -9),
		polar(815, -10),
		polar(775, -5),
		polar(735, -4),
	},
	{ polar(415, 33), polar(428, 26), polar(422, 18), polar(446, 9), polar(470, 2) },
	{ polar(905, 20), polar(880, 23), polar(862, 26), polar(846, 28) },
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
local pathGrid, streamGrid, brookGrid = gridOf(PATHS), gridOf(STREAMS), gridOf(BROOKS)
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
local function riverDist(x: number, z: number): number
	return gridDist(streamGrid, x, z)
end
local function brookDist(x: number, z: number): number -- from the winding middle line
	return gridDist(brookGrid, x + math.noise(z / 19, 4.4) * 7, z + math.noise(x / 19, 8.1) * 7)
end
local function streamDist(
	x: number,
	z: number
): number -- any running water, on the river's scale (bank at ~14)
	return math.min(riverDist(x, z), brookDist(x, z) + 7)
end
EF.pathDist = pathDist

-- Signed distance to standing water (negative = water): lobed shapes; bigLake is the lake alone
local function bigLake(x: number, z: number): number
	local dx, dz = x - LAKE.X, z - LAKE.Z
	local a = math.atan2(dz, dx)
	local r = LAKE_R
		* (1 + 0.22 * math.cos(2 * (a - 1.2)) + 0.30 * math.noise(math.cos(a) * 1.4, math.sin(a) * 1.4, 4.2))
	return math.sqrt(dx * dx + dz * dz) - r
end
local function pondDist(x: number, z: number): number
	local best = 1e9
	for i, q in PONDS do
		local dx, dz = x - q.c.X, z - q.c.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < q.r + 90 then
			local a = math.atan2(dz, dx)
			local r = q.r
				* (
					1
					+ 0.25 * math.cos(2 * a + i * 1.7)
					+ 0.35 * math.noise(math.cos(a) * 1.6, math.sin(a) * 1.6, i * 3.3)
				)
			best = math.min(best, d - r)
		end
	end
	return best
end
local function lakeDist(x: number, z: number): number
	return math.min(bigLake(x, z), pondDist(x, z))
end
EF.lakeDist = lakeDist
-- how much of the lake's deep a place has, 0..1: a shelf along the shore, then the bed falls away (dan 2026-12-24: deep
-- enough to keep the way to the hidden cave a secret). Flat round the way in.
local DEEP = 13
local function deepness(x: number, z: number): number
	local d = bigLake(x, z)
	local hole = CaveConfig.EntranceAt
	local off = math.sqrt((x - hole.X) ^ 2 + (z - hole.Z) ^ 2)
	return math.max(smooth(-10, -38, d), (1 - smooth(19, 38, off)) * smooth(-4, -14, d))
end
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
		fade *= smooth(11, 24, riverDist(x, z)) -- keep the pool and the stream open
	end
	return (18 * smooth(-1, 4, along + curl) + 19 * smooth(15, 20, along + curl)) * fade
end
-- trees stand below the rock steps or on the flat top, beside the brook that feeds the falls
local function cliffSite(x: number, z: number): boolean
	local lift = cliffLift(x, z)
	if lift < 24 then
		return true
	end
	local dx, dz = x - FALLS.X, z - FALLS.Z
	local along = dx * FALLS_DIR.X + dz * FALLS_DIR.Z
	local across = -dx * FALLS_DIR.Z + dz * FALLS_DIR.X
	return lift > 34 and along > 30 and (math.abs(across) > 26 or along > 78)
end
local function height(x: number, z: number): number
	local n = math.noise(x / 210, z / 210, 0.37) * 15 + math.noise(x / 85, z / 85, 2.1) * 8
	local hum = math.abs(math.noise(x / 34, z / 34, 9.3)) * 9 -- mossy hummocks
	local pd = pathDist(x, z)
	local h = 6 + n * smooth(4, 60, pd) * 0.75 + n * 0.25 + hum * smooth(7, 26, pd)
	-- knolls and hollows that the paths wind between
	h += 13 * math.max(0, math.noise(x / 58, z / 58, 14.7) - 0.12) * smooth(9, 34, pd) * 2.2
	h -= 9 * math.max(0, math.noise(x / 74, z / 74, 21.3) - 0.16) * smooth(6, 28, pd) * 2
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
		h = math.min(h, 2.2 - smooth(3, -26, ld) * (if bigLake(x, z) < 3 then 13 else 9))
			- DEEP * deepness(x, z)
	end
	local bd = brookDist(x, z)
	if cliffLift(x, z) < 1 then -- brooks: a shallow bed between low banks
		h += (2.0 - h) * (1 - smooth(5, 21 + math.noise(x / 30, z / 30, 6.1) * 10, bd)) * smooth(-2, 5, ld)
		if bd < 8 then
			h = math.min(h, -2.2 + 4.2 * smooth(1.5, 7.5, bd))
		end
	end
	local sd = riverDist(x, z)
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

-- Soft fields, all 0..1. Nothing in the forest has a border; everything fades into its neighbour. --------------------
local function open(x: number, z: number): number -- 1 in the middle of a clearing
	local best = 0
	for i, c in CLEARINGS do
		local dx, dz = x - c.c.X, z - c.c.Z
		local ca, sa = math.cos(c.turn), math.sin(c.turn)
		local u, v = (dx * ca + dz * sa) / c.long, -dx * sa + dz * ca
		local d = math.sqrt(u * u + v * v) / c.r + math.noise(x / 24, z / 24, i * 2.7) * 0.55
		best = math.max(best, 1 - smooth(0.55, 1.35, d))
	end
	return best
end
local function density(x: number, z: number): number -- how closely the trees stand
	local n = 0.5
		+ math.noise(x / 170, z / 170, 5.31) * 0.75
		+ math.noise(x / 62, z / 62, 1.7) * 0.45
		+ math.noise(x / 27, z / 27, 11.9) * 0.2
	return math.clamp(n, 0, 1) * (1 - open(x, z))
end
local function moisture(x: number, z: number): number
	local d = math.min(math.max(lakeDist(x, z), 0), math.max(streamDist(x, z) - 14, 0))
	return math.clamp(math.exp(-d / 26) + 0.34 + math.noise(x / 95, z / 95, 17.7) * 0.7, 0, 1)
end
local function quiet(x: number, z: number): number -- 0 = only moss and ferns here, 1 = usual
	return smooth(-0.42, -0.12, math.noise(x / 88, z / 88, 31.4) + open(x, z) * 0.15)
end
EF.open, EF.density, EF.moisture = open, density, moisture

-- The lake lies deeper than the rest of the ground reaches: its bed, with earth under it, and water up to 0.
function EF.lakeBed(): string
	local M = Enum.Material
	local cx, cz = math.floor(LAKE.X / 4) * 4, math.floor(LAKE.Z / 4) * 4
	local low = -56
	local n = 0
	for x0 = cx - 176, cx + 144, 32 do
		local region = Region3.new(Vector3.new(x0, low, cz - 176), Vector3.new(x0 + 32, 0, cz + 176))
		local ch = Terrain:ReadVoxelChannels(
			region,
			4,
			{ "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
		) :: any
		local size = ch.Size
		ch.Size = nil
		for i = 1, size.X do
			for k = 1, size.Z do
				local x, z = x0 + (i - 0.5) * 4, cz - 176 + (k - 0.5) * 4
				local d = bigLake(x, z)
				if d > 16 then
					continue
				end
				local h = height(x, z)
				for j = 1, size.Y do
					local y = low + (j - 0.5) * 4
					if d < -8 then
						local o = math.clamp((h - (y - 2)) / 4, 0, 1)
						ch.SolidMaterial[i][j][k] = if o <= 0
							then M.Air
							elseif h - y > 7 then M.Rock
							else M.Mud
						ch.SolidOccupancy[i][j][k] = o
						ch.LiquidOccupancy[i][j][k] = if o < 1 then 1 else 0
					elseif y < -22 then -- a skirt of earth round the deep
						ch.SolidMaterial[i][j][k] = M.Rock
						ch.SolidOccupancy[i][j][k] = 1
						ch.LiquidOccupancy[i][j][k] = 0
					end
				end
				n += 1
			end
		end
		Terrain:WriteVoxelChannels(region, 4, ch)
		task.wait()
	end
	return `lake bed: {n} columns`
end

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
							local wet = lakeDist(x, z) < 4
								or (cliffLift(x, z) < 1 and (riverDist(x, z) < 14 or brookDist(x, z) < 7.5))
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
local ROCKS = {
	MossRockA = true,
	MossRockB = true,
	MossMound = true,
	MossCliff = true,
	BoulderBig = true,
	RockSlabs = true,
	RockBareA = true,
	RockBareB = true,
}
local SMALL = {
	FlowersPink = true,
	FlowersViolet = true,
	Fern = true,
	GrassTuft = true,
	Lotus = true,
	LilyPads = true,
	Bush = true,
	Pebbles = true,
	Reeds = true,
	Clover = true,
	MossPatch = true,
	FlowersBells = true,
	FlowersWhite = true,
	FernBig = true,
	TallGrass = true,
}
-- Tints over the shared atlas: dusky greens like the references, saturated glow colours that do not wash to white
local GREEN = Color3.fromRGB(206, 216, 196)
local TINT: { [string]: { any } } = { -- { surface tint, emissive tint, emissive strength }
	FlowersPink = { Color3.fromRGB(255, 176, 226), Color3.fromRGB(255, 150, 220), 0.7 },
	FlowersViolet = { Color3.fromRGB(226, 182, 255), Color3.fromRGB(205, 160, 255), 0.7 },
	Lotus = { Color3.fromRGB(246, 218, 232), Color3.fromRGB(255, 150, 214), 0.8 },
	FlowersBells = { Color3.fromRGB(214, 222, 255), Color3.fromRGB(150, 180, 255), 0.5 },
	FlowersWhite = { Color3.fromRGB(255, 246, 236), Color3.fromRGB(255, 240, 214), 0.35 },
	RockBareA = { Color3.fromRGB(206, 206, 196), Color3.new(), 0 },
	RockBareB = { Color3.fromRGB(196, 200, 188), Color3.new(), 0 },
	Pebbles = { Color3.fromRGB(200, 200, 192), Color3.new(), 0 },
	WaterSheet = { Color3.fromRGB(150, 200, 255), Color3.fromRGB(90, 160, 255), 0.6 },
}
-- Mushrooms (kit models <shape><colour>, tools/worldgen/KitPass2): { share of clumps, emissive tint, light colour }
local MUSH: { [string]: { any } } = {
	Cyan = { 0.5, Color3.fromRGB(150, 226, 255), Color3.fromRGB(96, 206, 255) },
	Teal = { 0.16, Color3.fromRGB(150, 255, 232), Color3.fromRGB(90, 240, 214) },
	Violet = { 0.15, Color3.fromRGB(206, 176, 255), Color3.fromRGB(176, 130, 255) },
	Pink = { 0.12, Color3.fromRGB(255, 176, 230), Color3.fromRGB(255, 140, 216) },
	Amber = { 0.07, Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 196, 120) },
}
local MUSH_GLOW = 0.4
local function mushColour(name: string): string?
	for c in MUSH do
		if string.sub(name, 1, 4) == "Mush" and string.sub(name, -#c) == c then
			return c
		end
	end
	return nil
end
-- leaves that hang under the roof anyway: their shadows cost much and show little
local LOW = { Hazel = true, Snag = true, Sapling = true, LogA = true, LogB = true, Bush = true }
local function prepareKit()
	kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	for _, m in kit:GetChildren() do
		local colour = mushColour(m.Name)
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") then
				local solid = SOLID[p.Name] or ROCKS[m.Name] or false
				local vein = string.match(p.Name, "^Vein%d+$") ~= nil
				p.CanCollide = solid
				p.CanQuery = solid
				p.CanTouch = false
				p.CastShadow = not (
					SMALL[m.Name]
					or colour
					or vein
					or p.Name == "Ridge"
					or p.Name == "Under"
					or (p.Name == "Leaves" and LOW[m.Name])
				)
				-- under a SurfaceAppearance the material only sets the gloss: Fabric is matt, plastic shone in grey facets
				p.Material = if m.Name == "WaterSheet"
					then Enum.Material.SmoothPlastic
					elseif
						colour or vein
					then Enum.Material.Neon -- textured, unlit: glows without a bloom blob
					else Enum.Material.Fabric
				local sa: any = p:FindFirstChildOfClass("SurfaceAppearance")
				if sa and vein then
					sa.Color = Color3.new(1, 1, 1)
					sa.EmissiveStrength = 0
				elseif sa and p.Name == "Ridge" then
					local t = (p:GetAttribute("Tint") or Vector3.one) :: Vector3
					sa.Color = Color3.fromRGB(
						math.min(215 * t.X, 255),
						math.min(225 * t.Y, 255),
						math.min(225 * t.Z, 255)
					)
					sa.EmissiveStrength = 0
				elseif sa and colour then
					-- the light is painted in the texture, so the whole pattern shines, not a flat colour over it
					sa.Color = Color3.new(1, 1, 1)
					sa.EmissiveTint = MUSH[colour][2]
					sa.EmissiveStrength = MUSH_GLOW
				elseif sa then
					local t = TINT[m.Name]
					sa.Color = if t then t[1] else GREEN
					sa.EmissiveStrength = 0
					if t then
						sa.EmissiveTint = t[2]
						sa.EmissiveStrength = t[3]
					end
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
local PINK, BLUE = Color3.fromRGB(255, 150, 226), Color3.fromRGB(70, 140, 255)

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
local trees: { { any } } = {} -- x, z, root radius, kind, y, scale, model
-- every tree the generator knows; kinds that are not in ServerStorage.ForestKit are skipped
-- foot = root spread, perch = crown height, w = how common, s0..s1 = scale, seed = its own groves, eco(density, moisture)
type Kind = {
	foot: number,
	perch: number,
	w: number,
	s0: number,
	s1: number,
	vein: number,
	eco: (number, number) -> number,
}
local function always(): any
	return 1
end
local function wet(_: number, m: number): number
	return m ^ 2 * 2.4
end
local function edge(d: number): number -- light-loving: thin woods and the rims of clearings
	return math.max(0, 1.5 - d * 1.9)
end
local function deep(d: number): number
	return d * 1.6
end
local KINDS: { [string]: Kind } = {
	BroadA = { foot = 13, perch = 66, w = 0.45, s0 = 0.62, s1 = 1.5, vein = 0.2, eco = always },
	BroadB = { foot = 14, perch = 82, w = 0.4, s0 = 0.62, s1 = 1.35, vein = 0.2, eco = always },
	WillowA = { foot = 12, perch = 51, w = 1.5, s0 = 0.75, s1 = 1.6, vein = 0.4, eco = wet },
	WillowB = { foot = 13, perch = 46.5, w = 1.3, s0 = 0.75, s1 = 1.5, vein = 0.4, eco = wet },
	WillowGrand = { foot = 21, perch = 72, w = 0.3, s0 = 0.7, s1 = 1.1, vein = 1, eco = wet },
	AncientTree = { foot = 25, perch = 93, w = 0.1, s0 = 0.62, s1 = 1.35, vein = 1, eco = always },
	CrookedA = { foot = 12, perch = 41, w = 0.6, s0 = 0.6, s1 = 1.35, vein = 0.25, eco = always },
	CrookedB = { foot = 15, perch = 68, w = 0.4, s0 = 0.6, s1 = 1.25, vein = 0.3, eco = always },
	Slim = { foot = 5, perch = 53, w = 0.85, s0 = 0.45, s1 = 1.3, vein = 0.08, eco = deep },
	Twin = { foot = 13, perch = 66, w = 0.25, s0 = 0.7, s1 = 1.25, vein = 0.45, eco = always },
	Stilt = { foot = 22, perch = 100, w = 0.08, s0 = 0.6, s1 = 1.05, vein = 1, eco = wet },
	Oak = { foot = 17, perch = 56, w = 0.2, s0 = 0.65, s1 = 1.25, vein = 0.9, eco = edge },
	Ash = { foot = 10, perch = 77, w = 0.6, s0 = 0.6, s1 = 1.2, vein = 0.18, eco = always },
	Hawthorn = { foot = 7, perch = 24, w = 0.7, s0 = 0.7, s1 = 1.35, vein = 0.15, eco = edge },
	Rowan = { foot = 6, perch = 37, w = 0.4, s0 = 0.65, s1 = 1.25, vein = 0.12, eco = edge },
	Yew = { foot = 15, perch = 36, w = 0.12, s0 = 0.7, s1 = 1.15, vein = 0.8, eco = deep },
	Cedar = { foot = 20, perch = 92, w = 0.09, s0 = 0.6, s1 = 1.1, vein = 0.8, eco = deep },
	Hazel = { foot = 5, perch = 19, w = 0.5, s0 = 0.6, s1 = 1.3, vein = 0, eco = always },
	Snag = { foot = 10, perch = 24, w = 0.16, s0 = 0.5, s1 = 1.4, vein = 0.25, eco = always },
}
-- how strongly the life veins of a tree glow: old trees carry most of it, young ones only a trace
local FORCE: { [string]: number } = {
	AncientTree = 1,
	WillowGrand = 0.95,
	Oak = 1,
	Cedar = 0.85,
	Yew = 0.85,
	Stilt = 0.85,
	Twin = 0.7,
	WillowA = 0.65,
	WillowB = 0.65,
	CrookedA = 0.55,
	CrookedB = 0.6,
	BroadA = 0.5,
	BroadB = 0.5,
	Ash = 0.35,
	Slim = 0.3,
	Rowan = 0.3,
	Hawthorn = 0.35,
	Snag = 0.4,
}
-- keeps the raised life veins of a model, or takes them off
local function veins(m: Model, chance: number, force: number?): boolean
	local keep = RNG:NextNumber() < chance
	if not keep then
		for _, c in m:GetChildren() do
			if c.Name == "Ridge" or string.match(c.Name, "^Vein%d+$") then
				c:Destroy()
			end
		end
	else
		m:SetAttribute("Veins", (force or 0.6) * RNG:NextNumber(0.75, 1.1))
	end
	return keep
end
local function tree(
	kind: string,
	x: number,
	z: number,
	scale: number,
	gap: number,
	yaw: number?,
	lean: number?,
	vein: number?
): Model?
	local k = KINDS[kind]
	if not k or not kit:FindFirstChild(kind) then
		return nil
	end
	local foot = k.foot * scale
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
	if g.Y - low > foot * 0.3 + 1 then -- too steep: roots would hang in the air
		return nil
	end
	claim(x, z, foot * 0.5)
	local y = math.max(low, g.Y - 3.2 * scale)
	local a = RNG:NextNumber(0, 6.283)
	local m = place(
		kind,
		CFrame.new(x, y, z)
			* CFrame.fromAxisAngle(Vector3.new(math.cos(a), 0, math.sin(a)), lean or 0)
			* CFrame.Angles(0, yaw or RNG:NextNumber(0, 6.283), 0),
		scale,
		"Trees"
	)
	m:SetAttribute("PerchHeight", k.perch * scale)
	veins(m, vein or k.vein, FORCE[kind])
	table.insert(trees, { x, z, foot, kind, y, scale, m })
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

-- Plants grow in drifts, never on a grid: a few big patches, many small ones, dense hearts with the largest plants,
-- thin ragged edges and bare ground between.
local function gauss(): number
	return math.sqrt(-2 * math.log(RNG:NextNumber(1e-6, 1))) * math.cos(RNG:NextNumber(0, 6.283))
end
local function clumpSize(max: number): number -- heavy-tailed: mostly 1..4, now and then the full patch
	return math.clamp(math.floor(0.05 * max / RNG:NextNumber(0.015, 1) ^ 0.85 + 0.6), 1, max)
end
-- Calls put(x, z, size 0..1) for each plant of a drift of n round x, z; gap = least distance between two plants.
local function drift(
	x: number,
	z: number,
	n: number,
	spread: number,
	gap: number,
	put: (number, number, number) -> boolean,
	angle: number?
)
	local a = angle or RNG:NextNumber(0, 6.283)
	local ca, sa = math.cos(a), math.sin(a)
	local long, wide =
		spread * math.sqrt(n) * RNG:NextNumber(0.8, 1.5), spread * math.sqrt(n) * RNG:NextNumber(0.4, 0.85)
	local spots: { Vector2 } = {}
	for i = 1, n do
		for _ = 1, 6 do
			local u, v = gauss() * 0.55, gauss() * 0.55
			if i == 1 then
				u, v = 0, 0
			elseif RNG:NextNumber() < 0.08 then -- a stray
				u, v = u * 2.4, v * 2.4
			end
			local p = Vector2.new(x + ca * u * long - sa * v * wide, z + sa * u * long + ca * v * wide)
			local crowded = false
			for _, q in spots do
				if (q - p).Magnitude < gap * RNG:NextNumber(0.55, 1.2) then
					crowded = true
					break
				end
			end
			if not crowded then
				local heart = math.exp(-(u * u + v * v) * 1.1)
				if
					put(p.X, p.Y, math.clamp(heart * RNG:NextNumber(0.45, 1) + RNG:NextNumber(0, 0.18), 0, 1))
				then
					table.insert(spots, p)
					break
				end
			end
		end
	end
end

-- Compositions ---------------------------------------------------------------------------------------------
-- Damp wood and stone attract moss, ferns and mushrooms later on: { x, z, radius }
local wood: { { number } } = {}
local stone: { { number } } = {}

-- a log lies on the ground along its own +X
local function log(kind: string, x: number, z: number, s: number, yaw: number): boolean
	local len = (if kind == "LogA" then 36 else 17) * s
	local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	for t = -0.5, 0.5, 0.25 do
		local px, pz = x + dir.X * len * t, z + dir.Z * len * t
		if
			pathDist(px, pz) < 6 + 3 * s
			or lakeDist(px, pz) < -4
			or edgeIn(px, pz) < 20
			or not free(px, pz, 3 * s)
		then
			return false
		end
	end
	local a, b =
		ground(x - dir.X * len * 0.4, z - dir.Z * len * 0.4),
		ground(x + dir.X * len * 0.4, z + dir.Z * len * 0.4)
	local mid = ground(x, z)
	if math.abs(a.Y - b.Y) > len * 0.32 or math.abs((a.Y + b.Y) / 2 - mid.Y) > 2.2 * s + 1 then
		return false
	end
	local along = (b - a).Unit
	local side = along:Cross(Vector3.yAxis).Unit
	local at = (a + b) / 2 - Vector3.new(0, 0.5 * s, 0)
	local m = place(
		kind,
		CFrame.fromMatrix(at, along, side:Cross(along)) * CFrame.Angles(RNG:NextNumber(-0.25, 0.25), 0, 0),
		s,
		"Wood"
	)
	veins(m, 0.15)
	for t = -0.4, 0.4, 0.2 do
		claim(x + dir.X * len * t, z + dir.Z * len * t, 2.4 * s)
		table.insert(wood, { x + dir.X * len * t, z + dir.Z * len * t, 3.4 * s })
	end
	return true
end
local function rock(kind: string, x: number, z: number, s: number, sink: number, keep: number?): boolean
	if pathDist(x, z) < 6 + 5 * s or edgeIn(x, z) < 10 or not free(x, z, (keep or 3) * s) then
		return false
	end
	local g, n = ground(x, z)
	local up = Vector3.yAxis:Lerp(n, 0.5).Unit
	place(
		kind,
		CFrame.new(g - up * sink * s)
			* CFrame.fromRotationBetweenVectors(Vector3.yAxis, up)
			* CFrame.Angles(
				RNG:NextNumber(-0.14, 0.14),
				RNG:NextNumber(0, 6.283),
				RNG:NextNumber(-0.14, 0.14)
			),
		s,
		"Rocks"
	)
	claim(x, z, (keep or 3) * s)
	table.insert(stone, { x, z, (keep or 3) * s * 1.2 })
	return true
end
-- bare where it is dry, mossy where it is damp
local function smallRock(x: number, z: number): string
	return if RNG:NextNumber() < 0.15 + moisture(x, z) * 0.8
		then (if RNG:NextNumber() < 0.5 then "MossRockA" else "MossRockB")
		else (if RNG:NextNumber() < 0.6 then "RockBareA" else "RockBareB")
end
local function boulders(x: number, z: number, big: number, n: number): boolean
	if not rock(if RNG:NextNumber() < 0.7 then "BoulderBig" else "RockSlabs", x, z, big, 1.6, 11) then
		return false
	end
	local a = RNG:NextNumber(0, 6.283)
	for _ = 1, n do -- fallen pieces, most of them on one side
		a += RNG:NextNumber(-0.9, 0.9)
		local d = big * RNG:NextNumber(11, 24)
		local px, pz = x + math.cos(a) * d, z + math.sin(a) * d
		local s = big * RNG:NextNumber(0.35, 1.0) * (if RNG:NextNumber() < 0.2 then 1.5 else 0.8)
		rock(smallRock(px, pz), px, pz, s, 0.9, 4)
	end
	return true
end
-- nearest point of a set of lines and its direction
local function snap(lines: { { Vector3 } }, p: Vector3): (Vector3, Vector3, number)
	local best, bd, dir = p, 1e9, Vector3.xAxis
	for _, line in lines do
		local c = curve(line, 4)
		for i = 2, #c - 1 do
			local d = flatDist(p.X, p.Z, c[i])
			if d < bd then
				best, bd, dir = c[i], d, (c[i + 1] - c[i - 1]).Unit
			end
		end
	end
	return best, dir, bd
end
local ARCH: { [string]: { number } } = { RootArchA = { 24, 13 }, RootArchB = { 24, 13 }, ArchC = { 12, 5 } } -- half span, foot radius
local archAt: { Vector3 } = {}
-- dir = the way you walk through it
local function arch(kind: string, at: Vector3, dir: Vector3, s: number, sink: number, vein: number): boolean
	local half, foot = ARCH[kind][1] * s, ARCH[kind][2] * s
	for _, k in { -1, 1 } do
		local x, z = at.X + dir.Z * half * k, at.Z - dir.X * half * k
		if not free(x, z, foot * 0.8) or lakeDist(x, z) < -6 then
			return false
		end
	end
	local g = ground(at.X, at.Z) - Vector3.new(0, sink * s, 0)
	local tilt = (
		ground(at.X + dir.Z * half, at.Z - dir.X * half).Y
		- ground(at.X - dir.Z * half, at.Z + dir.X * half).Y
	) / (2 * half)
	if math.abs(tilt) > 0.4 then
		return false
	end
	local m = place(kind, CFrame.lookAt(g, g + Vector3.new(dir.X, 0, dir.Z)) * CFrame.Angles(
		RNG:NextNumber(-0.06, 0.06),
		RNG:NextNumber(-0.22, 0.22),
		-- the foot on the higher ground stays level with it
		math.atan(tilt)
			* (if CFrame.lookAt(g, g + dir).RightVector:Dot(Vector3.new(dir.Z, 0, -dir.X)) > 0 then 1 else -1)
	), s, "RootArches")
	veins(m, vein)
	for _, k in { -1, 1 } do
		claim(at.X + dir.Z * half * k, at.Z - dir.X * half * k, foot)
		table.insert(wood, { at.X + dir.Z * half * k, at.Z - dir.X * half * k, foot * 0.9 })
	end
	table.insert(archAt, at)
	return true
end
local function tangle(x: number, z: number, s: number, yaw: number): boolean
	if pathDist(x, z) < 11 * s + 5 or lakeDist(x, z) < 2 or edgeIn(x, z) < 20 then
		return false
	end
	local g, n = ground(x, z)
	if n.Y < 0.86 then
		return false
	end
	local m = place(
		"Tangle",
		CFrame.new(g - Vector3.new(0, 0.5 * s, 0))
			* CFrame.fromRotationBetweenVectors(Vector3.yAxis, n)
			* CFrame.Angles(0, yaw, 0),
		s,
		"Wood"
	)
	veins(m, 0.3)
	table.insert(wood, { x, z, 11 * s })
	return true
end
-- a spot that fits, not too close to the others of its sort
local function spots(
	n: number,
	tries: number,
	apart: number,
	ok: (number, number) -> number,
	build: (number, number) -> boolean
): number
	local got: { Vector2 } = {}
	for _ = 1, tries do
		if #got >= n then
			break
		end
		local x, z = randWedge()
		local p = Vector2.new(x, z)
		if edgeIn(x, z) > 24 and RNG:NextNumber() < ok(x, z) then
			local clear = true
			local d = apart * RNG:NextNumber(0.25, 1.4)
			for _, q in got do
				if (q - p).Magnitude < d then
					clear = false
					break
				end
			end
			if clear and build(x, z) then
				table.insert(got, p)
			end
		end
	end
	return #got
end

-- Landmarks and the bigger pieces of the land come first; the trees then grow round them.
function EF.compose(): string
	table.clear(wood)
	table.clear(stone)
	table.clear(archAt)
	for _, s in require(game:GetService("ReplicatedStorage").Shared.Content.SpawnPools) :: any do
		claim(s.x, s.z, 12) -- keep the creatures' spawn points open
	end
	local function hero(
		kinds: { string },
		c: Vector3,
		spread: number,
		s: number,
		yaw: number?
	): (number?, number?)
		for _, kind in kinds do
			if kit:FindFirstChild(kind) then
				for try = 1, 160 do -- look a little further away each time
					local x, z = randIn(c, spread * (0.6 + try / 80))
					if tree(kind, x, z, s, 1, yaw) then
						return x, z
					end
				end
				return nil, nil
			end
		end
		return nil, nil
	end
	-- 1 an enormous willow over a glowing pond, on whichever bank has room for it
	for _, i in { 5, 2, 1, 7 } do
		local q = PONDS[i]
		local found = false
		for step = 0, 11 do
			local a = 2.1 + step * 0.52
			local d = q.r + 15 + (step % 3) * 4
			local x = hero(
				{ "WillowGrand", "WillowA" },
				q.c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d),
				5,
				1.2 - step * 0.02
			)
			if x then
				found = true
				break
			end
		end
		if found then
			break
		end
	end
	-- 2 the oldest tree, its roots running far through the ground
	do
		local x, z = hero({ "AncientTree" }, polar(1000, 1), 14, 1.65)
		if x and z then
			for i = 0, 4 do
				local a = i * 1.26 + RNG:NextNumber(-0.3, 0.3)
				tangle(x + math.cos(a) * 46, z + math.sin(a) * 46, RNG:NextNumber(0.9, 1.4), -a)
			end
		end
	end
	-- 3 a giant that fell long ago
	for _ = 1, 60 do
		local x, z = randIn(polar(560, -31), 26)
		if log("LogA", x, z, 2.1, RNG:NextNumber(0, 6.283)) then
			break
		end
	end
	-- 4 a small clearing ringed by tall crooked trees
	do
		local c = CLEARINGS[4].c
		for i = 0, 8 do
			local a = i / 9 * 6.283 + RNG:NextNumber(-0.25, 0.25)
			local d = RNG:NextNumber(31, 42)
			local kind = if i % 3 == 1 then "CrookedA" else "CrookedB"
			tree(
				kind,
				c.X + math.cos(a) * d,
				c.Z + math.sin(a) * d,
				RNG:NextNumber(0.8, 1.25),
				0,
				RNG:NextNumber(0, 6.283)
			)
		end
	end
	-- 5 a heap of enormous boulders
	for _ = 1, 40 do
		local x, z = randIn(polar(835, -8), 24)
		if boulders(x, z, 1.9, 9) then
			break
		end
	end
	-- 6 passages under hanging willow branches
	for _, at in { polar(620, 16), polar(717, -12), polar(420, 13) } do
		local p, dir = snap(PATHS, at)
		for _, k in { -1, 1 } do
			for _ = 1, 12 do
				local s = RNG:NextNumber(0.95, 1.25)
				local d = 12 * s * 1.05 + RNG:NextNumber(5.5, 8)
				local t = RNG:NextNumber(-8, 8)
				if
					tree(
						if k < 0 then "WillowA" else "WillowB",
						p.X + dir.Z * d * k + dir.X * t,
						p.Z - dir.X * d * k + dir.Z * t,
						s,
						0,
						-- WillowB leans along its +X: over the path
						if k < 0 then nil else math.atan2(dir.X * k, dir.Z * k) + math.pi / 2
					)
				then
					break
				end
			end
		end
	end
	-- 7 single old giants, far apart and of different kinds
	for _, h in
		{
			{ { "Stilt", "AncientTree" }, polar(690, 30), 1.0 },
			{ { "Oak", "AncientTree" }, polar(520, -12), 1.2 },
			{ { "Cedar", "AncientTree" }, polar(915, -31), 1.15 },
			{ { "Yew", "AncientTree" }, polar(585, 25), 1.1 },
			{ { "AncientTree" }, polar(352, 13), 1.05 },
			{ { "AncientTree" }, polar(790, 7), 1.3 },
			{ { "AncientTree" }, polar(455, -36), 1.0 },
			{ { "AncientTree" }, polar(745, -20), 1.15 },
		} :: any
	do
		hero(h[1], h[2], 24, h[3])
	end

	-- arches all through the forest: some you walk through, many half sunk among the trees
	local n = 0
	for _, r in { 408, 476, 566, 655, 742, 824, 892, 610, 700, 790, 868 } do
		local line = PATHS[if n % 2 == 0 then 1 else 2]
		n += 1
		local c = curve(line, 4)
		local pick: Vector3? = nil
		local best = 1e9
		for _, p in c do
			local d = math.abs(math.sqrt(p.X * p.X + p.Z * p.Z) - r - RNG:NextNumber(-22, 22))
			if d < best then
				best, pick = d, p
			end
		end
		local clear = true
		for _, q in archAt do
			clear = clear and ((pick :: Vector3) - q).Magnitude > RNG:NextNumber(28, 70)
		end
		if clear and streamDist((pick :: Vector3).X, (pick :: Vector3).Z) > 16 then
			local p, dir = snap({ line }, pick :: Vector3)
			local roll = RNG:NextNumber()
			if roll < 0.36 then
				arch("ArchC", p, dir, RNG:NextNumber(1.45, 1.9), 0.6, 0.6)
			else
				arch(
					if roll < 0.68 then "RootArchA" else "RootArchB",
					p,
					dir,
					RNG:NextNumber(1.0, 1.5),
					1.5,
					0.6
				)
			end
		end
	end
	local hidden = spots(24, 900, 60, function(x, z)
		return 0.25 + density(x, z) * 0.7
	end, function(x, z)
		if pathDist(x, z) < 34 then
			return false
		end
		local a = RNG:NextNumber(0, 6.283)
		local kind = if RNG:NextNumber() < 0.6
			then "ArchC"
			else (if RNG:NextNumber() < 0.5 then "RootArchA" else "RootArchB")
		local s = if kind == "ArchC" then RNG:NextNumber(0.5, 1.6) else RNG:NextNumber(0.4, 1.1)
		return arch(
			kind,
			Vector3.new(x, 0, z),
			Vector3.new(math.cos(a), 0, math.sin(a)),
			s,
			RNG:NextNumber(0.5, 3.5),
			0.3
		)
	end)
	-- fallen trunks over the river
	for _, b in
		{
			{ "RootArchB", polar(505, 9), 1.0 },
			{ "RootArchB", polar(385, -6), 0.95 },
			{ "RootArchA", polar(756, 20), 0.8 },
		} :: any
	do
		local p, dir = snap(STREAMS, b[2])
		place(
			b[1],
			CFrame.lookAt(Vector3.new(p.X, -5, p.Z), Vector3.new(p.X, -5, p.Z) + dir),
			b[3],
			"RootArches"
		)
	end
	-- boulders: a few heaps, more single stones, on dry knolls as well as in wet hollows
	local heaps = spots(17, 700, 75, function(x, z)
		return 0.35 + open(x, z) * 0.3
	end, function(x, z)
		return boulders(x, z, 0.4 + 1.0 * RNG:NextNumber() ^ 1.8, clumpSize(8))
	end)
	-- old wood
	local logs = spots(24, 1400, 45, function(x, z)
		return 0.2 + moisture(x, z) * 0.7
	end, function(x, z)
		local s = 0.55 + 0.95 * RNG:NextNumber() ^ 1.6
		return log("LogA", x, z, s, RNG:NextNumber(0, 6.283))
	end)
	local small = spots(34, 1400, 26, function(x, z)
		return 0.15 + density(x, z) * 0.8
	end, function(x, z)
		return log("LogB", x, z, RNG:NextNumber(0.6, 1.7), RNG:NextNumber(0, 6.283))
	end)
	local stumps = spots(20, 700, 40, function(x, z)
		return 0.3 + open(x, z) * 0.4
	end, function(x, z)
		local s = RNG:NextNumber(0.5, 1.5)
		if
			pathDist(x, z) < 9 * s + 5
			or lakeDist(x, z) < 6
			or streamDist(x, z) < 16
			or not free(x, z, 5 * s)
		then
			return false
		end
		local g = ground(x, z)
		place(
			"Stump",
			CFrame.new(g - Vector3.new(0, 0.6 * s, 0))
				* CFrame.Angles(RNG:NextNumber(-0.1, 0.1), RNG:NextNumber(0, 6.283), 0),
			s,
			"Wood"
		)
		claim(x, z, 4 * s)
		table.insert(wood, { x, z, 6 * s })
		return true
	end)
	return `path arches={#archAt - hidden} hidden arches={hidden} heaps={heaps} logs={logs}+{small} stumps={stumps}`
end

-- The roof ---------------------------------------------------------------------------------------------------
-- Old tall trees close the forest overhead. They are placed by the sky they cover, not by the ground they take:
-- a coarse grid remembers how much crown hangs over each spot, and a new giant only grows where enough open sky is
-- left. Few trunks therefore carry a roof with irregular gaps, and the ground stays free to walk.
-- crown = crown radius, w = how common, s0..s1 = scale (most stand 80 to 150 studs tall)
local ROOF: { [string]: { crown: number, w: number, s0: number, s1: number } } = {
	Ash = { crown = 24, w = 1, s0 = 1.25, s1 = 2.0 },
	Twin = { crown = 25, w = 0.9, s0 = 1.25, s1 = 1.95 },
	BroadA = { crown = 21, w = 0.3, s0 = 1.3, s1 = 1.95 },
	BroadB = { crown = 22, w = 0.3, s0 = 1.15, s1 = 1.8 },
	Stilt = { crown = 34, w = 0.3, s0 = 0.95, s1 = 1.35 },
	Oak = { crown = 36, w = 0.4, s0 = 1.2, s1 = 1.7 },
	AncientTree = { crown = 35, w = 0.12, s0 = 1.0, s1 = 1.4 },
	Cedar = { crown = 26, w = 0.12, s0 = 1.0, s1 = 1.3 },
	Rowan = { crown = 16.5, w = 0.2, s0 = 1.6, s1 = 2.3 }, -- lower than the rest: a second storey
}
local CROWN: { [string]: number } = { -- the other kinds that already shade something
	WillowA = 21,
	WillowB = 21,
	WillowGrand = 33,
	CrookedA = 18,
	CrookedB = 23,
	Yew = 25,
}
local ROOF_MAX, HEDGE_MAX = 320, 110
local HOLE = 0.3 -- share of new sky a tree must cover to be worth it when the last holes are closed
local SKY = 8 -- grid cell
local cover: { [number]: number } = {} -- crowns over each cell
local function eachCell(x: number, z: number, r: number, visit: (number, number, number) -> ())
	for cx = (x - r) // SKY, (x + r) // SKY do
		for cz = (z - r) // SKY, (z + r) // SKY do
			local px, pz = (cx + 0.5) * SKY, (cz + 0.5) * SKY
			if (px - x) ^ 2 + (pz - z) ^ 2 < r * r then
				visit(cx * 4096 + cz, px, pz)
			end
		end
	end
end
local function shade(kind: string, x: number, z: number, s: number)
	local c = if ROOF[kind] then ROOF[kind].crown else CROWN[kind]
	if c then
		eachCell(x, z, c * s * 0.94, function(k)
			cover[k] = (cover[k] or 0) + 1
		end)
	end
end
-- how much roof a place wants, 0..1: only the lake and the hearts of the bigger clearings stay open
local function roofWish(x: number, z: number): number
	if edgeIn(x, z) < -8 then
		return 0
	end
	return (1 - smooth(0.45, 0.85, open(x, z))) * smooth(-16, 4, bigLake(x, z))
end
local function canopy(): number
	table.clear(cover)
	for _, t in trees do -- the landmarks are standing already
		shade(t[4], t[1], t[2], t[6])
	end
	local names: { string } = {}
	for name in ROOF do
		if kit:FindFirstChild(name) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local n = 0
	local function grow(x: number, z: number, need: number, gap: number, only: string?): string?
		local total, w = 0, {}
		for i, name in names do -- wandering groves again, but every kind may turn up anywhere
			w[i] = ROOF[name].w * math.exp(2.4 * math.noise(x / 120, z / 120, 70 + i * 5.17))
			total += w[i]
		end
		local roll = RNG:NextNumber() * total
		local kind = names[1]
		for i, v in w do
			roll -= v
			if roll <= 0 then
				kind = names[i]
				break
			end
		end
		kind = only or kind
		local k = ROOF[kind]
		local s = k.s0 + (k.s1 - k.s0) * RNG:NextNumber() ^ 1.3
		local want, all = 0, 0
		eachCell(x, z, k.crown * s, function(c, px, pz)
			all += 1
			if not cover[c] then
				want += roofWish(px, pz)
			end
		end)
		if want < need * all or not tree(kind, x, z, s, gap, nil, RNG:NextNumber(0, 0.05), 0.16) then
			return nil
		end
		shade(kind, x, z, s)
		n += 1
		return kind
	end
	-- three rounds: the first giants stand free, the later ones squeeze into the gaps that are left
	for round, tries in { 2200, 5000, 14000 } do
		for _ = 1, tries do
			if n >= ROOF_MAX then
				break
			end
			local x, z = randWedge()
			local e = edgeIn(x, z)
			if e > 8 and x * x + z * z > (R_IN + 26) ^ 2 and cliffSite(x, z) then
				local d = density(x, z)
				-- close woods overlap their crowns, thin woods leave gaps
				local need = (if round == 1 then 0.8 elseif round == 2 then 0.58 else 0.42)
					- 0.2 * d * RNG:NextNumber()
					- (if pathDist(x, z) < 42 then 0.3 else 0) -- branches reach over the paths
				local kind = grow(x, z, need, 2 + 8 * RNG:NextNumber() * (1 - d))
				if kind and d > 0.4 and RNG:NextNumber() < 0.22 then -- a twin giant close by
					local a, r = RNG:NextNumber(0, 6.283), RNG:NextNumber(24, 44)
					grow(x + math.cos(a) * r, z + math.sin(a) * r, 0.25, 0, kind)
				end
			end
		end
	end
	-- last round: look for the holes that are left, first over the paths, and grow the nearest tree that covers them
	for _, near in { 40, 1e9 } do
		for cx = R_IN // SKY + 4, R_OUT // SKY do
			for cz = -cx, cx do
				local px, pz = (cx + 0.5) * SKY, (cz + 0.5) * SKY
				local function bare(dx: number, dz: number): boolean
					return cover[(cx + dx) * 4096 + cz + dz] == nil
				end
				if
					edgeIn(px, pz) > 20
					and pathDist(px, pz) < near
					and bare(0, 0)
					and bare(1, 0)
					and bare(-1, 0)
					and bare(0, 1)
					and bare(0, -1)
					and roofWish(px, pz) > 0.7
				then
					for try = 1, 30 do
						local a, r = RNG:NextNumber(0, 6.283), RNG:NextNumber(6, 14 + try)
						local x, z = px + math.cos(a) * r, pz + math.sin(a) * r
						if edgeIn(x, z) > 8 and cliffSite(x, z) and grow(x, z, HOLE, 1) then
							break
						end
					end
				end
			end
		end
	end
	return n
end

-- The border: trees that carry leaves down to the ground, on the crest of the ridge and on its inner slope, so the
-- forest does not end in bare trunks with sky between them
local HEDGE: { [string]: { number } } = { -- { how common, scale from, to, leaf radius }
	Cedar = { 0.5, 0.6, 1.0, 26 },
	Yew = { 0.5, 0.8, 1.25, 25 },
	Hawthorn = { 1, 1.0, 1.7, 15 },
	Rowan = { 0.6, 0.8, 1.4, 17 },
	WillowA = { 0.3, 0.8, 1.3, 21 },
	CrookedA = { 0.7, 0.9, 1.4, 18 },
	Oak = { 0.4, 0.6, 0.95, 36 },
	Hazel = { 0.7, 1.0, 1.6, 12 },
}
local function hedge(): number
	local names: { string } = {}
	for name in HEDGE do
		if kit:FindFirstChild(name) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local low: { [number]: boolean } = {}
	local n = 0
	for _ = 1, 6000 do
		if n >= HEDGE_MAX then
			break
		end
		local a = RNG:NextNumber(-HALF - 4, HALF + 4)
		local p = polar(
			if RNG:NextNumber() < 0.5
				then RNG:NextNumber(R_OUT - 40, R_OUT + 20)
				else RNG:NextNumber(R_IN + 40, R_OUT),
			a
		)
		local x, z = p.X, p.Z
		local e = edgeIn(x, z)
		if e > -18 and e < 30 and cliffSite(x, z) then
			local kind = names[RNG:NextInteger(1, #names)]
			local h = HEDGE[kind]
			if RNG:NextNumber() < h[1] then
				local s = RNG:NextNumber(h[2], h[3])
				local new, all = 0, 0
				eachCell(x, z, h[4] * s, function(c)
					all += 1
					if not low[c] then
						new += 1
					end
				end)
				if
					new >= all * RNG:NextNumber(0.45, 0.95)
					and tree(kind, x, z, s, 0, nil, RNG:NextNumber(0, 0.08), 0.12)
				then
					n += 1
					eachCell(x, z, h[4] * s, function(c)
						low[c] = true
					end)
				end
			end
		end
	end
	return n
end

-- The woods: each kind has its own wandering groves and likes; stands close up, thin out and stop, single trees stay
function EF.trees(): string
	local names: { string } = {}
	for name in KINDS do
		if kit:FindFirstChild(name) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local roof = canopy()
	local rim = hedge()
	local function pick(x: number, z: number): string
		local d, m = density(x, z), moisture(x, z)
		local shaded = cover[(x // SKY) * 4096 + z // SKY] ~= nil
		local total, w = 0, {}
		for i, name in names do
			local k = KINDS[name]
			local v = k.w * k.eco(d, m) * math.exp(3.4 * math.noise(x / 105, z / 105, 40 + i * 7.31))
			if shaded and k.foot >= 12 and string.sub(name, 1, 6) ~= "Willow" then -- under the roof mostly small trees
				v *= 0.1
			end
			w[i] = v
			total += v
		end
		local roll = RNG:NextNumber() * total
		for i, v in w do
			roll -= v
			if roll <= 0 then
				return names[i]
			end
		end
		return names[1]
	end
	local n = 0
	for _ = 1, 24000 do
		if n >= 240 then
			break
		end
		local x, z = randWedge()
		local e = edgeIn(x, z)
		local d = density(x, z)
		if e > 6 and cliffSite(x, z) and RNG:NextNumber() < (if e < 45 then 1 else 0.02 + d ^ 1.5) then
			local kind = pick(x, z)
			local k = KINDS[kind]
			-- many middling trees, some saplings, now and then a giant
			local t = RNG:NextNumber()
			local s = k.s0 + (k.s1 - k.s0) * (if RNG:NextNumber() < 0.25 then t else t * t)
			local gap = if e < 45 then 5 else (1.5 + 17 * (1 - d) ^ 1.4) * RNG:NextNumber(0.3, 1.5)
			local lean = if RNG:NextNumber() < 0.18
				then RNG:NextNumber(0.07, 0.2)
				else RNG:NextNumber(0, 0.05)
			if tree(kind, x, z, s, gap, nil, if k.foot * s > 17 then 0 else lean) then
				n += 1
				if RNG:NextNumber() < 0.3 and d > 0.45 then -- a close neighbour or two of the same kind
					for _ = 1, RNG:NextInteger(1, 3) do
						local a = RNG:NextNumber(0, 6.283)
						local r = k.foot * s * RNG:NextNumber(0.75, 1.4)
						if
							tree(
								kind,
								x + math.cos(a) * r,
								z + math.sin(a) * r,
								s * RNG:NextNumber(0.5, 0.95),
								0,
								nil,
								lean
							)
						then
							n += 1
						end
					end
				end
			end
		end
	end
	-- root tangles creep out from some of the bigger trunks
	local loops = 0
	for _, t in trees do
		if t[3] > 9 and RNG:NextNumber() < 0.12 then
			local a = RNG:NextNumber(0, 6.283)
			local s = RNG:NextNumber(0.5, 1.1)
			local d = t[3] * 0.8 + 9 * s
			if tangle(t[1] + math.cos(a) * d, t[2] + math.sin(a) * d, s, -a) then
				loops += 1
			end
		end
	end
	local by: { [string]: number } = {}
	for _, t in trees do
		by[t[4]] = (by[t[4]] or 0) + 1
	end
	local s = `{#trees} roof={roof} rim={rim} tangles={loops}`
	for k, v in by do
		s ..= ` {k}={v}`
	end
	return s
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

-- The glow of the lake bed lies on it, tilted with the ground (a diver would see a sheet that floats). None at the way
-- into the cave: the place where the lake is dark gives nothing away.
function EF.bedGlow(f: Instance): number
	for _, d in f:GetChildren() do
		if d.Name == "BedGlow" and d:IsA("BasePart") and d.Size.X >= 1 then -- the ponds have round ones
			d:Destroy()
		end
	end
	local step, n = 10, 0
	for gx = -160, 160, step do
		for gz = -160, 160, step do
			local x, z = LAKE.X + gx, LAKE.Z + gz
			local hole = CaveConfig.EntranceAt
			local off = math.sqrt((x - hole.X) ^ 2 + (z - hole.Z) ^ 2)
			if bigLake(x, z) < -16 and off > 21 then
				local at, normal = ground(x, z)
				local right = normal:Cross(Vector3.zAxis).Unit
				local p = Instance.new("Part")
				p.Name = "BedGlow"
				p.Size = Vector3.new(step + 0.6, 0.05, step + 0.6)
				p.CFrame = CFrame.fromMatrix(at + normal * 0.12, right, normal)
				p.Color = Color3.fromRGB(20, 66, 170)
				p.Material = Enum.Material.Neon
				p.Transparency = 0.45
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
				p.Parent = f
				n += 1
			end
		end
	end
	return n
end

-- Mushrooms as tall as a tree are solid with their true shape: the stem stops you, under the cap there is room.
function EF.giants(mushrooms: Instance): string
	local shapes: { [string]: MeshPart } = {}
	local n = 0
	for _, root in { ServerStorage:FindFirstChild("ForestKit") :: Instance, mushrooms } do
		for _, m in root:GetChildren() do
			local p = m.Name:match("^MushGiant") and m:FindFirstChildWhichIsA("MeshPart", true)
			if p then
				local shape = shapes[p.MeshId]
				if not shape then
					shape = game:GetService("AssetService"):CreateMeshPartAsync(
						p.MeshContent,
						{ CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition } :: any
					)
					shapes[p.MeshId] = shape
				end
				local texture = p.TextureID
				p:ApplyMesh(shape) -- takes the bare shape's empty texture with it: without the next line the caps are white
				p.TextureID = texture
				p.CanCollide, p.CanQuery = true, true
				n += 1
			end
		end
	end
	return `giant mushrooms: {n}`
end

-- Glowing lake bed, lotus, pads, shore rocks
function EF.lake()
	local f = into("LakeGlow")
	EF.bedGlow(f)
	for k = 0, 17 do
		local a = k / 18 * 6.283
		for _, t in { 0.3, 0.68 } do
			local r = 40
			while bigLake(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < 0 do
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
	-- lotus and pads: a few uneven rafts drifted against the shores, some lone plants, open water in the middle
	local taken: { { number } } = {}
	local function float(kind: string, x: number, z: number, scale: number): boolean
		if lakeDist(x, z) > -4.5 * scale or streamDist(x, z) < 7 then
			return false
		end
		local r = (if kind == "Lotus" then 2.7 else 3.6) * scale
		for _, q in taken do
			if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < ((q[3] + r) * 0.86) ^ 2 then
				return false
			end
		end
		table.insert(taken, { x, z, r })
		place(
			kind,
			CFrame.new(x, if kind == "Lotus" then 0.12 else RNG:NextNumber(0.01, 0.05), z)
				* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			scale,
			"LakeLife"
		)
		return true
	end
	local function shorePoint(depth: number): (number, number, number)
		local a = RNG:NextNumber(0, 6.283)
		local r = 160
		while r > 10 and bigLake(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) > -depth do
			r -= 2
		end
		return LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r, a + math.pi / 2 -- along the shore
	end
	local rafts: { Vector2 } = {}
	for _, raft in
		{ -- { lotus, pads, distance from the shore }
			{ 17, 20, 18 },
			{ 10, 15, 15 },
			{ 7, 5, 22 },
			{ 4, 10, 10 },
			{ 5, 4, 32 },
			{ 0, 11, 11 },
			{ 3, 8, 12 },
			{ 0, 5, 14 },
			{ 1, 2, 12 },
			{ 1, 0, 44 },
			{ 0, 3, 26 },
			{ 1, 1, 8 },
		}
	do
		local x, z, along = 0, 0, 0
		for _ = 1, 40 do
			x, z, along = shorePoint(raft[3])
			local clear = true
			for _, q in rafts do
				clear = clear and (q - Vector2.new(x, z)).Magnitude > 34
			end
			if clear then
				break
			end
		end
		table.insert(rafts, Vector2.new(x, z))
		along += RNG:NextNumber(-0.4, 0.4)
		local lotus = 0
		drift(x, z, raft[1], 5.2, 3, function(px, pz, k)
			local ok = float("Lotus", px, pz, 0.45 + 1.5 * k * k)
			if ok then
				lotus += 1
				if lotus % 5 == 1 then
					light(f, Vector3.new(px, 2.5, pz), PINK, 18, 1.7)
				end
			end
			return ok
		end, along)
		drift(x, z, raft[2], 6.5, 3, function(px, pz, k)
			return float("LilyPads", px, pz, 0.4 + 1.0 * k)
		end, along)
	end
	for deg = 0, 359, 7 do
		local a = math.rad(deg + RNG:NextNumber(-6, 6))
		local r = 40
		while bigLake(LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r) < RNG:NextNumber(-3, 4) do
			r += 2
		end
		local x, z = LAKE.X + math.cos(a) * r, LAKE.Z + math.sin(a) * r
		if pathDist(x, z) > 15 and streamDist(x, z) > 9 and math.noise(a * 3.1, 7.7) > -0.12 then
			local kind = if RNG:NextNumber() < 0.5 then "MossRockA" else "MossRockB"
			place(
				kind,
				CFrame.new(x, RNG:NextNumber(-1, 0.6), z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
				RNG:NextNumber(0.7, 1.5),
				"Rocks"
			)
		end
	end
	-- ponds: a glowing heart, a little lotus or only pads
	for i, q in PONDS do
		local p = Instance.new("Part")
		p.Name = "BedGlow"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.4, q.r * 1.3, q.r * 1.3)
		p.CFrame = CFrame.new(q.c.X, -4.6, q.c.Z) * CFrame.Angles(0, 0, math.pi / 2)
		p.Color = if i % 3 == 0 then Color3.fromRGB(18, 92, 120) else Color3.fromRGB(20, 66, 170)
		p.Material = Enum.Material.Neon
		p.Transparency = 0.5
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = f
		light(f, Vector3.new(q.c.X, 3, q.c.Z), BLUE, q.r * 1.7, 1.4)
		local a = RNG:NextNumber(0, 6.283)
		local x, z = q.c.X + math.cos(a) * q.r * 0.5, q.c.Z + math.sin(a) * q.r * 0.5
		if i % 2 == 1 then
			drift(x, z, RNG:NextInteger(2, 6), 4, 3, function(px, pz, k)
				return float("Lotus", px, pz, 0.4 + 1.1 * k)
			end)
		end
		drift(x, z, RNG:NextInteger(3, 11), 5, 3, function(px, pz, k)
			return float("LilyPads", px, pz, 0.35 + 0.8 * k)
		end)
	end
end

local count: { [string]: number } = {}
-- one plant on the ground; false when the spot is taken, too steep, on a path or in the water
local function put(x: number, z: number, s: number, kind: string, folder: string, o: any): boolean
	if
		edgeIn(x, z) <= 4
		or pathDist(x, z) <= (o.path or 6)
		or lakeDist(x, z) <= (o.lake or 3)
		or streamDist(x, z) <= (o.stream or 10)
		or (o.clear and not free(x, z, o.clear * s))
	then
		return false
	end
	local g, nrm = ground(x, z)
	if nrm.Y <= (o.flat or 0.72) then
		return false
	end
	local up = Vector3.yAxis:Lerp(nrm, o.tilt or 0.7).Unit
	local m = place(
		kind,
		CFrame.new(g - up * ((o.sink or 0.05) * s))
			* CFrame.fromRotationBetweenVectors(Vector3.yAxis, up)
			* CFrame.Angles(0, RNG:NextNumber(0, 6.283), 0),
		s,
		folder
	)
	m:SetAttribute("Floor", true)
	if o.claim then
		claim(x, z, o.claim * s)
	end
	count[folder] = (count[folder] or 0) + 1
	return true
end
-- n plants in drifts: each drift is mostly one kind; o.max plants at most, o.spread studs per plant,
-- o.light: one light per that many plants, at the heart of the drift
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
	local c, owed = 0, 0
	for _ = 1, n * 8 do
		if c >= n then
			break
		end
		local x, z = where()
		if ok(x, z) then
			local main = kinds[RNG:NextInteger(1, #kinds)]
			local lit = false
			drift(x, z, clumpSize(o.max or 14), o.spread or 3, o.gap or 2, function(px, pz, k)
				local kind = if RNG:NextNumber() < 0.14 then kinds[RNG:NextInteger(1, #kinds)] else main
				local s = s0 + (s1 - s0) * k
				if not put(px, pz, s, kind, folder, o) then
					return false
				end
				c += 1
				owed += 1
				if o.light and not lit and owed >= o.light then
					lit, owed = true, 0
					light(
						into("Lights"),
						(ground(px, pz)) + Vector3.new(0, 2.6 * s, 0),
						o.color,
						o.range * math.sqrt(s),
						o.bright or 1.8
					)
				end
				return true
			end)
		end
	end
end
-- mushrooms: a clump shares one shape and one colour, small sprouts of that colour round the edge
local SHAPES = {
	{ "MushParasol", 0.3 },
	{ "MushBell", 0.24 },
	{ "MushTrumpet", 0.17 },
	{ "MushPuff", 0.13 },
	{ "MushSprout", 0.16 },
}
local function pick(list: { { any } }): any
	local roll = RNG:NextNumber()
	for _, e in list do
		roll -= e[2]
		if roll <= 0 then
			return e[1]
		end
	end
	return list[1][1]
end
local HUES = {}
for _, c in { "Cyan", "Teal", "Violet", "Pink", "Amber" } do
	table.insert(HUES, { c, MUSH[c][1] })
end
local function mushrooms(
	n: number,
	s0: number,
	s1: number,
	where: () -> (number, number),
	max: number,
	opts: any?
)
	local o = opts or {}
	o.tilt, o.path = o.tilt or 0.4, o.path or 6.5
	local c = 0
	for _ = 1, n * 8 do
		if c >= n then
			break
		end
		local x, z = where()
		if o.ok and not o.ok(x, z) then
			continue
		end
		local shape, hue = pick(SHAPES), pick(HUES)
		local first = true
		drift(x, z, clumpSize(max), 2.7, 2.6, function(px, pz, k)
			local s = s0 + (s1 - s0) * k
			local kind = if not first and k < 0.3 then "MushSprout" else shape
			if not put(px, pz, s, kind .. hue, "Mushrooms", o) then
				return false
			end
			if first then
				first = false
				light(
					into("Lights"),
					(ground(px, pz)) + Vector3.new(0, 2.8 * s, 0),
					MUSH[hue][3],
					23 * math.sqrt(s),
					1.25
				)
			end
			c += 1
			return true
		end)
	end
end

-- Undergrowth ----------------------------------------------------------------------------------------------
-- Every plant has a reason to stand where it stands: light, damp, old wood, stone or water.
function EF.floor()
	table.clear(count)
	local pts: { Vector3 } = {}
	for _, l in PATHS do
		for _, p in curve(l, 5) do
			table.insert(pts, p)
		end
	end
	local function verge(w0: number, w1: number): () -> (number, number) -- beside the paths: seen up close
		return function()
			local p = pts[RNG:NextInteger(1, #pts)]
			local a, d = RNG:NextNumber(0, 6.283), RNG:NextNumber(w0, w1)
			return p.X + math.cos(a) * d, p.Z + math.sin(a) * d
		end
	end
	local function beside(list: { { number } }, k0: number, k1: number): () -> (number, number)
		return function()
			local w = list[RNG:NextInteger(1, #list)]
			local a, d = RNG:NextNumber(0, 6.283), w[3] * RNG:NextNumber(k0, k1)
			return w[1] + math.cos(a) * d, w[2] + math.sin(a) * d
		end
	end
	local function roots(): (number, number)
		local t = trees[RNG:NextInteger(1, #trees)]
		local a = RNG:NextNumber(0, 6.283)
		return t[1] + math.cos(a) * t[3] * RNG:NextNumber(0.55, 1.15),
			t[2] + math.sin(a) * t[3] * RNG:NextNumber(0.55, 1.15)
	end
	local banks: { { number } } = {} -- points on every shore and bank
	for _ = 1, 60000 do
		if #banks >= 1500 then
			break
		end
		local x, z = randWedge()
		local l, r = lakeDist(x, z), streamDist(x, z) - 14
		if math.min(l, r) > -1.5 and math.min(l, r) < 7 and cliffLift(x, z) < 1 then
			table.insert(banks, { x, z, 4 })
		end
	end
	local function chance(p: number): boolean
		return RNG:NextNumber() < p
	end
	local function light01(x: number, z: number): number
		return 1 - density(x, z)
	end

	-- moss: soft mounds and carpets where it is damp or shaded, over the feet of rocks and old wood
	scatter(150, { "MossMound" }, 0.45, 1.6, "Rocks", randWedge, function(x, z)
		return chance(moisture(x, z) * (0.35 + 0.65 * density(x, z)))
	end, { path = 13, clear = 8, claim = 7, sink = 1.2, stream = 14, max = 6, spread = 10, gap = 7 })
	local mossy = { max = 9, spread = 5, gap = 4, stream = 13, path = 5, sink = 0.12, tilt = 1, flat = 0.6 }
	scatter(330, { "MossPatch" }, 0.5, 1.7, "Greens", beside(wood, 0.5, 1.6), always :: any, mossy)
	scatter(200, { "MossPatch" }, 0.5, 1.6, "Greens", beside(stone, 0.8, 1.7), function(x, z)
		return chance(moisture(x, z) + 0.15)
	end, mossy)
	scatter(320, { "MossPatch" }, 0.5, 2.1, "Greens", roots, function(x, z)
		return chance(0.2 + moisture(x, z) * density(x, z))
	end, mossy)
	-- loose stones
	scatter(
		150,
		{ "MossRockA", "MossRockB", "RockBareA", "RockBareB" },
		0.3,
		1.1,
		"Rocks",
		randWedge,
		function(x, z)
			return chance(0.5)
		end,
		{ path = 8, clear = 4, claim = 4, sink = 0.8, max = 5, spread = 5, gap = 3 }
	)
	scatter(
		130,
		{ "Pebbles", "Pebbles", "RockBareB" },
		0.4,
		1.3,
		"Rocks",
		beside(banks, 0, 1.4),
		always :: any,
		{
			stream = 8,
			lake = -2,
			max = 7,
			spread = 4,
			gap = 3,
			sink = 0.2,
		}
	)
	scatter(70, { "Pebbles" }, 0.4, 1.0, "Rocks", verge(4, 13), function(x, z)
		return chance(0.4)
	end, { path = 3.6, max = 4, spread = 4 })

	-- mushrooms: rotting wood first, then damp roots, banks, and a few along the paths; giants stand anywhere damp
	mushrooms(230, 0.4, 1.6, beside(wood, 0.55, 1.35), 9)
	mushrooms(170, 0.4, 1.7, roots, 7, {
		ok = function(x: number, z: number)
			return chance(moisture(x, z) ^ 1.5 * 1.3)
		end,
	})
	mushrooms(90, 0.4, 1.4, beside(banks, 0.5, 3), 6)
	mushrooms(110, 0.4, 1.5, verge(6.5, 26), 8, {
		ok = function(x: number, z: number)
			return chance(moisture(x, z) * quiet(x, z))
		end,
	})
	local giants = 0
	for _ = 1, 2500 do
		if giants >= 30 then
			break
		end
		local x, z = randWedge()
		if chance(moisture(x, z) ^ 2 * quiet(x, z) * 0.8) and edgeIn(x, z) > 30 then
			local hue = pick({ { "Cyan", 0.5 }, { "Violet", 0.18 }, { "Teal", 0.22 }, { "Amber", 0.1 } })
			local shape = if chance(0.6) then "MushGiant" else "MushGiantBell"
			drift(x, z, if chance(0.55) then 1 else RNG:NextInteger(2, 4), 9, 7, function(px, pz, k)
				local s = 0.22 + 1.0 * k * RNG:NextNumber(0.5, 1)
				if
					not put(px, pz, s, shape .. hue, "Mushrooms", {
						path = 5 + 9 * s,
						clear = 6,
						claim = 6,
						sink = 0.6,
						tilt = 0.2,
					})
				then
					return false
				end
				giants += 1
				light(
					into("Lights"),
					(ground(px, pz)) + Vector3.new(0, 9 * s, 0),
					MUSH[hue][3],
					46 * math.sqrt(s),
					1.4
				)
				return true
			end)
		end
	end
	-- bracket fungi climbing some trunks
	local bark = RaycastParams.new()
	bark.FilterType = Enum.RaycastFilterType.Include
	for _, t in trees do
		if RNG:NextNumber() < (if pathDist(t[1], t[2]) < 45 then 0.4 else 0.1) then
			local trunk = (t[7] :: Model):FindFirstChild("Trunk") :: BasePart
			bark.FilterDescendantsInstances = { trunk }
			local hue = pick(HUES)
			local a = RNG:NextNumber(0, 6.283)
			local y = (t[5] :: number) + RNG:NextNumber(5, 9) * (t[6] :: number)
			for i = 1, RNG:NextInteger(1, 2) do
				local out = Vector3.new(math.cos(a), 0, math.sin(a))
				local from = Vector3.new(t[1], y, t[2]) + out * 60
				local hit = workspace:Raycast(from, -out * 60, bark)
				if hit then
					local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
					if n.Magnitude > 0.4 then
						-- the bracket grows along the model's +Z
						place(
							"MushShelf" .. hue,
							CFrame.lookAt(hit.Position, hit.Position - n) * CFrame.new(0, 0, -0.35),
							RNG:NextNumber(0.8, 1.5) * (if i == 1 then 1.2 else 0.7),
							"Mushrooms"
						)
						if i == 1 then
							light(into("Lights"), hit.Position + n.Unit * 3, MUSH[hue][3], 18, 1.5)
						end
					end
				end
				a += RNG:NextNumber(0.5, 1.2)
				y += RNG:NextNumber(3, 9)
			end
		end
	end
	-- flowers where light breaks through: carpets in the clearings, thin threads in the woods
	local MIX = { "FlowersPink", "FlowersViolet", "FlowersWhite", "FlowersBells" }
	local function sunny(x: number, z: number): boolean
		return chance((light01(x, z) ^ 2 + open(x, z)) * quiet(x, z))
	end
	local glowing =
		{ path = 5.5, light = 24, color = PINK, range = 17, bright = 1.1, max = 46, spread = 2.1, gap = 1.7 }
	scatter(760, MIX, 0.45, 1.35, "Flowers", randWedge, sunny, glowing)
	scatter(430, MIX, 0.4, 1.2, "Flowers", verge(5.5, 24), sunny, glowing)
	scatter(
		210,
		MIX,
		0.4,
		1.2,
		"Flowers",
		beside(banks, 1, 5),
		always :: any,
		{ max = 16, spread = 2.1, gap = 1.7 }
	)
	scatter(150, { "FlowersBells" }, 0.5, 1.2, "Flowers", roots, function(x, z) -- bluebells like the shade
		return chance(density(x, z) * 0.6)
	end, { max = 18, spread = 2, gap = 1.5 })
	scatter(
		260,
		{ "Clover" },
		0.45,
		1.3,
		"Greens",
		randWedge,
		sunny,
		{ max = 12, spread = 4, gap = 3.2, sink = 0.02 }
	)

	-- greens
	scatter(170, { "Reeds" }, 0.5, 1.35, "Greens", beside(banks, 0, 0.9), always :: any, {
		stream = 8.5,
		lake = -2.5,
		flat = 0.55,
		tilt = 0,
		max = 12,
		spread = 3,
		gap = 2,
	})
	scatter(
		560,
		{ "GrassTuft", "Fern", "TallGrass" },
		0.5,
		1.4,
		"Greens",
		beside(banks, 0.6, 4),
		always :: any,
		{
			stream = 11,
			max = 18,
			spread = 2.4,
		}
	)
	scatter(170, { "FernBig" }, 0.45, 1.35, "Greens", randWedge, function(x, z)
		return chance(moisture(x, z) * density(x, z) * 1.3)
	end, { path = 9, max = 7, spread = 6, gap = 5 })
	scatter(
		420,
		{ "Fern" },
		0.45,
		1.5,
		"Greens",
		beside(wood, 0.6, 1.7),
		always :: any,
		{ max = 8, spread = 3, gap = 2.2 }
	)
	scatter(1050, { "Fern", "GrassTuft" }, 0.4, 1.4, "Greens", randWedge, function(x, z)
		return chance(0.15 + density(x, z) * 0.6)
	end, { max = 24, spread = 2.6 })
	scatter(
		900,
		{ "TallGrass", "GrassTuft" },
		0.35,
		1.25,
		"Greens",
		randWedge,
		sunny,
		{ max = 30, spread = 2.5, gap = 1.9 }
	)
	scatter(1250, { "GrassTuft", "GrassTuft", "Fern" }, 0.35, 1.05, "Greens", verge(5.2, 32), function(x, z)
		return chance(0.3 + 0.7 * quiet(x, z))
	end, { path = 5.2, max = 22, spread = 2.3, gap = 1.8 })
	scatter(480, { "Bush" }, 0.55, 1.8, "Greens", randWedge, function(x, z)
		return chance(1 - math.abs(density(x, z) - 0.45) * 1.8)
	end, { path = 9, sink = 0.5, clear = 2, max = 10, spread = 4.2, gap = 3 })
	scatter(120, { "Sapling" }, 0.5, 1.5, "Greens", randWedge, function(x, z)
		return chance(1 - math.abs(density(x, z) - 0.35) * 2)
	end, { path = 8, clear = 3, max = 5, spread = 7, gap = 5, tilt = 0.1 })
	-- the rock steps by the falls carry the same plants
	local ar = function()
		return randIn(FALLS, 74)
	end
	scatter(26, { "MossMound", "MossRockA", "RockBareA" }, 0.4, 1.25, "Rocks", ar, always :: any, {
		path = 9,
		clear = 4,
		claim = 5,
		sink = 1.0,
		stream = 13,
		flat = 0.55,
	})
	scatter(
		280,
		{ "GrassTuft", "Fern", "FlowersWhite", "MossPatch" },
		0.5,
		1.2,
		"Greens",
		ar,
		always :: any,
		{
			flat = 0.5,
			stream = 13,
			max = 14,
			spread = 2.4,
		}
	)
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
		if t[3] > 9 and i % 5 == 0 and n < 70 then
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
	local shore = into("RitualSpots")
	local found: { Vector3 } = {}
	for _ = 1, 2500 do
		if #found >= 12 then
			break
		end
		local x, z = randIn(LAKE, 210)
		local d = bigLake(x, z)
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
				p.Parent = shore
			end
		end
	end
end

-- Willows round the lake (dan 2026-12-23: "willow trees like water right?"): a few big ones and some small, now two
-- together, now a long gap, leaning over the water. Runs last, also on a finished forest: it takes out the trees and
-- plants that stand in the way, keeps clear of paths, spawn points and the fairies' circles, and has its own random row.
function EF.shoreWillows(): string
	local world = workspace:FindFirstChild("World") :: Folder
	root = world:FindFirstChild("EnchantedForest") :: Folder
	for _, f in root:GetChildren() do
		folders[f.Name] = f :: Folder
	end
	kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	prepareKit()
	local keep: { Vector3 } = {}
	for _, s in require(game:GetService("ReplicatedStorage").Shared.Content.SpawnPools) :: any do
		table.insert(keep, Vector3.new(s.x, 12, s.z))
	end
	for _, p in into("RitualSpots"):GetChildren() do
		local at = (p :: BasePart).Position
		table.insert(keep, Vector3.new(at.X, 12, at.Z))
	end
	local old: { Vector3 } = {}
	for _, m in into("Trees"):GetChildren() do
		if string.sub(m.Name, 1, 6) == "Willow" then
			local at = (m :: Model):GetPivot().Position
			table.insert(old, Vector3.new(at.X, 0, at.Z))
		end
	end
	local rng = Random.new(77)
	local out, cut, a, i = {}, 0, 0.3, 0
	while a < 6.4 do
		i += 1
		local kind = if i % 4 == 1
			then "WillowGrand"
			elseif rng:NextNumber() < 0.55 then "WillowA"
			else "WillowB"
		local size = if kind == "WillowGrand" then rng:NextNumber(0.85, 1.1) else rng:NextNumber(0.9, 1.65)
		local done = false
		for try = 1, 40 do
			local s = size * (1 - try * 0.008)
			local foot = KINDS[kind].foot * s
			local b = a + rng:NextNumber(-0.14, 0.14)
			local want = foot * 0.42 + rng:NextNumber(0, 5)
			local r = 40
			while r < 220 and bigLake(LAKE.X + math.cos(b) * r, LAKE.Z + math.sin(b) * r) < want do
				r += 1
			end
			local x, z = LAKE.X + math.cos(b) * r, LAKE.Z + math.sin(b) * r
			local fits = pathDist(x, z) > foot * 0.8 + 5 and streamDist(x, z) > foot * 0.5 + 9
			for _, q in keep do
				fits = fits and flatDist(x, z, q) > q.Y + foot * 0.5
			end
			for _, q in old do
				fits = fits and flatDist(x, z, q) > foot * 0.5 + 12
			end
			local g = ground(x, z)
			local low = g.Y
			for k = 0, 5 do
				local q = ground(x + math.cos(k * 1.05) * foot * 0.6, z + math.sin(k * 1.05) * foot * 0.6)
				low = math.min(low, q.Y)
			end
			if fits and g.Y - low < foot * 0.45 + 1 then
				for _, f in { "Trees", "Greens", "Flowers", "Mushrooms", "Rocks", "Wood", "Lights" } do
					for _, m in into(f):GetChildren() do
						local at = if m:IsA("Model")
							then m:GetPivot().Position
							elseif m:IsA("BasePart") then m.Position
							else nil
						local big = KINDS[m.Name]
						local gap = foot * 0.5
							+ (if big and f == "Trees" then big.foot * (m :: Model):GetScale() * 0.5 else 0)
						if at and flatDist(x, z, at) < gap then
							m:Destroy()
							cut += if f == "Trees" then 1 else 0
						end
					end
				end
				local toward = math.atan2(z - LAKE.Z, LAKE.X - x) -- its +X, the way it leans, to the water
				local m = place(
					kind,
					CFrame.new(x, math.max(low, g.Y - 3.2 * s), z)
						* CFrame.Angles(0, toward + rng:NextNumber(-0.5, 0.5), 0),
					s,
					"Trees"
				)
				m:SetAttribute("PerchHeight", KINDS[kind].perch * s)
				m:SetAttribute(
					"Veins",
					(if kind == "WillowGrand" then 0.95 else 0.65) * rng:NextNumber(0.75, 1.1)
				)
				table.insert(old, Vector3.new(x, 0, z))
				table.insert(out, `{kind} {math.round(math.deg(b))} x{math.round(s * 100) / 100}`)
				done = true
				break
			end
		end
		-- two or three close together, then a stretch without
		a += if done and rng:NextNumber() < 0.4 then rng:NextNumber(0.24, 0.34) else rng:NextNumber(0.5, 0.95)
	end
	return `willows {#out} (took out {cut} trees): {table.concat(out, ", ")}`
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
	EF.lakeBed()
	EF.falls()
	say(EF.compose())
	say(`trees {EF.trees()}`)
	say("lake")
	EF.lake()
	say("floor")
	local c = EF.floor()
	say(EF.giants(into("Mushrooms")))
	EF.ambience()
	say(EF.shoreWillows())
	local s = ""
	for k, v in c do
		s ..= ` {k}={v}`
	end
	say(`done placed={placed}{s}`)
end

return EF
