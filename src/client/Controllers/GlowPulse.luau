--!strict
-- Slow breathing pulse on the world's glow (dan 2026-12-19): emissive veins and glow lights swing
-- between 60% and 100% of their authored strength. A small spatial phase makes it a soft wave
-- through the forest rather than every tree blinking together.
-- 2026-12-22: the overall level follows the time of day (Controllers/ForestSky) and rises round the lake during the
-- fairy dance. Surfaces pulse in groups with stepped values, so parts that look alike keep drawing as one batch.
-- Life veins (the sap in the tree trunks and the root veins on the ground, folder LifeVeins) breathe slower and
-- deeper, and are faint by day.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Lake = require(ReplicatedStorage.Shared.Config.FairyRitual).LakeCenter
local ForestSky = require(script.Parent.ForestSky)

local PERIOD = 5 -- seconds per full pulse
local MIN = 0.6
local RATE = 1 / 10 -- update interval
local GROUPS = 4
local VEIN_PERIOD, VEIN_MIN, VEIN_GROUPS = 9, 0.2, 7
local STEPS = 20 -- brightness levels
local LAKE_RADIUS, LAKE_BOOST = 170, 0.7

local GlowPulse = {}

type Entry = { base: number, phase: number, lake: boolean, last: number, vein: boolean }

local surfaces: { [SurfaceAppearance]: Entry } = {}
local lights: { [PointLight]: Entry } = {}
local beams: { [Beam]: Entry } = {}

local function anchorPos(inst: Instance): Vector3?
	local p = inst.Parent
	if p and p:IsA("BasePart") then
		return p.Position
	elseif p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return nil
end

local function entry(base: number, d: Instance, vein: boolean): Entry
	local pos = anchorPos(d) or Vector3.zero
	local groups = if vein then VEIN_GROUPS else GROUPS
	local group = math.floor((pos.X * 0.013 + pos.Z * 0.017) / (2 * math.pi) * groups) % groups
	return {
		base = base,
		phase = group / groups * 2 * math.pi,
		lake = not vein and (Vector3.new(pos.X, 0, pos.Z) - Lake).Magnitude < LAKE_RADIUS,
		last = -1,
		vein = vein,
	}
end

local function track(d: Instance)
	if d:IsA("SurfaceAppearance") then
		if d.EmissiveStrength > 0 then
			surfaces[d] = entry(d.EmissiveStrength, d, d.Parent ~= nil and d.Parent.Name == "Trunk")
		end
	elseif d:IsA("PointLight") then
		lights[d] = entry(d.Brightness, d, false)
	elseif d:IsA("Beam") and d.Name == "LifeVein" then
		beams[d] = entry(d.Brightness, d, true)
	end
end

local function untrack(d: Instance)
	if d:IsA("SurfaceAppearance") then
		surfaces[d] = nil
	elseif d:IsA("PointLight") then
		lights[d] = nil
	elseif d:IsA("Beam") then
		beams[d] = nil
	end
end

local function factor(t: number, e: Entry): number
	if e.vein then
		local s = 0.5 + 0.5 * math.sin(t * 2 * math.pi / VEIN_PERIOD + e.phase)
		return VEIN_MIN + (1 - VEIN_MIN) * s * s
	end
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
		local veinLevel = level * level / 1.25 -- fades out faster than the rest by day
		for b, e in beams do
			b.Brightness = e.base * factor(t, e) * veinLevel
		end
		for sa, e in surfaces do
			local k = if e.vein then veinLevel elseif e.lake then level * boost else level
			local v = math.floor(factor(t, e) * k * STEPS + 0.5) / STEPS
			if v ~= e.last then
				e.last = v
				sa.EmissiveStrength = e.base * v
			end
		end
	end)
end

return GlowPulse
