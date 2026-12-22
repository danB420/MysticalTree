--!strict
-- Soul Seeds and the Hatchery (GDD §6/§7, Data_Schema_v1 §3).
--   Defeated --final blow--> Dropped (owner-only, expires) --ClaimSeed--> Carried (max 3) or Reserved (the 4th)
--   Carried --bank at the Seed Vault--> Banked (saved) --attach to a Soul Strand--> HatchSlot (timer by the species' wild rarity)
--   HatchSlot (done) --open (rarity tier rolled now), then N presses by rarity--> CreatureRecord (saved, once)
-- The Hatchery is five Soul Strands dangling in the hub (placeholder until the Mother Tree model; dan 2026-12-19).
-- Hatchery slots are keyed "1".."5" (string keys: a saved array with holes would be truncated).
-- Death or disconnect destroys every unbanked seed. Every transition is one synchronous step on the profile.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SeedConfig = require(Shared.Config.SoulSeeds)
local RarityConfig = require(Shared.Config.Rarity)
local CreatureConfig = require(Shared.Config.Creature)
local PlayerConfig = require(Shared.Config.Player)
local SpeciesDefs = require(Shared.Content.Species)
local Odds = require(Shared.Logic.Odds)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

local STATION_REACH = 22 -- studs from a Home Tree station to use it
local CLAIM_ALLOWANCE = 4
local MUTATIONS = { "Fire", "Ice", "Poison", "Electric" }
local LEDGER_MAX = 200

type Seed = { id: string, speciesId: string }
type Drop = { id: string, owner: Player, speciesId: string, pos: Vector3, expires: number }

local Seeds = {}

local drops: { [string]: Drop } = {}
local carried: { [Player]: { Seed } } = {}
local reserved: { [Player]: Seed? } = {}
local stations: { vault: BasePart? } = { vault = nil }
local strandTips: { [number]: BasePart } = {}
type Crack = { slot: number, needed: number, count: number, last: number }
local cracking: { [Player]: Crack } = {}
local STAT_ORDER = { "HP", "Attack", "AttackSpeed", "MovementSpeed", "Defense", "Income" }
local rng = Random.new()
local eventMultiplier = 1

local function newId(): string
	return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 16)
end

local function event(player: Player, ev: { [string]: any })
	Net.fireClient("SeedEvent", player, ev)
end

local function carriedOf(player: Player): { Seed }
	local list = carried[player]
	if not list then
		list = {}
		carried[player] = list
	end
	return list
end

local function near(player: Player, station: BasePart?): boolean
	local _, _, root = Character.getAlive(player)
	return station ~= nil and root ~= nil and (root.Position - station.Position).Magnitude <= STATION_REACH
end

local function ledger(data: any, entry: string): boolean
	local recent = data.ledger.recent
	if table.find(recent, entry) then
		return false
	end
	table.insert(recent, entry)
	while #recent > LEDGER_MAX do
		table.remove(recent, 1)
	end
	return true
end

local function promoteReserved(player: Player)
	local r = reserved[player]
	local list = carriedOf(player)
	if r and #list < SeedConfig.CarryCapacity then
		table.insert(list, r)
		reserved[player] = nil
	end
end

-- Drops ------------------------------------------------------------------------------------------------

local function drop(owner: Player, speciesId: string, at: Vector3)
	local def = SpeciesDefs[speciesId]
	-- seeds lie on the ground, also when the creature died in the air
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local world = Workspace:FindFirstChild("World")
	local beasts = world and world:FindFirstChild("Creatures")
	if beasts then
		table.insert(skip, beasts)
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -300, 0), params)
	local pos = if hit then hit.Position + Vector3.new(0, 1.6, 0) else at
	local id = newId()
	drops[id] = {
		id = id,
		owner = owner,
		speciesId = speciesId,
		pos = pos,
		expires = os.clock() + SeedConfig.DropLifetimeSeconds,
	}
	event(owner, {
		t = "drop",
		id = id,
		pos = pos,
		speciesId = speciesId,
		name = def and def.displayName or "Soul",
		lifetime = SeedConfig.DropLifetimeSeconds,
	})
