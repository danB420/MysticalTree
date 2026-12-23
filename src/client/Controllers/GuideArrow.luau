--!strict
-- The firefly guide: when a guidance step or "Show the way" asks for it, a stream of small lights drifts along the
-- ground toward the goal, following the bridge and the forest paths, and a faint shaft of light marks the goal
-- itself. It never shows by itself for ordinary quests: finding the way is part of the forest (GDD §4).
-- Goals are the `guide` strings of Content/Quests: "station:x", "place:x", "creature:x", "food", "strand", "bridge",
-- "boss". GuideArrow.setTutorial(guide?) follows the guidance, GuideArrow.show(guide, seconds) overrules it for a while.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Hub = require(Shared.Config.Hub)
local VfxArt = require(Shared.Config.VfxArt)
local Places = require(Shared.Content.Places)
local SpawnPools = require(Shared.Content.SpawnPools)
local State = require(script.Parent.State)

local player = Players.LocalPlayer :: Player

local FLIES = 14
local FLIES_REDUCED = 6
local SPEED = 9 -- studs per second along the way
local START, REACH = 6, 72 -- the stream begins and ends this far ahead of the player
local ARRIVE = 14 -- close enough: the lights gather at the goal
local REPLAN_SECONDS = 0.5
local SAMPLES = 18 -- ground heights along the stream
local BEAM_DISTANCE = 170
local OFF_PATH = 1.5 -- walking beside the paths counts this much longer
local TRUNK_CLEAR = Hub.TrunkRadius + 14
local LIGHT = Color3.fromRGB(255, 222, 138)

local GuideArrow = {}

local tutorialGoal: string? = nil
local shownGoal: string? = nil
local shownUntil = 0

-- Way network ------------------------------------------------------------------------------------------------
-- Nodes: a ring and spokes around the Mother Tree, the bridge, and the forest paths.

type Node = { at: Vector3, forest: boolean, links: { { to: number, cost: number } } }
local nodes: { Node } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function nodeAt(at: Vector3, forest: boolean): number
	for i, n in nodes do
		if (n.at - at).Magnitude < 1 then
			return i
		end
	end
	local node: Node = { at = at, forest = forest, links = {} }
	table.insert(nodes, node)
	return #nodes
end

local function link(a: number, b: number)
	local cost = (nodes[a].at - nodes[b].at).Magnitude
	table.insert(nodes[a].links, { to = b, cost = cost })
	table.insert(nodes[b].links, { to = a, cost = cost })
end

local function buildNetwork()
	local ring, outer = {}, {}
	for k = 0, 7 do
		ring[k] = nodeAt(Hub.polar(112, k * 45), false)
		outer[k] = nodeAt(Hub.polar(200, k * 45), false)
		link(ring[k], outer[k])
	end
	for k = 0, 7 do
		link(ring[k], ring[(k + 1) % 8])
		link(outer[k], outer[(k + 1) % 8])
	end
	local bridgeIn = nodeAt(Places.BridgeIn, false)
	link(outer[0], bridgeIn)
	link(bridgeIn, nodeAt(Places.BridgeOut, true))
	for _, line in Places.Paths do
		for i = 2, #line do
			link(nodeAt(line[i - 1], true), nodeAt(line[i], true))
		end
	end
end

local function inForest(at: Vector3): boolean
	return flat(at).Magnitude > 268
end

-- A straight walk is fine unless the Mother Tree stands in between.
local function clearWalk(a: Vector3, b: Vector3): boolean
	local ab = b - a
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp(-a:Dot(ab) / len2, 0, 1) else 0
	return (a + ab * t).Magnitude > TRUNK_CLEAR or a.Magnitude < TRUNK_CLEAR or b.Magnitude < TRUNK_CLEAR
end

-- Shortest way from a to b as flat points (Dijkstra over ~50 nodes).
local function wayTo(a: Vector3, b: Vector3): { Vector3 }
	local direct = (b - a).Magnitude
	local sameSide = inForest(a) == inForest(b)
	if sameSide and direct < 110 and clearWalk(a, b) then
		return { a, b }
	end
	local dist: { number } = {}
	local from: { number } = {}
	local done: { boolean } = {}
	for i, n in nodes do
		local d = (n.at - a).Magnitude
		dist[i] = if n.forest == inForest(a) and clearWalk(a, n.at) then d * OFF_PATH else math.huge
		from[i] = 0
		done[i] = false
	end
	while true do
		local best, bestD = 0, math.huge
		for i, d in dist do
			if not done[i] and d < bestD then
				best, bestD = i, d
			end
		end
		if best == 0 then
			break
		end
		done[best] = true
		for _, l in nodes[best].links do
			if bestD + l.cost < dist[l.to] then
				dist[l.to] = bestD + l.cost
				from[l.to] = best
			end
		end
	end
	local last, total = 0, if sameSide and clearWalk(a, b) then direct * OFF_PATH else math.huge
	for i, n in nodes do
		if n.forest == inForest(b) and clearWalk(n.at, b) then
			local d = dist[i] + (n.at - b).Magnitude * OFF_PATH
			if d < total then
				last, total = i, d
			end
		end
	end
	local way = { b }
	while last ~= 0 do
		table.insert(way, 1, nodes[last].at)
		last = from[last]
	end
	table.insert(way, 1, a)
	return way
