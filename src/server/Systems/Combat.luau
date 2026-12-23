--!strict
-- Player abilities for all four classes (GDD §10/§11). One shared framework: every weapon has a basic attack
-- (free) and ONE signature ability (E). What an ability does is its `kind` (KINDS below) plus the numbers in
-- Content/Weapons. The server validates every use (cooldowns shortened by Focus, stun, range, aim) and
-- decides every hit; clients only draw effects.
-- Nothing can be hurt from inside the hub (safe zone), or while standing in it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local Hub = require(Shared.Config.Hub)
local Damage = require(Shared.Logic.Damage)
local Forge = require(Shared.Logic.Forge)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local WeaponDefs = require(Shared.Content.Weapons)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local StatusEffects = require(script.Parent.StatusEffects)
local Weapons = require(script.Parent.Weapons)

type AbilityDef = WeaponDefs.AbilityDef
type StatusSpec = WeaponDefs.StatusSpec
type WeaponDef = WeaponDefs.WeaponDef
type Agent = Creatures.Agent

local COOLDOWN_TOLERANCE = 0.7 -- latency allowance on basic-attack spacing (the client spaces shots itself)
local JITTER = 0.15 -- seconds of network jitter allowed when comparing a hold to the time between shots
local MUZZLE = Vector3.new(0, 1.5, 0) -- shots leave from the chest

type PState = {
	ready: { [string]: number }, -- slot -> os.clock() when usable
	lastBasic: number,
	combo: number,
	mark: Agent?,
	last: Agent?, -- creature this player hit last
	lastAt: number,
	-- the running signature buff (Orbit, Echo, Rally) and the weapon it belongs to
	buff: AbilityDef?,
	buffWeapon: string,
	buffStart: number,
	buffUntil: number,
	cloud: { center: Vector3, radius: number, untilT: number, burst: () -> () }?,
}

-- One use of an ability. Delayed hits keep using these values, whatever the player does meanwhile.
type Use = {
	player: Player,
	w: WeaponDef,
	ab: AbilityDef,
	char: Model,
	root: BasePart,
	aim: Vector3, -- horizontal
	aim3: Vector3, -- with pitch
	hold: number, -- seconds the button was held
	point: Vector3, -- ground point for ground-aimed abilities
	power: number, -- weapon damage with stars and the Power stat (abilities: and ability stars)
	strength: number, -- ability star multiplier, for heals and buffs
	crit: number,
	sig: boolean,
}

type HitOptions = { style: string?, status: StatusSpec?, noStatus: boolean? }

local Combat = {}
local states: { [Player]: PState } = {}
local rng = Random.new()

local function stateOf(player: Player): PState
	local existing = states[player]
	if existing then
		return existing
	end
	local s: PState = {
		ready = {},
		lastBasic = -math.huge,
		combo = 0,
		mark = nil,
		last = nil,
		lastAt = 0,
		buff = nil,
		buffWeapon = "",
		buffStart = 0,
		buffUntil = 0,
		cloud = nil,
	}
	states[player] = s
	return s
end

local function derived(player: Player): Stats.Derived
	local data = PlayerData.get(player)
	local points = if data
		then data.player.stats
		else { HP = 0, Agility = 0, Focus = 0, Defense = 0, Power = 0 }
	return Stats.derive(points, CombatConfig.PlayerBaseHP)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inHub(pos: Vector3): boolean
	return flat(pos).Magnitude <= Hub.SafeRadius
end

local function fx(ev: { [string]: any })
	Net.fireAll("CombatEvent", ev)
end

-- World queries -------------------------------------------------------------------------------------------

-- Solid scenery only: creatures and players never block a shot or count as ground.
local function sceneryParams(): RaycastParams
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local world = Workspace:FindFirstChild("World")
	local creatures = (world and world:FindFirstChild("Creatures")) or Workspace:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

-- Ground under a point. Looks from just above first, so caves find their floor and not their roof.
local function groundAt(pos: Vector3): Vector3
	local params = sceneryParams()
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
		or Workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else pos
end

-- How far a shot flies before it meets a tree, rock or the ground.
local function clearDistance(origin: Vector3, dir: Vector3, range: number): number
	local hit = Workspace:Raycast(origin, dir * range, sceneryParams())
	return if hit then hit.Distance else range
end

local function byDistance(origin: Vector3, list: { Agent }): { Agent }
	table.sort(list, function(a: Agent, b: Agent): boolean
		return (a.root.Position - origin).Magnitude < (b.root.Position - origin).Magnitude
	end)
	return list
end

-- Hits -----------------------------------------------------------------------------------------------------

-- Tells world hazards where a weapon struck.
local function strike(u: Use, pos: Vector3, radius: number)
	if u.player.Parent and not inHub(pos) then
		Bus.fire("strike", u.player, pos, radius)
	end
end

local function pushes(status: StatusSpec, a: Agent): boolean
	return status.kind ~= "Knockback" or a.species.hp < CombatConfig.ImmovableHp
end

