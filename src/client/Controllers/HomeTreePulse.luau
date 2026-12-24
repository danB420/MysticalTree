--!strict
-- The Home Tree's living light: raised root conduits (Vein01..Vein10, from the earth upwards) that brighten one after
-- the other, as if the tree drew energy from the ground (dan 2026-12-23). Restrained: a trace by day, soft at night.
-- Also lets Elder Rowan breathe and follow the nearest visitor with their eyes.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ForestSky = require(script.Parent.ForestSky)

local PERIOD = 9 -- seconds for the light to climb from the roots into the boughs
local RATE = 1 / 15
local RANGE = 520 -- beyond it the veins hold still
local LOOK_RANGE = 30
local LOOK_MAX = math.rad(38)

local HomeTreePulse = {}

local WAVE = 2.8 -- seconds a wave of the Heart takes to the highest boughs
local waveAt = -100

-- A bright wave from the Heart through every conduit of the tree (Controllers/Heart).
function HomeTreePulse.wave()
	waveAt = os.clock()
end

type Band = { part: BasePart, color: Color3, at: number, last: number }
type Lamp = { light: PointLight, base: number }

local bands: { [Instance]: Band } = {}
local lamps: { [Instance]: Lamp } = {}

local function add(d: Instance)
	local n = tonumber(string.match(d.Name, "^Vein(%d+)$"))
	if n and d:IsA("BasePart") and not (d.Parent and d.Parent:GetAttribute("Veins")) then -- woods: VeinPulse
		local c = d:GetAttribute("VeinColor")
		bands[d] = { part = d, color = if typeof(c) == "Color3" then c else d.Color, at = n / 10, last = -1 }
	elseif d:IsA("PointLight") then
		lamps[d] = { light = d, base = tonumber(d:GetAttribute("Base")) or d.Brightness }
	end
end

-- 0..1: how lit a band is when the head of the light is `d` of a period past it
local function shine(d: number): number
	d = (d + 0.5) % 1 - 0.5
	return if d < 0 then math.exp(-(d / 0.1) ^ 2) else math.exp(-(d / 0.24) ^ 1.5)
end

local function pulse(level: number, t: number)
	local run = (os.clock() - waveAt) / WAVE
	for _, b in bands do
		local lit = shine(t - b.at)
		local v = (0.38 + 0.22 * level) + (0.14 + 0.2 * level) * lit
		if run < 1.6 then
			local d = run - b.at
			v = math.min(1, v + 0.75 * math.exp(-(d / (if d < 0 then 0.08 else 0.3)) ^ 2))
		end
		local step = math.floor(v * 40 + 0.5) / 40
		if step ~= b.last then
			b.last = step
			b.part.Color = Color3.new(b.color.R * step, b.color.G * step, b.color.B * step)
		end
	end
	local breath = 0.8 + 0.2 * math.sin(t * math.pi * 2)
	for _, l in lamps do
		l.light.Brightness = l.base * (0.35 + 0.65 * level) * breath
	end
end

type Npc = { model: Model, head: Motor6D?, armL: Motor6D?, armR: Motor6D?, yaw: number }
local npc: Npc? = nil

local function findNpc(hub: Instance)
	local m = hub:FindFirstChild("ElderRowan", true)
	if not m or not m:IsA("Model") then
		npc = nil
		return
	end
	local function joint(name: string): Motor6D?
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") and d.Name == name then
				return d
			end
		end
		return nil
	end
	npc = { model = m, head = joint("Head"), armL = joint("ArmL"), armR = joint("ArmR"), yaw = 0 }
end

local function breathe(n: Npc, dt: number)
	local cam = Workspace.CurrentCamera
	local at = n.model:GetPivot()
	if (cam.CFrame.Position - at.Position).Magnitude > 120 then
		return
	end
	local char = (Players.LocalPlayer :: Player).Character
	local want = 0
	if char then
		local rel = at:PointToObjectSpace(char:GetPivot().Position)
		if rel.Magnitude < LOOK_RANGE and rel.Z < 0 then
			want = math.clamp(math.atan2(-rel.X, -rel.Z), -LOOK_MAX, LOOK_MAX)
		end
	end
	n.yaw += (want - n.yaw) * math.min(1, dt * 3)
	local t = os.clock()
	if n.head then
		n.head.Transform = CFrame.Angles(math.sin(t * 0.9) * 0.03, n.yaw, math.sin(t * 0.6) * 0.02)
	end
	if n.armL then
		n.armL.Transform = CFrame.Angles(math.sin(t * 0.9 + 0.6) * 0.05, 0, 0)
	end
	if n.armR then
		n.armR.Transform = CFrame.Angles(math.sin(t * 0.9 + 1.1) * 0.025, 0, 0)
	end
end

function HomeTreePulse.start()
	local world = Workspace:WaitForChild("World", 60)
	local hub = world and world:WaitForChild("HomeTreeHub", 60)
	local tree = hub and hub:WaitForChild("HomeTree", 30)
	if not hub or not tree then
		return
	end
	for _, d in tree:GetDescendants() do
		add(d)
	end
	tree.DescendantAdded:Connect(add)
	tree.DescendantRemoving:Connect(function(d)
		bands[d] = nil
		lamps[d] = nil
	end)
	local acc, look = 0, 2
	RunService.PreSimulation:Connect(function(dt)
		acc += dt
		look += dt
		if look > 2 then
			look = 0
			if not npc or not npc.model.Parent or not npc.head then
				findNpc(hub)
			end
		end
		if npc then
			breathe(npc, dt)
		end
		if acc < RATE then
			return
		end
		acc = 0
		if Workspace.CurrentCamera.CFrame.Position.Magnitude < RANGE then
			pulse(math.clamp(ForestSky.Glow, 0, 1.25) / 1.25, os.clock() / PERIOD)
		end
	end)
end

return HomeTreePulse
