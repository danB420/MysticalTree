--!strict
-- Creature behaviour (M2): server-owned agents driven by a 10 Hz state machine.
--   Idle/Wander -> Chase -> Windup (telegraph) -> Strike (charge/leap/dive) -> Recover -> Chase
--   Chase -> Flee (low HP retreat) -> Return (walks home, heals gradually once left alone)
-- A retreating creature can still be hit (dan 2026-12-20): a hit while it walks home turns it on the
-- attacker again, and while it keeps getting hit it ignores its leash. It only heals when left alone.
-- Aggression (GDD §9): Aggressive hunts on sight, Territorial guards a radius around its home, Defensive
-- fights back when hurt, Passive runs. Group alerts pull a capped number of same-species neighbours and
-- never chain. HP lives in attributes (HP/MaxHP) so clients can draw bars; the server decides everything.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SpeciesDefs = require(Shared.Content.Species)
local SpawnPools = require(Shared.Content.SpawnPools)
local RarityConfig = require(Shared.Config.Rarity)
local Net = require(Shared.Net.Net)
local Signal = require(Shared.Util.Signal)
local Character = require(script.Parent.Character)
local StatusEffects = require(script.Parent.StatusEffects)
local Mover = require(script.Mover)

type SpeciesDef = SpeciesDefs.SpeciesDef
type AttackDef = SpeciesDefs.AttackDef

local TICK = 0.1
local SLEEP_RADIUS = 320
local CREATURE_TAG = "Creature"
local SPAWN_PROTECT_SECONDS = 2
local RETURN_HEAL_PER_SECOND = 0.12 -- fraction of max HP
local HURT_GRACE = 6 -- seconds after a hit during which a creature ignores its leash and doesn't heal
local IDLE_REGEN_PER_SECOND = 0.04
local STAGGER_FRACTION = 0.15 -- one hit this big (of max HP) interrupts an interruptible windup
local STAGGER_SECONDS = 0.6
local ATTACK_GAP = 0.6 -- minimum time between two attacks of one creature
local REACTION_MIN, REACTION_MAX = 0.3, 1
local FLY_ROOT = 2.4 -- a flyer's root height above its feet (tools/worldgen/ForestCreatures)
local HOVER_HEIGHT = 13 -- flyers circle this high above their target
local FLUSH_LIMIT = 3 -- a flyer flushed this many times in FLUSH_WINDOW by one player turns on them
local FLUSH_WINDOW = 60
local FLUSH_GAP = 4 -- seconds before the same player counts as disturbing it again
local WANDER_STUCK, RETURN_STUCK = 12, 15 -- seconds before a blocked creature gives up (no pathfinding yet)
local VARIANT_CHANCE = 0.35 -- share of creatures that spawn in their second colour (<modelName>_B)
local THREAT_SWITCH = 1.3 -- a new attacker needs 30% more threat to pull the creature

export type State = "Idle" | "Wander" | "Chase" | "Windup" | "Strike" | "Recover" | "Flee" | "Return" | "Dead"

export type Agent = {
	id: number,
	species: SpeciesDef,
	model: Model,
	root: BasePart,
	body: Mover.Body,
	home: Vector3,
	perches: { Vector3 }?,
	state: State,
	hp: number,
	target: Player?,
	nextWander: number,
	ready: { [string]: number },
	nextAttack: number,
	atk: AttackDef?,
	phaseEnd: number,
	lockPos: Vector3,
	lockDir: Vector3,
	lastPos: Vector3,
	struck: { [Player]: boolean },
	engageAt: number,
	safeUntil: number,
	lastHurt: number,
	alerted: boolean,
	fled: boolean,
	flushBy: Player?,
	flushCount: number,
	flushStart: number,
	flushLast: number,
	stateAt: number,
	radius: number,
	threat: { [Player]: number },
	slowUntil: number,
}

local Creatures = {}
Creatures.Defeated = Signal.new() :: Signal.Signal<Agent, Player?>

local agents: { [number]: Agent } = {}
local nextId = 0
local folder: Folder
local rng = Random.new()

-- Helpers ------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