-- Deals weapon damage to a creature. Returns damage applied.
-- `style` tells clients how loud to make the hit: "basic", "heavy" (charged/finisher) or "sig" (the E ability).
local function hit(u: Use, a: Agent, mult: number, from: Vector3, opts: HitOptions?): number
	local player = u.player
	if a.state == "Dead" or u.power <= 0 or mult <= 0 or not player.Parent then
		return 0
	end
	local _, _, root = Character.getAlive(player)
	if (root and inHub(root.Position)) or inHub(a.root.Position) then
		return 0
	end
	local raw, crit = Damage.crit(u.power * mult, u.crit, CombatConfig.CritMultiplier, rng:NextNumber())
	local dmg = Damage.mitigate(raw, a.species.defense, CombatConfig.DefenseK)
	local at = a.root.Position
	local applied = Creatures.applyDamage(a, dmg, player)
	if applied <= 0 then
		return 0
	end
	local s = stateOf(player)
	s.last = a
	s.lastAt = os.clock()
	Character.markCombat(player)
	fx({
		t = "hit",
		target = a.model,
		amount = applied,
		crit = crit or nil,
		by = player.UserId,
		w = u.w.id,
		style = (opts and opts.style) or (if u.sig then "sig" else "basic"),
		from = from,
	})
	local st = (opts and opts.status) or u.ab.status
	if st and not (opts and opts.noStatus) and a.state ~= "Dead" and pushes(st, a) then
		Creatures.applyStatus(a, st.kind, st.duration, st.magnitude, at - from)
	end
	return applied
end

-- Hits everything in a circle. Returns the creatures hit.
local function hitArea(
	u: Use,
	center: Vector3,
	radius: number,
	mult: number,
	opts: HitOptions?,
	skip: { [Agent]: boolean }?
): { Agent }
	local out = {}
	strike(u, center, radius)
	for _, a in Creatures.query(center, radius) do
		if not (skip and skip[a]) and hit(u, a, mult, center, opts) > 0 then
			table.insert(out, a)
		end
	end
	return out
end

local function healPlayers(center: Vector3, radius: number, fraction: number)
	for _, p in Players:GetPlayers() do
		local _, _, root = Character.getAlive(p)
		if root and (root.Position - center).Magnitude <= radius + 2 then
			Character.heal(p, fraction)
		end
	end
end

-- Calls fn(1..count), `interval` seconds apart, until it returns false.
local function pulse(count: number, interval: number, fn: (i: number) -> boolean?)
	task.spawn(function()
		for i = 1, count do
			if fn(i) == false then
				return
			end
			task.wait(interval)
		end
	end)
end

local function startBuff(u: Use, seconds: number)
	local s = stateOf(u.player)
	local now = os.clock()
	s.buff = u.ab
	s.buffWeapon = u.w.id
	s.buffStart = now
	s.buffUntil = now + seconds
end

-- The running signature buff, if it is of this kind and its weapon is still in hand.
local function buffOf(player: Player, kind: string): (AbilityDef?, number)
	local s = states[player]
	if not s or not s.buff or s.buff.kind ~= kind or os.clock() >= s.buffUntil then
		return nil, 0
	end
	if Weapons.getEquipped(player).id ~= s.buffWeapon then
		return nil, 0
	end
	return s.buff, os.clock() - s.buffStart
end

-- Basic attacks --------------------------------------------------------------------------------------------

-- Orbiting blades (Dawnheart): a swing that lands throws one more at the creature it hit.
local function throwOrbitBlade(u: Use, a: Agent)
	local orbit = buffOf(u.player, "Orbit")
	if not orbit then
		return
	end
	local from = u.root.Position + Vector3.new(0, 3, 0)
	fx({ t = "seek", target = u.char, from = from, victim = a.model, duration = 0.22, look = "blade" })
	task.delay(0.22, function()
		hit(u, a, orbit.amount or 0.5, from, { style = "sig", noStatus = true })
	end)
end