end

-- Goals ------------------------------------------------------------------------------------------------------

local function nearestTagged(tag: string, at: Vector3, accept: (Instance) -> boolean): Vector3?
	local best: Vector3? = nil
	local bestD = math.huge
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("PVInstance") and inst:IsDescendantOf(Workspace) and accept(inst) then
			local p = inst:GetPivot().Position
			local d = flat(p - at).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function creatureGoal(speciesId: string, at: Vector3): Vector3?
	local live = nearestTagged("Creature", at, function(m)
		return (tonumber(m:GetAttribute("HP")) or 0) > 0
			and (speciesId == "any" or m:GetAttribute("SpeciesId") == speciesId)
	end)
	if live then
		return live
	end
	-- not streamed in: the nearest place where it lives
	local best: Vector3? = nil
	local bestD = math.huge
	for _, spot in SpawnPools.Spots do
		local fits = speciesId == "any"
		for _, list in { spot.pool, spot.rare or {} } do
			for _, group in list do
				for _, member in group.of do
					fits = fits or member.id == speciesId
				end
			end
		end
		local p = Vector3.new(spot.x, 0, spot.z)
		local d = (p - flat(at)).Magnitude
		if fits and d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

local function resolve(goal: string, at: Vector3): Vector3?
	local kind, id = goal:match("^(%w+):(.+)$")
	kind = kind or goal
	if kind == "station" then
		local st = nearestTagged("Station", at, function(s)
			return s:GetAttribute("Panel") == id
		end)
		local def = Hub.Stations[id or ""]
		return st or (def and def.at)
	elseif kind == "place" then
		local place = Places.ById[id or ""]
		return place and (place.mapAt or place.centre)
	elseif kind == "creature" then
		return creatureGoal(id or "any", at)
	elseif kind == "food" then
		return nearestTagged("FoodNode", at, function(n)
			return n:GetAttribute("Empty") ~= true
		end) or Places.Paths[1][4]
	elseif kind == "strand" then
		local anchor = nearestTagged("StrandAnchor", at, function()
			return true
		end)
		if anchor then
			return flat(anchor) -- the anchor is high up in the tree, the seed hangs near the ground
		end
		local world = Workspace:FindFirstChild("World")
		local hub = world and world:FindFirstChild("HomeTreeHub")
		local strands = hub and hub:FindFirstChild("SoulStrands")
		local first = strands and strands:FindFirstChildOfClass("Model")
		return if first then first:GetPivot().Position else Hub.polar(Hub.StrandRadius, 0)
	elseif kind == "bridge" then
		return Hub.polar(306, 0)
	elseif kind == "boss" then
		return Places.BossGate
	end
	return nil
end

-- The lights --------------------------------------------------------------------------------------------------

type Fly = { part: Part, light: PointLight?, pos: Vector3?, phase: number }
local flies: { Fly } = {}
local folder: Folder
local beamPart: Part
local beam: Beam

local function buildLights()
	folder = Instance.new("Folder")
	folder.Name = "FireflyGuide"
	folder.Parent = Workspace
	for i = 1, FLIES do
		local p = Instance.new("Part")
		p.Name = "Firefly"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * (if i % 3 == 0 then 0.42 else 0.3)
		p.Material = Enum.Material.SmoothPlastic
		p.Color = LIGHT
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Transparency = 1
		local spark = Instance.new("ParticleEmitter")
		spark.Texture = VfxArt.Tex.flare
		spark.Color = ColorSequence.new(LIGHT)
		spark.LightEmission = 0.7
		spark.LightInfluence = 0
		spark.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		spark.Transparency = NumberSequence.new(0.35, 1)
		spark.Lifetime = NumberRange.new(0.5, 0.9)
		spark.Speed = NumberRange.new(0, 0.6)
		spark.SpreadAngle = Vector2.new(180, 180)
		spark.Rate = 5
		spark.Enabled = false
		spark.Name = "Spark"
		spark.Parent = p
		local light: PointLight? = nil
		if i % 4 == 0 then
			local l = Instance.new("PointLight")
			l.Color = LIGHT
			l.Range = 9
			l.Brightness = 0.45
			l.Enabled = false
			l.Parent = p
			light = l
		end
		p.Parent = folder
		table.insert(flies, { part = p, light = light, pos = nil, phase = i * 1.7 })
	end
	beamPart = Instance.new("Part")
	beamPart.Name = "GuideShaft"
	beamPart.Size = Vector3.one * 0.2
	beamPart.Transparency = 1
	beamPart.Anchored = true
	beamPart.CanCollide, beamPart.CanQuery, beamPart.CanTouch = false, false, false
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a1.Position = Vector3.new(0, 26, 0)
	a0.Parent, a1.Parent = beamPart, beamPart
	beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 3.2, 2
	beam.Color = ColorSequence.new(LIGHT)
	beam.LightEmission = 0.5
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.5, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Enabled = false
	beam.Parent = beamPart
	beamPart.Parent = folder
