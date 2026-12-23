--!strict
-- Getting there: creatures steer straight at their goal; only when one is blocked (a trunk, a rock) it asks
-- PathfindingService for a way round, follows it, and goes back to steering as soon as the way is clear.
-- Paths are computed off the brain's thread, a few per second for the whole server.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Ground = require(script.Parent.Ground)
local Mover = require(script.Parent.Mover)

export type Pather = {
	way: { PathWaypoint }?,
	step: number,
	goal: Vector3, -- the goal the current path was computed for
	path: Path?,
	busy: boolean,
	retryAt: number,
	probePos: Vector3,
	probeAt: number,
	lastSteer: number,
	nextLook: number,
	detour: Vector3?, -- fallback when no path exists: a step to the side
	detourUntil: number,
	side: number,
	token: number,
}

local COMPUTES_PER_SECOND = 4
local BLOCK_WINDOW = 0.7 -- seconds of little progress before a creature counts as blocked
local HOP_WINDOW = 1.3 -- hoppers stand still for part of every hop
local PROGRESS = 0.25 -- less than this share of its speed = blocked
local REPATH_STUDS = 12 -- a cached path stays good until the goal moved this far
local LOOK_GAP = 0.5 -- seconds between checks for a clear straight way
local RETRY_SECONDS = 2.5 -- after a failed computation
local ARRIVE = 5 -- this close to the goal nothing counts as blocked

local Pathing = {}
local tokens, tokensAt = COMPUTES_PER_SECOND, 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Pathing.new(pos: Vector3): Pather
	return {
		way = nil,
		step = 1,
		goal = pos,
		path = nil,
		busy = false,
		retryAt = 0,
		probePos = pos,
		probeAt = 0,
		lastSteer = 0,
		nextLook = 0,
		detour = nil,
		detourUntil = 0,
		side = 1,
		token = 0,
	}
end

function Pathing.reset(p: Pather)
	p.way = nil
	p.detour = nil
	p.token += 1 -- a computation still running is for an old goal
end

local function takeToken(now: number): boolean
	tokens = math.min(COMPUTES_PER_SECOND, tokens + (now - tokensAt) * COMPUTES_PER_SECOND)
	tokensAt = now
	if tokens < 1 then
		return false
	end
	tokens -= 1
	return true
end

-- True when nothing solid stands between the body and the goal (characters and creatures don't count).
local function clearWay(b: Mover.Body, goal: Vector3): boolean
	local from = b.root.Position
	local dir = flat(goal - from)
	if dir.Magnitude < 1 then
		return true
	end
	local ignore: { Instance } = { b.model.Parent or b.model }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local reach = math.min(dir.Magnitude, 60)
	local rise = math.clamp((goal.Y - from.Y) * reach / dir.Magnitude, -20, 20)
	local hit = Workspace:Spherecast(from, 1.4, dir.Unit * reach + Vector3.new(0, rise, 0), params)
	return hit == nil
end

local function compute(p: Pather, b: Mover.Body, goal: Vector3, now: number)
	if p.busy or now < p.retryAt or not takeToken(now) then
		return
	end
	p.busy = true
	p.goal = goal
	local token = p.token
	local path = p.path
	if not path then
		local size = b.root.Size
		path = PathfindingService:CreatePath({
			AgentRadius = math.clamp(math.ceil(math.max(size.X, size.Z) / 2), 2, 5),
			AgentHeight = 5,
			AgentCanJump = true,
			WaypointSpacing = 6,
			Costs = { Water = 8 },
		})
		p.path = path
	end
	task.spawn(function()
		local ok = pcall(function()
			(path :: Path):ComputeAsync(b.root.Position, goal)
		end)
		p.busy = false
		if token ~= p.token then
			return
		end
		if ok and (path :: Path).Status == Enum.PathStatus.Success then
			local way: { PathWaypoint } = {}
			for i, w in (path :: Path):GetWaypoints() do
				if Ground.inHub(w.Position) then
					break -- never through the safe zone
				end
				if i > 1 then
					table.insert(way, w)
				end
			end
			if #way > 0 then
				p.way, p.step = way, 1
				p.detour = nil
				p.nextLook = os.clock() + 1
				return
			end
		end
		-- no way found: step to one side, then try again straight ahead
		p.retryAt = os.clock() + RETRY_SECONDS
		local dir = flat(goal - b.root.Position)
		if dir.Magnitude > 0.1 then
			p.side = -p.side
			local side = Vector3.new(-dir.Unit.Z, 0, dir.Unit.X) * p.side
			p.detour = b.root.Position + side * 9 - dir.Unit * 2
			p.detourUntil = os.clock() + 1.1
		end
	end)
end

-- Moves the body towards goal. Call it every brain tick for as long as the creature wants to go there.
function Pathing.steer(p: Pather, b: Mover.Body, goal: Vector3, speed: number, now: number)
	goal = Ground.outsideHub(goal)
	if b.kind == "Fly" then
		Mover.moveTo(b, goal, speed)
		return
	end
	local pos = b.root.Position
	if now - p.lastSteer > 0.5 then -- it stood still on purpose until now
		p.probePos, p.probeAt = pos, now
	end
	p.lastSteer = now

	local window = if b.kind == "Hop" then HOP_WINDOW else BLOCK_WINDOW
	if now - p.probeAt >= window then
		local moved = flat(pos - p.probePos).Magnitude
		local expected = speed * b.speedMult * (now - p.probeAt)
		p.probePos, p.probeAt = pos, now
		if moved < expected * PROGRESS and flat(goal - pos).Magnitude > ARRIVE then
			if p.way and b.hum then
				b.hum.Jump = true -- caught on something small along the way
				p.way = nil
			end
			compute(p, b, goal, now)
		end
	end

	local way = p.way
	if way then
		if (goal - p.goal).Magnitude > REPATH_STUDS then
			compute(p, b, goal, now) -- keeps following the old way until the new one is there
		end
		while way[p.step] and flat(way[p.step].Position - pos).Magnitude < 2.8 do
			p.step += 1
		end
		local w = way[p.step]
		if w and now >= p.nextLook then
			p.nextLook = now + LOOK_GAP
			if clearWay(b, goal) then
				w = nil :: any
			end
		end
		if w then
			if w.Action == Enum.PathWaypointAction.Jump and b.hum then
				b.hum.Jump = true
			end
			Mover.moveTo(b, w.Position, speed)
			return
		end
		p.way = nil
	end
	local detour = p.detour
	if detour then
		if now < p.detourUntil then
			Mover.moveTo(b, Ground.outsideHub(detour), speed)
			return
		end
		p.detour = nil
	end
	Mover.moveTo(b, goal, speed)
end

return Pathing
