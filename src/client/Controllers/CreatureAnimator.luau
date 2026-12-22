--!strict
-- Drives procedural creature animation on this client (Motor6D.Transform is local, never replicated).
-- Server creatures carry attribute Motion (style in shared/Anim/CreatureMotion) and State; speed comes from
-- the replicated root velocity. Far creatures are skipped.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureMotion = require(game:GetService("ReplicatedStorage").Shared.Anim.CreatureMotion)

local TAG = "Creature"
local MAX_DIST = 220

type Entry = { model: Model, body: BasePart, root: BasePart, style: string, t0: number }

local CreatureAnimator = {}
local entries: { [Model]: Entry } = {}

local function attach(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local style = inst:GetAttribute("Motion")
	local body = inst:FindFirstChild("Body")
	local root = inst:FindFirstChild("HumanoidRootPart")
	if type(style) == "string" and body and body:IsA("BasePart") and root and root:IsA("BasePart") then
		entries[inst] = { model = inst, body = body, root = root, style = style, t0 = math.random() * 10 }
	end
end

-- With StreamingEnabled a creature is tagged before its parts arrive (and parts can stream out again),
-- so models that are not (or no longer) fully present are retried here.
local function sweep()
	for model, e in entries do
		if not model.Parent or not e.body.Parent or not e.root.Parent then
			entries[model] = nil
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsA("Model") and not entries[inst] then
			attach(inst)
		end
	end
end

local function detach(inst: Instance)
	if inst:IsA("Model") then
		entries[inst] = nil
	end
end

-- Server states -> owl flight poses. The owl never walks: it is perched or in the air.
local OWL_POSE: { [string]: string } = {
	Idle = "Perch",
	Wander = "Fly",
	Chase = "Fly",
	Flee = "Fly",
	Return = "Fly",
	Windup = "Land", -- hovering, braking flaps over the marked spot
	Strike = "Glide", -- the dive
	Recover = "Land",
	Dead = "Glide",
}

local function withRoot(p: CreatureMotion.Pose): CreatureMotion.Pose
	-- owl/frog styles return a body offset; on a rig it drives the HumanoidRootPart -> Body "Root" joint
	p.joints.Root = p.body
	return p
end

local function pose(e: Entry, t: number): CreatureMotion.Pose?
	local state = (e.model:GetAttribute("State") :: string?) or "Idle"
	local v = e.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if e.style == "deer" then
		return CreatureMotion.deer(state, t, speed)
	elseif e.style == "rabbit" then
		return CreatureMotion.rabbit(state, t, speed)
	elseif e.style == "foxcat" then
		return CreatureMotion.foxcat(state, t, speed)
	elseif e.style == "squirrel" then
		return CreatureMotion.squirrel(state, t, speed)
	elseif e.style == "stagling" then
		return CreatureMotion.stagling(state, t, speed)
	elseif e.style == "owl" then
		local s = OWL_POSE[state] or "Fly"
		if s == "Fly" and speed < 3 and state == "Wander" then
			s = "Land"
		end
		return withRoot(CreatureMotion.owl(s, t))
	elseif e.style == "frog" then
		-- hops are keyed to the server clock so the pose matches the server's hop-gated movement
		local hopping = e.model:GetAttribute("Hopping") == true and state ~= "Dead"
		local offset = (e.model:GetAttribute("HopOffset") :: number?) or 0
		local ht = Workspace:GetServerTimeNow() + offset
		return withRoot(CreatureMotion.frog(if hopping then "Hop" else "Idle", if hopping then ht else t))
	end
	return nil
end

function CreatureAnimator.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		task.defer(attach, inst) -- children may still be streaming in
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		task.defer(attach, inst)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(detach)
	task.spawn(function()
		while true do
			task.wait(1)
			sweep()
		end
	end)
	RunService.PreSimulation:Connect(function()
		local cam = Workspace.CurrentCamera
		local eye = cam and cam.CFrame.Position or Vector3.zero
		local now = os.clock()
		for model, e in entries do
			if not model.Parent then
				entries[model] = nil
			elseif ((model:GetAttribute("FreezeUntil") :: number?) or 0) > now then
				continue -- hit-stop (Fx.hitStop): hold the current pose for a beat
			elseif (e.root.Position - eye).Magnitude < MAX_DIST then
				local p = pose(e, now + e.t0)
				if p then
					CreatureMotion.apply(e.body, p)
				end
			end
		end
	end)
end

return CreatureAnimator
