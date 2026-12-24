--!strict
-- Shared types of the creature system (agents and what is attached to them).

local Shared = game:GetService("ReplicatedStorage").Shared
local SpeciesDefs = require(Shared.Content.Species)
local Mover = require(script.Parent.Mover)
local Pather = require(script.Parent.Pather)

export type State = "Idle" | "Wander" | "Chase" | "Windup" | "Strike" | "Recover" | "Flee" | "Return" | "Dead"

export type Agent = {
	id: number,
	species: SpeciesDefs.SpeciesDef,
	level: number, -- 1..12, scales HP and attack (Content/SpawnPools); shown as attribute "Level"
	rewardScale: number, -- multiplier for XP and gold that goes with the level
	maxHp: number,
	attack: number, -- the species' attack at this level
	model: Model,
	root: BasePart,
	body: Mover.Body,
	path: Pather.Pather,
	home: Vector3,
	perches: { Vector3 }?,
	state: State,
	hp: number,
	target: Player?,
	nextWander: number,
	ready: { [string]: number },
	nextAttack: number,
	atk: SpeciesDefs.AttackDef?,
	forced: SpeciesDefs.AttackDef?, -- next attack no matter what (the enrage opener)
	hitsLeft: number, -- dashes left in a multi-hit charge
	nextPulse: number,
	phaseEnd: number,
	lockPos: Vector3,
	lockDir: Vector3,
	moveGoal: Vector3, -- where Wander/Flee/Return is heading
	moveSpeed: number,
	giveUpAt: number, -- Wander/Return: stop trying after this time
	lastPos: Vector3,
	struck: { [Player]: boolean },
	engageAt: number,
	safeUntil: number,
	lastHurt: number,
	alerted: boolean,
	fled: boolean,
	enraged: boolean,
	flushBy: Player?,
	flushCount: number,
	flushStart: number,
	flushLast: number,
	stateAt: number,
	radius: number,
	stance: number?, -- a giant: how close to its middle others stand to strike it (default: radius)
	threat: { [Player]: number },
	contributors: { [Player]: number }, -- damage dealt since it last reset, companions included
	slowUntil: number,
	slowMult: number,
	stunImmuneUntil: number,
	nextResist: number,
	poison: { untilT: number, dps: number, nextTick: number, source: Player?, fromCompanion: boolean }?,
	allowed: ((Player) -> boolean)?, -- others are neither targeted nor able to hurt it
	group: any?, -- members of one spawn spot share this and help each other
	brain: boolean, -- false: another system moves it and picks its attacks (bosses); it only takes damage here
	asleep: boolean,
	wakeCheck: number,
	onEnd: ((died: boolean) -> ())?,
}

return {}
