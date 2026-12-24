--!strict
-- Boss encounters (GDD §12, §14). F at the gate takes the player, and party members gathered there, into their own copy of
-- the arena. One attempt per party: the fallen wake at the gate and can't return to it; when everyone has fallen the gate
-- rests a moment. Leaving or disconnecting earns nothing. Rewards are individual and given exactly once per kill.
-- The boss's behaviour is in Bosses/Guardian, the arena in Bosses/Arena.
-- Clients: GameEvent "boss" (BossHud, BossFx), section `boss`, and attributes on the boss model.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local BossDefs = require(Shared.Content.Bosses)
local Config = require(Shared.Config.Boss)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures) :: any
local Mover = require(script.Parent.Creatures.Mover) :: any
local Party = require(script.Parent.Party)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local StatusEffects = require(script.Parent.StatusEffects)
local Sync = require(script.Parent.Sync)
local Arena = require(script.Arena)
local Fight = require(script.Fight)
local Guardian = require(script.Guardian)
local LowPoly = require(script.LowPoly)
local Models = require(script.Models)

type Fight = Fight.Fight

local BOSS_ID = "boss_ancient_guardian"
local GATE_TAG = "BossGate"

local Bosses = {}

local fightOf: { [Player]: Fight } = {} -- the attempt a player belongs to while standing in it
local entering: { [Player]: boolean } = {}
local retryAt: { [Player]: number } = {} -- os.clock()
local siteBusy: { [number]: boolean } = {}
local active: { [Fight]: boolean } = {}
local nextId = 0

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

local function fade(player: Player, out: boolean)
	Net.fireClient("GameEvent", player, { t = "boss", phase = "fade", fade = out })
end

-- Gate -----------------------------------------------------------------------------------------------------

local function groundAt(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -500, 0), params)
	return if hit then hit.Position else at
end

local function gatePos(near: Vector3?): Vector3?
	local best: Vector3? = nil
	local bestD = math.huge
	for _, g in CollectionService:GetTagged(GATE_TAG) do
		if g:IsDescendantOf(Workspace) then
			local pos = if g:IsA("BasePart")
				then g.Position
				elseif g:IsA("Model") then g:GetPivot().Position
				else nil
			local d = if pos and near then Fight.flat(pos - near).Magnitude else 0
			if pos and d < bestD then
				best, bestD = pos, d
			end
		end
	end
	return best
end

local function ensureGate()
	if gatePos(nil) then
		return
	end
	local ground = groundAt(Config.GateAt)
	local m = Instance.new("Model")
	m.Name = "BossGateStandIn"
	m:SetAttribute("PLACEHOLDER", true)
	local face = CFrame.lookAt(ground, Vector3.new(0, ground.Y, 0))
	local stone, rune = Color3.fromRGB(104, 98, 126), Color3.fromRGB(255, 184, 92)
	if not LowPoly.prop("GuardianShrine", face, m, { height = 20 }) then
		LowPoly.runeStone(m, face * CFrame.new(-7, 0, 0), 15, false, stone, rune)
		LowPoly.runeStone(m, face * CFrame.new(7, 0, 0), 13, true, stone, rune)
	end
	local gate = LowPoly.part(m, Vector3.new(8, 10, 2), face * CFrame.new(0, 5, 0), { color = rune })
	gate.Name = "BossGate"
	gate.Transparency = 1
	m.Parent = Workspace:FindFirstChild("World") or Workspace
	CollectionService:AddTag(gate, GATE_TAG)
end

-- A place in front of the gate (towards the Home Tree), facing it.
local function gateSpot(): CFrame
	local gate = gatePos(nil) or Config.GateAt
	local out = Fight.flat(-gate)
	out = if out.Magnitude > 1 then out.Unit else -Vector3.xAxis
	local side = Vector3.new(-out.Z, 0, out.X)
	local at = groundAt(gate + out * 15 + side * math.random(-6, 6)) + Vector3.new(0, 3.6, 0)
	return CFrame.lookAt(at, Vector3.new(gate.X, at.Y, gate.Z))
end