-- Ground under (x, z), and whether that is open water.
local function groundAt(x: number, z: number): (Vector3?, boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
	return hit and hit.Position, hit ~= nil and hit.Material == Enum.Material.Water
end

local function rootOf(player: Player?): BasePart?
	if not player then
		return nil
	end
	local _, _, root = Character.getAlive(player)
	return root
end

local function alivePlayers(): { { player: Player, root: BasePart } }
	local out = {}
	for _, p in Players:GetPlayers() do
		local _, _, root = Character.getAlive(p)
		if root then
			table.insert(out, { player = p, root = root })
		end
	end
	return out
end

local function nearestPlayer(pos: Vector3, within: number, flatOnly: boolean): (Player?, number)
	local best, bestD = nil, within
	for _, e in alivePlayers() do
		local d = if flatOnly then flatDist(e.root.Position, pos) else (e.root.Position - pos).Magnitude
		if d <= bestD then
			best, bestD = e.player, d
		end
	end
	return best, bestD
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

local function setState(a: Agent, s: State)
	if a.state ~= s then
		a.stateAt = os.clock()
	end
	a.state = s
	a.model:SetAttribute("State", s)
end

local function heal(a: Agent, fraction: number)
	local max = a.species.hp
	if a.hp < max then
		a.hp = math.min(max, a.hp + max * fraction)
		a.model:SetAttribute("HP", math.floor(a.hp + 0.5))
	end
end

-- Perches: the top of each tree crown near home (the world generator stores it as attribute PerchHeight).
local treeTops: { Vector3 }? = nil
local function allTreeTops(): { Vector3 }
	if treeTops then
		return treeTops
	end
	local tops = {}
	local world = Workspace:FindFirstChild("World")
	if world then
		for _, d in world:GetDescendants() do
			local h = d:GetAttribute("PerchHeight")
			if type(h) == "number" and d:IsA("Model") then
				table.insert(tops, d:GetPivot().Position + Vector3.new(0, h, 0))
			end
		end
	end
	treeTops = tops
	return tops
end

local function perchesNear(home: Vector3, radius: number): { Vector3 }
	local out = {}
	for _, p in allTreeTops() do
		if flatDist(p, home) <= radius then
			table.insert(out, p)
		end
	end
	return out
end

local function perchPoint(p: Vector3): Vector3
	return p + Vector3.new(0, FLY_ROOT, 0)
end

local function pickPerch(a: Agent, awayFrom: Vector3?): Vector3?
	local perches = a.perches
	if not perches or #perches == 0 then
		return nil
	end
	local best, bestScore = nil, -math.huge
	for _ = 1, 6 do
		local p = perches[rng:NextInteger(1, #perches)]
		local d = flatDist(p, a.root.Position)
		local score = if awayFrom then flatDist(p, awayFrom) else -math.abs(d - 50)
		if d > 15 and score > bestScore then
			best, bestScore = p, score
		end
	end
	return best and perchPoint(best)
end

-- Templates ----------------------------------------------------------------------------------------------

local function template(def: SpeciesDef): Model?
	local lib = ServerStorage:FindFirstChild("Creatures")
	local existing = lib and lib:FindFirstChild(def.modelName)
	if existing and existing:IsA("Model") and existing.PrimaryPart then
		return existing
	end
	warn(`[Creatures] missing template ServerStorage.Creatures.{def.modelName} for {def.id}`)
	return nil
end

-- Spawning -----------------------------------------------------------------------------------------------

local function spawnAgent(def: SpeciesDef, home: Vector3)
	local tpl = template(def)
	if not tpl then
		return
	end
	nextId += 1
	local variant = if rng:NextNumber() < VARIANT_CHANCE
		then (tpl.Parent :: Instance):FindFirstChild(def.modelName .. "_B")
		else nil
	local model = (if variant and variant:IsA("Model") then variant else tpl):Clone()
	model.Name = def.modelName
	local root = model.PrimaryPart :: BasePart
	local perches = if def.locomotion == "Fly" then perchesNear(home, def.wanderRadius) else nil
	local start = CFrame.new(home + Vector3.new(0, def.heightStuds / 2 + 0.5, 0))
	if perches and #perches > 0 then
		local p = perches[rng:NextInteger(1, #perches)]
		start = CFrame.new(p + Vector3.new(0, FLY_ROOT, 0))
	end
	model:PivotTo(start * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	model:SetAttribute("SpeciesId", def.id)
	model:SetAttribute("DisplayName", def.displayName)
	model:SetAttribute("MaxHP", def.hp)
	model:SetAttribute("HP", def.hp)
	model:SetAttribute("AgentId", nextId)
	CollectionService:AddTag(model, CREATURE_TAG)
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		hum.WalkSpeed = def.walkSpeed
	end
	local now = os.clock()
	local a: Agent = {
		id = nextId,
		species = def,
		model = model,
		root = root,
		body = Mover.new(model, root, def.locomotion),
		home = if perches and #perches > 0 then start.Position else home,
		perches = perches,
		state = "Idle",
		hp = def.hp,
		target = nil,
		nextWander = now + rng:NextNumber(1, 5),
		ready = {},
		nextAttack = 0,
		atk = nil,
		phaseEnd = 0,
		lockPos = Vector3.zero,
		lockDir = Vector3.zAxis,
		lastPos = root.Position,
		struck = {},
		engageAt = 0,
		safeUntil = now + SPAWN_PROTECT_SECONDS,
		lastHurt = -math.huge,
		alerted = false,
		fled = false,
		flushBy = nil,
		flushCount = 0,
		flushStart = 0,
		flushLast = 0,
		stateAt = now,
		radius = math.max(2, def.heightStuds * 0.3),
		threat = {},
		slowUntil = 0,
	}
	agents[a.id] = a
	setState(a, "Idle")
end

-- Engagement ---------------------------------------------------------------------------------------------

local beginFlee: (a: Agent, from: Vector3) -> ()

local function engage(a: Agent, player: Player, fromAlert: boolean)
	local now = os.clock()
	a.engageAt = now
	a.alerted = a.alerted or fromAlert
	-- reaction time, so a group never swings in perfect sync
	a.nextAttack = math.max(a.nextAttack, now + rng:NextNumber(REACTION_MIN, REACTION_MAX))
	local troot = rootOf(player)
	if a.species.aggression == "Passive" then
		if troot then
			beginFlee(a, troot.Position)
		end
	else
		if a.state ~= "Chase" and a.state ~= "Windup" and a.state ~= "Strike" and a.state ~= "Recover" then
			Net.fireAll("CombatEvent", { t = "alert", target = a.model, player = player.UserId })
		end
		a.target = player
		setState(a, "Chase")
	end
	-- Group alert: a capped number of idle same-species neighbours join. Alerted creatures never alert.
	if fromAlert or a.species.groupAlertRadius <= 0 then
		return
	end
	local n = 0
	for _, b in agents do
		if n >= a.species.maxReinforcements then
			break
		end
		if
			b ~= a
			and b.species == a.species
			and (b.state == "Idle" or b.state == "Wander")
			and (b.root.Position - a.root.Position).Magnitude <= a.species.groupAlertRadius
		then
			engage(b, player, true)
			n += 1
		end
	end
end

local function beginReturn(a: Agent)
	a.target = nil
	a.atk = nil
	a.model:SetAttribute("Telegraph", false)
	local speed = if a.species.locomotion == "Fly" then a.species.walkSpeed else a.species.walkSpeed * 1.4
	Mover.moveTo(a.body, a.home, speed)
	setState(a, "Return")
end

function beginFlee(a: Agent, from: Vector3)
	a.fled = true
	a.atk = nil
	a.model:SetAttribute("Telegraph", false)
	a.phaseEnd = os.clock() + math.max(a.species.fleeSeconds, 3)
	local speed = if a.species.fleeSpeed > 0 then a.species.fleeSpeed else a.species.runSpeed
	if a.species.locomotion == "Fly" then
		local p = pickPerch(a, from) or (a.root.Position + Vector3.new(0, 25, 0))
		Mover.moveTo(a.body, p, speed)
	else
		local away = flat(a.root.Position - from)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		Mover.moveTo(a.body, a.root.Position + away * speed * a.species.fleeSeconds, speed)
	end
	setState(a, "Flee")
end

-- Attacks ------------------------------------------------------------------------------------------------

local function hitPlayer(a: Agent, player: Player, atk: AttackDef, from: Vector3)
	if a.struck[player] then
		return
	end
	local troot = rootOf(player)
	if not troot then
		return
	end
	a.struck[player] = true
	a.engageAt = os.clock()
	if Character.isDodging(player) then -- dashed through it
		Character.dodged(player)
		return
	end
	Character.damage(player, a.species.attack * atk.damage, a.model)
	if atk.knockback then
		StatusEffects.apply(player, "Knockback", 0, atk.knockback, a.model, troot.Position - from)
	end
	local st = atk.status
	if st then
		StatusEffects.apply(player, st.kind, st.duration, st.magnitude, a.model)
	end
end

local function hitArea(a: Agent, atk: AttackDef, center: Vector3, radius: number)
	for _, e in alivePlayers() do
		if
			flatDist(e.root.Position, center) <= radius
			and math.abs(e.root.Position.Y - center.Y) < radius + 4
		then
			hitPlayer(a, e.player, atk, center)
		end
	end
end

local function telegraph(a: Agent, atk: AttackDef, extra: { [string]: any }?)
	local ev: { [string]: any } = {
		t = "telegraph",
		target = a.model,
		duration = atk.windup,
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

local function startAttack(a: Agent, atk: AttackDef, troot: BasePart, now: number)
	local pos = a.root.Position
	local tpos = troot.Position
	local dir = flat(tpos - pos)
	dir = if dir.Magnitude > 0.1 then dir.Unit else a.root.CFrame.LookVector
	a.atk = atk
	a.lockDir = dir
	a.lockPos = tpos
	a.struck = {}
	a.engageAt = now
	a.phaseEnd = now + atk.windup
	a.ready[atk.id] = now + atk.cooldown
	a.nextAttack = now + atk.windup + atk.recover + ATTACK_GAP + rng:NextNumber(0, 0.5)
	if a.species.locomotion == "Fly" then
		-- hover over the marked spot while winding up the dive
		Mover.moveTo(a.body, tpos + Vector3.new(0, HOVER_HEIGHT, 0) - dir * 6, a.species.runSpeed)
	else
		Mover.stop(a.body)
	end
	Mover.face(a.body, tpos)
	local kind = atk.kind
	if kind == "Slam" then
		telegraph(a, atk, { shape = "ring", pos = pos, radius = atk.radius })
	elseif kind == "Leap" or kind == "Swoop" then
		local ground = groundAt(tpos.X, tpos.Z) or tpos
		a.lockPos = ground
		telegraph(a, atk, { shape = "ring", pos = ground, radius = atk.radius })
	elseif kind == "Charge" then
		local len = atk.distance or atk.range
		telegraph(
			a,
			atk,
			{ shape = "lane", pos = pos, dir = dir, length = len, width = (atk.radius or 3) * 2 }
		)
	elseif kind == "Beam" then
		telegraph(a, atk, { shape = "lane", pos = pos, dir = dir, length = atk.range, width = 3 })
	else
		telegraph(a, atk)
	end
	setState(a, "Windup")
end

local function finishAttack(a: Agent, now: number)
	local atk = a.atk
	a.model:SetAttribute("Telegraph", false)
	a.phaseEnd = now + (if atk then atk.recover else 0.3)
	if a.species.locomotion == "Fly" then
		Mover.moveTo(a.body, a.root.Position + Vector3.new(0, 1, 0), 4) -- lingers low: the punish window
	else
		Mover.stop(a.body)
	end
	setState(a, "Recover")
end

-- Called when the windup ends.
local function resolveAttack(a: Agent, now: number)
	local atk = a.atk
	if not atk then
		setState(a, "Chase")
		return
	end
	local pos = a.root.Position
	local kind = atk.kind
	a.model:SetAttribute("Telegraph", false)
	if kind == "Melee" then
		local troot = rootOf(a.target)
		if troot and a.target then
			local to = flat(troot.Position - pos)
			local inFront = to.Magnitude < 1 or to.Unit:Dot(a.lockDir) > 0.35
			if to.Magnitude - a.radius <= atk.range + 1.5 and inFront then
				hitPlayer(a, a.target, atk, pos)
			end
		end
		finishAttack(a, now)
	elseif kind == "Slam" then
		hitArea(a, atk, pos, atk.radius or 8)
		Net.fireAll("CombatEvent", { t = "impact", pos = pos, radius = atk.radius, target = a.model })
		finishAttack(a, now)
	elseif kind == "Beam" then
		local tip = pos + a.lockDir * atk.range
		for _, e in alivePlayers() do
			if segDist(flat(e.root.Position), flat(pos), flat(tip)) <= 2.5 then
				hitPlayer(a, e.player, atk, pos)
				tip = pos + a.lockDir * flatDist(e.root.Position, pos)
			end
		end
		Net.fireAll("CombatEvent", { t = "beam", target = a.model, from = pos, to = tip })
		finishAttack(a, now)
	elseif kind == "Projectile" then
		local troot = rootOf(a.target)
		local aim = if troot then troot.Position else a.lockPos
		local land = groundAt(aim.X, aim.Z) or aim
		local speed = atk.speed or 35
		local travel = (land - pos).Magnitude / speed
		Net.fireAll("CombatEvent", {
			t = "projectile",
			target = a.model,
			from = pos,
			to = land,
			duration = travel,
			radius = atk.radius,
		})
		task.delay(travel, function()
			if agents[a.id] == a then
				a.struck = {}
				hitArea(a, atk, land, atk.radius or 4)
			end
		end)
		finishAttack(a, now)
	elseif kind == "Charge" then
		local len = atk.distance or atk.range
		a.lastPos = pos
		a.phaseEnd = now + len / (atk.speed or 40) + 0.2
		Mover.moveTo(a.body, pos + a.lockDir * len, atk.speed or 40)
		setState(a, "Strike")
	elseif kind == "Leap" then
		local hum = a.body.hum
		local to = flat(a.lockPos - pos)
		if to.Magnitude > 5 then
			to -= to.Unit * 3.5 -- land just short of the mark instead of on the player's head
		end
		local dist = math.min(to.Magnitude, atk.range)
		local t = math.clamp(dist / 30, 0.45, 0.9)
		local horiz = if to.Magnitude > 0.1 then to.Unit * (dist / t) else Vector3.zero
		if hum then
			hum.WalkSpeed = horiz.Magnitude
			hum:MoveTo(pos + horiz * t)
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		a.root.AssemblyLinearVelocity = horiz + Vector3.new(0, Workspace.Gravity * t / 2, 0)
		a.phaseEnd = now + t + 0.05
		setState(a, "Strike")
	elseif kind == "Swoop" then
		a.lastPos = pos
		local target = a.lockPos + Vector3.new(0, 2.5, 0)
		a.phaseEnd = now + (target - pos).Magnitude / (atk.speed or 50) + 0.25
		Mover.moveTo(a.body, target, atk.speed or 50)
		setState(a, "Strike")
	else
		finishAttack(a, now)
	end
end

local function strike(a: Agent, now: number)
	local atk = a.atk
	if not atk then
		setState(a, "Chase")
		return
	end
	local pos = a.root.Position
	if atk.kind == "Charge" or atk.kind == "Swoop" then
		local width = atk.radius or 4
		for _, e in alivePlayers() do
			if segDist(e.root.Position, a.lastPos, pos) <= width + 1 then
				hitPlayer(a, e.player, atk, pos)
			end
		end
		a.lastPos = pos
		if now >= a.phaseEnd or Mover.arrived(a.body, 2) then
			finishAttack(a, now)
		end
	elseif atk.kind == "Leap" then
		if now >= a.phaseEnd then
			hitArea(a, atk, pos, atk.radius or 6)
			Net.fireAll("CombatEvent", { t = "impact", pos = pos, radius = atk.radius, target = a.model })
			finishAttack(a, now)
		end
	else
		finishAttack(a, now)
	end
end

-- Brain --------------------------------------------------------------------------------------------------

local function pickAttack(a: Agent, d: number, now: number): AttackDef?
	if now < a.nextAttack then
		return nil
	end
	for _, atk in a.species.attacks do
		local edge = d - a.radius
		if now >= (a.ready[atk.id] or 0) and d >= atk.minRange and edge <= atk.range then
			return atk
		end
	end
	return nil
end

local function chaseMove(a: Agent, troot: BasePart, d: number)
	local def = a.species
	local pos = a.root.Position
	local tpos = troot.Position
	if def.locomotion == "Fly" then
		local side = flat(pos - tpos)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		Mover.moveTo(a.body, tpos + side * 10 + Vector3.new(0, HOVER_HEIGHT, 0), def.runSpeed)
		return
	end
	local band = def.keepAway
	if band then
		if d < band.min then
			local away = flat(pos - tpos)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			Mover.moveTo(a.body, pos + away * 8, def.runSpeed)
		elseif d > band.max then
			Mover.moveTo(a.body, tpos, def.runSpeed)
		else
			Mover.stop(a.body)
			Mover.face(a.body, tpos)
		end
		return
	end
	Mover.moveTo(a.body, tpos, def.runSpeed)
end

local function wander(a: Agent, now: number)
	local def = a.species
	if def.locomotion == "Fly" then
		local p = pickPerch(a, nil)
		if p then
			Mover.moveTo(a.body, p, def.walkSpeed)
			setState(a, "Wander")
		end
		a.nextWander = now + rng:NextNumber(18, 35)
		return
	end
	local ang = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(def.wanderRadius * 0.3, def.wanderRadius)
	local g, wet = groundAt(a.home.X + math.cos(ang) * r, a.home.Z + math.sin(ang) * r)
	if g and not wet then -- nobody strolls into the lake
		Mover.moveTo(a.body, g, def.walkSpeed)
		setState(a, "Wander")
	end
	a.nextWander = now + rng:NextNumber(4, 9)
end

local function think(a: Agent, now: number)
	local def = a.species
	local pos = a.root.Position
	local state = a.state
	if a.slowUntil > 0 and now >= a.slowUntil then
		a.slowUntil = 0
		a.body.speedMult = 1
	end
	if state == "Idle" or state == "Wander" then
		heal(a, IDLE_REGEN_PER_SECOND * TICK)
		if state == "Wander" and (Mover.arrived(a.body, 2) or now - a.stateAt > WANDER_STUCK) then
			Mover.stop(a.body)
			setState(a, "Idle")
		end
		if def.aggression == "Aggressive" then
			local p = nearestPlayer(pos, def.detectRadius, false)
			if p then
				engage(a, p, false)
				return
			end
		elseif def.aggression == "Territorial" then
			for _, e in alivePlayers() do
				if
					flatDist(e.root.Position, a.home) <= def.territoryRadius
					and (e.root.Position - pos).Magnitude <= def.detectRadius
				then
					engage(a, e.player, false)
					return
				end
			end
		end
		if def.flushRadius > 0 and a.state == "Idle" then
			local p = nearestPlayer(pos, def.flushRadius, true)
			if p then
				if a.flushBy ~= p or now - a.flushStart > FLUSH_WINDOW then
					a.flushBy, a.flushCount, a.flushStart = p, 0, now
				end
				if now - a.flushLast < FLUSH_GAP then
					return -- still the same disturbance
				end
				a.flushLast = now
				a.flushCount += 1
				if a.flushCount >= FLUSH_LIMIT then
					a.flushCount = 0
					engage(a, p, false) -- harassed one time too many: it turns on you
					return
				end
				local troot = rootOf(p)
				local perch = pickPerch(a, troot and troot.Position)
				if perch then
					Mover.moveTo(a.body, perch, def.runSpeed)
					setState(a, "Wander")
					a.nextWander = now + rng:NextNumber(18, 35)
				end
				return
			end
		end
		if now >= a.nextWander then
			wander(a, now)
		end
	elseif state == "Chase" then
		local troot = rootOf(a.target)
		local provoked = now - a.lastHurt < HURT_GRACE -- still being hit: no reason to give up
		local leashed = flatDist(pos, a.home) > def.leashRadius and not provoked
		if not troot or leashed or now - a.engageAt > def.pursuitSeconds then
			beginReturn(a)
			return
		end
		if def.fleeBelowHp > 0 and not a.fled and a.hp / def.hp < def.fleeBelowHp then
			beginFlee(a, troot.Position)
			return
		end
		local d = flatDist(pos, troot.Position)
		local atk = pickAttack(a, d, now)
		if atk then
			startAttack(a, atk, troot, now)
		else
			chaseMove(a, troot, d)
		end
	elseif state == "Windup" then
		local troot = rootOf(a.target)
		if not troot then
			a.model:SetAttribute("Telegraph", false)
			setState(a, "Chase")
			return
		end
		if now >= a.phaseEnd then
			resolveAttack(a, now)
		end
	elseif state == "Strike" then
		strike(a, now)
	elseif state == "Recover" then
		if now >= a.phaseEnd then
			a.atk = nil
			setState(a, "Chase")
		end
	elseif state == "Flee" then
		if now >= a.phaseEnd or Mover.arrived(a.body, 2) then
			beginReturn(a)
		end
	elseif state == "Return" then
		if now - a.lastHurt >= HURT_GRACE then
			heal(a, RETURN_HEAL_PER_SECOND * TICK)
		end
		if Mover.arrived(a.body, if def.locomotion == "Fly" then 2 else 6) then
			table.clear(a.threat)
			a.alerted = false
			a.fled = false
			setState(a, "Idle")
		elseif now - a.stateAt > RETURN_STUCK then
			-- blocked on the way home: settle here if someone is watching, else go straight home
			if nearestPlayer(pos, 90, false) then
				a.home = pos
			else
				a.model:PivotTo(CFrame.new(a.home + Vector3.new(0, def.heightStuds / 2 + 0.5, 0)))
			end
			Mover.stop(a.body)
			table.clear(a.threat)
			a.alerted, a.fled = false, false
			setState(a, "Idle")
		elseif not a.body.dest then
			Mover.moveTo(a.body, a.home, def.walkSpeed * 1.4)
		end
	end
end

-- Spawn spots fill by the species' wild rarity (Config/Rarity SpawnRarity): when a spot's timer comes up it
-- fills with `chance`, else waits another round, so rarer species show up less often and less predictably.
local function spawnDelay(def: SpeciesDef): number
	local sr = RarityConfig.SpawnRarity[def.spawnRarity] or RarityConfig.SpawnRarity.Common
	return def.respawnSeconds * sr.respawnMult * rng:NextNumber(0.7, 1.3)
end

local function trySpawn(def: SpeciesDef, home: Vector3)
	local sr = RarityConfig.SpawnRarity[def.spawnRarity] or RarityConfig.SpawnRarity.Common
	if rng:NextNumber() > sr.chance then
		task.delay(spawnDelay(def), trySpawn, def, home)
		return
	end
	local g = if def.locomotion == "Fly" then home else (groundAt(home.X, home.Z) or home)
	spawnAgent(def, g)
end

local function kill(a: Agent, killer: Player?)
	setState(a, "Dead")
	agents[a.id] = nil
	a.model:SetAttribute("HP", 0)
	a.model:SetAttribute("Telegraph", false)
	Mover.release(a.body)
	Net.fireAll("CombatEvent", { t = "death", target = a.model })
	Creatures.Defeated:Fire(a, killer)
	local def, home = a.species, a.home
	task.delay(1.2, function()
		a.model:Destroy()
	end)
	task.delay(spawnDelay(def), trySpawn, def, home)
end

-- Public API ---------------------------------------------------------------------------------------------

-- Combat entry point. Returns the damage actually applied.
function Creatures.applyDamage(a: Agent, amount: number, attacker: Player?): number
	local now = os.clock()
	if a.state == "Dead" or now < a.safeUntil then
		return 0
	end
	local applied = math.min(a.hp, amount)
	a.hp -= applied
	a.model:SetAttribute("HP", math.floor(a.hp + 0.5))
	if a.hp <= 0 then
		kill(a, attacker)
		return applied
	end
	a.engageAt = now
	a.lastHurt = now
	-- A heavy hit interrupts a normal attack's windup (GDD: normal attacks are interruptible).
	local atk = a.atk
	if a.state == "Windup" and atk and atk.interruptible and applied >= a.species.hp * STAGGER_FRACTION then
		a.model:SetAttribute("Telegraph", false)
		a.phaseEnd = now + STAGGER_SECONDS
		setState(a, "Recover")
		Net.fireAll("CombatEvent", { t = "interrupt", target = a.model })
	end
	if attacker then
		a.threat[attacker] = (a.threat[attacker] or 0) + applied
		if
			a.state == "Idle"
			or a.state == "Wander"
			or a.state == "Return" -- walking home and still hit: turn and fight (or flee again, if Passive)
			or (a.state == "Flee" and a.species.aggression == "Passive")
		then
			engage(a, attacker, false)
		elseif a.state == "Chase" and a.target ~= attacker then
			-- switch to whoever is hurting it most (or anyone, if the old target is gone)
			local cur = if a.target then a.threat[a.target] or 0 else 0
			if not rootOf(a.target) or a.threat[attacker] > cur * THREAT_SWITCH then
				a.target = attacker
			end
		end
	end
	return applied
end

function Creatures.fromModel(model: Instance?): Agent?
	local id = model and model:GetAttribute("AgentId")
	return if type(id) == "number" then agents[id] else nil
end

-- Crowd control from player abilities. A stun can't be renewed while one is active (no chains).
function Creatures.applyStatus(a: Agent, kind: string, duration: number, magnitude: number, dir: Vector3?)
	if a.state == "Dead" then
		return
	end
	local now = os.clock()
	if kind == "Stun" then
		if a.state == "Recover" and a.phaseEnd > now then
			return
		end
		a.model:SetAttribute("Telegraph", false)
		Mover.stop(a.body)
		a.phaseEnd = now + duration
		setState(a, "Recover")
		Net.fireAll("CombatEvent", { t = "interrupt", target = a.model })
	elseif kind == "Slow" then
		a.slowUntil = now + duration
		a.body.speedMult = 1 - math.clamp(magnitude, 0, 0.7)
		Net.fireAll("CombatEvent", { t = "status", target = a.model, kind = "Slow", duration = duration })
	elseif kind == "Knockback" and dir and a.body.hum then
		local flatDir = flat(dir)
		if flatDir.Magnitude > 1e-3 then
			a.root.AssemblyLinearVelocity = flatDir.Unit * magnitude + Vector3.new(0, 14, 0)
		end
	end
end

-- Living agents near a line from origin along dir (projectiles, beams), nearest first.
function Creatures.alongRay(
	origin: Vector3,
	dir: Vector3,
	range: number,
	width: number
): { { a: Agent, d: number } }
	local out = {}
	local tip = origin + dir.Unit * range
	for _, a in agents do
		if a.state ~= "Dead" and segDist(a.root.Position, origin, tip) <= width + a.radius then
			table.insert(out, { a = a, d = (a.root.Position - origin).Magnitude })
		end
	end
	table.sort(out, function(x, y)
		return x.d < y.d
	end)
	return out
end

-- Living agents whose edge is within radius of pos.
function Creatures.query(pos: Vector3, radius: number): { Agent }
	local out = {}
	for _, a in agents do
		if a.state ~= "Dead" and (a.root.Position - pos).Magnitude - a.radius <= radius then
			table.insert(out, a)
		end
	end
	return out
end

function Creatures.init()
	local world = Workspace:FindFirstChild("World")
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = world or Workspace
end

function Creatures.start()
	Mover.start()
	for _, sp in SpawnPools do
		local def = SpeciesDefs[sp.speciesId]
		if def then
			for i = 1, sp.count do
				local x, z = sp.x + (i - 1) * 9, sp.z + (i - 1) * 5
				local g = if def.locomotion == "Fly" then Vector3.new(x, 0, z) else groundAt(x, z)
				if g then
					trySpawn(def, g)
				end
			end
		end
	end
	while true do
		task.wait(TICK)
		local now = os.clock()
		local players = alivePlayers()
		for _, a in agents do
			local awake = a.state ~= "Idle" and a.state ~= "Wander"
			if not awake then
				for _, e in players do
					if (e.root.Position - a.root.Position).Magnitude < SLEEP_RADIUS then
						awake = true
						break
					end
				end
			end
			if awake then
				local ok, err = pcall(think, a, now)
				if not ok then
					warn(`[Creatures] {a.species.id} think error: {err}`)
				end
			end
		end
	end
end

return Creatures
