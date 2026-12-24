--!strict
-- Slow breathing pulse on the world's glow (dan 2026-12-19): emissive veins and glow lights swing
-- between 60% and 100% of their authored strength. A small spatial phase makes it a soft wave
-- through the forest rather than every tree blinking together.
-- 2026-12-22: the overall level follows the time of day (Controllers/ForestSky) and rises round the lake during the
-- fairy dance. Surfaces pulse in groups with stepped values, so parts that look alike keep drawing as one batch.
-- The life veins of the trees have their own light: Controllers/VeinPulse.
-- Only what is near the camera pulses; further away everything holds the mean of the pulse, all in one batch.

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
local RANGE = 230 -- studs from the camera
local RESCAN = 1 -- seconds between distance checks
local FAR = GROUPS + 1 -- the group of everything out of range

local GlowPulse = {}

type Entry = {
	base: number,
	group: number,
	pos: Vector3,
	still: boolean, -- part of the forest; everything else (creatures) may move and always pulses
	lake: boolean,
	near: boolean,
	last: number,
}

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

local function entry(value: number, d: Instance): Entry
	-- an instance that streams out and in again can come back with the strength we last gave it
	local base = d:GetAttribute("GlowBase")
	if type(base) ~= "number" then
		base = value
		d:SetAttribute("GlowBase", value)
	end
	local pos = anchorPos(d) or Vector3.zero
	return {
		base = base :: number,
		group = math.floor((pos.X * 0.013 + pos.Z * 0.017) / (2 * math.pi) * GROUPS) % GROUPS + 1,
		pos = pos,
		still = d:FindFirstAncestor("EnchantedForest") ~= nil or d:FindFirstAncestor("HomeTreeHub") ~= nil,
		near = true,
		lake = (Vector3.new(pos.X, 0, pos.Z) - Lake).Magnitude < LAKE_RADIUS,
		last = -1,
	}
end

-- parts whose light belongs to VeinPulse
local function isVein(p: Instance?): boolean
	return p ~= nil and (p.Name == "Trunk" or p.Name == "Ridge" or string.find(p.Name, "^Vein%d") ~= nil)
end

local function track(d: Instance)
	if d:IsA("SurfaceAppearance") then
		if (d.EmissiveStrength > 0 or d:GetAttribute("GlowBase")) and not isVein(d.Parent) then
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

local function factor(t: number, group: number): number
	if group == FAR then
		return (MIN + 1) / 2
	end
	local phase = (group - 1) / GROUPS * 2 * math.pi
	return MIN + (1 - MIN) * (0.5 + 0.5 * math.sin(t * 2 * math.pi / PERIOD + phase))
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

	local acc, scan = 0, RESCAN
	-- strength of each group this moment, away from the lake and round it
	local wood, lake = table.create(FAR, 0), table.create(FAR, 0)
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		scan += dt
		if acc < RATE then
			return
		end
		acc = 0
		local t = os.clock()
		local level = ForestSky.Glow
		local boost = 1 + LAKE_BOOST * ForestSky.Ritual
		if scan >= RESCAN then
			scan = 0
			local eye = workspace.CurrentCamera.CFrame.Position
			for _, e in surfaces do
				e.near = not e.still or (e.pos - eye).Magnitude < RANGE
			end
		end
		for l, e in lights do
			if l.Enabled then
				l.Brightness = e.base * factor(t, e.group) * level * (if e.lake then boost else 1)
			end
		end
		for g = 1, FAR do
			local v = factor(t, g) * level
			wood[g] = math.floor(v * STEPS + 0.5) / STEPS
			lake[g] = math.floor(v * boost * STEPS + 0.5) / STEPS
		end
		for sa, e in surfaces do
			local v = (if e.lake then lake else wood)[if e.near then e.group else FAR]
			if v ~= e.last then
				e.last = v
				sa.EmissiveStrength = e.base * v
			end
		end
	end)
end

return GlowPulse