end

local function onDefeated(a: Creatures.Agent, killer: Player?)
	if killer and killer.Parent == Players then
		drop(killer, a.species.id, a.root.Position)
	end
end

-- A Soul Seed that was earned without a fight (the fairy dance).
function Seeds.gift(player: Player, speciesId: string, at: Vector3)
	if player.Parent == Players and SpeciesDefs[speciesId] then
		drop(player, speciesId, at)
	end
end

local function claim(player: Player, dropId: string)
	local d = drops[dropId]
	if not d or d.owner ~= player or os.clock() > d.expires then
		return
	end
	local _, _, root = Character.getAlive(player)
	if not root or (root.Position - d.pos).Magnitude > SeedConfig.ClaimDistanceStuds + CLAIM_ALLOWANCE then
		return
	end
	local list = carriedOf(player)
	local seed = { id = d.id, speciesId = d.speciesId }
	if #list < SeedConfig.CarryCapacity then
		table.insert(list, seed)
	elseif reserved[player] == nil then
		reserved[player] = seed -- the reserved 4th seed: becomes carried once a slot frees (D027)
	else
		event(player, { t = "full" })
		return
	end
	drops[dropId] = nil
	event(player, { t = "claimed", id = dropId })
	Sync.push(player)
end

local function destroyUnbanked(player: Player, why: string)
	local lost = #carriedOf(player) + (if reserved[player] then 1 else 0)
	carried[player] = {}
	reserved[player] = nil
	for id, d in drops do
		if d.owner == player then
			drops[id] = nil
		end
	end
	if player.Parent == Players then
		event(player, { t = "lost", count = lost, why = why })
		Sync.push(player)
	end
end

-- Home Tree actions -------------------------------------------------------------------------------------

local function rollRarity(speciesId: string): string
	local def = SpeciesDefs[speciesId]
	local odds = RarityConfig.BiomeHatchOdds[def and def.biome or "EnchantedForest"]
		or RarityConfig.BiomeHatchOdds.EnchantedForest
	return Odds.roll(odds, RarityConfig.Tiers :: any, rng)
end

local function bank(player: Player, data: any)
	if not near(player, stations.vault) then
		return
	end
	local list = carriedOf(player)
	if #list == 0 then
		return
	end
	for _, s in list do
		data.seeds.banked[s.id] =
			{ id = s.id, speciesId = s.speciesId, source = "drop", createdAt = os.time() }
	end
	carried[player] = {}
	promoteReserved(player)
	event(player, { t = "banked" })
end

local function withdraw(player: Player, data: any, seedId: string)
	local rec = data.seeds.banked[seedId]
	local list = carriedOf(player)
	if not rec or not near(player, stations.vault) or #list >= SeedConfig.CarryCapacity then
		return
	end
	data.seeds.banked[seedId] = nil
	table.insert(list, { id = rec.id, speciesId = rec.speciesId })
end

local function nearStrand(player: Player, index: number): boolean
	local tip = strandTips[index]
	local _, _, root = Character.getAlive(player)
	if not tip or not root then
		return false
	end
	local d = Vector3.new(root.Position.X - tip.Position.X, 0, root.Position.Z - tip.Position.Z)
	return d.Magnitude <= SeedConfig.StrandReachStuds + 4
end

