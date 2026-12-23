--!strict
-- The hidden cave under Lotus Lake (GDD §13): in through the hollow on the lake bed (tag "CaveEntrance"), one chest that
-- opens once per player ever (tag "WorldChest", attribute ChestId), out through the pool at the back ("CaveExit").
-- Uses ServerStorage.HubKit.HiddenCave and its markers (Arrival, ChestSpot, CaveExit; tools/worldgen/CaveKit); without it
-- a plain cavern is made here, so the way in always leads somewhere.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Cave)
local Net = require(Shared.Net.Net)
local LowPoly = require(script.Parent.Bosses.LowPoly)
local Character = require(script.Parent.Character)
local Economy = require(script.Parent.Economy)
local Gathering = require(script.Parent.Gathering)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local Sync = require(script.Parent.Sync)
local Travel = require(script.Parent.Travel)

local TAU = math.pi * 2
local ROCK = Color3.fromRGB(84, 80, 108)
local ROCK_DARK = Color3.fromRGB(58, 54, 80)
local MOSS = Color3.fromRGB(66, 104, 92)
local BARK = Color3.fromRGB(82, 62, 62)
local VIOLET = Color3.fromRGB(172, 120, 246)
local AQUA = Color3.fromRGB(110, 226, 214)

local Cave = {}

local arrival = CFrame.new(Config.At + Vector3.new(0, 3, 40))
local busy: { [Player]: boolean } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

local function positionOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

-- The nearest thing with this tag within reach of a living player.
local function nearest(player: Player, tag: string, reach: number, height: number): Instance?
	local _, _, root = Character.getAlive(player)
	if not root then
		return nil
	end
	local best: Instance? = nil
	local bestD = reach + Config.ReachSlack
	for _, inst in CollectionService:GetTagged(tag) do
		local at = positionOf(inst)
		if at and inst:IsDescendantOf(Workspace) then
			local d = root.Position - at
			if flat(d).Magnitude <= bestD and math.abs(d.Y) <= height then
				best, bestD = inst, flat(d).Magnitude
			end
		end
	end
	return best
end

-- The way in and out ------------------------------------------------------------------------------------------

