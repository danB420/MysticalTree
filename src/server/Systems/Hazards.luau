--!strict
-- Toxic mushrooms (tag "ToxicMushroom"). A weapon hit or a hard bump makes one swell, then it bursts into a cloud that
-- poisons players and creatures alike, and sets off its neighbours. It grows back after a while.
-- State for clients is the attribute Toxic ("Ready" | "Swell" | "Cloud" | "Gone") plus ToxicSince (server time);
-- Controllers/HazardFx draws all of it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Hazards)
local Places = require(Shared.Content.Places)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local LowPoly = require(script.Parent.Bosses.LowPoly)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures) :: any
local StatusEffects = require(script.Parent.StatusEffects)

local TAG = "ToxicMushroom"
local BUMP_TICK = 0.1

type Mushroom = {
	inst: Instance,
	at: Vector3, -- on the ground
	radius: number,
	height: number,
	ready: boolean,
	solid: { BasePart }, -- parts that block; they step aside while it is gone
}

local Hazards = {}

local mushrooms: { [Instance]: Mushroom } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function setState(m: Mushroom, state: string)
	m.inst:SetAttribute("ToxicSince", Workspace:GetServerTimeNow())
	m.inst:SetAttribute("Toxic", state)
end

-- Bursting -------------------------------------------------------------------------------------------------

local trigger: (m: Mushroom, by: Player?) -> ()

local function hurtCreatures(m: Mushroom, by: Player?, amount: number)
	for _, a in Creatures.query(m.at + Vector3.new(0, 3, 0), Config.CloudRadius) do
		local dealt = Creatures.applyDamage(a, amount, by)
		if dealt > 0 then
			Net.fireAll("CombatEvent", { t = "hit", target = a.model, amount = dealt, style = "basic" })
		end
	end
end

local function playersInside(m: Mushroom): { Player }
	local out = {}
	for _, player in Players:GetPlayers() do
		local _, _, root = Character.getAlive(player)
		if root then
			local d = root.Position - m.at
			if flat(d).Magnitude <= Config.CloudRadius and math.abs(d.Y) < 12 then
				table.insert(out, player)
			end
		end
	end
	return out
end

local function burst(m: Mushroom, by: Player?)
	setState(m, "Cloud")
	for _, p in m.solid do
		p.CanCollide = false
	end
	for _, player in playersInside(m) do
		if Character.isDodging(player) then
			Character.dodged(player)
		else
			Character.damage(player, Config.BurstDamage, nil)
		end
	end
	hurtCreatures(m, by, Config.CreatureBurstDamage)
	for _, other in mushrooms do -- one sets off the next
		if other ~= m and other.ready and flat(other.at - m.at).Magnitude <= Config.CloudRadius then
			trigger(other, by)
		end
	end
	local poisonedAt: { [Player]: number } = {}
	local untilT = os.clock() + Config.CloudSeconds
	while os.clock() < untilT do
		task.wait(Config.TickSeconds)
		for _, player in playersInside(m) do
			-- refreshed before it runs out, not every tick (each one is announced on screen)
			if os.clock() - (poisonedAt[player] or 0) >= Config.PoisonSeconds * 0.7 then
				poisonedAt[player] = os.clock()
				StatusEffects.apply(player, "Poison", Config.PoisonSeconds, Config.PoisonPerSecond, nil)
			end
		end
		hurtCreatures(m, by, Config.CreatureDamagePerTick)
	end
	setState(m, "Gone")
	task.wait(Config.RegrowSeconds)
	if not m.inst.Parent then
		return
	end
	for _, p in m.solid do
		p.CanCollide = true
	end
	setState(m, "Ready")
	m.ready = true
end

function trigger(m: Mushroom, by: Player?)
	if not m.ready then
		return
	end
	m.ready = false
	setState(m, "Swell")
	task.delay(Config.SwellSeconds, burst, m, by)
end

-- Registering ------------------------------------------------------------------------------------------------

local function add(inst: Instance)
	if mushrooms[inst] or not inst:IsDescendantOf(Workspace) then
		return
	end
	local cf: CFrame, size: Vector3
	if inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	elseif inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	else
		return
	end
	local solid: { BasePart } = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			table.insert(solid, d)
		end
	end
	if inst:IsA("BasePart") and inst.CanCollide then
		table.insert(solid, inst)
	end
	local m: Mushroom = {
		inst = inst,
		at = cf.Position - Vector3.new(0, size.Y / 2, 0),
		radius = math.min(math.max(size.X, size.Z) / 2, 6),
		height = size.Y,
		ready = true,
		solid = solid,
	}
	mushrooms[inst] = m
	setState(m, "Ready")
end

-- Stand-ins ------------------------------------------------------------------------------------------------

