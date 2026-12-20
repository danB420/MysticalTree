--!strict
-- Player abilities for all four classes (GDD §10/§11). One shared framework: every weapon has a basic attack
-- (free), a defensive move (right click) and a signature ability (E). The server validates every use
-- (cooldowns shortened by Focus, stun, range, aim) and decides every hit; clients only draw effects.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local Damage = require(Shared.Logic.Damage)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local WeaponDefs = require(Shared.Content.Weapons)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local StatusEffects = require(script.Parent.StatusEffects)
local Weapons = require(script.Parent.Weapons)

type AbilityDef = WeaponDefs.AbilityDef
type WeaponDef = WeaponDefs.WeaponDef
type Agent = Creatures.Agent

local COOLDOWN_TOLERANCE = 0.85 -- latency allowance on basic-attack spacing
local HEAVY_HOLD = 0.6 -- seconds of hold that turn a combo swing into a heavy hit

type PState = {
	ready: { [string]: number }, -- slot -> os.clock() when usable
	lastBasic: number,
	combo: number,
	mark: Agent?,
	rallyUntil: number,
	rallyAmount: number,
}

local Combat = {}
local states: { [Player]: PState } = {}

local function stateOf(player: Player): PState
	local s = states[player]
	if not s then
		s = {
			ready = {},
			lastBasic = -math.huge,
			combo = 0,
			mark = nil,
			rallyUntil = 0,
			rallyAmount = 0,
		}
		states[player] = s
	end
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

-- Deals weapon damage to a creature. Returns damage applied.
-- `style` tells clients how loud to make the hit: "basic", "heavy" (charged/finisher) or "sig" (the E ability).
local function hitCreature(
	player: Player,
	a: Agent,
	raw: number,
	ability: AbilityDef,
	from: Vector3,
	style: string?
): number
	local dmg = Damage.mitigate(raw, a.species.defense, CombatConfig.DefenseK)
	local applied = Creatures.applyDamage(a, dmg, player)
	if applied > 0 then
		Character.markCombat(player)
		Net.fireAll("CombatEvent", {
			t = "hit",
			target = a.model,
			amount = applied,
			big = raw >= 30,
			by = player.UserId,
			w = Weapons.getEquipped(player).id,
			style = style or "basic",
			from = from,
		})
		local st = ability.status
		if st and a.state ~= "Dead" then
			Creatures.applyStatus(a, st.kind, st.duration, st.magnitude, a.root.Position - from)
		end
	end
	return applied
end

-- Pushes the player's character with a short-lived LinearVelocity (dashes, rolls, lunges).
local function dash(root: BasePart, dir: Vector3, speed: number, seconds: number)
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * speed
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	task.delay(seconds, function()
		lv:Destroy()
		att:Destroy()
	end)
end

