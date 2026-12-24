--!strict
-- Creature attacks: start (telegraph), resolve and strike, for every AttackKind in Content/Species.
-- The marks on the ground are the truth: what is drawn is what gets hit. All visuals reuse the CombatEvent types
-- telegraph / impact / projectile / beam (docs/CONTRACTS.md); `color` on them is optional for the client.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SpeciesDefs = require(Shared.Content.Species)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Parent.Character)
local StatusEffects = require(script.Parent.Parent.StatusEffects)
local Ground = require(script.Parent.Ground)
local Mover = require(script.Parent.Mover)
local Types = require(script.Parent.Types)

type Agent = Types.Agent
type AttackDef = SpeciesDefs.AttackDef
export type AttackHook = (
	agent: Agent,
	atk: AttackDef,
	target: Player?,
	center: Vector3,
	radius: number
) -> ()

local ATTACK_GAP = 0.6 -- minimum time between two attacks of one creature
local HOVER_HEIGHT = 13 -- flyers circle this high above their target
local BEAM_WIDTH = 3
local STAR_HEIGHT = 42 -- Volley: where the falling stars come from
local STAR_COLOR = Color3.fromRGB(255, 214, 110)
local POOL_COLOR = Color3.fromRGB(104, 176, 74)
local POOL_TICK = 1
local ENRAGE_WINDUP = 0.85 -- enraged creatures wind up a little faster

local Attacks = {}
Attacks.HoverHeight = HOVER_HEIGHT

local hooks: { AttackHook } = {}
local rng = Random.new()

function Attacks.addHook(fn: AttackHook)
	table.insert(hooks, fn)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

-- Distance from point p to segment a-b.
local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	if len2 < 1e-6 then
		return (p - a).Magnitude
	end
	local t = math.clamp((p - a):Dot(ab) / len2, 0, 1)
	return (p - (a + ab * t)).Magnitude
end
Attacks.segDist = segDist

-- The player's root if this creature may target them: alive, allowed here, and not in the hub's safe zone.
function Attacks.rootOf(a: Agent, player: Player?): BasePart?
	if not player or (a.allowed and not a.allowed(player)) then
		return nil
	end
	local _, _, root = Character.getAlive(player)
	if not root or Ground.inHub(root.Position) then
		return nil
	end
	return root
end

function Attacks.targets(a: Agent): { { player: Player, root: BasePart } }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = Attacks.rootOf(a, p)
		if root then
			table.insert(out, { player = p, root = root })
		end
	end
	return out
end

-- Clears everything an attack may have left on (used whenever one ends or is cut short).
function Attacks.cancel(a: Agent)
	a.hitsLeft = 0
	a.body.free = false
	a.model:SetAttribute("Telegraph", false)
	a.model:SetAttribute("Move", nil)
	a.model:SetAttribute("Attack", nil) -- a Recover without it is a stagger or a stun
end

-- Tells everyone who asked (companions) that an attack landed on an area.
function Attacks.resolved(a: Agent, atk: AttackDef, target: Player?, center: Vector3, radius: number)
	for _, fn in hooks do
		local ok, err = pcall(fn, a, atk, target, center, radius)
		if not ok then
			warn(`[Creatures] attack hook: {err}`)
		end
	end
end

local function runHooks(a: Agent, atk: AttackDef, center: Vector3, radius: number)
	Attacks.resolved(a, atk, a.target, center, radius)
end

type Struck = { [Player]: boolean }

local function hitPlayer(
	a: Agent,
	player: Player,
	atk: AttackDef,
	from: Vector3,
	struck: Struck,
	push: Vector3? -- knockback direction, else away from `from`
)
	if struck[player] then
		return
	end
	local troot = Attacks.rootOf(a, player)
	if not troot then
		return
	end
	struck[player] = true
	a.engageAt = os.clock()
	if Character.isDodging(player) then -- dashed through it
		Character.dodged(player)
		return
	end
	Character.damage(player, a.attack * atk.damage, a.model)
	if atk.knockback then
		StatusEffects.apply(player, "Knockback", 0, atk.knockback, a.model, push or (troot.Position - from))
	end
	local st = atk.status
	if st then
		StatusEffects.apply(player, st.kind, st.duration, st.magnitude, a.model)
	end
end

local function hitArea(a: Agent, atk: AttackDef, center: Vector3, radius: number, struck: Struck)
	for _, e in Attacks.targets(a) do
		if
			flatDist(e.root.Position, center) <= radius
			and math.abs(e.root.Position.Y - center.Y) < radius + 4
		then
			hitPlayer(a, e.player, atk, center, struck)
		end
	end
	runHooks(a, atk, center, radius)
