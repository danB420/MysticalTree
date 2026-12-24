--!strict
-- Turns a player pose into joint rotations for any R15 body. Hands and feet are given as places to reach, not as
-- joint angles: the arms and legs are solved to get there, round chest and head, with wrists that bend no further
-- than wrists do (the weapon turns in the fist instead: out.Grip). So both hands really meet on a two-handed grip, the
-- drawing hand really holds the string, and feet stay where they were put while the body moves over them.
--
-- Pose keys (studs for a standard body, scaled to the real one; degrees). Axes of the character: x right, y up,
-- z FORWARD. Yaw + turns left, pitch + leans back / tilts up, roll + tips over to the left.
--   hipX hipY hipZ hipP hipYaw hipR   hips, offset from standing
--   cP cYaw cR                        chest, relative to where the character faces (not to the hips)
--   nP nYaw nR                        head, likewise
--   Lf / Rf + X Y Z P Yaw             feet: offset from standing, toe pitch, turn
--   R / L + x y z                     grip point of a hand, relative to where the arm hangs from
--   R / L + W P R                     hand: yaw and pitch of what it holds (blade, shaft), roll + turns the edge left
--   Lc                                cant: tips a bow over to the right, round the arrow
--   Rk Lk                             elbow lift: 0 hangs down, 1 points out to the side, > 1 up
--   Lg Lgd Lge                        weight of the left hand holding the right hand's weapon, how far along the
--                                     shaft (Lgd) and towards the edge (Lge, along a crossbow's barrel)
--   Sg Sd                             weight of the right hand on the bow's string, studs from the bow's grip to it
--   LH                                set = the weapon is in the left hand (bows)
--   Fr                                1 = the leading hand holds nothing (the weapon is on the back)
--   aim                               tilts both arms and what they hold up or down
--   face                              turns chest, head and arms (the hips half as far) out of the way the legs go
--   turn                              the whole body, round its own axis

local Pose = require(script.Parent.Pose)

type Pose = Pose.Pose

export type Dims = {
	rootJoint: Vector3, -- in the HumanoidRootPart
	ltRoot: Vector3, -- lower torso: root, waist and hip attachments
	ltWaist: Vector3,
	hip: { Vector3 }, -- left, right
	utWaist: Vector3,
	neck: Vector3,
	shoulder: { Vector3 },
	upperArm: { Vector3 }, -- shoulder -> elbow
	foreArm: { Vector3 }, -- elbow -> wrist
	handGrip: { Vector3 }, -- wrist -> grip point
	upperLeg: { Vector3 },
	lowerLeg: { Vector3 },
	ankle: number, -- height of the ankle over the sole
	footLength: number,
	sole: number, -- height of the sole in the HumanoidRootPart (negative)
	armScale: number, -- of the whole arm down to the grip
	legScale: number,
	torso: Vector3, -- half the size of the chest and of the head, for keeping the arms out of them
	head: Vector3,
	headUp: number, -- middle of the head over the neck joint
}

export type Transforms = { [string]: CFrame }

local rad, lerp = math.rad, Pose.lerp
local v3 = Vector3.new

local PlayerRig = {}

PlayerRig.Standard = {
	rootJoint = v3(0, -1, 0),
	ltRoot = v3(0, -0.2, 0),
	ltWaist = v3(0, 0.2, 0),
	hip = { v3(-0.5, -0.2, 0), v3(0.5, -0.2, 0) },
	utWaist = v3(0, -0.8, 0),
	neck = v3(0, 0.8, 0),
	shoulder = { v3(-1, 0.563, 0), v3(1, 0.563, 0) },
	upperArm = { v3(-0.5, -0.728, 0), v3(0.5, -0.728, 0) },
	foreArm = { v3(0, -0.76, 0), v3(0, -0.76, 0) },
	handGrip = { v3(0, -0.325, 0), v3(0, -0.325, 0) },
	upperLeg = { v3(0, -0.822, 0), v3(0, -0.822, 0) },
	lowerLeg = { v3(0, -0.926, 0), v3(0, -0.926, 0) },
	ankle = 0.252,
	footLength = 1,
	sole = -3,
	armScale = 1,
	legScale = 1,
	torso = v3(1, 0.8, 0.5),
	head = v3(0.6, 0.6, 0.6),
	headUp = 0.6,
} :: Dims

local REACH = v3(0.5, -0.728, 0).Magnitude + 0.76 + 0.325
local LEG = 0.822 + 0.926

-- Reads the proportions of a real character from its rig attachments. nil while parts are still missing.
function PlayerRig.measure(char: Instance): Dims?
	local function at(part: string, name: string): Vector3?
		local p = char:FindFirstChild(part)
		local a = p and p:FindFirstChild(name)
		return if a and a:IsA("Attachment") then a.Position else nil
	end
	local rootJoint, ltRoot =
		at("HumanoidRootPart", "RootRigAttachment"), at("LowerTorso", "RootRigAttachment")
	local ltWaist, utWaist = at("LowerTorso", "WaistRigAttachment"), at("UpperTorso", "WaistRigAttachment")
	local neck = at("UpperTorso", "NeckRigAttachment")
	if not (rootJoint and ltRoot and ltWaist and utWaist and neck) then
		return nil
	end
	local hip, shoulder, upperArm, foreArm, handGrip, upperLeg, lowerLeg = {}, {}, {}, {}, {}, {}, {}
	local ankle, footLength = 0.25, 1
	for i, side in { "Left", "Right" } do
		local h, uh =
			at("LowerTorso", `{side}HipRigAttachment`), at(`{side}UpperLeg`, `{side}HipRigAttachment`)
		local uk, lk =
			at(`{side}UpperLeg`, `{side}KneeRigAttachment`), at(`{side}LowerLeg`, `{side}KneeRigAttachment`)
		local la, fa =
			at(`{side}LowerLeg`, `{side}AnkleRigAttachment`), at(`{side}Foot`, `{side}AnkleRigAttachment`)
		local s, us =
			at("UpperTorso", `{side}ShoulderRigAttachment`),
			at(`{side}UpperArm`, `{side}ShoulderRigAttachment`)
		local ue, le =
			at(`{side}UpperArm`, `{side}ElbowRigAttachment`), at(`{side}LowerArm`, `{side}ElbowRigAttachment`)
		local lw, hw =
			at(`{side}LowerArm`, `{side}WristRigAttachment`), at(`{side}Hand`, `{side}WristRigAttachment`)
		local foot = char:FindFirstChild(`{side}Foot`)
		if not (h and uh and uk and lk and la and fa and s and us and ue and le and lw and hw and foot) then
			return nil
		end
		hip[i], shoulder[i] = h, s
		upperArm[i], foreArm[i] = ue - us, lw - le
		handGrip[i] = v3(0, -0.2, 0) - hw -- where Systems/Weapons welds the grip
		upperLeg[i], lowerLeg[i] = uk - uh, la - lk
		local size = (foot :: BasePart).Size
		ankle, footLength = fa.Y + size.Y / 2, size.Z
	end
	local torso = char:FindFirstChild("UpperTorso") :: BasePart
	local head = char:FindFirstChild("Head")
	local headNeck = at("Head", "NeckRigAttachment")
	local headSize = if head and head:IsA("BasePart") then head.Size else v3(1.2, 1.2, 1.2)
	local hipHeight = rootJoint - ltRoot + hip[2]
	return {
		rootJoint = rootJoint,
		ltRoot = ltRoot,
		ltWaist = ltWaist,
		hip = hip,
		utWaist = utWaist,
		neck = neck,
		shoulder = shoulder,
		upperArm = upperArm,
		foreArm = foreArm,
		handGrip = handGrip,
		upperLeg = upperLeg,
		lowerLeg = lowerLeg,
		ankle = ankle,
		footLength = footLength,
		sole = hipHeight.Y + upperLeg[2].Y + lowerLeg[2].Y - ankle,
		armScale = (upperArm[2].Magnitude + foreArm[2].Magnitude + handGrip[2].Magnitude) / REACH,
		legScale = (upperLeg[2].Magnitude + lowerLeg[2].Magnitude) / LEG,
		torso = torso.Size / 2,
		head = headSize / 2,
		headUp = if headNeck then -headNeck.Y else headSize.Y / 2,
	}
end

-- Rotation whose Y axis is `along` and whose X axis is `side` (made square to it).
local function basis(along: Vector3, side: Vector3): CFrame
	local y = along.Unit
	local x = (side - y * side:Dot(y)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

local function rotation(yaw: number, pitch: number, roll: number): CFrame
	return CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll))
