--!strict
-- One animation set per weapon type: how it is carried, how it runs with you, its attacks, its charge or draw and
-- its ability. Data only; Controllers/WeaponAnim plays it on top of PlayerMotion (keys: see PlayerRig).
--
-- Writing a pose here: R(az, el, r, W, P, R) puts the right hand on a ball round its shoulder. az: 0 ahead, + left;
-- el: 0 level, -90 hanging, 90 overhead; r: studs from the shoulder (1.75 = arm almost straight). Then the weapon:
-- W yaw, P pitch of the blade (0 = pointing ahead, 90 = up), R turns the edge (0 down or ahead, 90 left, -90 right).
-- L(...) is the same for the left hand. `both(d)` keeps the left hand on the weapon, d studs along the shaft.
-- Times are seconds. The blow of a swing lands inside Config/Fx Swing.time, so blade, crescent and sound agree.

local Pose = require(script.Parent.Pose)

type Pose = Pose.Pose
export type Key = { t: number, pose: Pose, ease: Pose.Ease }
export type Action = {
	len: number,
	keys: { Key },
	blendIn: number,
	blendOut: number,
	stretch: number?, -- keys after this time may be stretched or squeezed, those before keep their pace
	loop: { number }?, -- from, to: repeats while the action is played for longer
}
export type Hold = { from: Pose, to: Pose, shake: number? }
export type Set = {
	idle: Pose,
	run: Pose, -- laid on while moving; chest and hip values are added to those of the run
	runWeight: number, -- 1 = the run pose replaces the arm swing
	combo: { Action }, -- by combo step; the last one is the finisher
	heavy: Action?,
	hold: Hold?,
	signature: { [string]: Action }, -- by ability kind
	string: { rest: number, draw: number }?, -- bows: studs behind the grip
}

local WeaponSets = {}

local function R(az: number, el: number, r: number, w: number, p: number, roll: number?): Pose
	return { Ra = az, Re = el, Rr = r, RW = w, RP = p, RR = roll or 0 }
end
local function L(az: number, el: number, r: number, w: number?, p: number?, roll: number?): Pose
	return { La = az, Le = el, Lr = r, LW = w or 0, LP = p or 20, LR = roll or 0, Lg = 0 }
end
local function both(along: number, lift: number?): Pose
	return { Lg = 1, Lgd = along, Lk = lift or 0.2 }
end
-- chest turn and lean, hips turn, height, forward shift
local function body(turn: number, lean: number, hips: number?, height: number?, forward: number?): Pose
	return {
		cYaw = turn,
		cP = lean,
		nYaw = -turn * 0.12,
		nP = -lean * 0.15,
		hipYaw = hips or turn * 0.4,
		hipP = lean * 0.35,
		hipY = height or -0.16,
		hipZ = forward or 0,
	}
end
-- feet: how far the left one is ahead, the right one behind, and how wide they stand
local function feet(left: number, right: number, wide: number?, leftUp: number?, rightUp: number?): Pose
	local w = wide or 0.15
	return {
		LfZ = left,
		RfZ = right,
		LfX = -w,
		RfX = w,
		LfY = leftUp or 0,
		RfY = rightUp or 0,
		LfYaw = if left >= right then 6 else 34,
		RfYaw = if left >= right then -34 else -6,
		LfP = if left < right - 0.9 then -26 else 0,
		RfP = if right < left - 0.9 then -26 else 0,
	}
end
local function join(...: Pose): Pose
	local out: Pose = {}
	for _, p in { ... } do
		for k, v in p do
			out[k] = v
		end
	end
	return out
end
local function key(t: number, ease: Pose.Ease, ...: Pose): Key
	return { t = t, ease = ease, pose = join(...) }
end
local function action(
	len: number,
	blendIn: number,
	blendOut: number,
	keys: { Key },
	more: { [string]: any }?
): Action
	local a: any = { len = len, blendIn = blendIn, blendOut = blendOut, keys = keys }
	for k, v in more or {} do
		a[k] = v
	end
	return a
end

-- Sword: light on the feet, one hand, the free arm balances. Cut, back cut, overhead finish. -----------------

local SWORD: Set = {
	idle = join(
		R(-20, -58, 1.56, 12, 26),
		L(16, -76, 1.74, 0, 10),
		body(-12, -2, -10, -0.14),
		feet(0.32, -0.3, 0.14)
	),
	run = { RP = 58 },
	runWeight = 0.55,
	combo = {
		action(0.5, 0.045, 0.2, {
			key(
				0,
				"in",
				R(-82, 14, 1.3, -122, 24, 72),
				L(6, -18, 1.35, 0, 60),
				body(-44, 2, -20, -0.24),
				feet(0.35, -0.5)
			),
			key(
				0.075,
				"linear",
				R(-6, 2, 1.7, -6, 6, 86),
				L(50, -30, 1.2, 20, 40),
				body(4, -8, 2, -0.32, 0.18),
				feet(0.72, -0.55)
			),
			key(
				0.15,
				"out",
				R(58, -14, 1.5, 98, -10, 92),
				L(112, -34, 1.35, 60, 0),
				body(42, -9, 18, -0.34, 0.24),
				feet(0.8, -0.6)
			),
			key(
				0.27,
				"out",
				R(68, -22, 1.4, 122, -16, 92),
				L(122, -40, 1.35, 60, 0),
				body(48, -7, 20, -0.3, 0.22),
				feet(0.8, -0.6)
			),
			key(
				0.5,
				"inout",
				R(20, -44, 1.3, 60, 12, 40),
				L(48, -66, 1.62, 10, 10),
				body(12, -3, 4, -0.18, 0.06),
				feet(0.5, -0.4)
			),
		}, { stretch = 0.15 }),
		action(0.5, 0.045, 0.2, {
			key(
				0,
				"in",
				R(64, 6, 1.25, 128, 12, -78),
				L(80, -30, 1.1, 40, 30),
				body(42, 0, 18, -0.26, 0.1),
				feet(0.6, -0.5)
			),
			key(
				0.075,
				"linear",
				R(10, 4, 1.7, 22, 6, -88),
				L(40, -25, 1.2, 10, 50),
				body(8, -8, 4, -0.32, 0.2),
				feet(0.75, -0.6)
			),
			key(
				0.15,
				"out",
				R(-66, -4, 1.65, -92, -4, -90),
				L(-6, -28, 1.3, -30, 50),
				body(-36, -6, -14, -0.32, 0.22),
				feet(0.78, -0.62)
			),
			key(
				0.27,
				"out",
				R(-80, -10, 1.55, -118, -10, -86),
				L(-12, -34, 1.3, -30, 40),
				body(-44, -4, -17, -0.28, 0.18),
				feet(0.78, -0.62)
			),
			key(
				0.5,
				"inout",
				R(-50, -40, 1.35, -40, 14, -30),
				L(14, -68, 1.65, 0, 14),
				body(-20, -2, -10, -0.18, 0.04),
				feet(0.45, -0.4)
			),
		}, { stretch = 0.15 }),
		action(0.66, 0.05, 0.24, {
			key(
				0,
				"in",
				R(-16, 92, 1.35, 6, 158),
				L(4, 34, 1.35, 0, 90),
				body(-24, 12, -8, -0.02, -0.12),
				feet(0.3, -0.45)
			),
			key(
				0.07,
				"in",
				R(-4, 58, 1.7, 2, 92),
				L(20, 2, 1.3, 0, 60),
				body(-8, -2, -2, -0.18, 0.2),
				feet(0.75, -0.6, 0.15, 0.12)
			),
			key(
				0.145,
				"out",
				R(14, -34, 1.7, 0, -24),
				L(84, -42, 1.35, 40, 0),
				body(18, -30, 8, -0.56, 0.42),
				feet(1.05, -0.85)
			),
			key(
				0.32,
				"linear",
				R(16, -40, 1.65, 0, -32),
				L(92, -44, 1.35, 40, 0),
				body(20, -32, 9, -0.6, 0.42),
				feet(1.05, -0.85)
			),
			key(
				0.66,
				"inout",
				R(-14, -48, 1.3, 10, 20),
				L(26, -70, 1.66, 0, 12),
				body(0, -6, 0, -0.24, 0.1),
				feet(0.55, -0.45)
			),
		}, { stretch = 0.15 }),
	},
	hold = {
		from = join(
			R(-70, 0, 1.2, -60, 60, 30),
			L(0, -12, 1.4, 0, 70),
			body(-30, 0, -14, -0.24, -0.08),
			feet(0.45, -0.5)
		),
		to = join(
			R(-120, 38, 1.35, -100, 118, 20),
			L(-8, 6, 1.6, 0, 84),
			body(-52, 8, -26, -0.42, -0.22),
			feet(0.62, -0.72)
		),
		shake = 1,
	},
	signature = {
		-- Rising Slash: thrown forward low, the blade comes up from the ground
		Lunge = action(0.72, 0.03, 0.26, {
			key(
				0,
				"in",
				R(-128, -52, 1.6, -150, -28, 150),
				L(6, -10, 1.6, 0, 80),
				body(-52, -30, -24, -0.62, 0.3),
				feet(1.1, -1, 0.15, 0.15)
			),
			key(
				0.13,
				"in",
				R(-88, -58, 1.65, -80, -40, 160),
				L(18, -16, 1.5, 0, 70),
				body(-34, -30, -16, -0.62, 0.42),
				feet(1.15, -1.05, 0.15, 0.1)
			),
			key(
				0.23,
				"out",
				R(8, 38, 1.75, 10, 62, 178),
				L(104, -40, 1.4, 60, 0),
				body(26, 2, 14, -0.14, 0.34),
				feet(0.7, -0.7)
			),
			key(
				0.38,
				"out",
				R(20, 74, 1.7, 30, 112, 178),
				L(114, -36, 1.4, 60, 0),
				body(34, 12, 18, 0.02, 0.24),
				feet(0.6, -0.6, 0.14, 0, 0.05)
			),
			key(
				0.72,
				"inout",
				R(-24, -40, 1.3, 14, 40, 60),
				L(26, -70, 1.66, 0, 12),
				body(-4, -2, -4, -0.16),
				feet(0.4, -0.35)
			),
		}),
		-- Dawnheart: a salute, then the blade opens the ring
		Orbit = action(0.95, 0.07, 0.28, {
			key(
				0,
				"inout",
				R(14, -28, 0.95, 0, 78),
				L(20, -30, 0.95, 0, 70),
				body(4, -4, 0, -0.18),
				feet(0.12, -0.12, 0.05)
			),
			key(
				0.26,
				"out",
				R(-6, 84, 1.75, 0, 92),
				L(100, -40, 1.45, 50, 10),
				body(-6, 10, 0, 0.02),
				feet(0.12, -0.18, 0.12)
			),
			key(
				0.52,
				"in",
				R(-6, 86, 1.75, 0, 92),
				L(104, -34, 1.5, 50, 10),
				body(-6, 11, 0, 0.03),
				feet(0.12, -0.18, 0.12)
			),
			key(
				0.66,
				"out",
				R(-78, -28, 1.7, -88, -24, 0),
				L(76, -28, 1.7, 80, 10),
				body(-10, -6, -2, -0.34),
				feet(0.35, -0.4, 0.25)
			),
			key(
				0.95,
				"inout",
				R(-40, -50, 1.35, 0, 30),
				L(18, -74, 1.72, 0, 10),
				body(-10, -2, -6, -0.16),
				feet(0.32, -0.3)
			),
		}),
	},
}

