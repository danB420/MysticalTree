--!strict
-- The Ancient Guardian's mind: slow and enormous. It walks, picks one move that fits the distance and its phase, shows it,
-- does it, and rests. Three phases (Content/Bosses.phases); between them it kneels, then the grove answers.
-- Fair by design: every move has a marker that ends exactly where it hits, a dash dodges everything, waves and roots
-- can be jumped, and big moves leave its guard open.

local Shared = game:GetService("ReplicatedStorage").Shared
local BossDefs = require(Shared.Content.Bosses)
local Config = require(Shared.Config.Boss)
local Character = require(script.Parent.Parent.Character)
local Creatures = require(script.Parent.Parent.Creatures) :: any
local StatusEffects = require(script.Parent.Parent.StatusEffects)
local Fight = require(script.Parent.Fight)

type Fight = Fight.Fight
type Attack = BossDefs.BossAttack

local Guardian = {}

local TAU = math.pi * 2
local flat = Fight.flat
local rng = Random.new()

local function countOf(f: Fight, atk: Attack): number
	local c = atk.count
	return if c then c[math.min(f.phase, #c)] else 1
end

local function turned(dir: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(degrees), 0) * dir
end

-- The attack's target first, then up to `extra` other fighters.
local function victims(f: Fight, target: Player, extra: number): { Fight.Living }
	local out: { Fight.Living } = {}
	local others: { Fight.Living } = {}
	for _, who in Fight.living(f) do
		table.insert(if who.player == target then out else others, who)
	end
	for _, who in others do
		if extra <= 0 then
			break
		end
		extra -= 1
		table.insert(out, who)
	end
	return out
end

local function posOf(target: Player): Vector3?
	local _, _, root = Character.getAlive(target)
	return root and root.Position
end

local function heal(player: Player, share: number)
	local _, hum = Character.getAlive(player)
	if hum then
		hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * share)
	end
end

-- It sinks to its knees; every hit counts in full. False = the fight ended.
local function stagger(f: Fight, seconds: number, why: string): boolean
	Fight.stop(f)
	Fight.pose(f, "Recover", if why == "phase" then "kneel" else "stagger", seconds)
	Fight.open(f, seconds)
	Fight.fx(f, "stagger", { model = f.model, seconds = seconds, why = why })
	return Fight.hold(f, seconds)
end

-- Rest after a move; the first part of it with the guard down for big moves.
local function rest(f: Fight, atk: Attack, move: string?): boolean
	Fight.pose(f, "Recover", atk.id, atk.recover, move)
	if atk.open > 0 then
		Fight.open(f, atk.open)
	end
	return Fight.hold(f, atk.recover)
end

-- Attacks --------------------------------------------------------------------------------------------------

local ATTACKS: { [string]: (Fight, Attack, Player) -> () } = {}

-- A wide swing of its arm; from phase 2 it swings back once.
function ATTACKS.sweep(f, atk, target)
	local radius, angle = atk.radius or 24, atk.angle or 200
	local minDot = math.cos(math.rad(angle / 2))
	local move: string? = nil
	for k = 1, countOf(f, atk) do
		move = if k % 2 == 0 then "sweepback" else nil
		local at = posOf(target)
		local dir = if at then Fight.dirTo(f, at) else Fight.look(f)
		local seconds = atk.windup * (if k > 1 then 0.75 else 1)
		local from = Fight.feet(f)
		Fight.face(f, dir)
		Fight.pose(f, "Windup", atk.id, seconds, move)
		Fight.fx(f, "sector", {
			model = f.model,
			pos = from,
			dir = dir,
			radius = radius,
			angle = angle,
			seconds = seconds,
			left = k % 2 == 0,
		})
		if not Fight.windup(f, seconds) then
			return
		end
		Fight.pose(f, "Strike", atk.id, 0.35, move)
		Fight.strike(f, atk, from, false, function(p)
			local d = flat(p - from)
			return d.Magnitude <= radius and (d.Magnitude < 4 or d.Unit:Dot(dir) >= minDot)
		end)
		Fight.companions(f, atk, from + dir * radius * 0.5, radius * 0.6)
		if not Fight.hold(f, 0.35) then
			return
		end
	end
	rest(f, atk, move)
end

-- A ring that runs over the floor from the impact. Jump it or dash through it.
local function wave(f: Fight, atk: Attack, from: Vector3)
	local speed, half = atk.speed or 27, (atk.width or 5) / 2
	local r = atk.radius or 16
	local passed: { [Player]: boolean } = {}
	local last = os.clock()
	Fight.fx(
		f,
		"wave",
		{ pos = from, radius = r, speed = speed, width = half * 2, reach = Config.CourtRadius * 2 }
	)
	task.spawn(function()
		while not f.over and r < Config.CourtRadius * 2 do
			task.wait()
			local now = os.clock()
			local r0 = r
			r += speed * (now - last)
			last = now
			for _, who in Fight.living(f) do
				local d = flat(who.pos - from).Magnitude
				if not passed[who.player] and d >= r0 - half and d <= r + half then
					if Character.isDodging(who.player) then
						passed[who.player] = true
						Character.dodged(who.player)
					elseif not Fight.isLow(f, who.pos) then
						passed[who.player] = true
					elseif d <= r then -- the crest has reached them
						passed[who.player] = true
						Fight.hit(f, who, atk, from, 0.65)
					end
				end
			end
		end
	end)
end

function ATTACKS.slam(f, atk, target)
	local at = posOf(target)
	if at then
		Fight.face(f, Fight.dirTo(f, at))
	end
	local radius = atk.radius or 16
	local from = Fight.feet(f)
	Fight.pose(f, "Windup", atk.id, atk.windup)
	Fight.fx(f, "ring", { model = f.model, pos = from, radius = radius, seconds = atk.windup, heavy = true })
	if not Fight.windup(f, atk.windup) then
		return
	end
	Fight.pose(f, "Strike", atk.id)
	Fight.fx(f, "impact", { pos = from, radius = radius })
	Fight.strike(f, atk, from, false, function(p)
		return flat(p - from).Magnitude <= radius
	end)
	Fight.companions(f, atk, from, radius)
	wave(f, atk, from)
	for _ = 2, countOf(f, atk) do
		-- it heaves its fists up again
		if not Fight.hold(f, 0.25) then
			return
		end
		Fight.pose(f, "Windup", atk.id, 0.62)
		if not Fight.windup(f, 0.62) then
			return
		end
		Fight.pose(f, "Strike", atk.id)
		Fight.fx(f, "impact", { pos = from, radius = radius * 0.6 })
		wave(f, atk, from)
	end
	rest(f, atk)
end

-- Roots break out of the ground in lines that run under the fighters.
function ATTACKS.roots(f, atk, target)
	local length, width = atk.length or 60, atk.width or 7
	for volley = 1, if f.phase >= 3 then 2 else 1 do
		local from = Fight.feet(f)
		local lanes: { Vector3 } = {}
		for i, who in victims(f, target, 2) do
			local dir = Fight.dirTo(f, who.pos)
			table.insert(lanes, dir)
			if i == 1 then
				Fight.face(f, dir)
				if countOf(f, atk) >= 3 then
					table.insert(lanes, turned(dir, 24))
					table.insert(lanes, turned(dir, -24))
				end
			end
		end
		local seconds = atk.windup * (if volley > 1 then 0.8 else 1)
		Fight.pose(f, "Windup", atk.id, seconds)
		Fight.fx(f, "lanes", {
			model = f.model,
			pos = from,
			dirs = lanes,
			length = length,
			width = width,
			seconds = seconds,
			erupt = true,
		})
		if not Fight.windup(f, seconds) then
			return
		end
		Fight.pose(f, "Strike", atk.id, 0.4)
		Fight.strike(f, atk, from, true, function(p)
			for _, dir in lanes do
				if Fight.segment(p, from, from + dir * length) <= width / 2 + 0.8 then
					return true
				end
			end
			return false
		end)
		for _, dir in lanes do
			Fight.companions(f, atk, from + dir * length * 0.4, width)
		end
		if not Fight.hold(f, 0.4) then
			return
		end
	end
	rest(f, atk)
end

-- Seeds of rot fall round the fighters and leave a small cloud each.
function ATTACKS.spores(f, atk, target)
	local radius, flight = atk.radius or 6, atk.speed or 1.2
	local at = posOf(target)
	if at then
		Fight.face(f, Fight.dirTo(f, at))
	end
	Fight.pose(f, "Windup", atk.id, atk.windup)
	Fight.fx(f, "cast", { model = f.model, seconds = atk.windup, kind = "spores" })
	if not Fight.windup(f, atk.windup) then
		return
	end
	local living = Fight.living(f)
	if #living == 0 then
		return
	end
	Fight.pose(f, "Strike", atk.id)
	local points: { Vector3 } = {}
	for i = 1, countOf(f, atk) do
		local who = living[(i - 1) % #living + 1]
		local off = Vector3.zero
		if i > #living then
			local a, r = rng:NextNumber(0, TAU), rng:NextNumber(8, 21)
			off = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		table.insert(points, Fight.inside(f, who.pos + off, Config.CourtRadius - 8))
	end
	Fight.fx(f, "spores", {
		from = f.root.Position + Vector3.new(0, f.def.height * 0.3, 0),
		points = points,
		radius = radius,
		seconds = flight,
		linger = 4,
	})
	task.delay(flight + 0.08, function()
		if f.over then
			return
		end
		Fight.strike(f, atk, f.root.Position, false, function(p)
			for _, q in points do
				if flat(p - q).Magnitude <= radius then
					return true
				end
			end
			return false
		end)
		for _ = 1, 8 do -- the clouds linger
			if not Fight.hold(f, 0.5) then
				return
			end
			for _, who in Fight.living(f) do
				local char = who.player.Character
				for _, q in points do
					if flat(who.pos - q).Magnitude <= radius * 0.85 and atk.status and char then
						if not char:GetAttribute("Poisoned") then
							StatusEffects.apply(
								who.player,
								"Poison",
								1.5,
								atk.status.magnitude * f.rage,
								f.model
							)
						end
						break
					end
				end
			end
		end
	end)
	rest(f, atk)
end

-- Head down, straight across the court. Running into the standing stones stuns it: bait it there.
function ATTACKS.charge(f, atk, target)
	local at = posOf(target)
	if not at then
		return
	end
	local from = Fight.feet(f)
	local dir = Fight.dirTo(f, at)
	-- distance to the edge of the ring along dir
	local rel = flat(from - f.arena.floor)
	local b = rel:Dot(dir)
	local toEdge = -b + math.sqrt(math.max(0, b * b - (rel:Dot(rel) - Config.BossLimit ^ 2)))
	local want = flat(at - from).Magnitude + 22
	local crash = toEdge <= want
	local length = math.max(6, math.min(want, toEdge, atk.length or 90))
	local width, speed = atk.width or 14, atk.speed or 55
	Fight.stop(f)
	Fight.face(f, dir)
	Fight.pose(f, "Windup", atk.id, atk.windup)
	Fight.fx(f, "lanes", {
		model = f.model,
		pos = from,
		dirs = { dir },
		length = length + 9,
		width = width,
		seconds = atk.windup,
		charge = true,
	})
	if not Fight.windup(f, atk.windup) then
		return
	end
	Fight.pose(f, "Strike", atk.id)
	local goal = from + dir * length
	Fight.moveTo(f, goal, speed)
	local struck: { [Player]: boolean } = {}
	local last = from
	local untilT = os.clock() + length / speed + 0.5
	while os.clock() < untilT do
		if not Fight.hold(f, 0.03) then
			return
		end
		local now = Fight.feet(f)
		for _, who in Fight.living(f) do
			if not struck[who.player] and Fight.segment(who.pos, last, now + dir * 5) <= width / 2 + 1 then
				struck[who.player] = true
				Fight.hit(f, who, atk, now - dir * 4)
			end
		end
		last = now
		if flat(goal - now).Magnitude < 2 then
			break
		end
	end
	Fight.companions(f, atk, last, width)
	if crash then
		Fight.fx(f, "crash", { pos = last + dir * 12 })
		stagger(f, f.def.stagger.crash, "crash")
	else
		Fight.stop(f)
		rest(f, atk)
	end
end

-- Vines close round where the fighters stand. The caught are slowed, then thorns burst: dash out.
function ATTACKS.vines(f, atk, target)
	local radius = atk.radius or 9
	local points: { Vector3 } = {}
	for i, who in victims(f, target, 2) do
		table.insert(points, Vector3.new(who.pos.X, f.arena.floor.Y, who.pos.Z))
		if i == 1 then
			Fight.face(f, Fight.dirTo(f, who.pos))
		end
	end
	Fight.pose(f, "Windup", atk.id, atk.windup)
	Fight.fx(
		f,
		"vines",
		{ model = f.model, points = points, radius = radius, seconds = atk.windup, thorns = 1.35 }
	)
	if not Fight.windup(f, atk.windup) then
		return
	end
	local function inside(p: Vector3): boolean
		for _, q in points do
			if flat(p - q).Magnitude <= radius then
				return true
			end
		end
		return false
	end
	Fight.pose(f, "Strike", atk.id, 1.35)
	Fight.strike(f, atk, f.root.Position, true, inside)
	if not Fight.windup(f, 1.35) then
		return
	end
	local thorns = table.clone(atk)
	thorns.status = nil
	thorns.damage = atk.damage * 2.2
	Fight.strike(f, thorns, f.root.Position, false, inside)
	for _, q in points do
		Fight.companions(f, thorns, q, radius)
	end
	rest(f, atk)
end

-- Seed pods drop into the court. Broken in time they mend the fighters; left alone they mend the Guardian and burst.
local podDef = {
	id = "boss_guardian_pod",
	displayName = "Swollen Seed Pod",
	biome = "EnchantedForest",
	aggression = "Defensive",
	locomotion = "Fly",
	defense = 0,
	attack = 0,
	walkSpeed = 0,
	runSpeed = 0,
	detectRadius = 0,
	territoryRadius = 0,
	pursuitSeconds = 0,
	leashRadius = 1e6,
	wanderRadius = 0,
	groupAlertRadius = 0,
	maxReinforcements = 0,
	fleeBelowHp = 0,
	fleeSeconds = 0,
	fleeSpeed = 0,
	flushRadius = 0,
	respawnSeconds = 0,
	spawnRarity = "Common",
	modelName = "GuardianSeedPod",
	facingYawDegrees = 0,
	tier = "Boss",
}

function Guardian.podDefeated(f: Fight, pod: Fight.Pod)
	if pod.done then
		return
	end
	pod.done = true
	Fight.fx(f, "podbroken", { pos = pod.at, radius = f.def.pod.healRadius })
	for _, who in Fight.living(f) do
		if flat(who.pos - pod.at).Magnitude <= f.def.pod.healRadius then
			heal(who.player, f.def.pod.playerHeal)
		end
	end
end

local function spawnPod(f: Fight, atk: Attack, at: Vector3)
	local cfg = f.def.pod
	local def: any = table.clone(podDef)
	def.hp = cfg.hp * (1 + 0.35 * (f.size - 1))
	def.heightStuds = cfg.height
	def.attacks = {}
	def.nativeLevel = f.def.recommendedLevel
	local agent = Creatures.spawnCustom(def, at, {
		respawn = false,
		brain = false,
		level = f.def.recommendedLevel,
		allowed = function(p: Player)
			local m = f.fighters[p]
			return m ~= nil and m.state == "in"
		end,
	})
	if not agent then
		return
	end
	-- it stands where it fell; "Recover" without an end keeps the creature brain quiet
	agent.root.Anchored = true
	agent.model:PivotTo(CFrame.new(at + Vector3.new(0, cfg.height / 2, 0)))
	agent.state = "Recover"
	agent.phaseEnd = math.huge
	agent.safeUntil = 0
	local pod: Fight.Pod = { agent = agent, at = at, done = false }
	table.insert(f.pods, pod)
	local radius = atk.radius or 12
	task.spawn(function()
		if not Fight.hold(f, cfg.hatchSeconds - 2) or pod.done then
			return
		end
		Fight.fx(f, "ring", { pos = at, radius = radius, seconds = 2, id = agent.id })
		if not Fight.windup(f, 2) or pod.done then
			return
		end
		pod.done = true
		Fight.fx(f, "impact", { pos = at, radius = radius, toxic = true })
		Fight.strike(f, atk, at, false, function(p)
			return flat(p - at).Magnitude <= radius
		end)
		Fight.companions(f, atk, at, radius)
		-- a phase it has lost stays lost
		local top = if f.phase > 1 then f.def.phases[f.phase - 1] else 1
		local a = f.agent
		if a.state ~= "Dead" and a.hp > 0 then
			a.hp = math.max(a.hp, math.min(f.maxHp * top, a.hp + f.maxHp * cfg.bossHeal))
			f.model:SetAttribute("HP", math.floor(a.hp + 0.5))
			Fight.fx(f, "bossheal", { model = f.model, from = at })
		end
		Creatures.despawn(agent)
	end)
end

function ATTACKS.pods(f, atk, _target)
	local n = countOf(f, atk) + math.floor((f.size - 1) / 2)
	local spin = rng:NextNumber(0, TAU)
	local points: { Vector3 } = {}
	for i = 1, n do
		local a = spin + i / n * TAU + rng:NextNumber(-0.25, 0.25)
		local r = rng:NextNumber(26, 44)
		table.insert(points, f.arena.floor + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	Fight.stop(f)
	Fight.pose(f, "Windup", atk.id, atk.windup)
	Fight.fx(f, "podfall", { model = f.model, points = points, radius = 5, seconds = atk.windup })
	if not Fight.windup(f, atk.windup) then
		return
	end
	Fight.pose(f, "Strike", atk.id)
	for _, at in points do
		Fight.strike(f, atk, at, false, function(p)
			return flat(p - at).Magnitude <= 5
		end, 0.4)
		spawnPod(f, atk, at)
	end
	rest(f, atk)
end

-- The great call: the heart burns while it gathers light. Strike the heart hard enough and it breaks off, stunned; else
-- the whole court erupts except inside the circles of calm.
function ATTACKS.call(f, atk, _target)
	local radius = atk.radius or 11
	local safe: { Vector3 } = {}
	local tries = 0
	while #safe < countOf(f, atk) and tries < 60 do
		tries += 1
		local a, r = rng:NextNumber(0, TAU), rng:NextNumber(14, 50)
		local p = f.arena.floor + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local clear = flat(p - f.root.Position).Magnitude > 20
		for _, q in safe do
			clear = clear and flat(p - q).Magnitude > 30
		end
		if clear then
			table.insert(safe, p)
		end
	end
	Fight.stop(f)
	Fight.pose(f, "Windup", atk.id, atk.windup)
	local heart = { meter = 0, need = f.maxHp * f.def.heart.share }
	f.heart = heart
	Fight.open(f, atk.windup)
	Fight.fx(f, "call", {
		model = f.model,
		pos = f.arena.floor,
		radius = Config.CourtRadius,
		safe = safe,
		safeRadius = radius,
		seconds = atk.windup,
	})
	local untilT = os.clock() + atk.windup + 0.08
	local hp = f.agent.hp
	local shown = 0
	while os.clock() < untilT do
		if not Fight.hold(f, 0.05) then
			f.heart = nil
			return
		end
		heart.meter += math.max(0, hp - f.agent.hp)
		hp = f.agent.hp
		local share = math.clamp(heart.meter / heart.need, 0, 1)
		if share - shown >= 0.02 or (share >= 1 and shown < 1) then
			shown = share
			f.model:SetAttribute("Heart", share)
		end
		if share >= 1 then
			f.heart = nil
			f.model:SetAttribute("Heart", nil)
			Fight.fx(f, "heartbreak", { model = f.model })
			stagger(f, f.def.stagger.heart, "heart")
			return
		end
	end
	f.heart = nil
	f.model:SetAttribute("Heart", nil)
	Fight.pose(f, "Strike", atk.id)
	Fight.fx(
		f,
		"nova",
		{ pos = f.arena.floor, radius = Config.CourtRadius, safe = safe, safeRadius = radius }
	)
	Fight.strike(f, atk, f.root.Position, false, function(p)
		for _, q in safe do
			if flat(p - q).Magnitude <= radius then
				return false
			end
		end
		return true
	end)
	Fight.companions(f, atk, Fight.feet(f), 30)
	rest(f, atk)
end

-- A weapon hit area landed somewhere (Bus "strike"): near its bared heart it counts extra towards breaking the call.
function Guardian.onStrike(f: Fight, pos: Vector3, radius: number)
	local heart = f.heart
	if not heart then
		return
	end
	local at = f.root.Position + Fight.look(f) * 7 -- it kneels: the rune on its chest is within reach
	if flat(pos - at).Magnitude <= f.def.heart.reach + math.min(radius, 12) then
		heart.meter += f.maxHp * f.def.heart.strikeShare
	end
end

-- Mind -----------------------------------------------------------------------------------------------------

local function pickTarget(f: Fight): Fight.Living?
	local living = Fight.living(f)
	if #living == 0 then
		return nil
	end
	local now = os.clock()
	for _, who in living do
		if who.player == f.target and now < f.targetUntil then
			return who
		end
	end
	-- half the time whoever hurts it most, else anyone: nobody is safe, nobody is hunted alone
	local best = living[rng:NextInteger(1, #living)]
	if rng:NextNumber() < 0.5 then
		local dealt = f.agent.contributors or f.agent.threat
		for _, who in living do
			if (dealt[who.player] or 0) > (dealt[best.player] or 0) then
				best = who
			end
		end
	end
	f.target = best.player
	f.agent.target = best.player -- companions come to the aid of the one it hunts
	f.targetUntil = now + rng:NextNumber(7, 12)
	return best
end

local function choose(f: Fight, distance: number): Attack?
	local now = os.clock()
	local list: { Attack } = {}
	local total = 0
	for id, atk in f.def.attacks do
		if
			f.phase >= atk.phase
			and now >= (f.ready[id] or 0)
			and distance >= atk.minRange
			and distance <= atk.maxRange
			and id ~= f.lastAttack
		then
			table.insert(list, atk)
			total += atk.weight
		end
	end
	local roll = rng:NextNumber() * total
	for _, atk in list do
		roll -= atk.weight
		if roll <= 0 then
			return atk
		end
	end
	return nil
end

local function phaseFor(f: Fight): number
	local share = f.agent.hp / f.maxHp
	local p = 1
	for i, below in f.def.phases do
		if share <= below then
			p = i + 1
		end
	end
	return math.max(p, f.phase)
end

-- Between phases: it kneels (guard down), then rises, the roots answer, and the fighters are mended.
local function transition(f: Fight, to: number): boolean
	if not stagger(f, f.def.stagger.phase, "phase") then
		return false
	end
	f.phase = to
	local roar = 2.6
	f.agent.safeUntil = os.clock() + roar
	Fight.pose(f, "Windup", "roar", roar)
	f.model:SetAttribute("Phase", to)
	Fight.send(
		f,
		{ phase = "phase", number = to, text = f.def.phaseLines[to], model = f.model, seconds = roar }
	)
	local from = Fight.feet(f)
	for _, who in Fight.living(f) do
		heal(who.player, f.def.phaseHeal)
		if flat(who.pos - from).Magnitude < 34 then
			StatusEffects.apply(who.player, "Knockback", 0, 45, f.model, who.pos - from)
		end
	end
	local now = os.clock()
	f.ready.call = now + 14
	f.ready.pods = now + 5
	f.ready.slam = 0
	return Fight.hold(f, roar)
end

-- Runs until the fight is over.
function Guardian.run(f: Fight)
	local def = f.def
	local walking = false
	while not f.over do
		local to = phaseFor(f)
		if to > f.phase then
			-- a burst past both thresholds still shows each phase
			if not transition(f, f.phase + 1) then
				return
			end
			continue
		end
		local who = pickTarget(f)
		if not who then
			Fight.stop(f)
			if not Fight.hold(f, 0.2) then
				return
			end
			continue
		end
		local dir = Fight.dirTo(f, who.pos)
		local distance = flat(who.pos - f.root.Position).Magnitude
		Fight.face(f, dir)
		local facing = Fight.look(f):Dot(dir) > 0.6
		local atk = if facing then choose(f, distance) else nil
		if atk then
			walking = false
			Fight.stop(f)
			f.lastAttack = atk.id
			f.ready[atk.id] = os.clock() + atk.cooldown * (if f.phase >= 3 then 0.85 else 1)
			ATTACKS[atk.id](f, atk, who.player)
			if f.over then
				return
			end
			Fight.pose(f, "Idle", nil)
			if not Fight.hold(f, def.gap[f.phase] * rng:NextNumber(0.8, 1.2)) then
				return
			end
		else
			-- closes in until its arms reach
			if distance > (if walking then 12 else 17) then
				walking = true
				local slow = if f.agent.slowUntil and f.agent.slowUntil > os.clock() then 0.8 else 1
				Fight.pose(f, "Chase", nil)
				Fight.moveTo(f, who.pos - dir * 10, def.walkSpeed[f.phase] * slow)
			else
				walking = false
				Fight.stop(f)
				Fight.pose(f, "Idle", nil)
			end
			if not Fight.hold(f, 0.1) then
				return
			end
		end
	end
end

return Guardian
