--!strict
-- The hidden cave on screen: F at the hollow, the chest and the pool, the dark breath in between, the chest lid, drops
-- from the roof. Also says which realm the player stands in (LocalPlayer attribute "Realm" = World | Cave | Arena), which
-- Ambience and ForestSky follow.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Cave)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local Menus = require(script.Parent.Menus)
local ScreenFade = require(script.Parent.ScreenFade)
local State = require(script.Parent.State)

local player = Players.LocalPlayer :: Player
local AQUA = Color3.fromRGB(132, 226, 224)
local WATER = Color3.fromRGB(150, 206, 232)
local LID = math.rad(105)

local CaveFx = {}

local rng = Random.new()
local askedAt = 0

local function placeOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function opened(): boolean
	local cave = State.current.cave
	return type(cave) == "table" and cave.opened == true
end

local function ask(...: any)
	if os.clock() - askedAt > 0.8 then
		askedAt = os.clock()
		Net.fire("WorldAction", ...)
	end
end

local function near(at: Vector3, tag: string, reach: number, height: number): (Instance?, number)
	local best: Instance?, bestD = nil, reach
	for _, inst in CollectionService:GetTagged(tag) do
		local p = placeOf(inst)
		if p and inst:IsDescendantOf(Workspace) then
			local d = p - at
			local flat = Vector3.new(d.X, 0, d.Z).Magnitude
			if flat <= bestD and math.abs(d.Y) <= height then
				best, bestD = inst, flat
			end
		end
	end
	return best, bestD
end

local function interact(at: Vector3): (string?, (() -> ())?, number?, string?)
	local way, d = near(at, "CaveEntrance", Config.EntranceReach, Config.EntranceHeight)
	if way then
		return "Swim into the hollow", function()
			ask("enterCave")
		end, d, "F"
	end
	if not Config.contains(at) then
		return nil, nil, nil, nil
	end
	local chest, chestD = near(at, "WorldChest", Config.ChestReach, 12)
	if chest and not opened() then
		return "Open the sunken chest",
			function()
				ask("openWorldChest", chest:GetAttribute("ChestId"))
			end,
			chestD,
			"F"
	end
	local out, outD = near(at, "CaveExit", Config.ExitReach, 20)
	if out then
		return "Swim back to the lake", function()
			ask("leaveCave")
		end, outD, "F"
	end
	return nil, nil, nil, nil
end

-- Chest lid --------------------------------------------------------------------------------------------------------------

local lids: { [Model]: { lid: Model, shut: CFrame, hinge: Vector3, share: number } } = {}

local function watchChest(chest: Instance)
	if not chest:IsA("Model") then
		return
	end
	local lid = chest:WaitForChild("Lid", 20)
	if not lid or not lid:IsA("Model") then
		return
	end
	local hinge = chest:GetAttribute("Hinge")
	lids[chest] = {
		lid = lid,
		shut = chest:GetPivot():ToObjectSpace(lid:GetPivot()),
		hinge = if typeof(hinge) == "Vector3" then hinge else Vector3.new(0, 2.14, 1.65),
		share = 0,
	}
	if opened() then
		lids[chest].share = -1 -- drawn open at once
	end
end

local function setLid(chest: Model, share: number)
	local e = lids[chest]
	e.share = share
	local k = 1 - (1 - share) ^ 3
	local turn = CFrame.new(e.hinge) * CFrame.Angles(LID * k, 0, 0) * CFrame.new(-e.hinge)
	e.lid:PivotTo(chest:GetPivot() * turn * e.shut)
end

local function openLids()
	for chest, e in lids do
		if not chest.Parent then
			lids[chest] = nil
		elseif e.share < 0 then
			setLid(chest, 1)
		elseif e.share == 0 then
			e.share = 0.001
			Fx.run(0.8, function(a)
				if not chest.Parent then
					return false
				end
				setLid(chest, math.max(0.001, a))
				return nil
			end)
			Fx.motes(chest:GetPivot().Position + Vector3.new(0, 2, 0), AQUA, 24)
		end
	end
end

-- Drops -------------------------------------------------------------------------------------------------------------------