end
PlayerRig.rotation = rotation

-- Two bones from `from` towards `goal`: bone vectors a and b at rest, `pole` = the way the middle joint sticks out,
-- hinge = 1 for elbows (bend forward), -1 for knees. Returns the rotation of both bones.
local function reach(
	from: Vector3,
	goal: Vector3,
	a: Vector3,
	b: Vector3,
	pole: Vector3,
	hinge: number
): (CFrame, CFrame)
	local la, lb = a.Magnitude, b.Magnitude
	local to = goal - from
	local d = to.Magnitude
	local dir = if d > 1e-4 then to / d else -Vector3.yAxis
	d = math.clamp(d, math.abs(la - lb) + 0.05, (la + lb) * 0.995)
	local out = pole - dir * pole:Dot(dir)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis
	local cos = math.clamp((la * la + d * d - lb * lb) / (2 * la * d), -1, 1)
	local mid = dir * (la * cos) + out * (la * math.sqrt(1 - cos * cos))
	local tip = dir * d
	local axis = out:Cross(dir) * hinge
	local upper = basis(mid, axis) * basis(a, Vector3.xAxis):Inverse()
	local lower = basis(tip - mid, axis) * basis(b, Vector3.xAxis):Inverse()
	return upper, lower
end
PlayerRig.reach = reach