-- Dagger: low, close and quick. Two flicks, a stab from below, a pouncing stab. -----------------------------

local DAGGER_FEET = feet(0.5, -0.55, 0.22)
local DAGGER: Set = {
	idle = join(
		R(8, -30, 1, 24, 30, 0),
		L(-18, -22, 1.05, 0, 60),
		body(-20, -15, -14, -0.36, 0.04),
		DAGGER_FEET
	),
	run = join(
		R(-150, -44, 1.3, -168, -14),
		L(150, -44, 1.3, 168, -14),
		-- the elbow out to the side: hanging down it would lie in line with the arm and flip from side to side
		{ Rk = 1, cP = -12, hipP = -6, hipY = -0.16, nP = 6 }
	),
	runWeight = 0.85,
	combo = {
		action(0.36, 0.03, 0.15, {
			key(
				0,
				"in",
				R(-58, 4, 1.1, -70, 10, 80),
				L(-6, -10, 1.1, 0, 70),
				body(-30, -14, -14, -0.42, 0.1),
				feet(0.5, -0.6, 0.2)
			),
			key(
				0.09,
				"out",
				R(44, -8, 1.45, 84, -4, 92),
				L(60, -24, 0.9, 40, 60),
				body(32, -18, 14, -0.46, 0.28),
				feet(0.82, -0.65, 0.18)
			),
			key(
				0.2,
				"out",
				R(52, -12, 1.35, 100, -8, 92),
				L(66, -24, 0.9, 40, 60),
				body(36, -17, 15, -0.44, 0.26),
				feet(0.82, -0.65, 0.18)
			),
			key(
				0.36,
				"inout",
				R(18, -28, 1.05, 40, 24, 30),
				L(0, -22, 1, 0, 60),
				body(-6, -15, -6, -0.38, 0.1),
				DAGGER_FEET
			),
		}, { stretch = 0.09 }),
		action(0.36, 0.03, 0.15, {
			key(
				0,
				"in",
				R(54, 0, 1, 104, 8, -84),
				L(40, -20, 0.95, 20, 60),
				body(30, -15, 12, -0.44, 0.2),
				feet(0.7, -0.6, 0.18)
			),
			key(
				0.09,
				"out",
				R(-52, 2, 1.6, -80, 4, -92),
				L(-14, -18, 1.2, -20, 70),
				body(-34, -16, -14, -0.46, 0.28),
				feet(0.8, -0.66, 0.18)
			),
			key(
				0.2,
				"out",
				R(-60, -2, 1.5, -96, 2, -92),
				L(-16, -18, 1.2, -20, 70),
				body(-38, -15, -15, -0.44, 0.26),
				feet(0.8, -0.66, 0.18)
			),
			key(
				0.36,
				"inout",
				R(-10, -30, 1.05, -10, 26, -20),
				L(-10, -22, 1.05, 0, 60),
				body(-18, -15, -12, -0.38, 0.08),
				DAGGER_FEET
			),
		}, { stretch = 0.09 }),
		action(0.36, 0.03, 0.15, {
			key(
				0,
				"in",
				R(-150, -46, 1, 4, -10),
				L(-4, 0, 1.3, 0, 80),
				body(-44, -12, -20, -0.5, 0),
				feet(0.5, -0.7, 0.2)
			),
			key(
				0.08,
				"snap",
				R(16, -22, 1.75, 4, 22),
				L(110, -30, 1.1, 60, 20),
				body(38, -24, 18, -0.56, 0.42),
				feet(1.05, -0.8, 0.16)
			),
			key(
				0.18,
				"linear",
				R(16, -20, 1.72, 4, 26),
				L(110, -30, 1.1, 60, 20),
				body(38, -23, 18, -0.55, 0.4),
				feet(1.05, -0.8, 0.16)
			),
			key(
				0.36,
				"inout",
				R(6, -30, 1.05, 14, 28),
				L(-10, -22, 1.05, 0, 60),
				body(-6, -15, -8, -0.38, 0.1),
				DAGGER_FEET
			),
		}, { stretch = 0.08 }),
		action(0.52, 0.035, 0.2, {
			key(
				0,
				"in",
				R(-30, 74, 1.2, 0, 40),
				L(10, 22, 1.4, 0, 80),
				body(-34, 6, -16, 0.12, 0),
				feet(0.3, -0.5, 0.2, 0.3, 0.1)
			),
			key(
				0.1,
				"out",
				R(18, -30, 1.72, 6, -58),
				L(96, -20, 1.3, 60, 20),
				body(34, -38, 16, -0.72, 0.5),
				feet(1.15, -0.95, 0.18)
			),
			key(
				0.26,
				"linear",
				R(18, -34, 1.68, 6, -62),
				L(96, -24, 1.3, 60, 20),
				body(34, -39, 16, -0.74, 0.5),
				feet(1.15, -0.95, 0.18)
			),
			key(
				0.52,
				"inout",
				R(8, -30, 1.05, 20, 24),
				L(-14, -22, 1.05, 0, 60),
				body(-12, -16, -10, -0.4, 0.1),
				DAGGER_FEET
			),
		}, { stretch = 0.1 }),
	},
	hold = {
		from = join(
			R(-90, -20, 1, -20, 10),
			L(-8, -4, 1.4, 0, 80),
			body(-34, -14, -18, -0.46, 0),
			feet(0.6, -0.7, 0.2)
		),
		to = join(
			R(-142, 4, 1.25, -8, 4),
			L(-10, 2, 1.65, 0, 86),
			body(-56, -12, -28, -0.66, -0.14),
			feet(0.8, -0.9, 0.22)
		),
		shake = 1,
	},
	signature = {
		-- through the creature: arms crossed, both open behind it
		Blink = action(0.6, 0.02, 0.22, {
			key(
				0,
				"in",
				R(56, -8, 1, 110, 0, -90),
				L(-56, -8, 1, -110, 0),
				body(24, -30, 10, -0.66, 0.4),
				feet(1.1, -1.1, 0.16, 0.1, 0.1)
			),
			key(
				0.1,
				"snap",
				R(-88, 6, 1.7, -104, 2, -92),
				L(88, -4, 1.5, 100, 0),
				body(-46, -20, -20, -0.7, 0.2),
				feet(0.95, -0.95, 0.25)
			),
			key(
				0.32,
				"linear",
				R(-94, 4, 1.66, -112, 0, -92),
				L(92, -8, 1.5, 100, 0),
				body(-50, -20, -21, -0.72, 0.18),
				feet(0.95, -0.95, 0.25)
			),
			key(
				0.6,
				"inout",
				R(0, -30, 1.05, 10, 28),
				L(-14, -22, 1.05, 0, 60),
				body(-20, -15, -14, -0.38, 0.05),
				DAGGER_FEET
			),
		}),
	},
}

