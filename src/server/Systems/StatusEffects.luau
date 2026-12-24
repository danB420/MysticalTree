--!strict
-- What fights do to players: Stun, Slow, Knockback, Poison (GDD §9), and Haste, which a companion gives.
-- Rules: reapplying refreshes the duration instead of stacking; the strongest slow wins; after a stun
-- ends the player is immune to stuns for a short window, and pushes can't follow each other instantly, so CC
-- can never chain permanently. (Effects on creatures: Creatures.applyStatus.)
-- Server-only. Clients learn about effects through CombatEvent { t = "status" } and character attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local PlayerData = require(script.Parent.PlayerData)
local Character = require(script.Parent.Character)

local BASE_WALK = 16
local BASE_JUMP = 7.2
local STUN_IMMUNITY_SECONDS = 2.5
local MAX_STUN_SECONDS = 2
local MAX_SLOW = 0.6
local MAX_HASTE = 0.5
local POISON_TICK = 0.5
local KNOCKBACK_GAP = 0.6 -- one push at a time: a group can't juggle a player

export type Kind = "Stun" | "Slow" | "Knockback" | "Poison" | "Haste"

type Effect = { untilT: number, magnitude: number, source: Instance? }
type State = {
	stun: Effect?,
	slow: Effect?,
	poison: Effect?,
	haste: Effect?,
	stunImmuneUntil: number,
	nextPoisonTick: number,
	pushedUntil: number,
}

local StatusEffects = {}

local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = {
			stun = nil,
			slow = nil,
			poison = nil,
			haste = nil,
			stunImmuneUntil = 0,
			nextPoisonTick = 0,
			pushedUntil = 0,
		}
		states[player] = s
	end
	return s
end

local function refreshMovement(player: Player)
	local char, hum = Character.getAlive(player)
	if not char or not hum then
		return
	end
	local s = stateOf(player)
	local baseWalk = (char:GetAttribute("BaseWalk") :: number?) or BASE_WALK
	if s.stun then
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
	else
		local slow = if s.slow then s.slow.magnitude else 0
		local haste = if s.haste then s.haste.magnitude else 0
		hum.WalkSpeed = baseWalk * (1 - slow) * (1 + haste)
		hum.JumpHeight = BASE_JUMP
	end
	-- the client owns its character and sets WalkSpeed itself (sprint): this is the speed it builds on
	char:SetAttribute("MoveSpeed", hum.WalkSpeed)
	char:SetAttribute("Stunned", s.stun ~= nil)
	char:SetAttribute("Slowed", s.slow ~= nil)
	char:SetAttribute("Poisoned", s.poison ~= nil)
end

local function announce(player: Player, kind: Kind, duration: number)
	local char = player.Character
	if char then
		Net.fireAll("CombatEvent", { t = "status", target = char, kind = kind, duration = duration })
	end
end

-- Applies an effect. Returns false when it was resisted (stun immunity, dead player).
-- dir (Knockback): direction to push, horizontal; magnitude = push speed in studs/s.
function StatusEffects.apply(
	player: Player,
	kind: Kind,
	duration: number,
	magnitude: number,
	source: Instance?,
	dir: Vector3?
): boolean
	local _, _, root = Character.getAlive(player)
	if not root then
		return false
	end
	local now = os.clock()
	local s = stateOf(player)
	if kind == "Stun" then
		if now < s.stunImmuneUntil then
			return false
		end
		local d = math.min(duration, MAX_STUN_SECONDS)
		-- refresh, never extend past a fresh full stun
		s.stun = {
			untilT = math.max(if s.stun then s.stun.untilT else 0, now + d),
			magnitude = 0,
			source = source,
		}
		announce(player, kind, d)
	elseif kind == "Slow" then
		local m = math.clamp(magnitude, 0, MAX_SLOW)
		local cur = s.slow
		if cur and cur.untilT > now and cur.magnitude > m then
			cur.untilT = math.max(cur.untilT, now + duration)
		else
			s.slow = { untilT = now + duration, magnitude = m, source = source }
		end
		announce(player, kind, duration)
	elseif kind == "Poison" then
		local cur = s.poison
		if not cur then
			s.nextPoisonTick = now + POISON_TICK
		end
		s.poison = {
			untilT = now + duration,
			magnitude = math.max(magnitude, if cur then cur.magnitude else 0),
			source = source,
		}
		announce(player, kind, duration)
	elseif kind == "Haste" then
		s.haste =
			{ untilT = now + duration, magnitude = math.clamp(magnitude, 0, MAX_HASTE), source = source }
		announce(player, kind, duration)
	elseif kind == "Knockback" then
		local flat = if dir then Vector3.new(dir.X, 0, dir.Z) else Vector3.zero
		if flat.Magnitude < 1e-3 or now < s.pushedUntil then
			return false
		end
		s.pushedUntil = now + KNOCKBACK_GAP
		-- a small hop keeps the humanoid airborne so ground friction does not eat the push. The client owns
		-- its character (AuthorityMode Automatic), so the owning client applies it (CombatClient "push").
		local vel = flat.Unit * magnitude + Vector3.new(0, math.max(18, magnitude * 0.45), 0)
		Net.fireClient("CombatEvent", player, { t = "push", vel = vel })
		announce(player, kind, 0.4)
		return true
	end
	refreshMovement(player)
	return true
end

function StatusEffects.isStunned(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.stun ~= nil and s.stun.untilT > os.clock()
end

function StatusEffects.clear(player: Player)
	states[player] = nil
	refreshMovement(player)
end

function StatusEffects.start()
	PlayerData.Reset:Connect(StatusEffects.clear)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			states[player] = nil
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			states[player] = nil
		end)
	end
	while true do
		task.wait(0.1)
		local now = os.clock()
		for player, s in states do
			local changed = false
			local stun = s.stun
			if stun and now >= stun.untilT then
				s.stun = nil
				s.stunImmuneUntil = now + STUN_IMMUNITY_SECONDS
				changed = true
			end
			local slow = s.slow
			if slow and now >= slow.untilT then
				s.slow = nil
				changed = true
			end
			local haste = s.haste
			if haste and now >= haste.untilT then
				s.haste = nil
				changed = true
			end
			local poison = s.poison
			if poison then
				if now >= s.nextPoisonTick then
					s.nextPoisonTick += POISON_TICK
					Character.damage(player, poison.magnitude * POISON_TICK, poison.source)
				end
				if now >= poison.untilT then
					s.poison = nil
					changed = true
				end
			end
			if changed then
				refreshMovement(player)
			end
		end
	end
end

return StatusEffects
