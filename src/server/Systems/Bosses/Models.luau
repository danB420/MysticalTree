--!strict
-- Models the boss system needs in ServerStorage.Creatures. The seed pod is made here; the Ancient Guardian is modelled by
-- hand (tools/forestkit), and a plain but readable stand-in is built only while that model is missing.
-- Rig rules are those of every creature: HumanoidRootPart (primary, invisible) -> Motor6D "Root" -> Body -> other joints.

local ServerStorage = game:GetService("ServerStorage")

local LowPoly = require(script.Parent.LowPoly)

local Models = {}

local BARK = Color3.fromRGB(84, 64, 66)
local BARK_LIGHT = Color3.fromRGB(122, 94, 88)
local MOSS = Color3.fromRGB(82, 122, 70)
local STONE = Color3.fromRGB(98, 92, 118)
local GLOW = Color3.fromRGB(186, 124, 255)
local POD = Color3.fromRGB(196, 74, 190)

local function joint(name: string, a: BasePart, b: BasePart, at: CFrame)
	local j = Instance.new("Motor6D")
	j.Name = name
	j.Part0, j.Part1 = a, b
	j.C0 = a.CFrame:ToObjectSpace(at)
	j.C1 = b.CFrame:ToObjectSpace(at)
	j.Parent = a
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function rootPart(m: Model, y: number, size: Vector3): Part
	local hrp = LowPoly.part(m, size, CFrame.new(0, y, 0), { color = BARK })
	hrp.Name = "HumanoidRootPart"
	hrp.Transparency = 1
	m.PrimaryPart = hrp
	return hrp
end

