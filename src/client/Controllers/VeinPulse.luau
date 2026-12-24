--!strict
-- Life travelling through the trees (dan 2026-12-22): veined trees, arches and logs carry ridges of swollen bark with a
-- glowing core (turquoise at the roots, cyan, a little lavender high up) sunk into them (tools/worldgen/KitPass4). The core comes in bands, Vein01..Vein10, by the distance
-- from the root tips; lighting them one after the other sends a slow, soft light from the roots up into the branches.
-- The bark round it takes a breath of that light. Subtle at night, hardly there by day.
-- Attribute Veins = strength (0.3 a trace .. 1 an ancient tree).
-- Roblox draws equal parts together only while their surfaces are equal too, so trees out of range share a few steady
-- strengths instead of one each, and the thin cores are not drawn at all where they are finer than a pixel or two.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Detail = require(ReplicatedStorage.Shared.Config.ForestDetail)
local FarTrees = require(script.Parent.FarTrees)
local ForestDetail = require(script.Parent.ForestDetail)
local ForestSky = require(script.Parent.ForestSky)

local BANDS = 10
local PERIOD = 10 -- seconds for the light to pass through the 45 studs that repeat
local RATE = 1 / 12
local RANGE, FULL = 200, 140 -- studs from the camera: no travelling light beyond RANGE, all of it within FULL
local HALF_RATE = 110 -- further away the light moves in half as many steps
local STEADY = 0.3 -- the glow veins out of range hold
local FAR_FORCE = 4 -- strengths per 1 that those are rounded to
local RESCAN = 1 -- seconds between distance checks
local STEPS = 24 -- brightness levels
-- the unlit core goes from DULL, sleeping wood, to its VeinColor: how far at rest and lit
local DULL = Color3.fromRGB(62, 58, 66)
local DAY_REST, DAY_LIT = 0.22, 0.6
local NIGHT_REST, NIGHT_LIT = 0.5, 1
local BARK_NIGHT = 5 -- strength of the light in the bark
local LIGHTS, LIGHT_RANGE, LIGHT_BRIGHT = 6, 24, 0.9
local LIGHT_COLOUR = Color3.fromRGB(104, 208, 232)

local VeinPulse = {}

type Band = { color: Color3, part: BasePart, at: number, last: number }
type Vein = {
	bands: { Band },
	pos: Vector3,
	phase: number,
	force: number,
	near: boolean,
	slow: boolean, -- moves at half rate
	odd: boolean,
	pull: number, -- 1 = full travelling light, 0 = steady
	hidden: boolean?, -- cores not drawn; nil = not known yet
	bark: { any },
	glow: number,
	reach: number,
	tree: boolean, -- far away a stand-in without veins may take its place
	light: PointLight?,
}
local veins: { [Instance]: Vein } = {}

local function track(m: Instance)
	local force = m:GetAttribute("Veins")
	if not m:IsA("Model") or type(force) ~= "number" or veins[m] then
		return
	end
	local bands: { Band } = {}
	local bark: { any } = {}
	for _, p in m:GetChildren() do
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		local v = tonumber(string.match(p.Name, "^Vein(%d+)$"))
		local color = p:GetAttribute("VeinColor")
		if v and typeof(color) == "Color3" and p:IsA("BasePart") then
			table.insert(bands, { color = color, part = p, at = (v - 0.5) / BANDS, last = -1 })
		elseif sa and (p.Name == "Trunk" or p.Name == "Ridge") then
			table.insert(bark, sa)
		end
	end
	if #bands == 0 then
		return
	end
	local pos = m:GetPivot().Position
	local trunk = m:FindFirstChild("Trunk")
	veins[m] = {
		bands = bands,
		pos = pos,
		phase = (pos.X * 0.0131 + pos.Z * 0.0173) % 1,
		force = force,
		near = false, -- until the next distance check, which follows at once
		slow = false,
		odd = pos.X % 2 >= 1,
		pull = 0,
		hidden = nil,
		bark = bark,
		glow = -1,
		reach = if trunk and trunk:IsA("BasePart") then math.min(trunk.Size.X, trunk.Size.Z) * 0.3 else 0,
		tree = m.Parent ~= nil and m.Parent.Name == "Trees",
		light = nil,
	}
end

-- how bright a place is when the head of the light is `d` of a period past it: soft rise, long tail
local function shine(d: number): number
	d = (d + 0.5) % 1 - 0.5
	return if d < 0 then math.exp(-(d / 0.09) ^ 2) else math.exp(-(d / 0.2) ^ 1.5)
end

