--!strict
-- Fills the spawn spots of Content/SpawnPools. A spot rolls a group (weighted, sometimes from its rare pool); while
-- part of the group is still alive the missing members come back, and once all are gone it rolls again. Owls and
-- frogs weigh more at night, and night-only spots empty again at dawn. Nothing appears right in front of a player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DayCycle = require(Shared.Logic.DayCycle)
local RarityConfig = require(Shared.Config.Rarity)
local SpawnPools = require(Shared.Content.SpawnPools)
local SpeciesDefs = require(Shared.Content.Species)
local Ground = require(script.Parent.Ground)
local Types = require(script.Parent.Types)

type Agent = Types.Agent

-- What the spawner needs from the creature system.
export type Host = {
	spawn: (
		def: SpeciesDefs.SpeciesDef,
		at: Vector3,
		level: number,
		group: any,
		onEnd: (died: boolean) -> ()
	) -> Agent?,
	despawn: (Agent) -> (),
	playerWithin: (pos: Vector3, radius: number) -> boolean,
}

type SpotState = {
	spot: SpawnPools.Spot,
	at: Vector3, -- centre, on the ground
	alive: { [Agent]: string },
	missing: { string },
	refillAt: number?, -- os.clock(); nil = nothing to do
	waited: number, -- seconds a refill has been put off because of a player close by
}

local TICK = 1
local CROWD_RADIUS = 45 -- no refill while a player stands this close...
local CROWD_PATIENCE = 40 -- ...but not forever
local DAWN_CLEAR_RADIUS = 130 -- night groups leave when nobody is this close

local Spawner = {}
local rng = Random.new()

local function rarityOf(def: SpeciesDefs.SpeciesDef)
	return RarityConfig.SpawnRarity[def.spawnRarity] or RarityConfig.SpawnRarity.Common
end

function Spawner.delayFor(def: SpeciesDefs.SpeciesDef): number
	return def.respawnSeconds * rarityOf(def).respawnMult * rng:NextNumber(0.7, 1.3)
end

local function isNight(): boolean
	local phase = DayCycle.now()
	return phase == "Night" or phase == "Dusk"
end

local function groupWeight(g: SpawnPools.Group, night: boolean): number
	local lead = g.of[1]
	local def = lead and SpeciesDefs[lead.id]
	if not def then
		return g.weight
	end
	return g.weight * rarityOf(def).chance * (if night then def.nightWeight or 1 else 1)
end

local function roll(spot: SpawnPools.Spot, night: boolean): { string }
	local pool = spot.pool
	local rare = spot.rare
	if rare and rng:NextNumber() < (spot.rareChance or 0) then
		pool = rare
	end
	local total = 0
	for _, g in pool do
		total += groupWeight(g, night)
	end
	local pick = rng:NextNumber() * total
	local chosen = pool[#pool]
	for _, g in pool do
		pick -= groupWeight(g, night)
		if pick <= 0 then
			chosen = g
			break
		end
	end
	local ids: { string } = {}
	for _, m in chosen.of do
		for _ = 1, rng:NextInteger(m.min, m.max) do
			table.insert(ids, m.id)
		end
	end
	return ids
end

local function fill(host: Host, s: SpotState, ids: { string })
	local taken: { Vector3 } = {}
	for a in s.alive do
		table.insert(taken, a.root.Position)
	end
	for _, id in ids do
		local def = SpeciesDefs[id]
		if not def then
			warn(`[Creatures] unknown species {id} in spawn spot {s.spot.id}`)
			continue
		end
		local radius = math.max(2, def.heightStuds * 0.3)
		local at = Ground.freeSpot(s.spot.x, s.spot.z, s.spot.scatter, radius, taken, rng)
		if not at then
			continue -- no room here; the next roll tries again
		end
		table.insert(taken, at)
		local agent: Agent? = nil
		agent = host.spawn(def, at, s.spot.level, s, function(died)
			if agent then
				s.alive[agent] = nil
			end
			if died then
				table.insert(s.missing, id)
				s.refillAt = math.max(s.refillAt or 0, os.clock() + Spawner.delayFor(def))
				s.waited = 0
			end
		end)
		if agent then
			s.alive[agent] = id
		end
	end
	if next(s.alive) == nil then -- rolled "nobody", or no room
		s.refillAt = os.clock() + rng:NextNumber(60, 120)
	end
end

local function busy(s: SpotState): boolean
	for a in s.alive do
		if a.state ~= "Idle" and a.state ~= "Wander" then
			return true
		end
	end
	return false
end

local function update(host: Host, s: SpotState, now: number, night: boolean)
	if s.spot.night and not night then
		for a in table.clone(s.alive) do
			if
				(a.state == "Idle" or a.state == "Wander")
				and not host.playerWithin(a.root.Position, DAWN_CLEAR_RADIUS)
			then
				host.despawn(a)
				s.alive[a] = nil
			end
		end
		if next(s.alive) == nil then
			table.clear(s.missing)
			s.refillAt = 0 -- first thing next night
		end
		return
	end
	local due = s.refillAt
	if not due or now < due then
		return
	end
	if host.playerWithin(s.at, CROWD_RADIUS) and s.waited < CROWD_PATIENCE then
		s.waited += TICK
		return
	end
	if busy(s) then -- a fight is still going on: no fresh help for the losing side
		return
	end
	s.refillAt = nil
	s.waited = 0
	local ids = if next(s.alive) == nil then roll(s.spot, night) else table.clone(s.missing)
	table.clear(s.missing)
	fill(host, s, ids)
end

-- Runs forever in the caller's thread.
function Spawner.run(host: Host)
	local states: { SpotState } = {}
	for _, spot in SpawnPools.Spots do
		local hit = Ground.terrain(spot.x, spot.z)
		table.insert(states, {
			spot = spot,
			at = if hit then hit.Position else Vector3.new(spot.x, 0, spot.z),
			alive = {},
			missing = {},
			refillAt = 0,
			waited = CROWD_PATIENCE, -- the first fill doesn't wait for anyone
		})
	end
	while true do
		local night = isNight()
		for _, s in states do
			local ok, err = pcall(update, host, s, os.clock(), night)
			if not ok then
				warn(`[Creatures] spawn spot {s.spot.id}: {err}`)
				s.refillAt = os.clock() + 30
			end
		end
		task.wait(TICK)
	end
end

return Spawner
