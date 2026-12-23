--!strict
-- Subtle footsteps (dan 2026-12-20) for every character: one whenever the animation puts a foot down, or each
-- STRIDE studs where no animation runs. Soft leaf-litter steps on terrain, harder taps on stone, wood and
-- plastic parts. Other players' steps are positional and quieter. Silent while the steps atlas id is 0.
-- Each character keeps one preloaded Sound per clip on its root (no new instance or asset load per step).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundPack = require(ReplicatedStorage.Shared.Config.SoundPack)
local WeaponAnim = require(script.Parent.WeaponAnim)

local STRIDE = 6 -- studs per step
local OWN_VOLUME = 0.09
local OTHER_VOLUME = 0.06
local HEAR_RADIUS = 90

local HARD: { [Enum.Material]: boolean } = {
	[Enum.Material.Rock] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Basalt] = true,
	[Enum.Material.Cobblestone] = true,
	[Enum.Material.Concrete] = true,
	[Enum.Material.Pavement] = true,
	[Enum.Material.Brick] = true,
	[Enum.Material.Granite] = true,
	[Enum.Material.Marble] = true,
	[Enum.Material.Wood] = true,
	[Enum.Material.WoodPlanks] = true,
	[Enum.Material.SmoothPlastic] = true,
	[Enum.Material.Plastic] = true,
}

local GRASS =
	{ "step_grass_1", "step_grass_2", "step_grass_3", "step_grass_4", "step_grass_5", "step_grass_6" }
local STONE = { "step_stone_1", "step_stone_2", "step_stone_3" }

local player = Players.LocalPlayer :: Player
local rng = Random.new()

type Walker = {
	root: BasePart,
	hum: Humanoid,
	last: Vector3,
	travelled: number,
	steps: number?,
	prev: string?,
	sounds: { [string]: Sound },
}
local walkers: { [Model]: Walker } = {}

local Footsteps = {}

local function ground(w: Walker, char: Model): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	local reach = w.hum.HipHeight + w.root.Size.Y / 2 + 1.5
	return workspace:Raycast(w.root.Position, Vector3.new(0, -reach, 0), params)
end

local function step(w: Walker, hit: RaycastResult)
	local list = if HARD[hit.Material] then STONE else GRASS
	local name = list[rng:NextInteger(1, #list)]
	if name == w.prev then -- never the same clip twice in a row
		name = list[(table.find(list, name) or 1) % #list + 1]
	end
	w.prev = name
	local s = w.sounds[name]
	if s then
		s.PlaybackSpeed = rng:NextNumber(0.92, 1.08)
		s:Play()
	end
end

local function update()
	local me = player.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
	for char, w in walkers do
		if not char.Parent or w.hum.Health <= 0 then
			continue
		end
		local pos = w.root.Position
		local moved = Vector3.new(pos.X - w.last.X, 0, pos.Z - w.last.Z).Magnitude
		w.last = pos
		if moved > 4 then -- teleport or respawn, not a step
			w.travelled = 0
			continue
		end
		if myRoot and char ~= me and (pos - myRoot.Position).Magnitude > HEAR_RADIUS then
			continue
		end
		w.travelled += moved
		local steps = WeaponAnim.steps(char)
		local down = if steps and w.steps then steps ~= w.steps else w.travelled >= STRIDE
		w.steps = steps
		if down then
			w.travelled = 0
			local hit = ground(w, char)
			if hit then
				step(w, hit)
			end
		end
	end
end

local function track(char: Model)
	task.spawn(function()
		local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		local atlas = SoundPack.Atlases.steps
		if root and hum and char.Parent and atlas ~= 0 then
			local own = Players:GetPlayerFromCharacter(char) == player
			local sounds: { [string]: Sound } = {}
			for _, name in table.move(STONE, 1, #STONE, #GRASS + 1, table.clone(GRASS)) do
				local c = SoundPack.Clips[name]
				local s = Instance.new("Sound")
				s.Name = name
				s.SoundId = `rbxassetid://{atlas}`
				s.PlaybackRegionsEnabled = true
				s.PlaybackRegion = NumberRange.new(c.start, c.start + c.length)
				s.Volume = if own then OWN_VOLUME else OTHER_VOLUME
				s.RollOffMinDistance = 10
				s.RollOffMaxDistance = 80
				s.SoundGroup = SoundService:FindFirstChild("SFX") :: SoundGroup?
				s.Parent = root
				sounds[name] = s
			end
			walkers[char] = {
				root = root,
				hum = hum,
				last = root.Position,
				travelled = STRIDE * 0.5,
				sounds = sounds,
			}
		end
	end)
	char.AncestryChanged:Connect(function()
		if not char.Parent then
			walkers[char] = nil
		end
	end)
end

local function watch(p: Player)
	if p.Character then
		track(p.Character)
	end
	p.CharacterAdded:Connect(track)
end

function Footsteps.start()
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	RunService.Heartbeat:Connect(update)
end

return Footsteps
