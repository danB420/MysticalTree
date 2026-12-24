--!strict
-- Creature locomotion: Walk (Humanoid), Hop (Humanoid gated to the hop cycle) and Fly (AlignPosition).
-- Hoppers only move during the airborne part of each hop. The cycle is keyed to the shared server clock
-- (workspace:GetServerTimeNow() + HopOffset attribute) so the client hop animation lines up with the motion.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureMotion = require(game:GetService("ReplicatedStorage").Shared.Anim.CreatureMotion)

export type Locomotion = "Walk" | "Hop" | "Fly"

export type Body = {
	model: Model,
	root: BasePart,
	hum: Humanoid?,
	kind: Locomotion,
	dest: Vector3?,
	speed: number,
	hopOffset: number,
	hopping: boolean,
	align: AlignPosition?,
	orient: AlignOrientation?,
	lastMoveTo: number,
	speedMult: number, -- slows from player abilities, enrage
	free: boolean, -- mid-leap: the hop cycle leaves its speed alone
	asleep: boolean, -- far from everyone: anchored, nothing to do
}

local HOP_AIR_START, HOP_AIR_END = 0.22, 0.78 -- matches CreatureMotion.frog
local HOP_AIR_SHARE = HOP_AIR_END - HOP_AIR_START
local REISSUE_SECONDS = 2 -- Humanoid:MoveTo times out after 8 s

local Mover = {}
local bodies: { [Body]: true } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Mover.new(model: Model, root: BasePart, kind: Locomotion): Body
	local hum = model:FindFirstChildOfClass("Humanoid")
	local b: Body = {
		model = model,
		root = root,
		hum = hum,
		kind = kind,
		dest = nil,
		speed = 0,
		hopOffset = math.random() * CreatureMotion.FROG_HOP_PERIOD,
		hopping = false,
		align = nil,
		orient = nil,
		lastMoveTo = 0,
		speedMult = 1,
		free = false,
		asleep = false,
	}
	if kind == "Fly" then
		local att = Instance.new("Attachment")
		att.Name = "FlyAttachment"
		att.Parent = root
		local align = Instance.new("AlignPosition")
		align.Mode = Enum.PositionAlignmentMode.OneAttachment
		align.Attachment0 = att
		align.MaxForce = 1e6
		align.Responsiveness = 25
		align.MaxVelocity = 20
		align.Position = root.Position
		align.Parent = root
		local orient = Instance.new("AlignOrientation")
		orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
		orient.Attachment0 = att
		orient.MaxTorque = 1e6
		orient.Responsiveness = 18
		orient.CFrame = root.CFrame.Rotation
		orient.Parent = root
		b.align, b.orient = align, orient
	elseif kind == "Hop" then
		model:SetAttribute("HopOffset", b.hopOffset)
		model:SetAttribute("Hopping", false)
	end
	bodies[b] = true
	return b
end

function Mover.face(b: Body, point: Vector3)
	local pos = b.root.Position
	local d = flat(point - pos)
	if d.Magnitude < 0.2 then
		return
	end
	local look = CFrame.lookAt(pos, pos + d)
	if b.orient then
		b.orient.CFrame = look.Rotation
	else
		b.root.CFrame = look
	end
end

function Mover.moveTo(b: Body, pos: Vector3, speed: number)
	speed *= b.speedMult
	b.dest = pos
	b.speed = speed
	b.lastMoveTo = os.clock()
	local hum = b.hum
	if b.align then
		b.align.Position = pos
		b.align.MaxVelocity = speed
		Mover.face(b, pos)
	elseif hum then
		if b.kind == "Walk" then
			hum.WalkSpeed = speed
		end
		hum:MoveTo(pos)
	end
end

function Mover.stop(b: Body)
	b.dest = nil
	if b.align then
		b.align.Position = b.root.Position
	elseif b.hum then
		b.hum:MoveTo(b.root.Position)
	end
end

-- Sleep: an anchored body costs no physics and no hop cycle.
function Mover.setAsleep(b: Body, asleep: boolean)
	if b.asleep == asleep then
		return
	end
	b.asleep = asleep
	if asleep then
		Mover.stop(b)
		if b.hopping then
			b.hopping = false
			b.model:SetAttribute("Hopping", false)
		end
		b.root.Anchored = true
	else
		b.root.Anchored = false
		pcall(function()
			b.root:SetNetworkOwner(nil)
		end)
	end
end

-- True once the body is within tol of its destination (or has none).
function Mover.arrived(b: Body, tol: number): boolean
	local dest = b.dest
	if not dest then
		return true
	end
	local delta = if b.kind == "Fly" then dest - b.root.Position else flat(dest - b.root.Position)
	return delta.Magnitude <= tol
end

function Mover.release(b: Body)
	bodies[b] = nil
	if b.align then
		b.align:Destroy()
	end
	if b.orient then
		b.orient:Destroy()
	end
	b.align, b.orient = nil, nil
	if b.hum then
		b.hum:MoveTo(b.root.Position)
	end
end

local function step()
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	for b in bodies do
		if b.asleep then
			continue
		end
		local hum = b.hum
		local dest = b.dest
		if dest and Mover.arrived(b, if b.kind == "Fly" then 1 else 1.5) then
			b.dest = nil
			dest = nil
		end
		if b.kind == "Hop" and hum and not b.free then
			local moving = dest ~= nil
			if moving ~= b.hopping then
				b.hopping = moving
				b.model:SetAttribute("Hopping", moving)
			end
			local p = ((serverNow + b.hopOffset) % CreatureMotion.FROG_HOP_PERIOD)
				/ CreatureMotion.FROG_HOP_PERIOD
			local air = p >= HOP_AIR_START and p < HOP_AIR_END
			hum.WalkSpeed = if moving and air then b.speed / HOP_AIR_SHARE else 0
		end
		if dest and hum and now - b.lastMoveTo > REISSUE_SECONDS then
			b.lastMoveTo = now
			hum:MoveTo(dest)
		end
	end
end

function Mover.start()
	RunService.Heartbeat:Connect(step)
end

return Mover
