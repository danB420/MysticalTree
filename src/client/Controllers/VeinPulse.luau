--!strict
-- Life travelling through the trees (dan 2026-12-22): veined trees, arches, logs and root runs carry thin raised veins,
-- cut into bands by the distance from the root tips: Vein01..Vein10 (turquoise to cyan blue) and Lav1..Lav5 (lavender
-- side veins). Colouring the bands one after the other sends a slow light from the roots up into the branches. The bark
-- round the veins glows with it, and the nearest trees cast a faint light on the moss, mushrooms and plants at their
-- feet. Bioluminescent at night, only pale sap by day. Attribute Veins = strength (0.3 a trace .. 1 an ancient tree).

local RunService = game:GetService("RunService")

local ForestSky = require(script.Parent.ForestSky)

local BANDS, LAV_BANDS = 10, 5
local PERIOD = 9 -- seconds for the light to pass through the 45 studs that repeat
local RATE = 1 / 15
local RANGE = 230 -- studs from the camera; veins further away hold a steady glow
local RESCAN = 1 -- seconds between distance checks
local STEPS = 32
local HALO = 12 -- strength of the light in the bark at night
local LIGHTS, LIGHT_RANGE, LIGHT_BRIGHT = 8, 26, 0.9
local LIGHT_COLOUR = Color3.fromRGB(120, 226, 230)

-- { by day at rest, by day lit, by night at rest, by night lit }
local HUES: { { Color3 } } = {
	{ -- turquoise
		Color3.fromRGB(60, 72, 56),
		Color3.fromRGB(72, 104, 92),
		Color3.fromRGB(27, 88, 88),
		Color3.fromRGB(120, 234, 214),
	},
	{ -- cyan blue
		Color3.fromRGB(60, 70, 64),
		Color3.fromRGB(70, 98, 104),
		Color3.fromRGB(29, 78, 100),
		Color3.fromRGB(110, 190, 238),
	},
	{ -- lavender
		Color3.fromRGB(70, 64, 70),
		Color3.fromRGB(88, 82, 100),
		Color3.fromRGB(66, 61, 103),
		Color3.fromRGB(172, 160, 238),
	},
}
-- turquoise and blue drift into each other along the way
local BAND_HUE = { 1, 1, 1, 2, 2, 2, 1, 1, 2, 2 }

local VeinPulse = {}

type Band = { part: BasePart, at: number, hue: number, last: number }
type Vein = {
	bands: { Band },
	pos: Vector3,
	phase: number,
	force: number,
	near: boolean,
	bark: any,
	glow: number,
	reach: number,
	light: PointLight?,
}
local veins: { [Instance]: Vein } = {}

local function track(m: Instance)
	local force = m:GetAttribute("Veins")
	if not m:IsA("Model") or type(force) ~= "number" or veins[m] then
		return
	end
	local bands: { Band } = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local v = tonumber(string.match(p.Name, "^Vein(%d+)$"))
			local l = tonumber(string.match(p.Name, "^Lav(%d)$"))
			if v then
				table.insert(bands, { part = p, at = (v - 0.5) / BANDS, hue = BAND_HUE[v] or 1, last = -1 })
			elseif l then
				table.insert(bands, { part = p, at = (l - 0.5) / LAV_BANDS, hue = 3, last = -1 })
			end
		end
	end
	if #bands == 0 then
		return
	end
	local origin = m:GetAttribute("Origin") -- root runs keep time with their tree
	local pos = m:GetPivot().Position
	local from = if typeof(origin) == "Vector3" then origin else pos
	local trunk = m:FindFirstChild("Trunk")
	veins[m] = {
		bands = bands,
		pos = if origin then bands[1].part.Position else pos,
		phase = (from.X * 0.0131 + from.Z * 0.0173) % 1,
		force = force,
		near = true,
		bark = if trunk then trunk:FindFirstChildOfClass("SurfaceAppearance") else nil,
		glow = -1,
		reach = if trunk and trunk:IsA("BasePart") then math.min(trunk.Size.X, trunk.Size.Z) * 0.3 else 0,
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
		table.sort(list, function(a, b)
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

	local acc, scan = 0, RESCAN
	local colours: { { Color3 } } = { {}, {}, {} }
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
			for h, c in HUES do
				local rest, lit = c[1]:Lerp(c[3], level), c[2]:Lerp(c[4], level)
				for i = 0, STEPS do
					colours[h][i] = rest:Lerp(lit, i / STEPS)
				end
			end
		end
		local eye = workspace.CurrentCamera.CFrame.Position
		local t = os.clock() / PERIOD
		for _, v in veins do
			if sweep then
				v.near = (v.pos - eye).Magnitude < RANGE
				if not v.near and v.light then
					(v.light.Parent :: Instance):Destroy()
					v.light = nil
				end
			end
			if v.near or sweep then
				for _, b in v.bands do
					local k = if v.near then shine(t + v.phase - b.at) else 0.3
					local step = math.round(k * v.force * STEPS)
					if step > STEPS then
						step = STEPS
					end
					if sweep or step ~= b.last then
						b.last = step
						b.part.Color = colours[b.hue][step]
					end
				end
				-- the bark breathes with the light as it passes the foot of the tree
				local root = shine(t + v.phase - 0.35)
				if v.bark then
					local glow = math.round((0.4 + 0.6 * root) * v.force * level * HALO * 20) / 20
					if glow ~= v.glow then
						v.glow = glow
						v.bark.EmissiveStrength = glow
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
