--!strict
-- Turns a creature pose (flat numbers, see Pose) into the Motor6D transforms of any creature model: a Body jointed to
-- the HumanoidRootPart, and parts jointed to it by name. Nothing about a species is written here: pivots, leg lengths
-- and where the feet stand are read from the model, so new models work as soon as their parts carry the known names.
--
-- Pose keys (studs, degrees; x right, y up, z FORWARD; pitch + lifts the nose, yaw + turns left, roll + tips left):
--   rX rY rZ rP rYaw rR            the body
--   <joint>P <joint>Yaw <joint>R   every other joint (Head, Jaw, Ears, Tail1, leftwing ...); <joint>U = lifted, studs
--   <leg>X <leg>Y <leg>Z           a foot: how far from where it stands at rest
--   <leg>F                         0 = the foot stays on the ground while the body moves, 1 = it goes with the body
--   fly                            the same for all feet
--   spin                           the whole creature round its own axis
-- A leg is one stiff part: it swings to its foot and slides up into the body when the foot comes closer.

local Pose = require(script.Parent.Pose)

type Pose = Pose.Pose

export type Leg = {
	name: string,
	motor: Motor6D,
	pivot: Vector3, -- all in the space of the HumanoidRootPart
	foot: Vector3,
	length: number,
	squeeze: number, -- how far it can slide up before it shows above the back
	thigh: number, -- how far it reaches behind its pivot: that corner comes up when the leg swings forward
	front: boolean,
	side: number, -- -1 left, 0 a pair in one part, 1 right
}
export type Joint = { name: string, motor: Motor6D, p: string, yaw: string, r: string, u: string }
export type Rig = {
	root: Motor6D,
	joints: { Joint },
	legs: { Leg },
	names: { [string]: boolean },
	size: number, -- length of a leg: every distance in a pose is a share of it
	height: number, -- of the HumanoidRootPart over the ground
	hind: Vector3, -- between the hind hips and between the front ones
	fore: Vector3,
	half: number, -- half the width of the body: how high it lies on its side
	bodyY: number,
}

local rad = math.rad
local v3 = Vector3.new
local STRETCH = 0.1

local CreatureRig = {}

local LEG_NAMES: { [string]: { front: boolean, side: number } } = {
	LegFL = { front = true, side = -1 },
	LegFR = { front = true, side = 1 },
	LegHL = { front = false, side = -1 },
	LegHR = { front = false, side = 1 },
	LegsF = { front = true, side = 0 },
	LegsH = { front = false, side = 0 },
	frontlegs = { front = true, side = 0 },
	backlegs = { front = false, side = 0 },
	LegL = { front = false, side = -1 },
	LegR = { front = false, side = 1 },
}

-- nil while the parts are not all there yet.
function CreatureRig.measure(root: BasePart, body: BasePart): Rig?
	local rootMotor = root:FindFirstChild("Root")
	if not rootMotor or not rootMotor:IsA("Motor6D") then
		return nil
	end
	local rest: { [Instance]: CFrame } = { [root] = CFrame.identity }
	rest[body] = rootMotor.C0 * rootMotor.C1:Inverse()
	local motors: { Motor6D } = {}
	for _, m in body:GetChildren() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 then
			table.insert(motors, m)
		end
	end
	for _ = 1, 6 do -- parents first, whatever order they come in
		for _, m in motors do
			local p0, p1 = m.Part0 :: BasePart, m.Part1 :: BasePart
			if rest[p0] and not rest[p1] then
				rest[p1] = rest[p0] * m.C0 * m.C1:Inverse()
			end
		end
	end
	local joints: { Joint }, legs: { Leg }, names = {}, {}, {}
	local back = rest[body].Y + body.Size.Y / 2
	local fore, hind, nf, nh = Vector3.zero, Vector3.zero, 0, 0
	local size, low = 0, 0
	for _, m in motors do
		local p0, p1 = m.Part0 :: BasePart, m.Part1 :: BasePart
		local at, placed = rest[p0], rest[p1]
		if not at or not placed then
			return nil
		end
		names[m.Name] = true
		local pivot = (at * m.C0).Position
		local leg = LEG_NAMES[m.Name]
		if leg then
			local foot = v3(placed.X, placed.Y - p1.Size.Y / 2, placed.Z)
			table.insert(legs, {
				name = m.Name,
				motor = m,
				pivot = pivot,
				foot = foot,
				length = (foot - pivot).Magnitude,
				squeeze = math.clamp(
					back - (placed.Y + p1.Size.Y / 2),
					0.12 * (pivot.Y - foot.Y),
					0.36 * (pivot.Y - foot.Y)
				),
				thigh = math.max(0, placed.Z + p1.Size.Z / 2 - pivot.Z),
				front = leg.front,
				side = leg.side,
			})
			size = math.max(size, pivot.Y - foot.Y)
			low = math.min(low, foot.Y)
			if leg.front then
				fore, nf = fore + pivot, nf + 1
			else
				hind, nh = hind + pivot, nh + 1
			end
		else
			table.insert(joints, {
				name = m.Name,
				motor = m,
				p = m.Name .. "P",
				yaw = m.Name .. "Yaw",
				r = m.Name .. "R",
				u = m.Name .. "U",
			})
		end
	end
	local bodyAt = rest[body]
	if #legs == 0 then -- a flyer
		size = body.Size.Y * 0.6
		low = bodyAt.Y - body.Size.Y / 2
	end
	return {
		root = rootMotor,
		joints = joints,
		legs = legs,
		names = names,
		size = size,
		height = -low,
		hind = if nh > 0 then hind / nh else v3(0, 0, size * 0.4),
		fore = if nf > 0 then fore / nf else v3(0, 0, -size * 0.4),
		half = math.min(body.Size.X, body.Size.Y) / 2,
		bodyY = bodyAt.Y,
	}
