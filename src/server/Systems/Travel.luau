--!strict
-- Fast travel between the Home Tree and the Enchanted Forest, safe arrivals for every teleport, and the 30-minute
-- idle kick. Travel starts only from a travel station (the Wayfinder in the hub, the return stone at the forest
-- edge): deep in the forest there is none, so carrying seeds home stays a walk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local PlayerConfig = require(Shared.Config.Player)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local PlayerData = require(script.Parent.PlayerData)
local Stations = require(script.Parent.Stations)
local Wallet = require(script.Parent.Wallet)

local PANEL = "travel"
local IDLE_CHECK_SECONDS = 15
local IDLE_WARNING_SECONDS = 60
local MOVED_STUDS = 1.5
local STREAM_TIMEOUT = 6

local Travel = {}

local busy: { [Player]: boolean } = {}

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Safe ground ----------------------------------------------------------------------------------------------

-- Things a ground ray must look through: people and creatures.
local function livingThings(): { Instance }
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
	return skip
end

export type GroundOptions = {
	clear: number, -- studs without solid parts around the spot
	search: number, -- how far from the wanted point to look
	terrainOnly: boolean?, -- never on top of a rock, root or log
	minNormalY: number?, -- how level it must be
	from: number?, -- ray start above y = 0
}

-- Dry, level, open ground at or near a point; nil when there is none within the search distance.
function Travel.findGround(at: Vector3, o: GroundOptions): Vector3?
	local skip = livingThings()
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	ray.FilterDescendantsInstances = skip
	local near = OverlapParams.new()
	near.FilterDescendantsInstances = skip
	near.RespectCanCollide = true
	local level = o.minNormalY or 0.8
	local step = math.max(3, o.search / 8)
	for ring = 0, math.floor(o.search / step) do
		local n = if ring == 0 then 1 else 6 + ring * 2
		for k = 1, n do
			local a = k / n * math.pi * 2 + ring
			local x, z = at.X + math.cos(a) * ring * step, at.Z + math.sin(a) * ring * step
			local hit = Workspace:Raycast(
				Vector3.new(x, o.from or 300, z),
				Vector3.new(0, -(o.from or 300) - 200, 0),
				ray
			)
			if
				hit
				and hit.Material ~= Enum.Material.Water
				and hit.Normal.Y >= level
				and (not o.terrainOnly or hit.Instance:IsA("Terrain"))
			then
				local open = true
				for _, p in
					Workspace:GetPartBoundsInRadius(
						hit.Position + Vector3.new(0, o.clear + 1, 0),
						o.clear,
						near
					)
				do
					if not p:IsA("Terrain") then
						open = false
						break
					end
				end
				if open then
					return hit.Position
				end
			end
		end
	end
	return nil
end

-- Teleports ------------------------------------------------------------------------------------------------

-- Moves a living player to a spot on the ground, once the area has streamed in. confirm runs last, in the same
-- step as the move (still allowed? pay now?). Yields. Returns whether the player was moved.
function Travel.teleport(player: Player, ground: Vector3, face: Vector3, confirm: (() -> boolean)?): boolean
	if busy[player] then
		return false
	end
	busy[player] = true
	pcall(function()
		player:RequestStreamAroundAsync(ground, STREAM_TIMEOUT)
	end)
	busy[player] = nil
	local char, hum, root = Character.getAlive(player)
	if player.Parent ~= Players or not char or not hum or not root then
		return false
	end
	if confirm and not confirm() then
		return false
	end
	hum.Sit = false
	local stand = ground + Vector3.new(0, hum.HipHeight + root.Size.Y / 2 + 0.6, 0)
	local dir = flat(face - ground)
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(CFrame.lookAt(stand, stand + (if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis)))
	return true
end

function Travel.request(player: Player, placeId: string)
	local place: EconomyConfig.TravelPlace? = nil
	for _, p in EconomyConfig.TravelPlaces do
		if p.id == placeId then
			place = p
		end
	end
	local data = PlayerData.get(player)
	if not place or not data or busy[player] or not Stations.near(player, PANEL) then
		return
	end
	local to = place
	if to.needsDiscovery and not data.progress.discovered[to.id] then
		toast(player, "You haven't found that place yet.")
		return
	end
	if Character.inCombat(player) then
		toast(player, "You can't travel while fighting.")
		return
	end
	if Wallet.get(player, "gold") < to.cost then
		toast(player, "Not enough gold for that journey.")
		return
	end
	local inForest = to.id ~= "hub"
	local ground = Travel.findGround(to.at, {
		clear = EconomyConfig.TravelArriveClear / 2,
		search = 36,
		terrainOnly = inForest,
		from = if inForest then 300 else 60,
	})
	if not ground then
		toast(player, "The way there is closed right now.")
		warn(`[Travel] no safe ground near {to.id}`)
		return
	end
	local spot = ground
	task.spawn(function()
		Travel.teleport(player, spot, to.face, function()
			return not Character.inCombat(player)
				and Stations.near(player, PANEL)
				and Wallet.spend(player, "gold", to.cost)
		end)
	end)