end

local function impact(a: Agent, pos: Vector3, radius: number)
	Net.fireAll("CombatEvent", { t = "impact", pos = pos, radius = radius, target = a.model })
end

local function telegraph(a: Agent, atk: AttackDef, duration: number, extra: { [string]: any }?)
	local ev: { [string]: any } = {
		t = "telegraph",
		target = a.model,
		duration = duration,
		kind = atk.kind,
		name = atk.name,
	}
	if extra then
		for k, v in extra do
			ev[k] = v
		end
	end
	a.model:SetAttribute("Telegraph", true)
	Net.fireAll("CombatEvent", ev)
end

local function laneOf(a: Agent, atk: AttackDef, length: number): { [string]: any }
	local width = if atk.kind == "Beam" then BEAM_WIDTH else (atk.radius or 3) * 2
	return { shape = "lane", pos = a.root.Position, dir = a.lockDir, length = length, width = width }
end

local function ringAt(pos: Vector3, radius: number): { [string]: any }
	return { shape = "ring", pos = pos, radius = radius }
end

-- `seconds` = how long this part of an attack lasts: the client fits its animation to it.
local function setState(a: Agent, s: Types.State, seconds: number?)
	if a.state ~= s then
		a.stateAt = os.clock()
	end
	a.state = s
	a.model:SetAttribute("PhaseSeconds", seconds)
	a.model:SetAttribute("State", s)
end
Attacks.setState = setState

-- A puddle on the ground that poisons whoever stands in it. A plain replicated part, so late joiners see it too.
local function leavePool(a: Agent, pos: Vector3, pool: SpeciesDefs.PoolSpec)
	local holder = Instance.new("Model")
	holder.Name = "HexPuddle"
	for i = 1, 4 do -- one big blob and three small ones: an uneven edge
		local r = if i == 1 then pool.radius * 0.88 else pool.radius * rng:NextNumber(0.35, 0.5)
		local ang = i * 2.1 + rng:NextNumber(0, 0.8)
		local off = if i == 1 then 0 else pool.radius - r
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.SmoothPlastic
		p.Color = POOL_COLOR:Lerp(Color3.fromRGB(150, 214, 96), i * 0.12)
		p.Transparency = 0.3
		p.Size = Vector3.new(0.16 + i * 0.02, r * 2, r * 2)
		p.CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * off, 0.1, math.sin(ang) * off))
			* CFrame.Angles(0, 0, math.pi / 2)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = holder
	end
	holder.Parent = a.model.Parent
	Debris:AddItem(holder, pool.seconds)
	task.spawn(function()
		local untilT = os.clock() + pool.seconds
		task.wait(0.4)
		while os.clock() < untilT do
			for _, e in Attacks.targets(a) do
				if
					flatDist(e.root.Position, pos) <= pool.radius
					and math.abs(e.root.Position.Y - pos.Y) < 6 -- jumping over it helps a little
				then
					StatusEffects.apply(e.player, pool.kind, pool.duration, pool.magnitude, nil)
				end
			end
			task.wait(POOL_TICK)
		end
	end)
end

-- Aims at the target's position right now.
local function aimAt(a: Agent, tpos: Vector3)
	local dir = flat(tpos - a.root.Position)
	local look = flat(a.root.CFrame.LookVector)
	a.lockDir = if dir.Magnitude > 0.1
		then dir.Unit
		elseif look.Magnitude > 0.1 then look.Unit
		else Vector3.zAxis
	a.lockPos = tpos
end

