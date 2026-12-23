--!strict
-- Server-wide events (GDD §18), always optional.
--   x5 Hatchery: every ScheduledIntervalSeconds of the world clock (the same moment on every server, so someone who
--   joins halfway still gets the rest) and now and then at random. Numbers: Config/SoulSeeds.X5Event.
--   Wild surge: rare creatures gather at one spot of the forest for a few minutes (Config/Events.WildSurge).
-- The fairy dance is Systems/FairyRitual. Clients read the running events from the `world` snapshot section
-- (times are server time, workspace:GetServerTimeNow()).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EventsConfig = require(Shared.Config.Events)
local SeedConfig = require(Shared.Config.SoulSeeds)
local SpeciesDefs = require(Shared.Content.Species)
local Net = require(Shared.Net.Net)
local Creatures = require(script.Parent.Creatures) :: any
local Discovery = require(script.Parent.Discovery)
local Progression = require(script.Parent.Progression)
local Seeds = require(script.Parent.Seeds)
local Sync = require(script.Parent.Sync)

local X5 = SeedConfig.X5Event
local SURGE = EventsConfig.WildSurge

local WorldEvents = {}

local rng = Random.new()
local x5Ends = 0 -- server time, 0 = not running
local surgeEnds = 0
local surgeSite = ""
local surgeAt = Vector3.zero

local function pushAll()
	for _, player in Players:GetPlayers() do
		Sync.push(player)
	end
end

local function announce(title: string, text: string)
	Net.fireAll("GameEvent", { t = "announce", title = title, text = text, kind = "event", seconds = 7 })
end

-- x5 Hatchery ------------------------------------------------------------------------------------------------

local function startHatchery(seconds: number)
	local now = Workspace:GetServerTimeNow()
	if x5Ends > now or seconds < 5 then
		return
	end
	x5Ends = now + seconds
	local mine = x5Ends
	Seeds.setEventMultiplier(X5.SpeedMultiplier)
	local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
	announce(
		"The Strands Awaken",
		`Seeds on the Soul Strands grow {X5.SpeedMultiplier} times faster for {minutes} minute{if minutes
				== 1
			then ""
			else "s"}.`
	)
	pushAll()
	task.delay(seconds, function()
		if x5Ends ~= mine then
			return
		end
		x5Ends = 0
		Seeds.setEventMultiplier(1)
		Net.fireAll("GameEvent", { t = "toast", text = "The Soul Strands grow quiet again." })
		pushAll()
	end)
end

local function hatcheryLoop()
	while true do
		local into = os.time() % X5.ScheduledIntervalSeconds
		if into < X5.DurationSeconds then
			startHatchery(X5.DurationSeconds - into)
		elseif rng:NextNumber() < X5.RandomChancePerHour / 60 then
			startHatchery(X5.DurationSeconds)
		end
		-- once a minute, but never later than the next scheduled start
		task.wait(math.clamp(X5.ScheduledIntervalSeconds - into, 1, 60))
	end
end

-- Wild surge -------------------------------------------------------------------------------------------------

local function groundAt(at: Vector3): Vector3
	local params = RaycastParams.new() -- the forest floor, not a crown or a log
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -600, 0), params)
	return if hit then hit.Position else at
end

local function anyoneInForest(): boolean
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if char and char:GetPivot().Position.X > EventsConfig.ForestEntryRadius then
			return true
		end
	end
	return false
end

local function surge()
	if surgeEnds > 0 or type(Creatures.spawnCustom) ~= "function" then
		return
	end
	local flight = SURGE.Flights[rng:NextInteger(1, #SURGE.Flights)]
	local site = SURGE.Sites[rng:NextInteger(1, #SURGE.Sites)]
	local def = SpeciesDefs[flight.speciesId]
	if not def then
		return
	end
	local spawned: { any } = {}
	local turn = rng:NextNumber(0, math.pi * 2)
	for i = 1, flight.count do
		local a = turn + i / flight.count * math.pi * 2
		local at = site.at + Vector3.new(math.cos(a), 0, math.sin(a)) * 16
		local ok, agent = pcall(Creatures.spawnCustom, def, groundAt(at), { respawn = false })
		if ok and agent then
			table.insert(spawned, agent)
		end
	end
	if #spawned == 0 then
		return
	end
	surgeEnds = Workspace:GetServerTimeNow() + SURGE.DurationSeconds
	surgeSite, surgeAt = site.name, site.at
	announce("Wild Surge", `{flight.text} above {site.name}. It won't last long.`)
	pushAll()
	task.wait(SURGE.DurationSeconds)
	surgeEnds = 0
	pushAll()
	-- the calm ones slip away; one in a fight may finish it
	local function leave(force: boolean)
		for i = #spawned, 1, -1 do
			local agent = spawned[i]
			if agent.state == "Dead" then
				table.remove(spawned, i)
			elseif force or agent.state == "Idle" or agent.state == "Wander" then
				pcall(Creatures.despawn, agent)
				table.remove(spawned, i)
			end
		end
	end
	leave(false)
	task.wait(SURGE.LingerSeconds)
	leave(true)
end

local function surgeLoop()
	task.wait(SURGE.FirstAfterSeconds)
	while true do
		while not anyoneInForest() do -- nobody there to see it
			task.wait(10)
		end
		surge()
		task.wait(rng:NextNumber(SURGE.MinGapSeconds, SURGE.MaxGapSeconds))
	end
end

-- Lifecycle --------------------------------------------------------------------------------------------------

function WorldEvents.init()
	Sync.register("world", function(player)
		local discovered, explored = Discovery.view(player)
		return {
			discovered = discovered,
			explored = explored,
			eventMultiplier = if x5Ends > 0 then X5.SpeedMultiplier else 1,
			eventEnds = x5Ends,
			surge = if surgeEnds > 0 then { site = surgeSite, at = surgeAt, ends = surgeEnds } else false,
		}
	end)
	Progression.addDevCommand("x5", function(_player, _data, seconds)
		startHatchery(math.clamp(seconds or 60, 5, 3600))
	end)
	Progression.addDevCommand("surge", function()
		task.spawn(surge)
	end)
end

function WorldEvents.start()
	task.wait(5) -- the world's creatures and stations are in place
	task.spawn(hatcheryLoop)
	surgeLoop()
end

return WorldEvents
