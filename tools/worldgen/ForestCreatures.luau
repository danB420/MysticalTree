--!strict
-- Builds ServerStorage.Creatures templates from the 2026-12-22 creature meshes (Blender: ForestKit/creatures/beasts.py).
-- Run in Studio Edit mode: require(this).build(assetModel, idA, idB, idGlow). Every model faces -Z, feet on y = 0.
-- Each species gets two templates: <Name> and <Name>_B (second colour variant); Systems/Creatures picks one.

-- model|part|parent|pivot|centre|size (Roblox space, exported by beasts.py pack)
local RIG = [[
StarDeer|Body||0.000,0.000,-0.000|0.042,4.493,0.479|1.749,2.697,5.561
StarDeer|Head|Body|0.000,5.000,-1.500|-0.001,7.260,-2.159|3.224,5.703,3.075
StarDeer|LegFL|Body|-0.480,4.600,-1.150|-0.438,2.423,-1.156|0.683,4.977,1.025
StarDeer|LegFR|Body|0.480,4.600,-1.150|0.405,2.423,-1.156|0.687,4.977,1.025
StarDeer|LegHL|Body|-0.480,4.600,1.500|-0.437,2.483,1.527|0.825,5.099,1.406
StarDeer|LegHR|Body|0.480,4.600,1.500|0.400,2.483,1.531|0.834,5.099,1.408
GiganticRabbit|Body||0.000,0.000,-0.000|0.021,3.435,0.406|3.630,3.687,6.113
GiganticRabbit|Head|Body|0.000,4.900,-1.600|0.000,6.000,-2.339|2.985,3.148,3.052
GiganticRabbit|Ears|Head|0.000,6.700,-1.700|0.000,8.499,-1.071|2.418,3.612,1.314
GiganticRabbit|Bow|Body|0.000,4.900,-1.750|0.000,4.126,-1.491|3.000,2.524,2.698
GiganticRabbit|LegsF|Body|0.000,3.000,-1.100|0.000,1.810,-1.422|2.327,3.604,1.634
GiganticRabbit|LegsH|Body|0.000,2.600,1.500|0.019,2.117,1.080|4.326,4.140,3.857
GiganticRabbit|Tail|Body|0.000,3.200,2.800|0.013,3.321,3.132|1.571,1.514,1.691
WitchFrog|Body||0.000,0.000,-0.000|0.000,1.326,0.092|3.468,2.406,3.266
WitchFrog|hat|Body|0.000,2.350,-0.200|0.000,3.514,-0.100|3.900,2.486,3.412
WitchFrog|frontlegs|Body|0.000,0.850,-0.600|0.000,0.630,-1.043|2.799,1.102,1.301
WitchFrog|backlegs|Body|0.000,0.600,0.600|0.000,0.635,0.119|3.499,1.249,2.024
GoldenBarnOwl|Body||0.000,0.000,-0.000|-0.005,2.063,-0.011|2.498,4.004,2.310
GoldenBarnOwl|head|Body|0.000,3.750,-0.200|0.003,4.351,-0.251|2.041,1.958,2.154
GoldenBarnOwl|leftwing|Body|-0.920,3.450,-0.200|-1.125,1.664,0.402|0.627,3.735,2.272
GoldenBarnOwl|rightwing|Body|0.920,3.450,-0.200|1.117,1.662,0.402|0.642,3.732,2.272
GoldenBarnOwl|tail|Body|0.000,1.100,0.650|0.000,0.613,1.182|1.556,1.275,1.125
Foxcat|Body||0.000,0.000,-0.000|0.000,2.309,0.109|1.683,1.959,3.356
Foxcat|Head|Body|0.000,2.800,-0.950|0.000,3.968,-1.360|2.570,3.247,2.198
Foxcat|LegFL|Body|-0.420,2.400,-0.750|-0.434,1.262,-0.777|0.532,2.527,0.754
Foxcat|LegFR|Body|0.420,2.400,-0.750|0.406,1.262,-0.777|0.532,2.527,0.754
Foxcat|LegHL|Body|-0.420,2.400,1.050|-0.438,1.277,1.032|0.683,2.557,1.010
Foxcat|LegHR|Body|0.420,2.400,1.050|0.402,1.277,1.034|0.683,2.557,1.011
Foxcat|Tail1|Body|0.000,2.450,1.500|0.024,2.934,2.619|1.638,1.835,2.452
Foxcat|Tail2|Tail1|0.000,2.946,2.739|0.007,3.886,3.406|1.778,2.785,2.312
Foxcat|Tail3|Tail2|0.000,4.105,3.468|0.043,5.073,3.567|1.588,2.509,1.611
LongTailSquirrel|Body||0.000,0.000,-0.000|-0.023,1.565,0.102|1.457,1.996,2.165
LongTailSquirrel|Head|Body|0.000,2.350,-0.550|0.000,3.329,-0.836|1.870,2.223,1.670
LongTailSquirrel|LegFL|Body|-0.380,1.750,-0.450|-0.390,0.931,-0.652|0.379,1.864,0.852
LongTailSquirrel|LegFR|Body|0.380,1.750,-0.450|0.370,0.933,-0.650|0.379,1.869,0.855
LongTailSquirrel|LegHL|Body|-0.500,1.200,0.450|-0.559,0.756,0.311|0.714,1.515,1.131
LongTailSquirrel|LegHR|Body|0.500,1.200,0.450|0.528,0.770,0.320|0.718,1.543,1.155
LongTailSquirrel|Tail1|Body|0.000,1.100,0.950|0.005,1.861,2.317|1.708,2.537,2.966
LongTailSquirrel|Tail2|Tail1|0.000,2.000,2.350|-0.205,3.499,2.369|3.247,3.603,2.424
LongTailSquirrel|Tail3|Tail2|0.000,3.919,2.354|0.220,5.223,1.627|2.934,3.371,4.395
LongTailSquirrel|Tail4|Tail3|0.000,5.305,1.174|0.030,5.069,0.064|2.864,4.044,2.935
EtherealStagling|Body||0.000,0.000,-0.000|0.002,4.289,0.250|1.654,2.232,4.414
EtherealStagling|Head|Body|0.000,4.950,-1.350|0.000,7.181,-2.015|1.806,5.562,2.792
EtherealStagling|Ears|Head|0.000,8.700,-1.900|0.000,9.237,-0.899|3.510,1.340,1.914
EtherealStagling|Mane1|Head|0.000,8.150,-1.400|0.197,8.080,-0.359|3.621,1.713,2.647
EtherealStagling|Mane2|Head|0.000,6.900,-1.350|0.092,6.478,-0.002|3.480,2.077,2.776
EtherealStagling|Mane3|Head|0.000,5.650,-1.300|-0.401,5.250,0.242|3.444,2.271,2.983
EtherealStagling|LegFL|Body|-0.380,4.500,-1.000|-0.391,2.288,-1.000|0.669,4.694,0.896
EtherealStagling|LegFR|Body|0.380,4.500,-1.000|0.432,2.288,-1.000|0.704,4.694,0.896
EtherealStagling|LegHL|Body|-0.380,4.500,1.350|-0.401,2.302,1.319|0.689,4.722,1.220
EtherealStagling|LegHR|Body|0.380,4.500,1.350|0.412,2.307,1.321|0.783,4.732,1.221
EtherealStagling|Tail1|Body|0.000,4.550,1.950|-0.034,4.609,3.129|1.066,1.426,2.491
EtherealStagling|Tail2|Tail1|0.000,4.666,3.147|-0.018,3.656,4.466|1.231,2.629,2.907
EtherealStagling|Tail3|Tail2|0.000,3.600,4.400|0.014,2.985,5.814|1.225,1.805,3.215
EtherealStagling|Tail4|Tail3|0.000,3.137,5.663|0.020,4.152,6.916|1.071,2.551,2.678
]]

