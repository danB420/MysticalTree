--!strict
-- How a companion's body moves (server). No Humanoid: a companion never collides with anything, so a velocity
-- constraint plus one ground ray is enough and far cheaper. The brain (10 Hz) picks a velocity; physics replicates
-- it smoothly and gives clients the root velocity the creature animator reads.
--   Walk: ground speed, follows the terrain. Hop: the same, gated to the hop cycle (as Creatures/Mover does).
--   Fly: free in the air, lands when told to.
-- Walls: a feeler ray ahead, side steps when it is blocked, and PathfindingService only when that keeps failing.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Companion)
local CreatureMotion = require(Shared.Anim.CreatureMotion)

export type Kind = "Walk" | "Hop" | "Fly"
export type Body = {
	model: Model,
	root: BasePart,
	kind: Kind,
	hip: number, -- root height above the feet
	push: LinearVelocity,
	orient: AlignOrientation,
	move: Vector3, -- horizontal velocity wanted
	lift: number, -- vertical velocity wanted
	hopOffset: number,
	hopping: boolean,
	side: number, -- which way it last stepped around an obstacle
	blockedFor: number,
	path: { Vector3 }?,
	pathIndex: number,
	pathGoal: Vector3,
	pathing: boolean,
	nextPath: number,
	restUntil: number, -- standing still: no ground ray until then
	dead: boolean,
}

local HOP_AIR_START, HOP_AIR_END = 0.22, 0.78 -- matches CreatureMotion.frog
local HOP_AIR_SHARE = HOP_AIR_END - HOP_AIR_START
local SIDE_STEPS = { 0.6, 1.2, 1.9 } -- radians off the straight line
local STEP_UP = 4.5 -- climbs ledges up to this high
local DROP_LIMIT = 9 -- won't walk over an edge deeper than this unless its goal is down there
local GROUND_REACH = 90
local WALKABLE = 0.55 -- normal.Y of a slope it can walk up

local Body = {}
local hoppers: { [Body]: boolean } = {}
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true
local ignore: { Instance } = {}
local pathsRunning = 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- What the rays skip (characters and wild creatures). Called a few times a second, not per ray.
function Body.refreshIgnore()
	table.clear(ignore)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local world = Workspace:FindFirstChild("World")
	local wild = world and world:FindFirstChild("Creatures")
	if wild then
		table.insert(ignore, wild)
	end
	rays.FilterDescendantsInstances = ignore
end

-- Ground under a point (looks from a little above it), and whether that is water.
function Body.ground(at: Vector3, above: number): (Vector3?, boolean)
	local hit =
		Workspace:Raycast(at + Vector3.new(0, above, 0), Vector3.new(0, -GROUND_REACH - above, 0), rays)
	if not hit then
		return nil, false
	end
	return hit.Position, hit.Material == Enum.Material.Water
end

-- True when nothing solid stands between two points.
function Body.clearLine(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, rays) == nil
end

local function apply(b: Body)
	local v = b.move
	if b.kind == "Hop" and b.hopping then
		local period = CreatureMotion.FROG_HOP_PERIOD
		local p = ((Workspace:GetServerTimeNow() + b.hopOffset) % period) / period
		v = if p >= HOP_AIR_START and p < HOP_AIR_END then v / HOP_AIR_SHARE else Vector3.zero
	end
	b.push.VectorVelocity = Vector3.new(v.X, b.lift, v.Z)
end

local function setMove(b: Body, v: Vector3)
	b.move = v
	if b.kind == "Hop" then
		local hopping = v.Magnitude > 0.5
		if hopping ~= b.hopping then
			b.hopping = hopping
			b.model:SetAttribute("Hopping", hopping)
		end
	end
end

