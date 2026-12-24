--!strict
-- Creature behaviour (M2): server-owned agents driven by a 10 Hz state machine.
--   Idle/Wander -> Chase -> Windup (telegraph) -> Strike (charge/leap/dive) -> Recover -> Chase
--   Chase -> Flee (low HP retreat) -> Return (walks home, heals gradually once left alone)
-- A retreating creature can still be hit (dan 2026-12-20): a hit while it walks home turns it on the
-- attacker again, and while it keeps getting hit it ignores its leash. It only heals when left alone.
-- Aggression (GDD §9): Aggressive hunts on sight, Territorial guards a radius around its home, Defensive
-- fights back when hurt, Passive runs. Group alerts pull a capped number of same-species neighbours (or members
-- of the same spawn group) and never chain. The hub is safe: creatures neither enter it nor fight anyone in it.
-- HP lives in attributes (HP/MaxHP/Level/Tier) so clients can draw bars; the server decides everything.
-- Parts: Attacks (telegraph/resolve), Spawner (groups), Pather (ways round obstacles), Mover (bodies), Ground.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SpeciesDefs = require(Shared.Content.Species)
local SpawnPools = require(Shared.Content.SpawnPools)
local Net = require(Shared.Net.Net)
local Signal = require(Shared.Util.Signal)
local Character = require(script.Parent.Character)
local Attacks = require(script.Attacks)
local Ground = require(script.Ground)
local Mover = require(script.Mover)
local Pather = require(script.Pather)
local Spawner = require(script.Spawner)
local Types = require(script.Types)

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
local REACTION_MIN, REACTION_MAX = 0.3, 1
local FLY_ROOT = 2.4 -- a flyer's root height above its feet (tools/worldgen/ForestCreatures)
local FLUSH_LIMIT = 3 -- a flyer flushed this many times in FLUSH_WINDOW by one player turns on them
local FLUSH_WINDOW = 60
local FLUSH_GAP = 4 -- seconds before the same player counts as disturbing it again
local WANDER_SECONDS = 12 -- a stroll that takes longer than this is over
local STUN_IMMUNITY = 1.5 -- seconds after a stun during which a creature can't be stunned again
local MAX_STUN = 3
local POISON_TICK = 0.5
local COMPANION_THREAT = 0.5 -- companions pull a creature's attention half as hard as their owner's own hits
local LEVEL_MIN, LEVEL_MAX = 1, 12
local FALLBACK_MODEL, FALLBACK_HEIGHT = "GiganticRabbit", 10 -- stands in for a model that doesn't exist yet
local RESIST_DEFAULT: { [string]: { [string]: number } } = {
	Normal = {},
	Elite = { Stun = 0.5, Slow = 0.5, Knockback = 0.5, Poison = 0.5 },
	Boss = { Stun = 1, Slow = 0.5, Knockback = 1, Poison = 0.5 },
}
local VARIANT_CHANCE = 0.35 -- share of creatures that spawn in their second colour (<modelName>_B)
local THREAT_SWITCH = 1.3 -- a new attacker needs 30% more threat to pull the creature