function Attacks.start(a: Agent, atk: AttackDef, troot: BasePart, now: number)
	local tpos = troot.Position
	local windup = atk.windup * (if a.enraged then ENRAGE_WINDUP else 1)
	local cdMult = if a.enraged and a.species.enrage then a.species.enrage.cooldownMult else 1
	aimAt(a, tpos)
	local dir = a.lockDir
	a.atk = atk
	a.struck = {}
	a.engageAt = now
	a.hitsLeft = (atk.hits or 1) - 1
	a.phaseEnd = now + windup
	a.ready[atk.id] = now + atk.cooldown * cdMult
	a.nextAttack = now + windup + atk.recover + ATTACK_GAP + rng:NextNumber(0, 0.5)
	a.model:SetAttribute("Move", atk.move)
	a.model:SetAttribute("Attack", atk.kind)
	if a.species.locomotion == "Fly" then
		-- hover over the marked spot while winding up
		Mover.moveTo(a.body, tpos + Vector3.new(0, HOVER_HEIGHT, 0) - dir * 6, a.species.runSpeed)
	else
		Mover.stop(a.body)
	end
	Mover.face(a.body, tpos)
	local kind = atk.kind
	if kind == "Slam" or kind == "Spin" then
		telegraph(a, atk, windup, ringAt(a.root.Position, atk.radius or 8))
	elseif kind == "Leap" or kind == "Swoop" or kind == "Nova" or kind == "Burrow" then
		if kind == "Leap" then -- never marks a spot it can't reach
			local reach = math.min(flatDist(tpos, a.root.Position), atk.range + a.radius)
			tpos = a.root.Position + dir * reach + Vector3.new(0, tpos.Y - a.root.Position.Y, 0)
		end
		tpos = Ground.outsideHub(tpos)
		a.lockPos = Ground.floor(tpos.X, tpos.Z, tpos.Y) or tpos
		local total = windup + (if kind == "Burrow" then atk.seconds or 1 else 0)
		telegraph(a, atk, total, ringAt(a.lockPos, atk.radius or 6))
	elseif kind == "Charge" then
		local len = Ground.clampDash(a.root.Position, dir, atk.distance or atk.range)
		telegraph(a, atk, windup, laneOf(a, atk, len))
	elseif kind == "Beam" or kind == "Wave" then
		telegraph(a, atk, windup, laneOf(a, atk, atk.range))
	else
		telegraph(a, atk, windup)
	end
	setState(a, "Windup", windup)
end

local function finish(a: Agent, now: number)
	local atk = a.atk
	local move = a.model:GetAttribute("Move")
	Attacks.cancel(a)
	-- the client plays the follow-through until the creature moves on
	a.model:SetAttribute("Move", move)
	a.model:SetAttribute("Attack", if atk then atk.kind else nil)
	a.phaseEnd = now + (if atk then atk.recover else 0.3)
	a.nextAttack = math.max(a.nextAttack, a.phaseEnd + ATTACK_GAP * 0.5)
	if a.species.locomotion == "Fly" then
		Mover.moveTo(a.body, a.root.Position + Vector3.new(0, 1, 0), 4) -- lingers low: the punish window
	else
		Mover.stop(a.body)
	end
	setState(a, "Recover", a.phaseEnd - now)
end

local function volley(a: Agent, atk: AttackDef)
	local troot = Attacks.rootOf(a, a.target)
	local aim = if troot then troot.Position else a.lockPos
	local fall = atk.seconds or 1
	local radius = atk.radius or 5
	local points = { aim }
	for i = 2, atk.count or 3 do
		-- spread round the target in turn, so there is always a gap to run through
		local ang = i * 2.4 + rng:NextNumber(-0.4, 0.4)
		local r = (atk.spread or 12) * rng:NextNumber(0.6, 1)
		table.insert(points, aim + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r))
	end
	for i, p in points do
		task.delay((i - 1) * (atk.stagger or 0.2), function()
			if a.state == "Dead" then
				return
			end
			-- the last star follows the target: standing still in a gap is not safe forever
			local now = Attacks.rootOf(a, a.target)
			local at = if i == #points and now then now.Position else p
			local land = Ground.floor(at.X, at.Z, at.Y) or at
			Net.fireAll("CombatEvent", {
				t = "projectile",
				target = a.model,
				from = land + Vector3.new(rng:NextNumber(-10, 10), STAR_HEIGHT, rng:NextNumber(-10, 10)),
				to = land,
				duration = fall,
				radius = radius,
				color = STAR_COLOR,
			})
			task.delay(fall, function()
				if a.state ~= "Dead" then
					hitArea(a, atk, land, radius, {})
				end
			end)
		end)
	end
end

local function wave(a: Agent, atk: AttackDef)
	local from, dir = a.root.Position, a.lockDir
	local count = atk.count or 5
	local step = atk.range / count
	local width = atk.radius or 5
	local struck: Struck = {}
	local wind = atk.move == "gust"
	if wind then -- a blade of wind instead of bursts out of the ground
		Net.fireAll("CombatEvent", {
			t = "windblade",
			target = a.model,
			from = from,
			to = from + dir * atk.range,
			duration = count * (atk.stagger or 0.12),
			radius = width,
		})
	end
	for i = 1, count do
		task.delay((i - 1) * (atk.stagger or 0.12), function()
			if a.state == "Dead" then
				return
			end
			local mid = from + dir * (step * (i - 0.5))
			local at = Ground.floor(mid.X, mid.Z, mid.Y) or mid
			if not wind then
				impact(a, at, width)
			end
			for _, e in Attacks.targets(a) do
				local rel = flat(e.root.Position - from)
				local along = rel:Dot(dir)
				local across = (rel - dir * along).Magnitude
				if
					along >= step * (i - 1) - 1.5
					and along <= step * i + 1.5
					and across <= width + 0.5
					and math.abs(e.root.Position.Y - at.Y) < 12
				then
					hitPlayer(a, e.player, atk, from, struck, dir)
				end
			end
			if i == math.ceil(count / 2) then
				runHooks(a, atk, a.lockPos, width + 2) -- once per wave, where it was aimed
			end
		end)
	end
