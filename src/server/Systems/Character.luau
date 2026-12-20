--!strict
-- Spawning, HP, damage to players, death/respawn and out-of-combat regen.
-- Characters load only when the profile is loaded AND Player.Presence is Connected.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage.Shared
local PlayerConfig = require(Shared.Config.Player)
local CombatConfig = require(Shared.Config.Combat)
local Net = require(Shared.Net.Net)
local Stats = require(Shared.Logic.Stats)
local PlayerData = require(script.Parent.PlayerData)
local Weapons = require(script.Parent.Weapons)

local Character = {}

local lastCombatAt: { [Player]: number } = {}

-- Movement sanity check. Characters are client-owned (Workspace.AuthorityMode = Automatic, dan 2026-12-20:
-- server authority made walking lag on live servers), so the server checks every half second that nobody
-- moves faster than sprint allows and puts them back if they do. Server moves and dashes open a short window.
local MOVE_CHECK = 0.5
local SPRINT_ALLOWANCE = 2.2 -- times WalkSpeed (sprint plus slack)
local MOVE_SLACK = 8 -- studs, for jitter and slopes
local BUDGET_SECONDS = 3 -- distance budget saved up while standing or while updates are late
-- A token bucket: legal speed fills the budget, movement spends it. A burst of late position updates
-- (network hiccup) that catches up at a legal average speed is therefore not snapped back.
type MoveTrack = { root: BasePart, last: Vector3, lastT: number, budget: number, freeUntil: number }
local moveTrack: { [Player]: MoveTrack } = {}

-- Dash (dan 2026-12-20): the client dashes at once (it owns its character); the server checks the cooldown,
-- opens the movement check and gives a short dodge window, and shows the dash to everyone else.
local lastDash: { [Player]: number } = {}
local dodgeUntil: { [Player]: number } = {}

function Character.isDodging(player: Player): boolean
	return os.clock() < (dodgeUntil[player] or 0)
end

-- A hit that the dash dodged: no damage, no status, a "Dodged" pop for everyone.
function Character.dodged(player: Player)
	local char = player.Character
	if char then
		Net.fireAll("CombatEvent", { t = "dodge", target = char })
	end
end

-- Lets a player move freely for a moment: server teleports, dashes, knockback.
function Character.allowMove(player: Player, seconds: number)
	local t = moveTrack[player]
	if t then
		t.freeUntil = math.max(t.freeUntil, os.clock() + seconds)
	end
end

local function checkMovement()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 then
			moveTrack[player] = nil
			continue
		end
		local t = moveTrack[player]
		if not t or t.root ~= root then
			moveTrack[player] =
				{ root = root, last = root.Position, lastT = now, budget = 0, freeUntil = now + 2 }
			continue
		end
		local pos = root.Position
		local moved = Vector3.new(pos.X - t.last.X, 0, pos.Z - t.last.Z).Magnitude
		local rate = math.max(hum.WalkSpeed, 16) * SPRINT_ALLOWANCE
		local cap = rate * BUDGET_SECONDS + MOVE_SLACK
		t.budget = math.min(cap, t.budget + rate * (now - t.lastT))
		t.lastT = now
		if now <= t.freeUntil then
			t.budget = cap
			t.last = pos
		elseif moved > t.budget + MOVE_SLACK then
			root.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(CFrame.new(t.last) * root.CFrame.Rotation)
			t.budget = 0
		else
			t.budget = math.max(0, t.budget - moved)
			t.last = pos
		end
	end
end

function Character.markCombat(player: Player)
	lastCombatAt[player] = os.clock()
end

function Character.inCombat(player: Player): boolean
	local t = lastCombatAt[player]
	return t ~= nil and os.clock() - t < PlayerConfig.CombatExitSeconds
end

function Character.getAlive(player: Player): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.Health <= 0 then
		return nil
	end
	return char, hum, root
end

-- Incoming-damage modifiers (block, dodge i-frames, shields, Defense). Each returns the new amount.
export type DamageHook = (player: Player, amount: number, source: Instance?) -> number
local hooks: { DamageHook } = {}
function Character.addDamageHook(fn: DamageHook)
	table.insert(hooks, fn)
end

-- Server-only damage entry point for anything that hurts a player.
function Character.damage(player: Player, raw: number, source: Instance?)
	local char, hum = Character.getAlive(player)
	if not char or not hum then
		return
	end
	for _, fn in hooks do
		raw = fn(player, raw, source)
		if raw <= 0 then
			Net.fireAll("CombatEvent", { t = "hit", target = char, amount = 0, source = source })
			return
		end
	end
	local amount = math.max(1, math.floor(raw + 0.5))
	hum.Health = math.max(0, hum.Health - amount)
	Character.markCombat(player)
	Net.fireAll("CombatEvent", { t = "hit", target = char, amount = amount, source = source })
end