type Spec = { motion: string, root: Vector3, y: number, fly: boolean?, light: { any }? }
local SPECS: { [string]: Spec } = {
	StarDeer = {
		motion = "deer",
		root = Vector3.new(2, 2, 4),
		y = 4.4,
		light = { "Head", Vector3.new(0, 8.25, -2.7), Color3.fromRGB(255, 222, 150), 16, 1.1 },
	},
	GiganticRabbit = { motion = "rabbit", root = Vector3.new(3, 3, 4), y = 3.4 },
	WitchFrog = { motion = "frog", root = Vector3.new(2.2, 2, 2.4), y = 1.5 },
	GoldenBarnOwl = {
		motion = "owl",
		root = Vector3.new(2, 2, 2),
		y = 2.6,
		fly = true,
		light = { "Body", Vector3.new(0, 2.6, -1.4), Color3.fromRGB(255, 206, 96), 22, 1.5 },
	},
	Foxcat = { motion = "foxcat", root = Vector3.new(1.6, 2, 3), y = 2.3 },
	LongTailSquirrel = { motion = "squirrel", root = Vector3.new(1.6, 1.6, 2.2), y = 1.6 },
	EtherealStagling = {
		motion = "stagling",
		root = Vector3.new(1.8, 2, 4),
		y = 4.2,
		light = { "Body", Vector3.new(0, 5.4, 0), Color3.fromRGB(230, 130, 255), 14, 0.9 },
	},
}

local function vec(s: string): Vector3
	local p = string.split(s, ",")
	return Vector3.new(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0)
