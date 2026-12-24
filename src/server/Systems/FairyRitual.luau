--!strict
-- Fairy dance at Lotus Lake: once per night light circles open on the shore (World.EnchantedForest.RitualSpots).
-- A player standing in a circle when it closes gains trust; TrustNeeded circles earn one Soul Seed per night.
-- State for clients: workspace attributes RitualStart (server time, 0 = no dance), one part per open circle in
-- World.RitualCircles, and SeedEvent messages "ritual" (progress).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.FairyRitual)
local DayCycle = require(Shared.Logic.DayCycle)
local Net = require(Shared.Net.Net)
local PlayerData = require(script.Parent.PlayerData)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Seeds = require(script.Parent.Seeds)

local FairyRitual = {}

local rng = Random.new()
local trust: { [Player]: number } = {}

local function spots(): { BasePart }
	local world = workspace:FindFirstChild("World")
	local forest = world and world:FindFirstChild("EnchantedForest")
	local folder = forest and forest:FindFirstChild("RitualSpots")
	local out = {}
	if folder then
		for _, p in folder:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(out, p)
			end
		end
	end
	return out
end

local function close(circle: BasePart)
	local pos = circle.Position
	circle:Destroy()
	for _, player in Players:GetPlayers() do
		local _, _, root = Character.getAlive(player)
		if root then
			local d = root.Position - pos
			if Vector3.new(d.X, 0, d.Z).Magnitude <= Config.CircleRadius + 1 and math.abs(d.Y) < 14 then
				local n = (trust[player] or 0) + 1
				trust[player] = n
				if n <= Config.TrustNeeded then
					Net.fireClient(
						"SeedEvent",
						player,
						{ t = "ritual", count = n, needed = Config.TrustNeeded }
					)
				end
				if n == Config.TrustNeeded then
					local gifts = Config.GiftSpecies
					Seeds.gift(
						player,
						gifts[rng:NextInteger(1, #gifts)],
						root.Position + root.CFrame.LookVector * 5
					)
					Bus.fire("ritual", player)
					Net.fireClient("GameEvent", player, {
						t = "announce",
						title = "Trusted by the Fairies",
						text = "They leave a Soul Seed at your feet, still warm with light.",
						kind = "event",
						seconds = 6,
					})
				end
			end
		end
	end
end

local function dance(folder: Folder)
	local all = spots()
	if #all == 0 then
		return
	end
	table.clear(trust)
	local started = workspace:GetServerTimeNow()
	workspace:SetAttribute("RitualStart", started)
	Net.fireAll("SeedEvent", { t = "ritualstart" })
	Net.fireAll("GameEvent", {
		t = "announce",
		title = "The Fairy Dance",
		text = "The fairies are dancing over Lotus Lake. Join them in the circles of light.",
		kind = "event",
		seconds = 6,
	})
	local last = 0
	while workspace:GetServerTimeNow() - started < Config.Seconds do
		if select(1, DayCycle.now()) ~= "Night" then
			break
		end
		local open: { BasePart } = {}
		for _ = 1, Config.CirclesAtOnce do
			local i = rng:NextInteger(1, #all)
			if i ~= last then
				last = i
				local c = Instance.new("Part")
				c.Name = "RitualCircle"
				c.Shape = Enum.PartType.Cylinder
				c.Size = Vector3.new(0.2, Config.CircleRadius * 2, Config.CircleRadius * 2)
				c.CFrame = all[i].CFrame * CFrame.Angles(0, 0, math.rad(90))
				c.Transparency = 1
				c.Anchored = true
				c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
				c:SetAttribute("Closes", workspace:GetServerTimeNow() + Config.CircleSeconds)
				c.Parent = folder
				table.insert(open, c)
			end
		end
		task.wait(Config.CircleSeconds)
		for _, c in open do
			close(c)
		end
		task.wait(Config.CircleGap)
	end
	folder:ClearAllChildren()
	workspace:SetAttribute("RitualStart", 0)
end

function FairyRitual.init()
	workspace:SetAttribute("RitualStart", 0)
	local function forget(player: Player)
		trust[player] = nil
	end
	Players.PlayerRemoving:Connect(forget)
	PlayerData.Reset:Connect(forget)
end

function FairyRitual.start()
	local folder = Instance.new("Folder")
	folder.Name = "RitualCircles"
	folder.Parent = workspace:FindFirstChild("World") or workspace
	while true do
		task.wait(1)
		local phase, t = DayCycle.now()
		if
			phase == "Night"
			and (t >= Config.StartAfterNight or workspace:GetAttribute("ForcePhase") == "Night")
		then
			dance(folder)
			repeat -- once per night
				task.wait(1)
			until select(1, DayCycle.now()) ~= "Night"
		end
	end
end

return FairyRitual