-- Axe: both hands low on the shaft, chops that fall from the shoulder. -------------------------------------

local AXE: Set = {
	idle = join(R(26, -48, 1.12, 30, 58, 0), both(0.85), body(-16, -4, -12, -0.2), feet(0.38, -0.36, 0.2)),
	run = join(R(30, -46, 1.05, 48, 44, 0), both(0.85), { cP = -4 }),
	runWeight = 0.92,
	combo = {
		action(0.74, 0.06, 0.26, {
			key(
				0,
				"in",
				R(-34, 48, 1.3, -48, 128, 18),
				both(0.32, 0.4),
				body(-52, 8, -26, -0.12, -0.12),
				feet(0.45, -0.55, 0.2)
			),
			key(
				0.1,
				"linear",
				R(-2, 26, 1.6, -6, 48, 42),
				both(0.35, 0.3),
				body(-6, -10, -2, -0.34, 0.2),
				feet(0.85, -0.65, 0.2)
			),
			key(
				0.2,
				"out",
				R(50, -36, 1.5, 62, -34, 46),
				both(0.3),
				body(44, -28, 22, -0.6, 0.34),
				feet(1, -0.75, 0.22)
			),
			key(
				0.38,
				"linear",
				R(54, -42, 1.45, 72, -40, 48),
				both(0.3),
				body(48, -29, 24, -0.62, 0.34),
				feet(1, -0.75, 0.22)
			),
			key(
				0.74,
				"inout",
				R(34, -46, 1.2, 44, 34, 14),
				both(0.7),
				body(4, -7, 0, -0.26, 0.1),
				feet(0.55, -0.45, 0.2)
			),
		}, { stretch = 0.2 }),
		action(0.9, 0.06, 0.3, {
			key(
				0,
				"in",
				R(20, 78, 1.4, 34, 146, -14),
				both(0.3, 0.5),
				body(40, 14, 18, 0.02, -0.14),
				feet(0.4, -0.5, 0.2, 0.1)
			),
			key(
				0.1,
				"in",
				R(12, 62, 1.62, 14, 88, -10),
				both(0.35, 0.4),
				body(16, -4, 8, -0.16, 0.16),
				feet(0.9, -0.6, 0.2, 0.25)
			),
			key(
				0.2,
				"out",
				R(-8, -46, 1.55, -18, -44, -18),
				both(0.3),
				body(-22, -44, -8, -0.8, 0.45),
				feet(1.1, -0.9, 0.24)
			),
			key(
				0.46,
				"linear",
				R(-8, -50, 1.5, -18, -48, -18),
				both(0.3),
				body(-23, -45, -8, -0.84, 0.44),
				feet(1.1, -0.9, 0.24)
			),
			key(
				0.9,
				"inout",
				R(22, -48, 1.15, 26, 50, 0),
				both(0.8),
				body(-12, -6, -8, -0.26, 0.05),
				feet(0.5, -0.42, 0.2)
			),
		}, { stretch = 0.2 }),
	},
	hold = {
		from = join(
			R(-20, 20, 1.15, -30, 96, 10),
			both(0.5, 0.4),
			body(-34, 0, -18, -0.26, -0.05),
			feet(0.5, -0.5, 0.22)
		),
		to = join(
			R(-14, 74, 1.4, -26, 150, 6),
			both(0.3, 0.5),
			body(-46, 16, -24, -0.36, -0.24),
			feet(0.7, -0.7, 0.26)
		),
		shake = 1.4,
	},
	signature = {
		Spin = action(1, 0.06, 0.24, {
			key(
				0,
				"linear",
				R(-72, -10, 1.7, -88, -6, 86),
				L(44, -18, 1.55, 60, 0),
				body(-24, -8, -8, -0.42),
				feet(0.4, -0.45, 0.4)
			),
			key(
				1,
				"linear",
				R(-76, -4, 1.72, -92, 2, 88),
				L(50, -10, 1.55, 60, 0),
				body(-24, -4, -8, -0.4),
				feet(0.4, -0.45, 0.4)
			),
		}),
	},
}

-- Mace: carried on the shoulder, swung with the whole back, the second blow goes into the ground. ----------

local MACE: Set = {
	idle = join(
		R(4, -36, 0.98, -14, 126, 0),
		L(18, -74, 1.74, 0, 10),
		body(-10, 2, -8, -0.16),
		feet(0.3, -0.28, 0.2)
	),
	run = join(R(4, -34, 0.96, -14, 128, 0), { cP = -2 }),
	runWeight = 0.95,
	combo = {
		action(0.84, 0.07, 0.28, {
			key(
				0,
				"in",
				R(-88, 30, 1.35, -118, 66, 60),
				L(-4, -10, 1.45, 0, 70),
				body(-56, 8, -28, -0.14, -0.16),
				feet(0.42, -0.55, 0.22)
			),
			key(
				0.11,
				"linear",
				R(-14, 12, 1.7, -14, 18, 80),
				L(40, -20, 1.3, 20, 50),
				body(-4, -10, 0, -0.36, 0.2),
				feet(0.9, -0.65, 0.22)
			),
			key(
				0.22,
				"out",
				R(56, -20, 1.55, 82, -14, 88),
				L(118, -30, 1.45, 60, 0),
				body(52, -18, 26, -0.5, 0.32),
				feet(0.98, -0.75, 0.24)
			),
			key(
				0.42,
				"linear",
				R(60, -26, 1.5, 94, -22, 88),
				L(122, -34, 1.45, 60, 0),
				body(56, -18, 28, -0.52, 0.32),
				feet(0.98, -0.75, 0.24)
			),
			key(
				0.84,
				"inout",
				R(16, -36, 1.1, 24, 90, 20),
				L(26, -70, 1.7, 0, 10),
				body(6, -3, 2, -0.22, 0.08),
				feet(0.5, -0.42, 0.2)
			),
		}, { stretch = 0.22 }),
		action(1.02, 0.07, 0.32, {
			key(
				0,
				"in",
				R(8, 96, 1.4, 4, 168),
				both(-0.5, 0.6),
				body(0, 20, 0, 0.1, -0.16),
				feet(0.2, -0.4, 0.24, 0.2, 0.05)
			),
			key(
				0.1,
				"in",
				R(8, 70, 1.68, 2, 104),
				both(-0.5, 0.5),
				body(0, 0, 0, -0.02, 0.16),
				feet(0.7, -0.4, 0.24, 0.35)
			),
			key(
				0.2,
				"out",
				R(26, -46, 1.62, 0, -34),
				both(-0.5),
				body(0, -52, 0, -0.95, 0.46),
				feet(0.95, -0.85, 0.34)
			),
			key(
				0.55,
				"linear",
				R(26, -49, 1.58, 0, -37),
				both(-0.5),
				body(0, -53, 0, -0.98, 0.45),
				feet(0.95, -0.85, 0.34)
			),
			key(
				1.02,
				"inout",
				R(12, -38, 1.05, 0, 100),
				L(20, -72, 1.72, 0, 10),
				body(-6, -2, -4, -0.24, 0.05),
				feet(0.45, -0.38, 0.22)
			),
		}, { stretch = 0.2 }),
	},
	hold = {
		from = join(
			R(0, 24, 1.1, 0, 110),
			both(-0.5, 0.5),
			body(-10, 4, -6, -0.24, -0.05),
			feet(0.45, -0.45, 0.26)
		),
		to = join(
			R(4, 92, 1.4, 2, 172),
			both(-0.5, 0.6),
			body(-6, 24, -4, -0.3, -0.26),
			feet(0.6, -0.65, 0.3)
		),
		shake = 1.6,
	},
	signature = {
		-- each toll: lifted with both hands, driven straight down
		Toll = action(0.55, 0.05, 0.22, {
			key(0, "in", R(24, 66, 1.2, 0, 40), both(-0.5, 0.6), body(0, 12, 0, 0.08), feet(0.2, -0.2, 0.36)),
			key(
				0.1,
				"out",
				R(26, -42, 1.4, 0, -56),
				both(-0.5),
				body(0, -30, 0, -0.78, 0.1),
				feet(0.25, -0.25, 0.42)
			),
			key(
				0.3,
				"linear",
				R(26, -44, 1.38, 0, -58),
				both(-0.5),
				body(0, -31, 0, -0.8, 0.1),
				feet(0.25, -0.25, 0.42)
			),
			key(
				0.55,
				"inout",
				R(22, -20, 1.2, 0, 20),
				both(-0.5, 0.3),
				body(0, -8, 0, -0.34, 0.05),
				feet(0.25, -0.25, 0.34)
			),
		}),
	},
}

