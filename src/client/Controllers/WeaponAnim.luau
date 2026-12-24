--!strict
-- Animates every player's R15 body: movement, the stance of the weapon in hand, attacks, abilities, a drawn bow.
-- The poses come from shared/Anim (PlayerMotion = moving, WeaponSets = one set per weapon type, PlayerAnimator = how
-- they lie over each other, PlayerRig = joints for any body). This module reads what each character is doing, keeps
-- one animator per character and writes the joints in every simulation step. Local only, nothing is replicated.
--
-- CombatClient calls it: WeaponAnim.basic / signature for one-shot moves, WeaponAnim.hold while a bow is drawn or a
-- heavy blow is charged, WeaponAnim.freeze for hit-stop, WeaponAnim.arrowTip for where a shot leaves. Movement calls
-- WeaponAnim.dash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local PlayerAnimator = require(Shared.Anim.PlayerAnimator)
local PlayerMotion = require(Shared.Anim.PlayerMotion)
local PlayerRig = require(Shared.Anim.PlayerRig)
local Pose = require(Shared.Anim.Pose)
local WeaponDefs = require(Shared.Content.Weapons)
local WeaponSets = require(Shared.Anim.WeaponSets)
local BowString = require(script.Parent.BowString)

local MAX_DIST = 160
local PALM = CFrame.new(0, -0.2, 0)
local ALONG = CFrame.Angles(math.rad(-90), 0, 0) -- PALM * ALONG = how Systems/Weapons puts a weapon into the hand
local BOLT = Vector3.new(0, 0.68, -1.95) -- head of the bolt on a crossbow
local SPINS_PER_SECOND = 1.9

type Joint = { inst: any, base: CFrame, written: CFrame? }
type Rig = {
	char: Model,
	root: BasePart?,
	joints: { [string]: Joint },
	dims: PlayerRig.Dims?,
	nextLook: number,
	complete: boolean,
	animator: PlayerAnimator.Animator,
	input: PlayerMotion.Input,
	transforms: PlayerRig.Transforms,
	weaponId: string?,
	kind: string?,
	comboWeapon: boolean,
	facing: number,
	frozenUntil: number,
	variant: number, -- quick shots take turns between their versions
	own: number, -- 0..1: how much of the body is ours; 0 while climbing, sitting or in an emote
	nextTracks: number,
	yields: boolean,
	active: boolean,
	bow: BowString.Bow?,
	weld: Weld?, -- hand to weapon, made by the server
	grip: CFrame, -- how the weapon should be turned in the fist
	held: CFrame, -- how it is turned: the same, except in water
	wetUntil: number,
	swimUntil: number,
	swimFrom: number?, -- since when it swims without a break
	back: Weld?, -- holds the weapon on the back while swimming
}

local WeaponAnim = {}
local rigs: { [Model]: Rig } = {}

-- Rigs ---------------------------------------------------------------------------------------------------

local JOINTS: { [string]: string } = { -- joint -> the part that carries it
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	RightAnkle = "RightFoot",
}

local function isJoint(i: Instance?): boolean
	return i ~= nil and (i:IsA("Motor6D") or i:IsA("AnimationConstraint"))
end

local function findJoint(char: Model, part: string, name: string): Instance?
	local p = char:FindFirstChild(part)
	if not p then
		return nil
	end
	local named = p:FindFirstChild(name)
	if isJoint(named) then
		return named
	end
	return p:FindFirstChildWhichIsA("Motor6D") or p:FindFirstChildWhichIsA("AnimationConstraint")
end

-- Joints and proportions; looked up again while limbs are still missing (streaming, a new outfit).
local function look(rig: Rig, now: number)
	rig.nextLook = now + 0.5
	rig.complete = true
	for name, part in JOINTS do
		local j = rig.joints[name]
		if not j or not j.inst.Parent then
			local inst = findJoint(rig.char, part, name)
			if inst then
				rig.joints[name] = { inst = inst, base = CFrame.identity, written = nil }
			else
				rig.joints[name] = nil :: any
				rig.complete = false
			end
		end
	end
	local root = rig.char:FindFirstChild("HumanoidRootPart")
	rig.root = if root and root:IsA("BasePart") then root else nil
	rig.dims = PlayerRig.measure(rig.char)
	rig.complete = rig.complete and rig.dims ~= nil and rig.root ~= nil
