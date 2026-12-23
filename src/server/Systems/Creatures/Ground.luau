--!strict
-- Where creatures may stand: floor queries, the hub border, and free places for a spawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hub = require(ReplicatedStorage.Shared.Config.Hub)

local HUB_MARGIN = 6 -- creatures stop this far outside the safe zone
local BORDER = Hub.SafeRadius + HUB_MARGIN
local PATH_MATERIAL = Enum.Material.Ground -- worldgen paints the paths with it
local MIN_UP = 0.8 -- flattest slope a creature spawns on (cosine)

local Ground = {}
local folder: Instance? = nil

function Ground.setFolder(f: Instance)
	folder = f
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Ground.inHub(pos: Vector3): boolean
	return flat(pos).Magnitude <= Hub.SafeRadius
end

-- The same point, moved out of the hub safe zone if it lies inside.
function Ground.outsideHub(pos: Vector3): Vector3
	local f = flat(pos)
	local r = f.Magnitude
	if r >= BORDER then
		return pos
	end
	local out = (if r > 0.1 then f.Unit else Vector3.xAxis) * BORDER
	return Vector3.new(out.X, pos.Y, out.Z)
end

-- `distance` shortened so that a dash from pos along dir stops at the hub border.
function Ground.clampDash(pos: Vector3, dir: Vector3, distance: number): number
	for d = 0, distance, 2 do
		if flat(pos + dir * d).Magnitude < BORDER then
			return math.max(0, d - 2)
		end
	end
	return distance
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Workspace.Terrain }

-- Terrain surface at (x, z): below every tree, arch and roof.
function Ground.terrain(x: number, z: number): RaycastResult?
	return Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -520, 0), terrainParams)
end

-- The floor under a point at about height y (works in the cave and the arenas too), and whether it is water.
-- Characters and creatures don't count as floor.
function Ground.floor(x: number, z: number, y: number): (Vector3?, boolean)
	local ignore: { Instance } = {}
	if folder then
		table.insert(ignore, folder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(x, y + 6, z), Vector3.new(0, -70, 0), params)
	if not hit then
		-- the ground rises above that height here
		hit = Workspace:Raycast(Vector3.new(x, y + 50, z), Vector3.new(0, -120, 0), params)
	end
	if hit then
		return hit.Position, hit.Material == Enum.Material.Water
	end
	return nil, false
end

local function clear(pos: Vector3, radius: number): boolean
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.MaxParts = 1
	if folder then
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { folder }
	end
	local parts = Workspace:GetPartBoundsInRadius(pos + Vector3.new(0, radius + 1.5, 0), radius, params)
	return #parts == 0
end

-- A free place to stand within `scatter` studs of (x, z): on the terrain, dry, fairly level, off the paths, out of
-- the hub, clear of trunks and rocks and 7 studs from everything in `taken`. Widens the search when the forest is
-- too tight, and only then accepts a path. nil = nowhere (under water, outside the world).
function Ground.freeSpot(
	x: number,
	z: number,
	scatter: number,
	radius: number,
	taken: { Vector3 },
	rng: Random
): Vector3?
	for pass = 1, 3 do
		local reach = scatter + (pass - 1) * 14
		for i = 1, 16 do
			local ang = rng:NextNumber(0, math.pi * 2)
			local r = if pass == 1 and i == 1 and #taken == 0 then 0 else reach * math.sqrt(rng:NextNumber())
			local px, pz = x + math.cos(ang) * r, z + math.sin(ang) * r
			local hit = Ground.terrain(px, pz)
			if
				hit
				and hit.Material ~= Enum.Material.Water
				and hit.Normal.Y >= MIN_UP
				and (pass == 3 or hit.Material ~= PATH_MATERIAL)
				and flat(hit.Position).Magnitude >= BORDER
			then
				local near = false
				for _, t in taken do
					if flat(t - hit.Position).Magnitude < 7 then
						near = true
						break
					end
				end
				if not near and clear(hit.Position, radius) then
					return hit.Position
				end
			end
		end
	end
	return nil
end

return Ground