end

local function aura(parent: BasePart, color: Color3, rate: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Aura"
	e.Texture = "rbxassetid://133095730784250"
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.Rate = rate
	e.Lifetime = NumberRange.new(1.4, 2.6)
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 2
	e.Parent = parent
end

local M = {}
function M.build(source: Instance, atlasA: string, atlasB: string, glow: string): string
	local lib = game:GetService("ServerStorage"):FindFirstChild("Creatures") :: Folder
	local meshes: { [string]: MeshPart } = {}
	for _, d in source:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes[d.Name] = d
		end
	end
	local humTemplate = lib:FindFirstChildWhichIsA("Humanoid", true)
	assert(humTemplate, "no humanoid to copy")
	humTemplate = humTemplate:Clone()
	local built = {}
	for name, spec in SPECS do
		for _, variant in { "", "_B" } do
			local m = Instance.new("Model")
			m.Name = name .. variant
			local hrp = Instance.new("Part")
			hrp.Name = "HumanoidRootPart"
			hrp.Size = spec.root
			hrp.CFrame = CFrame.new(0, spec.y, 0)
			hrp.Transparency = 1
			hrp.CanCollide = not spec.fly
			hrp.Parent = m
			m.PrimaryPart = hrp
			m:SetAttribute("Motion", spec.motion)
			local parts: { [string]: MeshPart } = {}
			local rows = {}
			for line in string.gmatch(RIG, "[^\n]+") do
				local c = string.split(line, "|")
				if c[1] == name then
					table.insert(rows, c)
					local src = assert(meshes[`{name}_{c[2]}`], `mesh {name}_{c[2]}`)
					local p = src:Clone()
					for _, k in p:GetChildren() do
						k:Destroy()
					end
					p.Name = c[2]
					p.TextureID = ""
					p.Size = vec(c[6])
					p.CFrame = CFrame.new(vec(c[5])) * CFrame.Angles(0, math.pi, 0) -- FBX import turns the meshes round
					p.Anchored = false
					p.CanCollide = false
					p.CanTouch = false
					p.CanQuery = true
					p.Massless = true
					p.DoubleSided = true
					p.Material = Enum.Material.SmoothPlastic
					local sa: any = Instance.new("SurfaceAppearance")
					sa.ColorMap = if variant == "" then atlasA else atlasB
					sa.EmissiveMaskContent = Content.fromUri(glow)
					sa.EmissiveStrength = 0.9
					sa.Color = Color3.fromRGB(222, 218, 224) -- sits in the dusky light like the plants
					if name == "GoldenBarnOwl" then -- the whole owl glows gold: its colours light themselves
						sa.EmissiveMaskContent = Content.fromUri(sa.ColorMap)
						sa.EmissiveTint = Color3.fromRGB(255, 206, 96)
						sa.EmissiveStrength = 0.45
					end
					sa.Parent = p
					p.Parent = m
					parts[c[2]] = p
				end
			end
			local function joint(jname: string, p0: BasePart, p1: BasePart, at: Vector3, holder: Instance)
				local j = Instance.new("Motor6D")
				j.Name = jname
				j.Part0, j.Part1 = p0, p1
				j.C0 = p0.CFrame:ToObjectSpace(CFrame.new(at))
				j.C1 = p1.CFrame:ToObjectSpace(CFrame.new(at))
				j.Parent = holder
			end
			joint("Root", hrp, parts.Body, hrp.Position, hrp)
			for _, c in rows do
				if c[2] ~= "Body" then
					joint(c[2], parts[c[3]], parts[c[2]], vec(c[4]), parts.Body)
				end
			end
			if not spec.fly then
				local h = humTemplate:Clone()
				h.HipHeight = spec.y - spec.root.Y / 2
				h.Parent = m
			end
			local L = spec.light
			if L then
				local at = Instance.new("Attachment")
				at.Name = "GlowLight"
				at.Position = parts[L[1]].CFrame:PointToObjectSpace(L[2])
				at.Parent = parts[L[1]]
				local pl = Instance.new("PointLight")
				pl.Color = L[3]
				pl.Range = L[4]
				pl.Brightness = L[5]
				pl.Shadows = false
				pl.Parent = at
			end
			if name == "GoldenBarnOwl" then
				aura(parts.Body, Color3.fromRGB(255, 214, 110), 14, 0.5)
			elseif name == "EtherealStagling" then
				aura(parts.Body, Color3.fromRGB(255, 160, 240), 8, 0.4)
			end
			local old = lib:FindFirstChild(m.Name)
			if old then
				old:Destroy()
			end
			m.Parent = lib
			table.insert(built, m.Name)
		end
	end
	return table.concat(built, " ")
end
return M