-- Greatsword: the blade trails behind and the hips throw it. ------------------------------------------------

local GREAT: Set = {
	idle = join(
		R(4, -56, 1.3, -148, -22, 10),
		both(-0.62),
		body(-34, -6, -22, -0.26, 0.02),
		feet(0.5, -0.45, 0.26)
	),
	run = join(R(-30, -58, 1.42, -164, -16, 10), both(-0.62), { cP = -7, cYaw = -16, hipP = -4 }),
	runWeight = 0.95,
	combo = {
		action(1.02, 0.07, 0.34, {
			key(
				0,
				"in",
				R(-62, -12, 1.4, -152, 6, 78),
				both(-0.62),
				body(-66, 2, -34, -0.36, -0.14),
				feet(0.5, -0.65, 0.28)
			),
			key(
				0.14,
				"linear",
				R(0, 0, 1.6, -18, 6, 86),
				both(-0.62),
				body(-2, -10, 0, -0.48, 0.24),
				feet(1, -0.75, 0.28, 0.1)
			),
			key(
				0.28,
				"out",
				R(62, -4, 1.45, 126, -2, 92),
				both(-0.62),
				body(64, -10, 34, -0.5, 0.3),
				feet(1.1, -0.8, 0.3)
			),
			key(
				0.5,
				"out",
				R(68, -8, 1.4, 150, -6, 92),
				both(-0.62),
				body(72, -8, 38, -0.46, 0.26),
				feet(1.1, -0.8, 0.3)
			),
			key(
				1.02,
				"inout",
				R(30, -44, 1.3, 128, -14, 40),
				both(-0.62),
				body(24, -5, 12, -0.3, 0.1),
				feet(0.65, -0.55, 0.26)
			),
		}, { stretch = 0.28 }),
		action(1.14, 0.07, 0.36, {
			key(
				0,
				"in",
				R(66, 6, 1.3, 156, 10, -80),
				both(-0.62, 0.4),
				body(68, 4, 34, -0.34, 0),
				feet(0.8, -0.6, 0.28)
			),
			key(
				0.14,
				"linear",
				R(18, 8, 1.6, 28, 12, -88),
				both(-0.62, 0.4),
				body(8, -10, 4, -0.48, 0.26),
				feet(1, -0.75, 0.3)
			),
			key(
				0.28,
				"out",
				R(-60, 6, 1.6, -118, 6, -90),
				both(-0.62, 0.5),
				body(-58, -8, -28, -0.5, 0.3),
				feet(1.05, -0.8, 0.32)
			),
			key(
				0.55,
				"out",
				R(-66, 4, 1.55, -140, 2, -90),
				both(-0.62, 0.5),
				body(-66, -6, -32, -0.46, 0.24),
				feet(1.05, -0.8, 0.32)
			),
			key(
				1.14,
				"inout",
				R(-8, -52, 1.35, -144, -16, -10),
				both(-0.62),
				body(-36, -6, -22, -0.28, 0.05),
				feet(0.55, -0.5, 0.26)
			),
		}, { stretch = 0.28 }),
	},
	heavy = action(1.2, 0.05, 0.36, {
		key(
			0,
			"in",
			R(-30, 84, 1.4, -34, 160, 24),
			both(-0.62, 0.6),
			body(-40, 20, -20, 0.02, -0.2),
			feet(0.5, -0.7, 0.26)
		),
		key(
			0.13,
			"in",
			R(-6, 62, 1.68, -10, 88, 30),
			both(-0.62, 0.5),
			body(-10, -4, -4, -0.2, 0.2),
			feet(1, -0.7, 0.26, 0.25)
		),
		key(
			0.26,
			"out",
			R(36, -44, 1.6, 26, -32, 30),
			both(-0.62),
			body(30, -48, 14, -0.92, 0.5),
			feet(1.2, -1, 0.3)
		),
		key(
			0.62,
			"linear",
			R(36, -46, 1.58, 26, -34, 30),
			both(-0.62),
			body(30, -49, 14, -0.95, 0.5),
			feet(1.2, -1, 0.3)
		),
		key(
			1.2,
			"inout",
			R(10, -52, 1.35, -100, -18, 10),
			both(-0.62),
			body(-20, -8, -12, -0.32, 0.08),
			feet(0.6, -0.5, 0.26)
		),
	}),
	hold = {
		from = join(
			R(-54, -14, 1.35, -140, 20, 50),
			both(-0.62),
			body(-54, 0, -28, -0.36, -0.08),
			feet(0.55, -0.6, 0.28)
		),
		to = join(
			R(-38, 78, 1.4, -44, 158, 24),
			both(-0.62, 0.6),
			body(-50, 20, -26, -0.44, -0.3),
			feet(0.8, -0.85, 0.3)
		),
		shake = 1.8,
	},
	signature = {
		-- Rootcleaver: the blade goes into the earth and stays there while the line runs
		Quake = action(1.1, 0.05, 0.34, {
			key(
				0,
				"in",
				R(8, 88, 1.45, 0, 164),
				both(-0.62, 0.6),
				body(0, 20, 0, 0.12, -0.2),
				feet(0.4, -0.6, 0.28, 0.15)
			),
			key(
				0.12,
				"in",
				R(8, 62, 1.7, 0, 92),
				both(-0.62, 0.5),
				body(0, -4, 0, -0.12, 0.2),
				feet(1, -0.6, 0.28, 0.3)
			),
			key(
				0.22,
				"out",
				R(26, -46, 1.62, 0, -38),
				both(-0.62),
				body(0, -52, 0, -1, 0.52),
				feet(1.2, -1, 0.34)
			),
			key(
				0.7,
				"linear",
				R(26, -48, 1.6, 0, -40),
				both(-0.62),
				body(0, -54, 0, -1.02, 0.52),
				feet(1.2, -1, 0.34)
			),
			key(
				1.1,
				"inout",
				R(8, -52, 1.35, -70, -18),
				both(-0.62),
				body(-20, -8, -12, -0.34, 0.08),
				feet(0.6, -0.5, 0.26)
			),
		}),
		-- Worldbough: raised for the length of the omen, then the tree falls with it
		Bough = action(1.5, 0.12, 0.4, {
			key(
				0,
				"inout",
				R(10, -20, 1.1, 0, 70),
				both(-0.62, 0.2),
				body(0, 0, 0, -0.24),
				feet(0.4, -0.4, 0.26)
			),
			key(
				0.42,
				"out",
				R(10, 90, 1.7, 0, 104),
				both(-0.62, 0.7),
				body(0, 16, 0, 0.1, -0.12),
				feet(0.4, -0.5, 0.28)
			),
			key(
				0.74,
				"in",
				R(10, 94, 1.6, 0, 142),
				both(-0.62, 0.7),
				body(0, 26, 0, 0.12, -0.28),
				feet(0.4, -0.6, 0.28)
			),
			key(
				0.92,
				"out",
				R(26, -46, 1.62, 0, -36),
				both(-0.62),
				body(0, -54, 0, -1.05, 0.55),
				feet(1.25, -1, 0.36)
			),
			key(
				1.2,
				"linear",
				R(26, -48, 1.6, 0, -38),
				both(-0.62),
				body(0, -55, 0, -1.06, 0.55),
				feet(1.25, -1, 0.36)
			),
			key(
				1.5,
				"inout",
				R(8, -52, 1.35, -70, -18),
				both(-0.62),
				body(-20, -8, -12, -0.34, 0.08),
				feet(0.6, -0.5, 0.26)
			),
		}),
	},
}

-- War staff: hands apart, both ends strike. --------------------------------------------------------------