-- Ground under a marker (cave floors are parts, shores are terrain).
local function under(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(at, Vector3.new(0, -20, 0), params)
	return if hit then hit.Position else at - Vector3.new(0, 3, 0)
end

local function pass(player: Player, ground: Vector3, face: Vector3, inside: boolean)
	if busy[player] then
		return
	end
	busy[player] = true
	Net.fireClient("GameEvent", player, { t = "cave", fade = true })
	task.wait(Config.FadeSeconds)
	local moved = Travel.teleport(player, ground, face)
	busy[player] = nil
	if player.Parent == Players then
		task.wait(0.15)
		Net.fireClient("GameEvent", player, { t = "cave", fade = false, inside = moved and inside or nil })
		Sync.push(player)
	end
end

local function enter(player: Player)
	if busy[player] or not nearest(player, "CaveEntrance", Config.EntranceReach, Config.EntranceHeight) then
		return
	end
	if Character.inCombat(player) then
		toast(player, "Not while something hunts you.")
		return
	end
	local at = arrival.Position
	task.spawn(pass, player, under(at), at + arrival.LookVector * 10, true)
end

local function leave(player: Player)
	if busy[player] or not nearest(player, "CaveExit", Config.ExitReach, 20) then
		return
	end
	local shore = Travel.findGround(Config.ShoreAt, { clear = 2.5, search = 40, terrainOnly = true })
		or Config.ShoreAt
	task.spawn(pass, player, shore, Vector3.new(0, shore.Y, 0), false)
end

local function openChest(player: Player, chestId: any)
	local data = PlayerData.get(player)
	local chest = nearest(player, "WorldChest", Config.ChestReach, 12)
	if not data or not chest or chest:GetAttribute("ChestId") ~= chestId or chestId ~= Config.ChestId then
		return
	end
	if not data.player.class then
		return
	end
	if Rewards.give(player, { chests = { [chestId] = 1 } }, "cave", Config.OnceKey) then
		Economy.openChest(player, chestId) -- it opens where it stands
	else
		toast(player, "The chest is empty. It gave you what it kept.")
	end
end

-- The cavern -----------------------------------------------------------------------------------------------------

local function marker(parent: Instance, name: string, size: Vector3, cf: CFrame, tag: string?): Part
	local p = LowPoly.part(parent, size, cf, { color = VIOLET })
	p.Name = name
	p.Transparency = 1
	if tag then
		CollectionService:AddTag(p, tag)
	end
	return p
end

-- A faceted cave made in code: floor, leaning walls, a closed roof, roots with light in them, mushrooms, a pool.
local function plainCave(): Model
	local m = Instance.new("Model")
	m.Name = "HiddenCave"
	m:SetAttribute("PLACEHOLDER", true)
	local rng = Random.new(77)
	local c = Config.At
	local n, rows = 22, 5
	local function ring(r: number, a: number, y: number): Vector3
		return c + Vector3.new(math.cos(a) * r, y, math.sin(a) * r * 1.25)
	end
	local floor = LowPoly.part(
		m,
		Vector3.new(120, 6, 150),
		CFrame.new(c - Vector3.new(0, 3, 0)),
		{ color = ROCK_DARK, solid = true }
	)
	floor.Name = "Floor"
	local heights = { -2, 9, 19, 28, 35, 39 } -- by row, from the ground up
	local outs = { 44, 47, 44, 33, 17, 0.5 }
	local pts: { [number]: { [number]: Vector3 } } = {}
	for j = 0, rows do
		pts[j] = {}
		for i = 0, n - 1 do
			local shift = if j == rows then 0 else rng:NextNumber(-3, 3)
			pts[j][i] = ring(outs[j + 1] + shift, i / n * TAU, heights[j + 1] + shift * 0.5)
		end
	end
	LowPoly.skin(m, n, rows, function(i, j)
		return pts[j][i]
	end, function(_, j)
		local mossy = j <= 1 and rng:NextNumber() < 0.22
		return {
			color = if mossy then MOSS else ROCK:Lerp(ROCK_DARK, j / rows),
			vary = 0.1,
			thick = 1.4,
			solid = j <= 1,
		}
	end)
	for i = 1, 9 do -- roots of the forest come through the roof
		local a = i / 9 * TAU + 0.3
		LowPoly.root(m, {
			ring(12, a, 40),
			ring(26, a + 0.1, 30),
			ring(36, a + 0.2, 18),
			ring(41, a + 0.25, 6),
			ring(39, a + 0.4, -1),
		}, 3.4, 1, { color = BARK, vary = 0.08 })
		LowPoly.root(m, {
			ring(26, a + 0.12, 28.4),
			ring(35, a + 0.21, 18),
			ring(39.6, a + 0.27, 6),
		}, 0.5, 0.35, { color = VIOLET })
		LowPoly.light(m, ring(33, a + 0.2, 12), if i % 3 == 0 then AQUA else VIOLET, 34, 0.9)
	end
	for i = 1, 26 do -- teeth of stone above and below
		local a, r = rng:NextNumber(0, TAU), rng:NextNumber(20, 36)
		local up = i % 2 == 0
		local h = rng:NextNumber(4, 9)
		local at = ring(r, a, if up then h / 2 - 0.5 else 30 - r * 0.35)
		if up and r < 30 then
			continue -- keep the walk clear
		end
		LowPoly.wedge(
			m,
			Vector3.new(h * 0.35, h, h * 0.4),
			CFrame.new(at) * CFrame.Angles(if up then 0 else math.pi, rng:NextNumber(0, TAU), 0),
			{ color = ROCK, vary = 0.1 }
		)
	end
	for i = 1, 16 do
		local a = rng:NextNumber(0, TAU)
		LowPoly.kit(
			if i % 2 == 0 then "MushTrumpetTeal" else "MushBellViolet",
			CFrame.new(ring(rng:NextNumber(31, 39), a, 0)) * CFrame.Angles(0, a, 0),
			m,
			{ scale = rng:NextNumber(0.6, 1.1), solid = false }
		)
	end
	for i, r in { 9, 7, 5 } do
		local step = LowPoly.part(
			m,
			Vector3.new(1, r * 2, r * 2),
			CFrame.new(c + Vector3.new(0, i - 0.5, -38)) * CFrame.Angles(0, 0, math.pi / 2),
			{ color = ROCK, solid = true, vary = 0.05 },
			Enum.PartType.Cylinder
		)
		step.Name = "Altar"
	end
	local pool = LowPoly.part(
		m,
		Vector3.new(0.2, 15, 15),
		CFrame.new(c + Vector3.new(0, 0.05, 46)) * CFrame.Angles(0, 0, math.pi / 2),
		{ color = AQUA, material = Enum.Material.Glass },
		Enum.PartType.Cylinder
	)
	pool.Transparency = 0.35
	marker(m, "Arrival", Vector3.new(4, 1, 4), CFrame.new(c + Vector3.new(0, 3, 32)))
	marker(
		m,
		"ChestSpot",
		Vector3.new(6, 0.4, 4),
		CFrame.new(c + Vector3.new(0, 3.2, -38)) * CFrame.Angles(0, math.pi, 0)
	)
	marker(m, "CaveExit", Vector3.new(11, 8, 9), CFrame.new(c + Vector3.new(0, 1, 46)), "CaveExit")
	return m
end

local function placeChest(cave: Instance)
	local spot = cave:FindFirstChild("ChestSpot", true)
	local cf = if spot and spot:IsA("BasePart")
		then spot.CFrame * CFrame.new(0, -0.2, 0)
		else CFrame.new(Config.At + Vector3.new(0, 0, -38))
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local chests = assets and assets:FindFirstChild("Chests")
	local art = chests and chests:FindFirstChild(Config.ChestId)
	local m: Model
	if art and art:IsA("Model") then
		m = art:Clone()
		m:PivotTo(cf)
	else
		m = Instance.new("Model")
		m:SetAttribute("PLACEHOLDER", true)
		local wood, trim = Color3.fromRGB(48, 58, 84), Color3.fromRGB(132, 240, 226)
		LowPoly.part(m, Vector3.new(5, 2.4, 3.2), cf * CFrame.new(0, 1.2, 0), { color = wood, solid = true })
		local lid = Instance.new("Model")
		lid.Name = "Lid"
		LowPoly.part(
			lid,
			Vector3.new(5.2, 1.2, 3.4),
			cf * CFrame.new(0, 2.9, 0),
			{ color = wood, solid = true }
		)
		LowPoly.part(lid, Vector3.new(0.9, 1.1, 0.3), cf * CFrame.new(0, 2.5, -1.75), { color = trim })
		lid.WorldPivot = cf * CFrame.new(0, 2.4, 1.7)
		lid.Parent = m
		m:SetAttribute("Hinge", Vector3.new(0, 2.4, 1.7))
		m.WorldPivot = cf
		LowPoly.light(m, (cf * CFrame.new(0, 4, -2)).Position, trim, 16, 0.8)
	end
	m.Name = "SunkenChest"
	m:SetAttribute("ChestId", Config.ChestId)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = cave
	CollectionService:AddTag(m, "WorldChest")
end

local function world(): Instance
	return Workspace:FindFirstChild("World") or Workspace
end

local function ensureCave()
	local cave = world():FindFirstChild("HiddenCave")
	if not cave then
		local hub = ServerStorage:FindFirstChild("HubKit")
		local art = hub and hub:FindFirstChild("HiddenCave")
		if art and art:IsA("Model") then
			local copy = art:Clone()
			copy:PivotTo(CFrame.new(Config.At))
			cave = copy
		else
			cave = plainCave()
		end
		(cave :: Instance).Parent = world()
	end
	local model = cave :: Instance
	for _, d in model:GetDescendants() do -- kit models carry their tags as attributes until they are placed
		local tag = d:GetAttribute("PlaceTag")
		if type(tag) == "string" and not CollectionService:HasTag(d, tag) then
			CollectionService:AddTag(d, tag)
		end
	end
	local spot = model:FindFirstChild("Arrival", true)
	if spot and spot:IsA("BasePart") then
		arrival = spot.CFrame
	end
	if #CollectionService:GetTagged("WorldChest") == 0 then
		placeChest(model)
	end
end

-- The hollow on the lake bed, when the world has none.
local function ensureEntrance()
	if #CollectionService:GetTagged("CaveEntrance") > 0 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Config.EntranceAt + Vector3.new(0, 100, 0), Vector3.new(0, -300, 0), params)
	local bed = if hit then hit.Position else Config.EntranceAt
	local m = Instance.new("Model")
	m.Name = "CaveEntrance"
	m:SetAttribute("PLACEHOLDER", true)
	for i = 1, 6 do
		local a = i / 6 * TAU
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		LowPoly.root(
			m,
			{ bed + out * 8 - Vector3.new(0, 1, 0), bed + out * 5 + Vector3.new(0, 1.6, 0), bed + out * 2.4 },
			1.6,
			0.7,
			{ color = BARK, vary = 0.1 }
		)
	end
	LowPoly.light(m, bed + Vector3.new(0, 2, 0), VIOLET, 24, 1.2)
	marker(m, "CaveEntrance", Vector3.new(12, 8, 12), CFrame.new(bed + Vector3.new(0, 3, 0)), "CaveEntrance")
	m.Parent = world()
end

-- Lifecycle ------------------------------------------------------------------------------------------------------

function Cave.init()
	Gathering.addAction("enterCave", enter)
	Gathering.addAction("leaveCave", leave)
	Gathering.addAction("openWorldChest", openChest)
	Sync.register("cave", function(player)
		local data = PlayerData.get(player)
		return { opened = data ~= nil and data.progress.claimedOnce[Config.OnceKey] == true }
	end)
	PlayerData.Reset:Connect(function(player)
		busy[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

function Cave.start()
	ensureCave()
	ensureEntrance()
	while true do -- nobody is lost under the floor
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local char, _, root = Character.getAlive(player)
			if char and root and Config.contains(root.Position) then
				if root.Position.Y < Config.At.Y - Config.LostBelow then
					root.AssemblyLinearVelocity = Vector3.zero
					char:PivotTo(arrival + Vector3.new(0, 1, 0))
				end
			end
		end
	end
end

return Cave