local function plainMushroom(parent: Instance, at: Vector3, height: number, rng: Random): Model
	local m = Instance.new("Model")
	m.Name = "ToxicMushroom"
	local cap, lime = Color3.fromRGB(104, 62, 190), Color3.fromRGB(176, 240, 72)
	local base = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(rng:NextNumber(-6, 6)))
	local h = height
	LowPoly.part(m, Vector3.new(h * 0.26, h * 0.62, h * 0.26), base * CFrame.new(0, h * 0.28, 0), {
		color = Color3.fromRGB(214, 190, 186),
		solid = true,
	}).Name =
		"Stem"
	-- cap: a low cone of eight facets with a glowing underside
	local top = (base * CFrame.new(0, h, 0)).Position
	local rim: { Vector3 }, mid: { Vector3 } = {}, {}
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		table.insert(
			rim,
			(base * CFrame.new(math.cos(a) * h * 0.52, h * 0.52, math.sin(a) * h * 0.52)).Position
		)
		table.insert(
			mid,
			(base * CFrame.new(math.cos(a) * h * 0.32, h * 0.83, math.sin(a) * h * 0.32)).Position
		)
	end
	local under = (base * CFrame.new(0, h * 0.6, 0)).Position
	for i = 1, 8 do
		local k = i % 8 + 1
		LowPoly.quad(m, rim[i], rim[k], mid[k], mid[i], { color = cap, vary = 0.1, thick = 0.15 })
		LowPoly.triangle(m, mid[i], mid[k], top, { color = cap, vary = 0.1, thick = 0.15 })
		LowPoly.triangle(m, rim[i], rim[k], under, { color = lime, vary = 0.06, thick = 0.1 })
		if i % 2 == 0 then -- lime spots
			local c = (rim[i] + rim[k] + mid[i] + mid[k]) / 4
			local out = (c - under).Unit
			LowPoly.part(
				m,
				Vector3.new(0.12, h * 0.15, h * 0.15),
				CFrame.lookAt(c + out * 0.1, c + out) * CFrame.Angles(0, math.rad(90), 0),
				{ color = lime },
				Enum.PartType.Cylinder
			)
		end
	end
	m.WorldPivot = CFrame.new(at)
	m.Parent = parent
	return m
end

local function pathDistance(p: Vector3): number
	local best = math.huge
	for _, line in Places.Paths do
		for i = 1, #line - 1 do
			local a, b = flat(line[i]), flat(line[i + 1])
			local ab = b - a
			local t = math.clamp((flat(p) - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
			best = math.min(best, (flat(p) - (a + ab * t)).Magnitude)
		end
	end
	return best
end

local function placeStandIns()
	local rng = Random.new(4711) -- the same spots on every server
	local terrain = RaycastParams.new()
	terrain.FilterType = Enum.RaycastFilterType.Include
	terrain.FilterDescendantsInstances = { Workspace.Terrain }
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	local folder = Instance.new("Folder")
	folder.Name = "ToxicMushrooms"
	folder.Parent = Workspace:FindFirstChild("World") or Workspace
	local area = Config.StandInArea
	local placed: { Vector3 } = {}
	for _ = 1, 900 do
		if #placed >= Config.StandIns then
			break
		end
		local a = math.rad(rng:NextNumber(-area.halfAngle, area.halfAngle))
		local r = math.sqrt(rng:NextNumber(area.minR ^ 2, area.maxR ^ 2))
		local at = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local hit = Workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -500, 0), terrain)
		if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.88 then
			continue
		end
		local away = pathDistance(at)
		-- off the paths, but close enough to them that people meet it
		if away < 11 or away > 70 or flat(at - Places.BossGate).Magnitude < 60 then
			continue
		end
		local free = true
		for _, other in placed do
			free = free and flat(other - at).Magnitude > 45
		end
		local ground = hit.Position
		if not free or #Workspace:GetPartBoundsInRadius(ground + Vector3.new(0, 4.5, 0), 4, overlap) > 0 then
			continue
		end
		table.insert(placed, ground)
		local h = rng:NextNumber(Config.StandInHeight[1], Config.StandInHeight[2])
		local cf = CFrame.new(ground - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		local m = LowPoly.prop("ToxicMushroom", cf, folder, { height = h })
			or plainMushroom(folder, ground, h, rng)
		if #placed % 6 == 0 then
			task.wait()
		end
		LowPoly.light(m, ground + Vector3.new(0, h * 0.45, 0), Color3.fromRGB(176, 240, 72), 10, 0.6)
		m:SetAttribute("NodeId", `toxic{#placed}`)
		CollectionService:AddTag(m, TAG)
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------

local function onStrike(player: Player, pos: Vector3, radius: number)
	for _, m in mushrooms do
		if
			m.ready
			and flat(m.at - pos).Magnitude <= radius + m.radius + Config.StrikeReach
			and pos.Y > m.at.Y - radius - 4
			and pos.Y < m.at.Y + m.height + radius + 4
		then
			trigger(m, player)
		end
	end
end

function Hazards.init()
	Bus.on("strike", function(player, pos, radius)
		if typeof(pos) == "Vector3" then
			onStrike(player, pos, math.clamp(tonumber(radius) or 3, 0, 30))
		end
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		mushrooms[inst] = nil
	end)
end

function Hazards.start()
	task.wait(1) -- the world and its tags first
	if #CollectionService:GetTagged(TAG) == 0 then
		placeStandIns()
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		task.defer(add, inst)
	end)
	-- Running or dashing into one
	local last: { [Player]: Vector3 } = {}
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
	while true do
		local dt = task.wait(BUMP_TICK)
		for _, player in Players:GetPlayers() do
			local _, _, root = Character.getAlive(player)
			if not root then
				last[player] = nil
				continue
			end
			local now = root.Position
			local before = last[player] or now
			last[player] = now
			local step = flat(now - before)
			local speed = step.Magnitude / dt
			if speed < Config.BumpSpeed or speed > 200 then -- slower = harmless, faster = a teleport
				continue
			end
			for _, m in mushrooms do
				if m.ready and math.abs(now.Y - m.at.Y) < 8 then
					local rel = flat(m.at - before)
					local t = math.clamp(rel:Dot(step) / math.max(step:Dot(step), 1e-6), 0, 1)
					if (rel - step * t).Magnitude <= math.min(m.radius, 2.5) + Config.BumpReach then
						trigger(m, player)
					end
				end
			end
		end
	end
end

return Hazards