end

local function rigOf(char: Model): Rig
	local rig = rigs[char]
	if not rig then
		rig = {
			char = char,
			root = nil,
			joints = {},
			dims = nil,
			nextLook = 0,
			complete = false,
			animator = PlayerAnimator.new(math.random() * 60),
			input = { right = 0, forward = 0, up = 0, yawRate = 0, grounded = true },
			transforms = {},
			weaponId = nil,
			kind = nil,
			comboWeapon = false,
			facing = 0,
			frozenUntil = 0,
			variant = 0,
			own = 1,
			nextTracks = 0,
			yields = false,
			active = false,
			bow = nil,
			weld = nil,
			grip = CFrame.identity,
			held = CFrame.identity,
			wetUntil = 0,
			swimUntil = 0,
			swimFrom = nil,
			back = nil,
		} :: Rig
		rigs[char] = rig
	end
	return rig
end

-- The weapon can change at any moment, also between two steps.
local function syncWeapon(rig: Rig)
	local id = rig.char:GetAttribute("WeaponId")
	if id ~= rig.weaponId then
		rig.weaponId = if type(id) == "string" then id else nil
		local def = WeaponDefs[tostring(id)]
		rig.kind = if def then def.weaponType else nil
		rig.comboWeapon = def ~= nil and def.comboMultipliers ~= nil
		PlayerAnimator.setWeapon(rig.animator, rig.kind)
	end
end

local function drop(rig: Rig)
	if rig.bow then
		BowString.destroy(rig.bow)
		rig.bow = nil
	end
end

-- What the character is doing ---------------------------------------------------------------------------