end

local function rotation(yaw: number, pitch: number, roll: number): CFrame
	return CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll))
end

-- The turn that brings direction a to direction b the short way.
local function between(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local s = axis.Magnitude
	if s < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, a:Dot(b)))
end

-- `frame` places the creature on its ground: a slope, or facing another way than the HumanoidRootPart for a moment.
function CreatureRig.solve(rig: Rig, p: Pose, frame: CFrame, out: { [string]: CFrame }): { [string]: CFrame }
	if p.spin then
		frame *= CFrame.Angles(0, rad(p.spin), 0)
	end
	local body = CFrame.new(p.rX or 0, p.rY or 0, -(p.rZ or 0)) * rotation(p.rYaw or 0, p.rP or 0, p.rR or 0)
	local fly = p.fly or 0
	-- a body that sinks lower than its legs can fold stays up, instead of pushing its feet into the ground
	local push = 0
	for _, leg in rig.legs do
		local n = leg.name
		local with = math.max(fly, p[n .. "F"] or 0)
		if with < 0.5 then
			local foot = leg.foot + v3(p[n .. "X"] or 0, p[n .. "Y"] or 0, -(p[n .. "Z"] or 0))
			local short = leg.length - leg.squeeze - (body * leg.pivot - foot).Magnitude
			push = math.max(push, short * (1 - with * 2))
		end
	end
	if push > 0 then
		body = CFrame.new(0, push, 0) * body
	end
	out.Root = frame * body
	local inverse = body:Inverse()
	for _, leg in rig.legs do
		local n = leg.name
		local foot = leg.foot + v3(p[n .. "X"] or 0, p[n .. "Y"] or 0, -(p[n .. "Z"] or 0))
		local with = math.max(fly, p[n .. "F"] or 0)
		local goal = if with >= 1 then foot else (inverse * foot):Lerp(foot, with)
		local r, to = leg.foot - leg.pivot, goal - leg.pivot
		local turn = between(r, to)
		local len = leg.length
		local dir = if to.Magnitude > 1e-3 then to.Unit else r.Unit
		-- a foot in the air may hang lower than asked, rather than push the thigh out through the back
		local lifted = math.clamp((p[n .. "Y"] or 0) / (0.06 * rig.size), 0, 1)
		local corner = leg.thigh * math.max(0, dir.Y * r.Z - dir.Z * r.Y) / len -- sine of the swing forward
		local squeeze = math.max(math.min(leg.squeeze, 0.06 * len), leg.squeeze - corner * lifted * 1.4)
		local slide = math.clamp(to.Magnitude - len, -squeeze, STRETCH * len)
		out[n] = CFrame.new(dir * slide) * turn
	end
	for _, j in rig.joints do
		local up = p[j.u]
		local cf = rotation(p[j.yaw] or 0, p[j.p] or 0, p[j.r] or 0)
		out[j.name] = if up then CFrame.new(0, up, 0) * cf else cf
	end
	return out
end

function CreatureRig.apply(rig: Rig, transforms: { [string]: CFrame })
	rig.root.Transform = transforms.Root
	for _, leg in rig.legs do
		leg.motor.Transform = transforms[leg.name]
	end
	for _, j in rig.joints do
		j.motor.Transform = transforms[j.name]
	end
end

return CreatureRig