local function finish(m: Model, parent: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CastShadow = d.Transparency < 1
		end
	end
	m.Parent = parent
end

-- A fat bud on a knot of roots, light showing through its seams.
local function seedPod(lib: Instance)
	local m = Instance.new("Model")
	m.Name = "GuardianSeedPod"
	local hrp = rootPart(m, 3, Vector3.new(3, 6, 3))
	local body =
		LowPoly.part(m, Vector3.new(4.4, 4.6, 4.4), CFrame.new(0, 3, 0), { color = POD }, Enum.PartType.Ball)
	body.Name = "Body"
	joint("Root", hrp, body, hrp.CFrame)
	for i = 1, 5 do -- husk leaves
		local a = i / 5 * math.pi * 2
		local leaf = LowPoly.wedge(
			m,
			Vector3.new(2.2, 4.4, 1.1),
			CFrame.new(math.cos(a) * 1.75, 2.5, math.sin(a) * 1.75)
				* CFrame.Angles(0, -a - math.pi / 2, 0)
				* CFrame.Angles(math.rad(14), 0, 0),
			{ color = MOSS, vary = 0.12 }
		)
		weld(body, leaf)
		local root = LowPoly.part(
			m,
			Vector3.new(0.7, 0.7, 3.4),
			CFrame.new(math.cos(a + 0.6) * 2, 0.35, math.sin(a + 0.6) * 2)
				* CFrame.Angles(0.2, -a - 0.6 + math.pi / 2, 0),
			{ color = BARK, vary = 0.1 }
		)
		weld(body, root)
	end
	local tip = LowPoly.part(
		m,
		Vector3.new(0.9, 1.8, 0.9),
		CFrame.new(0.2, 5.6, 0) * CFrame.Angles(0.2, 0, 0.3),
		{ color = MOSS }
	)
	weld(body, tip)
	local light = Instance.new("PointLight")
	light.Color = POD
	light.Range = 14
	light.Brightness = 0.9
	light.Parent = body
	finish(m, lib)
end

-- A hunched beast of roots and stone, with a bough growing out of its brow.
local function guardianStandIn(lib: Instance)
	local m = Instance.new("Model")
	m.Name = "AncientGuardian"
	m:SetAttribute("PLACEHOLDER", true)
	local hrp = rootPart(m, 11, Vector3.new(8, 12, 8))
	local function lump(size: Vector3, cf: CFrame, color: Color3, name: string?): Part
		local p = LowPoly.part(m, size, cf, { color = color, vary = 0.06 })
		if name then
			p.Name = name
		end
		return p
	end
	local body =
		lump(Vector3.new(13, 11, 9), CFrame.new(0, 14, 1) * CFrame.Angles(math.rad(-14), 0, 0), BARK, "Body")
	joint("Root", hrp, body, hrp.CFrame)
	weld(
		body,
		lump(Vector3.new(15, 4, 8), CFrame.new(0, 19.5, 1.5) * CFrame.Angles(math.rad(-14), 0.1, 0), MOSS)
	)
	weld(body, lump(Vector3.new(8, 6, 7), CFrame.new(0, 8.4, 1.5), BARK_LIGHT))
	weld(
		body,
		lump(Vector3.new(3, 3, 0.6), CFrame.new(0, 14, -4.2) * CFrame.Angles(0, 0, math.rad(45)), GLOW)
	)
	for _, s in { -1, 1 } do
		local leg = lump(
			Vector3.new(4.6, 9, 5),
			CFrame.new(s * 3.6, 4.4, 1.6),
			BARK,
			if s < 0 then "LegR" else "LegL"
		)
		joint(leg.Name, body, leg, CFrame.new(s * 3.6, 8.5, 1.6))
		weld(leg, lump(Vector3.new(5.6, 1.8, 7), CFrame.new(s * 3.8, 0.9, 0.4), STONE))
		local arm = lump(
			Vector3.new(4.2, 11, 4.4),
			CFrame.new(s * 9, 13, -0.6),
			BARK_LIGHT,
			if s < 0 then "ArmR" else "ArmL"
		)
		joint(arm.Name, body, arm, CFrame.new(s * 8, 18, 0.5))
		weld(arm, lump(Vector3.new(5.6, 6, 5.8), CFrame.new(s * 9.4, 5.2, -1.4), STONE))
		weld(arm, lump(Vector3.new(5, 2.4, 5), CFrame.new(s * 9, 18.6, 0), MOSS))
	end
	local head = lump(Vector3.new(5.4, 5.6, 5.6), CFrame.new(0, 19, -6.2), BARK_LIGHT, "Head")
	joint("Head", body, head, CFrame.new(0, 18, -3))
	for _, s in { -1, 1 } do
		weld(head, lump(Vector3.new(1.1, 0.7, 0.3), CFrame.new(s * 1.4, 19.4, -9), GLOW))
	end
	-- the bough: it bends up and back out of the brow, with two twigs
	local at = CFrame.new(0, 21.2, -7.4) * CFrame.Angles(math.rad(-24), 0, math.rad(5))
	local last: BasePart = head
	for i, len in { 3.6, 3.2, 2.8, 2.2 } do
		local w = 1.9 - i * 0.32
		local p = lump(
			Vector3.new(w, len + 0.4, w),
			at * CFrame.new(0, len / 2, 0),
			BARK,
			if i == 2 then "Horn" else nil
		)
		weld(head, p)
		if i == 2 or i == 3 then
			local side = if i == 2 then 1 else -1
			weld(
				head,
				lump(
					Vector3.new(0.7, 2.8, 0.7),
					at * CFrame.new(side * 1.1, len * 0.8, 0) * CFrame.Angles(0, 0, math.rad(-52 * side)),
					BARK
				)
			)
			weld(head, lump(Vector3.new(1.9, 1.1, 1.9), at * CFrame.new(side * 2.4, len * 1.05, 0), MOSS))
		end
		at = at
			* CFrame.new(0, len, 0)
			* CFrame.Angles(math.rad(17), 0, math.rad(if i % 2 == 0 then -16 else 13))
		last = p
	end
	local light = Instance.new("PointLight")
	light.Name = "HornLight"
	light.Color = GLOW
	light.Range = 18
	light.Brightness = 0.7
	light.Parent = last
	finish(m, lib)
end

function Models.ensure()
	local lib = ServerStorage:FindFirstChild("Creatures")
	if not lib then
		lib = Instance.new("Folder");
		(lib :: Instance).Name = "Creatures"
		(lib :: Instance).Parent = ServerStorage
	end
	local library = lib :: Instance
	if not library:FindFirstChild("GuardianSeedPod") then
		seedPod(library)
	end
	if not library:FindFirstChild("AncientGuardian") then
		guardianStandIn(library)
	end
end

return Models