end

-- Called when the windup ends.
function Attacks.resolve(a: Agent, now: number)
	local atk = a.atk
	if not atk then
		Attacks.cancel(a)
		setState(a, "Chase")
		return
	end
	local pos = a.root.Position
	local kind = atk.kind
	a.model:SetAttribute("Telegraph", false)
	if kind == "Melee" then
		local troot = Attacks.rootOf(a, a.target)
		if troot and a.target then
			local to = flat(troot.Position - pos)
			local inFront = to.Magnitude < 1 or to.Unit:Dot(a.lockDir) > 0.35
			if to.Magnitude - a.radius <= atk.range + 1.5 and inFront then
				hitPlayer(a, a.target, atk, pos, a.struck)
			end
		end
		runHooks(a, atk, pos + a.lockDir * (a.radius + atk.range * 0.6), atk.range * 0.6 + 1)
		finish(a, now)
	elseif kind == "Slam" then
		impact(a, pos, atk.radius or 8)
		hitArea(a, atk, pos, atk.radius or 8, a.struck)
		finish(a, now)
	elseif kind == "Nova" then
		impact(a, a.lockPos, atk.radius or 8)
		hitArea(a, atk, a.lockPos, atk.radius or 8, a.struck)
		finish(a, now)
	elseif kind == "Volley" then
		volley(a, atk)
		finish(a, now)
	elseif kind == "Wave" then
		wave(a, atk)
		finish(a, now)
	elseif kind == "Beam" then
		local tip = pos + a.lockDir * atk.range
		for _, e in Attacks.targets(a) do
			if
				segDist(flat(e.root.Position), flat(pos), flat(tip)) <= 2.5
				and math.abs(e.root.Position.Y - pos.Y) < 12
			then
				hitPlayer(a, e.player, atk, pos, a.struck)
				tip = pos + a.lockDir * flatDist(e.root.Position, pos)
			end
		end
		Net.fireAll("CombatEvent", { t = "beam", target = a.model, from = pos, to = tip })
		runHooks(a, atk, a.lockPos, BEAM_WIDTH)
		finish(a, now)
	elseif kind == "Projectile" then
		local troot = Attacks.rootOf(a, a.target)
		local aim = if troot then troot.Position else a.lockPos
		local land = Ground.floor(aim.X, aim.Z, aim.Y) or aim
		local travel = (land - pos).Magnitude / (atk.speed or 35)
		Net.fireAll("CombatEvent", {
			t = "projectile",
			target = a.model,
			from = pos,
			to = land,
			duration = travel,
			radius = atk.radius,
		})
		task.delay(travel, function()
			if a.state ~= "Dead" then
				hitArea(a, atk, land, atk.radius or 4, {})
			end
		end)
		finish(a, now)
	elseif kind == "Charge" then
		local speed = atk.speed or 40
		local len = Ground.clampDash(pos, a.lockDir, atk.distance or atk.range)
		a.lastPos = pos
		a.phaseEnd = now + len / speed + 0.2
		-- the body's slow must not leave it short of the lane that was drawn
		Mover.moveTo(a.body, pos + a.lockDir * len, speed / math.max(0.3, a.body.speedMult))
		setState(a, "Strike", a.phaseEnd - now)
	elseif kind == "Leap" then
		local to = flat(a.lockPos - pos)
		if to.Magnitude > 5 then
			to -= to.Unit * 2.5 -- land just short of the mark instead of on the player's head
		end
		local dist = to.Magnitude
		local t = math.clamp(dist / 30, 0.45, 0.9)
		local horiz = if dist > 0.1 then to.Unit * (dist / t) else Vector3.zero
		local hum = a.body.hum
		a.body.dest = nil
		a.body.free = true -- a hopper's cycle must not stop it in the air
		if hum then
			hum.WalkSpeed = horiz.Magnitude
			hum:MoveTo(pos + horiz * t)
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		a.root.AssemblyLinearVelocity = horiz + Vector3.new(0, Workspace.Gravity * t / 2, 0)
		a.phaseEnd = now + t + 0.05
		setState(a, "Strike", a.phaseEnd - now)
	elseif kind == "Swoop" then
		a.lastPos = pos
		local target = a.lockPos + Vector3.new(0, 2.5, 0)
		a.phaseEnd = now + (target - pos).Magnitude / (atk.speed or 50) + 0.25
		Mover.moveTo(a.body, target, atk.speed or 50)
		setState(a, "Strike", a.phaseEnd - now)
	elseif kind == "Burrow" then
		local seconds = atk.seconds or 1
		a.phaseEnd = now + seconds
		a.nextPulse = now
		Mover.moveTo(a.body, a.lockPos, math.max(6, flatDist(a.lockPos, pos) / seconds * 1.1))
		setState(a, "Strike", a.phaseEnd - now)
	elseif kind == "Spin" then
		a.phaseEnd = now + (atk.seconds or 1.5)
		a.nextPulse = now
		setState(a, "Strike", a.phaseEnd - now)
	else
		finish(a, now)
	end