-- Climbing, sitting and emotes keep the animation the engine plays for them.
local function yields(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not hum or not animator then
		return false
	end
	if hum.Sit then
		return true
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.WeightTarget > 0.3 and track.Speed ~= 0 then
			local name = string.lower(track.Name)
			local source = track.Animation
			if source then
				name ..= string.lower(source.Name)
			end
			if string.find(name, "climb", 1, true) or string.find(name, "emote", 1, true) then
				return true
			end
		end
	end
	return false
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function grounded(root: BasePart, dims: PlayerRig.Dims, up: number): boolean
	if up > 14 then
		return false
	end
	groundParams.FilterDescendantsInstances = { root.Parent :: Instance }
	local hit = workspace:Spherecast(root.Position, 0.8, Vector3.new(0, dims.sole + 0.1, 0), groundParams)
	return hit ~= nil
end

-- Bridges the moments in which the engine's state blinks at the surface.
local function swims(rig: Rig): boolean
	local now = os.clock()
	local hum = rig.char:FindFirstChildOfClass("Humanoid")
	local state = hum and hum:GetState()
	local manager = rig.char:FindFirstChildOfClass("ControllerManager")
	local active = manager and manager.ActiveController
	if state == Enum.HumanoidStateType.Swimming or (active and active:IsA("SwimController")) then
		rig.swimUntil = now + 0.12
	elseif state == Enum.HumanoidStateType.Jumping then
		rig.swimUntil = 0
	end
	local on = now < rig.swimUntil
	rig.swimFrom = if on then rig.swimFrom or now else nil
	return on
end

local function readInput(rig: Rig, root: BasePart, dims: PlayerRig.Dims, dt: number)
	local input = rig.input
	local v = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	input.right, input.forward, input.up = v.X, -v.Z, root.AssemblyLinearVelocity.Y
	local f = root.CFrame.LookVector
	local facing = math.atan2(-f.X, -f.Z)
	local turned = (facing - rig.facing + math.pi) % (math.pi * 2) - math.pi
	rig.facing = facing
	input.yawRate = if math.abs(turned) > 0.6 then 0 else turned / dt -- a snap towards a target is not a turn
	input.swim = swims(rig)
	if input.swim then
		local sensor = root:FindFirstChildWhichIsA("BuoyancySensor")
		input.speed = v.Magnitude
		input.flat = 1 - math.abs(root.CFrame.UpVector.Y)
		input.under = sensor ~= nil and sensor.FullySubmerged
		input.yawRate = 0 -- lying flat, the body has no facing to turn
		input.grounded = false
	else
		input.grounded = grounded(root, dims, input.up)
	end
end

-- Joints -------------------------------------------------------------------------------------------------

-- What the engine's own animation left in the joint. If nothing animated it this step it still holds what we wrote,
-- and then the pose underneath is the remembered one.
local function readBase(j: Joint): CFrame
	local current = j.inst.Transform :: CFrame
	if j.written and current == j.written then
		return j.base
	end
	j.base = current
	return current
end

local WET_SECONDS = 0.3 -- so that bobbing on the surface is no way out of the water

local function inWater(rig: Rig): boolean
	local now = os.clock()
	local sensor = rig.root and rig.root:FindFirstChildWhichIsA("BuoyancySensor")
	local hum = rig.char:FindFirstChildOfClass("Humanoid")
	if
		(sensor and (sensor.TouchingSurface or sensor.FullySubmerged))
		or (hum and hum:GetState() == Enum.HumanoidStateType.Swimming)
	then
		rig.wetUntil = now + WET_SECONDS
	end
	return now < rig.wetUntil
end

local STOW_AFTER = 0.25 -- seconds of swimming

-- In the water the weapon goes onto the back, so that both arms can swim, and into the hand to be used. One change of
-- welds each time, never one per frame (see regrip).
local function stow(rig: Rig, hand: Weld): boolean
	local back = rig.back
	if back and (not back.Parent or back.Part1 ~= hand.Part1) then -- another weapon was equipped
		back:Destroy()
		back = nil
	end
	local from = rig.swimFrom
	local want = from ~= nil
		and os.clock() - from > STOW_AFTER
		and PlayerAnimator.stowed(rig.animator)
		and rig.dims ~= nil
	local torso = rig.char:FindFirstChild("UpperTorso")
	if want and not back and torso and torso:IsA("BasePart") then
		local w = Instance.new("Weld")
		w.Name = "BackGrip"
		w.Part0 = torso
		w.Part1 = hand.Part1
		w.C0 = PlayerRig.stowed(rig.dims :: PlayerRig.Dims, rig.kind)
		w.C1 = hand.C1
		hand.Enabled = false
		w.Parent = hand.Parent
		back = w
	elseif back and not want then
		back:Destroy()
		back = nil
		hand.Enabled = true
	end
	rig.back = back
	return back ~= nil
end

-- Wrists bend only so far, so the weapon also turns in the fist. Only here: the server's weld stays as it is.
-- Not to be called in a simulation step: the engine refuses to change a weld there.
-- In water the weapon lies still: every change of a weld makes the body's BuoyancySensor read "dry" in the next
-- simulation step, and the character stops swimming and sinks (measured 2026-12-24).
local function regrip(rig: Rig)
	local weld = rig.weld
	if not weld or not weld.Parent or not weld.Part1 or not weld.Part1.Parent then
		local model = rig.char:FindFirstChild("Weapon")
		weld = (model and model:FindFirstChild("HandGrip", true)) :: Weld?
		rig.weld = weld
	end
	if weld and stow(rig, weld) then
		rig.held = CFrame.identity
	elseif weld then
		rig.held = if inWater(rig) then CFrame.identity else rig.grip
		local c0 = PALM * rig.held * ALONG
		if weld.C0 ~= c0 then
			weld.C0 = c0
		end
	end
end

-- The weapon as it lies in the hand: +Y along the blade, shaft or barrel's grip.
local function inHand(rig: Rig, hand: BasePart): CFrame
	return hand.CFrame * PALM * rig.held * ALONG
end

local function animate(rig: Rig, now: number, dt: number)
	local root, dims = rig.root :: BasePart, rig.dims :: PlayerRig.Dims
	syncWeapon(rig)
	if now >= rig.nextTracks then
		rig.nextTracks = now + 0.15
		rig.yields = yields(rig.char)
	end
	rig.own = math.clamp(rig.own + (if rig.yields then -dt else dt) / 0.18, 0, 1)
	readInput(rig, root, dims, dt)
	local pose = PlayerAnimator.update(rig.animator, rig.input, dt, now < rig.frozenUntil)
	if rig.own <= 0 then
		for _, j in rig.joints do
			j.written = nil
		end
		rig.grip = CFrame.identity
		return
	end
	local transforms = PlayerRig.solve(dims, pose, rig.transforms)
	local own = Pose.smooth(rig.own)
	for name, j in rig.joints do
		local value = transforms[name]
		if value and j.inst.Parent then
			local base = readBase(j)
			j.inst.Transform = if own < 1 then base:Lerp(value, own) else value
			j.written = j.inst.Transform
		end
	end
	local grip = transforms.Grip
	rig.grip = if own < 1 then CFrame.new():Lerp(grip, own) else grip
end

-- The game's side ----------------------------------------------------------------------------------------

local function present(char: Instance?): Model?
	return if char and char:IsA("Model") then char else nil
end

-- A held attack: "bow" draws, "charge_one" / "charge_two" wind up a heavy blow; nil lets go. amount 0..1, `toward`
-- = the direction it aims in (world space): the upper body turns there while the legs run on.
function WeaponAnim.hold(who: Instance?, name: string?, amount: number?, toward: Vector3?)
	local char = present(who)
	if char then
		local rig = rigOf(char)
		syncWeapon(rig)
		local pitch, yaw: number? = nil, nil
		local root = rig.root
		if toward and root then
			local v = root.CFrame:VectorToObjectSpace(toward)
			pitch = math.deg(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z)))
			yaw = math.deg(math.atan2(-v.X, -v.Z))
		end
		PlayerAnimator.hold(rig.animator, name ~= nil, amount, pitch, yaw)
	end
