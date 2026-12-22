--!strict
-- Slow breathing pulse on the world's glow (dan 2026-12-19): emissive veins and glow lights swing
-- between 60% and 100% of their authored strength. A small spatial phase makes it a soft wave
-- through the forest rather than every tree blinking together.
-- 2026-12-22: the overall level follows the time of day (Controllers/ForestSky) and rises round the lake during the
-- fairy dance. Surfaces pulse in groups with stepped values, so parts that look alike keep drawing as one batch.
-- The life veins of the trees have their own light: Controllers/VeinPulse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Lake = require(ReplicatedStorage.Shared.Config.FairyRitual).LakeCenter
local ForestSky = require(script.Parent.ForestSky)

local PERIOD = 5 -- seconds per full pulse
local MIN = 0.6
local RATE = 1 / 10 -- update interval
local GROUPS = 4
local STEPS = 20 -- brightness levels
local LAKE_RADIUS, LAKE_BOOST = 170, 0.7

local GlowPulse = {}

type Entry = { base: number, phase: number, lake: boolean, last: number }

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

local function entry(base: number, d: Instance): Entry
	local pos = anchorPos(d) or Vector3.zero
	local group = math.floor((pos.X * 0.013 + pos.Z * 0.017) / (2 * math.pi) * GROUPS) % GROUPS
	return {
		base = base,
		phase = group / GROUPS * 2 * math.pi,
		lake = (Vector3.new(pos.X, 0, pos.Z) - Lake).Magnitude < LAKE_RADIUS,
		last = -1,
	}
end

local function track(d: Instance)
	if d:IsA("SurfaceAppearance") then
		if d.EmissiveStrength > 0 and not (d.Parent and d.Parent.Name == "Trunk") then
			surfaces[d] = entry(d.EmissiveStrength, d)
		end
	elseif d:IsA("PointLight") then
		if d.Name ~= "VeinLight" then
			lights[d] = entry(d.Brightness, d)
		end
	end
end

local function untrack(d: Instance)
	if d:IsA("SurfaceAppearance") then
		surfaces[d] = nil
	elseif d:IsA("PointLight") then
		lights[d] = nil
	end
end

local function factor(t: number, e: Entry): number
	return MIN + (1 - MIN) * (0.5 + 0.5 * math.sin(t * 2 * math.pi / PERIOD + e.phase))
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
		local level = ForestSky.Glow
		local boost = 1 + LAKE_BOOST * ForestSky.Ritual
		for l, e in lights do
			if l.Enabled then
				l.Brightness = e.base * factor(t, e) * level * (if e.lake then boost else 1)
			end
		end
		for sa, e in surfaces do
			local k = if e.lake then level * boost else level
			local v = math.floor(factor(t, e) * k * STEPS + 0.5) / STEPS
			if v ~= e.last then
				e.last = v
				sa.EmissiveStrength = e.base * v
			end
		end
	end)
end

return GlowPulse