local WAR: Set = {
	idle = join(
		R(26, -34, 1.05, 52, 34, 0),
		both(1.05),
		body(-26, -6, -18, -0.28, 0.02),
		feet(0.45, -0.42, 0.24)
	),
	run = join(R(10, -52, 1.15, 34, 12, 0), both(0.95), { cP = -3 }),
	runWeight = 0.92,
	combo = {
		action(0.62, 0.05, 0.24, {
			key(
				0,
				"in",
				R(-54, 10, 1.15, -112, 30, 76),
				both(0.8, 0.3),
				body(-48, 0, -24, -0.3, -0.05),
				feet(0.5, -0.55, 0.24)
			),
			key(
				0.1,
				"linear",
				R(-6, 2, 1.45, -14, 8, 86),
				both(0.7, 0.3),
				body(-4, -8, -2, -0.4, 0.2),
				feet(0.85, -0.65, 0.24)
			),
			key(
				0.2,
				"out",
				R(40, -10, 1.35, 78, -8, 90),
				both(0.6, 0.3),
				body(42, -10, 20, -0.42, 0.26),
				feet(0.9, -0.7, 0.24)
			),
			key(
				0.34,
				"out",
				R(46, -14, 1.3, 96, -12, 90),
				both(0.6, 0.3),
				body(48, -9, 22, -0.4, 0.24),
				feet(0.9, -0.7, 0.24)
			),
			key(
				0.62,
				"inout",
				R(30, -32, 1.1, 66, 20, 20),
				both(1),
				body(-4, -6, -4, -0.3, 0.08),
				feet(0.55, -0.48, 0.24)
			),
		}, { stretch = 0.2 }),
		-- the butt end comes round, the head follows from the left
		action(0.62, 0.05, 0.24, {
			key(
				0,
				"in",
				R(44, 8, 1.1, 118, 16, -78),
				both(0.7, 0.4),
				body(44, 0, 22, -0.32, 0.1),
				feet(0.7, -0.55, 0.24)
			),
			key(
				0.1,
				"linear",
				R(8, 8, 1.5, 20, 10, -88),
				both(0.75, 0.4),
				body(4, -8, 2, -0.4, 0.22),
				feet(0.88, -0.68, 0.24)
			),
			key(
				0.2,
				"out",
				R(-46, 2, 1.55, -78, 0, -90),
				both(0.8, 0.4),
				body(-40, -8, -18, -0.42, 0.26),
				feet(0.9, -0.7, 0.24)
			),
			key(
				0.34,
				"out",
				R(-52, 0, 1.5, -98, -4, -90),
				both(0.8, 0.4),
				body(-46, -7, -20, -0.4, 0.22),
				feet(0.9, -0.7, 0.24)
			),
			key(
				0.62,
				"inout",
				R(10, -34, 1.1, 10, 30, 0),
				both(1),
				body(-26, -6, -16, -0.3, 0.06),
				feet(0.55, -0.48, 0.24)
			),
		}, { stretch = 0.2 }),
		-- wound up behind the back, brought over the top
		action(0.8, 0.05, 0.3, {
			key(
				0,
				"in",
				R(-6, 74, 1.4, -24, 158, 0),
				both(0.32, 0.6),
				body(-30, 14, -14, 0.04, -0.12),
				feet(0.4, -0.55, 0.24, 0.1)
			),
			key(
				0.1,
				"in",
				R(2, 60, 1.6, -10, 104, 0),
				both(0.4, 0.5),
				body(-10, -2, -4, -0.14, 0.18),
				feet(0.85, -0.6, 0.24, 0.25)
			),
			key(
				0.2,
				"out",
				R(22, -36, 1.6, 6, -24, 0),
				both(0.6, 0.2),
				body(12, -40, 6, -0.74, 0.42),
				feet(1.08, -0.88, 0.28)
			),
			key(
				0.42,
				"linear",
				R(22, -39, 1.56, 6, -28, 0),
				both(0.6, 0.2),
				body(12, -41, 6, -0.76, 0.42),
				feet(1.08, -0.88, 0.28)
			),
			key(
				0.8,
				"inout",
				R(26, -36, 1.08, 46, 30, 0),
				both(1.02),
				body(-20, -7, -14, -0.3, 0.05),
				feet(0.5, -0.45, 0.24)
			),
		}, { stretch = 0.2 }),
	},
	hold = {
		from = join(
			R(-30, 14, 1.15, -60, 80, 20),
			both(0.7, 0.4),
			body(-36, 2, -18, -0.32, -0.05),
			feet(0.55, -0.55, 0.24)
		),
		to = join(
			R(-10, 74, 1.4, -26, 158, 10),
			both(0.32, 0.6),
			body(-44, 16, -22, -0.36, -0.22),
			feet(0.7, -0.75, 0.26)
		),
		shake = 1.3,
	},
	signature = {
		-- the head points where the beam goes, the body leans against it
		Beam = action(2, 0.12, 0.3, {
			key(
				0,
				"out",
				R(-10, -30, 1.1, 2, 40),
				both(0.95, 0.3),
				body(-30, 4, -18, -0.3, -0.2),
				feet(0.7, -0.7, 0.28)
			),
			key(
				0.18,
				"out",
				R(24, -16, 1.35, 0, 2),
				both(0.95, 0.4),
				body(-30, -14, -18, -0.5, 0.16),
				feet(0.95, -0.95, 0.3)
			),
			key(
				2,
				"linear",
				R(24, -16, 1.28, 0, 2),
				both(0.95, 0.4),
				body(-32, -12, -18, -0.5, 0.06),
				feet(0.95, -0.95, 0.3)
			),
		}, { loop = { 0.18, 2 } }),
	},
}

-- Wand: a fencer's side stance, the wrist does the work. Three different flicks in turn. --------------------

local WAND_FEET = feet(-0.3, 0.42, 0.1)
local WAND_CAST = body(28, -8, 16, -0.24, 0.16)
local WAND: Set = {
	idle = join(R(20, -34, 1.12, 12, 52), L(146, -46, 1.15, 120, 10), body(24, 0, 20, -0.14), WAND_FEET),
	run = join(R(8, -34, 1.1, 6, 58), { RR = 0 }),
	runWeight = 0.6,
	combo = {
		action(0.46, 0.04, 0.2, {
			key(
				0,
				"in",
				R(-24, 30, 1.05, -30, 112),
				L(150, -36, 1.2, 120, 10),
				body(4, 4, 6, -0.16, -0.06),
				WAND_FEET
			),
			key(
				0.09,
				"snap",
				R(12, 4, 1.72, 2, 6),
				L(140, -24, 1.4, 120, 10),
				WAND_CAST,
				feet(-0.5, 0.78, 0.1)
			),
			key(
				0.22,
				"linear",
				R(12, 2, 1.68, 2, 0),
				L(140, -26, 1.4, 120, 10),
				WAND_CAST,
				feet(-0.5, 0.78, 0.1)
			),
			key(
				0.46,
				"inout",
				R(18, -28, 1.2, 10, 42),
				L(146, -44, 1.15, 120, 10),
				body(24, -2, 18, -0.16),
				WAND_FEET
			),
		}, { stretch = 0.09 }),
		action(0.46, 0.04, 0.2, {
			key(
				0,
				"in",
				R(60, 4, 0.95, 88, 34),
				L(140, -36, 1.2, 120, 10),
				body(48, 0, 26, -0.18, 0),
				WAND_FEET
			),
			key(
				0.09,
				"snap",
				R(-14, 6, 1.72, -4, 6),
				L(120, -20, 1.45, 100, 10),
				body(8, -8, 8, -0.24, 0.16),
				feet(-0.5, 0.78, 0.1)
			),
			key(
				0.22,
				"linear",
				R(-18, 5, 1.68, -10, 2),
				L(120, -22, 1.45, 100, 10),
				body(6, -8, 7, -0.24, 0.16),
				feet(-0.5, 0.78, 0.1)
			),
			key(
				0.46,
				"inout",
				R(14, -28, 1.2, 8, 44),
				L(146, -44, 1.15, 120, 10),
				body(22, -2, 18, -0.16),
				WAND_FEET
			),
		}, { stretch = 0.09 }),
		action(0.46, 0.04, 0.2, {
			key(
				0,
				"in",
				R(10, -62, 1.2, 4, -34),
				L(146, -40, 1.15, 120, 10),
				body(20, -8, 14, -0.3, -0.02),
				WAND_FEET
			),
			key(
				0.09,
				"snap",
				R(10, 22, 1.72, 0, 32),
				L(134, -30, 1.4, 120, 10),
				body(26, 2, 16, -0.14, 0.14),
				feet(-0.45, 0.7, 0.1)
			),
			key(
				0.22,
				"linear",
				R(10, 26, 1.68, 0, 40),
				L(134, -30, 1.4, 120, 10),
				body(26, 3, 16, -0.13, 0.14),
				feet(-0.45, 0.7, 0.1)
			),
			key(
				0.46,
				"inout",
				R(18, -28, 1.2, 10, 48),
				L(146, -44, 1.15, 120, 10),
				body(24, -1, 18, -0.16),
				WAND_FEET
			),
		}, { stretch = 0.09 }),
	},
	signature = {},
}
-- a circle drawn overhead, then thrown down at the marked place
WAND.signature.Burst = action(0.78, 0.06, 0.26, {
	key(
		0,
		"inout",
		R(-30, 48, 1.4, -40, 100),
		L(40, -10, 1.3, 20, 60),
		body(-6, 6, 0, -0.12, -0.05),
		feet(0.15, -0.3, 0.16)
	),
	key(
		0.14,
		"linear",
		R(20, 78, 1.6, 40, 120),
		L(30, 10, 1.4, 10, 80),
		body(6, 10, 4, -0.02),
		feet(0.15, -0.3, 0.16)
	),
	key(
		0.26,
		"in",
		R(-24, 66, 1.6, -20, 140),
		L(20, 20, 1.5, 10, 80),
		body(-14, 12, -4, 0, -0.1),
		feet(0.15, -0.3, 0.16)
	),
	key(
		0.36,
		"out",
		R(16, -14, 1.72, 6, -28),
		L(110, -24, 1.45, 90, 10),
		body(26, -22, 12, -0.4, 0.26),
		feet(0.7, -0.6, 0.18)
	),
	key(
		0.52,
		"linear",
		R(16, -18, 1.68, 6, -34),
		L(112, -26, 1.45, 90, 10),
		body(28, -22, 13, -0.42, 0.26),
		feet(0.7, -0.6, 0.18)
	),
	key(
		0.78,
		"inout",
		R(18, -30, 1.2, 10, 48),
		L(146, -44, 1.15, 120, 10),
		body(22, -2, 16, -0.16),
		WAND_FEET
	),
})
-- a slow scoop, blown off the open hand
WAND.signature.Cloud = action(0.84, 0.06, 0.28, {
	key(
		0,
		"inout",
		R(30, -58, 1.3, 40, -40),
		L(-10, -50, 1.2, 0, 10),
		body(20, -14, 10, -0.4, 0.05),
		feet(0.3, -0.4, 0.2)
	),
	key(
		0.24,
		"out",
		R(24, -8, 1.05, 20, 60),
		L(-24, -12, 1.05, -10, 60),
		body(4, 8, 2, -0.14, -0.1),
		feet(0.3, -0.4, 0.2)
	),
	key(
		0.36,
		"snap",
		R(16, 6, 1.72, 0, 20),
		L(-16, 4, 1.72, 0, 84),
		body(0, -16, 0, -0.32, 0.26),
		feet(0.75, -0.6, 0.2)
	),
	key(
		0.56,
		"linear",
		R(16, 8, 1.68, 0, 24),
		L(-16, 6, 1.68, 0, 84),
		body(0, -15, 0, -0.32, 0.25),
		feet(0.75, -0.6, 0.2)
	),
	key(0.84, "inout", R(18, -30, 1.2, 10, 48), L(100, -44, 1.2, 90, 10), body(20, -2, 14, -0.16), WAND_FEET),
})
-- called down from the sky: arm up, held, pulled down
WAND.signature.Rain = action(1.05, 0.08, 0.3, {
	key(
		0,
		"inout",
		R(10, -20, 1.1, 6, 70),
		L(-10, -20, 1.1, 0, 70),
		body(0, -6, 0, -0.3),
		feet(0.2, -0.3, 0.18)
	),
	key(
		0.22,
		"out",
		R(-8, 86, 1.78, 0, 94),
		L(74, 24, 1.6, 60, 80),
		body(-4, 14, 0, 0.06, -0.06),
		feet(0.2, -0.3, 0.16)
	),
	key(
		0.62,
		"in",
		R(-10, 88, 1.78, 0, 100),
		L(78, 30, 1.6, 60, 80),
		body(-6, 16, 0, 0.07, -0.08),
		feet(0.2, -0.3, 0.16)
	),
	key(
		0.76,
		"out",
		R(14, -24, 1.7, 4, -36),
		L(100, -30, 1.5, 80, 10),
		body(18, -26, 8, -0.46, 0.24),
		feet(0.6, -0.6, 0.2)
	),
	key(
		1.05,
		"inout",
		R(18, -30, 1.2, 10, 48),
		L(146, -44, 1.15, 120, 10),
		body(22, -2, 16, -0.16),
		WAND_FEET
	),
})

