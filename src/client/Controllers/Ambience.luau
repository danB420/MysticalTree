--!strict
-- Background music and area ambience (sound pack 2026-12-20). One music loop for the Enchanted Forest and
-- three ambience beds that crossfade by where the player stands: the Mother Tree hub (inside the safe
-- radius), the lake, and the forest. Species with an idle clip in SoundPack.Creatures call now and then (none yet).
-- Does nothing for a loop whose id in Config/SoundPack is still 0 (not uploaded yet).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FxConfig = require(ReplicatedStorage.Shared.Config.Fx)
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
		SoundService:FindFirstChild(if name == "music_forest" then "Music" else "SFX") :: SoundGroup?
	s.Parent = folder
	s:Play()
	return s
end

local function fadeTo(s: Sound?, volume: number, time: number)
	if s and math.abs(s.Volume - volume) > 0.005 then
		TweenService:Create(s, TweenInfo.new(time), { Volume = volume }):Play()
	end
end

local function zoneAt(pos: Vector3): string
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if flat.Magnitude < FxConfig.SafeRadius then
		return "amb_hub"
	elseif (flat - SoundPack.LakeCenter).Magnitude < SoundPack.LakeRadius then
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
	local music = loop("music_forest", SoundPack.Loops.music_forest)
	for _, name in { "amb_forest", "amb_lake", "amb_hub" } do
		local s = loop(name, (SoundPack.Loops :: any)[name])
		if s then
			beds[name] = s
		end
	end
	fadeTo(music, SoundPack.MusicVolume, 4)

	local current = ""
	local nextIdle = os.clock() + rng:NextNumber(8, 16)
	while true do
		task.wait(0.5)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local zone = zoneAt(root.Position)
			if zone ~= current then
				current = zone
				for name, s in beds do
					fadeTo(s, if name == zone then SoundPack.AmbienceVolume else 0, 3)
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
