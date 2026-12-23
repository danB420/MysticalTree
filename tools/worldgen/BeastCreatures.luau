--!strict
-- Builds ServerStorage.Creatures.RuneBear and .AncientGuardian from BeastKit/Beasts.fbx (Blender: tools/beastkit).
-- Run in Studio Edit mode: require(this).build() -- the uploads below, or build(assetModel, textures)
-- Every model faces -Z with its feet on y = 0. The RIG table is written by tools/beastkit/pack.py.

local SOURCE = 122883011359944 -- Beasts.fbx, uploaded 2026-12-23
local TEXTURES: { [string]: string } = {
	RuneBear_A = "rbxassetid://101549372720671",
	AncientGuardian_A = "rbxassetid://101781132178216",
	AncientGuardian_B = "rbxassetid://90804089815503",
	AncientGuardian_C = "rbxassetid://97758043420780",
}

-- model|part|parent|pivot|centre|size|texture group (Roblox space; "Glow" parts have no texture)
local RIG = [[
RuneBear|Body||0.000,7.200,1.000|-0.001,8.365,-0.309|8.640,9.174,18.225|A
RuneBear|Head|Body|0.000,8.600,-5.200|0.000,8.528,-7.656|7.424,7.001,7.888|A
RuneBear|Jaw|Head|0.000,7.050,-8.150|0.000,6.458,-9.222|3.155,2.047,3.596|A
RuneBear|LegFL|Body|-2.600,6.900,-3.000|-2.909,4.115,-3.576|3.391,8.231,6.051|A
RuneBear|LegFR|Body|2.600,6.900,-3.000|2.909,4.115,-3.576|3.391,8.231,6.051|A
RuneBear|LegHL|Body|-2.200,6.700,4.700|-2.554,4.256,4.524|3.426,8.512,5.551|A
RuneBear|LegHR|Body|2.200,6.700,4.700|2.554,4.256,4.524|3.426,8.512,5.551|A
RuneBear|Runes|Body|0.000,7.200,1.000|-0.001,8.116,1.107|8.750,4.931,9.466|Glow
RuneBear|HeadRunes|Head|0.000,8.600,-5.200|-0.000,10.785,-8.074|1.423,1.121,1.621|Glow
AncientGuardian|Body||0.000,14.000,-0.000|0.003,18.662,-0.469|18.604,21.829,14.684|A
AncientGuardian|Head|Body|0.000,26.000,-3.600|0.000,27.317,-6.112|7.526,6.925,6.095|A
AncientGuardian|Jaw|Head|0.000,24.600,-5.600|-0.019,21.852,-7.122|6.392,5.002,3.876|A
AncientGuardian|Horn|Head|0.000,29.400,-6.600|2.835,34.122,-5.320|22.053,13.992,9.622|A
AncientGuardian|Core|Body|0.000,19.400,-4.200|-0.018,19.221,-4.109|2.904,4.130,2.527|A
AncientGuardian|ArmL|Body|-8.800,25.000,0.400|-9.945,22.481,1.062|9.147,16.464,8.427|B
AncientGuardian|ForearmL|ArmL|-12.300,16.200,1.000|-12.560,9.305,-0.068|8.622,19.901,11.642|B
AncientGuardian|LegL|Body|-3.500,13.400,0.300|-4.484,8.398,-0.703|8.703,16.796,11.541|B
AncientGuardian|ArmR|Body|8.800,25.000,0.400|9.945,22.481,1.062|9.147,16.464,8.427|B
AncientGuardian|ForearmR|ArmR|12.300,16.200,1.000|12.560,9.305,-0.068|8.622,19.901,11.642|B
AncientGuardian|LegR|Body|3.500,13.400,0.300|4.484,8.398,-0.703|8.703,16.796,11.541|B
AncientGuardian|Moss|Body|0.000,14.000,-0.000|-0.354,20.753,1.094|20.864,17.989,13.412|C
AncientGuardian|Vines|Body|0.000,14.000,-0.000|-0.154,17.157,1.103|16.933,16.181,13.193|C
AncientGuardian|GlowVeins|Body|0.000,14.000,-0.000|-0.198,19.758,0.163|10.607,11.465,11.546|Glow
AncientGuardian|Eyes|Head|0.000,26.000,-3.600|0.000,27.238,-7.338|4.642,0.497,0.622|Glow
]]

type Light = { part: string, at: Vector3, color: Color3, range: number, brightness: number, name: string }
type Spec = {
	motion: string,
	root: Vector3,
	y: number, -- height of the root's centre
	glow: { [string]: Color3 },
	lights: { Light },
}

