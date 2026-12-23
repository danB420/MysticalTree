--!strict
-- Creature movement: feet stay where they stand, legs go as fast as the ground, nothing jumps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anim = ReplicatedStorage:WaitForChild("Shared").Anim
local CreatureMotion = require(Anim.CreatureMotion)

local PlayerRig = require(Anim.PlayerRig)
local Pose = require(Anim.Pose)
local WeaponSets = require(Anim.WeaponSets)

local LEGS = {
	{ name = "LegFL", front = true, side = -1 },
	{ name = "LegFR", front = true, side = 1 },
	{ name = "LegHL", front = false, side = -1 },
	{ name = "LegHR", front = false, side = 1 },
}
local BODY: any = {
	size = 2.5,
	height = 4.4,
	hind = Vector3.new(0, -1, 1.5),
	fore = Vector3.new(0, -1, -1.5),
	half = 0.8,
	bodyY = 0,
	names = { LegFL = true, LegFR = true, LegHL = true, LegHR = true },
	legs = LEGS,
}
local QUADRUPEDS = { "deer", "stagling", "foxcat", "squirrel", "rabbit", "bear" }
local DT = 1 / 60

local function input(forward: number, state: string): any
	return {
		right = 0,
		forward = forward,
		up = 0,
		yawRate = 0,
		state = state,
		serverTime = 0,
		hopping = false,
	}
end

return {
	["a bow is drawn beside the body, never through it"] = function(expect)
		local sets: any = WeaponSets
		local d = PlayerRig.Standard
		for _, kind in { "bow", "greatbow" } do
			local hold = (sets.Sets or sets)[kind].hold
			for i = 0, 10 do
				local pose, out = {}, {}
				Pose.mix(hold.from, hold.to, i / 10, pose)
				PlayerRig.solve(d, pose, out)
				local pelvis = CFrame.new(d.rootJoint) * out.Root * CFrame.new(-d.ltRoot)
				local chest = pelvis * CFrame.new(d.ltWaist) * out.Waist * CFrame.new(-d.utWaist)
				local arm = chest * CFrame.new(d.shoulder[2]) * out.RightShoulder * CFrame.new(d.upperArm[2])
				local wrist = arm * out.RightElbow * CFrame.new(d.foreArm[2])
				local hand = wrist * out.RightWrist * d.handGrip[2]
				-- the head is 0.6 to either side
				expect.truthy(hand.X > 0.7, `{kind} {i}: string hand at {hand.X}`)
				expect.truthy(arm.X > 0.7, `{kind} {i}: elbow at {arm.X}`)
			end
		end
	end,
	["creature feet do not slide while they stand"] = function(expect)
		for _, style in QUADRUPEDS do
			for _, speed in { 5, 9, 16, 24 } do
				local mind = CreatureMotion.new(5)
				local i = input(speed, "Chase")
				for _ = 1, 180 do
					CreatureMotion.update(mind, style, BODY, i, DT)
				end
				local before: { [string]: number } = {}
				for _ = 1, 120 do
					local pose = CreatureMotion.update(mind, style, BODY, i, DT)
					for _, leg in LEGS do
						local z = pose[leg.name .. "Z"]
						if pose[leg.name .. "Y"] == 0 then -- on the ground
							local last = before[leg.name]
							if last then
								local slip = math.abs((z - last) / DT + speed)
								expect.truthy(slip < speed * 0.03, `{style} at {speed}: slips {slip}`)
							end
							before[leg.name] = z
						else
							before[leg.name] = nil :: any
						end
					end
				end
			end
		end
	end,
	["speed noise does not make legs race, however long the game runs"] = function(expect)
		local mind = CreatureMotion.new(9)
		mind.clock = 5000
		local rng = Random.new(3)
		local last, turns = mind.phase, 0
		for _ = 1, 600 do
			CreatureMotion.update(mind, "deer", BODY, input(12 + rng:NextNumber(-1, 1), "Chase"), DT)
			turns += (mind.phase - last) % 1
			last = mind.phase
		end
		expect.truthy(turns / 10 > 0.8 and turns / 10 < 2.5, `{turns / 10} strides a second`)
	end,
	["poses never jump between states"] = function(expect)
		local STATES =
			{ "Idle", "Chase", "Windup", "Strike", "Recover", "Chase", "Windup", "Recover", "Idle" }
		for _, style in { "deer", "foxcat", "squirrel", "rabbit", "bear", "owl", "frog", "stagling" } do
			for _, kind in { "Melee", "Slam", "Charge", "Leap", "Projectile", "Nova" } do
				local mind = CreatureMotion.new(2)
				local last: number? = nil
				for _, state in STATES do
					local i = input(if state == "Chase" or state == "Strike" then 14 else 0, state)
					i.attack, i.seconds = kind, 0.6
					for _ = 1, 36 do
						local pose = CreatureMotion.update(mind, style, BODY, i, DT)
						local pitch = pose.rP or 0
						if last then
							local jump = math.abs(pitch - last)
							expect.truthy(jump < 32, `{style} {kind} {state}: {jump} degrees in a frame`)
						end
						last = pitch
					end
				end
			end
		end
	end,
}