-- arg = "<seedId>|<slot>"
local function attach(player: Player, data: any, arg: string)
	local seedId, slotText = arg:match("^(%w+)|(%d)$")
	local index = tonumber(slotText)
	if not seedId or not index or index < 1 or index > SeedConfig.HatcherySlots then
		return
	end
	if not nearStrand(player, index) then
		return
	end
	local slots = data.hatchery.slots
	local free = tostring(index)
	if slots[free] ~= nil then
		return
	end
	local speciesId
	local rec = data.seeds.banked[seedId]
	if rec then
		data.seeds.banked[seedId] = nil
		speciesId = rec.speciesId
	else
		local list = carriedOf(player)
		for i, sd in list do
			if sd.id == seedId then
				table.remove(list, i)
				speciesId = sd.speciesId
				break
			end
		end
		promoteReserved(player)
	end
	if not speciesId then
		return
	end
	-- The hatch timer comes from how rare the species is in the wild; the rarity tier is rolled at hatch
	-- (when the player opens the seed), so the timer can't give the tier away (dan 2026-12-20).
	local def = SpeciesDefs[speciesId]
	local wild = RarityConfig.SpawnRarity[def and def.spawnRarity or "Common"]
		or RarityConfig.SpawnRarity.Common
	local now = os.time()
	slots[free] = {
		seedId = seedId,
		speciesId = speciesId,
		startedAt = now,
		updatedAt = now,
		progress = 0,
		required = wild.hatchSeconds,
		done = false,
	}
	event(player, { t = "attached", slot = index })
end