local TEAL = Color3.fromRGB(86, 204, 196)
local AMBER = Color3.fromRGB(255, 184, 82)
local SPECS: { [string]: Spec } = {
	RuneBear = {
		motion = "bear",
		root = Vector3.new(7, 7, 13),
		y = 7.4,
		glow = { Runes = TEAL, HeadRunes = TEAL },
		lights = {
			{
				part = "Body",
				at = Vector3.new(0, 9, 1),
				color = TEAL,
				range = 20,
				brightness = 0.7,
				name = "RuneLight",
			},
		},
	},
	AncientGuardian = {
		motion = "guardian",
		root = Vector3.new(14, 15, 10),
		y = 16,
		glow = { GlowVeins = AMBER, Eyes = Color3.fromRGB(214, 150, 56) },
		lights = {
			{
				part = "Core",
				at = Vector3.new(0, 19.5, -6.4),
				color = AMBER,
				range = 26,
				brightness = 1,
				name = "CoreLight",
			},
			{
				part = "Head",
				at = Vector3.new(0, 27.4, -10),
				color = AMBER,
				range = 10,
				brightness = 0.5,
				name = "EyeLight",
			},
		},
	},
}

local function vec(s: string): Vector3
	local p = string.split(s, ",")
	return Vector3.new(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0)
end

local function template(lib: Instance): Humanoid
	for _, name in { "StarDeer", "GiganticRabbit" } do
		local h = lib:FindFirstChild(name)
			and (lib:FindFirstChild(name) :: Instance):FindFirstChildOfClass("Humanoid")
		if h then
			return h
		end
	end
	local any = lib:FindFirstChildWhichIsA("Humanoid", true)
	assert(any, "no humanoid template in ServerStorage.Creatures")
	return any
end

local M = {}
function M.build(given: Instance?, pictures: { [string]: string }?): string
	local source = given or game:GetService("AssetService"):LoadAssetAsync(SOURCE)
	local textures = pictures or TEXTURES
	local storage = game:GetService("ServerStorage")
	local lib = storage:FindFirstChild("Creatures")
	if not lib then
		error("ServerStorage.Creatures is missing")
	end
	local meshes: { [string]: MeshPart } = {}
	for _, d in source:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes[d.Name] = d
		end
	end
	local humTemplate = template(lib):Clone()
	local built: { string } = {}
	for name, spec in SPECS do
		local rows: { { string } } = {}
		for line in string.gmatch(RIG, "[^\n]+") do
			local c = string.split(line, "|")
			if c[1] == name then
				-- check everything first, so a wrong name never leaves half a creature behind
				assert(meshes[`{name}_{c[2]}`], `mesh {name}_{c[2]} is not in the import`)
				assert(spec.glow[c[2]] or textures[`{name}_{c[7]}`], `texture {name}_{c[7]} is missing`)
				table.insert(rows, c)
			end
		end
		assert(#rows > 0, `no rig rows for {name}: run tools/beastkit/pack.py`)
		local m = Instance.new("Model")
		m.Name = name
		m:SetAttribute("Motion", spec.motion)
		local hrp = Instance.new("Part")
		hrp.Name = "HumanoidRootPart"
		hrp.Size = spec.root
		hrp.CFrame = CFrame.new(0, spec.y, 0)
		hrp.Transparency = 1
		hrp.CanCollide = true
		hrp.CastShadow = false
		hrp.Parent = m
		m.PrimaryPart = hrp
		local parts: { [string]: MeshPart } = {}
		for _, c in rows do
			local p = meshes[`{name}_{c[2]}`]:Clone()
			for _, k in p:GetChildren() do
				k:Destroy()
			end
			p.Name = c[2]
			p.Size = vec(c[6])
			p.CFrame = CFrame.new(vec(c[5])) * CFrame.Angles(0, math.pi, 0) -- FBX import turns the meshes round
			p.Anchored = false
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = true
			p.Massless = true
			p.DoubleSided = false
			p.Material = Enum.Material.Fabric -- matt: SmoothPlastic facets mirror the sky and turn white
			p.Reflectance = 0
			local glow = spec.glow[c[2]]
			if glow then
				p.TextureID = ""
				p.Color = glow
				p.CastShadow = false
				p.CanQuery = false
				if c[2] == "Eyes" then -- tiny and deep in the sockets: the one neon part, in a dark amber so it doesn't bloom white
					p.Material = Enum.Material.Neon
				end
				p:SetAttribute("Glow", true)
			else
				p.TextureID = textures[`{name}_{c[7]}`]
				p.Color = Color3.new(1, 1, 1)
			end
			p.Parent = m
			parts[c[2]] = p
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
		local h = humTemplate:Clone()
		h.HipHeight = spec.y - spec.root.Y / 2
		h.Parent = m
		for _, l in spec.lights do
			local at = Instance.new("Attachment")
			at.Name = l.name
			at.Position = parts[l.part].CFrame:PointToObjectSpace(l.at)
			at.Parent = parts[l.part]
			local pl = Instance.new("PointLight")
			pl.Color = l.color
			pl.Range = l.range
			pl.Brightness = l.brightness
			pl.Shadows = false
			pl.Parent = at
		end
		local old = lib:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		m.Parent = lib
		table.insert(built, name)
	end
	humTemplate:Destroy()
	if not given then
		source:Destroy()
	end
	return table.concat(built, " ")
end
return M
