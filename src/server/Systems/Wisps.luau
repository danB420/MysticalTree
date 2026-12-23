--!strict
-- Spirit Wisps: a Summoner whose team is empty (nothing hatched yet, or everyone is down) is never helpless. Two
-- small spirits follow, attack the Skull Mark target first, then anything attacking the player. Rally speeds them
-- up; Power scales their damage. They leave the moment a real companion stands beside the Summoner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local Damage = require(Shared.Logic.Damage)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local Combat = require(script.Parent.Combat)
local Companions = require(script.Parent.Companions)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)

local COUNT = 2
local DAMAGE = 10
local ATTACKS_PER_SECOND = 1.25
local ASSIST_RADIUS = 45
local LEASH = 70
local SPEED = 40
local COLOR = Color3.fromRGB(140, 255, 200)

type Wisp = { part: BasePart, nextAttack: number, phase: number }

local Wisps = {}
local owned: { [Player]: { Wisp } } = {}
local folder: Folder

local function needsWisps(player: Player): boolean
	local data = PlayerData.get(player)
	return data ~= nil and data.player.class == "Summoner" and Companions.activeCount(player) == 0
end

local function make(i: number): Wisp
	local p = Instance.new("Part")
	p.Name = "SpiritWisp"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.9, 0.9, 0.9)
	p.Material = Enum.Material.SmoothPlastic -- Neon blooms white at night (dan: subtle glow)
	p.Color = COLOR
	p.Transparency = 0.2
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = 8
	light.Brightness = 0.5
	light.Parent = p
	-- a soft trail of light, so they read as spirits and not as balls
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.4, 0), Vector3.new(0, -0.4, 0)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(COLOR)
	trail.Transparency = NumberSequence.new(0.4, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.35
	trail.LightEmission = 0.4
	trail.FaceCamera = true
	trail.Parent = p
	p.Parent = folder
	return { part = p, nextAttack = 0, phase = i * math.pi }
end

local function clear(player: Player)
	local list = owned[player]
	if list then
		for _, w in list do
			w.part:Destroy()
		end
	end
	owned[player] = nil
end

-- The creature the wisps should fight: the mark, else the nearest creature attacking the player.
local function pickTarget(player: Player, root: BasePart): Creatures.Agent?
	local mark = Combat.getMark(player)
	if mark and (mark.root.Position - root.Position).Magnitude <= LEASH then
		return mark
	end
	local best, bestD = nil, ASSIST_RADIUS
	for _, a in Creatures.query(root.Position, ASSIST_RADIUS) do
		local d = (a.root.Position - root.Position).Magnitude
		if a.target == player and d < bestD then
			best, bestD = a, d
		end
	end
	return best
end

local function step(dt: number)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local _, _, root = Character.getAlive(player)
		if not root or not needsWisps(player) then
			clear(player)
			continue
		end
		local list = owned[player]
		if not list then
			list = {}
			for i = 1, COUNT do
				table.insert(list, make(i))
			end
			owned[player] = list
		end
		local target = pickTarget(player, root)
		local data = PlayerData.get(player)
		local power = if data then Stats.derive(data.player.stats, CombatConfig.PlayerBaseHP).powerMult else 1
		local rate = ATTACKS_PER_SECOND * (1 + Combat.rallyBonus(player))
		for _, w in list do
			w.phase += dt * 2.2
			local goal
			if target then
				goal = target.root.Position + Vector3.new(math.cos(w.phase) * 4, 2.5, math.sin(w.phase) * 4)
			else
				goal = root.Position
					+ Vector3.new(
						math.cos(w.phase) * 3,
						3 + math.sin(w.phase * 1.7) * 0.4,
						math.sin(w.phase) * 3
					)
			end
			local pos = w.part.Position
			local delta = goal - pos
			local stepLen = math.min(delta.Magnitude, SPEED * dt)
			if (pos - root.Position).Magnitude > LEASH * 1.5 then
				pos = goal -- fell far behind (teleport, respawn): snap back
			elseif delta.Magnitude > 1e-3 then
				pos += delta.Unit * stepLen
			end
			w.part.CFrame = CFrame.new(pos)
			if target and now >= w.nextAttack and (target.root.Position - pos).Magnitude <= 8 then
				w.nextAttack = now + 1 / rate
				local dmg = Damage.mitigate(DAMAGE * power, target.species.defense, CombatConfig.DefenseK)
				local applied = Creatures.applyDamage(target, dmg, player, true)
				if applied > 0 then
					Character.markCombat(player)
					Net.fireAll("CombatEvent", { t = "hit", target = target.model, amount = applied })
					Net.fireAll(
						"CombatEvent",
						{ t = "wispzap", from = pos, to = target.root.Position, target = target.model }
					)
				end
			end
		end
	end
end

function Wisps.init()
	folder = Instance.new("Folder")
	folder.Name = "SpiritWisps"
	folder.Parent = Workspace
end

function Wisps.start()
	Players.PlayerRemoving:Connect(clear)
	PlayerData.Reset:Connect(clear)
	RunService.Heartbeat:Connect(step)
end

return Wisps