export type State = Types.State
export type Agent = Types.Agent
export type SpawnOptions = {
	respawn: boolean?, -- comes back at the same place after the species' respawn time
	allowed: ((Player) -> boolean)?, -- everyone else can't hurt it and is ignored by it
	hpScale: number?,
	brain: boolean?, -- false: the caller drives it (Systems/Bosses); damage, effects and poison still work
	level: number?, -- default: the species' native level (its numbers unchanged)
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

local rootOf = Attacks.rootOf
local segDist = Attacks.segDist
local setState = Attacks.setState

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

-- Closest player this creature may target.
local function nearestTarget(a: Agent, within: number, flatOnly: boolean): Player?
	local best, bestD = nil, within
	local pos = a.root.Position
	for _, e in Attacks.targets(a) do
		local d = if flatOnly then flatDist(e.root.Position, pos) else (e.root.Position - pos).Magnitude
		if d <= bestD then
			best, bestD = e.player, d
		end
	end
	return best
end

local function playerWithin(pos: Vector3, radius: number): boolean
	for _, e in alivePlayers() do
		if (e.root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	return false
end

local function resistOf(a: Agent, kind: string): number
	local own = a.species.statusResist
	if own and own[kind] then
		return own[kind]
	end
	return RESIST_DEFAULT[a.species.tier or "Normal"][kind] or 0
end

-- Speed and attack from slows, level and enrage together.
local function refreshPower(a: Agent)
	local fury = if a.enraged then a.species.enrage else nil
	a.body.speedMult = a.slowMult * (if fury then fury.speedMult else 1)
	a.attack = a.species.attack
		* SpawnPools.attackScale(a.level, a.species.nativeLevel)
		* (if fury then fury.attackMult else 1)
end

local function heal(a: Agent, fraction: number)
	local max = a.maxHp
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
		if flatDist(p, home) <= radius and not Ground.inHub(p) then
			table.insert(out, p)
		end
	end
	if #out == 0 then -- no trees here: it rests on the ground instead
		for i = 0, 3 do
			local at = home + Vector3.new(math.cos(i * 1.6), 0, math.sin(i * 1.6)) * radius * 0.4
			local floor, wet = Ground.floor(at.X, at.Z, at.Y)
			if floor and not wet and not Ground.inHub(floor) then
				table.insert(out, floor)
			end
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

local warned: { [string]: boolean } = {}

-- The species' model, and the scale it needs (1 unless another model has to stand in).
local function template(def: SpeciesDef): (Model?, number)
	local lib = ServerStorage:FindFirstChild("Creatures")
	local existing = lib and lib:FindFirstChild(def.modelName)
	if existing and existing:IsA("Model") and existing.PrimaryPart then
		return existing, 1
	end
	if not warned[def.modelName] then
		warned[def.modelName] = true
		warn(`[Creatures] missing template ServerStorage.Creatures.{def.modelName} for {def.id}`)
	end
	local standIn = lib and lib:FindFirstChild(FALLBACK_MODEL)
	if standIn and standIn:IsA("Model") and standIn.PrimaryPart then
		return standIn, def.heightStuds / FALLBACK_HEIGHT
	end
	return nil, 1
end

-- Spawning -----------------------------------------------------------------------------------------------

local function newAgent(
	def: SpeciesDef,
	home: Vector3,
	level: number,
	hpScale: number,
	allowed: ((Player) -> boolean)?
): Agent?
	local tpl, scale = template(def)
	if not tpl then
		return nil
	end
	nextId += 1
	local variant = if rng:NextNumber() < VARIANT_CHANCE
		then (tpl.Parent :: Instance):FindFirstChild(tpl.Name .. "_B")
		else nil
	local model = (if variant and variant:IsA("Model") then variant else tpl):Clone()
	model.Name = def.modelName
	local root = model.PrimaryPart :: BasePart
	local hum = model:FindFirstChildOfClass("Humanoid")
	if scale ~= 1 then
		local hip = if hum then hum.HipHeight else 0
		model:ScaleTo(scale)
		if hum then
			hum.HipHeight = hip * scale
		end
	end
	local perches = if def.locomotion == "Fly" then perchesNear(home, def.wanderRadius) else nil
	local stand = if hum then hum.HipHeight + root.Size.Y / 2 else def.heightStuds / 2
	local start = CFrame.new(home + Vector3.new(0, stand + 0.3, 0))
	if perches and #perches > 0 then
		start = CFrame.new(perchPoint(perches[rng:NextInteger(1, #perches)]))
	end
	local maxHp = math.floor(def.hp * SpawnPools.hpScale(level, def.nativeLevel) * hpScale + 0.5)
	model:PivotTo(start * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	model:SetAttribute("SpeciesId", def.id)
	model:SetAttribute("DisplayName", def.displayName)
	model:SetAttribute("Level", level)
	model:SetAttribute("Tier", def.tier or "Normal")
	model:SetAttribute("MaxHP", maxHp)
	model:SetAttribute("HP", maxHp)
	model:SetAttribute("AgentId", nextId)
	if def.motion and not model:GetAttribute("Motion") then
		model:SetAttribute("Motion", def.motion)
	end
	CollectionService:AddTag(model, CREATURE_TAG)
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		hum.WalkSpeed = def.walkSpeed
	end
	local now = os.clock()
	local a: Agent = {
		id = nextId,
		species = def,
		level = level,
		rewardScale = SpawnPools.rewardScale(level, def.nativeLevel),
		maxHp = maxHp,
		attack = def.attack * SpawnPools.attackScale(level, def.nativeLevel),
		model = model,
		root = root,
		body = Mover.new(model, root, def.locomotion),
		path = Pather.new(root.Position),
		home = if perches and #perches > 0 then start.Position else home,
		perches = perches,
		state = "Idle",
		hp = maxHp,
		target = nil,
		nextWander = now + rng:NextNumber(1, 5),
		ready = {},
		nextAttack = 0,
		atk = nil,
		forced = nil,
		hitsLeft = 0,
		nextPulse = 0,
		phaseEnd = 0,
		lockPos = Vector3.zero,
		lockDir = Vector3.zAxis,
		moveGoal = home,
		moveSpeed = def.walkSpeed,
		giveUpAt = 0,
		lastPos = root.Position,
		struck = {},
		engageAt = 0,
		safeUntil = now + SPAWN_PROTECT_SECONDS,
		lastHurt = -math.huge,
		alerted = false,
		fled = false,
		enraged = false,
		flushBy = nil,
		flushCount = 0,
		flushStart = 0,
		flushLast = 0,
		stateAt = now,
		radius = math.max(2, def.heightStuds * 0.3),
		threat = {},
		contributors = {},
		slowUntil = 0,
		slowMult = 1,
		stunImmuneUntil = 0,
		nextResist = 0,
		poison = nil,
		allowed = allowed,
		group = nil,
		brain = true,
		asleep = false,
		wakeCheck = now + 2 + rng:NextNumber(), -- lands and settles before it may sleep
		onEnd = nil,
	}
	agents[a.id] = a
	setState(a, "Idle")
	return a
end

-- Engagement ---------------------------------------------------------------------------------------------

local beginFlee: (a: Agent, from: Vector3) -> ()

local function engage(a: Agent, player: Player, fromAlert: boolean)
	local now = os.clock()
	local troot = rootOf(a, player)
	if not troot then
		-- hurt by someone it can't fight (shooting from inside the hub): back off
		local _, _, root = Character.getAlive(player)
		if root and not fromAlert then
			beginFlee(a, root.Position)
		end
		return
	end
	if a.state == "Idle" or a.state == "Wander" then -- a new fight: specials are held back at first
		for _, atk in a.species.attacks do
			if atk.openDelay then
				a.ready[atk.id] = math.max(a.ready[atk.id] or 0, now + atk.openDelay)
			end
		end
	end
	Pather.reset(a.path)
	a.engageAt = now
	a.alerted = a.alerted or fromAlert
	-- reaction time, so a group never swings in perfect sync
	a.nextAttack = math.max(a.nextAttack, now + rng:NextNumber(REACTION_MIN, REACTION_MAX))
	if a.species.aggression == "Passive" then
		beginFlee(a, troot.Position)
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
			and (b.species == a.species or (a.group ~= nil and b.group == a.group))
			and (b.state == "Idle" or b.state == "Wander")
			and (b.root.Position - a.root.Position).Magnitude <= a.species.groupAlertRadius
		then
			engage(b, player, true)
			n += 1
		end
	end
end

local function beginReturn(a: Agent)
	Attacks.cancel(a)
	Pather.reset(a.path)
	a.target = nil
	a.atk = nil
	a.forced = nil
	a.moveGoal = a.home
	a.moveSpeed = if a.species.locomotion == "Fly" then a.species.walkSpeed else a.species.walkSpeed * 1.4
	local now = os.clock()
	a.giveUpAt = now + 15 + flatDist(a.root.Position, a.home) / a.moveSpeed * 2.5
	setState(a, "Return")
end

function beginFlee(a: Agent, from: Vector3)
	Attacks.cancel(a)
	Pather.reset(a.path)
	a.fled = true
	a.atk = nil
	a.phaseEnd = os.clock() + math.max(a.species.fleeSeconds, 3)
	local speed = if a.species.fleeSpeed > 0 then a.species.fleeSpeed else a.species.runSpeed
	a.moveSpeed = speed
	if a.species.locomotion == "Fly" then
		a.moveGoal = pickPerch(a, from) or (a.root.Position + Vector3.new(0, 25, 0))
	else
		local away = flat(a.root.Position - from)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		a.moveGoal = Ground.outsideHub(a.root.Position + away * speed * math.max(a.species.fleeSeconds, 3))
	end
	setState(a, "Flee")
end

-- Back home (or settled where it is): the fight is forgotten.
local function settle(a: Agent)
	Mover.stop(a.body)
	Pather.reset(a.path)
	table.clear(a.threat)
	table.clear(a.contributors)
	a.alerted, a.fled = false, false
	if a.enraged then
		a.enraged = false
		a.model:SetAttribute("Enraged", nil)
		refreshPower(a)
	end
	setState(a, "Idle")
end

-- Brain --------------------------------------------------------------------------------------------------

local function pickAttack(a: Agent, d: number, now: number): AttackDef?
	local forced = a.forced
	if forced then
		a.forced = nil
		return forced
	end
	if now < a.nextAttack then
		return nil
	end
	local edge = d - a.radius
	for _, atk in a.species.attacks do
		if
			now >= (a.ready[atk.id] or 0)
			and d >= atk.minRange
			and edge <= atk.range
			and (a.enraged or not atk.enrageOnly)
		then
			return atk
		end
	end
	return nil
end

local function chaseMove(a: Agent, troot: BasePart, d: number, now: number)
	local def = a.species
	local pos = a.root.Position
	local tpos = troot.Position
	if def.locomotion == "Fly" then
		local side = flat(pos - tpos)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		Mover.moveTo(a.body, tpos + side * 10 + Vector3.new(0, Attacks.HoverHeight, 0), def.runSpeed)
		return
	end
	local band = def.keepAway
	if band and d < band.min then
		local away = flat(pos - tpos)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		Pather.steer(a.path, a.body, pos + away * 8, def.runSpeed, now)
		return
	end
	-- close enough: stand and face them instead of pushing against them
	if d <= (if band then band.max else a.radius + 2.5) then
		Mover.stop(a.body)
		Mover.face(a.body, tpos)
		return
	end
	Pather.steer(a.path, a.body, tpos, def.runSpeed, now)
end

local function wander(a: Agent, now: number)
	local def = a.species
	a.moveSpeed = def.walkSpeed
	if def.locomotion == "Fly" then
		local p = pickPerch(a, nil)
		if p then
			a.moveGoal = p
			a.giveUpAt = now + WANDER_SECONDS
			setState(a, "Wander")
		end
		a.nextWander = now + rng:NextNumber(18, 35)
		return
	end
	local ang = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(def.wanderRadius * 0.3, def.wanderRadius)
	local g, wet = Ground.floor(a.home.X + math.cos(ang) * r, a.home.Z + math.sin(ang) * r, a.root.Position.Y)
	if g and not wet then -- nobody strolls into the lake
		Pather.reset(a.path)
		a.moveGoal = Ground.outsideHub(g)
		a.giveUpAt = now + WANDER_SECONDS
		setState(a, "Wander")
	end
	a.nextWander = now + rng:NextNumber(4, 9)
end

local function near(a: Agent, goal: Vector3, tol: number): boolean
	local delta = goal - a.root.Position
	return (if a.species.locomotion == "Fly" then delta else flat(delta)).Magnitude <= tol
end

local FURY = Color3.fromRGB(255, 70, 150)

-- The runes flare up: stronger and faster, opening with its signature move.
local function enrage(a: Agent)
	local e = a.species.enrage
	if not e or a.enraged then
		return
	end
	a.enraged = true
	a.model:SetAttribute("Enraged", true)
	local glow = a.model:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Color = glow.Color:Lerp(FURY, 0.65)
	end
	refreshPower(a)
	for _, atk in a.species.attacks do
		if atk.id == e.openWith then
			a.forced = atk
		end
	end
end

local function think(a: Agent, now: number)
	local def = a.species
	local pos = a.root.Position
	local state = a.state
	if a.slowUntil > 0 and now >= a.slowUntil then
		a.slowUntil = 0
		a.slowMult = 1
		refreshPower(a)
	end
	if state == "Idle" or state == "Wander" then
		heal(a, IDLE_REGEN_PER_SECOND * TICK)
		if state == "Wander" then
			if near(a, a.moveGoal, 2.5) or now > a.giveUpAt then
				if def.locomotion ~= "Fly" then
					Mover.stop(a.body) -- a flyer keeps gliding onto its perch
				end
				setState(a, "Idle")
			else
				Pather.steer(a.path, a.body, a.moveGoal, a.moveSpeed, now)
			end
		end
		if def.aggression == "Aggressive" then
			local p = nearestTarget(a, def.detectRadius, false)
			if p then
				engage(a, p, false)
				return
			end
		elseif def.aggression == "Territorial" then
			for _, e in Attacks.targets(a) do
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
			local p = nearestTarget(a, def.flushRadius, true)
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
				local troot = rootOf(a, p)
				local perch = pickPerch(a, troot and troot.Position)
				if perch then
					a.moveGoal, a.moveSpeed = perch, def.runSpeed
					a.giveUpAt = now + WANDER_SECONDS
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
		local troot = rootOf(a, a.target)
		local provoked = now - a.lastHurt < HURT_GRACE -- still being hit: no reason to give up
		local leashed = flatDist(pos, a.home) > def.leashRadius and not provoked
		if not troot or leashed or now - a.engageAt > def.pursuitSeconds then
			beginReturn(a)
			return
		end
		if def.fleeBelowHp > 0 and not a.fled and a.hp / a.maxHp < def.fleeBelowHp then
			beginFlee(a, troot.Position)
			return
		end
		local d = flatDist(pos, troot.Position)
		local atk = pickAttack(a, d, now)
		if atk then
			Pather.reset(a.path)
			Attacks.start(a, atk, troot, now)
		else
			chaseMove(a, troot, d, now)
		end
	elseif state == "Windup" then
		local troot = rootOf(a, a.target)
		if not troot then
			Attacks.cancel(a)
			setState(a, "Chase")
			return
		end
		if now >= a.phaseEnd then
			Attacks.resolve(a, now)
		end
	elseif state == "Strike" then
		Attacks.strike(a, now)
	elseif state == "Recover" then
		if now >= a.phaseEnd then
			a.atk = nil
			Attacks.cancel(a)
			if a.target then
				setState(a, "Chase")
			else
				beginReturn(a) -- stunned while it was minding its own business
			end
		end
	elseif state == "Flee" then
		if now >= a.phaseEnd or near(a, a.moveGoal, 2.5) then
			beginReturn(a)
		else
			Pather.steer(a.path, a.body, a.moveGoal, a.moveSpeed, now)
		end
	elseif state == "Return" then
		if now - a.lastHurt >= HURT_GRACE then
			heal(a, RETURN_HEAL_PER_SECOND * TICK)
		end
		if near(a, a.home, if def.locomotion == "Fly" then 2.5 else 6) then
			settle(a)
		elseif now > a.giveUpAt then
			-- no way home: settle here if someone is watching, else go straight there
			if playerWithin(pos, 90) then
				a.home = pos - Vector3.new(0, a.root.Size.Y / 2, 0)
			else
				a.model:PivotTo(CFrame.new(a.home + Vector3.new(0, def.heightStuds / 2 + 0.5, 0)))
			end
			settle(a)
		else
			Pather.steer(a.path, a.body, a.home, a.moveSpeed, now)
		end
	end
end

local function remove(a: Agent, died: boolean)
	agents[a.id] = nil
	Mover.release(a.body)
	Pather.reset(a.path)
	local onEnd = a.onEnd
	if onEnd then
		onEnd(died)
	end
end

-- Nobody struck the last blow (poison after its owner left): whoever did the most gets the credit.
local function topContributor(a: Agent): Player?
	local best, bestD = nil, 0
	for p, d in a.contributors do
		if d > bestD and p.Parent == Players then
			best, bestD = p, d
		end
	end
	return best
end

local function kill(a: Agent, killer: Player?)
	Attacks.cancel(a)
	setState(a, "Dead")
	a.model:SetAttribute("HP", 0)
	Net.fireAll("CombatEvent", { t = "death", target = a.model })
	remove(a, true)
	Creatures.Defeated:Fire(a, killer or topContributor(a))
	task.delay(1.2, function()
		a.model:Destroy()
	end)
end

local function wake(a: Agent)
	if a.asleep then
		a.asleep = false
		Mover.setAsleep(a.body, false)
	end
	a.wakeCheck = os.clock() + 3
end

-- Public API ---------------------------------------------------------------------------------------------

-- Combat entry point. Returns the damage actually applied. A companion's hit passes its owner as attacker and
-- fromCompanion = true: the owner gets the kill and the credit, the creature just minds it less.
function Creatures.applyDamage(a: Agent, amount: number, attacker: Player?, fromCompanion: boolean?): number
	local now = os.clock()
	if a.state == "Dead" or now < a.safeUntil or amount ~= amount or amount <= 0 then
		return 0
	end
	if attacker and a.allowed and not a.allowed(attacker) then
		return 0
	end
	wake(a)
	local applied = math.min(a.hp, amount)
	a.hp -= applied
	a.model:SetAttribute("HP", math.floor(a.hp + 0.5))
	if attacker then
		a.contributors[attacker] = (a.contributors[attacker] or 0) + applied
	end
	if a.hp <= 0 then
		kill(a, attacker)
		return applied
	end
	a.engageAt = now
	a.lastHurt = now
	if not a.brain then
		if attacker then
			a.threat[attacker] = (a.threat[attacker] or 0) + applied
		end
		return applied
	end
	local fury = a.species.enrage
	if fury and not a.enraged and a.hp / a.maxHp < fury.below then
		enrage(a)
	end
	-- A heavy hit interrupts a normal attack's windup (GDD: normal attacks are interruptible).
	local atk = a.atk
	if a.state == "Windup" and atk and atk.interruptible and applied >= a.maxHp * STAGGER_FRACTION then
		Attacks.cancel(a)
		a.phaseEnd = now + STAGGER_SECONDS
		setState(a, "Recover", a.phaseEnd - now)
		Net.fireAll("CombatEvent", { t = "interrupt", target = a.model })
	end
	if attacker then
		local weight = if fromCompanion then COMPANION_THREAT else 1
		a.threat[attacker] = (a.threat[attacker] or 0) + applied * weight
		if
			a.state == "Idle"
			or a.state == "Wander"
			or a.state == "Return" -- walking home and still hit: turn and fight (or flee again, if Passive)
			or (a.state == "Flee" and a.species.aggression == "Passive")
		then
			engage(a, attacker, false)
		elseif not a.target and rootOf(a, attacker) then
			a.target = attacker -- hit while stunned out of its daydream
		elseif a.state == "Chase" and a.target ~= attacker and rootOf(a, attacker) then
			-- switch to whoever is hurting it most (or anyone, if the old target is gone)
			local cur = if a.target then a.threat[a.target] or 0 else 0
			if not rootOf(a, a.target) or a.threat[attacker] > cur * THREAT_SWITCH then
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

-- Effects from player weapons and companions. Elites shrug off half, bosses can't be stunned or pushed
-- (SpeciesDef.statusResist). After a stun a creature can't be stunned again for a moment, so stuns never chain.
-- magnitude: Slow = fraction of speed, Knockback = studs/s, Poison = damage per second. `source` is credited for
-- poison damage.
function Creatures.applyStatus(
	a: Agent,
	kind: string,
	duration: number,
	magnitude: number,
	dir: Vector3?,
	source: Player?,
	fromCompanion: boolean?
)
	if a.state == "Dead" or (source and a.allowed and not a.allowed(source)) then
		return
	end
	local now = os.clock()
	local keep = 1 - math.clamp(resistOf(a, kind), 0, 1)
	if not a.brain and (kind == "Stun" or kind == "Knockback") then
		keep = 0 -- its own system decides when it stops
	end
	if keep <= 0 then
		if now >= a.nextResist then
			a.nextResist = now + 1.5
			Net.fireAll("CombatEvent", { t = "status", target = a.model, kind = "Resist", duration = 0.7 })
		end
		return
	end
	wake(a)
	if kind == "Stun" then
		if now < a.stunImmuneUntil then
			return
		end
		local atk = a.atk
		local tough = a.species.tier ~= nil and a.species.tier ~= "Normal"
		if tough and atk and not atk.interruptible and (a.state == "Windup" or a.state == "Strike") then
			return -- an elite finishes the big attacks it has announced
		end
		local seconds = math.min(duration, MAX_STUN) * keep
		if a.state == "Recover" and a.phaseEnd > now + seconds then
			return
		end
		a.stunImmuneUntil = now + seconds + STUN_IMMUNITY
		Attacks.cancel(a)
		Mover.stop(a.body)
		a.phaseEnd = now + seconds
		setState(a, "Recover", a.phaseEnd - now)
		Net.fireAll("CombatEvent", { t = "interrupt", target = a.model })
	elseif kind == "Slow" then
		-- refreshes; the stronger slow wins while both last
		local mult = 1 - math.clamp(magnitude, 0, 0.7)
		a.slowMult = if a.slowUntil > now then math.min(a.slowMult, mult) else mult
		a.slowUntil = math.max(a.slowUntil, now + duration * keep)
		refreshPower(a)
		Net.fireAll(
			"CombatEvent",
			{ t = "status", target = a.model, kind = "Slow", duration = duration * keep }
		)
	elseif kind == "Poison" then
		local cur = a.poison
		a.poison = {
			untilT = now + duration * keep,
			dps = math.max(magnitude, if cur then cur.dps else 0),
			nextTick = if cur then cur.nextTick else now + POISON_TICK,
			source = source or (if cur then cur.source else nil),
			fromCompanion = fromCompanion == true,
		}
		if not cur then
			Net.fireAll(
				"CombatEvent",
				{ t = "status", target = a.model, kind = "Poison", duration = duration * keep }
			)
		end
	elseif kind == "Knockback" and dir and a.body.hum then
		local flatDir = flat(dir)
		if flatDir.Magnitude > 1e-3 and a.state ~= "Strike" then
			a.root.AssemblyLinearVelocity = flatDir.Unit * magnitude * keep + Vector3.new(0, 14, 0)
		end
	end
end

local function tickPoison(a: Agent, now: number)
	local p = a.poison
	if not p then
		return
	end
	if now >= p.untilT then
		a.poison = nil
		return
	end
	if now < p.nextTick then
		return
	end
	p.nextTick = now + POISON_TICK
	local source = if p.source and p.source.Parent == Players then p.source else nil
	local applied = Creatures.applyDamage(a, p.dps * POISON_TICK, source, p.fromCompanion)
	if applied > 0 then
		Net.fireAll("CombatEvent", {
			t = "hit",
			target = a.model,
			amount = math.max(1, math.floor(applied + 0.5)),
			style = "dot",
		})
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

-- Spawns a creature that belongs to no spawn spot: a boss, a quest or event creature. The def doesn't have to be
-- in Content/Species. Stands on the floor under `position` (which may be anywhere, also in the cave or an arena).
function Creatures.spawnCustom(def: SpeciesDef, position: Vector3, options: SpawnOptions?): Agent?
	local opts: SpawnOptions = options or {}
	local level = opts.level or def.nativeLevel or SpawnPools.NativeLevel
	local a = newAgent(
		def,
		Ground.floor(position.X, position.Z, position.Y) or position,
		level,
		opts.hpScale or 1,
		opts.allowed
	)
	if a and opts.brain == false then
		a.brain = false
	end
	if a and opts.respawn then
		a.onEnd = function(died)
			if died then
				task.delay(Spawner.delayFor(def), Creatures.spawnCustom, def, position, opts)
			end
		end
	end
	return a
end

-- Takes a creature away without a kill: no rewards, no respawn.
function Creatures.despawn(a: Agent)
	if a.state == "Dead" then
		return
	end
	Attacks.cancel(a)
	setState(a, "Dead")
	remove(a, false)
	a.model:Destroy()
end

-- fn(agent, atk, target, center, radius) runs whenever an enemy attack lands on an area: once per hit, so once per
-- dash of a multi-hit charge and once per star of a volley. target = the player it was aimed at.
function Creatures.addAttackHook(fn: Attacks.AttackHook)
	Attacks.addHook(fn)
end

-- For creatures with their own brain (Systems/Bosses): reports an attack of theirs to those hooks.
Creatures.attackResolved = Attacks.resolved

function Creatures.init()
	local world = Workspace:FindFirstChild("World")
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = world or Workspace
	Ground.setFolder(folder)
	Players.PlayerRemoving:Connect(function(player)
		for _, a in agents do
			a.threat[player] = nil
			a.contributors[player] = nil
			a.struck[player] = nil
			if a.target == player then
				a.target = nil
			end
		end
	end)
end

-- Far from everyone and at peace: the body is anchored and the brain only looks up once a second.
local function updateSleep(a: Agent, now: number, players: { { player: Player, root: BasePart } })
	if a.state ~= "Idle" and a.state ~= "Wander" then
		return
	end
	if now < a.wakeCheck then
		return
	end
	a.wakeCheck = now + 1
	local seen = false
	for _, e in players do
		if (e.root.Position - a.root.Position).Magnitude < SLEEP_RADIUS then
			seen = true
			break
		end
	end
	local sleep = not seen
	if sleep ~= a.asleep then
		if sleep then
			setState(a :: any, "Idle") -- (the type checker narrows `a` here)
		end
		a.asleep = sleep
		Mover.setAsleep(a.body, sleep)
	end
end

local function tick(a: Agent, now: number, players: { { player: Player, root: BasePart } })
	if a.state == "Dead" then
		return
	end
	if a.brain then
		updateSleep(a, now, players)
		if a.asleep then
			return
		end
	end
	local ok, err = pcall(function()
		tickPoison(a, now)
		if a.brain and a.state ~= "Dead" then
			think(a, now)
		end
	end)
	if not ok then
		warn(`[Creatures] {a.species.id} think error: {err}`)
	end
end

function Creatures.start()
	Mover.start()
	task.spawn(
		Spawner.run,
		{
			spawn = function(def, at, level, group, onEnd)
				local a = newAgent(def, at, math.clamp(level, LEVEL_MIN, LEVEL_MAX), 1, nil)
				if a then
					a.group = group
					a.onEnd = onEnd
				end
				return a
			end,
			despawn = Creatures.despawn,
			playerWithin = playerWithin,
		} :: Spawner.Host
	)
	while true do
		task.wait(TICK)
		local now = os.clock()
		local players = alivePlayers()
		-- a copy: a poison kill (and what listens to it) may add or remove agents while this runs
		for _, a in table.clone(agents) do
			tick(a, now, players)
		end
	end
end

return Creatures
