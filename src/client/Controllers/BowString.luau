--!strict
-- The string and the arrow of a bow. The string runs from both limb tips to the drawing hand while it holds on, and
-- trembles back to straight when let go; the arrow lies between the string and the bow until that moment. Drawn from
-- where the hands really are, after the simulation, so nothing ever floats beside them. Local only.

local ARROW = 2.9 -- studs from nock to point
local STRING = 0.05

export type Bow = {
	char: Model,
	model: Instance,
	body: BasePart,
	top: Attachment,
	bottom: Attachment,
	still: BasePart?, -- the straight string that comes with the model, for everything that doesn't animate
	stillAlpha: number,
	upper: BasePart,
	lower: BasePart,
	arrow: { { part: BasePart, at: CFrame } },
	shown: boolean,
	held: number, -- 0..1: the hand has the string
	loosed: number, -- seconds since it was let go
	depth: number, -- how far it was drawn then
	tip: Vector3?,
}

local BowString = {}

local folder: Folder? = nil

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "BowStrings"
		f.Parent = workspace
		folder = f
	end
	p.Parent = folder
	return p
end

-- An arrow in its own space: the nock at the origin, the point ahead (-Z).
local function buildArrow(scale: number, color: Color3): { { part: BasePart, at: CFrame } }
	local out = {}
	local function add(size: Vector3, at: CFrame, c: Color3, material: Enum.Material?)
		table.insert(out, { part = part("Arrow", size * Vector3.new(scale, scale, 1), c, material), at = at })
	end
	local pale = color:Lerp(Color3.new(1, 1, 1), 0.45)
	add(
		Vector3.new(0.08, 0.08, ARROW - 0.3),
		CFrame.new(0, 0, -(ARROW - 0.3) / 2),
		Color3.fromRGB(126, 88, 58)
	)
	-- a leaf-shaped head: two crossed diamonds
	for n = 0, 1 do
		local turn = CFrame.Angles(0, 0, n * math.pi / 2)
		add(
			Vector3.new(0.05, 0.2, 0.2),
			CFrame.new(0, 0, -ARROW + 0.26) * turn * CFrame.Angles(math.pi / 4, 0, 0),
			Color3.fromRGB(206, 214, 230),
			Enum.Material.Metal
		)
	end
	for n = 0, 2 do
		add(
			Vector3.new(0.03, 0.2, 0.5),
			CFrame.new(0, 0, -0.4) * CFrame.Angles(0, 0, n * math.pi * 2 / 3) * CFrame.new(0, 0.12, 0),
			if n == 0 then color else pale
		)
	end
	return out
end

local function show(b: Bow, visible: boolean)
	if b.shown ~= visible then
		b.shown = visible
		for _, a in b.arrow do
			a.part.Transparency = if visible then 0 else 1
		end
	end
end

-- nil for a weapon without a string of its own.
function BowString.new(char: Model, model: Instance, color: Color3): Bow?
	local body = model:FindFirstChild("Body")
	local top = body and body:FindFirstChild("StringTop")
	local bottom = body and body:FindFirstChild("StringBottom")
	if
		not (
			body
			and body:IsA("BasePart")
			and top
			and top:IsA("Attachment")
			and bottom
			and bottom:IsA("Attachment")
		)
	then
		return nil
	end
	local still = model:FindFirstChild("String") :: BasePart?
	local tone = if still then still.Color else Color3.fromRGB(190, 166, 130)
	local stillAlpha = if still then still.Transparency else 0
	if still then
		still.Transparency = 1
	end
	local b: Bow = {
		char = char,
		model = model,
		body = body,
		top = top,
		bottom = bottom,
		still = still,
		stillAlpha = stillAlpha,
		upper = part("String", Vector3.new(STRING, STRING, 1), tone),
		lower = part("String", Vector3.new(STRING, STRING, 1), tone),
		arrow = buildArrow(if (top.Position - bottom.Position).Magnitude > 5.4 then 1.35 else 1, color),
		shown = true,
		held = 0,
		loosed = math.huge,
		depth = 0,
		tip = nil,
	}
	show(b, false)
	return b
end

function BowString.destroy(b: Bow)
	b.upper:Destroy()
	b.lower:Destroy()
	for _, a in b.arrow do
		a.part:Destroy()
	end
	if b.still and b.still.Parent then
		b.still.Transparency = b.stillAlpha
	end
end

local function stretch(p: BasePart, a: Vector3, b: Vector3)
	local d = (b - a).Magnitude
	if d > 1e-3 then
		p.Size = Vector3.new(STRING, STRING, d)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
end

-- `held` 0..1 = how firmly the right hand has the string, `grip` = the frame of the bow's grip (+Y up the bow, -Z ahead).
function BowString.update(b: Bow, grip: CFrame, held: number, hand: Vector3?, dt: number)
	local top, bottom = b.top.WorldPosition, b.bottom.WorldPosition
	local middle = grip:PointToObjectSpace((top + bottom) / 2)
	local rest = Vector3.new(0, 0, middle.Z)
	local nock = rest
	local on = held > 0.5 and hand ~= nil
	if on and hand then
		local at = grip:PointToObjectSpace(hand)
		nock = Vector3.new(at.X, at.Y, math.max(at.Z, rest.Z))
		b.depth = nock.Z - rest.Z
		b.loosed = 0
	else
		b.loosed += dt
		if b.loosed < 0.35 then -- it sings
			nock = rest
				+ Vector3.new(0, 0, 0.16 * b.depth * math.cos(b.loosed * 150) * math.exp(-b.loosed * 13))
		end
	end
	b.held = if on then 1 else 0
	local point = grip * nock
	stretch(b.upper, top, point)
	stretch(b.lower, bottom, point)
	show(b, on)
	if on then
		-- it rests on the hand that holds the bow
		local over = grip * Vector3.new(0, 0.16, 0)
		local cf = CFrame.lookAt(point, over, grip.UpVector)
		b.tip = cf * Vector3.new(0, 0, -ARROW)
		for _, a in b.arrow do
			a.part.CFrame = cf * a.at
		end
	end
end

return BowString
