--!nolint
-- What tests/server and tests/client specs get as `Harness`: booted servers and shortcuts for the core loop.

local Runtime = require("./runtime/Runtime")
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3

local Kit = { Runtime = Runtime }

local PENDING = "\0pending\0"
Kit.PENDING = PENDING
Kit.current = {} -- runtimes the running spec made; the runner checks their logs afterwards

-- Not testable yet: shown as pending, never as passed.
function Kit.pending(reason)
	error(PENDING .. reason, 0)
end

function Kit.runtime(options)
	local rt = Runtime.new(options)
	rt.allowed = {}
	-- errors matching this pattern are expected in this spec
	function rt:allow(pattern)
		table.insert(self.allowed, pattern)
	end
	table.insert(Kit.current, rt)
	return rt
end

-- A running server. `needs` = systems the spec is about: missing file -> pending, broken file -> failure.
function Kit.server(needs, options)
	local rt = Kit.runtime(options)
	for _, name in needs or {} do
		if not rt:hasSystem(name) then
			Kit.pending(`Systems/{name} doesn't exist yet`)
		end
	end
	rt:bootSystems()
	for _, name in needs or {} do
		if rt.bootErrors[name] then
			error(`Systems/{name} doesn't start: {rt.bootErrors[name]}`, 0)
		end
	end
	return rt
end

-- Pending while no system listens to the remote.
function Kit.needsRemote(rt, name)
	local folder = rt:find("ReplicatedStorage.Remotes")
	local r = folder and folder:FindFirstChild(name)
	if not r then
		error(`no remote named {name}`, 2)
	end
	if rt.sched.count(rt.I.signal(r, "OnServerEvent")) == 0 then
		if next(rt.bootErrors) then
			local k, v = next(rt.bootErrors)
			error(`nothing listens to {name}; a system failed to start: {k}: {v}`, 0)
		end
		Kit.pending(`no system handles {name} yet`)
	end
end

-- Server plus one player with a class.
function Kit.solo(needs, options)
	local rt = Kit.server(needs, options)
	local p = rt:join("dan")
	if not p:data() then
		error("the profile didn't load", 0)
	end
	p:act("ChooseClass", "Warrior")
	if p:data().player.class ~= "Warrior" then
		error("ChooseClass(Warrior) had no effect", 0)
	end
	return rt, p
end

-- Places -----------------------------------------------------------------------------------------------------------

function Kit.station(rt, panel)
	for _, s in rt.service("CollectionService"):GetTagged("Station") do
		if s:GetAttribute("Panel") == panel then
			return s
		end
	end
	error(`no station with Panel = "{panel}"`, 2)
end

function Kit.goStation(p, panel)
	local at = Kit.station(p.rt, panel).Position
	p:moveTo(V3.new(at.X + 5, 3, at.Z))
end

function Kit.away(p)
	p:moveTo(V3.new(500, 3, 0))
end

-- Where the seed of a strand hangs: the StrandAnchor tag, or the placeholder strands.
function Kit.strand(rt, slot)
	for _, a in rt.service("CollectionService"):GetTagged("StrandAnchor") do
		if a:GetAttribute("Slot") == slot then
			return if a:IsA("Attachment") then a.WorldPosition else a:GetPivot().Position
		end
	end
	for _, m in rt.workspace:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("Slot") == slot then
			return (m:FindFirstChild("Tip") or m):GetPivot().Position
		end
	end
	error(`no Soul Strand {slot} in the world`, 2)
end

function Kit.goStrand(p, slot)
	local at = Kit.strand(p.rt, slot)
	p:moveTo(V3.new(at.X, 3, at.Z))
end

-- Core loop -----------------------------------------------------------------------------------------------------------

-- Drops a seed at the player's feet and returns its drop id.
function Kit.dropSeed(p, speciesId)
	local before = #p:events("SeedEvent", "drop")
	p.rt:system("Seeds").gift(p.player, speciesId or "ef_star_deer", p:root().Position)
	p.rt:advance(0.1)
	local drops = p:events("SeedEvent", "drop")
	if #drops ~= before + 1 then
		error("Seeds.gift made no drop", 2)
	end
	return drops[#drops].id
end

-- n seeds picked up; returns how many the server says are carried + reserved.
function Kit.carrySeeds(p, n, speciesId)
	for _ = 1, n do
		p:act("ClaimSeed", Kit.dropSeed(p, speciesId))
	end
	local s = p:snapshot().seeds
	return #s.carried, s.reserved
end

-- A banked seed, put straight into the profile.
function Kit.bankSeed(p, speciesId, id)
	id = id or `seed{p.rt.rng:NextInteger(1, 1e9)}`
	p:data().seeds.banked[id] = { id = id, speciesId = speciesId or "ef_star_deer", source = "test", createdAt = 1 }
	return id
end

-- A creature the player owns, put straight into the profile.
function Kit.addCreature(p, speciesId, fields)
	local id = `pet{p.rt.rng:NextInteger(1, 1e9)}`
	local rec = {
		s = speciesId or "ef_star_deer",
		r = 1,
		m = 0,
		l = 1,
		x = 0,
		g = 1,
		st = { HP = 1, Attack = 1, AttackSpeed = 1, MovementSpeed = 1, Defense = 1, Income = 1 },
		t = 1,
		o = "test",
	}
	for k, v in fields or {} do
		rec[k] = v
	end
	p:data().creatures[id] = rec
	return id
end

-- Opens and cracks a finished strand until something hatches.
function Kit.crack(p, slot)
	p:act("HomeAction", "open", slot)
	for _ = 1, 12 do
		if p:data().hatchery.slots[tostring(slot)] == nil then
			return
		end
		p:act("HomeAction", "crack", slot)
	end
end

function Kit.count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

return Kit