end

local function setLit(f: Fly, alpha: number)
	f.part.Transparency = 1 - alpha * 0.9
	local on = alpha > 0.05
	local spark = f.part:FindFirstChild("Spark") :: ParticleEmitter?
	if spark then
		spark.Enabled = on
	end
	if f.light then
		f.light.Enabled = on
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function groundY(at: Vector3, near: number): number
	local hit = Workspace:Raycast(Vector3.new(at.X, near + 12, at.Z), Vector3.new(0, -90, 0), params)
	return if hit then hit.Position.Y else near - 2.5
end

local samples: { Vector3 } = {} -- ground points at even steps along the stream
local streamLength = 0

local function pointAlong(way: { Vector3 }, s: number): Vector3
	for i = 2, #way do
		local seg = way[i] - way[i - 1]
		local len = seg.Magnitude
		if s <= len and len > 0 then
			return way[i - 1] + seg * (s / len)
		end
		s -= len
	end
	return way[#way]
end

local function plan(root: BasePart, goal: Vector3)
	local filter: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	local world = Workspace:FindFirstChild("World")
	local beasts = world and world:FindFirstChild("Creatures")
	if beasts then
		table.insert(filter, beasts)
	end
	params.FilterDescendantsInstances = filter
	local way = wayTo(flat(root.Position), flat(goal))
	local total = 0
	for i = 2, #way do
		total += (way[i] - way[i - 1]).Magnitude
	end
	streamLength = math.max(0, math.min(total, REACH) - START)
	table.clear(samples)
	local y = root.Position.Y
	for i = 0, SAMPLES do
		local p = pointAlong(way, START + streamLength * i / SAMPLES)
		y = groundY(p, y)
		samples[i + 1] = Vector3.new(p.X, y, p.Z)
	end
	-- the shaft of light at the goal, once it is near
	local d = flat(goal - root.Position).Magnitude
	beam.Enabled = d < BEAM_DISTANCE and d > ARRIVE
	if beam.Enabled then
		local near = if math.abs(goal.Y - root.Position.Y) < 60 and goal.Y ~= 0 then goal.Y else y
		beamPart.CFrame = CFrame.new(goal.X, groundY(goal, near), goal.Z)
	end
end

local function sampleAt(u: number): Vector3
	local x = math.clamp(u, 0, 1) * SAMPLES
	local i = math.min(SAMPLES - 1, math.floor(x))
	return samples[i + 1]:Lerp(samples[i + 2], x - i)
end

-- API ---------------------------------------------------------------------------------------------------------

-- The goal of the current guidance step (nil = none).
function GuideArrow.setTutorial(goal: string?)
	tutorialGoal = goal
end

-- "Show the way": leads to a goal for a while.
function GuideArrow.show(goal: string, seconds: number?)
	shownGoal = goal
	shownUntil = os.clock() + (seconds or 25)
end

function GuideArrow.clear()
	shownGoal = nil
end

local function currentGoal(): string?
	if shownGoal and os.clock() < shownUntil then
		return shownGoal
	end
	shownGoal = nil
	return tutorialGoal
end

function GuideArrow.start()
	buildNetwork()
	buildLights()
	local nextPlan = 0
	local ready = false
	local shown = 0 -- 0..1 overall fade
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now >= nextPlan then
			nextPlan = now + REPLAN_SECONDS
			ready = false
			local goal = currentGoal()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- far below (the hollow) and far away (the Guardian's arena) the forest's paths mean nothing
			if goal and root and root.Position.Y > -200 and flat(root.Position).Magnitude < 1500 then
				local at = resolve(goal, root.Position)
				if at and flat(at - root.Position).Magnitude > ARRIVE then
					plan(root, at)
					ready = true
				end
			end
			if not ready then
				beam.Enabled = false
			end
		end
		shown = math.clamp(shown + (if ready then dt else -dt) * 1.6, 0, 1)
		if shown <= 0 or #samples == 0 then
			for _, f in flies do
				if f.pos then
					f.pos = nil
					setLit(f, 0)
				end
			end
			return
		end
		local settings = State.current.player and State.current.player.settings
		local count = if settings and settings.reducedEffects then FLIES_REDUCED else FLIES
		local ease = 1 - math.exp(-dt * 5)
		for i, f in flies do
			if i > count then
				if f.pos then
					f.pos = nil
					setLit(f, 0)
				end
				continue
			end
			local u = ((i - 1) / count + now * SPEED / math.max(20, streamLength)) % 1
			local sway = Vector3.new(
				math.sin(now * 1.3 + f.phase) * 0.9,
				1.6 + math.sin(now * 2.1 + f.phase * 2) * 0.6,
				math.cos(now * 1.1 + f.phase) * 0.9
			)
			local target = sampleAt(u) + sway
			local pos = f.pos
			f.pos = if pos and (pos - target).Magnitude < 14 then pos:Lerp(target, ease) else target
			f.part.Position = f.pos :: Vector3
			local edge = math.min(1, u * 6, (1 - u) * 4)
			setLit(f, edge * shown)
		end
	end)
end

return GuideArrow
