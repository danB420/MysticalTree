--!strict
-- One boss attempt: who is in it, and the tools every boss brain uses (telegraphs, hits, motion, waiting, guard).
-- Bosses move by AlignPosition / AlignOrientation on an unanchored root, so clients see smooth replicated motion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BossDefs = require(Shared.Content.Bosses)
local Config = require(Shared.Config.Boss)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Parent.Character)
local Creatures = require(script.Parent.Parent.Creatures) :: any
local StatusEffects = require(script.Parent.Parent.StatusEffects)
local Arena = require(script.Parent.Arena)

export type Fighter = { player: Player, state: "in" | "dead" | "left", alive: number }
export type Pod = { agent: any, at: Vector3, done: boolean }
export type Fight = {
	id: number,
	def: BossDefs.BossDef,
	arena: Arena.Arena,
	fighters: { [Player]: Fighter },
	size: number, -- fighters at the start: HP and damage scale with it for the whole attempt
	agent: any, -- Creatures agent
	model: Model,
	root: BasePart,
	align: AlignPosition,
	orient: AlignOrientation,
	rootHeight: number,
	maxHp: number,
	phase: number,
	over: boolean,
	startedAt: number, -- os.clock() when the intro ended
	rage: number, -- damage multiplier (party size, enrage)
	ready: { [string]: number },
	lastAttack: string,
	target: Player?,
	targetUntil: number,
	openUntil: number, -- guard is down until
	heart: { meter: number, need: number }?, -- while it calls: damage that breaks the call
	pods: { Pod },
}

local LOW_JUMP = 6 -- a root this high above the floor clears waves and roots
local HIT_GRACE = 0.08 -- the marker on the player's screen starts a moment after ours

local Fight = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
Fight.flat = flat

-- Fighters -------------------------------------------------------------------------------------------------

export type Living = { player: Player, root: BasePart, pos: Vector3 }

function Fight.living(f: Fight): { Living }
	local out: { Living } = {}
	for player, m in f.fighters do
		if m.state == "in" then
			local _, _, root = Character.getAlive(player)
			if root then
				table.insert(out, { player = player, root = root, pos = root.Position })
			end
		end
	end
	return out
end

-- A message for everyone inside the arena: drawn by BossHud (phase) and BossFx (phase "fx").
function Fight.send(f: Fight, ev: { [string]: any })
	ev.t = "boss"
	ev.fight = f.id
	for player, m in f.fighters do
		if m.state == "in" and player.Parent then
			Net.fireClient("GameEvent", player, ev)
		end
	end
end

function Fight.fx(f: Fight, fx: string, ev: { [string]: any })
	ev.phase = "fx"
	ev.fx = fx
	ev.floor = f.arena.floor.Y
	Fight.send(f, ev)
end

-- Time -----------------------------------------------------------------------------------------------------

-- Waits inside a fight. False = the fight ended meanwhile: the caller stops.
function Fight.hold(f: Fight, seconds: number): boolean
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		if f.over then
			return false
		end
		task.wait(math.min(0.05, math.max(0, untilT - os.clock())))
	end
	return not f.over
end

-- Waits out a telegraph.
function Fight.windup(f: Fight, seconds: number): boolean
	return Fight.hold(f, seconds + HIT_GRACE)
end

-- Motion ---------------------------------------------------------------------------------------------------

-- Where it stands, on the floor.
function Fight.feet(f: Fight): Vector3
	local p = f.root.Position
	return Vector3.new(p.X, f.arena.floor.Y, p.Z)
end

function Fight.look(f: Fight): Vector3
	local v = flat(f.root.CFrame.LookVector)
	return if v.Magnitude > 0.05 then v.Unit else Vector3.xAxis
end

function Fight.dirTo(f: Fight, pos: Vector3): Vector3
	local d = flat(pos - f.root.Position)
	return if d.Magnitude > 0.5 then d.Unit else Fight.look(f)
end

-- A floor point pulled back inside the ring the boss may stand in.
function Fight.inside(f: Fight, pos: Vector3, limit: number?): Vector3
	local c = f.arena.floor
	local d = flat(pos - c)
	local r = limit or Config.BossLimit
	if d.Magnitude > r then
		d = d.Unit * r
	end
	return Vector3.new(c.X + d.X, c.Y, c.Z + d.Z)
