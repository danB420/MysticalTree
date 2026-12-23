--!strict
-- Pure damage math, shared so the client can preview. The server result is authoritative.

local Damage = {}

function Damage.mitigate(raw: number, defense: number, k: number): number
	return math.max(1, math.floor(raw * k / (k + math.max(0, defense)) + 0.5))
end

-- True when target lies within a horizontal arc (full width arcDegrees) around aimDir.
function Damage.inArc(origin: Vector3, aimDir: Vector3, target: Vector3, arcDegrees: number): boolean
	local to = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	if to.Magnitude < 1 then
		return true
	end
	local aim = Vector3.new(aimDir.X, 0, aimDir.Z)
	if aim.Magnitude < 1e-3 then
		return false
	end
	local cos = to.Unit:Dot(aim.Unit)
	return cos >= math.cos(math.rad(arcDegrees / 2))
end

-- Raw damage after a possible critical hit. roll is a random number in 0..1.
function Damage.crit(raw: number, chance: number, multiplier: number, roll: number): (number, boolean)
	if roll < chance then
		return raw * multiplier, true
	end
	return raw, false
end

-- Strength of repeated hits: hit 1 = 1, then each further one grows (or fades, when growth is negative).
function Damage.ramp(hit: number, growth: number?): number
	return math.max(0, 1 + (growth or 0)) ^ (math.max(1, hit) - 1)
end

-- Bow draw 0..1 after the shortest hold that fires.
function Damage.drawAmount(hold: number, minDraw: number, full: number): number
	if full <= minDraw then
		return 1
	end
	return math.clamp((hold - minDraw) / (full - minDraw), 0, 1)
end

-- What a draw amount does to a shot: damage share and reach share.
function Damage.drawDamage(t: number): number
	return 0.3 + 0.7 * t
end
function Damage.drawReach(t: number): number
	return 0.55 + 0.45 * t
end
-- Projectile speed for a reach share (weak shots also fly slower).
function Damage.projectileSpeed(speed: number, reach: number): number
	return speed * (0.6 + 0.4 * reach)
end

return table.freeze(Damage)
