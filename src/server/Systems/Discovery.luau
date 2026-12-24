--!strict
-- Exploration (GDD §4): walking into a named place (Content/Places, or an invisible part tagged "Discovery" with
-- attribute PlaceId) reveals it, once, with a little XP and gold. Also remembers which squares of the forest a player
-- has seen, so the map stays drawn (progress.discovered, progress.explored), and tells quests about visited spots.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EventsConfig = require(Shared.Config.Events)
local Hub = require(Shared.Config.Hub)
local SeedConfig = require(Shared.Config.SoulSeeds)
local Places = require(Shared.Content.Places)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)
local Quests = require(script.Parent.Quests)
local Rewards = require(script.Parent.Rewards)
local Sync = require(script.Parent.Sync)

local CELL = EventsConfig.MapCell

local Discovery = {}

local inside: { [Player]: { [string]: boolean? } } = {} -- visit spots a player is standing in

-- Reveals a place. Returns false when it was known already.
function Discovery.unlock(player: Player, placeId: string): boolean
	local data = PlayerData.get(player)
	local place = Places.ById[placeId]
	if not data or not place or data.progress.discovered[placeId] then
		return false
	end
	data.progress.discovered[placeId] = os.time()
	Net.fireClient(
		"GameEvent",
		player,
		{ t = "discovered", id = placeId, name = place.name, xp = place.xp, gold = place.gold }
	)
	Rewards.give(player, { xp = place.xp, gold = place.gold }, "discovery", `discover_{placeId}`)
	Bus.fire("discovered", player, placeId)
	Sync.push(player)
	return true
end

function Discovery.has(player: Player, placeId: string): boolean
	local data = PlayerData.get(player)
	return data ~= nil and data.progress.discovered[placeId] ~= nil
end

local function exploredOf(data: any): { [string]: boolean }
	local e = data.progress.explored
	if type(e) ~= "table" then
		e = {}
		data.progress.explored = e
	end
	return e
end

-- For the `world` snapshot section: place ids -> true, and the seen map squares as "x:z x:z ...".
function Discovery.view(player: Player): ({ [string]: boolean }, string)
	local data = PlayerData.get(player)
	if not data then
		return {}, ""
	end
	local found = {}
	for id in data.progress.discovered do
		if Places.ById[id] then
			found[id] = true
		end
	end
	local cells = {}
	for key in exploredOf(data) do
		table.insert(cells, key)
	end
	return found, table.concat(cells, " ")
end

-- Clears the map squares around a position. Returns true when a new one was cleared.
local function reveal(data: any, at: Vector3): boolean
	if at.X < 200 or at.X > Places.Forest.outer + CELL or at.Y < -200 then
		return false
	end
	local seen = exploredOf(data)
	local new = false
	local cx, cz = math.floor(at.X / CELL), math.floor(at.Z / CELL)
	for x = cx - 1, cx + 1 do
		for z = cz - 1, cz + 1 do
			local key = `{x}:{z}`
			if not seen[key] then
				local dx, dz = (x + 0.5) * CELL - at.X, (z + 0.5) * CELL - at.Z
				if dx * dx + dz * dz <= EventsConfig.MapReveal ^ 2 then
					seen[key] = true
					new = true
				end
			end
		end
	end
	return new
end

local function nearRoots(at: Vector3): boolean
	local reach = SeedConfig.StrandReachStuds + 10
	local anchors = CollectionService:GetTagged("StrandAnchor")
	for _, a in anchors do
		if a:IsA("BasePart") then
			local d = a.Position - at
			if Vector3.new(d.X, 0, d.Z).Magnitude <= reach then
				return true
			end
		end
	end
	if #anchors > 0 then
		return false
	end
	-- no anchors placed: the strands' own folder, else the ground in front of the trunk
	local world = Workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("HomeTreeHub")
	local strands = hub and hub:FindFirstChild("SoulStrands")
	local first = strands and strands:FindFirstChildOfClass("Model")
	local spot = if first then first:GetPivot().Position else Hub.polar(Hub.StrandRadius, 0)
	local d = spot - at
	return Vector3.new(d.X, 0, d.Z).Magnitude <= reach + 20
end

-- Tells quests when a player arrives at a spot (once per arrival).
local function visit(player: Player, spot: string, here: boolean)
	local set = inside[player]
	if not set then
		set = {}
		inside[player] = set :: any
	end
	if here and not set[spot] then
		set[spot] = true
		Quests.note(player, "visit", spot)
	elseif not here then
		set[spot] = nil
	end
end

local function check(player: Player, data: any, at: Vector3)
	for _, place in Places.List do
		if not data.progress.discovered[place.id] and Places.contains(place, at) then
			Discovery.unlock(player, place.id)
		end
	end
	for _, part in CollectionService:GetTagged("Discovery") do
		local id = part:GetAttribute("PlaceId")
		if part:IsA("BasePart") and type(id) == "string" and not data.progress.discovered[id] then
			local p = part.CFrame:PointToObjectSpace(at)
			local half = part.Size / 2 + Vector3.one * 2
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				Discovery.unlock(player, id)
			end
		end
	end
	if reveal(data, at) then
		Sync.push(player)
	end
	local flat = Vector3.new(at.X, 0, at.Z).Magnitude
	local inForest = at.X > 0 and flat > EventsConfig.ForestEntryRadius and flat < Places.Forest.outer + CELL
	visit(player, "forest", inForest)
	visit(player, "mother_root", flat < Hub.SafeRadius and nearRoots(at))
end

function Discovery.init()
	Progression.addDevCommand("discoverAll", function(player, data)
		for _, place in Places.List do
			Discovery.unlock(player, place.id)
		end
		local seen = exploredOf(data)
		for x = 2, math.ceil(Places.Forest.outer / CELL) do
			for z = -8, 7 do
				seen[`{x}:{z}`] = true
			end
		end
	end)
	local function forget(player: Player)
		inside[player] = nil
	end
	Players.PlayerRemoving:Connect(forget)
	PlayerData.Reset:Connect(forget)
end

function Discovery.start()
	while true do
		task.wait(EventsConfig.DiscoverySeconds)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			local _, _, root = Character.getAlive(player)
			if data and root then
				check(player, data, root.Position)
			end
		end
	end
end

return Discovery
