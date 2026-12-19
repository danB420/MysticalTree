--!strict
-- Slow breathing pulse on the world's glow (dan 2026-12-19): emissive veins and glow lights swing
-- between 40% and 100% of their authored strength. A small spatial phase makes it a soft wave
-- through the forest rather than every tree blinking together.

local RunService = game:GetService("RunService")

local PERIOD = 5 -- seconds per full pulse
local MIN = 0.4
local RATE = 1 / 15 -- update interval
local RADIUS = 350 -- only glow near the camera is updated

local GlowPulse = {}

type Entry = { base: number, phase: number }

local surfaces: { [SurfaceAppearance]: Entry } = {}
local lights: { [PointLight]: Entry } = {}

local function anchorPos(inst: Instance): Vector3?
	local p = inst.Parent
	if p and p:IsA("BasePart") then
		return p.Position
	elseif p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return nil
end

local function phaseAt(pos: Vector3?): number
	if not pos then
		return 0
	end
	return (pos.X * 0.013 + pos.Z * 0.017) % (2 * math.pi)
end

local function track(d: Instance)
	if d:IsA("SurfaceAppearance") then
		if d.EmissiveStrength > 0 then
			surfaces[d] = { base = d.EmissiveStrength, phase = phaseAt(anchorPos(d)) }
		end
	elseif d:IsA("PointLight") then
		lights[d] = { base = d.Brightness, phase = phaseAt(anchorPos(d)) }
	end
end

local function untrack(d: Instance)
	if d:IsA("SurfaceAppearance") then
		surfaces[d] = nil
	elseif d:IsA("PointLight") then
		lights[d] = nil
	end
end

local function factor(t: number, phase: number): number
	local s = 0.5 + 0.5 * math.sin(t * 2 * math.pi / PERIOD + phase)
	return MIN + (1 - MIN) * s
end

function GlowPulse.start()
	local world = workspace:WaitForChild("World", 30)
	if not world then
		return
	end
	for _, d in world:GetDescendants() do
		track(d)
	end
	world.DescendantAdded:Connect(track)
	world.DescendantRemoving:Connect(untrack)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < RATE then
			return
		end
		acc = 0
		local t = os.clock()
		local cam = workspace.CurrentCamera.CFrame.Position
		for l, e in lights do
			if l.Enabled then
				l.Brightness = e.base * factor(t, e.phase)
			end
		end
		for sa, e in surfaces do
			local pos = anchorPos(sa)
			if pos and (pos - cam).Magnitude < RADIUS then
				sa.EmissiveStrength = e.base * factor(t, e.phase)
			end
		end
	end)
end

return GlowPulse
