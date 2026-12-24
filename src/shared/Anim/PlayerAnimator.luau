--!strict
-- One player's animation: movement (PlayerMotion), the weapon's stance, what is being held or charged, and the
-- current attack, laid over each other into one pose. Pure, so tools/animpreview can show it outside Studio.

local Pose = require(script.Parent.Pose)
local PlayerMotion = require(script.Parent.PlayerMotion)
local WeaponSets = require(script.Parent.WeaponSets)

type Pose = Pose.Pose
type Action = WeaponSets.Action
type Set = WeaponSets.Set

export type Animator = {
	mind: PlayerMotion.Mind,
	set: Set?,
	action: Action?,
	at: number, -- seconds into the action
	len: number,
	aim: number, -- degrees up
	turns: number,
	holdAmount: number,
	holding: boolean,
	holdWeight: number,
	holdAim: number,
	holdFace: number, -- how far the upper body turns out of the running direction (degrees, + left)
	face: number, -- ... smoothed
	idle: number, -- seconds since the weapon was last used
	armed: number, -- in the water: 0 = on the back, both arms swim .. 1 = in the hand
	fade: Pose, -- the last pose when something new began
	fadeAt: number,
	fadeLen: number,
	pose: Pose, -- the finished pose
	scratch: Pose,
}

-- What belongs to the legs: while walking the steps win over the stance of an attack.
local LEGS: { [string]: boolean } = {}
for _, k in { "hipX", "hipZ", "hipP", "hipYaw", "hipR" } do
	LEGS[k] = true
end
for _, side in { "Lf", "Rf" } do
	for _, k in { "X", "Y", "Z", "P", "Yaw" } do
		LEGS[side .. k] = true
	end
end

local BODY: { [string]: boolean } = { cP = true, cYaw = true, cR = true, hipP = true, hipY = true, nP = true }

local Animator = {}

local DRAWN_SECONDS = 1.2 -- a weapon used in the water stays in the hand this long

-- Whether the weapon belongs on the back right now.
function Animator.stowed(a: Animator): boolean
	return a.idle > DRAWN_SECONDS
end

function Animator.new(seed: number?): Animator
	return {
		mind = PlayerMotion.new(seed),
		set = nil,
		action = nil,
		at = 0,
		len = 1,
		aim = 0,
		turns = 0,
		holdAmount = 0,
		holding = false,
		holdWeight = 0,
		holdAim = 0,
		holdFace = 0,
		face = 0,
		idle = math.huge,
		armed = 0,
		fade = {},
		fadeAt = 0,
		fadeLen = 0,
		pose = {},
		scratch = {},
	}
end

local function crossfade(a: Animator, seconds: number)
	Pose.copy(a.pose, a.fade)
	a.fadeAt, a.fadeLen = 0, seconds
end

function Animator.setWeapon(a: Animator, weaponType: string?)
	local set = if weaponType then WeaponSets.Sets[weaponType] else nil
	if set ~= a.set then
		a.set = set
		a.action = nil
		a.holding, a.holdWeight = false, 0
		crossfade(a, 0.2)
	end
end

-- Plays an action. `seconds` fits it to an attack speed: the blow keeps its pace, what follows is squeezed.
function Animator.play(a: Animator, act: Action, seconds: number?, aim: number?, turns: number?)
	crossfade(a, act.blendIn)
	a.action = act
	a.at = 0
	a.len = math.max(0.12, seconds or act.len)
	a.aim = math.clamp(aim or 0, -55, 65)
	a.turns = turns or 0
	a.holding, a.holdWeight = false, 0 -- letting go is part of the action
end

function Animator.hold(a: Animator, on: boolean, amount: number?, aim: number?, face: number?)
	if on and not a.holding then
		crossfade(a, 0.12)
		a.action = nil
		a.holdWeight = 1
	end
	a.holding = on
	a.holdAmount = math.clamp(amount or a.holdAmount, 0, 1)
	a.holdAim = math.clamp(aim or a.holdAim, -55, 65)
	a.holdFace = math.clamp(face or a.holdFace, -85, 85)
end

-- Where in the action's own time we are when it is played shorter or longer than written.
local function actionTime(act: Action, at: number, len: number): number
	local loop = act.loop
	if loop then
		local tail = act.len - loop[2]
		if at <= loop[1] then
			return at
		elseif at >= len - tail then
			return math.min(act.len, loop[2] + at - (len - tail))
		end
		return Pose.lerp(loop[1], loop[2], (at - loop[1]) / math.max(len - tail - loop[1], 1e-3))
	end
	local pace = act.stretch
	if pace and len > pace + 0.05 then
		return if at <= pace then at else pace + (at - pace) * (act.len - pace) / (len - pace)
	end
	return at * act.len / len
end

local function lay(out: Pose, over: Pose, weight: number, legs: number)
	for k, v in over do
		local w = weight
		if LEGS[k] then
			w *= legs
		elseif k == "hipY" then
			w *= 0.35 + 0.65 * legs
		end
		local b = out[k] or 0
		out[k] = b + (v - b) * w
	end
end