-- Staff: stands beside you like a walking staff; casts with the staff and the open left hand. ---------------

local STAFF: Set = {
	idle = join(
		R(-32, -30, 1.3, 0, 92),
		L(14, -78, 1.76, 0, 8),
		body(-4, 0, -4, -0.1),
		feet(0.14, -0.14, 0.14)
	),
	run = join(R(-26, -46, 1.2, 0, 34), { cP = -2 }),
	runWeight = 0.85,
	combo = {
		-- pushed out from the shoulder, palm behind it
		action(0.74, 0.06, 0.28, {
			key(
				0,
				"in",
				R(-60, -8, 1.05, -8, 84),
				L(-24, -14, 0.95, 0, 80),
				body(-34, 6, -16, -0.2, -0.16),
				feet(0.35, -0.5, 0.18)
			),
			key(
				0.12,
				"snap",
				R(16, 2, 1.7, 0, 58),
				L(-14, 0, 1.72, 0, 88),
				body(18, -16, 8, -0.36, 0.3),
				feet(0.85, -0.65, 0.18)
			),
			key(
				0.34,
				"linear",
				R(16, 0, 1.66, 0, 54),
				L(-14, -2, 1.68, 0, 88),
				body(18, -15, 8, -0.36, 0.28),
				feet(0.85, -0.65, 0.18)
			),
			key(
				0.74,
				"inout",
				R(-26, -28, 1.3, 0, 88),
				L(14, -74, 1.7, 0, 10),
				body(-4, -2, -4, -0.14),
				feet(0.3, -0.25, 0.15)
			),
		}, { stretch = 0.12 }),
		-- swung over like a sling
		action(0.74, 0.06, 0.28, {
			key(
				0,
				"in",
				R(-50, 40, 1.3, -30, 132),
				L(6, 10, 1.4, 0, 86),
				body(-26, 14, -12, -0.08, -0.16),
				feet(0.35, -0.5, 0.18)
			),
			key(
				0.12,
				"out",
				R(10, 6, 1.72, 0, 26),
				L(96, -24, 1.4, 70, 10),
				body(22, -22, 10, -0.4, 0.3),
				feet(0.85, -0.65, 0.18)
			),
			key(
				0.34,
				"linear",
				R(12, 0, 1.68, 0, 16),
				L(100, -28, 1.4, 70, 10),
				body(24, -22, 11, -0.4, 0.29),
				feet(0.85, -0.65, 0.18)
			),
			key(
				0.74,
				"inout",
				R(-26, -28, 1.3, 0, 86),
				L(16, -72, 1.7, 0, 10),
				body(-4, -2, -4, -0.14),
				feet(0.3, -0.25, 0.15)
			),
		}, { stretch = 0.12 }),
	},
	signature = {
		-- planted: the butt meets the ground and the grove answers
		Bloom = action(1, 0.08, 0.32, {
			key(
				0,
				"in",
				R(-4, 26, 1.2, 0, 90),
				L(-30, 26, 1.2, 0, 90),
				body(0, 10, 0, 0.04),
				feet(0.1, -0.2, 0.18)
			),
			key(
				0.2,
				"in",
				R(-2, 34, 1.3, 0, 90),
				L(-30, 34, 1.3, 0, 90),
				body(0, 13, 0, 0.06),
				feet(0.1, -0.2, 0.18)
			),
			key(
				0.32,
				"out",
				R(4, -34, 1.2, 0, 90),
				L(-34, -34, 1.2, 0, 90),
				body(0, -16, 0, -0.5),
				feet(0.25, -0.35, 0.24)
			),
			key(
				0.44,
				"out",
				R(4, -34, 1.2, 0, 90),
				L(70, -20, 1.6, 70, 40),
				body(0, -8, 0, -0.44),
				feet(0.25, -0.35, 0.24)
			),
			key(
				0.7,
				"linear",
				R(4, -33, 1.2, 0, 90),
				L(84, 6, 1.65, 70, 60),
				body(0, -2, 0, -0.36),
				feet(0.25, -0.35, 0.24)
			),
			key(
				1,
				"inout",
				R(-32, -30, 1.3, 0, 92),
				L(14, -78, 1.76, 0, 8),
				body(-4, 0, -4, -0.1),
				feet(0.14, -0.14, 0.14)
			),
		}),
		-- the moon is drawn in with both arms
		Vortex = action(1, 0.08, 0.32, {
			key(
				0,
				"inout",
				R(-20, 40, 1.5, -10, 100),
				L(20, 40, 1.5, 10, 90),
				body(0, 12, 0, 0.02, -0.1),
				feet(0.2, -0.35, 0.2)
			),
			key(
				0.24,
				"in",
				R(-30, 48, 1.65, -20, 110),
				L(30, 48, 1.65, 20, 90),
				body(0, 15, 0, 0.04, -0.12),
				feet(0.2, -0.35, 0.2)
			),
			key(
				0.38,
				"out",
				R(12, 0, 1.72, 0, 40),
				L(-12, 0, 1.72, 0, 84),
				body(0, -20, 0, -0.42, 0.3),
				feet(0.8, -0.65, 0.22)
			),
			key(
				0.72,
				"inout",
				R(20, -18, 1.02, 10, 66),
				L(-20, -18, 1.02, -10, 70),
				body(0, 2, 0, -0.3, -0.1),
				feet(0.6, -0.6, 0.22)
			),
			key(
				1,
				"inout",
				R(-32, -30, 1.3, 0, 92),
				L(14, -78, 1.76, 0, 8),
				body(-4, 0, -4, -0.1),
				feet(0.14, -0.14, 0.14)
			),
		}),
		-- the little sun is lifted with both hands and pushed off
		Orb = action(1.05, 0.08, 0.32, {
			key(
				0,
				"inout",
				R(-10, -10, 1.2, 0, 90),
				L(-14, -20, 1.2, 0, 80),
				body(0, -4, 0, -0.3),
				feet(0.25, -0.35, 0.2)
			),
			key(
				0.28,
				"out",
				R(-12, 84, 1.75, 0, 96),
				L(10, 78, 1.6, 0, 100),
				body(0, 18, 0, 0.08, -0.12),
				feet(0.25, -0.4, 0.2)
			),
			key(
				0.44,
				"in",
				R(-14, 82, 1.7, 0, 108),
				L(10, 76, 1.6, 0, 100),
				body(-6, 22, -2, 0.08, -0.18),
				feet(0.25, -0.45, 0.2)
			),
			key(
				0.58,
				"snap",
				R(14, 4, 1.72, 0, 34),
				L(-14, 4, 1.72, 0, 86),
				body(0, -24, 0, -0.46, 0.34),
				feet(0.95, -0.7, 0.22)
			),
			key(
				0.8,
				"linear",
				R(14, 3, 1.68, 0, 32),
				L(-14, 3, 1.68, 0, 86),
				body(0, -23, 0, -0.46, 0.33),
				feet(0.95, -0.7, 0.22)
			),
			key(
				1.05,
				"inout",
				R(-28, -30, 1.3, 0, 90),
				L(14, -78, 1.76, 0, 8),
				body(-4, -2, -4, -0.14),
				feet(0.3, -0.25, 0.15)
			),
		}),
	},
}