local function finish(player: Player, data: any, index: number)
	local slots = data.hatchery.slots
	local key = tostring(index)
	local slot = slots[key]
	if not slot or not slot.done then
		return
	end
	if not ledger(data, `hatch:{slot.seedId}`) then
		slots[key] = nil -- already collected once: never twice
		return
	end
	if not slot.r then
		slot.r = table.find(RarityConfig.Tiers, rollRarity(slot.speciesId)) or 1
	end
	local tierName = RarityConfig.Tiers[slot.r] or "Common"
	local range = CreatureConfig.RarityStatMultiplier[tierName] or { 1, 1.5 }
	local mutation = 0
	if rng:NextNumber() * 100 < RarityConfig.MutationChancePercent then
		mutation = rng:NextInteger(1, #MUTATIONS)
	end
	-- Every stat is rolled on its own inside the rarity's range (dan 2026-12-19); g = their average.
	local st: { [string]: number } = {}
	local shown = {}
	local sum = 0
	for _, name in STAT_ORDER do
		local m = math.floor(rng:NextNumber(range[1], range[2]) * 100 + 0.5) / 100
		st[name] = m
		sum += m
		local base = CreatureConfig.BaselineStats[name] or 1
		table.insert(shown, {
			name = name,
			value = base * m,
			mult = m,
			quality = math.clamp((m - range[1]) / math.max(0.01, range[2] - range[1]), 0, 1),
		})
	end
	local id = newId()
	data.creatures[id] = {
		s = slot.speciesId,
		r = slot.r,
		m = mutation,
		l = 1,
		x = 0,
		g = math.floor(sum / #STAT_ORDER * 100 + 0.5) / 100,
		st = st,
		t = os.time(),
		o = "hatch",
	}
	slots[key] = nil
	local def = SpeciesDefs[slot.speciesId]
	event(player, {
		t = "hatched",
		id = id,
		speciesId = slot.speciesId,
		name = def and def.displayName or slot.speciesId,
		rarity = tierName,
		mutation = MUTATIONS[mutation],
		mult = data.creatures[id].g,
		modelName = def and def.modelName,
		stats = shown,
		range = range,
		slot = index,
	})
	local announceFrom = table.find(RarityConfig.Tiers, RarityConfig.ServerAnnounceFrom) or 99
	if slot.r >= announceFrom then
		for _, p in Players:GetPlayers() do
			event(p, {
				t = "announce",
				player = player.DisplayName,
				rarity = tierName,
				name = def and def.displayName,
			})
		end
	end
end

local function openSeed(player: Player, data: any, index: number)
	local slot = data.hatchery.slots[tostring(index)]
	if not slot or not slot.done or not nearStrand(player, index) then
		return
	end
	if not slot.r then
		-- rolled once at hatch and saved, so reopening can't reroll it
		slot.r = table.find(RarityConfig.Tiers, rollRarity(slot.speciesId)) or 1
	end
	local tier = RarityConfig.Tiers[slot.r] or "Common"
	local needed = SeedConfig.CrackPresses[tier] or 2
	cracking[player] = { slot = index, needed = needed, count = 0, last = 0 }
	event(player, { t = "crackstart", slot = index }) -- press count stays server-side: it would reveal the rarity
end

local function crack(player: Player, data: any, index: number): boolean
	local c = cracking[player]
	local now = os.clock()
	if not c or c.slot ~= index or now - c.last < SeedConfig.CrackMinIntervalSeconds then
		return false
	end
	c.last = now
	c.count += 1
	event(player, { t = "crack", slot = index, count = c.count })
	if c.count >= c.needed then
		cracking[player] = nil
		finish(player, data, index)
		return true
	end
	return false
end

-- Active team (creature backpack "Equip"): slots unlock with player level (Config.Player).
local function teamSlots(data: any): number
	local n = 0
	for _, lvl in PlayerConfig.ActiveSlotUnlockLevels do
		if (data.player.level or 1) >= lvl then
			n += 1
		end
	end
	return math.max(1, n)
end

local function removeFromTeam(data: any, id: string)
	local i = table.find(data.team.activeIds, id)
	if i then
		table.remove(data.team.activeIds, i)
	end
end

local function onHomeAction(player: Player, action: string, arg: any)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if action == "bank" then
		bank(player, data)
	elseif action == "withdraw" and type(arg) == "string" then
		withdraw(player, data, arg)
	elseif action == "attach" and type(arg) == "string" then
		attach(player, data, arg)
	elseif action == "open" and type(arg) == "number" then
		openSeed(player, data, math.floor(arg))
	elseif action == "crack" and type(arg) == "number" then
		if not crack(player, data, math.floor(arg)) then
			return -- no snapshot per press, only when the creature hatches
		end
	elseif action == "release" and type(arg) == "string" then
		data.creatures[arg] = nil -- deliberate release is the only way to lose a creature (GDD §7)
		removeFromTeam(data, arg)
	elseif action == "equip" and type(arg) == "string" then
		if not data.creatures[arg] or table.find(data.team.activeIds, arg) then
			return
		end
		if #data.team.activeIds >= teamSlots(data) then
			event(player, { t = "teamfull" })
			return
		end
		table.insert(data.team.activeIds, arg)
	elseif action == "unequip" and type(arg) == "string" then
		removeFromTeam(data, arg)
	end
	Sync.push(player)
end

-- Hatch progress: wall-clock seconds (keeps running while offline) times the x5 event multiplier.
local function tickHatchery(player: Player, data: any)
	local now = os.time()
	local changed = false
	for i = 1, SeedConfig.HatcherySlots do
		local slot = data.hatchery.slots[tostring(i)]
		if slot and not slot.done then
			local dt = math.max(0, now - (slot.updatedAt or now))
			slot.updatedAt = now
			slot.progress += dt * eventMultiplier
			if slot.progress >= slot.required then
				slot.done = true
				changed = true
				event(player, { t = "ready", slot = i })
			end
		end
	end
	if changed then
		Sync.push(player)
	end
end

-- Stations ---------------------------------------------------------------------------------------------

local function station(name: string, pos: Vector3, color: Color3, prompt: string, panel: string): BasePart
	local world = Workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("HomeTreeHub")
	local folder = (hub or Workspace):FindFirstChild("HomeStations")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "HomeStations"
		folder.Parent = hub or Workspace
	end
	local existing = folder:FindFirstChild(name)
	if existing then
		existing:Destroy() -- rebuilt each server start so prompts are always connected
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	local ground = if hit then hit.Position else pos
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(5, 7, 7) -- cylinder: X is the height
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(ground + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = color
	p.Material = Enum.Material.Rock
	p:SetAttribute("PLACEHOLDER", true)
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 14
	glow.Brightness = 0.4 -- subtle: Rock under a close light washes out
	glow.Parent = p
	-- Opened by the client's interact hint (Menus.luau); every action is reach-checked here.
	p:SetAttribute("Panel", panel)
	p:SetAttribute("Prompt", prompt)
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(160, 30)
	label.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	label.MaxDistance = 80
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.4
	text.Text = name
	text.Parent = label
	label.Parent = p
	p.Parent = folder
	return p
end

-- Five Soul Strands hanging from an overhead root arch. Shared world geometry; each player's own
-- seeds are drawn on them client-side (Controllers/Hatchery.luau). PLACEHOLDER until the Mother Tree.
local STRAND_COLOR = Color3.fromRGB(150, 110, 255)

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	return if hit then hit.Position else pos
end

local function rod(parent: Instance, a: Vector3, b: Vector3, width: number, color: Color3, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new((b - a).Magnitude, width, width)
	p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	p.Parent = parent
	return p
end

local function buildStrands(center: Vector3)
	local world = Workspace:FindFirstChild("World")
	local hub = (world and world:FindFirstChild("HomeTreeHub")) or Workspace
	local old = hub:FindFirstChild("SoulStrands")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SoulStrands"
	local ground = groundAt(center)
	local base = Vector3.new(center.X, ground.Y, center.Z)
	-- the arch: a bowed root from one foot to the other along Z
	local span, height = 40, 26
	local archPoints = {}
	for i = 0, 16 do
		local t = i / 16
		local z = -span / 2 + span * t
		local y = 2 + height * math.sin(math.pi * t)
		table.insert(archPoints, base + Vector3.new(math.sin(t * math.pi * 3) * 1.2, y, z))
	end
	local arch = Instance.new("Model")
	arch.Name = "RootArch"
	for i = 1, #archPoints - 1 do
		local w = 2.6 - 1.2 * math.sin(math.pi * (i / #archPoints))
		rod(arch, archPoints[i], archPoints[i + 1], w, Color3.fromRGB(60, 44, 70), "Root")
	end
	arch.Parent = folder
	for i = 1, SeedConfig.HatcherySlots do
		local t = 0.18 + 0.64 * (i - 1) / (SeedConfig.HatcherySlots - 1)
		local z = -span / 2 + span * t
		local top = base + Vector3.new(0, 2 + height * math.sin(math.pi * t) - 0.6, z)
		local tipPos = base + Vector3.new(0, 5.5, z)
		local m = Instance.new("Model")
		m.Name = `Strand{i}`
		m:SetAttribute("Slot", i)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- clients animate these every frame
		local anchor = Instance.new("Part")
		anchor.Name = "Anchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Size = Vector3.one * 0.5
		anchor.CFrame = CFrame.new(top)
		anchor.Parent = m
		m.PrimaryPart = anchor
		local prev = top
		local n = 5
		for k = 1, n do
			local f = k / n
			local pt = top:Lerp(tipPos, f) + Vector3.new(math.sin(f * math.pi) * 0.8, 0, 0)
			local seg = rod(m, prev, pt, 0.28 - 0.12 * f, STRAND_COLOR, "Segment")
			seg.Transparency = 0.25
			prev = pt
		end
		local tip = Instance.new("Part")
		tip.Name = "Tip"
		tip.Shape = Enum.PartType.Ball
		tip.Anchored = true
		tip.CanCollide = false
		tip.CanQuery = false
		tip.CanTouch = false
		tip.CastShadow = false
		tip.Material = Enum.Material.SmoothPlastic
		tip.Color = STRAND_COLOR
		tip.Transparency = 0.55
		tip.Size = Vector3.one * 1.1
		tip.CFrame = CFrame.new(prev)
		local light = Instance.new("PointLight")
		light.Color = STRAND_COLOR
		light.Range = 9
		light.Brightness = 0.35
		light.Parent = tip
		tip.Parent = m
		m:SetAttribute("PLACEHOLDER", true)
		m.Parent = folder
		strandTips[i] = tip
	end
	folder.Parent = hub
end

-- Creature models the client can show (reveal screen, inventory). Visual copies only.
local function publishDisplays()
	local source = ServerStorage:FindFirstChild("Creatures")
	if not source then
		return
	end
	local old = ReplicatedStorage:FindFirstChild("CreatureDisplays")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "CreatureDisplays"
	for _, model in source:GetChildren() do
		if model:IsA("Model") then
			local copy = model:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
			copy.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

function Seeds.setEventMultiplier(m: number)
	eventMultiplier = m
end

function Seeds.init()
	Net.on("ClaimSeed", function(id)
		return type(id) == "string" and #id <= 32
	end, claim)
	Net.on("HomeAction", function(action, arg)
		return type(action) == "string"
			and #action <= 16
			and (
				arg == nil
				or (type(arg) == "string" and #arg <= 32)
				or (type(arg) == "number" and arg == arg)
			)
	end, onHomeAction)
	Sync.register("seeds", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local now = os.time()
		local banked = {}
		for _, rec in data.seeds.banked do
			table.insert(banked, { id = rec.id, speciesId = rec.speciesId })
		end
		local slots = {}
		for i = 1, SeedConfig.HatcherySlots do
			local s = data.hatchery.slots[tostring(i)]
			if s then
				local left = if s.done
					then 0
					else math.max(0, (s.required - s.progress) / eventMultiplier - (now - s.updatedAt))
				slots[i] = { speciesId = s.speciesId, done = s.done, left = left, required = s.required }
			else
				slots[i] = false
			end
		end
		local creatures = {}
		for id, c in data.creatures do
			table.insert(
				creatures,
				{ id = id, s = c.s, r = c.r, m = c.m, l = c.l, g = c.g, st = c.st, t = c.t }
			)
		end
		return {
			carried = carriedOf(player),
			reserved = reserved[player] or false,
			banked = banked,
			slots = slots,
			creatures = creatures,
			team = { active = table.clone(data.team.activeIds), slots = teamSlots(data) },
			capacity = SeedConfig.CarryCapacity,
			odds = RarityConfig.BiomeHatchOdds.EnchantedForest,
			tiers = RarityConfig.Tiers,
			eventMultiplier = eventMultiplier,
		}
	end)
end

function Seeds.start()
	stations.vault =
		station("Seed Vault", Vector3.new(160, 0, -24), Color3.fromRGB(120, 200, 255), "Open", "vault")
	local world = Workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("HomeTreeHub")
	local oldStations = hub and hub:FindFirstChild("HomeStations")
	local oldHatchery = oldStations and oldStations:FindFirstChild("Hatchery")
	if oldHatchery then
		oldHatchery:Destroy() -- replaced by the Soul Strands
	end
	buildStrands(Vector3.new(172, 0, 34))
	publishDisplays()
	Creatures.Defeated:Connect(onDefeated)
	Players.PlayerRemoving:Connect(function(player)
		destroyUnbanked(player, "left")
		cracking[player] = nil
		carried[player] = nil
		reserved[player] = nil
	end)
	local function hookDeath(player: Player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.Died:Once(function()
				destroyUnbanked(player, "died")
			end)
		end)
	end
	Players.PlayerAdded:Connect(hookDeath)
	for _, p in Players:GetPlayers() do
		hookDeath(p)
	end
	PlayerData.Loaded:Connect(function(_player, data)
		-- offline time counts toward hatching
		local now = os.time()
		for _, s in data.hatchery.slots do
			if s and not s.updatedAt then
				s.updatedAt = now
			end
		end
	end)
	while true do
		task.wait(1)
		local nowClock = os.clock()
		for id, d in drops do
			if nowClock > d.expires then
				drops[id] = nil
				if d.owner.Parent == Players then
					event(d.owner, { t = "expired", id = id })
				end
			end
		end
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				tickHatchery(player, data)
			end
		end
	end
end

return Seeds
