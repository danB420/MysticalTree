--!strict
-- Animates every creature on this client: wild ones, companions and those in the groves (Motor6D.Transform is local,
-- never replicated). What it does comes from attributes the server sets (Motion = body plan, State, Attack, Move,
-- PhaseSeconds, Hopping, HopOffset); how fast it goes comes from how far the model is really seen to move, so steps
-- always match the ground. The poses are made in shared/Anim: baked clips for skinned models, which carry the attribute
-- Clips (ClipRig, ClipSets), or computed ones for models of stiff parts (CreatureMotion, CreatureAttacks, CreatureRig).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ClipRig = require(Shared.Anim.ClipRig)
local CreatureMotion = require(Shared.Anim.CreatureMotion)
local CreatureRig = require(Shared.Anim.CreatureRig)

local Fx = require(script.Parent.Fx)

local rng = Random.new()
local TAGS = { "Creature", "Companion", "PlotCreature" } -- wild, following a player, living in a grove
local MAX_DIST = 220
local HALF_RATE_DIST = 110 -- further away every other frame is enough
local SLOPE_DIST = 90
local SLOPE_EVERY = 0.12
local MAX_SLOPE = math.rad(25)
local TELEPORT = 12 -- studs in one frame: it was put there, it did not run
local TURN = 9 -- how fast the body follows when the root snaps round

type Entry = {
	model: Model,
	body: BasePart,
	root: BasePart,
	style: string,
	rig: CreatureRig.Rig,
	clip: ClipRig.Rig?, -- a skinned model; `rig` is the same table then
	mind: CreatureMotion.Mind,
	out: { [string]: CFrame },
	pos: Vector3,
	velocity: Vector3,
	yaw: number, -- the way it is seen to face
	waiting: number, -- time not animated yet
	up: Vector3, -- of the ground under it
	wantUp: Vector3,
	nextSlope: number,
	hp: number,
	flinchAt: number,
}

local CreatureAnimator = {}
local entries: { [Model]: Entry } = {}
local fallen: { [any]: ClipRig.Rig } = {} -- FightId -> the last pose of a boss, for the body that replaces it

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function attach(inst: Instance)
	if not inst:IsA("Model") or entries[inst] or not inst.Parent then
		return
	end
	local style = inst:GetAttribute("Motion")
	local body = inst:FindFirstChild("Body")
	local root = inst:FindFirstChild("HumanoidRootPart")
	if type(style) == "string" and body and body:IsA("BasePart") and root and root:IsA("BasePart") then
		local clip = if inst:GetAttribute("Clips") then ClipRig.measure(inst, root, body) else nil
		local rig = if inst:GetAttribute("Clips") then clip :: any else CreatureRig.measure(root, body)
		if not rig then
			return -- still streaming in: the next sweep tries again
		end
		local fight = inst:GetAttribute("FightId")
		if clip and fight then
			if fallen[fight] and inst:GetAttribute("State") == "Dead" then
				ClipRig.follow(clip, fallen[fight])
			end
			fallen[fight] = clip
			inst.Destroying:Once(function()
				if fallen[fight] == clip then
					fallen[fight] = nil
				end
			end)
		end
		entries[inst] = {
			model = inst,
			body = body,
			root = root,
			style = style,
			rig = rig,
			clip = clip,
			mind = CreatureMotion.new(math.random(1, 1e6)),
			out = {},
			pos = root.Position,
			velocity = Vector3.zero,
			yaw = yawOf(root.CFrame),
			waiting = 0,
			up = Vector3.yAxis,
			wantUp = Vector3.yAxis,
			nextSlope = math.random() * SLOPE_EVERY,
			hp = tonumber(inst:GetAttribute("HP")) or 0,
			flinchAt = tonumber(inst:GetAttribute("FlinchAt")) or 0,
		}
	end
end

-- With StreamingEnabled a creature is tagged before its parts arrive, and parts can stream out and in again.
local function complete(e: Entry): boolean
	if not e.model.Parent or not e.body.Parent or not e.root.Parent or not e.rig.root.Parent then
		return false
	end
	for _, leg in e.rig.legs do
		if not leg.motor.Parent then
			return false
		end
	end
	return true
end

local function everyone(): { Instance }
	local out: { Instance } = {}
	for _, tag in TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			table.insert(out, inst)
		end
	end
	return out
end

local function sweep()
	for model, e in entries do
		if not complete(e) then
			entries[model] = nil
		end
	end
	local all = everyone()
	for _, inst in all do
		attach(inst)
		local e = if inst:IsA("Model") then entries[inst] else nil
		-- a part that came late: measure again
		if e and not e.clip then
			local joints = 0
			for _, m in e.body:GetChildren() do
				if m:IsA("Motor6D") and m.Part0 and m.Part1 then
					joints += 1
				end
			end
			if joints ~= #e.rig.joints + #e.rig.legs then
				local rig = CreatureRig.measure(e.root, e.body)
				if rig then
					e.rig = rig
				end
			end
		end
	end
	local exclude = all
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	ray.FilterDescendantsInstances = exclude
end