local function drip(cave: Instance)
	local spots: { Attachment } = {}
	for _, d in cave:GetDescendants() do
		if d:IsA("Attachment") and d.Name:sub(1, 4) == "Drip" then
			table.insert(spots, d)
		end
	end
	local from = if #spots > 0
		then spots[rng:NextInteger(1, #spots)].WorldPosition
		else Config.At + Vector3.new(rng:NextNumber(-24, 24), 28, rng:NextNumber(-24, 24))
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(from - Vector3.new(0, 1, 0), Vector3.new(0, -70, 0), params)
	local floor = if hit then hit.Position else Vector3.new(from.X, Config.At.Y, from.Z)
	local drop = Fx.part({
		color = WATER,
		size = Vector3.new(0.18, 0.5, 0.18),
		cf = CFrame.new(from),
		transparency = 0.2,
		life = 1.6,
	})
	local name = drop.Name
	local tall = math.max(1, from.Y - floor.Y)
	Fx.run(math.sqrt(2 * tall / 90), function(a)
		if not Fx.owns(drop, name) then
			return false
		end
		drop.CFrame = CFrame.new(from - Vector3.new(0, tall * a * a, 0))
		return nil
	end, function()
		if Fx.owns(drop, name) then
			drop.Transparency = 1
		end
		Fx.groundRing(floor, 1.1, WATER, 0.5)
		Fx.clip("hatch_tick", floor, 0.12, rng:NextNumber(1.5, 2))
	end)
end

-- Glowworms --------------------------------------------------------------------------------------------------------------

local WORM_DIM, WORM_LIT = Color3.fromRGB(58, 128, 122), Color3.fromRGB(140, 244, 228)

-- The two halves of the threads breathe against each other, so the roof seems to twinkle.
local function twinkle(cave: Instance)
	local t = os.clock()
	for i = 1, 2 do
		local worms = cave:FindFirstChild(`Worms{i}`)
		if worms and worms:IsA("BasePart") then
			local k = 0.5 + 0.5 * math.sin(t * 0.9 + i * math.pi) * math.cos(t * 0.37 + i)
			worms.Color = WORM_DIM:Lerp(WORM_LIT, math.floor(k * 16 + 0.5) / 16)
		end
	end
end

-- The way in keeps its light to itself until a diver comes near (dan 2026-12-24: "a bit secret").
local wokeTo = -1
local function wake(at: Vector3)
	local model: Instance? = nil
	local d = math.huge
	for _, way in CollectionService:GetTagged("CaveEntrance") do
		local p = placeOf(way)
		if p and way.Parent and way:IsDescendantOf(Workspace) then
			model, d = way.Parent, (p - at).Magnitude
		end
	end
	if not model then
		wokeTo = -1
		return
	end
	local k = math.clamp((Config.GlowFrom - d) / (Config.GlowFrom - Config.GlowFull), 0, 1)
	k = math.floor(k * 20 + 0.5) / 20
	if k == wokeTo and k == 1 then -- below that it is set again: parts stream in, and VeinPulse shows its veins
		return
	end
	wokeTo = k
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Below" or p.Name:match("^Vein%d")) then
			p.LocalTransparencyModifier = 1 - k
		elseif p:IsA("Light") then
			p.Enabled = k > 0.3
		elseif p:IsA("ParticleEmitter") then
			p.Enabled = k > 0
		end
	end
end

-- From above the lake bed glows; to a diver the same glow would be flat blue tiles, so it goes out under water.
local bedLow = false
local function bed(swimming: boolean)
	local cam = Workspace.CurrentCamera.CFrame.Position
	local low = swimming and cam.Y < -0.5 and cam.Y > -60
	if not low and not bedLow then
		return
	end
	bedLow = low
	local world = Workspace:FindFirstChild("World")
	local forest = world and world:FindFirstChild("EnchantedForest")
	local glow = forest and forest:FindFirstChild("LakeGlow")
	for _, p in if glow then glow:GetChildren() else {} do
		if p.Name == "BedGlow" and p:IsA("BasePart") then
			p.LocalTransparencyModifier = if low then 1 else 0
		end
	end
end

function CaveFx.start()
	Menus.addInteractSource(interact)
	Net.listen("GameEvent", function(ev: any)
		if type(ev) == "table" and ev.t == "cave" then
			ScreenFade.set(ev.fade == true)
		end
	end)
	for _, inst in CollectionService:GetTagged("WorldChest") do
		task.spawn(watchChest, inst)
	end
	CollectionService:GetInstanceAddedSignal("WorldChest"):Connect(function(inst)
		task.spawn(watchChest, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("WorldChest"):Connect(function(inst)
		lids[inst :: any] = nil
	end)

	local nextDrip = 0
	while true do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local realm = "World"
		if player:GetAttribute("InBoss") then
			realm = "Arena"
		elseif root and root:IsA("BasePart") and Config.contains(root.Position) then
			realm = "Cave"
		end
		if realm == "World" and root and root:IsA("BasePart") then
			wake(root.Position)
		end
		bed(realm == "World")
		if player:GetAttribute("Realm") ~= realm then
			player:SetAttribute("Realm", realm)
		end
		if realm == "Cave" then
			if opened() then
				openLids()
			end
			local world = Workspace:FindFirstChild("World")
			local cave = world and world:FindFirstChild("HiddenCave")
			if cave then
				twinkle(cave)
			end
			if os.clock() >= nextDrip then
				nextDrip = os.clock() + rng:NextNumber(0.7, 2.4)
				if cave then
					drip(cave)
				end
				Fx.motes(
					Config.At
						+ Vector3.new(rng:NextNumber(-34, 34), rng:NextNumber(1, 12), rng:NextNumber(-34, 34)),
					AQUA,
					3
				)
			end
		end
		task.wait(0.25)
	end
end

return CaveFx
