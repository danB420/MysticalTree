--!strict
-- Soul Seeds and the Hatchery (GDD §6/§7, Data_Schema_v1 §3).
--   Defeated --final blow--> Dropped (owner-only, expires) --ClaimSeed--> Carried (max 3) or Reserved (the 4th)
--   Carried --bank at the Seed Vault--> Banked (saved) --attach to a Soul Strand--> HatchSlot (timer by the species' wild rarity)
--   HatchSlot (done) --open (rarity tier rolled now), then N presses by rarity--> CreatureRecord (saved, once)
-- The Hatchery is five Soul Strands dangling from the Home Tree's roots (dan 2026-12-19): from the hub's parts tagged
-- "StrandAnchor", or from a root arch in front of the trunk when the hub has none.
-- Hatchery slots are keyed "1".."5" (string keys: a saved array with holes would be truncated).
-- Death or disconnect destroys every unbanked seed. Every transition is one synchronous step on the profile.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SeedConfig = require(Shared.Config.SoulSeeds)
local RarityConfig = require(Shared.Config.Rarity)
local CreatureConfig = require(Shared.Config.Creature)
local HubConfig = require(Shared.Config.Hub)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureStats = require(Shared.Logic.CreatureStats)
local Odds = require(Shared.Logic.Odds)
local Net = require(Shared.Net.Net)
local Blessings = require(script.Parent.Blessings)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local CreatureCare = require(script.Parent.CreatureCare)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Stations = require(script.Parent.Stations)
local Sync = require(script.Parent.Sync)

local CLAIM_ALLOWANCE = 4
local MUTATIONS = { "Fire", "Ice", "Poison", "Electric" }
local LEDGER_MAX = 200
local FIRST_HATCH = "firstHatch" -- progress.claimedOnce key: the quick first seed was used

type Seed = { id: string, speciesId: string }
type Drop = { id: string, owner: Player, speciesId: string, pos: Vector3, expires: number }

local Seeds = {}

local drops: { [string]: Drop } = {}
local carried: { [Player]: { Seed } } = {}
local reserved: { [Player]: Seed? } = {}
local strandTips: { [number]: BasePart } = {}
type Crack = { slot: number, needed: number, count: number, last: number }
local cracking: { [Player]: Crack } = {}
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
	-- bosses aren't in the species list: they pay out through Rewards, not with a seed
	if killer and killer.Parent == Players and SpeciesDefs[a.species.id] then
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
	Bus.fire("seedClaimed", player, d.speciesId)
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

-- The odds of one biome for this player, a blessing of the Heart included.
local function oddsFor(player: Player, biome: string): Odds.Weights
	local odds = RarityConfig.BiomeHatchOdds[biome] or RarityConfig.BiomeHatchOdds.EnchantedForest
	return Odds.favour(odds, RarityConfig.Tiers[1], Blessings.multiplier(player, "luck"))
end

local function rollRarity(player: Player, speciesId: string): string
	local def = SpeciesDefs[speciesId]
	local odds = oddsFor(player, def and def.biome or "EnchantedForest")
	return Odds.roll(odds, RarityConfig.Tiers :: any, rng)
end

local function bank(player: Player, data: any)
	if not Stations.near(player, "vault") then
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
	local count = #list
	carried[player] = {}
	promoteReserved(player)
	event(player, { t = "banked" })
	Bus.fire("seedBanked", player, count)
end

local function withdraw(player: Player, data: any, seedId: string)
	local rec = data.seeds.banked[seedId]
	local list = carriedOf(player)
	if not rec or not Stations.near(player, "vault") or #list >= SeedConfig.CarryCapacity then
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
	local required = wild.hatchSeconds
	-- the very first seed hatches quickly, so a new player has a companion within minutes
	if not data.progress.claimedOnce[FIRST_HATCH] then
		data.progress.claimedOnce[FIRST_HATCH] = true
		if next(data.creatures) == nil then
			required = math.min(required, SeedConfig.FirstHatchSeconds)
		end
	end
	local now = os.time()
	slots[free] = {
		seedId = seedId,
		speciesId = speciesId,
		startedAt = now,
		updatedAt = now,
		progress = 0,
		required = required,
		done = false,
	}
	event(player, { t = "attached", slot = index })
	Bus.fire("seedAttached", player, speciesId)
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
		slot.r = table.find(RarityConfig.Tiers, rollRarity(player, slot.speciesId)) or 1
	end
	local tierName = RarityConfig.Tiers[slot.r] or "Common"
	local range = CreatureConfig.RarityStatMultiplier[tierName] or { 1, 1.5 }
	local mutation = 0
	if rng:NextNumber() * 100 < RarityConfig.MutationChancePercent then
		mutation = rng:NextInteger(1, #MUTATIONS)
	end
	-- Every stat is rolled on its own inside the rarity's range (dan 2026-12-19); g = their average.
	local st: { [string]: number } = {}
	local sum = 0
	for _, name in CreatureStats.Names do
		local m = math.floor(rng:NextNumber(range[1], range[2]) * 100 + 0.5) / 100
		st[name] = m
		sum += m
	end
	local id = newId()
	data.creatures[id] = {
		s = slot.speciesId,
		r = slot.r,
		m = mutation,
		l = 1,
		x = 0,
		g = math.floor(sum / #CreatureStats.Names * 100 + 0.5) / 100,
		st = st,
		t = os.time(),
		o = "hatch",
	}
	slots[key] = nil
	-- the reveal shows the creature's real stats, the same numbers the inventory and the fights use
	local real: any = CreatureStats.derive(data.creatures[id])
	local shown = {}
	for _, name in CreatureStats.Names do
		local m = st[name]
		table.insert(shown, {
			name = name,
			value = real[name],
			mult = m,
			quality = math.clamp((m - range[1]) / math.max(0.01, range[2] - range[1]), 0, 1),
		})
	end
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
	Bus.fire("hatched", player, slot.speciesId, tierName)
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
		slot.r = table.find(RarityConfig.Tiers, rollRarity(player, slot.speciesId)) or 1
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
	return CreatureStats.teamSlots(data.player.level or 1)
end

local function teamChanged(player: Player, data: any)
	Bus.fire("teamChanged", player, math.min(#data.team.activeIds, teamSlots(data)))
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
		CreatureCare.release(player, arg) -- same checks as CreatureAction "release"; it pushes by itself
		return
	elseif action == "equip" and type(arg) == "string" then
		if not data.creatures[arg] or table.find(data.team.activeIds, arg) then
			return
		end
		if CreatureCare.isStationed(data, arg) then
			event(player, { t = "stationed", id = arg }) -- it can't work and fight at the same time
			Net.fireClient("GameEvent", player, {
				t = "toast",
				text = "That creature is working on your plot. Call it back first.",
			})
			return
		end
		if #data.team.activeIds >= teamSlots(data) then
			event(player, { t = "teamfull" })
			return
		end
		table.insert(data.team.activeIds, arg)
		teamChanged(player, data)
	elseif action == "unequip" and type(arg) == "string" then
		local i = table.find(data.team.activeIds, arg)
		if not i then
			return
		end
		table.remove(data.team.activeIds, i)
		teamChanged(player, data)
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

-- Soul Strands -----------------------------------------------------------------------------------------

-- Shared world geometry; each player's own seeds are drawn on the strands client-side (Controllers/Hatchery),
-- which also sways every "Strand<n>" model around its Anchor and hangs the seed under its Tip.
-- A strand is a living root: bark at the top that thins, curves and turns to soft light where the seed hangs,
-- with a thinner tendril winding around it and a few small leaves.
local GLOW = Color3.fromRGB(176, 150, 255)
local BARK = Color3.fromRGB(74, 56, 58)
local MOSS = Color3.fromRGB(84, 112, 74)
local STRAND_SPAN = 40 -- width of the stand-in arch
local ARCH_HEIGHT = 26

local function groundBelow(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos, Vector3.new(0, -300, 0), params)
	return if hit then hit.Position else Vector3.new(pos.X, 0, pos.Z)
end

local function soft(p: BasePart, parent: Instance, color: Color3)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Parent = parent
end

local function rod(parent: Instance, a: Vector3, b: Vector3, width: number, color: Color3, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	-- a little longer than the gap, so bends don't open up
	p.Size = Vector3.new((b - a).Magnitude + width * 0.35, width, width)
	p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	soft(p, parent, color)
	return p
end

local function buildStrand(folder: Instance, index: number, top: Vector3)
	local ground = groundBelow(top - Vector3.new(0, 3, 0))
	local tipPos = Vector3.new(top.X, math.min(ground.Y + SeedConfig.StrandTipHeight, top.Y - 4), top.Z)
	local length = top.Y - tipPos.Y
	local r = Random.new(index * 97) -- every strand its own shape, the same one on every server
	local m = Instance.new("Model")
	m.Name = `Strand{index}`
	m:SetAttribute("Slot", index)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- clients animate these every frame
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.5
	anchor.CFrame = CFrame.new(top)
	soft(anchor, m, BARK)
	m.PrimaryPart = anchor

	-- the line it hangs along: two slow bends that die out at the tip
	local yaw = r:NextNumber(0, math.pi * 2)
	local side, across =
		Vector3.new(math.cos(yaw), 0, math.sin(yaw)), Vector3.new(-math.sin(yaw), 0, math.cos(yaw))
	local bend, sway = math.min(1.7, length * 0.09), math.min(0.9, length * 0.05)
	local function at(f: number): Vector3
		return top:Lerp(tipPos, f)
			+ side * (math.sin(f * math.pi) * bend)
			+ across * (math.sin(f * math.pi * 2) * sway)
	end
	local thick = math.clamp(length * 0.045, 0.5, 1)
	local function widthAt(f: number): number
		return 0.14 + (thick - 0.14) * (1 - f) ^ 1.4
	end
	local function colorAt(f: number): Color3
		if f < 0.45 then
			return BARK:Lerp(MOSS, f / 0.45 * 0.6)
		end
		return BARK:Lerp(MOSS, 0.6):Lerp(GLOW, ((f - 0.45) / 0.55) ^ 1.5)
	end
	local n = math.clamp(math.ceil(length / 2.2), 6, 14)
	for k = 1, n do
		local a, b = (k - 1) / n, k / n
		rod(m, at(a), at(b), widthAt((a + b) / 2), colorAt((a + b) / 2), "Segment")
	end
	-- the tendril winds down around it and lets go before the tip
	local turns = length / 7
	local function coil(f: number): Vector3
		local w = f * turns * math.pi * 2
		return at(f) + (side * math.cos(w) + across * math.sin(w)) * (widthAt(f) * 0.5 + 0.12)
	end
	local cn = math.clamp(math.ceil(length / 1.8), 6, 14)
	for k = 1, cn do
		local a, b = 0.05 + 0.75 * (k - 1) / cn, 0.05 + 0.75 * k / cn
		rod(m, coil(a), coil(b), 0.22 - 0.1 * b, colorAt(b):Lerp(MOSS, 0.5), "Tendril")
	end
	for k = 1, 4 do
		local f = 0.2 + 0.17 * k + r:NextNumber(-0.04, 0.04)
		local out = r:NextNumber(0, math.pi * 2)
		local leaf = Instance.new("WedgePart")
		leaf.Name = "Leaf"
		leaf.Size = Vector3.new(0.12, 0.42, 0.95)
		leaf.CFrame = CFrame.new(at(f))
			* CFrame.Angles(0, out, 0)
			* CFrame.Angles(-0.7, 0, 0)
			* CFrame.new(0, 0, 0.6)
		soft(leaf, m, MOSS:Lerp(GLOW, f * 0.35))
	end

	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Shape = Enum.PartType.Ball
	tip.Transparency = 0.35
	tip.Size = Vector3.one * 0.7
	tip.CFrame = CFrame.new(tipPos)
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 9
	light.Brightness = 0.35
	light.Shadows = false
	light.Parent = tip
	soft(tip, m, GLOW)
	m.Parent = folder
	strandTips[index] = tip
end

-- Where each strand hangs from, when the hub model says so. All five or none.
local function anchorPoints(): { Vector3 }?
	local points: { [number]: Vector3 } = {}
	for _, inst in CollectionService:GetTagged("StrandAnchor") do
		local slot = tonumber(inst:GetAttribute("Slot"))
		if slot and inst:IsDescendantOf(Workspace) then
			if inst:IsA("BasePart") then
				points[slot] = inst.Position
			elseif inst:IsA("Attachment") then
				points[slot] = inst.WorldPosition
			end
		end
	end
	local list = {}
	for i = 1, SeedConfig.HatcherySlots do
		if not points[i] then
			return nil
		end
		list[i] = points[i]
	end
	return list
end

-- Stand-in for the hub's great root: a bowed root arch in front of the trunk, on the forest side.
local function buildArch(folder: Instance): { Vector3 }
	local middle = HubConfig.polar(HubConfig.StrandRadius, 0)
	local base = groundBelow(middle + Vector3.new(0, 30, 0))
	local function at(t: number): Vector3
		return base
			+ Vector3.new(
				math.sin(t * math.pi * 3) * 1.4,
				ARCH_HEIGHT * math.sin(math.pi * t) - 1,
				-STRAND_SPAN / 2 + STRAND_SPAN * t
			)
	end
	local arch = Instance.new("Model")
	arch.Name = "RootArch"
	local n = 18
	for i = 1, n do
		local mid = (i - 0.5) / n
		local w = 3.4 - 1.5 * math.sin(math.pi * mid)
		rod(arch, at((i - 1) / n), at(i / n), w, BARK:Lerp(MOSS, 0.35 * math.sin(math.pi * mid)), "Root")
	end
	arch.Parent = folder
	local points = {}
	for i = 1, SeedConfig.HatcherySlots do
		points[i] = at(0.18 + 0.64 * (i - 1) / (SeedConfig.HatcherySlots - 1)) - Vector3.new(0, 0.6, 0)
	end
	return points
end

local function buildStrands()
	local world = Workspace:FindFirstChild("World")
	local hub = (world and world:FindFirstChild("HomeTreeHub")) or Workspace
	local old = hub:FindFirstChild("SoulStrands")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SoulStrands"
	for i, top in anchorPoints() or buildArch(folder) do
		buildStrand(folder, i, top)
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

-- Hatching speed for everyone (x5 event). Time up to now is settled at the old speed first.
function Seeds.setEventMultiplier(m: number)
	if m == eventMultiplier or m ~= m or m <= 0 then
		return
	end
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data then
			tickHatchery(player, data)
		end
	end
	eventMultiplier = m
	for _, player in Players:GetPlayers() do
		Sync.push(player) -- timers on the strands jump to the new speed
	end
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
		local slots: { any } = {}
		for i = 1, SeedConfig.HatcherySlots do
			local s = data.hatchery.slots[tostring(i)]
			if s then
				local left = if s.done
					then 0
					else math.max(0, (s.required - s.progress) / eventMultiplier - (now - s.updatedAt))
				local grown = if s.done
					then 1
					else math.clamp(1 - left * eventMultiplier / math.max(1, s.required), 0, 1)
				slots[i] = {
					speciesId = s.speciesId,
					done = s.done,
					left = left,
					required = s.required,
					grown = grown, -- 0..1, for the size of the seed on the strand
				}
			else
				slots[i] = false
			end
		end
		local creatures = {}
		for id, c in data.creatures do
			table.insert(creatures, {
				id = id,
				s = c.s,
				r = c.r,
				m = c.m,
				l = c.l,
				x = c.x or 0,
				g = c.g,
				st = c.st,
				t = c.t,
				n = c.n,
				f = c.f == true,
			})
		end
		return {
			carried = carriedOf(player),
			reserved = reserved[player] or false,
			banked = banked,
			slots = slots,
			creatures = creatures,
			team = { active = table.clone(data.team.activeIds), slots = teamSlots(data) },
			capacity = SeedConfig.CarryCapacity,
			odds = oddsFor(player, "EnchantedForest"),
			tiers = RarityConfig.Tiers,
			eventMultiplier = eventMultiplier,
		}
	end)
end

function Seeds.start()
	local world = Workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("HomeTreeHub")
	local oldStations = hub and hub:FindFirstChild("HomeStations")
	if oldStations then
		oldStations:Destroy() -- stations are tagged parts now (Systems/Stations)
	end
	buildStrands()
	publishDisplays()
	Creatures.Defeated:Connect(onDefeated)
	local function forget(player: Player)
		cracking[player] = nil
		carried[player] = nil
		reserved[player] = nil
		destroyUnbanked(player, "left") -- the drops on the ground; nothing is carried any more, so no loss is told
		carried[player] = nil
	end
	Players.PlayerRemoving:Connect(forget)
	PlayerData.Reset:Connect(forget)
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
		-- offline time counts toward hatching, at normal speed even when a x5 event runs right now
		local now = os.time()
		for _, s in data.hatchery.slots do
			if s and not s.done then
				s.progress += math.max(0, now - (s.updatedAt or now))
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