end

function Fight.face(f: Fight, dir: Vector3)
	f.orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
end

function Fight.moveTo(f: Fight, pos: Vector3, speed: number)
	local at = Fight.inside(f, pos)
	if f.root.Anchored then
		f.root.Anchored = false
	end
	f.align.MaxVelocity = speed
	f.align.Position = at + Vector3.new(0, f.rootHeight, 0)
end

function Fight.stop(f: Fight)
	f.align.Position = Fight.feet(f) + Vector3.new(0, f.rootHeight, 0)
end

-- What the model shows (Controllers/CreatureAnimator): State, Attack = the move, Move = a variant of it that looks
-- different, PhaseSeconds = how long this lasts. A windup ends when the blow lands.
function Fight.pose(f: Fight, state: string, attack: string?, seconds: number?, move: string?)
	if f.over then
		return
	end
	if state == "Windup" and seconds then
		seconds += HIT_GRACE
	end
	f.model:SetAttribute("PhaseSeconds", seconds)
	f.model:SetAttribute("Move", move)
	if f.model:GetAttribute("Attack") ~= attack then
		f.model:SetAttribute("Attack", attack)
	end
	if f.model:GetAttribute("State") ~= state then
		f.model:SetAttribute("State", state)
	end
end

-- Guard ----------------------------------------------------------------------------------------------------

-- Lowers its guard: every hit counts in full for a while.
function Fight.open(f: Fight, seconds: number)
	local untilT = os.clock() + seconds
	if untilT <= f.openUntil then
		return
	end
	f.openUntil = untilT
	f.agent.species.defense = f.def.openDefense
	f.model:SetAttribute("Open", true)
	task.delay(seconds + 0.02, function()
		if os.clock() >= f.openUntil and not f.over then
			f.agent.species.defense = f.def.defense
			f.model:SetAttribute("Open", false)
		end
	end)
end

-- Hits -----------------------------------------------------------------------------------------------------

function Fight.hit(f: Fight, who: Living, atk: BossDefs.BossAttack, from: Vector3, scale: number?)
	if f.over then
		return
	end
	if Character.isDodging(who.player) then
		Character.dodged(who.player)
		return
	end
	Character.damage(who.player, f.def.attack * atk.damage * (scale or 1) * f.rage, f.model)
	if atk.knockback then
		StatusEffects.apply(who.player, "Knockback", 0, atk.knockback, f.model, who.pos - from)
	end
	local st = atk.status
	if st then
		StatusEffects.apply(who.player, st.kind, st.duration, st.magnitude, f.model)
	end
end

-- Companions take their share of area attacks through the hooks of the creature system.
function Fight.companions(f: Fight, atk: BossDefs.BossAttack, centre: Vector3, radius: number)
	local resolve = Creatures.attackResolved :: ((...any) -> ())?
	if resolve then
		resolve(f.agent, {
			id = atk.id,
			name = atk.name,
			kind = "Slam",
			damage = atk.damage,
			minRange = 0,
			range = radius,
			radius = radius,
			windup = atk.windup,
			cooldown = atk.cooldown,
			recover = atk.recover,
			interruptible = false,
		}, nil, centre, radius)
	end
end

-- Hits every fighter the test accepts. low = runs along the ground: a jump clears it.
function Fight.strike(
	f: Fight,
	atk: BossDefs.BossAttack,
	from: Vector3,
	low: boolean,
	test: (Vector3) -> boolean,
	scale: number?
)
	for _, who in Fight.living(f) do
		local jumped = low and who.pos.Y > f.arena.floor.Y + LOW_JUMP
		if not jumped and test(who.pos) then
			Fight.hit(f, who, atk, from, scale)
		end
	end
end

function Fight.isLow(f: Fight, pos: Vector3): boolean
	return pos.Y <= f.arena.floor.Y + LOW_JUMP
end

-- Horizontal distance from p to the segment a-b.
function Fight.segment(p: Vector3, a: Vector3, b: Vector3): number
	local from, along: Vector3 = flat(p - a), flat(b - a)
	local len2 = along:Dot(along)
	local t = if len2 > 1e-6 then math.clamp(from:Dot(along) / len2, 0, 1) else 0
	return (from - along * t).Magnitude
end

return Fight