local function nearGate(player: Player, reach: number): boolean
	local _, _, root = Character.getAlive(player)
	if not root then
		return false
	end
	local gate = gatePos(root.Position)
	return gate ~= nil
		and Fight.flat(gate - root.Position).Magnitude <= reach
		and math.abs(gate.Y - root.Position.Y) < 45
end

-- Moves a living player, once the place has streamed in.
local function teleport(player: Player, at: CFrame): boolean
	pcall(function()
		player:RequestStreamAroundAsync(at.Position, Config.StreamTimeout)
	end)
	local char, hum, root = Character.getAlive(player)
	if not char or not hum or not root then
		return false
	end
	hum.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(at)
	return true
end

local function returnToGate(player: Player)
	if player.Parent ~= Players then
		return
	end
	fade(player, true)
	task.wait(Config.FadeSeconds)
	StatusEffects.clear(player)
	teleport(player, gateSpot())
	task.wait(0.15)
	fade(player, false)
	Sync.push(player)
end

-- The next respawn of this player happens at the gate instead of the Home Tree.
local function wakeAtGate(player: Player)
	local setRespawn = (Character :: any).setRespawn :: ((Player, CFrame?) -> ())?
	if setRespawn then
		setRespawn(player, gateSpot())
		return
	end
	player.CharacterAdded:Once(function(char)
		fade(player, true)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum then
			task.wait(0.4) -- the engine puts new characters on the spawn point first
			teleport(player, gateSpot())
		end
		task.wait(0.15)
		fade(player, false)
	end)
end

-- Ending an attempt ------------------------------------------------------------------------------------------

local function countIn(f: Fight): number
	local n = 0
	for _, m in f.fighters do
		if m.state == "in" then
			n += 1
		end
	end
	return n
end

local function clearPods(f: Fight)
	for _, pod in f.pods do
		if not pod.done then
			pod.done = true
			Creatures.despawn(pod.agent)
		end
	end
	table.clear(f.pods)
end

local function closeSite(f: Fight)
	siteBusy[f.arena.site] = nil
	active[f] = nil
end

local function finish(f: Fight, result: "wipe" | "empty" | "error")
	if f.over then
		return
	end
	f.over = true
	clearPods(f)
	Creatures.despawn(f.agent)
	for player, m in f.fighters do
		if m.state ~= "left" and player.Parent == Players then
			if result == "wipe" then
				retryAt[player] = os.clock() + Config.RetrySeconds
				Net.fireClient("GameEvent", player, { t = "boss", phase = "end", won = false, fight = f.id })
			end
			if m.state == "in" then -- only after an error: everyone else already stands at the gate
				task.spawn(returnToGate, player)
			end
			Sync.push(player)
		end
		if fightOf[player] == f then
			fightOf[player] = nil
		end
	end
	closeSite(f)
end

-- Steps out of the attempt: by choice, by falling, or by leaving the world.
local function drop(f: Fight, player: Player, state: "dead" | "left")
	local m = f.fighters[player]
	if not m or m.state ~= "in" then
		return
	end
	m.state = state
	if fightOf[player] == f then
		fightOf[player] = nil
	end
	if player.Parent == Players then
		player:SetAttribute("InBoss", nil)
		Net.fireClient("GameEvent", player, {
			t = "boss",
			phase = "out",
			fallen = state == "dead",
			alone = countIn(f) == 0,
		})
		Sync.push(player)
	end
	if not f.over and countIn(f) == 0 then
		finish(f, if state == "dead" then "wipe" else "empty")
	end
end

-- Victory ----------------------------------------------------------------------------------------------------

-- Who took part: a fair piece of the damage, or enough of the fight on their feet. The fallen count, leavers don't.
local function earned(f: Fight, player: Player, m: Fight.Fighter, seconds: number): boolean
	if m.state == "left" or player.Parent ~= Players then
		return false
	end
	local dealt = f.agent.contributors or f.agent.threat or {}
	local fair = f.maxHp / f.size
	return (dealt[player] or 0) >= fair * Config.MinDamageShare or m.alive >= seconds * Config.MinAliveShare
end

