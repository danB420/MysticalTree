--!strict
-- The active team (GDD §7): every equipped creature lives beside its owner and fights on its own.
--   Follow: a loose group behind the owner, strolling around them when they stand still.
--   Fight: the Summoner's mark > what the player hit last > whatever is attacking the player. Tanks peel off to
--   protect the owner. Basic attacks by Attack/AttackSpeed/range; each species' signature by its own condition.
--   Hurt: enemy area attacks hit companions, and Tanks take a share of blows aimed at the owner. At 0 HP a
--   companion is down for a while and then returns; it is never lost.
-- The server decides everything at 10 Hz. Clients draw attacks from CombatEvent "companion*" (CompanionFx) and
-- read HP and cooldowns from model attributes (CompanionHud). Models are tagged "Companion", never "Creature".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local Config = require(Shared.Config.Companion)
local RarityConfig = require(Shared.Config.Rarity)
local CompanionDefs = require(Shared.Content.Companions)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureStats = require(Shared.Logic.CreatureStats)
local Damage = require(Shared.Logic.Damage)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Stations = require(script.Parent.Stations)
local StatusEffects = require(script.Parent.StatusEffects)
local Sync = require(script.Parent.Sync)
local Body = require(script.Body)

type Agent = Creatures.Agent
type CompanionDef = CompanionDefs.CompanionDef
type Phase = "ready" | "windup" | "dash" | "flurry" | "recover"

type Companion = {
	id: string,
	owner: Player,
	level: number,
	def: CompanionDef,
	stats: CreatureStats.StatBlock,
	element: string?,
	model: Model,
	root: BasePart,
	body: Body.Body,
	size: number, -- rough half width, for area hits
	hp: number,
	maxHp: number,
	state: string,
	moving: boolean,
	airborne: boolean,
	phase: Phase,
	phaseEnd: number,
	signature: boolean, -- the current action is the signature
	victim: Agent?,
	struck: { [Agent]: boolean },
	dashFrom: Vector3,
	dashSpeed: number,
	dashDir: Vector3,
	hitsLeft: number,
	nextHit: number,
	nextAttack: number,
	signatureAt: number, -- os.clock() when the signature is ready
	nextLook: number, -- how often a ready signature checks its condition
	lastHurt: number,
	lastFight: number,
	roam: Vector3,
	nextRoam: number,
	highSince: number,
}
type Memo = { fraction: number, at: number, downUntil: number?, downAt: number? }
type Team = {
	list: { Companion },
	memo: { [string]: Memo }, -- health of creatures that are down or were swapped out this session
	heading: Vector3,
	stillSince: number,
	target: Agent?,
	marked: boolean,
	lastStrike: number,
	ignoreTarget: Agent?,
	ignoreUntil: number,
	threat: Agent?,
	threatDistance: number,
	nextScan: number,
	nextReconcile: number,
	nextRegen: number,
	damageMult: number,
	buff: Buff,
	ward: number,
	wardUntil: number,
	haste: number, -- extra speed of a Tailwind
	hasteUntil: number,
	inHub: boolean,
	dirty: boolean,
	nextSync: number,
}
-- What the Summoner's skull does for the team right now (Combat.companionBuff); all zero for other classes.
type Buff = { attack: number, speed: number, heal: number, echo: number }

-- Resolved in init(): Combat may itself use Companions.heal, so it isn't required at load time.
local Combat: {
	getMark: (Player) -> Agent?,
	lastTarget: (Player) -> Agent?,
	companionBuff: (Player) -> Buff,
}

local TAG = "Companion"
local ELEMENTS = { "Fire", "Ice", "Poison", "Electric" }
local FLANKS = { 1.2, -1.2, 2.2, -2.2, math.pi } -- where each fights around its target; the owner's lane stays open
local BEHIND = { 0.45, -0.45, 1.05, -1.05, 0 }
local NO_BUFF: Buff = { attack = 0, speed = 0, heal = 0, echo = 0 }
local ECHO_DELAY = 0.12 -- a phantom copy strikes this long after the companion
local DOWN_LINGER = 1.1 -- the fallen model stays this long while it fades

local Companions = {}
local teams: { [Player]: Team } = {}
local folder: Folder
local rng = Random.new()

-- Helpers ------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function turn(v: Vector3, angle: number): Vector3
	return CFrame.Angles(0, angle, 0) * v
end

local function distToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	if len2 < 1e-6 then
		return (p - a).Magnitude
	end
	return (p - (a + ab * math.clamp((p - a):Dot(ab) / len2, 0, 1))).Magnitude
end

-- How far from its middle a companion steps up to it. A giant's radius reaches from its chest to the floor, so that
-- every hit counts; beside its legs is much closer than that.
local function edgeOf(a: Agent): number
	return a.stance or a.radius
end

local function alive(a: Agent?): boolean
	return a ~= nil and a.state ~= "Dead" and a.root.Parent ~= nil
end

-- In a fight, so area attacks may hit it: a herd grazing next door is left alone.
local function hostile(a: Agent, victim: Agent?): boolean
	return a == victim or a.target ~= nil
end

-- `attack` (an AttackKind of Content/Species) and `seconds` tell the client which movement to play and how long.
local function setState(c: Companion, s: string, attack: string?, seconds: number?)
	if c.state ~= s then
		c.state = s
		if attack then
			c.model:SetAttribute("Attack", attack)
		end
		c.model:SetAttribute("PhaseSeconds", seconds)
		c.model:SetAttribute("State", s)
	end
end

-- The movement that goes with a signature.
local SIGNATURE_MOVE: { [string]: string } = {
	Charge = "Charge",
	Dive = "Swoop",
	Slam = "Slam",
	Flurry = "Flurry",
	Heal = "Nova",
	Shield = "Nova",
	Haste = "Nova",
	Bolt = "Projectile",
	Poison = "Projectile",
}

