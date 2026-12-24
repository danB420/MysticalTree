--!strict
-- Where a dash may go. The burst holds its horizontal speed whatever is in the way, so against steep bark or rock the
-- physics could only turn it upwards and shot the player up the trunk. A dash slides along steep surfaces instead,
-- and never leaves the ground faster than a jump does. Pure; Controllers/Movement measures and applies it.

local DashPath = {}

DashPath.Steep = math.cos(math.rad(50)) -- surfaces whose normal is flatter than this count as walls
DashPath.Reach = 3 -- studs to look ahead
local GAP = 0.3 -- studs left between body and wall
local RISE_RATIO = math.tan(math.rad(50)) -- the steepest slope a dash may run up
local JUMP = 50 -- studs/s upwards of a jump
local AGAINST_WALL = 12

export type Wall = { normal: Vector3, distance: number }

function DashPath.isWall(normal: Vector3): boolean
	return normal.Y < DashPath.Steep
end

-- Horizontal velocity for the next step of `dt` seconds. `dir` is a horizontal unit vector.
function DashPath.velocity(dir: Vector3, speed: number, wall: Wall?, dt: number): Vector3
	local v = dir * speed
	if not wall or not DashPath.isWall(wall.normal) then
		return v
	end
	local flat = Vector3.new(wall.normal.X, 0, wall.normal.Z)
	if flat.Magnitude < 0.05 then
		return v -- a ceiling
	end
	local out = flat.Unit
	local into = -v:Dot(out)
	if into <= 0 then
		return v
	end
	local room = math.max(0, wall.distance - GAP) * (into / speed) -- measured straight at the wall
	return v + out * (into - math.min(into, room / dt))
end

-- The fastest it may rise. `start` is how fast it rose before the dash (a jump goes on).
function DashPath.maxRise(speed: number, atWall: boolean, over: boolean, start: number): number
	local limit = if atWall then AGAINST_WALL elseif over then JUMP else speed * RISE_RATIO
	return math.max(limit, math.min(start, JUMP))
end

return table.freeze(DashPath)