-- The hand frame of a pose: -Z runs along the blade or shaft, -Y is the edge (and the way the fingers point).
local function handFrame(p: Pose, side: string): CFrame
	return rotation(p[side .. "W"] or 0, p[side .. "P"] or 0, -(p[side .. "R"] or 0))
end

local ARM = { "L", "R" }
local FOOT = { "Lf", "Rf" }
local LONG = { "Left", "Right" }

type Solids = { any } -- chest, half its size, head, half its size

-- How deep a ball is inside the chest or head.
local function depth(box: CFrame, half: Vector3, at: Vector3, r: number): number
	local q = box:PointToObjectSpace(at)
	local x, y, z = math.abs(q.X) - half.X, math.abs(q.Y) - half.Y, math.abs(q.Z) - half.Z
	local far = v3(math.max(x, 0), math.max(y, 0), math.max(z, 0)).Magnitude + math.min(0, math.max(x, y, z))
	return math.max(0, r - far)
end

-- A place for a hand in front of or beside the chest instead of in it.
local function outside(torso: CFrame, half: Vector3, at: Vector3, r: number): Vector3
	local q = torso:PointToObjectSpace(at)
	local y = math.abs(q.Y) - half.Y
	if y > r then
		return at
	end
	local over = if y > 0 then math.sqrt(r * r - y * y) else r
	local x, z = math.abs(q.X) - half.X - over, -q.Z - half.Z - over -- negative = too near
	if x >= 0 or z >= 0 or q.Z > half.Z + over then
		return at
	end
	-- the shorter way out, changing over softly between the two
	local side = 1 / (1 + math.exp((z - x) * 14))
	return torso * (q + v3((if q.X < 0 then -1 else 1) * -x * side, 0, z * (1 - side)))
end

-- Two hands on one weapon: how far it must come forward and inward so that the left arm reaches it round the chest.
local function roomForTwo(d: Dims, torso: CFrame, spot: Vector3): Vector3
	local q = torso:PointToObjectSpace(spot)
	local s = d.shoulder[1]
	-- both hands belong in front of the chest and of the face; far above the head or below the belt they are free
	local top = d.neck.Y + d.headUp + d.head.Y * 0.8
	local level = 1 - math.clamp(math.max(q.Y - top, -q.Y - d.torso.Y) / 0.6, 0, 1)
	-- in front of the chest, the more so the further it is to the right
	local across = math.clamp((q.X - s.X) / 0.8, 0, 1)
	local face = math.clamp((q.Y - d.torso.Y + 0.2) / 0.5, 0, 1)
	local front = -lerp(d.torso.Z + 0.52, d.head.Z + 0.7, face)
	local move = v3(math.min(0, 0.1 - q.X) * 0.85 * level, 0, math.min(0, front - q.Z) * level * across)
	-- and within reach
	local to = q + move - s
	local most = (d.upperArm[1].Magnitude + d.foreArm[1].Magnitude + d.handGrip[1].Magnitude) * 0.93
	if to.Magnitude > most then
		local back = to * (most / to.Magnitude - 1)
		move += v3(back.X, back.Y, back.Z * (1 - level * across))
	end
	return (torso:VectorToWorldSpace(move))