-- Bows: the body turns side-on, the bow arm stays out, the string hand comes back along the right side of the face.
-- Bow, arrow and hand lie in one line on that side (BOW_LINE), clear of chest and head. -----------------------
-- Sg = 1 keeps the right hand on the string, Sd says how far behind the bow's grip that is.

local BOW_FEET = feet(0.62, -0.55, 0.12)
-- `cant` tips the bow over like a hunter's, `drawn` = studs from grip to string
local function bowPose(drawn: number, cant: number, lean: number, low: number): Pose
	-- the chest opens as he draws: that keeps the right shoulder beside the head when the hand is still far ahead
	local open = math.clamp((drawn - 0.7) / 1.4, 0, 1)
	local function by(ready: number, full: number): number
		return ready + (full - ready) * open
	end
	return join(
		{ Lx = by(1.85, 1.32), Ly = 0.02, Lz = by(0.66, 0.92), LW = 0, LP = 90, LR = 0, Lc = cant, Lk = 0.3 },
		{ Rx = 0.7, Ry = 0.04, Rz = 1.44, RW = 24, RP = 84, RR = 0, Rk = by(0.45, 1), Sg = 1, Sd = drawn },
		{
			cYaw = by(-53, -78),
			cP = 0,
			nYaw = 4,
			nP = 0,
			cR = -lean,
			hipYaw = by(-40, -52),
			hipP = 0,
			hipY = low,
			hipZ = -0.04,
		},
		BOW_FEET,
		{ LfYaw = -12, RfYaw = -74 }
	)
end
local function bowOut(back: number, cant: number, lean: number, low: number): Pose
	local p = bowPose(2.4, cant, lean, low)
	-- the hand flies back past the ear, the bow arm gives a little
	return join(p, {
		Sg = 0,
		Rx = 0.76 + back * 0.3,
		Ry = 0.1,
		Rz = 1.44 - back * 1.25,
		RW = 40,
		RP = 92,
		Ly = 0.08,
		Lz = 1,
	})
end
local function bowSet(rest: number, draw: number, cant: number, slow: number): Set
	local idleL = L(14, -72, 1.72, 6, 22, 12)
	local lean = if slow > 1 then 5 else 2
	local low = if slow > 1 then -0.32 else -0.2
	local full = bowPose(rest + draw, cant, lean, low)
	local ready = bowPose(rest, cant, 0, low + 0.06)
	return {
		idle = join(idleL, R(-16, -78, 1.74, 0, 8), body(-14, 0, -12, -0.12), feet(0.28, -0.28, 0.14)),
		run = join(L(-6, -66, 1.68, -6, 12, 20), { cP = -2 }),
		runWeight = 0.7,
		combo = {
			-- released at 0: string and arrow go, the hand follows through, then the bow comes down
			action(0.52 * slow, 0, 0.24 * slow, {
				key(0, "linear", join(full, { Sg = 0, Rx = 0.7, Ry = 0.05, Rz = 1.4 })),
				key(0.07, "out", bowOut(0.55, cant, lean + 3, low)),
				key(0.24 * slow, "linear", bowOut(0.62, cant - 6, lean + 2, low)),
				key(
					0.52 * slow,
					"inout",
					join(idleL, R(-24, -62, 1.6, 0, 16), body(-30, 0, -22, -0.15), feet(0.45, -0.4, 0.14))
				),
			}),
			-- another player's shot: the draw wasn't seen, so it is shown quickly first
			action(0.68 * slow, 0.05, 0.24 * slow, {
				key(0, "inout", ready),
				key(0.13, "out", full),
				key(0.17, "linear", join(full, { Sg = 0, Rx = 0.7, Ry = 0.05, Rz = 1.4 })),
				key(0.25, "out", bowOut(0.55, cant, lean + 3, low)),
				key(0.42 * slow, "linear", bowOut(0.62, cant - 6, lean + 2, low)),
				key(
					0.68 * slow,
					"inout",
					join(idleL, R(-24, -62, 1.6, 0, 16), body(-30, 0, -22, -0.15), feet(0.45, -0.4, 0.14))
				),
			}),
		},
		hold = { from = ready, to = full, shake = if slow > 1 then 1.2 else 0.7 },
		signature = {
			-- a quick, deep draw from the hip: the ability leaves at once, so the draw is short
			Pierce = action(0.8, 0.03, 0.3, {
				key(0, "out", bowPose(rest + draw * 0.75, cant, lean, low)),
				key(0.07, "linear", join(full, { hipY = -0.42 })),
				key(0.1, "out", join(bowOut(0.7, cant, lean + 4, -0.4), { LfZ = 0.8, RfZ = -0.8 })),
				key(0.45, "linear", join(bowOut(0.72, cant - 6, lean + 3, -0.38), { LfZ = 0.8, RfZ = -0.8 })),
				key(
					0.8,
					"inout",
					join(idleL, R(-24, -62, 1.6, 0, 16), body(-30, 0, -22, -0.15), feet(0.45, -0.4, 0.14))
				),
			}),
			-- kissed string, held high: a slow, singing gesture
			Echo = action(0.95, 0.08, 0.3, {
				key(0, "inout", bowPose(rest, cant, 0, -0.2)),
				key(0.3, "out", join(bowPose(rest + draw * 0.9, cant, 8, -0.1), { aim = 42 })),
				key(0.5, "linear", join(bowPose(rest + draw, cant, 9, -0.1), { aim = 46 })),
				key(0.56, "out", join(bowOut(0.6, cant, 9, -0.12), { aim = 46 })),
				key(
					0.95,
					"inout",
					join(
						idleL,
						R(-16, -76, 1.74, 0, 8),
						body(-16, 0, -14, -0.13),
						feet(0.3, -0.3, 0.14),
						{ aim = 0 }
					)
				),
			}),
			-- straight up: knees down, back arched
			Skystrike = action(1.05, 0.04, 0.34, {
				key(0, "out", join(bowPose(rest + draw * 0.7, 0, 12, -0.4), { aim = 30 })),
				key(0.1, "linear", join(bowPose(rest + draw, 0, 22, -0.5), { aim = 56, nP = 30 })),
				key(0.14, "out", join(bowOut(0.7, 0, 24, -0.46), { aim = 58, nP = 34 })),
				key(0.62, "linear", join(bowOut(0.72, 0, 22, -0.4), { aim = 54, nP = 34 })),
				key(
					1.05,
					"inout",
					join(
						idleL,
						R(-24, -62, 1.6, 0, 16),
						body(-30, 0, -22, -0.15),
						feet(0.45, -0.4, 0.14),
						{ aim = 0, nP = 0 }
					)
				),
			}),
		},
		string = { rest = rest, draw = draw },
	}
end
local BOW = bowSet(0.6, 1.75, 16, 1)
local GREATBOW = bowSet(0.8, 1.65, 4, 1.35)
for _, set in { BOW, GREATBOW } do
	set.signature.Chain = set.signature.Pierce
	set.signature.Plant = set.signature.Pierce
