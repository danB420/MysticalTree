--!strict
-- Biome music and ambience (sound pack 2026-12-20). Each biome in SoundPack.Biomes has its own music loop
-- and ambience beds, heard only inside that biome; the tree hub counts as one, the open world is quiet. Inside the
-- Enchanted Forest the bed crossfades between forest and lake. Species with an idle clip in
-- SoundPack.Creatures call now and then (none yet). In the Guardian's court the forest's theme plays louder and faster
-- with every phase; in the hidden cave the lake bed sounds deep and far away (attribute Realm, Controllers/CaveFx).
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

local BOSS_MUSIC = { 1.5, 1.7, 1.9 } -- times MusicVolume, by phase
local BOSS_SPEED = { 1.06, 1.12, 1.2 }

local BORDER = 10 -- studs
local FORGET = 45 -- seconds away from a place after which its theme starts from the beginning again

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

local function fadeTo(s: Sound, volume: number, time: number, speed: number?)
	TweenService:Create(s, TweenInfo.new(time), { Volume = volume, PlaybackSpeed = speed or 1 }):Play()
end

-- The phase of the Guardian this player is fighting (0 = no living boss near).
local function bossPhase(): number
	for _, m in CollectionService:GetTagged("Creature") do
		if m:GetAttribute("Boss") and (tonumber(m:GetAttribute("HP")) or 0) > 0 then
			return tonumber(m:GetAttribute("Phase")) or 1
		end
	end
	return 0
end

-- The biome someone is already in reaches a little further, so that walking along a border doesn't flip the music.
local function biomeAt(pos: Vector3, stay: string?): string?
	local r = math.sqrt(pos.X * pos.X + pos.Z * pos.Z)
	local angle = math.abs(math.deg(math.atan2(pos.Z, pos.X)))
	local found: string? = nil
	for name, b in SoundPack.Biomes :: { [string]: any } do
		local more = if name == stay then BORDER else 0
		if r >= b.minR - more and r <= b.maxR + more and angle <= b.halfAngle then
			if name == stay then
				return name
			end
			found = name
		end
	end
	return found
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
	for _, b in SoundPack.Biomes :: { [string]: any } do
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
	local lastBiome: string? = nil
	local left: { [string]: number } = {} -- when each theme was last heard
	local nextIdle = os.clock() + rng:NextNumber(8, 16)
	while true do
		task.wait(0.5)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local realm = player:GetAttribute("Realm")
			local biome = if realm == "Arena"
				then "EnchantedForest"
				elseif realm == "Cave" then nil
				else biomeAt(root.Position, lastBiome)
			lastBiome = biome
			local def = biome and (SoundPack.Biomes :: any)[biome]
			local bed, bedShare, bedSpeed = "", 1, 1
			local musicShare, musicSpeed = 1, 1
			if realm == "Arena" then
				local phase = bossPhase()
				musicShare = if phase > 0 then BOSS_MUSIC[math.min(phase, #BOSS_MUSIC)] else 1
				musicSpeed = if phase > 0 then BOSS_SPEED[math.min(phase, #BOSS_SPEED)] else 1
				bed, bedShare = "amb_forest", 0.4
			elseif realm == "Cave" then
				bed, bedShare, bedSpeed = "amb_lake", 0.55, 0.72
			elseif def and #def.beds > 0 then
				bed = bedAt(root.Position)
			end
			local zone = `{realm}/{biome}/{bed}/{musicSpeed}`
			if zone ~= current then
				current = zone
				for name, m in musics do
					local on = def ~= nil and def.music == name
					if on and os.clock() - (left[name] or -math.huge) > FORGET and m.Volume < 0.001 then
						m.TimePosition = 0
					elseif not on and m.Volume > 0.001 then
						left[name] = os.clock()
					end
					fadeTo(m, if on then SoundPack.MusicVolume * musicShare else 0, 3, musicSpeed)
				end
				for name, s in beds do
					local on = name == bed
					fadeTo(
						s,
						if on then SoundPack.AmbienceVolume * bedShare else 0,
						3,
						if on then bedSpeed else 1
					)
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