end

-- On the back while swimming: which way the weapon lies (degrees from straight down, its tip to the left), where its
-- grip is over the middle of the chest, and how far off the back. Bows, crossbows and skulls have a way of their own.
local BACK: { [string]: { angle: number, up: number, off: number } } = {
	sword = { angle = 27, up = 1.35, off = 0.3 },
	greatsword = { angle = 27, up = 1.25, off = 0.42 },
	axe = { angle = 27, up = 0.75, off = 0.48 },
	mace = { angle = 27, up = 0.8, off = 0.62 },
	staff = { angle = 27, up = -0.15, off = 0.45 },
	warstaff = { angle = 27, up = -0.15, off = 0.52 },
	bow = { angle = 27, up = -0.1, off = 0.26 },
	greatbow = { angle = 27, up = -0.3, off = 0.38 },
	dagger = { angle = 68, up = -0.25, off = 0.36 },
	wand = { angle = 68, up = -0.2, off = 0.3 },
	crossbow = { angle = 0, up = 0.5, off = 0.58 },
	skull = { angle = 0, up = 0.1, off = 0.55 },
}

-- The frame of a stowed weapon in the upper torso (weapon axes: +Y along it, -Z its edge or front).
function PlayerRig.stowed(d: Dims, kind: string?): CFrame
	local way = BACK[kind or ""] or BACK.sword
	local back = d.torso.Z + way.off
	if kind == "crossbow" then -- barrel down, its underside on the back
		return CFrame.fromMatrix(v3(0, way.up, back), -Vector3.xAxis, Vector3.zAxis, Vector3.yAxis)
	elseif kind == "skull" then -- rides along, looking ahead
		return CFrame.fromMatrix(v3(0, way.up, back), Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
	end
	local a = rad(way.angle)
	local along = v3(-math.sin(a), -math.cos(a), 0)
	-- the grip is as far to the right as brings the weapon across the spine
	local at = v3(math.tan(math.min(a, rad(30))) * (way.up + 0.2), way.up, back)
	if way.angle > 45 then
		at = v3(0.55, way.up, back)
	end
	return CFrame.fromMatrix(at, Vector3.zAxis, along, Vector3.new(0, 0, 1):Cross(along))
end

-- Turns a frame so that its fingers (-Y) point along the forearm, as far as a fist can without letting go: freely
-- round the shaft it holds (its Z), half of the rest at the wrist, the other half as a shaft lying slanted in the palm.
local function fist(frame: CFrame, fore: Vector3): CFrame
	local z = frame.LookVector
	local flat = fore - z * fore:Dot(z)
	local size = flat.Magnitude
	local hand = frame
	if size > 1e-3 then
		-- a forearm in line with the shaft says nothing about the roll: keep the frame's own
		local w = Pose.smooth(size, 0.1, 0.45)
		local want = (flat / size) * w - frame.UpVector * (1 - w)
		want -= z * want:Dot(z)
		if want.Magnitude > 1e-3 then
			local y = -want.Unit
			hand = CFrame.fromMatrix(Vector3.zero, y:Cross(-z), y, -z)
		end
	end
	local fingers = -hand.UpVector
	local axis = fingers:Cross(fore)
	if axis.Magnitude > 1e-4 then
		local bend = math.atan2(axis.Magnitude, fingers:Dot(fore))
		hand = CFrame.fromAxisAngle(axis.Unit, math.max(bend * 0.6, bend - rad(38))) * hand
	end
	return hand
end

local FOLD = math.cos(rad(62)) -- the smallest angle at the elbow
local MOST_BEND = rad(48) -- at the wrist
local SWIVEL = { 0, 18, -18, 36, -36, 55, -55, 75, -75, 100, -100 }

-- One arm: finds the hand, then the elbow place that keeps the arm out of chest and head with the least change.
local function arm(
	d: Dims,
	i: number,
	shoulder: Vector3,
	grip: Vector3,
	pole: Vector3,
	shaft: number,
	frame: CFrame,
	solids: Solids
): (CFrame, CFrame, CFrame)
	local a, b, palm = d.upperArm[i], d.foreArm[i], d.handGrip[i]
	local length = palm.Magnitude
	-- first as if the hand were a longer forearm: that is how a relaxed arm lies
	local long = b.Unit * (b.Magnitude + length)
	local toGrip = grip - shoulder
	local dir = if toGrip.Magnitude > 1e-3 then toGrip.Unit else -Vector3.yAxis
	-- a hand can't come nearer to its own shoulder than an arm folds
	local near = math.sqrt(a.Magnitude ^ 2 + long.Magnitude ^ 2 - 2 * a.Magnitude * long.Magnitude * FOLD)
	if toGrip.Magnitude < near then
		grip = shoulder + dir * near
	end
	local sum, turn = 0, 0
	for _, angle in SWIVEL do
		local upper, lower = reach(shoulder, grip, a, long, CFrame.fromAxisAngle(dir, rad(angle)) * pole, 1)
		local elbow = shoulder + upper * a
		local tip = elbow + lower * long
		local deep = 0
		for _, q in { 0, 0.3, 0.6, 0.85 } do
			local at = elbow:Lerp(tip, q)
			deep += depth(solids[1], solids[2], at, 0.27) ^ 2 + depth(solids[3], solids[4], at, 0.27) ^ 2
		end
		local w = math.exp(-(deep * 60 + (angle / 100) ^ 2 * 0.7) / 0.12)
		sum += w
		turn += w * angle
	end
	if sum > 0 then
		pole = CFrame.fromAxisAngle(dir, rad(turn / sum)) * pole
	end
	local upper, lower = reach(shoulder, grip, a, long, pole, 1)
	local straight = basis(b, Vector3.xAxis) * basis(palm, Vector3.xAxis):Inverse()
	local hand = lower * straight
	if shaft > 0.02 then
		-- the wrist's place depends on the hand and the hand on the forearm: a few steps settle it
		for _ = 1, 6 do
			hand = hand:Lerp((lower * straight):Lerp(fist(frame, (lower * b).Unit), shaft), 0.6)
			upper, lower = reach(shoulder, grip - hand * palm, a, b, pole, 1)
		end
		-- never past what a wrist can do
		local fore, fingers = (lower * b).Unit, (hand * palm).Unit
		local axis = fingers:Cross(fore)
		local bend = math.atan2(axis.Magnitude, fingers:Dot(fore))
		if bend > MOST_BEND and axis.Magnitude > 1e-4 then
			hand = CFrame.fromAxisAngle(axis.Unit, bend - MOST_BEND) * hand
		end
	end
	return upper, lower, hand
end

-- Solves the pose. The result is written to `out`, by joint name (Root, Waist, Neck, LeftShoulder ...).
function PlayerRig.solve(d: Dims, p: Pose, out: Transforms): Transforms
	local legK, armK = d.legScale, d.armScale
	local face = p.face or 0
	local hips = rotation((p.hipYaw or 0) + face * 0.5, p.hipP or 0, p.hipR or 0)
	local offset = v3(p.hipX or 0, p.hipY or 0, -(p.hipZ or 0)) * legK
	out.Root = CFrame.new(offset) * hips
	local pelvis = CFrame.new(d.rootJoint + offset) * hips * CFrame.new(-d.ltRoot)

	local chest = rotation((p.cYaw or 0) + face, p.cP or 0, p.cR or 0)
	out.Waist = hips:Inverse() * chest
	local torso = CFrame.new(pelvis * d.ltWaist) * chest * CFrame.new(-d.utWaist)
	out.Neck = chest:Inverse() * rotation((p.nYaw or 0) + face, p.nP or 0, p.nR or 0)

	-- Arms. The leading hand holds the weapon, the other one may hold on to it (or to the bow's string).
	local pull, grab = p.Sg or 0, p.Lg or 0
	local facing = CFrame.Angles(0, rad(face), 0)
	local aim = facing * CFrame.Angles(rad(p.aim or 0), 0, 0)
	local centre = torso * ((d.shoulder[1] + d.shoulder[2]) / 2)
	local skull = torso * CFrame.new(d.neck) * out.Neck * CFrame.new(0, d.headUp, 0)
	local solids: Solids = { torso, d.torso * 0.94, skull, d.head * 0.94 }
	local lead = if p.LH then 1 else 2
	local held = aim * CFrame.Angles(0, 0, -rad(p[ARM[lead] .. "c"] or 0)) * handFrame(p, ARM[lead])
	local leadGrip = Vector3.zero
	for n = 1, 2 do
		local i = if n == 1 then lead else 3 - lead
		local side = ARM[i]
		local out1 = if i == 1 then -1 else 1
		local shoulder = torso * d.shoulder[i]
		-- measured from the middle of the arm, which hangs beside the shoulder joint
		local from = shoulder + chest * v3(out1 * 0.5 * armK, 0, 0)
		local grip = from
			+ facing * v3(p[side .. "x"] or 0, p[side .. "y"] or 0, -(p[side .. "z"] or 0)) * armK
		grip = centre + aim * facing:VectorToObjectSpace(grip - centre)
		-- what the fist closes round (1 = fully), and the frame it is held in
		local shaft, frame = if n == 1 then 1 - (p.Fr or 0) else 0, held
		if n == 1 then
			if grab > 0 then -- both hands must get there round the chest
				local along = held.LookVector * (p.Lgd or 0) - held.UpVector * (p.Lge or 0)
				grip += roomForTwo(d, torso, grip + along) * grab
			end
			grip = outside(torso, solids[2], grip, 0.34)
		else
			if pull > 0 then
				-- the string hand hooks it from behind: thumb up
				frame = held
				shaft = pull
				grip = grip:Lerp(leadGrip + held.UpVector * (p.Sd or 0), pull)
			elseif grab > 0 then
				local spot = leadGrip + held.LookVector * (p.Lgd or 0) - held.UpVector * (p.Lge or 0)
				grip = grip:Lerp(spot, grab)
				shaft = grab
				if (p.Lge or 0) > 0.3 then -- under a barrel, which lies across the palm
					frame = held * CFrame.Angles(-math.pi / 2, 0, 0)
				end
			else
				grip = outside(torso, solids[2], grip, 0.3)
			end
		end
		local lift = p[side .. "k"] or 0
		-- an elbow that draws a string or reaches across goes round the front of the chest, not through it
		local behind = lerp(0.7, -0.7, if n == 1 then 0 elseif i == 2 then pull else grab)
		local pole = chest * v3(out1 * (0.35 + lift), -1 + lift, behind)
		local upper, lower, hand = arm(d, i, shoulder, grip, pole, shaft, frame, solids)
		out[LONG[i] .. "Shoulder"] = chest:Inverse() * upper
		out[LONG[i] .. "Elbow"] = upper:Inverse() * lower
		out[LONG[i] .. "Wrist"] = lower:Inverse() * hand
		if n == 1 then -- where it really got to, in case the arm was too short
			leadGrip = shoulder + upper * d.upperArm[i] + lower * d.foreArm[i] + hand * d.handGrip[i]
			out.Grip = hand:Inverse() * held -- how the weapon lies in the hand
		end
	end

	for i = 1, 2 do
		local side = FOOT[i]
		local hip = pelvis * d.hip[i]
		local yaw, pitch = p[side .. "Yaw"] or 0, p[side .. "P"] or 0
		local foot = rotation(yaw, pitch, 0)
		local rest = d.rootJoint - d.ltRoot + d.hip[i]
		local sole = v3(rest.X, d.sole, rest.Z)
			+ v3(p[side .. "X"] or 0, p[side .. "Y"] or 0, -(p[side .. "Z"] or 0)) * legK
		-- a tilted foot stands on its toes (heel up) or its heel (toes up), not on its middle
		local pivot = v3(0, 0, if pitch < 0 then -d.footLength * 0.32 else d.footLength * 0.35)
		local flat = CFrame.Angles(0, rad(yaw), 0)
		local ankle = sole + flat * pivot + foot * (v3(0, d.ankle, 0) - pivot)
		local pole = rotation(yaw * 0.7 + (p.hipYaw or 0) * 0.3, 0, 0)
			* v3(if i == 1 then -0.12 else 0.12, 0.1, -1)
		local upper, lower = reach(hip, ankle, d.upperLeg[i], d.lowerLeg[i], pole, -1)
		out[LONG[i] .. "Hip"] = hips:Inverse() * upper
		out[LONG[i] .. "Knee"] = upper:Inverse() * lower
		out[LONG[i] .. "Ankle"] = lower:Inverse() * foot
	end
	if p.turn then -- the whole body round its own axis
		out.Root = CFrame.Angles(0, rad(p.turn), 0) * out.Root
	end
	return out
end

return PlayerRig