end

-- Hit-stop: the pose stands still for a moment.
function WeaponAnim.freeze(who: Instance?, seconds: number)
	local char = present(who)
	if char then
		rigOf(char).frozenUntil = os.clock() + seconds
	end
end

-- A dash towards a direction in world space.
function WeaponAnim.dash(who: Instance?, direction: Vector3)
	local char = present(who)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if char and root and root:IsA("BasePart") then
		local v = root.CFrame:VectorToObjectSpace(direction)
		PlayerMotion.dash(rigOf(char).animator.mind, v.X, -v.Z)
	end
end

-- How many feet this character has put down so far; nil while it isn't animated here.
function WeaponAnim.steps(char: Model): number?
	local rig = rigs[char]
	return if rig and rig.active and rig.own > 0.5 then rig.animator.mind.steps else nil
end

-- The basic attack of this character's weapon. `interval` = time until the next one can come, `pitch` in radians.
function WeaponAnim.basic(
	who: Instance?,
	combo: number,
	last: boolean,
	heavy: boolean,
	interval: number,
	pitch: number?
)
	local char = present(who)
	if not char then
		return
	end
	local rig = rigOf(char)
	syncWeapon(rig)
	local set = rig.animator.set
	if not set then
		return
	end
	local list = set.combo
	local act: WeaponSets.Action
	if set.string then
		-- our own bow was drawn already, of another player's shot only the end is known
		act = if rig.animator.holding or rig.animator.holdWeight > 0.4 then list[1] else list[2]
	elseif heavy then
		act = set.heavy or list[#list]
	elseif last then
		act = list[#list]
	elseif rig.comboWeapon then
		act = list[(combo - 1) % #list + 1]
	else -- weapons without a combo take turns between their versions
		rig.variant = rig.variant % #list + 1
		act = list[rig.variant]
	end
	-- quick attackers get shorter moves, so the next one never cuts them off early
	local seconds = math.clamp(act.len, 0.16, math.max(0.16, interval * 1.6))
	PlayerAnimator.play(rig.animator, act, seconds, math.deg(pitch or 0))
end

-- The signature of a weapon, by ability kind. `seconds` = how long a beam or a whirl goes on.
function WeaponAnim.signature(who: Instance?, abilityKind: string, seconds: number?, pitch: number?)
	local char = present(who)
	if not char then
		return
	end
	local rig = rigOf(char)
	syncWeapon(rig)
	local set = rig.animator.set
	if not set then
		return
	end
	local act = set.signature[abilityKind] or set.heavy or set.combo[#set.combo]
	local lasts = act.loop ~= nil or abilityKind == "Spin"
	local len = if lasts and seconds then seconds else act.len
	local turns = if abilityKind == "Spin" then math.max(1, math.round(len * SPINS_PER_SECOND)) else 0
	PlayerAnimator.play(rig.animator, act, len, math.deg(pitch or 0), turns)
end

-- Where a shot leaves a bow or crossbow: the head of the arrow on the string, or of the bolt. nil for other weapons.
function WeaponAnim.arrowTip(who: Instance?): Vector3?
	local char = present(who)
	local rig = char and rigs[char]
	if not char or not rig then
		return nil
	end
	if rig.kind == "crossbow" then
		local hand = char:FindFirstChild("RightHand")
		return if hand and hand:IsA("BasePart") then inHand(rig, hand) * BOLT else nil
	end
	local bow = rig.bow
	if bow and bow.loosed < 0.3 then
		return bow.tip
	end
	local hand = if rig.animator.set and rig.animator.set.string then char:FindFirstChild("LeftHand") else nil
	return if hand and hand:IsA("BasePart") then inHand(rig, hand) * Vector3.new(0, 0.16, -1) else nil
end

-- Every step -----------------------------------------------------------------------------------------------

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or dt <= 0 then
		return
	end
	local eye = cam.CFrame.Position
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hum then
			continue
		end
		local rig = rigOf(char)
		local first = rig.joints.RightShoulder
		if rig.complete and not (first and first.inst.Parent) then
			rig.complete = false -- limbs streamed out or were rebuilt
		end
		if not rig.complete and now >= rig.nextLook then
			look(rig, now)
		end
		local root = rig.root
		rig.active = rig.complete
			and root ~= nil
			and hum.Health > 0
			and (root.Position - eye).Magnitude < MAX_DIST
		if rig.active then
			animate(rig, now, dt)
		else
			for _, j in rig.joints do
				j.written = nil
			end
		end
	end
	for char, rig in rigs do
		if not char.Parent then
			drop(rig)
			rigs[char] = nil
		end
	end
end

-- Weapons, strings and arrows follow the hands, once these are where they belong this frame.
local function draw(dt: number)
	for char, rig in rigs do
		if rig.active then
			regrip(rig)
		end
		local model = if rig.active
				and rig.animator.set
				and rig.animator.set.string
			then char:FindFirstChild("Weapon")
			else nil
		local bow = rig.bow
		if bow and (bow.model ~= model or not bow.body:IsDescendantOf(workspace)) then
			drop(rig)
			bow = nil
		end
		if model and not bow then
			local def = WeaponDefs[rig.weaponId or ""]
			bow = BowString.new(char, model, if def then def.fxColor else Color3.fromRGB(230, 220, 190))
			rig.bow = bow
		end
		local left, right = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
		if bow and left and left:IsA("BasePart") and right and right:IsA("BasePart") then
			local held = if rig.own > 0.9 then rig.animator.pose.Sg or 0 else 0
			local back = rig.back
			local grip = if back and back.Part1 then back.Part1.CFrame * back.C1 else inHand(rig, left)
			BowString.update(bow, grip, held, right.CFrame * Vector3.new(0, -0.2, 0), dt)
		end
	end
end

function WeaponAnim.start()
	-- BindToSimulation is the only place where a pose sticks: limbs here hang on AnimationConstraints and move in
	-- the fixed simulation step, and whatever is written in PreSimulation, Stepped, PreRender ... is reset before
	-- that (measured 2026-12-23). It needs Workspace.UseFixedSimulation; without it the old event is right.
	local bound = pcall(function()
		(RunService :: any):BindToSimulation(step)
	end)
	if not bound then
		RunService.PreSimulation:Connect(step)
	end
	RunService.PreRender:Connect(draw)
end

return WeaponAnim