end

-- The return stone at the forest edge ------------------------------------------------------------------------

local function ensureReturnStone()
	local at = EconomyConfig.ReturnStoneAt
	for _, s in CollectionService:GetTagged("Station") do
		if
			s:IsA("BasePart")
			and s:GetAttribute("Panel") == PANEL
			and flat(s.Position - at).Magnitude < 60
		then
			return -- the world has its own
		end
	end
	-- beside the path, not on it
	local ground = Travel.findGround(
		at + Vector3.new(0, 0, 11),
		{ clear = 2.5, search = 20, terrainOnly = true }
	) or at
	local model = Instance.new("Model")
	model.Name = "ReturnStone"
	local kit = ServerStorage:FindFirstChild("HubKit")
	local art = kit and (kit:FindFirstChild("ReturnStone") or kit:FindFirstChild("RuneStone"))
	local body = Instance.new("Part")
	body.Name = "Stone"
	body.Anchored = true
	body.Material = Enum.Material.Slate
	body.Color = Color3.fromRGB(104, 108, 112)
	body.Size = Vector3.new(3, 8, 1.8)
	body.CFrame = CFrame.lookAt(ground, Vector3.new(0, ground.Y, 0))
		* CFrame.new(0, 3.4, 0)
		* CFrame.Angles(math.rad(3), 0, math.rad(-4))
	body:SetAttribute("Panel", PANEL)
	body:SetAttribute("Prompt", "Touch the return stone")
	body:SetAttribute("Label", "Return Stone")
	body.Parent = model
	if art and art:IsA("Model") then
		local copy = art:Clone()
		copy:PivotTo(CFrame.lookAt(ground, Vector3.new(0, ground.Y, 0)))
		copy.Parent = model
		body.Transparency = 1
	else
		model:SetAttribute("PLACEHOLDER", true)
		local cap = Instance.new("WedgePart")
		cap.Name = "Cap"
		cap.Anchored = true
		cap.Material = body.Material
		cap.Color = body.Color
		cap.Size = Vector3.new(3, 1.8, 1.8)
		cap.CFrame = body.CFrame * CFrame.new(0, 4.9, 0)
		cap.Parent = model
		local moss = Instance.new("Part")
		moss.Name = "Moss"
		moss.Anchored = true
		moss.CanCollide = false
		moss.Material = Enum.Material.Grass
		moss.Color = Color3.fromRGB(92, 124, 70)
		moss.Size = Vector3.new(3.7, 1, 2.6)
		moss.CFrame = body.CFrame * CFrame.new(0, -3.5, 0)
		moss.Parent = model
		local rune = Instance.new("Part")
		rune.Name = "Rune"
		rune.Anchored = true
		rune.CanCollide = false
		rune.Material = Enum.Material.SmoothPlastic
		rune.Color = Color3.fromRGB(150, 232, 214)
		rune.Size = Vector3.new(0.9, 0.9, 0.12)
		rune.CFrame = body.CFrame * CFrame.new(0, 1.4, -0.9) * CFrame.Angles(0, 0, math.rad(45))
		rune.Parent = model
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 232, 214)
	light.Range = 14
	light.Brightness = 0.7
	light.Parent = body
	model.PrimaryPart = body
	model.Parent = Workspace:FindFirstChild("World") or Workspace
	CollectionService:AddTag(body, "Station")
end

-- Idle kick ------------------------------------------------------------------------------------------------
-- Active = moved, or used any remote. Nobody loses anything: the profile saves on leave, the grove keeps earning.

local lastActive: { [Player]: number } = {}
local lastSpot: { [Player]: Vector3 } = {}
local warned: { [Player]: boolean } = {}

local function active(player: Player)
	lastActive[player] = os.clock()
	warned[player] = nil
end

local function watchIdle()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	for _, r in remotes:GetChildren() do
		if r:IsA("RemoteEvent") then
			r.OnServerEvent:Connect(active)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastActive[player] = nil
		lastSpot[player] = nil
		warned[player] = nil
		busy[player] = nil
	end)
	while true do
		task.wait(IDLE_CHECK_SECONDS)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local spot = lastSpot[player]
				if not spot or (root.Position - spot).Magnitude > MOVED_STUDS then
					lastSpot[player] = root.Position
					active(player)
				end
			end
			local idle = now - (lastActive[player] or now)
			lastActive[player] = lastActive[player] or now
			if idle >= PlayerConfig.IdleKickSeconds then
				player:Kick("You rested for 30 minutes, so your place was freed. Your progress is saved.")
			elseif idle >= PlayerConfig.IdleKickSeconds - IDLE_WARNING_SECONDS and not warned[player] then
				warned[player] = true
				toast(player, "Still there? Move within a minute to stay.")
			end
		end
	end
end

function Travel.start()
	ensureReturnStone()
	watchIdle()
end

return Travel