-- Attack visuals go to players close enough to see them.
local function tell(at: Vector3, ev: { [string]: any })
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char.PrimaryPart
		if root and (root.Position - at).Magnitude <= Config.EffectRange then
			Net.fireClient("CombatEvent", p, ev)
		end
	end
end

local function showHp(c: Companion)
	c.model:SetAttribute("HP", math.ceil(c.hp))
	c.model:SetAttribute("MaxHP", math.ceil(c.maxHp))
end

local function newTeam(): Team
	return {
		list = {},
		memo = {},
		heading = Vector3.xAxis,
		stillSince = 0,
		target = nil,
		marked = false,
		lastStrike = 0,
		ignoreTarget = nil,
		ignoreUntil = 0,
		threat = nil,
		threatDistance = math.huge,
		nextScan = 0,
		nextReconcile = 0,
		nextRegen = 0,
		damageMult = 1,
		buff = NO_BUFF,
		ward = 0,
		wardUntil = 0,
		haste = 0,
		hasteUntil = 0,
		inHub = false,
		dirty = true,
		nextSync = 0,
	}
end

-- Models -------------------------------------------------------------------------------------------------

-- A soft little spirit, for a species whose model isn't in the place yet.
local function spirit(def: CompanionDef): Model
	local m = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(3, 3, 3)
	root.Transparency = 1
	root.CFrame = CFrame.new(0, 2.4, 0)
	root.Parent = m
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(4.5, 4.5, 4.5)
	body.Material = Enum.Material.SmoothPlastic
	body.Color = def.color
	body.Transparency = 0.15
	body.CFrame = root.CFrame
	body.Parent = m
	local joint = Instance.new("Motor6D")
	joint.Name = "Root"
	joint.Part0, joint.Part1 = root, body
	joint.Parent = root
	m.PrimaryPart = root
	return m
end

local function template(modelName: string?): Model?
	if not modelName then
		return nil
	end
	for _, lib in
		{ ServerStorage:FindFirstChild("Creatures"), ReplicatedStorage:FindFirstChild("CreatureDisplays") }
	do
		local m = lib:FindFirstChild(modelName)
		if m and m:IsA("Model") and m.PrimaryPart then
			return m
		end
	end
	return nil
end

-- Distance from the root's centre down to the feet, before scaling.
local function hipOf(model: Model): number
	local root = model.PrimaryPart :: BasePart
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.HipHeight > 0 then
		return hum.HipHeight + root.Size.Y / 2
	end
	local cf, size = model:GetBoundingBox()
	return math.max(0.5, root.Position.Y - (cf.Position.Y - size.Y / 2))
end

-- Same tint as the inventory preview (CreatureView), so a mutated creature looks the same everywhere.
local ELEMENT_TINT: { [string]: Color3 } = {
	Fire = Color3.fromRGB(255, 140, 90),
	Ice = Color3.fromRGB(150, 210, 255),
	Poison = Color3.fromRGB(150, 255, 120),
	Electric = Color3.fromRGB(255, 240, 120),
}
local function tint(model: Model, color: Color3)
	local skin = model:FindFirstChild("TintSkin") -- skinned creatures carry their tintable surface apart
	if skin and model:FindFirstChild("Body") then
		skin.Parent = model:FindFirstChild("Body")
	end
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			pcall(function()
				(d :: any).Color = color
			end)
		elseif d:IsA("BasePart") and not d:FindFirstChildOfClass("SurfaceAppearance") then
			d.Color = d.Color:Lerp(color, 0.5)
		end
	end
end

local function spotBehind(team: Team, index: number, ownerPos: Vector3): Vector3
	local k = (index - 1) % #BEHIND + 1
	local away = Config.FormationNear + Config.FormationStep * (index - 1)
	return ownerPos + turn(-team.heading, BEHIND[k]) * away
end

-- A free place for a companion to appear: its spot in the group, or closer in when a wall is in the way.
local function appearAt(team: Team, index: number, ownerPos: Vector3): Vector3
	local spot = spotBehind(team, index, ownerPos)
	local g = Body.ground(spot, 6)
	if not Body.clearLine(ownerPos, spot) or not g or math.abs(g.Y - ownerPos.Y) > 12 then
		return ownerPos + (spot - ownerPos).Unit * 2.5
	end
	return Vector3.new(spot.X, ownerPos.Y, spot.Z)
end