function Animator.update(a: Animator, input: PlayerMotion.Input, dt: number, frozen: boolean?): Pose
	local out, m = a.pose, a.mind
	local mixed: Pose = a.scratch
	local base = PlayerMotion.update(m, input, if frozen then 0.0005 else dt, mixed)
	local set = a.set
	local swim = m.swim.weight
	a.idle = if a.holding or a.action then 0 else a.idle + dt
	a.armed = Pose.lerp(a.armed, if Animator.stowed(a) then 0 else 1, Pose.follow(14, dt))
	base.Fr = swim * (1 - a.armed)
	local breath = math.sin(m.clock * 1.7)
	if set then
		local still = (1 - m.moving) * (1 - m.air) * (1 - swim)
		local going = (1 - swim) * math.max(m.moving, m.air) * (1 - 0.6 * PlayerMotion.dashing(m))
		local liftL, liftR = (base.LfY or 0) * m.shuffle, (base.RfY or 0) * m.shuffle
		lay(base, set.idle, still, 1)
		if swim * a.armed > 0.01 then -- only the arms stop swimming for a weapon in the hand
			for k, v in set.idle do
				if not LEGS[k] and not BODY[k] then
					base[k] = Pose.lerp(base[k] or 0, v, swim * a.armed)
				end
			end
		end
		if still > 0.5 then -- small steps while turning on the spot
			base.LfY = (base.LfY or 0) + liftL
			base.RfY = (base.RfY or 0) + liftR
		end
		for k, v in set.run do
			local b = base[k] or 0
			if BODY[k] then
				base[k] = b + v * m.moving
			else
				base[k] = b + (v - b) * going * set.runWeight
			end
		end
		-- never quite still, and the weapon has weight when running
		local bounce = math.cos((m.phase - 0.12) * math.pi * 4) * m.moving
		base.Ry = (base.Ry or 0) + 0.022 * breath * still - 0.05 * bounce * set.runWeight
		base.RP = (base.RP or 0) + 1.6 * math.sin(m.clock * 1.7 - 0.6) * still + 4 * bounce * set.runWeight
		base.Rz = (base.Rz or 0) + 0.1 * math.cos(m.phase * math.pi * 2) * m.moving * set.runWeight
		base.Ly = (base.Ly or 0) + 0.02 * breath * still
		base.cP = (base.cP or 0) + 0.8 * breath * still
	end
	local legs = 1 - math.max(m.moving, m.air, swim)
	local dash = if m.dashAt < 0.3 then 0 else 1

	local hold = if set then set.hold else nil
	if a.holding then
		a.holdWeight = 1
	else
		a.holdWeight *= math.exp(-dt * 13)
	end
	if hold and a.holdWeight > 0.01 then
		local w, k = a.holdWeight, a.holdAmount
		local over: Pose = {}
		for name, v in hold.from do
			over[name] = Pose.lerp(v, hold.to[name] or v, k)
		end
		lay(base, over, w, legs * dash)
		base.aim = a.holdAim * w
		base.cP = (base.cP or 0) + a.holdAim * 0.22 * w
		base.nP = (base.nP or 0) + a.holdAim * 0.6 * w
		local shake = (hold.shake or 0) * w * Pose.smooth(k, 0.75, 1)
		base.Ry = (base.Ry or 0) + 0.012 * shake * math.sin(m.clock * 47)
		base.RP = (base.RP or 0) + 0.9 * shake * math.sin(m.clock * 39)
	end

	-- the game turns the character towards its target at the shot, so the twist ends with the hold
	a.face = if a.holding then Pose.lerp(a.face, a.holdFace, Pose.follow(16, dt)) else 0
	if a.face ~= 0 then
		base.face = a.face
	end

	local act = a.action
	if act then
		if not frozen then
			a.at += dt
		end
		if a.at >= a.len then
			a.action = nil
		else
			local over = WeaponSets.sample(act, actionTime(act, a.at, a.len), {})
			local w = 1 - Pose.smooth(a.at, a.len - math.min(act.blendOut, a.len * 0.6), a.len)
			local aim = a.aim
			if over.aim then -- an action with its own tilt
				aim = over.aim
				over.aim = nil
			end
			lay(base, over, w, legs * dash)
			base.aim = Pose.lerp(base.aim or 0, aim, w)
			base.cP = (base.cP or 0) + aim * 0.22 * w
			base.nP = (base.nP or 0) + aim * 0.5 * w
			if a.turns ~= 0 then
				base.turn = 360 * a.turns * a.at / a.len
			end
		end
	end

	-- from whatever was shown when something new began
	if not frozen then
		a.fadeAt += dt
	end
	if a.fadeAt < a.fadeLen then
		local k = Pose.smooth(a.fadeAt / a.fadeLen)
		if a.fade.turn then -- what is left of an interrupted whirl unwinds the short way
			a.fade.turn = (a.fade.turn + 180) % 360 - 180
		end
		a.fade.face = nil
		Pose.mix(a.fade, base, k, out)
	else
		Pose.copy(base, out)
	end
	out.LH = if set and set.string then 1 else nil
	return out
end

return Animator
