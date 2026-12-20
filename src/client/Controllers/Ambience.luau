--!strict
-- Biome music and ambience (sound pack 2026-12-20). Each biome in SoundPack.Biomes has its own music loop
-- and ambience beds, heard only inside that biome (the hub and the open world are quiet). Inside the
-- Enchanted Forest the bed crossfades between forest and lake. Species with an idle clip in
-- SoundPack.Creatures call now and then (none yet).
-- Does nothing for a loop whose id in Config/SoundPack is still 0 (not uploaded yet).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundPack = require(ReplicatedStorage.Shared.Config.SoundPack)
local Fx = require(script.Parent.Fx)

local player = Players.LocalPlayer :: Player
local rng = Random.new()

local Ambience = {}

local folder: Folder
local beds: { [string]: Sound } = {}

local function loop(name: string, id: number): Sound?
	if id == 0 then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = `rbxassetid://{id}`
	s.Looped = true
	s.Volume = 0
	-- music follows the Music slider; ambience beds count as sound effects (Controllers/Settings)
	s.SoundGroup =
		SoundService:FindFirstChild(if string.sub(name, 1, 6) == "music_" then "Music" else "SFX") :: SoundGroup?
	s.Parent = folder
	s:Play()
	return s
end

local function fadeTo(s: Sound?, volume: number, time: number)
	if s and math.abs(s.Volume - volume) > 0.005 then
		TweenService:Create(s, TweenInfo.new(time), { Volume = volume }):Play()
	end
end

local function biomeAt(pos: Vector3): string?
	local r = math.sqrt(pos.X * pos.X + pos.Z * pos.Z)
	local angle = math.abs(math.deg(math.atan2(pos.Z, pos.X)))
	for name, b in SoundPack.Biomes do
		if r >= b.minR and r <= b.maxR and angle <= b.halfAngle then
			return name
		end
	end
	return nil
end

-- The ambience bed for a spot inside the Enchanted Forest.
local function bedAt(pos: Vector3): string
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if (flat - SoundPack.LakeCenter).Magnitude < SoundPack.LakeRadius then
		return "amb_lake"
	end
	return "amb_forest"
end

-- An idle call from a random frog or owl near the player.
local function idleCall(root: BasePart)
	local near: { Model } = {}
	for _, m in CollectionService:GetTagged("Creature") do
		if m:IsA("Model") and m.Parent then
			local voice = SoundPack.Creatures[tostring(m:GetAttribute("SpeciesId"))]
			if voice and voice.idle and (m:GetPivot().Position - root.Position).Magnitude < 80 then
				table.insert(near, m)
			end
		end
	end
	if #near > 0 then
		Fx.creature(near[rng:NextInteger(1, #near)], "idle")
	end
end

function Ambience.start()
	folder = Instance.new("Folder")
	folder.Name = "Ambience"
	folder.Parent = SoundService
	local musics: { [string]: Sound } = {}
	for _, b in SoundPack.Biomes do
		local m = loop(b.music, (SoundPack.Loops :: any)[b.music])
		if m then
			musics[b.music] = m
		end
		for _, name in b.beds do
			local s = loop(name, (SoundPack.Loops :: any)[name])
			if s then
				beds[name] = s
			end
		end
	end

	local current = ""
	local nextIdle = os.clock() + rng:NextNumber(8, 16)
	while true do
		task.wait(0.5)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local biome = biomeAt(root.Position)
			local def = biome and SoundPack.Biomes[biome]
			local bed = if def then bedAt(root.Position) else ""
			local zone = (biome or "") .. "/" .. bed
			if zone ~= current then
				current = zone
				for name, m in musics do
					fadeTo(m, if def and def.music == name then SoundPack.MusicVolume else 0, 4)
				end
				for name, s in beds do
					fadeTo(s, if name == bed then SoundPack.AmbienceVolume else 0, 3)
				end
			end
			if os.clock() > nextIdle then
				nextIdle = os.clock() + rng:NextNumber(8, 16)
				idleCall(root)
			end
		end
	end
end

return Ambience