local function spawnCompanion(
	player: Player,
	team: Team,
	id: string,
	rec: any,
	ownerPos: Vector3,
	now: number
)
	local def = CompanionDefs.get(rec.s)
	local species = (SpeciesDefs :: any)[rec.s]
	local source = template(species and species.modelName)
	local model = if source then source:Clone() else spirit(def)
	local hip = hipOf(model) * def.scale
	model:ScaleTo(model:GetScale() * def.scale)
	model.Name = "Companion"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = model.PrimaryPart :: BasePart
	local kind: Body.Kind = if species then species.locomotion else "Walk"
	local element = ELEMENTS[tonumber(rec.m) or 0]
	if element then
		tint(model, ELEMENT_TINT[element])
	end
	local body = Body.new(model, root, kind, hip)
	local stats = CreatureStats.derive(rec)
	local memo = team.memo[id]
	local fraction = 1
	if memo then
		-- a creature that was swapped out rests while it is away
		fraction = math.clamp(memo.fraction + (now - memo.at) * Config.RegenPerSecond, 0.1, 1)
		team.memo[id] = nil
	end
	local c: Companion = {
		id = id,
		owner = player,
		level = rec.l,
		def = def,
		stats = stats,
		element = element,
		model = model,
		root = root,
		body = body,
		size = math.max(1.2, root.Size.Z * 0.5),
		hp = stats.HP * fraction,
		maxHp = stats.HP,
		state = "",
		moving = false,
		airborne = false,
		phase = "ready",
		phaseEnd = 0,
		signature = false,
		victim = nil,
		struck = {},
		dashFrom = Vector3.zero,
		dashSpeed = 0,
		dashDir = Vector3.zAxis,
		hitsLeft = 0,
		nextHit = 0,
		nextAttack = now + rng:NextNumber(0.2, 0.8),
		signatureAt = now + Config.FirstSignatureDelay + rng:NextNumber(0, 1),
		nextLook = 0,
		lastHurt = 0,
		lastFight = 0,
		roam = Vector3.zero,
		nextRoam = 0,
		highSince = 0,
	}
	table.insert(team.list, c)
	model:SetAttribute("SpeciesId", rec.s)
	model:SetAttribute("DisplayName", rec.n or (species and species.displayName) or "Companion")
	model:SetAttribute("GivenName", rec.n)
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("CreatureId", id)
	model:SetAttribute("Rarity", RarityConfig.Tiers[rec.r] or "Common")
	model:SetAttribute("Mutation", element)
	model:SetAttribute("Hip", hip)
	model:SetAttribute("SignatureAt", Workspace:GetServerTimeNow() + (c.signatureAt - now))
	model:SetAttribute("SignatureCooldown", def.signature.cooldown)
	showHp(c)
	setState(c, "Idle")
	Body.warp(body, appearAt(team, #team.list, ownerPos), team.heading)
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	CollectionService:AddTag(model, TAG)
	team.dirty = true
end

local function remove(team: Team, index: number, linger: number)
	local c = team.list[index]
	table.remove(team.list, index)
	Body.release(c.body)
	team.dirty = true
	if linger > 0 then
		task.delay(linger, function()
			c.model:Destroy()
		end)
	else
		c.model:Destroy()
	end
end

local function clearTeam(player: Player)
	local team = teams[player]
	if team then
		for i = #team.list, 1, -1 do
			remove(team, i, 0)
		end
	end
	teams[player] = nil
end

-- Makes the companions in the world match the equipped team: new ones appear, swapped ones leave, fallen ones
-- return when their time is up, fed ones grow stronger.
local function reconcile(player: Player, team: Team, data: any, ownerPos: Vector3, now: number)
	local wanted = data.team.activeIds
	local slots = CreatureStats.teamSlots(data.player.level or 1)
	for i = #team.list, 1, -1 do
		local c = team.list[i]
		local rec = data.creatures[c.id]
		local at = table.find(wanted, c.id)
		if not rec or not at or at > slots then
			if rec then
				team.memo[c.id] = { fraction = c.hp / c.maxHp, at = now }
			end
			tell(c.root.Position, { t = "companionLeave", pos = c.root.Position, color = c.def.color })
			remove(team, i, 0)
		else
			if rec.l ~= c.level then
				local fraction = c.hp / c.maxHp
				c.level = rec.l
				c.stats = CreatureStats.derive(rec)
				c.maxHp = c.stats.HP
				c.hp = c.maxHp * fraction
				showHp(c)
				team.dirty = true
			end
			if rec.n ~= c.model:GetAttribute("GivenName") then
				local species = (SpeciesDefs :: any)[rec.s]
				c.model:SetAttribute("GivenName", rec.n)
				c.model:SetAttribute("DisplayName", rec.n or (species and species.displayName) or "Companion")
			end
		end
	end
	for id in team.memo do
		if not data.creatures[id] then
			team.memo[id] = nil
		end
	end
	for i = 1, math.min(#wanted, slots) do
		local id = wanted[i]
		local rec = data.creatures[id]
		local out = false
		for _, c in team.list do
			if c.id == id then
				out = true
				break
			end
		end
		if rec and not out then
			local memo = team.memo[id]
			local ready = true
			if memo and memo.downUntil then
				local back = memo.downUntil
				if team.inHub then
					back = math.min(back, (memo.downAt or now) + Config.HubDownSeconds)
				end
				ready = now >= back
				if ready then
					memo.fraction = if team.inHub then 1 else Config.ReviveFraction
					memo.at = now
				end
			end
			if ready then
				spawnCompanion(player, team, id, rec, ownerPos, now)
			end
		end
	end
	-- the Summoner's bond (Power strengthens it); other classes' companions fight at their own strength
	team.damageMult = 1
	if data.player.class == "Summoner" and #team.list > 0 then
		local bond = Config.SummonerBond[math.min(#team.list, #Config.SummonerBond)]
		team.damageMult = bond * Stats.derive(data.player.stats, CombatConfig.PlayerBaseHP).powerMult
	end
end

-- Damage taken -------------------------------------------------------------------------------------------

local function hurt(c: Companion, raw: number, now: number)
	local team = teams[c.owner]
	if not team or c.hp <= 0 or now - c.lastHurt < Config.HurtGapSeconds then
		return
	end
	c.lastHurt = now
	c.lastFight = now
	c.hp = math.max(0, c.hp - Damage.mitigate(raw, c.stats.Defense, CombatConfig.DefenseK))
	showHp(c)
	if c.hp > 0 then
		return
	end
	-- down, never lost: fades into motes and comes back later
	local index = table.find(team.list, c)
	if index then
		team.memo[c.id] = { fraction = 0, at = now, downAt = now, downUntil = now + Config.DownSeconds }
		setState(c, "Dead")
		tell(c.root.Position, { t = "companionDown", model = c.model, color = c.def.color })
		remove(team, index, DOWN_LINGER)
	end
end

-- An enemy attack landed. Area attacks hit every companion in them; a single blow grazes the nearest one.
local function onEnemyAttack(a: Agent, atk: any, _target: Player?, center: Vector3, radius: number)
	local now = os.clock()
	local raw = a.attack * (tonumber(atk and atk.damage) or 1)
	local single = atk and atk.kind == "Melee"
	for _, team in teams do
		local nearest, nearestD = nil, math.huge
		for i = #team.list, 1, -1 do
			local c = team.list[i]
			local d = flatDist(c.root.Position, center) - c.size
			if d <= radius and math.abs(c.root.Position.Y - center.Y) <= radius + 6 then
				if not single then
					hurt(c, raw * Config.AreaShare, now)
				elseif d < nearestD then
					nearest, nearestD = c, d
				end
			end
		end
		if nearest then
			hurt(nearest, raw * Config.MeleeShare, now)
		end
	end
end

-- Blows aimed at the owner: a ward swallows them first, then a Tank close by takes its share.
local function onOwnerDamage(player: Player, amount: number, source: Instance?): number
	local team = teams[player]
	if not team or amount <= 0 then
		return amount
	end
	local now = os.clock()
	if team.ward > 0 and now < team.wardUntil then
		local taken = math.min(team.ward, amount)
		team.ward -= taken
		amount -= taken
		if team.ward <= 0 and player.Character then
			tell(player.Character:GetPivot().Position, { t = "companionWardEnd", target = player.Character })
		end
		if amount <= 0 then
			return 0
		end
	end
	if not (source and source:GetAttribute("AgentId")) then
		return amount
	end
	local _, _, root = Character.getAlive(player)
	if not root then
		return amount
	end
	for _, c in team.list do
		if c.def.role == "Tank" and flatDist(c.root.Position, root.Position) <= Config.GuardRange then
			local share = amount * Config.GuardShare
			tell(c.root.Position, { t = "companionGuard", model = c.model, color = c.def.color })
			hurt(c, share, now)
			return amount - share
		end
	end
	return amount
end

-- Damage dealt -------------------------------------------------------------------------------------------

local strike: (c: Companion, a: Agent, mult: number, style: string) -> number
function strike(c: Companion, a: Agent, mult: number, style: string): number
	local team = teams[c.owner]
	if not team or not alive(a) then
		return 0
	end
	local raw = c.stats.Attack * mult * team.damageMult * (1 + team.buff.attack)
	if team.marked and a == team.target then
		raw *= 1 + Config.MarkBonus
	end
	local element = if style == "signature" then c.element else nil
	if element then
		raw *= 1 + Config.ElementBonus
	end
	local at = a.root.Position
	local dealt = Damage.mitigate(raw, a.species.defense, CombatConfig.DefenseK)
	local applied = Creatures.applyDamage(a, dealt, c.owner, true)
	if applied > 0 then
		c.lastFight = os.clock()
		Character.markCombat(c.owner)
		tell(at, {
			t = "companionHit",
			target = a.model,
			pos = at,
			from = c.root.Position,
			amount = applied,
			owner = c.owner.UserId,
			style = style,
			color = c.def.color,
			element = element,
		})
		-- phantom copies (skull signatures) repeat every blow, except the quick ones of a flurry
		if style ~= "echo" and team.buff.echo > 0 and c.phase ~= "flurry" then
			for i = 1, team.buff.echo do
				task.delay(ECHO_DELAY * i, strike, c, a, mult * CombatConfig.PhantomDamage, "echo")
			end
		end
	end
	return applied
end

local function applyStatus(c: Companion, a: Agent, from: Vector3)
	local st = c.def.signature.status
	local team = teams[c.owner]
	if not st or not team or not alive(a) then
		return
	end
	local magnitude = st.magnitude
	if st.kind == "Poison" then -- written as a share of Attack per second
		magnitude *= c.stats.Attack * team.damageMult * (1 + team.buff.attack)
	end
	Creatures.applyStatus(a, st.kind, st.duration, magnitude, a.root.Position - from, c.owner, true)
end

-- Hits every enemy of the fight inside a circle with the signature.
local function signatureArea(c: Companion, center: Vector3, radius: number)
	for _, a in Creatures.query(center, radius) do
		if hostile(a, c.victim) then
			strike(c, a, c.def.signature.power, "signature")
			applyStatus(c, a, center)
		end
	end
	tell(center, {
		t = "companionImpact",
		pos = center - Vector3.new(0, c.body.hip, 0),
		radius = radius,
		color = c.def.color,
		element = c.element,
		kind = c.def.signature.kind,
	})
end

-- Healing ------------------------------------------------------------------------------------------------

local function healOne(c: Companion, amount: number)
	c.hp = math.min(c.maxHp, c.hp + amount)
	showHp(c)
end

-- Heals every standing companion of this player by a fraction of its max HP (weapon signatures use it).
function Companions.heal(player: Player, fraction: number)
	local team = teams[player]
	if not team then
		return
	end
	for _, c in team.list do
		healOne(c, c.maxHp * fraction)
		tell(c.root.Position, { t = "companionHeal", target = c.model, color = c.def.color })
	end
	team.dirty = true
end

-- Companions standing in the world right now (fallen ones don't count until they return).
function Companions.activeCount(player: Player): number
	local team = teams[player]
	return if team then #team.list else 0
end

-- Actions ------------------------------------------------------------------------------------------------

local function standStill(c: Companion, now: number)
	if c.airborne then
		Body.hover(c.body)
	else
		Body.hold(c.body, now)
	end
end

local function recover(c: Companion, now: number, seconds: number)
	c.phase = "recover"
	c.phaseEnd = now + seconds
	c.signature = false
	standStill(c, now)
	setState(c, "Recover", nil, seconds)
end

-- How much faster the team is right now: the skull's rally and a Tailwind together.
local function quickness(team: Team, now: number): number
	return team.buff.speed + (if now < team.hasteUntil then team.haste else 0)
end

local function beginBasic(c: Companion, a: Agent, now: number)
	local team = teams[c.owner]
	local rate = c.stats.AttackSpeed * (1 + (if team then quickness(team, now) else 0))
	c.nextAttack = now + math.max(0.3, 1 / rate)
	c.phase = "windup"
	c.phaseEnd = now + math.min(Config.WindupSeconds, 0.35 / rate)
	c.signature = false
	c.victim = a
	standStill(c, now)
	Body.face(c.body, a.root.Position)
	setState(c, "Windup", if c.def.ranged then "Projectile" else "Melee", c.phaseEnd - now)
end

local function resolveBasic(c: Companion, now: number)
	local a = c.victim
	if not a or not alive(a) then
		recover(c, now, 0.05)
		return
	end
	local from, to = c.root.Position, a.root.Position
	local travel = if c.def.ranged then (to - from).Magnitude / Config.ShotSpeed else 0
	tell(from, {
		t = "companionAttack",
		model = c.model,
		from = from,
		to = to,
		target = a.model,
		ranged = c.def.ranged,
		duration = travel,
		color = c.def.color,
	})
	if travel > 0 then
		task.delay(travel, function()
			if c.hp > 0 then
				strike(c, a, 1, "basic")
			end
		end)
	elseif flatDist(from, to) - edgeOf(a) <= c.def.attackRange + 5 then
		strike(c, a, 1, "basic")
	end
	recover(c, now, Config.RecoverSeconds)
end

local function beginSignature(c: Companion, a: Agent?, now: number)
	local sig = c.def.signature
	c.signatureAt = now + sig.cooldown
	c.model:SetAttribute("SignatureAt", Workspace:GetServerTimeNow() + sig.cooldown)
	c.phase = "windup"
	c.phaseEnd = now + Config.SignatureWindup
	c.signature = true
	c.victim = a
	table.clear(c.struck)
	standStill(c, now)
	if a then
		Body.face(c.body, a.root.Position)
	end
	setState(c, "Windup", SIGNATURE_MOVE[sig.kind] or "Melee", Config.SignatureWindup)
	tell(c.root.Position, {
		t = "companionSignature",
		model = c.model,
		name = sig.name,
		kind = sig.kind,
		owner = c.owner.UserId,
		duration = Config.SignatureWindup,
		color = c.def.color,
		element = c.element,
	})
end

local function beginDash(c: Companion, dir: Vector3, distance: number, now: number)
	c.phase = "dash"
	c.dashFrom = c.root.Position
	c.dashDir = dir
	c.dashSpeed = Config.DashSpeed
	c.phaseEnd = now + Body.freeDistance(c.body, dir, distance) / Config.DashSpeed -- stops at walls
	setState(c, "Strike", "Charge", c.phaseEnd - now)
end

local function healTeam(c: Companion)
	local sig = c.def.signature
	local amount = c.maxHp * sig.power
	local reach = sig.radius or 20
	local char, hum, root = Character.getAlive(c.owner)
	if char and hum and root and flatDist(root.Position, c.root.Position) <= math.max(reach, sig.range) then
		hum.Health = math.min(hum.MaxHealth, hum.Health + amount)
		tell(root.Position, { t = "companionHeal", target = char, amount = amount, color = c.def.color })
	end
	local team = teams[c.owner]
	for _, mate in if team then team.list else {} do
		if flatDist(mate.root.Position, c.root.Position) <= reach then
			healOne(mate, amount)
			tell(mate.root.Position, { t = "companionHeal", target = mate.model, color = c.def.color })
		end
	end
end

local function resolveSignature(c: Companion, now: number)
	local sig = c.def.signature
	local a = c.victim
	local pos = c.root.Position
	if sig.kind == "Heal" then
		healTeam(c)
		recover(c, now, 0.35)
		return
	elseif sig.kind == "Shield" then
		local team = teams[c.owner]
		local char = c.owner.Character
		if team and char then
			team.ward = c.maxHp * sig.power
			team.wardUntil = now + (sig.duration or 6)
			tell(pos, {
				t = "companionWard",
				target = char,
				from = pos,
				duration = sig.duration or 6,
				color = c.def.color,
			})
		end
		recover(c, now, 0.35)
		return
	end
	if sig.kind == "Haste" then
		local seconds = sig.duration or 6
		local team = teams[c.owner]
		if team then
			team.haste, team.hasteUntil = sig.power, now + seconds
			for _, mate in team.list do
				tell(
					mate.root.Position,
					{ t = "companionHaste", target = mate.model, color = c.def.color, duration = seconds }
				)
			end
		end
		if StatusEffects.apply(c.owner, "Haste", seconds, sig.power) then
			tell(
				pos,
				{ t = "companionHaste", target = c.owner.Character, color = c.def.color, duration = seconds }
			)
		end
		recover(c, now, 0.35)
		return
	end
	if not a or not alive(a) then
		recover(c, now, 0.1)
		return
	end
	local to = a.root.Position
	local away = flat(to - pos)
	local dir = if away.Magnitude > 0.1 then away.Unit else c.root.CFrame.LookVector
	if sig.kind == "Charge" then
		beginDash(c, dir, away.Magnitude + 7, now) -- runs on past the target
	elseif sig.kind == "Dive" then
		beginDash(c, (to - pos).Unit, (to - pos).Magnitude, now)
	elseif sig.kind == "Slam" then
		if away.Magnitude - edgeOf(a) > (sig.radius or 8) * 0.6 then
			beginDash(c, dir, math.max(1, away.Magnitude - edgeOf(a) - 2), now)
		else
			signatureArea(c, pos, sig.radius or 8)
			recover(c, now, 0.4)
		end
	elseif sig.kind == "Flurry" then
		c.phase = "flurry"
		c.hitsLeft = sig.hits or 4
		c.nextHit = now
		setState(c, "Strike", nil, c.hitsLeft * Config.FlurryGap)
	else -- Bolt, Poison: something flies to the target
		local lob = sig.kind == "Poison"
		local land = if lob then Body.ground(to, 4) or to else to
		local travel = (land - pos).Magnitude / (if lob then Config.LobSpeed else Config.ShotSpeed)
		tell(pos, {
			t = "companionShot",
			from = pos,
			to = land,
			lob = lob,
			duration = travel,
			radius = sig.radius,
			color = c.def.color,
			element = c.element,
		})
		task.delay(travel, function()
			if c.hp <= 0 then
				return
			elseif lob then
				signatureArea(c, land + Vector3.new(0, c.body.hip, 0), sig.radius or 6)
			else
				strike(c, a, sig.power, "signature")
				applyStatus(c, a, pos)
			end
		end)
		recover(c, now, 0.35)
	end
end

local function stepDash(c: Companion, now: number, dt: number)
	local sig = c.def.signature
	local pos = c.root.Position
	if sig.kind == "Charge" then
		for _, a in Creatures.query(pos, (sig.radius or 4) + Config.DashSpeed * dt) do
			if
				not c.struck[a]
				and hostile(a, c.victim)
				and distToSegment(flat(a.root.Position), flat(c.dashFrom), flat(pos))
					<= (sig.radius or 4) + a.radius
			then
				c.struck[a] = true
				strike(c, a, sig.power, "signature")
				applyStatus(c, a, c.dashFrom)
			end
		end
	end
	if now >= c.phaseEnd then
		if sig.kind ~= "Charge" then
			signatureArea(c, pos, sig.radius or 6)
		end
		recover(c, now, 0.35)
		return
	end
	local flying = sig.kind == "Dive"
	Body.dash(c.body, c.dashDir * c.dashSpeed, dt, not flying)
end

local function stepFlurry(c: Companion, now: number, dt: number)
	local a = c.victim
	if not a or not alive(a) or c.hitsLeft <= 0 then
		recover(c, now, 0.3)
		return
	end
	local gap = flatDist(c.root.Position, a.root.Position) - edgeOf(a)
	if gap > 3 then
		Body.stepTo(c.body, a.root.Position, c.stats.MovementSpeed * 1.6, edgeOf(a) + 2, now, dt)
	else
		Body.hold(c.body, now)
	end
	Body.face(c.body, a.root.Position)
	while now >= c.nextHit and c.hitsLeft > 0 do
		c.nextHit += Config.FlurryGap
		c.hitsLeft -= 1
		if gap <= c.def.signature.range + 4 then
			strike(c, a, c.def.signature.power, "signature")
		end
	end
	if c.hitsLeft <= 0 then
		applyStatus(c, a, c.root.Position)
	end
end

-- Is this signature worth using now? Returns whether to use it, and on whom.
local function signatureChance(c: Companion, team: Team, target: Agent?, hum: Humanoid): (boolean, Agent?)
	local sig = c.def.signature
	local pos = c.root.Position
	local threshold = sig.threshold or 0.5
	if sig.when == "ownerHurt" then
		return hum.Health < hum.MaxHealth * threshold, target
	elseif sig.when == "teamHurt" then
		if hum.Health < hum.MaxHealth * threshold then
			return true, target
		end
		for _, mate in team.list do
			if mate.hp < mate.maxHp * threshold then
				return true, target
			end
		end
		return false, nil
	end
	if not target then
		return false, nil
	end
	if sig.when == "enemyWindup" then
		for _, a in Creatures.query(pos, sig.range) do
			local winding = a.state == "Windup" or a.model:GetAttribute("Telegraph") == true
			if winding and hostile(a, target) then
				return true, a
			end
		end
		return false, nil
	end
	local gap = flatDist(pos, target.root.Position) - target.radius
	if gap > sig.range then
		return false, nil
	end
	local maxHp = target.maxHp
	if sig.when == "manyEnemies" then
		if maxHp >= Config.GiantHp then
			return true, target
		end
		local n = 0
		for _, a in Creatures.query(target.root.Position, sig.radius or 8) do
			if hostile(a, target) then
				n += 1
			end
		end
		return n >= 2, target
	elseif sig.when == "targetFar" then
		return gap >= (sig.minRange or 10), target
	elseif sig.when == "targetLow" then
		return target.hp < maxHp * threshold, target
	elseif sig.when == "targetHealthy" then
		return target.hp > maxHp * threshold, target
	end
	return true, target
end

-- Choosing a target --------------------------------------------------------------------------------------

local function chooseTarget(player: Player, team: Team, root: BasePart, now: number)
	team.marked = false
	if team.inHub then
		team.target, team.threat = nil, nil
		return
	end
	local pos = root.Position
	-- enemies attacking the owner, looked up a few times a second
	if now >= team.nextScan then
		team.nextScan = now + 0.3
		team.threat, team.threatDistance = nil, math.huge
		for _, a in Creatures.query(pos, Config.AssistRange) do
			if a.target == player and a.state ~= "Return" and a.state ~= "Flee" then
				local d = (a.root.Position - pos).Magnitude
				if d < team.threatDistance then
					team.threat, team.threatDistance = a, d
				end
			end
		end
	elseif not alive(team.threat) then
		team.threat = nil
	end
	local current = team.target
	local function fits(a: Agent?): boolean
		if not a or not alive(a) or (a == team.ignoreTarget and now < team.ignoreUntil) then
			return false
		end
		local limit = if a == current then Config.LeashRange else Config.TargetRange
		return (a.root.Position - pos).Magnitude <= limit
	end
	local mark = Combat.getMark(player)
	local chosen: Agent? = nil
	if fits(mark) then
		chosen = mark
		team.marked = true
	else
		local last = Combat.lastTarget(player)
		if fits(last) then
			chosen = last
		elseif fits(team.threat) then
			chosen = team.threat
		end
	end
	-- the owner runs for it (and isn't shooting back): the team comes along
	if chosen then
		local away = flat(pos - chosen.root.Position)
		local far = if team.marked then Config.AssistRange else Config.RetreatRange
		if
			away.Magnitude > far
			and now - team.lastStrike > 2
			and flat(root.AssemblyLinearVelocity):Dot(away.Unit) > Config.RetreatSpeed
		then
			team.ignoreTarget = chosen
			team.ignoreUntil = now + Config.RetreatSeconds
			team.marked = false
			chosen = nil
		end
	end
	team.target = chosen
end

-- Moving -------------------------------------------------------------------------------------------------

local function warpHome(c: Companion, team: Team, index: number, ownerPos: Vector3)
	local at = appearAt(team, index, ownerPos)
	tell(c.root.Position, { t = "companionLeave", pos = c.root.Position, color = c.def.color })
	Body.warp(c.body, at, team.heading)
	c.moving = false
	c.airborne = false
	c.phase = "ready"
	c.highSince = 0
	setState(c, "Idle")
	tell(at, { t = "companionArrive", pos = at, color = c.def.color })
end

local function followOwner(c: Companion, team: Team, index: number, root: BasePart, now: number, dt: number)
	local ownerPos = root.Position
	local still = now - team.stillSince
	local spot = spotBehind(team, index, ownerPos)
	local ownerSpeed = flat(root.AssemblyLinearVelocity).Magnitude
	local speed: number
	if still > Config.IdleRoamAfter then
		-- the owner is resting: stroll around, never up close in front of them
		if now >= c.nextRoam then
			c.nextRoam = now + rng:NextNumber(Config.IdleRoamEvery[1], Config.IdleRoamEvery[2])
			local r = rng:NextNumber(Config.IdleRoamRadius[1], Config.IdleRoamRadius[2])
			c.roam = turn(-team.heading, rng:NextNumber(-2.1, 2.1)) * r
		end
		spot = ownerPos + c.roam
		speed = c.stats.MovementSpeed * 0.32
	else
		c.nextRoam = 0
		local behind = math.max(0, flatDist(c.root.Position, spot) - 2)
		speed = math.clamp(ownerSpeed + behind * Config.CatchUpPerStud, 7, Config.MaxFollowSpeed)
	end
	local flyer = c.body.kind == "Fly"
	local gap = flatDist(c.root.Position, spot)
	if not c.moving and gap > Config.FollowStart then
		c.moving = true
	end
	if c.moving then
		-- a spot over a ledge is no place to stand: come closer instead
		local g = Body.ground(spot, 6)
		if not g or math.abs(g.Y - ownerPos.Y) > 11 then
			spot = ownerPos - team.heading * 3.5
		end
		if flyer then
			c.airborne = true
		end
		local height = if flyer then Config.FlyHeight + math.sin(now * 1.7 + index) * 0.6 else 0
		local goal = Vector3.new(spot.X, ownerPos.Y - 2.5, spot.Z)
		if Body.stepTo(c.body, goal, speed, Config.FollowStop, now, dt, height) then
			c.moving = false
		end
		setState(c, "Wander")
	elseif flyer and c.airborne then
		-- hovers a moment, then comes down to perch
		local down = still > 2.5
		Body.hold(c.body, now, if down then 0 else Config.FlyHeight)
		if down and c.body.lift == 0 then
			c.airborne = false
		end
		setState(c, if c.airborne then "Wander" else "Idle")
	else
		Body.hold(c.body, now)
		setState(c, "Idle")
	end
end

local function approach(
	c: Companion,
	team: Team,
	index: number,
	a: Agent,
	ownerPos: Vector3,
	now: number,
	dt: number
)
	local at = a.root.Position
	local side = flat(ownerPos - at)
	side = if side.Magnitude > 0.5 then side.Unit else -team.heading
	local k = (index - 1) % #FLANKS + 1
	local spot: Vector3
	if c.def.ranged then
		-- shooters stay on the owner's side, fanned out beside them
		spot = at + turn(side, FLANKS[k] * 0.45) * (edgeOf(a) + c.def.attackRange * 0.75)
	else
		spot = at + turn(side, FLANKS[k]) * (edgeOf(a) + c.def.attackRange * 0.55)
	end
	local flyer = c.body.kind == "Fly"
	local height = 0
	if flyer then
		c.airborne = true
		height = math.max(3, at.Y - (ownerPos.Y - 2.5)) -- up to an enemy in the air
	end
	local gap = flatDist(c.root.Position, a.root.Position) - edgeOf(a)
	local speed = c.stats.MovementSpeed * Config.ChaseSpeedMult * (1 + quickness(team, now))
	local goal = Vector3.new(spot.X, if flyer then ownerPos.Y else at.Y - 2, spot.Z)
	-- in reach it only shuffles; far away it runs
	local arrive = if gap <= c.def.attackRange then 3.5 else 1.5
	if Body.stepTo(c.body, goal, speed, arrive, now, dt, height) then
		Body.face(c.body, at)
	end
	setState(c, "Chase")
end

-- Brain --------------------------------------------------------------------------------------------------

local function think(
	c: Companion,
	team: Team,
	index: number,
	root: BasePart,
	hum: Humanoid,
	now: number,
	dt: number
)
	local ownerPos = root.Position
	local pos = c.root.Position
	-- left far behind, fallen out of the world, or stuck for good: back beside the owner
	local lost = math.abs(pos.Y - ownerPos.Y) > Config.TeleportHeight
	c.highSince = if not lost then 0 elseif c.highSince == 0 then now else c.highSince
	if
		(pos - ownerPos).Magnitude > Config.TeleportDistance
		or (c.highSince > 0 and now - c.highSince > Config.TeleportHeightSeconds)
		or c.body.blockedFor > Config.GiveUpSeconds
	then
		warpHome(c, team, index, ownerPos)
		return
	end
	-- finish what it is doing
	if c.phase == "windup" then
		if now < c.phaseEnd then
			standStill(c, now)
			return
		elseif c.signature then
			resolveSignature(c, now)
		else
			resolveBasic(c, now)
		end
		return
	elseif c.phase == "dash" then
		stepDash(c, now, dt)
		return
	elseif c.phase == "flurry" then
		stepFlurry(c, now, dt)
		return
	elseif c.phase == "recover" then
		if now < c.phaseEnd then
			standStill(c, now)
			return
		end
		c.phase = "ready"
	end
	local target = team.target
	-- Tanks turn on whatever is right on top of the owner, unless the Summoner marked something
	local threat = team.threat
	if c.def.role == "Tank" and threat and not team.marked and team.threatDistance < 14 then
		target = threat
	end
	if now >= c.signatureAt and now >= c.nextLook and not team.inHub then
		c.nextLook = now + 0.2
		if target or team.threat or Character.inCombat(c.owner) then
			local go, victim = signatureChance(c, team, target, hum)
			if go then
				beginSignature(c, victim, now)
				return
			end
		end
	end
	if not target then
		followOwner(c, team, index, root, now, dt)
		return
	end
	c.moving = true -- walks back to the group once the fight is over
	if now >= c.nextAttack then
		local gap = flatDist(pos, target.root.Position) - edgeOf(target)
		-- a giant's chest is far overhead, but its feet are right here
		local rise = math.abs(target.root.Position.Y - pos.Y) - (if target.stance then target.radius else 0)
		if gap <= c.def.attackRange + 1 and rise <= (if c.def.ranged then 40 else 10) then
			beginBasic(c, target, now)
			return
		end
	end
	approach(c, team, index, target, ownerPos, now, dt)
end

-- Twice a second: what the skull does for the team, and healing (its own, resting, and at the Home Tree).
local function refreshTeam(player: Player, team: Team, now: number)
	if now < team.nextRegen then
		return
	end
	team.nextRegen = now + 0.5
	team.buff = Combat.companionBuff(player)
	local rate = if team.inHub then Config.HubRegenPerSecond else Config.RegenPerSecond
	for _, c in team.list do
		c.model:SetAttribute("Echo", if team.buff.echo > 0 then team.buff.echo else nil)
		if c.hp < c.maxHp then
			local share = team.buff.heal
			if team.inHub or now - c.lastFight >= Config.RegenDelaySeconds then
				share += rate
			end
			if share > 0 then
				healOne(c, c.maxHp * share * 0.5)
			end
		end
	end
end

local function stepTeam(player: Player, team: Team, data: any, now: number, dt: number)
	local _, hum, root = Character.getAlive(player)
	if not hum or not root then
		-- the owner fell: the team waits where it is and rejoins them after the respawn
		team.target, team.threat, team.ward, team.hasteUntil = nil, nil, 0, 0
		for _, c in team.list do
			c.phase = "ready"
			Body.hold(c.body, now)
			setState(c, "Idle")
		end
		return
	end
	local v = flat(root.AssemblyLinearVelocity)
	if v.Magnitude > 2 then
		team.stillSince = now
		-- follows the way the owner walks, not where they look, so turning the camera doesn't swing the group
		local h = team.heading:Lerp(v.Unit, 0.25)
		team.heading = if h.Magnitude > 0.05 then h.Unit else v.Unit
	end
	if now >= team.nextReconcile then
		team.nextReconcile = now + 1
		team.inHub = Stations.inHub(player)
		reconcile(player, team, data, root.Position, now)
	end
	chooseTarget(player, team, root, now)
	-- backwards: a companion can go down (and leave the list) while the list is walked
	for i = #team.list, 1, -1 do
		local c = team.list[i]
		if c then
			think(c, team, i, root, hum, now, dt)
		end
	end
	refreshTeam(player, team, now)
end

local function snapshot(player: Player): any
	local data = PlayerData.get(player)
	local team = teams[player]
	local list = {}
	if data and team then
		local now = os.clock()
		local slots = CreatureStats.teamSlots(data.player.level or 1)
		for i, id in data.team.activeIds do
			local rec = data.creatures[id]
			if i > slots or not rec then
				continue
			end
			local entry
			for _, c in team.list do
				if c.id == id then
					entry = {
						id = id,
						hp = math.ceil(c.hp),
						maxHp = math.ceil(c.maxHp),
						down = false,
						cd = math.max(0, c.signatureAt - now),
					}
					break
				end
			end
			if not entry then
				local memo = team.memo[id]
				local back = memo and memo.downUntil
				if back and team.inHub then
					back = math.min(back, (memo.downAt or now) + Config.HubDownSeconds)
				end
				entry = {
					id = id,
					hp = 0,
					maxHp = math.ceil(CreatureStats.derive(rec).HP),
					down = math.max(0, (back or now) - now), -- seconds until it returns
					cd = 0,
				}
			end
			table.insert(list, entry)
		end
	end
	return { list = list }
end

function Companions.init()
	Combat = (require :: any)(script.Parent.Combat)
	folder = Instance.new("Folder")
	folder.Name = "Companions"
	folder.Parent = Workspace
	Sync.register("companions", snapshot)
	Character.addDamageHook(onOwnerDamage)
	Creatures.addAttackHook(onEnemyAttack)
	local function soon(player: Player)
		local team = teams[player]
		if team then
			team.nextReconcile = 0
		end
	end
	Bus.on("teamChanged", soon)
	Bus.on("creatureLevel", soon)
	Bus.on("strike", function(player)
		local team = teams[player]
		if team then
			team.lastStrike = os.clock()
		end
	end)
end

function Companions.start()
	Players.PlayerRemoving:Connect(clearTeam)
	PlayerData.Reset:Connect(clearTeam)
	Body.start()
	local last = os.clock()
	local nextIgnore = 0
	while true do
		task.wait(Config.TickSeconds)
		local now = os.clock()
		local dt = math.min(now - last, 0.3)
		last = now
		if now >= nextIgnore then
			nextIgnore = now + 0.5
			Body.refreshIgnore()
		end
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				local team = teams[player]
				if not team then
					team = newTeam()
					teams[player] = team
				end
				local ok, err = pcall(stepTeam, player, team, data, now, dt)
				if not ok then
					warn(`[Companions] {player.UserId}: {err}`)
				end
				-- health and cooldowns travel as model attributes; a snapshot only when the team itself changes
				if team.dirty and now >= team.nextSync then
					team.dirty = false
					team.nextSync = now + 0.5
					Sync.push(player)
				end
			end
		end
	end
end

return Companions
