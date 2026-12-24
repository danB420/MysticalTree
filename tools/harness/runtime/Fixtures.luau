--!nolint
-- Minimal world content: characters, creature templates and the World folder. Everything else (stations, plots,
-- chests, food) must come from the systems' own stand-ins, as docs/CONTRACTS.md requires.

local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame

local Fixtures = {}

local function part(rt, parent, name, size, at, class)
	local p = rt.I.create(class or "Part", name)
	p.Size = size
	p.CFrame = CF.new(at)
	rt.I.setParent(p, parent)
	return p
end

function Fixtures.character(rt, name)
	local I = rt.I
	local char = I.create("Model", name)
	local root = part(rt, char, "HumanoidRootPart", V3.new(2, 2, 1), V3.new(0, 3, 0))
	for _, spec in {
		{ "Head", 0, 1.5, 0 }, { "UpperTorso", 0, 0.2, 0 }, { "LowerTorso", 0, -0.8, 0 },
		{ "RightHand", 1.5, -1, 0 }, { "LeftHand", -1.5, -1, 0 }, { "RightUpperArm", 1.5, 0.5, 0 },
		{ "LeftUpperArm", -1.5, 0.5, 0 }, { "RightLowerArm", 1.5, -0.3, 0 }, { "LeftLowerArm", -1.5, -0.3, 0 },
		{ "RightFoot", 0.5, -2.8, 0 }, { "LeftFoot", -0.5, -2.8, 0 }, { "RightUpperLeg", 0.5, -1.5, 0 },
		{ "LeftUpperLeg", -0.5, -1.5, 0 }, { "RightLowerLeg", 0.5, -2.2, 0 }, { "LeftLowerLeg", -0.5, -2.2, 0 },
	} do
		part(rt, char, spec[1], V3.new(1, 1, 1), V3.new(spec[2], 3 + spec[3], spec[4]), "MeshPart")
	end
	local att = I.create("Attachment", "RootAttachment")
	I.setParent(att, root)
	char.PrimaryPart = root
	local hum = I.create("Humanoid")
	I.setParent(I.create("Animator"), hum)
	I.setParent(hum, char)
	return char
end

function Fixtures.creature(rt, modelName, flies)
	local I = rt.I
	local m = I.create("Model", modelName)
	local root = part(rt, m, "HumanoidRootPart", V3.new(2, 2, 3), V3.new(0, 2, 0))
	part(rt, m, "Body", V3.new(2, 2, 3), V3.new(0, 2, 0), "MeshPart")
	m.PrimaryPart = root
	if flies then
		I.setParent(I.create("AnimationController"), m)
	else
		local hum = I.create("Humanoid")
		I.setParent(I.create("Animator"), hum)
		I.setParent(hum, m)
	end
	return m
end

function Fixtures.world(rt)
	local I = rt.I
	local world = I.create("Folder", "World")
	for _, name in { "HomeTreeHub", "EnchantedForest" } do
		I.setParent(I.create("Folder", name), world)
	end
	I.setParent(world, rt.workspace)
	-- one template per species modelName
	local ok, species = pcall(function()
		return rt:shared("Content.Species")
	end)
	if not ok then
		rt.harnessWarn(`creature templates: {tostring(species)}`)
	end
	local lib = I.create("Folder", "Creatures")
	if ok then
		for _, def in species do
			if type(def) == "table" and def.modelName and not I.findFirstChild(lib, def.modelName) then
				I.setParent(Fixtures.creature(rt, def.modelName, def.locomotion == "Fly"), lib)
			end
		end
	end
	I.setParent(lib, rt.service("ServerStorage"))
end

return Fixtures