local function groundAt(pos: Vector3, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else pos
end

-- Ability handlers -------------------------------------------------------------------------------------

local function doCombo(
	player: Player,
	w: WeaponDef,
	ab: AbilityDef,
	root: BasePart,
	aim: Vector3,
	hold: number
)
	local s = stateOf(player)
	local now = os.clock()
	local d = derived(player)
	local heavy = hold >= HEAVY_HOLD and now - s.lastBasic >= HEAVY_HOLD -- a hold can't be faster than its hold
	local mults = w.comboMultipliers or { 1 }
	s.combo = if now - s.lastBasic <= (w.comboWindow or 1) then s.combo % #mults + 1 else 1
	s.lastBasic = now
	local mult = if heavy then (ab.amount or 2) else mults[s.combo]
	Net.fireAll(
		"CombatEvent",
		{ t = "swing", target = root.Parent, combo = if heavy then 3 else s.combo, heavy = heavy }
	)
	local origin = root.Position
	local reach = ab.range + CombatConfig.ReachAllowanceStuds
	local hits = {}
	for _, a in Creatures.query(origin, reach) do
		if Damage.inArc(origin, aim, a.root.Position, w.arcDegrees or 110) then
			table.insert(hits, { a = a, d = (a.root.Position - origin).Magnitude })
		end
	end
	table.sort(hits, function(x, y)
		return x.d < y.d
	end)
	for i = 1, math.min(#hits, CombatConfig.MaxTargetsPerSwing) do
		local a = hits[i].a
		local finisher = heavy or s.combo == #mults
		hitCreature(
			player,
			a,
			w.damage * mult * d.powerMult,
			ab,
			origin,
			if finisher then "heavy" else "basic"
		)
		if heavy and a.state == "Windup" then
			Creatures.applyStatus(a, "Stun", 0.6, 0, nil) -- heavy hits always interrupt
		end
	end
end

local function projectile(
	player: Player,
	w: WeaponDef,
	ab: AbilityDef,
	root: BasePart,
	aim: Vector3,
	scale: number,
	kind: string,
	style: string?,
	reachMul: number? -- bow draw: a weak shot flies shorter and slower
)
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local d = derived(player)
	local reach = reachMul or 1
	local range = ab.range * reach
	local hits = Creatures.alongRay(origin, aim, range, ab.radius or 2)
	local target = hits[1]
	local dist = if target then target.d else range
	local speed = (ab.speed or 90) * (0.6 + 0.4 * reach)
	local travel = dist / speed
	Net.fireAll(
		"CombatEvent",
		{ t = kind, target = root.Parent, from = origin, to = origin + aim * dist, duration = travel }
	)
	if target then
		local a = target.a
		task.delay(travel, function()
			if a.state ~= "Dead" then
				hitCreature(player, a, w.damage * ab.damage * scale * d.powerMult, ab, origin, style)
			end
		end)
	end
end

local function doMark(player: Player, ab: AbilityDef, root: BasePart, aim: Vector3)
	local hits = Creatures.alongRay(root.Position + Vector3.new(0, 1.5, 0), aim, ab.range, ab.radius or 3)
	local s = stateOf(player)
	local target = hits[1]
	if target then
		s.mark = target.a
		Character.markCombat(player)
		Net.fireClient("CombatEvent", player, { t = "mark", target = target.a.model })
	end
	Net.fireAll("CombatEvent", {
		t = "markbolt",
		target = root.Parent,
		from = root.Position,
		to = if target then target.a.root.Position else root.Position + aim * ab.range,
	})
end

local function doBurst(
	player: Player,
	w: WeaponDef,
	ab: AbilityDef,
	char: Model,
	_root: BasePart,
	point: Vector3
)
	local d = derived(player)
	local center = groundAt(point, { char })
	local delay = ab.duration or 0.9
	Net.fireAll(
		"CombatEvent",
		{ t = "burst", target = char, pos = center, radius = ab.radius, duration = delay }
	)
	task.delay(delay, function()
		for _, a in Creatures.query(center, ab.radius or 8) do
			hitCreature(player, a, w.damage * ab.damage * d.powerMult, ab, center, "sig")
		end
	end)
end

local function doPierce(player: Player, w: WeaponDef, ab: AbilityDef, root: BasePart, aim: Vector3)
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local d = derived(player)
	for _, h in Creatures.alongRay(origin, aim, ab.range, ab.radius or 3) do
		hitCreature(player, h.a, w.damage * ab.damage * d.powerMult, ab, origin, "sig")
	end
	Net.fireAll(
		"CombatEvent",
		{ t = "pierce", target = root.Parent, from = origin, to = origin + aim * ab.range }
	)
end

local function doLunge(player: Player, w: WeaponDef, ab: AbilityDef, root: BasePart, aim: Vector3)
	local d = derived(player)
	local speed = ab.speed or 70
	local seconds = ab.range / speed
	dash(root, aim, speed, seconds)
	Net.fireAll("CombatEvent", {
		t = "lunge",
		target = root.Parent,
		duration = seconds,
		from = root.Position,
		to = root.Position + aim * ab.range,
	})
	task.delay(seconds, function()
		local origin = root.Position
		Net.fireAll("CombatEvent", { t = "swing", target = root.Parent, combo = 3, heavy = true })
		for _, a in Creatures.query(origin, ab.radius or 8) do
			if Damage.inArc(origin, aim, a.root.Position, 160) then
				hitCreature(player, a, w.damage * ab.damage * d.powerMult, ab, origin, "sig")
			end
		end
	end)
end

-- Remote handler ---------------------------------------------------------------------------------------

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
	if not char or not root then
		return
	end
	local s = stateOf(player)
	if StatusEffects.isStunned(player) then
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
	root.CFrame = CFrame.lookAt(root.Position, root.Position + aim) -- face the attack
	local w = Weapons.getEquipped(player)
	local ab: AbilityDef? = if slot == "basic" then w.basic else w.signature
	if not ab then
		return
	end
	local now = os.clock()
	local d = derived(player)
	local cd = if slot == "basic"
		then ab.cooldown / d.speedMult * COOLDOWN_TOLERANCE
		else ab.cooldown * d.cdrMult
	if now < (s.ready[slot] or 0) then
		return
	end
	s.ready[slot] = now + cd
	if slot ~= "basic" then
		Net.fireClient("CombatEvent", player, { t = "cooldown", slot = slot, duration = cd })
	end
	local kind = ab.kind
	local hold = if type(extra) == "number" then extra else 0
	if kind == "Combo" then
		doCombo(player, w, ab, root, aim, hold)
	elseif kind == "Bolt" then
		projectile(player, w, ab, root, aim3, 1, "bolt", if slot == "basic" then "basic" else "sig")
	elseif kind == "Arrow" then
		-- the shot is the draw (dan 2026-12-20): a tap below minDraw doesn't fire; damage, reach and arrow
		-- speed grow with the draw. Draw time can't exceed the real time since the last arrow (no spam).
		local full = ab.duration or 1
		local minDraw = ab.minDraw or 0
		local draw = math.clamp(math.min(hold, now - s.lastBasic), 0, full)
		if draw < minDraw then
			s.ready[slot] = now -- not a shot: no cooldown
			return
		end
		s.lastBasic = now
		local t = if full > minDraw then (draw - minDraw) / (full - minDraw) else 1
		projectile(
			player,
			w,
			ab,
			root,
			aim3,
			0.3 + 0.7 * t,
			"arrow",
			if t >= 0.95 then "heavy" else "basic",
			0.55 + 0.45 * t
		)
	elseif kind == "Mark" then
		doMark(player, ab, root, aim3)
	elseif kind == "Lunge" then
		doLunge(player, w, ab, root, aim)
	elseif kind == "Burst" then
		local point = if typeof(extra) == "Vector3" then extra else root.Position + aim * 20
		if (flat(point - root.Position)).Magnitude > ab.range + 4 then
			point = root.Position + aim * ab.range
		end
		doBurst(player, w, ab, char, root, point)
	elseif kind == "Pierce" then
		doPierce(player, w, ab, root, aim3)
	elseif kind == "Rally" then
		s.rallyUntil = now + (ab.duration or 6)
		s.rallyAmount = (ab.amount or 0.25) * d.powerMult
		Net.fireAll("CombatEvent", { t = "rally", target = char, duration = ab.duration })
	end
end

-- Incoming damage: Defense mitigation.
local function incoming(player: Player, amount: number, _source: Instance?): number
	local defense = derived(player).defense
	return amount * CombatConfig.DefenseK / (CombatConfig.DefenseK + defense)
end

-- For the Summoner's companions.
function Combat.getMark(player: Player): Agent?
	local s = states[player]
	local m = s and s.mark
	if m and m.state == "Dead" then
		s.mark = nil
		return nil
	end
	return m
end

function Combat.rallyBonus(player: Player): number
	local s = states[player]
	return if s and os.clock() < s.rallyUntil then s.rallyAmount else 0
end

function Combat.init()
	Net.on("UseAbility", validate, onUse)
	Character.addDamageHook(incoming)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return Combat