end

-- The next dash of a multi-hit charge: aims again and shows a new, shorter mark.
local function nextDash(a: Agent, atk: AttackDef, now: number): boolean
	local troot = Attacks.rootOf(a, a.target)
	if a.hitsLeft <= 0 or not troot then
		return false
	end
	a.hitsLeft -= 1
	a.struck = {}
	Mover.stop(a.body)
	aimAt(a, troot.Position)
	Mover.face(a.body, troot.Position)
	local windup = atk.rewindup or 0.4
	local len = Ground.clampDash(a.root.Position, a.lockDir, atk.distance or atk.range)
	telegraph(a, atk, windup, laneOf(a, atk, len))
	a.phaseEnd = now + windup
	a.nextAttack = math.max(a.nextAttack, a.phaseEnd + atk.recover)
	setState(a, "Windup", windup)
	return true
end

-- Every tick while an attack moves the creature.
function Attacks.strike(a: Agent, now: number)
	local atk = a.atk
	if not atk then
		Attacks.cancel(a)
		setState(a, "Chase")
		return
	end
	local pos = a.root.Position
	local kind = atk.kind
	if kind == "Charge" or kind == "Swoop" then
		local width = atk.radius or 4
		for _, e in Attacks.targets(a) do
			if segDist(e.root.Position, a.lastPos, pos) <= width + 1 then
				hitPlayer(a, e.player, atk, pos, a.struck)
			end
		end
		a.lastPos = pos
		if now >= a.phaseEnd or Mover.arrived(a.body, 2) then
			runHooks(a, atk, a.lockPos, width + 2) -- once per dash, where it was aimed
			if not (kind == "Charge" and nextDash(a, atk, now)) then
				finish(a, now)
			end
		end
	elseif kind == "Leap" then
		if now >= a.phaseEnd then
			local radius = atk.radius or 6
			-- lands on its mark unless something stopped it on the way
			local at = if flatDist(pos, a.lockPos) <= 6 then a.lockPos else pos
			impact(a, at, radius)
			hitArea(a, atk, at, radius, a.struck)
			if atk.pool then
				leavePool(a, Ground.floor(at.X, at.Z, at.Y) or at, atk.pool)
			end
			finish(a, now)
		end
	elseif kind == "Burrow" then
		if now >= a.nextPulse then
			a.nextPulse = now + (atk.stagger or 0.2)
			impact(a, pos, 2.5) -- the trail of loose earth above it
		end
		if now >= a.phaseEnd then
			if flatDist(pos, a.lockPos) > 2 then
				-- under ground nothing is in the way: it always comes up inside its mark
				local up = a.root.Size.Y / 2 + (if a.body.hum then a.body.hum.HipHeight else 0)
				a.model:PivotTo(CFrame.new(a.lockPos + Vector3.new(0, up + 0.2, 0)) * a.root.CFrame.Rotation)
			end
			impact(a, a.lockPos, atk.radius or 8)
			hitArea(a, atk, a.lockPos, atk.radius or 8, a.struck)
			finish(a, now)
		end
	elseif kind == "Spin" then
		local troot = Attacks.rootOf(a, a.target)
		if troot then
			local goal = Ground.outsideHub(troot.Position)
			if flatDist(goal, pos) > a.radius + 1 then
				Mover.moveTo(a.body, goal, atk.speed or 10)
			end
		end
		if now >= a.nextPulse then
			a.nextPulse = now + (atk.stagger or 0.5)
			impact(a, pos, atk.radius or 7)
			hitArea(a, atk, pos, atk.radius or 7, {})
		end
		if now >= a.phaseEnd then
			finish(a, now)
		end
	else
		finish(a, now)
	end
end

return Attacks