-- Takes over a cloned, scaled creature model: removes its Humanoid, makes it untouchable and drivable.
function Body.new(model: Model, root: BasePart, kind: Kind, hip: number): Body
	for _, d in model:GetDescendants() do
		if
			d:IsA("Humanoid")
			or d:IsA("BaseScript")
			or d:IsA("AlignPosition")
			or d:IsA("AlignOrientation")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			-- never in anyone's way: no collisions, and invisible to aim, camera and world rays
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = d ~= root
		end
	end
	local at = Instance.new("Attachment")
	at.Name = "DriveAttachment"
	at.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = at
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	push.MaxForce = 1e7
	push.VectorVelocity = Vector3.zero
	push.Parent = root
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = at
	orient.MaxTorque = 1e7
	orient.Responsiveness = 16
	orient.CFrame = root.CFrame.Rotation
	orient.Parent = root
	local b: Body = {
		model = model,
		root = root,
		kind = kind,
		hip = hip,
		push = push,
		orient = orient,
		move = Vector3.zero,
		lift = 0,
		hopOffset = math.random() * CreatureMotion.FROG_HOP_PERIOD,
		hopping = false,
		side = 1,
		blockedFor = 0,
		path = nil,
		pathIndex = 1,
		pathGoal = Vector3.zero,
		pathing = false,
		nextPath = 0,
		restUntil = 0,
		dead = false,
	}
	if kind == "Hop" then
		model:SetAttribute("HopOffset", b.hopOffset)
		model:SetAttribute("Hopping", false)
		hoppers[b] = true
	end
	return b
end

function Body.feet(b: Body): Vector3
	return b.root.Position - Vector3.new(0, b.hip, 0)
end

function Body.face(b: Body, point: Vector3)
	local d = flat(point - b.root.Position)
	if d.Magnitude > 0.2 then
		b.orient.CFrame = CFrame.lookAt(Vector3.zero, d)
	end
end

-- Vertical speed that brings the feet onto the ground (plus `height`) at `at`.
local function follow(b: Body, at: Vector3, height: number)
	local pos = b.root.Position
	local g, wet = Body.ground(at - Vector3.new(0, b.hip, 0), STEP_UP)
	if not g then
		b.lift = 0 -- nothing below (still loading, or over the edge of the world): keep the height
		return
	end
	local y = g.Y + b.hip + height
	if wet and height == 0 then
		y -= b.hip * 0.55 -- paddles low in the water
	end
	b.lift = math.clamp((y - pos.Y) * 7, -60, 45)
end

-- Stand still. `height` > 0 hovers that far above the ground.
function Body.hold(b: Body, now: number, height: number?)
	setMove(b, Vector3.zero)
	b.blockedFor = 0
	b.path = nil
	local h = height or 0
	if h > 0 then
		b.restUntil = 0
		follow(b, b.root.Position, h)
	elseif now >= b.restUntil then
		follow(b, b.root.Position, 0)
		if math.abs(b.lift) < 0.3 then
			b.lift = 0
			b.restUntil = now + 1 -- settled: look again in a second
		end
	end
	if b.kind == "Fly" then
		b.lift = math.max(b.lift, -10) -- glides down, doesn't drop
	end
	apply(b)
end

-- Stand still at this exact height (a flyer in the middle of an attack).
function Body.hover(b: Body)
	setMove(b, Vector3.zero)
	b.lift = 0
	b.restUntil = 0
	apply(b)
end

-- How far a body can go in a straight line (at chest height) before something solid stops it.
function Body.freeDistance(b: Body, dir: Vector3, distance: number): number
	local hit = Workspace:Raycast(b.root.Position + Vector3.new(0, 1, 0), dir * distance, rays)
	return if hit and hit.Normal.Y < WALKABLE then math.max(0, hit.Distance - b.hip) else distance
end

-- Can it take the next steps in this direction? (no wall, no deep drop)
local function open(b: Body, feet: Vector3, dir: Vector3, reach: number, goalY: number): boolean
	local hit = Workspace:Raycast(feet + Vector3.new(0, math.max(1.8, b.hip * 0.9), 0), dir * reach, rays)
	if hit and hit.Normal.Y < WALKABLE then
		return false
	end
	if b.kind ~= "Fly" and goalY > feet.Y - 6 then
		local g = Body.ground(feet + dir * 3.5, STEP_UP)
		if g and g.Y < feet.Y - DROP_LIMIT then
			return false
		end
	end
	return true
end

local function requestPath(b: Body, goal: Vector3, now: number)
	if b.pathing or now < b.nextPath or pathsRunning >= Config.PathsAtOnce then
		return
	end
	b.pathing = true
	b.nextPath = now + 3
	pathsRunning += 1
	local from = Body.feet(b) + Vector3.new(0, 1, 0)
	task.spawn(function()
		local path =
			PathfindingService:CreatePath({ AgentRadius = 2.5, AgentHeight = 5, AgentCanJump = true })
		local ok = pcall(function()
			path:ComputeAsync(from, goal)
		end)
		pathsRunning -= 1
		b.pathing = false
		if ok and not b.dead and path.Status == Enum.PathStatus.Success then
			local points = {}
			for _, w in path:GetWaypoints() do
				table.insert(points, w.Position)
			end
			if #points > 1 then
				b.path, b.pathIndex, b.pathGoal = points, 2, goal
			end
		end
	end)