end

-- Crossbow: shouldered, sighted, a trigger pull. Between bursts the left hand works the lever. ---------------
-- (its barrel runs along the edge direction of the hand: P 90 points it straight ahead)

local function crossbow(kick: number, extra: Pose?): Pose
	return join(
		{
			Rx = -0.8,
			Ry = 0.06 + kick * 0.1,
			Rz = 0.86 - kick * 0.24,
			RW = 0,
			RP = 90 + kick * 7,
			RR = 0,
			Rk = 0.85,
		},
		{ Lg = 1, Lgd = 0.12, Lge = 0.92, Lk = 0.15 },
		body(-24, -7 + kick * 5, -20, -0.24, 0.08 - kick * 0.05),
		{ nYaw = -4, nP = -4, nR = -7 },
		feet(0.58, -0.52, 0.16),
		extra or {}
	)
end
local CROSS_LOW = join(
	R(26, -46, 1.02, 34, 52, 0),
	{ Lg = 1, Lgd = 0.12, Lge = 0.9, Lk = 0.1 },
	body(-16, -3, -14, -0.16),
	feet(0.32, -0.3, 0.16)
)
local function burst(len: number, shots: number, gap: number, reload: boolean): Action
	local keys = { key(0, "linear", crossbow(0)) }
	for n = 0, shots - 1 do
		local t = n * gap
		table.insert(keys, key(t + 0.025, "out", crossbow(1)))
		table.insert(keys, key(t + gap * 0.92, "inout", crossbow(0.12)))
	end
	local done = shots * gap
	if reload then
		-- tipped up, string pulled home, back to the shoulder
		local tip: Pose = join(
			R(16, -34, 1.02, 14, 118, 0),
			body(-10, -8, -8, -0.24),
			{ nP = -14, nYaw = 8, nR = 0, Lk = 0.4 },
			feet(0.5, -0.45, 0.16)
		)
		table.insert(keys, key(done + 0.14, "inout", tip, { Lg = 1, Lgd = 0.1, Lge = 1.05 }))
		table.insert(keys, key(done + 0.34, "inout", tip, { Lg = 1, Lgd = 0.14, Lge = 0.12, RP = 112 }))
		table.insert(keys, key(done + 0.48, "inout", crossbow(0, { Rz = 0.8 })))
	end
	table.insert(keys, key(len, "inout", if reload then crossbow(0) else CROSS_LOW))
	return action(len, 0.035, 0.24, keys)
end
local CROSSBOW: Set = {
	idle = CROSS_LOW,
	run = join(R(30, -42, 1, 52, 44, 0), { Lg = 1, Lgd = 0.12, Lge = 0.85, cP = -2 }),
	runWeight = 0.92,
	combo = { burst(1, 3, 0.11, true) },
	signature = {
		Volley = burst(0.7, 1, 0.16, false),
		Swarm = burst(1, 6, 0.1, false),
	},
}

-- Skull: carried on the palm like a lamp; shown, swept and lifted. -----------------------------------------
-- (P 90 = upright, facing ahead)

local SKULL_FEET = feet(0.22, -0.24, 0.14)
local SKULL: Set = {
	idle = join(
		R(24, -26, 1.12, 6, 90),
		L(70, -48, 1.3, 40, 40),
		body(-10, 1, -8, -0.12),
		SKULL_FEET,
		{ Rk = 0.05 }
	),
	run = join(R(18, -30, 1.1, 0, 82), { cP = -2 }),
	runWeight = 0.85,
	combo = {
		action(0.5, 0.045, 0.22, {
			key(
				0,
				"in",
				R(-30, -14, 0.9, -10, 96),
				L(-10, -6, 1.3, 0, 84),
				body(-26, 5, -12, -0.16, -0.1),
				feet(0.3, -0.35, 0.16)
			),
			key(
				0.1,
				"snap",
				R(14, 4, 1.7, 0, 78),
				L(110, -26, 1.35, 90, 20),
				body(22, -14, 10, -0.28, 0.22),
				feet(0.68, -0.5, 0.16)
			),
			key(
				0.24,
				"linear",
				R(14, 5, 1.67, 0, 78),
				L(112, -26, 1.35, 90, 20),
				body(22, -13, 10, -0.28, 0.21),
				feet(0.68, -0.5, 0.16)
			),
			key(
				0.5,
				"inout",
				R(22, -24, 1.15, 6, 90),
				L(74, -46, 1.3, 40, 40),
				body(-8, 0, -6, -0.13),
				SKULL_FEET
			),
		}, { stretch = 0.1 }),
		-- the free hand points, the skull stares after it
		action(0.5, 0.045, 0.22, {
			key(
				0,
				"in",
				R(30, 0, 1.05, 20, 96),
				L(60, 10, 1, 40, 90),
				body(18, 5, 8, -0.14, -0.08),
				feet(0.3, -0.35, 0.16)
			),
			key(
				0.1,
				"snap",
				R(-14, 14, 1.4, -8, 84),
				L(-22, 4, 1.74, 0, 88),
				body(-22, -11, -10, -0.26, 0.2),
				feet(0.66, -0.5, 0.16)
			),
			key(
				0.24,
				"linear",
				R(-14, 15, 1.38, -8, 84),
				L(-22, 5, 1.7, 0, 88),
				body(-22, -10, -10, -0.26, 0.19),
				feet(0.66, -0.5, 0.16)
			),
			key(
				0.5,
				"inout",
				R(22, -24, 1.15, 6, 90),
				L(74, -46, 1.3, 40, 40),
				body(-8, 0, -6, -0.13),
				SKULL_FEET
			),
		}, { stretch = 0.1 }),
	},
	signature = {
		Rally = action(1.15, 0.08, 0.34, {
			key(
				0,
				"inout",
				R(26, -48, 1.05, 10, 76),
				L(-26, -48, 1.05, -10, 60),
				body(0, -16, 0, -0.44, 0.02),
				feet(0.2, -0.25, 0.2)
			),
			key(
				0.26,
				"out",
				R(-2, 84, 1.76, 0, 100),
				L(66, 34, 1.7, 60, 90),
				body(0, 16, 0, 0.08, -0.06),
				feet(0.2, -0.3, 0.22)
			),
			key(
				0.82,
				"linear",
				R(-4, 86, 1.76, 0, 102),
				L(74, 44, 1.7, 60, 90),
				body(0, 18, 0, 0.09, -0.08),
				feet(0.2, -0.3, 0.22)
			),
			key(
				1.15,
				"inout",
				R(24, -24, 1.15, 6, 90),
				L(74, -46, 1.3, 40, 40),
				body(-8, 0, -6, -0.12),
				SKULL_FEET
			),
		}),
	},
}

WeaponSets.Sets = {
	sword = SWORD,
	dagger = DAGGER,
	axe = AXE,
	mace = MACE,
	greatsword = GREAT,
	warstaff = WAR,
	wand = WAND,
	staff = STAFF,
	bow = BOW,
	greatbow = GREATBOW,
	crossbow = CROSSBOW,
	skull = SKULL,
} :: { [string]: Set }

-- Reading --------------------------------------------------------------------------------------------------

-- Hands written as az/el/r become x/y/z, so they can be mixed with any other pose.
local function place(p: Pose)
	for _, s in { "R", "L" } do
		local az, el, r = p[s .. "a"], p[s .. "e"], p[s .. "r"]
		if az and el and r then
			local a, e = math.rad(az), math.rad(el)
			p[s .. "x"] = -math.sin(a) * math.cos(e) * r
			p[s .. "y"] = math.sin(e) * r
			p[s .. "z"] = math.cos(a) * math.cos(e) * r
			p[s .. "a"], p[s .. "e"], p[s .. "r"] = nil, nil, nil
		end
	end
end
WeaponSets.place = place

-- The pose of an action `t` seconds in, written to `out`.
function WeaponSets.sample(a: Action, t: number, out: Pose): Pose
	table.clear(out)
	local keys = a.keys
	local from = keys[1]
	local to = from
	for n = 2, #keys do
		to = keys[n]
		if t <= to.t then
			break
		end
		from = to
	end
	local k = if to.t > from.t
		then Pose.ease(to.ease, math.clamp((t - from.t) / (to.t - from.t), 0, 1))
		else 1
	for name, v in from.pose do
		out[name] = v
	end
	for name, v in to.pose do
		local b = from.pose[name]
		out[name] = if b then b + (v - b) * k else v
	end
	place(out)
	return out
end

-- Poses that are read as they are (idle, run, hold) are converted once.
local done: { [any]: boolean } = {}
for _, set in WeaponSets.Sets do
	for _, p in { set.idle, set.run } do
		if not done[p] then
			done[p] = true
			place(p)
		end
	end
	if set.hold and not done[set.hold] then
		done[set.hold] = true
		place(set.hold.from)
		place(set.hold.to)
	end
end

return WeaponSets
