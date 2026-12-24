--!strict
-- Creature movement: feet stay where they stand, legs go as fast as the ground, nothing jumps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anim = ReplicatedStorage:WaitForChild("Shared").Anim
local CreatureMotion = require(Anim.CreatureMotion)

local PlayerAnimator = require(Anim.PlayerAnimator)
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
-- A broad avatar with short arms and big hands, on which arms went wrong before.
local function broadAvatar(): any
	local v = Vector3.new
	local d: any = table.clone(PlayerRig.Standard)
	d.shoulder = { v(-0.91, 0.5, 0), v(0.91, 0.5, 0) }
	d.upperArm = { v(-0.2, -0.66, 0), v(0.2, -0.66, 0) }
	d.foreArm = { v(0, -0.57, 0), v(0, -0.57, 0) }
	d.handGrip = { v(0, -0.63, 0), v(0, -0.63, 0) }
	d.torso = v(0.9, 0.88, 0.55)
	d.armScale = 0.96
	return d
end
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
	["every attack of a companion has a clip"] = function(expect)
		local Content = ReplicatedStorage.Shared.Content
		local Companions: any, Species: any = require(Content.Companions), require(Content.Species)
		local sets: any = require(Anim.ClipSets).sets
		local signature = {
			Dive = "Swoop",
			Poison = "Projectile",
			Bolt = "Projectile",
			Heal = "Nova",
			Shield = "Nova",
			Haste = "Nova",
		}
		for id, species in Species do
			local set = if type(species) == "table" then sets[species.modelName] else nil
			if set then
				local def = Companions.get(id)
				local kind = def.signature.kind
				local basic = if def.ranged then "Projectile" else "Melee"
				expect.truthy(set.moves[basic], `{id}: {basic}`)
				expect.truthy(set.moves[signature[kind] or kind], `{id}: {kind}`)
				if kind == "Slam" or kind == "Dive" or kind == "Charge" then
					expect.truthy(set.moves.Charge and set.moves.Charge.strike, `{id}: dash`)
				end
			end
		end
	end,
	["an act that is over holds its last pose instead of starting again"] = function(expect)
		local ClipRig: any = require(Anim.ClipRig)
		local ClipSets: any = require(Anim.ClipSets)
		local set = ClipSets.sets.AncientGuardian
		local m, root, body = Instance.new("Model"), Instance.new("Part"), Instance.new("MeshPart")
		m:SetAttribute("Clips", "AncientGuardian")
		local motor = Instance.new("Motor6D")
		motor.Name, motor.Parent = "Root", root
		for _, name in { "Root", "Hips", "Chest", "Head", "HandR", "HandL" } do
			local bone = Instance.new("Bone")
			bone.Name, bone.Parent = name, body
		end
		root.Parent, body.Parent = m, m
		-- longest jump of the hips in one frame while it does `attack`, and their height at the end
		local function play(attack: string, seconds: number): number
			local rig = ClipRig.measure(m, root, body)
			local most, before = 0, nil
			for i = 1, math.floor(seconds / DT) do
				local now = input(0, if i < 30 then "Idle" else "Recover")
				now.attack, now.seconds = attack, seconds - 0.5
				ClipRig.update(rig, now, DT)
				local at = rig.pose[rig.index.Root].Position
				if before then
					most = math.max(most, (at - before).Magnitude)
				end
				before = at
			end
			return most
		end
		expect.truthy(set.moves.kneel.stay, "kneels until it is told to get up")
		for _, attack in { "kneel", "stagger" } do
			local jump = play(attack, 3.7)
			expect.truthy(jump < 0.9, `{attack}: the hips jump {jump} studs in a frame`)
		end
	end,
	["every clip a creature is told to play exists, and the boss has one for every attack"] = function(
		expect
	)
		local sets: any = require(Anim.ClipSets).sets
		for name, set in sets do
			local all = table.clone((require :: any)(Anim.Clips:FindFirstChild(name)))
			local more = Anim.Clips:FindFirstChild(name .. "_2")
			if more then
				for clip, v in (require :: any)(more) do
					all[clip] = v
				end
			end
			for id, act in set.moves do
				for _, stage in { "windup", "again", "strike", "other", "recover" } do
					for _, part in act[stage] or {} do
						local clip = all[part[1]]
						expect.truthy(clip, `{name}.{id}.{stage}: {part[1]}`)
						expect.truthy(
							(part[2] or 0) < clip.seconds,
							`{name}.{id}.{stage}: starts after its end`
						)
					end
				end
				if act.gait then
					expect.truthy(all[act.gait] and all[act.gait].stride, `{name}.{id}: gait`)
				end
			end
			for _, key in { "idle", "hurt", "tired", "death", "rest" } do
				if set[key] then
					expect.truthy(all[set[key]], `{name}: {key}`)
				end
			end
		end
		for _, boss in require(ReplicatedStorage.Shared.Content.Bosses) :: any do
			for id in boss.attacks do
				expect.truthy(sets[boss.modelName].moves[id], `{boss.id}: {id}`)
			end
		end
	end,
	["a creature whose glow has fewer bones than its body is animated, glow and all"] = function(expect)
		local ClipRig: any = require(Anim.ClipRig)
		local m = Instance.new("Model")
		local root, body, glow = Instance.new("Part"), Instance.new("MeshPart"), Instance.new("MeshPart")
		root.Name, body.Name, glow.Name = "HumanoidRootPart", "Body", "Glow"
		root.Parent, body.Parent = m, m
		local joint = Instance.new("Motor6D")
		joint.Name = "Root"
		joint.Parent = root
		local function bone(name: string, parent: Instance)
			local b = Instance.new("Bone")
			b.Name = name
			b.Parent = parent
			return b
		end
		local shown = bone("Head", bone("Root", body))
		bone("Jaw", shown)
		m:SetAttribute("Clips", "RuneBear")
		m:SetAttribute("Bones", 3)
		m:SetAttribute("GlowBones", 2)
		expect.truthy(ClipRig.measure(m, root, body) == nil, "waits for the glow to stream in")
		glow.Parent = m
		local shine = bone("Head", bone("Root", glow))
		local rig = ClipRig.measure(m, root, body)
		expect.truthy(rig, "measured")
		for _ = 1, 40 do
			local now = input(0, "Windup")
			now.move, now.seconds = "awaken", 1.6
			ClipRig.update(rig, now, DT)
		end
		ClipRig.apply(rig, CFrame.new())
		expect.truthy((shown.Transform.Position - shine.Transform.Position).Magnitude < 1e-6, "same place")
		expect.truthy(math.abs(shown.Transform.LookVector.Y) > 0.01, "it moves")
		expect.truthy(
			math.abs(shown.Transform.LookVector.Y - shine.Transform.LookVector.Y) < 1e-6,
			"glow follows"
		)
	end,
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
	["arms stay out of the body and wrists bend like wrists, with every weapon"] = function(expect)
		local d = broadAvatar()
		for kind, set in WeaponSets.Sets or WeaponSets.sets do
			local poses: { [string]: any } = { idle = set.idle }
			poses.run = table.clone(set.idle)
			for k, value in set.run do
				poses.run[k] = value
			end
			if set.hold then
				poses.from, poses.to = set.hold.from, set.hold.to
			end
			for n, act in set.combo do
				for i = 0, 10 do
					poses[`combo {n} at {i}`] = WeaponSets.sample(act, act.len * i / 10, {})
				end
			end
			for name, pose in poses do
				pose = table.clone(pose)
				pose.LH = if set.string then 1 else nil
				local out: any = PlayerRig.solve(d, pose, {})
				for i, side in { "Left", "Right" } do
					local upper = CFrame.new(d.shoulder[i]) * out[side .. "Shoulder"]
					local elbow = upper * CFrame.new(d.upperArm[i]) * out[side .. "Elbow"]
					local wrist = elbow * CFrame.new(d.foreArm[i]) * out[side .. "Wrist"]
					local grip = wrist * d.handGrip[i]
					for _, at in { elbow.Position:Lerp(wrist.Position, 0.5), wrist.Position, grip } do
						local deep = math.min(
							d.torso.X - math.abs(at.X),
							d.torso.Y - math.abs(at.Y),
							d.torso.Z - math.abs(at.Z)
						)
						expect.truthy(deep < 0.08, `{kind} {name}: {side} arm {deep} inside the chest`)
					end
					local along = (elbow:VectorToWorldSpace(d.foreArm[i])).Unit
					local bend = math.deg(along:Angle((grip - wrist.Position).Unit))
					expect.truthy(bend < 65, `{kind} {name}: {side} wrist bent by {bend}`)
				end
			end
		end
	end,
	["swimming keeps arms out of the body and never flips a limb, with every weapon and also in an attack"] = function(
		expect
	)
		for _, d in { PlayerRig.Standard, broadAvatar() } do
			for _, way in { "crawl", "under", "tread" } do
				local a = PlayerAnimator.new(3)
				PlayerAnimator.setWeapon(a, "sword")
				local i = {
					right = 0,
					forward = 0,
					up = 0,
					yawRate = 0,
					grounded = false,
					swim = true,
					speed = if way == "tread" then 0 else 11.7,
					flat = if way == "tread" then 0 else 1,
					under = way == "under",
				}
				local last: { [string]: CFrame } = {}
				for n = 1, 260 do
					local out: any = PlayerRig.solve(d, PlayerAnimator.update(a, i, 1 / 60), {})
					if n > 90 then
						for joint, cf in out do
							local was = last[joint]
							if was and joint ~= "Grip" then
								local _, turned = was:ToObjectSpace(cf):ToAxisAngle()
								turned = math.deg(math.abs(turned))
								expect.truthy(turned < 40, `{way}: {joint} turns {turned} degrees in a frame`)
							end
							last[joint] = cf
						end
					end
				end
				expect.truthy(PlayerAnimator.stowed(a), "the weapon is on the back")
			end
		end
		for kind, set in WeaponSets.Sets do
			local at = PlayerRig.stowed(broadAvatar(), kind)
			expect.truthy(at.Z > broadAvatar().torso.Z, `{kind} lies behind the back`)
			local a = PlayerAnimator.new(3)
			PlayerAnimator.setWeapon(a, kind)
			local i = {
				right = 0,
				forward = 0,
				up = 0,
				yawRate = 0,
				grounded = false,
				swim = true,
				speed = 11.7,
				flat = 1,
			}
			PlayerAnimator.play(a, set.combo[1])
			PlayerAnimator.update(a, i, DT)
			expect.truthy(not PlayerAnimator.stowed(a), `{kind} is in the hand for an attack`)
			for _ = 1, math.ceil(4 / DT) do
				PlayerAnimator.update(a, i, DT)
			end
			expect.truthy(PlayerAnimator.stowed(a), `{kind} goes back afterwards`)
		end
	end,
	["the dagger arm does not flip over while running"] = function(expect)
		local d = broadAvatar()
		for _, way in
			{ Vector3.new(0, 0, 7), Vector3.new(0, 0, 16), Vector3.new(0, 0, 23), Vector3.new(14, 0, 0) }
		do
			local a = PlayerAnimator.new(3)
			PlayerAnimator.setWeapon(a, "dagger")
			local i = { right = way.X, forward = way.Z, up = 0, yawRate = 0, grounded = true }
			local last: CFrame? = nil
			for n = 1, 150 do
				local out: any = PlayerRig.solve(d, PlayerAnimator.update(a, i, DT), {})
				if n > 60 then -- settled into the run
					if last then
						local _, turned = last:ToObjectSpace(out.RightShoulder):ToAxisAngle()
						turned = math.deg(math.abs(turned))
						expect.truthy(turned < 25, `at {way}: the arm turns {turned} degrees in a frame`)
					end
					last = out.RightShoulder
				end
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
