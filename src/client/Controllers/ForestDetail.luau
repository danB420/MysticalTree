--!strict
-- Hides small plants (Greens, Flowers, Mushrooms) far from the camera, where they are a few pixels behind trunks and
-- mist: they are three quarters of the forest's parts and a third of its triangles. Numbers: Config/ForestDetail.
-- LocalTransparencyModifier, not Parent = nil: Roblox does not draw a part at 1, the part stays where instance streaming
-- and other scripts expect it, and nothing is replicated. The plants never collide and are not hit by raycasts.
-- Also measures the frame rate and picks the detail tier: ForestDetail.Tier (1 full .. 3 low) and Scale.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.ForestDetail)

local ForestDetail = {}
ForestDetail.Tier = 1
ForestDetail.Scale = 1 -- multiplies view ranges of small things

type Plant = { part: BasePart, x: number, z: number, range: number, hidden: boolean, cell: Cell, i: number }
type Cell = { x: number, z: number, plants: { Plant }, hidden: number, near: number, far: number }

local CELL = Config.Cell
local REACH = CELL * math.sqrt(0.5) -- centre of a cell to its corner
local BACK = 1 / Config.Hysteresis

local rng = Random.new()
local plants: { [Instance]: Plant } = {}
local cells: { [number]: Cell } = {}
local order: { Cell } = {}

local function add(p: Instance, share: number)
	if not p:IsA("MeshPart") or plants[p] or p.Size.Y > Config.Tallest then
		return
	end
	local pos = p.Position
	-- a number: every Vector2 is a key of its own, even when it is equal to another one
	local cx, cz = pos.X // CELL, pos.Z // CELL
	local key = cx * 65536 + cz
	local c = cells[key]
	if not c then
		c = {
			x = (cx + 0.5) * CELL,
			z = (cz + 0.5) * CELL,
			plants = {},
			hidden = 0,
			near = math.huge, -- shortest and longest range in the cell
			far = 0,
		}
		cells[key] = c
		table.insert(order, c)
	end
	local range = Config.range(p.Size, share, rng:NextNumber())
	-- a plant that streams back in may or may not have kept its local transparency
	local hidden = p.LocalTransparencyModifier >= 1
	local plant: Plant =
		{ part = p, x = pos.X, z = pos.Z, range = range, hidden = hidden, cell = c, i = #c.plants + 1 }
	table.insert(c.plants, plant)
	c.near, c.far = math.min(c.near, range), math.max(c.far, range)
	if hidden then
		c.hidden += 1
	end
	plants[p] = plant
end

local function remove(p: Instance)
	local plant = plants[p]
	if not plant then
		return
	end
	plants[p] = nil
	local c = plant.cell
	local last = table.remove(c.plants) :: Plant
	if last ~= plant then
		c.plants[plant.i] = last
		last.i = plant.i
	end
	if plant.hidden then
		c.hidden -= 1
	end
end

-- Shows and hides the plants of one cell; returns how many changed. Stops at `budget`: the next call goes on.
local function update(c: Cell, x: number, z: number, scale: number, budget: number, showOnly: boolean): number
	local d = math.sqrt((c.x - x) ^ 2 + (c.z - z) ^ 2)
	local n = #c.plants
	if
		(c.hidden == 0 and d + REACH < c.near * scale)
		or (c.hidden == n and d - REACH > c.far * scale)
		or (c.hidden == 0 and showOnly)
	then
		return 0
	end
	local changed = 0
	for _, p in c.plants do
		local reach = p.range * scale * (if p.hidden then BACK else 1)
		local hide = (p.x - x) ^ 2 + (p.z - z) ^ 2 > reach * reach
		if hide ~= p.hidden and not (hide and showOnly) then
			p.hidden = hide
			p.part.LocalTransparencyModifier = if hide then 1 else 0
			c.hidden += if hide then 1 else -1
			changed += 1
			if changed >= budget then
				break
			end
		end
	end
	return changed
end

local function setTier(tier: number)
	ForestDetail.Tier = tier
	ForestDetail.Scale = Config.Scale[tier]
end

-- Frame rate -> tier. A window is slow when most of its frames are slow, so single stutters do not count.
local settle, span, frames, slow, fair = 0, 0, 0, 0, 0
local slowRun, goodRun, raised = 0, 0, false
local function measure(dt: number)
	settle += dt
	if settle < Config.Settle then
		return
	end
	span += dt
	frames += 1
	if dt > 1 / Config.SlowFps then
		slow += 1
	end
	if dt > 1 / Config.GoodFps then
		fair += 1
	end
	if span < Config.Window then
		return
	end
	slowRun = if slow > frames * 0.5 then slowRun + 1 else 0
	goodRun = if fair < frames * 0.05 then goodRun + 1 else 0
	span, frames, slow, fair = 0, 0, 0, 0
	if slowRun >= Config.SlowWindows and ForestDetail.Tier < #Config.Scale then
		slowRun = 0
		setTier(ForestDetail.Tier + 1)
	elseif goodRun >= Config.GoodWindows and ForestDetail.Tier > 1 and not raised then
		raised, goodRun = true, 0
		setTier(ForestDetail.Tier - 1)
	end
end

function ForestDetail.init()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		setTier(Config.TouchTier)
	end
end

function ForestDetail.start()
	local focused = true
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
	end)

	local cursor = 0
	local ex, ez = math.huge, math.huge
	RunService.Heartbeat:Connect(function(dt)
		if focused then
			measure(dt)
		end
		local count = #order
		if count == 0 then
			return
		end
		local scale = ForestDetail.Scale
		local eye = workspace.CurrentCamera.CFrame.Position
		local x, z = eye.X, eye.Z
		if (x - ex) ^ 2 + (z - ez) ^ 2 > Config.Jump ^ 2 then
			for _, c in order do
				update(c, x, z, scale, math.huge, true)
			end
		end
		ex, ez = x, z
		local budget = Config.Budget
		for _ = 1, math.min(count, math.ceil(count * dt / Config.Sweep)) do
			cursor = cursor % count + 1
			budget -= update(order[cursor], x, z, scale, budget, false)
			if budget <= 0 then
				cursor -= 1 -- this cell may not be finished
				break
			end
		end
	end)

	local world = workspace:WaitForChild("World", 30)
	local forest = world and world:WaitForChild("EnchantedForest", 60)
	if not forest then
		return
	end
	local function watch(folder: Instance)
		local share = Config.Folders[folder.Name]
		if not share then
			return
		end
		folder.DescendantAdded:Connect(function(d)
			add(d, share)
		end)
		folder.DescendantRemoving:Connect(remove)
		for _, d in folder:GetDescendants() do
			add(d, share)
		end
	end
	local function tend(area: Instance)
		area.ChildAdded:Connect(watch)
		for _, f in area:GetChildren() do
			watch(f)
		end
	end
	tend(forest)
	local hub = (world :: Instance):FindFirstChild("HomeTreeHub")
	if hub then
		tend(hub)
	end
end

return ForestDetail