-- Max HP and base move speed from the player's allocated stats.
function Character.applyStats(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local data = PlayerData.get(player)
	if not char or not hum or not data then
		return
	end
	local d = Stats.derive(data.player.stats, CombatConfig.PlayerBaseHP)
	local ratio = if hum.MaxHealth > 0 then hum.Health / hum.MaxHealth else 1
	hum.MaxHealth = d.maxHp
	hum.Health = math.min(d.maxHp, d.maxHp * ratio)
	char:SetAttribute("BaseWalk", 16 * d.speedMult)
	char:SetAttribute("MoveSpeed", 16 * d.speedMult) -- what the client builds sprint on (Movement)
	hum.WalkSpeed = 16 * d.speedMult
end

local function spawnCharacter(player: Player)
	if player.Parent ~= Players then
		return
	end
	local ok, err = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok then
		warn(`[Character] spawn failed for {player.UserId}: {err}`)
	end
end

-- Roblox's Character Controller Library adds object-interaction abilities (Grab, Throw, Trigger, ...)
-- bound to E / LMB / Q / F / G. They clash with our weapon controls and make the character walk off
-- to reach objects (dan 2026-12-19: "my player walks by himself"), so they are removed on spawn.
local CCL_REMOVE = {
	"PlanGrab",
	"Grab",
	"Reaching",
	"Hold",
	"Holding",
	"Throw",
	"Manipulate",
	"OrientHeld",
	"PositionHeld",
	"TriggerHeld",
}

local function stripInteractAbilities(char: Model)
	task.spawn(function()
		local deadline = os.clock() + 10
		local folder: Instance? = nil
		while char.Parent and os.clock() < deadline do
			local actor = char:FindFirstChild("AbilityManagerActor")
			folder = (actor and actor:FindFirstChild("Abilities")) or char:FindFirstChild("Abilities")
			if folder and folder:FindFirstChild("Grab") then
				break
			end
			task.wait(0.1)
		end
		if folder then
			for _, name in CCL_REMOVE do
				local ability = folder:FindFirstChild(name)
				if ability then
					ability:Destroy()
				end
			end
		end
	end)
end

local function onCharacterAdded(player: Player, char: Model)
	stripInteractAbilities(char)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	Character.applyStats(player)
	hum.Health = hum.MaxHealth
	hum.BreakJointsOnDeath = false
	Weapons.equip(player, char)
	hum.Died:Once(function()
		task.wait(PlayerConfig.RespawnDelaySeconds)
		if player.Parent == Players and player.Character == char then
			spawnCharacter(player)
		end
	end)
end

local function whenConnected(player: Player, fn: () -> ())
	if player.Presence == Enum.PlayerPresence.Connected then
		fn()
		return
	end
	local conn: RBXScriptConnection
	conn = player:GetPropertyChangedSignal("Presence"):Connect(function()
		if player.Presence == Enum.PlayerPresence.Connected then
			conn:Disconnect()
			fn()
		end
	end)
end

local function onDash(player: Player, dir: Vector3)
	local char, _, root = Character.getAlive(player)
	if not char or not root or char:GetAttribute("Stunned") then
		return
	end
	local cfg = PlayerConfig.Dash
	local now = os.clock()
	if now - (lastDash[player] or -math.huge) < cfg.cooldown * 0.85 then -- some slack for network jitter
		return
	end
	lastDash[player] = now
	Character.allowMove(player, cfg.duration + 0.8)
	dodgeUntil[player] = now + cfg.iframes
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.fireClient("CombatEvent", other, { t = "dashfx", target = char, dir = flatDir })
		end
	end
end

function Character.init()
	Net.on("Dash", function(dir)
		return Net.isFiniteVector3(dir) and dir.Magnitude > 0.5 and dir.Magnitude < 1.5
	end, onDash)
	Players.CharacterAutoLoads = false
	-- Replace the default regen script: regen is out-of-combat only (below).
	local scripts = StarterPlayer:FindFirstChildOfClass("StarterCharacterScripts")
	if scripts and not scripts:FindFirstChild("Health") then
		local stub = Instance.new("Script")
		stub.Name = "Health"
		stub.Disabled = true
		stub.Parent = scripts
	end
end

function Character.start()
	PlayerData.Loaded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			onCharacterAdded(player, char)
		end)
		whenConnected(player, function()
			spawnCharacter(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCombatAt[player] = nil
		moveTrack[player] = nil
		lastDash[player] = nil
		dodgeUntil[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(MOVE_CHECK)
			checkMovement()
		end
	end)
	-- Out-of-combat regen.
	while true do
		task.wait(CombatConfig.RegenTickSeconds)
		for _, player in Players:GetPlayers() do
			local _, hum = Character.getAlive(player)
			if hum and hum.Health < hum.MaxHealth and not Character.inCombat(player) then
				local add = hum.MaxHealth
					* CombatConfig.OutOfCombatRegenPerSecond
					* CombatConfig.RegenTickSeconds
				hum.Health = math.min(hum.MaxHealth, hum.Health + add)
			end
		end
	end
end

return Character