local function meleeArc(u: Use, mult: number, heavy: boolean, finisher: boolean)
	local ab = u.ab
	local origin = u.root.Position
	local reach = ab.range + CombatConfig.ReachAllowanceStuds
	local hits = {}
	for _, a in Creatures.query(origin, reach) do
		if Damage.inArc(origin, u.aim, a.root.Position, u.w.arcDegrees or 110) then
			table.insert(hits, a)
		end
	end
	byDistance(origin, hits)
	strike(u, origin + u.aim * ab.range * 0.55, ab.range * 0.6)
	local struck: { [Agent]: boolean } = {}
	local stagger = if heavy then math.max(0.6, ab.stagger or 0) else ab.stagger -- heavy hits always interrupt
	for i = 1, math.min(#hits, ab.targets or CombatConfig.MaxTargetsPerSwing) do
		local a = hits[i]
		struck[a] = true
		local winding = a.state == "Windup"
		local dealt = hit(u, a, mult, origin, { style = if finisher then "heavy" else "basic" })
		if dealt > 0 then
			if stagger and winding and a.state == "Windup" then
				Creatures.applyStatus(a, "Stun", stagger, 0, nil)
			end
			if i == 1 then
				throwOrbitBlade(u, a)
			end
		end
	end
	-- the ground in front shakes too (maces): half damage to whatever the swing itself missed
	local thump = ab.thump
	if thump and finisher then
		hitArea(u, origin + u.aim * ab.range * 0.8, thump, mult * 0.5, { style = "basic" }, struck)
	end
end

local function nextCombo(u: Use): number
	local s = stateOf(u.player)
	local now = os.clock()
	local mults = u.w.comboMultipliers or { 1 }
	s.combo = if now - s.lastBasic <= (u.w.comboWindow or 1) then s.combo % #mults + 1 else 1
	s.lastBasic = now
	return s.combo
end

local function doCombo(u: Use)
	local s = stateOf(u.player)
	local need = u.ab.duration or CombatConfig.HeavyHold
	-- a hold can't be longer than the time since the last swing
	local heavy = u.hold >= need and os.clock() - s.lastBasic + JITTER >= need
	local combo = nextCombo(u)
	local mults = u.w.comboMultipliers or { 1 }
	local finisher = heavy or combo == #mults
	fx({ t = "swing", target = u.char, combo = combo, last = finisher, heavy = heavy })
	meleeArc(u, if heavy then (u.ab.amount or 2) else mults[combo], heavy, finisher)
end

type Shot = {
	kind: string, -- event name: "bolt" | "arrow"
	mult: number,
	style: string?,
	reach: number?, -- bow draw: a weak shot flies shorter and slower
	aim: Vector3?,
	from: Vector3?,
	extra: boolean?, -- not predicted by the shooter (ability shots, phantom arrows): the server draws it
	mute: boolean?,
	noStatus: boolean?,
	onLand: ((pos: Vector3, a: Agent?) -> ())?,
}

local function shoot(u: Use, shot: Shot)
	local ab = u.ab
	local origin = shot.from or (u.root.Position + MUZZLE)
	local aim = shot.aim or u.aim3
	local reach = shot.reach or 1
	local range = (if ab.range > 0 then ab.range else 60) * reach
	local speed = Damage.projectileSpeed(ab.speed or 90, reach)
	local hits = Creatures.alongRay(origin, aim, range, ab.radius or 2)
	local first = hits[1]
	local dist = if first and not ab.pierce then first.d else clearDistance(origin, aim, range)
	if ab.pierce and #hits > 0 then
		dist = math.max(dist, hits[#hits].d) -- never draw it stopping short of something it hits
	end
	local travel = dist / speed
	fx({
		t = shot.kind,
		target = u.char,
		from = origin,
		to = origin + aim * dist,
		duration = travel,
		sig = (shot.extra or u.sig) or nil,
		mute = shot.mute,
	})
	local opts: HitOptions = { style = shot.style, noStatus = shot.noStatus }
	local function land(a: Agent?, pos: Vector3)
		if ab.splash then
			local skip: { [Agent]: boolean } = {}
			if a then
				skip[a] = true
			end
			hitArea(u, pos, ab.splash, shot.mult * (ab.splashDamage or 0.5), { style = "basic" }, skip)
		else
			strike(u, pos, 3)
		end
		if shot.onLand then
			shot.onLand(pos, a)
		end
	end
	if ab.pierce then
		for _, h in hits do
			task.delay(h.d / speed, function()
				if hit(u, h.a, shot.mult, origin, opts) > 0 then
					strike(u, h.a.root.Position, 3)
				end
			end)
		end
		task.delay(travel, land, nil, origin + aim * dist)
	elseif first then
		local a = first.a
		task.delay(travel, function()
			local pos = a.root.Position
			hit(u, a, shot.mult, origin, opts)
			land(a, pos)
		end)
	else
		task.delay(travel, land, nil, origin + aim * dist)
	end
end

-- Sporecaller: a bolt that lands in the cloud sets it off.
local function igniteCloud(u: Use, pos: Vector3, a: Agent?)
	local s = states[u.player]
	local cloud = s and s.cloud
	if
		a
		and cloud
		and os.clock() < cloud.untilT
		and (pos - cloud.center).Magnitude <= cloud.radius + a.radius
	then
		s.cloud = nil
		cloud.burst()
	end
end

local function doBolt(u: Use)
	shoot(u, {
		kind = "bolt",
		mult = u.ab.damage,
		style = "basic",
		onLand = function(pos, a)
			igniteCloud(u, pos, a)
		end,
	})
end

local function doSweep(u: Use)
	local combo = nextCombo(u)
	local mults = u.w.comboMultipliers or { 1 }
	local finisher = combo == #mults
	fx({ t = "swing", target = u.char, combo = combo, last = finisher })
	meleeArc(u, mults[combo], false, finisher)
	-- the ember flies past the sweep's own reach
	local ember = table.clone(u)
	ember.ab = table.clone(u.ab)
	ember.ab.range = 34
	shoot(ember, { kind = "bolt", mult = u.ab.amount or 0.4, style = "basic", mute = true })
end

-- The shot is the draw (dan 2026-12-20): a tap below minDraw doesn't fire; damage, reach and arrow speed grow
-- with the draw. Draw time can't exceed the real time since the last arrow (no spam).
-- Returns false when no arrow was loosed.
local function doArrow(u: Use): boolean
	local ab = u.ab
	local s = stateOf(u.player)
	local now = os.clock()
	local full, minDraw = ab.duration or 1, ab.minDraw or 0
	local draw = math.clamp(math.min(u.hold, now - s.lastBasic + JITTER), 0, full)
	if draw < minDraw then
		return false
	end
	s.lastBasic = now
	local t = Damage.drawAmount(draw, minDraw, full)
	local mult, reach = ab.damage * Damage.drawDamage(t), Damage.drawReach(t)
	shoot(u, { kind = "arrow", mult = mult, reach = reach, style = if t >= 0.95 then "heavy" else "basic" })
	local echo = buffOf(u.player, "Echo")
	if echo then
		local side = u.aim:Cross(Vector3.yAxis)
		local origin = u.root.Position + MUZZLE
		-- all phantom arrows meet where the real one is going
		local first = Creatures.alongRay(origin, u.aim3, ab.range * reach, ab.radius or 2)[1]
		local goal = origin + u.aim3 * (if first then first.d else ab.range * reach)
		pulse(echo.count or 2, echo.interval or 0.15, function(i)
			local from = origin + side * (if i % 2 == 0 then 3 else -3) + Vector3.new(0, 1.5, 0)
			task.delay(echo.interval or 0.15, function()
				shoot(u, {
					kind = "arrow",
					mult = mult * (echo.amount or 0.4),
					reach = reach,
					from = from,
					aim = (goal - from).Unit,
					style = "basic",
					extra = true,
					mute = i > 1,
				})
			end)
			return true
		end)
	end
	return true
end

local function doRepeater(u: Use)
	pulse(u.ab.count or 3, u.ab.interval or 0.1, function()
		local _, _, root = Character.getAlive(u.player)
		if not root then
			return false
		end
		shoot(u, { kind = "arrow", mult = u.ab.damage, style = "basic" })
		return true
	end)
end

local function setMark(player: Player, a: Agent)
	stateOf(player).mark = a
	Net.fireClient("CombatEvent", player, { t = "mark", target = a.model })
end

local function doMark(u: Use)
	local origin = u.root.Position + MUZZLE
	local first = Creatures.alongRay(origin, u.aim3, u.ab.range, u.ab.radius or 3)[1]
	if first and not inHub(origin) then
		setMark(u.player, first.a)
		Character.markCombat(u.player)
	end
	fx({
		t = "markbolt",
		target = u.char,
		from = origin,
		to = if first then first.a.root.Position else origin + u.aim3 * u.ab.range,
	})
end

-- Signatures: melee ----------------------------------------------------------------------------------------

-- Dashes the player's character. The client owns its character (Workspace.AuthorityMode Automatic), so the
-- owning client runs the push (CombatClient "dash"); the server only tells it to.
local function doLunge(u: Use)
	local ab = u.ab
	local speed = ab.speed or 70
	local seconds = ab.range / speed
	Net.fireClient("CombatEvent", u.player, { t = "dash", dir = u.aim, speed = speed, duration = seconds })
	local start = u.root.Position
	fx({ t = "lunge", target = u.char, duration = seconds, from = start, to = start + u.aim * ab.range })
	task.delay(seconds, function()
		local origin = u.root.Position
		fx({ t = "swing", target = u.char, combo = 1, last = true, heavy = true, sig = true })
		strike(u, origin + u.aim * 4, ab.radius or 8)
		for _, a in Creatures.query(origin, ab.radius or 8) do
			if Damage.inArc(origin, u.aim, a.root.Position, 170) then
				hit(u, a, ab.damage, origin)
			end
		end
	end)
end

local function doSpin(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 3, ab.interval or 0.25, ab.radius or 9
	fx({ t = "spin", target = u.char, radius = radius, duration = count * interval })
	pulse(count, interval, function()
		local _, _, root = Character.getAlive(u.player)
		if not root then
			return false
		end
		hitArea(u, root.Position, radius, ab.damage)
		return true
	end)
end

local function doBlink(u: Use)
	local ab = u.ab
	local origin = u.root.Position
	local first = Creatures.alongRay(origin + MUZZLE, u.aim3, ab.range, ab.radius or 4)[1]
	local dir, dist = u.aim, ab.range * 0.6
	if first then
		local to = flat(first.a.root.Position - origin)
		dir = if to.Magnitude > 1 then to.Unit else u.aim
		dist = to.Magnitude + first.a.radius + 3
	end
	dist = math.max(0, math.min(dist, clearDistance(origin + MUZZLE, dir, dist + 2) - 2)) -- never into a wall
	local height = 3 -- root above the ground
	local ground = groundAt(origin + dir * dist)
	if math.abs(ground.Y + height - origin.Y) > 14 then
		dist = 0 -- a cliff edge: strike from here instead of falling
		ground = origin - Vector3.new(0, height, 0)
	end
	local goal = ground + Vector3.new(0, height + 0.3, 0)
	fx({
		t = "blink",
		target = u.char,
		from = origin,
		to = goal,
		look = if first then flat(first.a.root.Position) else flat(goal + dir),
	})
	if not first then
		return
	end
	local a = first.a
	task.delay(0.12, function()
		strike(u, a.root.Position, 4)
		local alive = a.state ~= "Dead"
		if hit(u, a, ab.damage, goal) > 0 and alive and a.state == "Dead" then
			local s = stateOf(u.player)
			local now = os.clock()
			local left = math.max(0, (s.ready.signature or 0) - now) * (1 - (ab.refund or 0))
			s.ready.signature = now + left
			Net.fireClient("CombatEvent", u.player, { t = "cooldown", slot = "signature", duration = left })
		end
	end)
end

local function doQuake(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 5, ab.interval or 0.1, ab.radius or 6
	local step = ab.range / count
	local points = {}
	local y = u.root.Position
	for i = 1, count do
		y = groundAt(Vector3.new(0, y.Y, 0) + flat(u.root.Position + u.aim * (i * step)))
		points[i] = y
	end
	fx({ t = "quake", target = u.char, points = points, interval = interval, radius = radius })
	local struck: { [Agent]: boolean } = {}
	pulse(count, interval, function(i)
		for _, a in hitArea(u, points[i], radius, ab.damage, nil, struck) do
			struck[a] = true
		end
		return true
	end)
end

local function doToll(u: Use)
	local ab = u.ab
	local count, full = ab.count or 3, ab.radius or 16
	pulse(count, ab.interval or 0.6, function(i)
		local _, _, root = Character.getAlive(u.player)
		if not root then
			return false
		end
		local radius = full * (0.5 + 0.5 * i / count)
		fx({ t = "toll", target = u.char, radius = radius, last = i == count })
		local hits = hitArea(u, root.Position, radius, ab.damage, { noStatus = i < count })
		if #hits > 0 and ab.heal then
			Character.heal(u.player, ab.heal * u.strength)
		end
		return true
	end)
end

local function doOrbit(u: Use)
	local ab = u.ab
	local seconds, interval, radius = ab.duration or 8, ab.interval or 0.5, ab.radius or 12
	startBuff(u, seconds)
	fx({ t = "orbit", target = u.char, count = ab.count or 5, duration = seconds, w = u.w.id })
	pulse(math.floor(seconds / interval), interval, function()
		local _, _, root = Character.getAlive(u.player)
		if not root or not buffOf(u.player, "Orbit") then
			return false
		end
		local near = byDistance(root.Position, Creatures.query(root.Position, radius))[1]
		if near and hit(u, near, ab.damage, root.Position) > 0 then
			fx({ t = "slice", target = u.char, victim = near.model })
			strike(u, near.root.Position, 3)
		end
		return true
	end)
end

local function doBough(u: Use)
	local ab = u.ab
	local radius, delay = ab.radius or 8, ab.duration or 0.9
	local from = groundAt(u.root.Position)
	local mid = groundAt(from + u.aim * ab.range / 2)
	local tip = groundAt(from + u.aim * ab.range)
	fx({ t = "bough", target = u.char, from = from, to = tip, width = radius * 2, duration = delay })
	task.delay(delay, function()
		local dir = tip - from
		dir = if dir.Magnitude > 1 then dir.Unit else u.aim
		for i = 1, 4 do
			strike(u, from:Lerp(tip, i / 4), radius)
		end
		for _, h in Creatures.alongRay(from + Vector3.new(0, 3, 0), dir, ab.range, radius) do
			hit(u, h.a, ab.damage, from)
		end
		local seconds = ab.count or 5
		fx({
			t = "zone",
			target = u.char,
			pos = mid,
			radius = radius * 1.8,
			duration = seconds,
			look = "grove",
		})
		pulse(seconds, 1, function()
			healPlayers(mid, radius * 1.8, (ab.heal or 0) * u.strength)
			return true
		end)
	end)
end

-- Signatures: magic ------------------------------------------------------------------------------------------

local function doBurst(u: Use)
	local ab = u.ab
	local center, delay, radius = groundAt(u.point), ab.duration or 0.9, ab.radius or 8
	fx({ t = "burst", target = u.char, pos = center, radius = radius, duration = delay })
	task.delay(delay, function()
		hitArea(u, center, radius, ab.damage)
	end)
end

local function doBloom(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 5, ab.interval or 1, ab.radius or 12
	local center = groundAt(u.root.Position)
	fx({
		t = "zone",
		target = u.char,
		pos = center,
		radius = radius,
		duration = count * interval,
		look = "dew",
	})
	pulse(count, interval, function()
		healPlayers(center, radius, (ab.heal or 0) * u.strength)
		hitArea(u, center, radius, ab.damage)
		return true
	end)
end

local function doCloud(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 5, ab.interval or 1, ab.radius or 10
	local center = groundAt(u.point)
	local s = stateOf(u.player)
	local alive = true
	local id = rng:NextInteger(1, 1e9) -- lets clients end this zone early
	fx({
		t = "zone",
		target = u.char,
		pos = center,
		radius = radius,
		duration = count * interval,
		look = "spore",
		id = id,
	})
	s.cloud = {
		center = center,
		radius = radius,
		untilT = os.clock() + count * interval,
		burst = function()
			alive = false
			fx({ t = "zoneburst", target = u.char, pos = center, radius = radius, id = id })
			hitArea(u, center, radius, ab.amount or 3)
		end,
	}
	pulse(count, interval, function()
		if not alive then
			return false
		end
		hitArea(u, center, radius, ab.damage)
		return true
	end)
end

local function doVortex(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 5, ab.interval or 0.5, ab.radius or 14
	local center = groundAt(u.point)
	local seconds = count * interval
	fx({ t = "zone", target = u.char, pos = center, radius = radius, duration = seconds, look = "well" })
	pulse(count, interval, function()
		for _, a in hitArea(u, center, radius, ab.damage) do
			local to = flat(center - a.root.Position)
			if a.state ~= "Dead" and a.species.hp < CombatConfig.ImmovableHp and to.Magnitude > 3 then
				local speed = math.min(ab.pull or 30, to.Magnitude * 3.5) -- gentle near the middle: no overshoot
				Creatures.applyStatus(a, "Knockback", 0, speed, to)
			end
		end
		return true
	end)
	task.delay(seconds, function()
		fx({ t = "zoneburst", target = u.char, pos = center, radius = radius * 0.8 })
		hitArea(u, center, radius * 0.8, ab.amount or 3)
	end)
end

local function doBeam(u: Use)
	local ab = u.ab
	local count, interval, width = ab.count or 10, ab.interval or 0.2, ab.radius or 3
	local pitch = u.aim3.Y
	fx({
		t = "ray",
		target = u.char,
		range = ab.range,
		width = width,
		pitch = pitch,
		duration = count * interval,
	})
	local contact: { [Agent]: number } = {}
	pulse(count, interval, function()
		local _, _, root = Character.getAlive(u.player)
		if not root or StatusEffects.isStunned(u.player) then
			fx({ t = "rayend", target = u.char })
			return false
		end
		-- the owner turns their character while it burns, so the beam follows where it faces
		local look = flat(root.CFrame.LookVector)
		look = if look.Magnitude > 0.1 then look.Unit else u.aim
		local dir = (look * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)).Unit
		local origin = root.Position + MUZZLE
		local touched: { [Agent]: number } = {}
		for _, h in Creatures.alongRay(origin, dir, ab.range, width) do
			local n = (contact[h.a] or 0) + 1
			touched[h.a] = n
			hit(u, h.a, ab.damage * Damage.ramp(n, ab.growth), origin)
		end
		strike(u, origin + dir * clearDistance(origin, dir, ab.range), width + 1)
		contact = touched -- losing contact cools it down again
		return true
	end)
end

local function doRain(u: Use)
	local ab = u.ab
	local center, radius = groundAt(u.point), ab.radius or 14
	local fall, splash = 0.5, 6
	fx({ t = "zone", target = u.char, pos = center, radius = radius, duration = 0.6, look = "sky" })
	pulse(ab.count or 8, ab.interval or 0.25, function(i)
		local near = Creatures.query(center, radius)
		local spot: Vector3
		if #near > 0 and i % 4 ~= 0 then -- three stars of four lean towards a creature
			spot = near[rng:NextInteger(1, #near)].root.Position
		else
			local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * radius
			spot = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		spot = groundAt(spot)
		fx({ t = "star", target = u.char, pos = spot, radius = splash, duration = fall })
		task.delay(fall, function()
			hitArea(u, spot, splash, ab.damage)
		end)
		return true
	end)
end

local function doOrb(u: Use)
	local ab = u.ab
	local count, interval, radius = ab.count or 10, ab.interval or 0.3, ab.radius or 10
	local origin = u.root.Position + MUZZLE
	local dist = math.max(6, clearDistance(origin, u.aim3, ab.range) - 2)
	local goal = origin + u.aim3 * dist
	local seconds = count * interval
	fx({ t = "orb", target = u.char, from = origin, to = goal, radius = radius, duration = seconds })
	pulse(count, interval, function(i)
		hitArea(u, origin:Lerp(goal, (i - 1) / count), radius, ab.damage)
		return true
	end)
	task.delay(seconds, function()
		fx({ t = "zoneburst", target = u.char, pos = goal, radius = radius * 1.4, look = "sun" })
		hitArea(u, goal, radius * 1.4, ab.amount or 4)
		healPlayers(goal, radius * 2, (ab.heal or 0) * u.strength)
		-- the light also reaches the one who sent it, wherever they stand
		local _, _, root = Character.getAlive(u.player)
		if root and (root.Position - goal).Magnitude > radius * 2 + 2 then
			Character.heal(u.player, (ab.heal or 0) * u.strength * 0.5)
		end
	end)
end

-- Signatures: shots -------------------------------------------------------------------------------------------

local function doPierce(u: Use)
	local ab = u.ab
	local origin = u.root.Position + MUZZLE
	local hits = Creatures.alongRay(origin, u.aim3, ab.range, ab.radius or 3)
	local dist = clearDistance(origin, u.aim3, ab.range)
	if #hits > 0 then
		dist = math.max(dist, hits[#hits].d)
	end
	fx({ t = "pierce", target = u.char, from = origin, to = origin + u.aim3 * dist })
	for _, h in hits do
		strike(u, h.a.root.Position, 3)
		hit(u, h.a, ab.damage, origin)
	end
	strike(u, origin + u.aim3 * dist, 3)
end

local function doVolley(u: Use)
	local ab = u.ab
	local count = ab.count or 5
	for i = 1, count do
		local yaw = math.rad((ab.spread or 40) * ((i - 1) / math.max(1, count - 1) - 0.5))
		shoot(u, {
			kind = "arrow",
			mult = ab.damage,
			style = "sig",
			aim = CFrame.fromAxisAngle(Vector3.yAxis, yaw):VectorToWorldSpace(u.aim3),
			mute = i > 1,
		})
	end
end

local function doChain(u: Use)
	local ab = u.ab
	local speed = ab.speed or 150
	local seen: { [Agent]: boolean } = {}
	-- from a creature to the nearest one not struck yet; alone, it turns around and strikes the same one again
	local function leap(from: Vector3, a: Agent, n: number)
		local to = a.root.Position
		local travel = math.max(0.12, (to - from).Magnitude / speed)
		fx({
			t = "arrow",
			target = u.char,
			from = from,
			to = to,
			duration = travel,
			sig = true,
			mute = n > 1 or nil,
			look = "note",
		})
		task.delay(travel, function()
			local pos = a.root.Position
			seen[a] = true
			hit(u, a, ab.damage * Damage.ramp(n, ab.growth), from)
			strike(u, pos, 3)
			if n >= (ab.count or 4) then
				return
			end
			local nextOne: Agent? = nil
			for _, b in byDistance(pos, Creatures.query(pos, ab.radius or 25)) do
				if not seen[b] then
					nextOne = b
					break
				end
			end
			if nextOne then
				leap(pos, nextOne, n + 1)
			elseif a.state ~= "Dead" then
				local side = Vector3.new(rng:NextNumber(-1, 1), 0.5, rng:NextNumber(-1, 1)).Unit * 9
				fx({
					t = "arrow",
					target = u.char,
					from = pos,
					to = pos + side,
					duration = 0.12,
					sig = true,
					mute = true,
					look = "note",
				})
				task.delay(0.14, leap, pos + side, a, n + 1)
			end
		end)
	end
	local origin = u.root.Position + MUZZLE
	local first = Creatures.alongRay(origin, u.aim3, ab.range, 3.5)[1]
	if first then
		leap(origin, first.a, 1)
	else
		local dist = clearDistance(origin, u.aim3, ab.range)
		local to = origin + u.aim3 * dist
		fx({ t = "arrow", target = u.char, from = origin, to = to, duration = dist / speed, sig = true })
		task.delay(dist / speed, strike, u, to, 3)
	end
end

local function doPlant(u: Use)
	local ab = u.ab
	local origin = u.root.Position + MUZZLE
	local spot = groundAt(u.point)
	local radius, count, interval = ab.radius or 10, ab.count or 3, ab.interval or 0.8
	local travel = math.max(0.15, (spot - origin).Magnitude / (ab.speed or 120))
	fx({ t = "arrow", target = u.char, from = origin, to = spot, duration = travel, sig = true })
	task.delay(travel, function()
		fx({
			t = "zone",
			target = u.char,
			pos = spot,
			radius = radius,
			duration = count * interval + 0.4,
			look = "oak",
		})
		hitArea(u, spot, radius, ab.damage)
		task.wait(interval)
		pulse(count, interval, function()
			fx({ t = "lash", target = u.char, pos = spot, radius = radius })
			hitArea(u, spot, radius, ab.amount or 0.5, { noStatus = true })
			return true
		end)
	end)
end

local function doSwarm(u: Use)
	local ab = u.ab
	local origin = u.root.Position
	local prey: { Agent } = {}
	for _, a in byDistance(origin, Creatures.query(origin, ab.range)) do
		if #prey < 5 and Damage.inArc(origin, u.aim, a.root.Position, 100) then
			table.insert(prey, a)
		end
	end
	pulse(ab.count or 8, ab.interval or 0.1, function(i)
		local from = u.root.Position + MUZZLE
		local a: Agent? = nil
		-- share the hornets out; one whose prey has fallen takes the next
		for k = 0, #prey - 1 do
			local candidate = prey[(i + k - 1) % #prey + 1]
			if candidate.state ~= "Dead" then
				a = candidate
				break
			end
		end
		local chosen = a
		if not chosen then
			local to = from + u.aim3 * 30 + Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(0, 6), 0)
			fx({
				t = "seek",
				target = u.char,
				from = from,
				to = to,
				duration = 0.6,
				look = "hornet",
				mute = i > 1,
			})
			return true
		end
		local travel = math.clamp((chosen.root.Position - from).Magnitude / (ab.speed or 60), 0.35, 1.1)
		fx({
			t = "seek",
			target = u.char,
			from = from,
			victim = chosen.model,
			duration = travel,
			look = "hornet",
			mute = i > 1,
		})
		task.delay(travel, function()
			if hit(u, chosen, ab.damage, from) > 0 then
				strike(u, chosen.root.Position, 2)
			end
		end)
		return true
	end)
end

local function doEcho(u: Use)
	local seconds = u.ab.duration or 6
	startBuff(u, seconds)
	fx({ t = "aura", target = u.char, duration = seconds, w = u.w.id })
end

local function doSkystrike(u: Use)
	local ab = u.ab
	local center, radius = groundAt(u.point), ab.radius or 24
	local delay = ab.duration or 1
	fx({ t = "skyshot", target = u.char, pos = center, radius = radius, duration = delay })
	task.delay(delay, function()
		local prey = byDistance(center, Creatures.query(center, radius))
		local times: { [Agent]: number } = {}
		pulse(ab.count or 6, ab.interval or 0.12, function(i)
			local a: Agent? = nil
			for k = 0, #prey - 1 do
				local candidate = prey[(i + k - 1) % #prey + 1]
				if candidate.state ~= "Dead" then
					a = candidate
					break
				end
			end
			local spot: Vector3
			if a then
				spot = groundAt(a.root.Position)
				times[a] = (times[a] or 0) + 1
				hit(u, a, ab.damage * Damage.ramp(times[a], ab.growth), spot + Vector3.new(0, 20, 0))
			else
				local ang, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, radius * 0.7)
				spot = groundAt(center + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r))
			end
			strike(u, spot, 4)
			fx({ t = "bolt_down", target = u.char, pos = spot, radius = 5, mute = i > 4 })
			return true
		end)
	end)
end

-- Signatures: summoner ----------------------------------------------------------------------------------------

local function doRally(u: Use)
	local seconds = u.ab.duration or 6
	startBuff(u, seconds)
	fx({ t = "rally", target = u.char, duration = seconds, name = u.ab.name, w = u.w.id })
end

local KINDS: { [string]: (Use) -> boolean? } = {
	Combo = doCombo :: any,
	Sweep = doSweep :: any,
	Bolt = doBolt :: any,
	Arrow = doArrow,
	Repeater = doRepeater :: any,
	Mark = doMark :: any,
	Lunge = doLunge :: any,
	Spin = doSpin :: any,
	Blink = doBlink :: any,
	Quake = doQuake :: any,
	Toll = doToll :: any,
	Orbit = doOrbit :: any,
	Bough = doBough :: any,
	Burst = doBurst :: any,
	Bloom = doBloom :: any,
	Cloud = doCloud :: any,
	Vortex = doVortex :: any,
	Beam = doBeam :: any,
	Rain = doRain :: any,
	Orb = doOrb :: any,
	Pierce = doPierce :: any,
	Volley = doVolley :: any,
	Chain = doChain :: any,
	Plant = doPlant :: any,
	Swarm = doSwarm :: any,
	Echo = doEcho :: any,
	Skystrike = doSkystrike :: any,
	Rally = doRally :: any,
}

-- Remote handler ---------------------------------------------------------------------------------------------

local SLOTS = { basic = true, signature = true }

local function validate(slot: any, aim: any, extra: any): boolean
	if type(slot) ~= "string" or not SLOTS[slot] then
		return false
	end
	if not (Net.isFiniteVector3(aim) and aim.Magnitude > 0.5 and aim.Magnitude < 1.5) then
		return false
	end
	return extra == nil
		or (type(extra) == "number" and extra == extra and extra >= 0 and extra < 10)
		or Net.isFiniteVector3(extra)
end

local function onUse(player: Player, slot: string, aimRaw: Vector3, extra: any)
	local char, _, root = Character.getAlive(player)
	if not char or not root or not PlayerData.get(player) or StatusEffects.isStunned(player) then
		return
	end
	local aim = flat(aimRaw)
	if aim.Magnitude < 0.1 then
		return
	end
	aim = aim.Unit
	-- shots follow the cursor in 3D (up at a perched owl, down a slope); pitch is capped at 60 degrees
	local pitch = math.clamp(aimRaw.Unit.Y, -0.866, 0.866)
	local aim3 = (aim * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)).Unit
	local w = Weapons.getEquipped(player)
	local sig = slot == "signature"
	local ab = if sig then w.signature else w.basic
	local run = KINDS[ab.kind]
	if not run then
		return
	end
	local s = stateOf(player)
	local now = os.clock()
	if now < (s.ready[slot] or 0) then
		return
	end
	local d = derived(player)
	local cd = if sig
		then ab.cooldown * d.cdrMult
		else Stats.basicInterval(ab.cooldown, d.speedMult) * COOLDOWN_TOLERANCE
	s.ready[slot] = now + cd
	if sig then
		Net.fireClient("CombatEvent", player, { t = "cooldown", slot = slot, duration = cd })
	end
	local stars = Weapons.stars(player, w.id)
	local strength = if sig then Forge.abilityMult(stars) else 1
	-- ground-aimed abilities: the point under the cursor, kept within range
	local point = root.Position + aim * ab.range * 0.6
	if typeof(extra) == "Vector3" then
		local to = extra - root.Position
		if flat(to).Magnitude <= ab.range + 4 and math.abs(to.Y) <= ab.range + 20 then
			point = extra
		else
			point = root.Position + aim * ab.range
		end
	end
	local fired = run({
		player = player,
		w = w,
		ab = ab,
		char = char,
		root = root,
		aim = aim,
		aim3 = aim3,
		hold = if type(extra) == "number" then extra else 0,
		point = point,
		power = w.damage * Forge.damageMult(stars, w.id) * strength * d.powerMult,
		strength = strength,
		crit = d.critChance,
		sig = sig,
	})
	if fired == false then
		s.ready[slot] = now -- not a shot: no cooldown
	end
end

-- Incoming damage: Defense mitigation.
local function incoming(player: Player, amount: number, _source: Instance?): number
	local defense = derived(player).defense
	return amount * CombatConfig.DefenseK / (CombatConfig.DefenseK + defense)
end

-- For companions, bosses and quests ---------------------------------------------------------------------------

function Combat.isLive(a: Agent): boolean
	return a.state ~= "Dead" and a.model.Parent ~= nil
end

-- The creature the Summoner marked, while it lives.
function Combat.getMark(player: Player): Agent?
	local s = states[player]
	local m: Agent? = if s then s.mark else nil
	-- a fallen mark stays stored until hopMarks has looked at it
	return if m and Combat.isLive(m) then m else nil
end

-- The creature this player hit in the last few seconds.
function Combat.lastTarget(player: Player): Agent?
	local s = states[player]
	if not s or os.clock() - s.lastAt > CombatConfig.LastTargetSeconds then
		return nil
	end
	local a: Agent? = s.last
	return if a and Combat.isLive(a) then a else nil
end

export type CompanionBuff = {
	attack: number, -- companions deal (1 + attack) x damage: skull rarity, stars and the running buff
	speed: number, -- attack rate and move speed x (1 + speed)
	heal: number, -- share of max HP healed per second
	echo: number, -- phantom copies beside each companion, each dealing CombatConfig.PhantomDamage of a hit
}

local NO_BUFF: CompanionBuff = table.freeze({ attack = 0, speed = 0, heal = 0, echo = 0 }) :: any

-- What the skull in this player's hand does for their team right now. All zero for the other classes.
-- The Power stat makes the running buff stronger; its plain damage bonus is NOT in `attack` (Companions
-- multiplies it in).
function Combat.companionBuff(player: Player): CompanionBuff
	local w = Weapons.getEquipped(player)
	if w.class ~= "Summoner" or not PlayerData.get(player) then
		return NO_BUFF
	end
	local stars = Weapons.stars(player, w.id)
	-- just holding the skull: its rarity and stars stand in for the weapon damage it doesn't have
	local attack = (1 + (w.companionPower or 0)) * Forge.damageMult(stars, w.id)
	local ab, age = buffOf(player, "Rally")
	local spec = ab and ab.companion
	if not spec then
		return { attack = attack - 1, speed = 0, heal = 0, echo = 0 }
	end
	local strength = Forge.abilityMult(stars) * derived(player).powerMult
	return {
		attack = attack * (1 + ((spec.attack or 0) + (spec.ramp or 0) * age) * strength) - 1,
		speed = (spec.speed or 0) * strength,
		heal = (spec.heal or 0) * strength,
		echo = spec.echo or 0,
	}
end

-- Attack-speed part of companionBuff, for callers that only need that.
function Combat.rallyBonus(player: Player): number
	return Combat.companionBuff(player).speed
end

-- Skulls whose mark leaps on when the marked creature falls (Foxfire, Worldbeast).
local function hopMarks(dead: Agent)
	for player, s in states do
		if s.mark == dead then
			s.mark = nil
			local ab = buffOf(player, "Rally")
			if ab and ab.companion and ab.companion.hop then
				local from = dead.root.Position
				local near = byDistance(from, Creatures.query(from, ab.radius or 40))[1]
				if near then
					setMark(player, near)
					fx({
						t = "markbolt",
						target = player.Character,
						from = from,
						to = near.root.Position,
						sig = true,
					})
				end
			end
		end
	end
end

function Combat.init()
	Net.on("UseAbility", validate, onUse)
	Character.addDamageHook(incoming)
	Creatures.Defeated:Connect(hopMarks)
	Bus.on("weaponLent", function(player)
		table.clear(stateOf(player).ready)
		Net.fireClient("CombatEvent", player, { t = "cooldown", slot = "signature", duration = 0 })
	end)
	local function forget(player: Player)
		states[player] = nil
	end
	Players.PlayerRemoving:Connect(forget)
	PlayerData.Reset:Connect(forget)
end

return Combat