local function hurt(e: Entry)
	local hp = tonumber(e.model:GetAttribute("HP")) or 0
	local flinchAt = tonumber(e.model:GetAttribute("FlinchAt")) or 0
	if hp < e.hp or flinchAt > e.flinchAt then
		local most = math.max(1, tonumber(e.model:GetAttribute("MaxHP")) or e.hp)
		local size = 0.8 + math.clamp((e.hp - hp) / most * 3, 0, 0.8)
		if e.clip then
			ClipRig.hit(e.clip, size)
		else
			CreatureMotion.hit(e.mind, size)
		end
	end
	e.hp, e.flinchAt = hp, flinchAt
end

-- Tilts it with the ground, round the point where it stands.
local function slope(e: Entry, near: boolean, now: number, dt: number): CFrame
	if near and now >= e.nextSlope then
		e.nextSlope = now + SLOPE_EVERY
		local hit = Workspace:Raycast(e.root.Position, Vector3.new(0, -e.rig.height - 3, 0), ray)
		e.wantUp = if hit and hit.Normal.Y > 0.5 then hit.Normal else Vector3.yAxis
	elseif not near then
		e.wantUp = Vector3.yAxis
	end
	e.up = e.up:Lerp(e.wantUp, 1 - math.exp(-7 * dt)).Unit
	local up = CFrame.Angles(0, -e.yaw, 0) * e.up -- as the creature sees it
	local angle = math.min(math.acos(math.clamp(up.Y, -1, 1)), MAX_SLOPE)
	if angle < 0.01 then
		return CFrame.identity
	end
	local axis = Vector3.new(0, 1, 0):Cross(up)
	local h = e.rig.height
	return CFrame.new(0, -h, 0) * CFrame.fromAxisAngle(axis.Unit, angle) * CFrame.new(0, h, 0)
end

-- A foot of something enormous comes down.
local function stomp(e: Entry)
	local floor = e.root.Position - Vector3.new(0, e.rig.height, 0)
	local fast = math.clamp(e.velocity.Magnitude / 40, 0, 1)
	Fx.clip("hit_heavy", floor, 0.3 + 0.25 * fast, 0.42 + rng:NextNumber(-0.03, 0.03))
	Fx.shake(0.22 + 0.35 * fast, 0.22)
end

local function animate(e: Entry, near: boolean, now: number, dt: number)
	local model = e.model
	local state = (model:GetAttribute("State") :: string?) or "Idle"
	local cf = e.root.CFrame
	local moved = cf.Position - e.pos
	e.pos = cf.Position
	if moved.Magnitude < TELEPORT then
		e.velocity = e.velocity:Lerp(moved / dt, 1 - math.exp(-12 * dt))
	else
		e.velocity, e.yaw = Vector3.zero, yawOf(cf)
	end
	hurt(e)

	local dead = state == "Dead"
	local off = wrap(yawOf(cf) - e.yaw)
	local turned = if dead then 0 else off * (1 - math.exp(-TURN * dt))
	e.yaw += turned
	off -= turned

	local v = CFrame.Angles(0, -e.yaw, 0) * e.velocity
	local hopping = model:GetAttribute("Hopping") == true and not dead
	local input = {
		right = v.X,
		forward = -v.Z,
		up = v.Y,
		yawRate = turned / dt,
		state = state,
		attack = model:GetAttribute("Attack") :: string?,
		move = model:GetAttribute("Move") :: string?,
		seconds = tonumber(model:GetAttribute("PhaseSeconds")),
		serverTime = if hopping
			then Workspace:GetServerTimeNow() + (tonumber(model:GetAttribute("HopOffset")) or 0)
			else 0,
		hopping = hopping,
	}
	local frame = CFrame.Angles(0, -off, 0)
	if e.style ~= "owl" and not hopping then
		frame *= slope(e, near and state ~= "Strike", now, dt)
	end
	if e.clip then
		ClipRig.update(e.clip, input, dt)
		ClipRig.apply(e.clip, frame)
		if e.clip.stomp and near then
			stomp(e)
		end
	else
		local pose = CreatureMotion.update(e.mind, e.style, e.rig :: any, input, dt)
		CreatureRig.apply(e.rig, CreatureRig.solve(e.rig, pose, frame, e.out))
	end
end

function CreatureAnimator.start()
	for _, tag in TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
			task.defer(attach, inst) -- children may still be streaming in
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
			if inst:IsA("Model") then
				entries[inst] = nil
			end
		end)
	end
	task.spawn(function()
		while true do
			sweep()
			task.wait(1)
		end
	end)
	local odd = false
	RunService.PreSimulation:Connect(function(dt: number)
		odd = not odd
		local cam = Workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else Vector3.zero
		local now = os.clock()
		for model, e in entries do
			if not model.Parent then
				entries[model] = nil
				continue
			end
			local distance = (e.root.Position - eye).Magnitude
			if distance > MAX_DIST then
				e.pos, e.waiting = e.root.Position, 0
			elseif ((model:GetAttribute("FreezeUntil") :: number?) or 0) > now then
				e.pos = e.root.Position -- hit-stop (Fx.hitStop): holds its pose for a beat
				hurt(e)
			else
				e.waiting += dt
				if distance < HALF_RATE_DIST or odd then
					animate(e, distance < SLOPE_DIST, now, math.clamp(e.waiting, 1 / 1000, 1 / 10))
					e.waiting = 0
				end
			end
		end
	end)
end

return CreatureAnimator