end

-- Walks (hops, flies) towards goal, a point on the ground. Returns true once within `arrive` of it.
function Body.stepTo(
	b: Body,
	goal: Vector3,
	speed: number,
	arrive: number,
	now: number,
	dt: number,
	height: number?
): boolean
	local pos = b.root.Position
	local h = height or 0
	local to = flat(goal - pos)
	local dist = to.Magnitude
	if dist <= arrive then
		Body.hold(b, now, height)
		return true
	end
	b.restUntil = 0
	local dir = to.Unit
	local path = b.path
	if path then
		local wp = path[b.pathIndex]
		if wp and flat(wp - pos).Magnitude < 3 then
			b.pathIndex += 1
			wp = path[b.pathIndex]
		end
		if not wp or (b.pathGoal - goal).Magnitude > 14 then
			b.path = nil
			b.blockedFor = 0
		else
			local toWp = flat(wp - pos)
			if toWp.Magnitude > 0.1 then
				dir = toWp.Unit
				dist = math.max(dist, 4) -- don't brake at waypoints
			end
		end
	end
	if not b.path then
		local feet = pos - Vector3.new(0, b.hip, 0)
		local reach = math.min(3 + speed * 0.18, dist + 1)
		if not open(b, feet, dir, reach, goal.Y) then
			b.blockedFor += dt
			local found = false
			for _, step in SIDE_STEPS do
				for _, side in { b.side, -b.side } do
					local try = CFrame.Angles(0, step * side, 0) * dir
					if open(b, feet, try, reach, goal.Y) then
						dir, b.side, found = try, side, true
						break
					end
				end
				if found then
					break
				end
			end
			if not found then
				speed = 0
			end
			if b.blockedFor > Config.StuckSeconds and b.kind ~= "Fly" then
				requestPath(b, goal, now)
			end
		else
			b.blockedFor = math.max(0, b.blockedFor - dt * 0.6)
		end
	else
		b.blockedFor += dt * 0.25 -- a path that leads nowhere is given up on as well
	end
	-- eases in over the last few studs and turns gently instead of snapping
	local v = dir * math.min(speed, math.max(4, dist * 4))
	setMove(b, b.move:Lerp(v, 0.6))
	if speed > 0 then
		Body.face(b, pos + dir)
	end
	follow(b, pos + b.move * dt, h)
	apply(b)
	return false
end

-- Straight, unblockable movement (charges and dives). velocity.Y ~= 0 leaves the ground.
function Body.dash(b: Body, velocity: Vector3, dt: number, grounded: boolean)
	b.restUntil = 0
	b.path = nil
	b.move = flat(velocity)
	if grounded then
		follow(b, b.root.Position + b.move * dt, 0)
	else
		b.lift = velocity.Y
	end
	b.push.VectorVelocity = Vector3.new(b.move.X, b.lift, b.move.Z)
end

-- Appears somewhere else at once, feet on the ground there.
function Body.warp(b: Body, at: Vector3, look: Vector3)
	local g = Body.ground(at, 3)
	local feet = g or at
	local d = flat(look)
	local face = if d.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, d) else b.orient.CFrame
	setMove(b, Vector3.zero)
	b.lift = 0
	b.path = nil
	b.blockedFor = 0
	b.restUntil = 0
	b.push.VectorVelocity = Vector3.zero
	b.orient.CFrame = face
	b.root.CFrame = CFrame.new(feet + Vector3.new(0, b.hip + 0.1, 0)) * face.Rotation
	b.root.AssemblyLinearVelocity = Vector3.zero
end

function Body.release(b: Body)
	b.dead = true
	hoppers[b] = nil
	setMove(b, Vector3.zero)
	b.lift = 0
	b.push.VectorVelocity = Vector3.zero
end

function Body.start()
	-- hops must line up with the client's hop cycle, so they are gated every frame (no allocations)
	RunService.Heartbeat:Connect(function()
		for b in hoppers do
			if b.hopping then
				apply(b)
			end
		end
	end)
end

return Body