function VeinPulse.start()
	local world = workspace:WaitForChild("World", 30)
	if not world then
		return
	end
	for _, m in world:GetDescendants() do
		track(m)
	end
	-- trees stream in and out piece by piece, so any vein that comes or goes has its tree read again
	local function forget(m: Instance)
		local v = veins[m]
		if v and v.light then
			(v.light.Parent :: Instance):Destroy()
		end
		veins[m] = nil
	end
	local dirty: { [Instance]: boolean } = {}
	local function touch(d: Instance)
		local m = if d:IsA("Model") then d else d.Parent
		if d:IsA("SurfaceAppearance") and m then
			m = m.Parent
		end
		if m and m:GetAttribute("Veins") then
			dirty[m] = true
		end
	end
	world.DescendantAdded:Connect(touch)
	world.DescendantRemoving:Connect(touch)

	-- a few lights wander to the closest strong trees
	local function relight(eye: Vector3)
		local list: { Vein } = {}
		for _, v in veins do
			if v.near and v.reach > 0 and v.force > 0.45 then
				table.insert(list, v)
			end
		end
		table.sort(list, function(a: Vein, b: Vein)
			return (a.pos - eye).Magnitude < (b.pos - eye).Magnitude
		end)
		for i, v in list do
			if i <= LIGHTS and not v.light then
				local at = Instance.new("Attachment")
				at.Name = "VeinLight"
				local l = Instance.new("PointLight")
				l.Name = "VeinLight"
				l.Color = LIGHT_COLOUR
				l.Range = LIGHT_RANGE + v.reach
				l.Brightness = 0
				l.Parent = at
				at.Parent = workspace.Terrain
				at.WorldPosition = v.pos
					+ Vector3.new(0, 7, 0)
					+ (eye - v.pos).Unit * Vector3.new(1, 0, 1) * v.reach
				v.light = l
			elseif i > LIGHTS + 3 and v.light then
				(v.light.Parent :: Instance):Destroy()
				v.light = nil
			end
		end
	end

	local acc, scan, odd = 0, RESCAN, false
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		scan += dt
		if acc < RATE then
			return
		end
		acc = 0
		local level = math.clamp(ForestSky.Glow, 0, 1.25) / 1.25
		level *= level
		local sweep = scan >= RESCAN
		if sweep then
			scan = 0
			for m in dirty do
				forget(m)
				if m:IsDescendantOf(world) then
					track(m)
				end
			end
			table.clear(dirty)
		end
		local rest = DAY_REST + (NIGHT_REST - DAY_REST) * level
		local lit = DAY_LIT + (NIGHT_LIT - DAY_LIT) * level
		odd = not odd
		local eye = workspace.CurrentCamera.CFrame.Position
		local t = os.clock() / PERIOD
		for _, v in veins do
			if sweep then
				local d = (v.pos - eye).Magnitude
				v.near = d < RANGE
				v.slow = d > HALF_RATE
				v.pull = math.clamp((RANGE - d) / (RANGE - FULL), 0, 1)
				local reach = (if v.force > 0.7 then Detail.VeinCoreOld else Detail.VeinCore)
					* ForestDetail.Scale
				if v.tree then
					reach = math.min(reach, FarTrees.Range)
				end
				local hidden = d > (if v.hidden then reach / Detail.Hysteresis else reach)
				if hidden ~= v.hidden then
					v.hidden = hidden
					for _, b in v.bands do
						if hidden or b.part.LocalTransparencyModifier > 0 then
							b.part.LocalTransparencyModifier = if hidden then 1 else 0
						end
					end
				end
				if not v.near and v.light then
					(v.light.Parent :: Instance):Destroy()
					v.light = nil
				end
			end
			if sweep or (v.near and not (v.slow and v.odd == odd)) then
				local pull = v.pull
				local steady = math.max(math.round(v.force * FAR_FORCE), 1) / FAR_FORCE
				local force = steady + (v.force - steady) * pull
				if not v.hidden then
					for _, b in v.bands do
						local k = if pull > 0
							then STEADY + (shine(t + v.phase - b.at) - STEADY) * pull
							else STEADY
						local step = math.round(k * STEPS)
						local glow = math.round(
							(rest + (lit - rest) * step / STEPS) * (0.6 + 0.4 * force) * 50
						) / 50
						if glow ~= b.last then
							b.last = glow
							b.part.Color = DULL:Lerp(b.color, math.min(glow, 1))
						end
					end
				end
				-- the bark breathes with the light as it passes the foot of the tree
				local root = if pull > 0 then shine(t + v.phase - 0.35) * pull else 0
				local glow = math.round((0.4 + 0.6 * root) * force * level * BARK_NIGHT * 20) / 20
				if glow ~= v.glow then
					v.glow = glow
					for _, sa in v.bark do
						sa.EmissiveStrength = glow
					end
				end
				if v.light then
					v.light.Brightness = (0.25 + 0.75 * root) * v.force * level * LIGHT_BRIGHT
				end
			end
		end
		if sweep then
			relight(eye)
		end
	end)
end

return VeinPulse