local function reward(f: Fight, player: Player, seconds: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local def = f.def
	local bonus = if f.size > 1 then Party.bonus(player) else 1
	Rewards.give(player, {
		gold = math.floor(def.reward.gold * bonus + 0.5),
		xp = math.floor(def.reward.xp * bonus + 0.5),
		chests = def.reward.chests,
	}, "boss")
	local first = Rewards.give(player, {
		gold = def.firstReward.gold,
		xp = def.firstReward.xp,
		rubies = def.firstReward.rubies,
		chests = def.firstReward.chests,
	}, "bossFirst", def.id .. "_first")
	local stats = data.progress.stats
	stats[def.id] = (stats[def.id] or 0) + 1
	local best = stats[def.id .. "_best"]
	local record = best == nil or seconds < best
	if record then
		stats[def.id .. "_best"] = math.floor(seconds)
	end
	Bus.fire("bossDefeated", player, def.id)
	Net.fireClient("GameEvent", player, {
		t = "boss",
		phase = "end",
		won = true,
		fight = f.id,
		name = def.displayName,
		seconds = math.floor(seconds),
		record = record and best ~= nil,
		first = first,
		inside = f.fighters[player].state == "in",
		stay = Config.VictoryStaySeconds,
		gold = math.floor(def.reward.gold * bonus + 0.5) + (if first then def.firstReward.gold else 0),
		xp = math.floor(def.reward.xp * bonus + 0.5) + (if first then def.firstReward.xp else 0),
	})
	Sync.push(player)
end

local function victory(f: Fight)
	if f.over then
		return -- once per kill
	end
	f.over = true
	clearPods(f)
	local seconds = os.clock() - f.startedAt
	-- The creature system fades and removes a fallen creature within a second. The Guardian gets its moment: a still copy
	-- takes its place, kneels, and the roots let go of it (BossFx "release").
	local model = f.model
	local husk = model:Clone()
	for _, d in husk:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == husk.PrimaryPart
			d.CanCollide = false
		elseif d:IsA("AlignPosition") or d:IsA("AlignOrientation") then
			d:Destroy()
		end
	end
	husk:SetAttribute("AgentId", nil)
	husk:SetAttribute("HP", 0)
	husk:SetAttribute("Heart", nil)
	husk:SetAttribute("Open", false)
	husk:SetAttribute("Attack", nil)
	husk:SetAttribute("Move", nil)
	husk:SetAttribute("State", "Dead")
	husk.Parent = model.Parent
	model.Parent = nil
	Fight.fx(
		f,
		"release",
		{ model = husk, pos = f.arena.floor + Fight.flat(f.root.Position - f.arena.floor) }
	)
	task.delay(8, function()
		husk:Destroy()
	end)
	for player, m in f.fighters do
		if earned(f, player, m, seconds) then
			local ok, err = pcall(reward, f, player, seconds)
			if not ok then
				warn(`[Bosses] reward for {player.UserId}: {err}`)
			end
		end
	end
	task.spawn(function()
		local untilT = os.clock() + Config.VictoryStaySeconds
		while os.clock() < untilT and countIn(f) > 0 do
			task.wait(0.25)
		end
		for player, m in f.fighters do
			if m.state == "in" then
				m.state = "left"
				if fightOf[player] == f then
					fightOf[player] = nil
				end
				player:SetAttribute("InBoss", nil)
				task.spawn(returnToGate, player)
			end
		end
		task.wait(Config.FadeSeconds + 1)
		closeSite(f)
	end)
end

-- Starting an attempt ------------------------------------------------------------------------------------------

local function freeSite(): number?
	for i = 1, Config.Sites do
		if not siteBusy[i] then
			return i
		end
	end
	return nil
end

-- The boss as the creature system sees it: every weapon and companion can hit it, but it has no brain of its own there.
local function speciesOf(def: BossDefs.BossDef, hp: number): any
	return {
		id = def.id,
		displayName = def.displayName,
		biome = "EnchantedForest",
		aggression = "Defensive",
		locomotion = "Fly",
		hp = hp,
		attack = def.attack,
		defense = def.defense,
		walkSpeed = def.walkSpeed[1],
		runSpeed = def.walkSpeed[1],
		detectRadius = 0,
		territoryRadius = 0,
		pursuitSeconds = 1e6,
		leashRadius = 1e6,
		wanderRadius = 0,
		groupAlertRadius = 0,
		maxReinforcements = 0,
		fleeBelowHp = 0,
		fleeSeconds = 0,
		fleeSpeed = 0,
		flushRadius = 0,
		attacks = {},
		respawnSeconds = 0,
		spawnRarity = "Common",
		modelName = def.modelName,
		heightStuds = def.height,
		facingYawDegrees = 0,
		tier = "Boss",
		statusResist = { Slow = 0.6, Poison = 0.4, Stun = 1, Knockback = 1 },
		nativeLevel = def.recommendedLevel,
		motion = "guardian",
	}
end

local STANCE = 8 -- companions fight beside its legs

-- Height of the root above the lowest visible point of the model.
local function rootHeightOf(model: Model, root: BasePart): number
	local given = model:GetAttribute("RootHeight")
	if type(given) == "number" then
		return given
	end
	local low = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local r, s = d.CFrame, d.Size / 2
			local half = math.abs(r.RightVector.Y) * s.X
				+ math.abs(r.UpVector.Y) * s.Y
				+ math.abs(r.LookVector.Y) * s.Z
			low = math.min(low, d.Position.Y - half)
		end
	end
	return if low == math.huge then root.Size.Y / 2 else root.Position.Y - low
end

local function spawnBoss(
	def: BossDefs.BossDef,
	arena: Arena.Arena,
	fighters: { [Player]: Fight.Fighter },
	n: number
): Fight?
	local hp = math.floor(def.hp * Config.HpScale[math.clamp(n, 1, #Config.HpScale)] + 0.5)
	local species = speciesOf(def, hp)
	local at = arena.floor + Vector3.new(14, 0, 0)
	local agent = Creatures.spawnCustom(species, at, {
		respawn = false,
		brain = false,
		level = def.recommendedLevel,
		allowed = function(p: Player)
			local m = fighters[p]
			return m ~= nil and m.state == "in"
		end,
	})
	if not agent then
		return nil
	end
	-- our own body: no Humanoid, no Mover, physics driven by two constraints
	local model: Model, root: BasePart = agent.model, agent.root
	agent.species = species -- ours to change: the guard goes up and down through its defense
	agent.hp, agent.maxHp = hp, hp
	agent.safeUntil = math.huge -- until the intro is over
	agent.state = "Recover" -- "resting" without an end: the creature brain leaves it alone
	agent.phaseEnd = math.huge
	local hum = model:FindFirstChildOfClass("Humanoid")
	agent.body.hum = nil
	if hum then
		hum:Destroy()
	end
	Mover.release(agent.body)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	local height = rootHeightOf(model, root)
	agent.radius = math.max(agent.radius, height * 0.85) -- its feet can be struck, not only its chest
	agent.stance = STANCE
	model:PivotTo(CFrame.lookAt(at + Vector3.new(0, height, 0), at + Vector3.new(-10, height, 0)))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("MaxHP", hp)
	model:SetAttribute("HP", hp)
	model:SetAttribute("Boss", def.id)
	model:SetAttribute("Phase", 1)
	model:SetAttribute("Open", false)
	model:SetAttribute("State", "Idle")
	if not model:GetAttribute("Motion") then
		model:SetAttribute("Motion", "guardian")
	end
	if not model:FindFirstChild("HpBar") then
		-- the boss has its own bar on screen: this keeps the small one over its head away (Controllers/Hud)
		local marker = Instance.new("Configuration")
		marker.Name = "HpBar"
		marker.Parent = model
	end
	local att = Instance.new("Attachment")
	att.Name = "BossAttachment"
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxForce = math.huge
	align.Responsiveness = 30
	align.MaxVelocity = def.walkSpeed[1]
	align.Position = root.Position
	align.Parent = root
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.MaxTorque = math.huge
	orient.Responsiveness = 12
	orient.MaxAngularVelocity = def.turnSpeed
	orient.CFrame = root.CFrame.Rotation
	orient.Parent = root
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	nextId += 1
	model:SetAttribute("FightId", nextId)
	return {
		id = nextId,
		def = def,
		arena = arena,
		fighters = fighters,
		size = n,
		agent = agent,
		model = model,
		root = root,
		align = align,
		orient = orient,
		rootHeight = height,
		maxHp = hp,
		phase = 1,
		over = false,
		startedAt = os.clock(),
		rage = 1 + Config.DamagePerFighter * (n - 1),
		ready = { charge = os.clock() + 9, slam = os.clock() + 6 },
		lastAttack = "",
		target = nil,
		targetUntil = 0,
		openUntil = 0,
		heart = nil,
		pods = {},
	}
end

-- Rules that run beside the brain: who is still here, falling, leaving, the slow enrage.
local function watch(f: Fight)
	local def = f.def
	local base = f.rage
	local last = os.clock()
	local angry = false
	while not f.over do
		task.wait(0.2)
		local now = os.clock()
		local dt = now - last
		last = now
		for player, m in f.fighters do
			if m.state ~= "in" then
				continue
			end
			local _, _, root = Character.getAlive(player)
			if player.Parent ~= Players then
				drop(f, player, "left")
			elseif root then
				m.alive += dt
				local d = root.Position - f.arena.floor
				if Fight.flat(d).Magnitude > Config.LeftDistance then
					drop(f, player, "left") -- went elsewhere (travelled home)
				elseif d.Y < -12 then
					-- fell through the floor: put back, nothing lost
					local char = player.Character
					if char then
						char:PivotTo(Arena.entry(f.arena, 1, 1))
					end
				end
			end
		end
		local over = now - f.startedAt - def.enrageAfter
		if over > 0 then
			local steps = 1 + math.floor(over / def.enrageEvery)
			f.rage = base * (1 + math.min(def.enrageMax, steps * def.enrageDamage))
			if not angry then
				angry = true
				f.model:SetAttribute("Enraged", true)
				Fight.send(f, { phase = "enrage", text = "The Guardian grows restless. End it soon." })
			end
		end
	end
end

local function begin(def: BossDefs.BossDef, group: { Player }, site: number)
	for _, p in group do
		fade(p, true)
	end
	task.wait(Config.FadeSeconds)
	local arena = Arena.get(site)
	-- bring everyone over at the same time
	local fighters: { [Player]: Fight.Fighter } = {}
	local waiting = #group
	for i, p in group do
		task.spawn(function()
			local ok, moved = pcall(teleport, p, Arena.entry(arena, i, #group))
			if ok and moved then
				fighters[p] = { player = p, state = "in", alive = 0 }
			end
			waiting -= 1
		end)
	end
	local deadline = os.clock() + Config.StreamTimeout + 2
	while waiting > 0 and os.clock() < deadline do
		task.wait()
	end
	local here = table.clone(fighters) -- whoever arrives later than this is sent back
	local n = 0
	for _ in here do
		n += 1
	end
	local f = if n > 0 then spawnBoss(def, arena, here, n) else nil
	for _, p in group do
		entering[p] = nil
		if p.Parent == Players and (not f or not here[p]) then
			toast(p, "The way into the grove stayed closed. Try again.")
			task.spawn(returnToGate, p)
		end
	end
	if not f then
		siteBusy[site] = nil
		return
	end
	active[f] = true
	for p in here do
		fightOf[p] = f
		p:SetAttribute("InBoss", true)
		StatusEffects.clear(p)
		local char, hum = Character.getAlive(p)
		if hum then
			hum.Health = hum.MaxHealth
			hum.Died:Once(function()
				if fightOf[p] == f and not f.over then
					wakeAtGate(p)
					drop(f, p, "dead")
				elseif fightOf[p] == f then
					wakeAtGate(p) -- fell in the last moment, after the Guardian
				end
			end)
		end
		if not char then
			drop(f, p, "left")
		end
	end
	task.wait(0.2)
	for p in here do
		fade(p, false)
		Sync.push(p)
	end
	Fight.send(f, {
		phase = "start",
		id = def.id,
		name = def.displayName,
		title = def.title,
		phases = def.phases,
		model = f.model,
		centre = arena.floor,
		seconds = Config.IntroSeconds,
	})
	Fight.pose(f, "Windup", "roar", Config.IntroSeconds)
	if not Fight.hold(f, Config.IntroSeconds) then
		return
	end
	f.agent.safeUntil = 0
	f.startedAt = os.clock()
	Fight.pose(f, "Idle", nil)
	task.spawn(watch, f)
	local ok, err = pcall(function()
		Guardian.run(f)
	end)
	if not ok then
		warn(`[Bosses] {def.id}: {err}`)
		for p, m in f.fighters do
			if m.state == "in" then
				toast(p, "The Guardian sank back into the earth. The gate is open again.")
			end
		end
		finish(f, "error")
	end
end

local function enter(player: Player)
	if entering[player] or fightOf[player] or not nearGate(player, Config.GateReach + 6) then
		return
	end
	local wait = (retryAt[player] or 0) - os.clock()
	if wait > 0 then
		toast(player, `The gate is resting. It opens again in {math.ceil(wait)} seconds.`)
		return
	end
	local group: { Player } = {}
	for _, p in Party.membersOf(player) do
		if fightOf[p] or entering[p] then
			toast(player, "Your party is still fighting. The gate stays closed until it is over.")
			return
		end
		local rested = (retryAt[p] or 0) <= os.clock()
		if p == player or (rested and nearGate(p, Config.GatherRadius)) then
			table.insert(group, p)
		end
	end
	local site = freeSite()
	if not site then
		toast(player, "The grove is full of battle right now. Try again shortly.")
		return
	end
	siteBusy[site] = true
	for _, p in group do
		entering[p] = true
	end
	task.spawn(function()
		local ok, err = pcall(begin, BossDefs[BOSS_ID], group, site)
		if not ok then
			warn(`[Bosses] could not start: {err}`)
			for _, p in group do
				local f = fightOf[p]
				if f then
					finish(f, "error")
				elseif entering[p] then
					entering[p] = nil
					task.spawn(returnToGate, p)
				end
			end
			siteBusy[site] = nil
		end
	end)
end

local function leave(player: Player)
	local f = fightOf[player]
	if not f then
		return
	end
	drop(f, player, "left")
	task.spawn(returnToGate, player)
end

-- Queries for other systems ------------------------------------------------------------------------------------

-- True while the player stands in a boss attempt (no travel, no plot visits, ...).
function Bosses.isFighting(player: Player): boolean
	return fightOf[player] ~= nil or entering[player] == true
end

-- Lifecycle ----------------------------------------------------------------------------------------------------

function Bosses.init()
	Models.ensure()
	Net.on("BossAction", function(action)
		return type(action) == "string" and #action <= 10
	end, function(player, action: string)
		if action == "enter" then
			enter(player)
		elseif action == "leave" then
			leave(player)
		end
	end)
	Sync.register("boss", function(player)
		local data = PlayerData.get(player)
		local stats = data and data.progress.stats or {}
		local gateSealed = false
		for _, p in Party.membersOf(player) do
			gateSealed = gateSealed or (p ~= player and fightOf[p] ~= nil)
		end
		return {
			fighting = fightOf[player] ~= nil,
			retry = math.max(0, (retryAt[player] or 0) - os.clock()),
			partyFighting = gateSealed,
			kills = stats[BOSS_ID] or 0,
			best = stats[BOSS_ID .. "_best"],
		}
	end)
	Bus.on("strike", function(player, pos, radius)
		local f = fightOf[player]
		if f and not f.over and typeof(pos) == "Vector3" then
			Guardian.onStrike(f, pos, tonumber(radius) or 4)
		end
	end)
	Creatures.Defeated:Connect(function(agent: any)
		for f in active do
			if f.agent == agent then
				victory(f)
				return
			end
			for _, pod in f.pods do
				if pod.agent == agent and not f.over then
					Guardian.podDefeated(f, pod)
					return
				end
			end
		end
	end)
	-- "Start over" (PlayerData): out of the fight, and nothing of the old life is remembered
	PlayerData.Reset:Connect(function(player)
		local f = fightOf[player]
		if f then
			drop(f, player, "left")
		end
		retryAt[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		local f = fightOf[player]
		if f then
			drop(f, player, "left")
		end
		fightOf[player] = nil
		entering[player] = nil
		retryAt[player] = nil
	end)
end

function Bosses.start()
	ensureGate()
	-- the first court is ready before anyone knocks; the others are built when a second party needs one
	task.wait(8)
	Arena.get(1)
end

return Bosses
