--!strict
-- Building blocks for places made in code (the boss arena and the hidden cave): flat-shaded facets in the look of the
-- forest kit, rune stones, roots, and pieces from ServerStorage.ForestKit / PropLibrary when they are there.

local ServerStorage = game:GetService("ServerStorage")

local LowPoly = {}

export type Look = { color: Color3, material: Enum.Material?, solid: boolean?, vary: number?, thick: number? }

local rng = Random.new(20261223)

function LowPoly.shade(c: Color3, amount: number): Color3
	local k = 1 + rng:NextNumber(-amount, amount)
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local function setup(p: BasePart, look: Look)
	p.Anchored = true
	p.CanCollide = look.solid == true
	p.CanQuery = look.solid == true
	p.CanTouch = false
	p.CastShadow = look.solid == true
	p.Material = look.material or Enum.Material.SmoothPlastic
	p.Color = LowPoly.shade(look.color, look.vary or 0)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

function LowPoly.part(parent: Instance, size: Vector3, cf: CFrame, look: Look, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	setup(p, look)
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

function LowPoly.wedge(parent: Instance, size: Vector3, cf: CFrame, look: Look): WedgePart
	local p = Instance.new("WedgePart")
	setup(p, look)
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- One triangle: two wedges that share the height on the longest side. Both get one colour, so it reads as one facet.
function LowPoly.triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, look: Look)
	local ab, ac, bc = b - a, c - a, c - b
	local dab, dac, dbc = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if dab > dac and dab > dbc then
		c, a = a, c
	elseif dac > dbc and dac > dab then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-3 then
		return
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local thick = look.thick or 0.4
	local one = table.clone(look)
	one.color = LowPoly.shade(look.color, look.vary or 0)
	one.vary = 0
	LowPoly.wedge(
		parent,
		Vector3.new(thick, height, math.abs(ab:Dot(back))),
		CFrame.fromMatrix((a + b) / 2, right, up, back),
		one
	)
	LowPoly.wedge(
		parent,
		Vector3.new(thick, height, math.abs(ac:Dot(back))),
		CFrame.fromMatrix((a + c) / 2, -right, up, -back),
		one
	)
end

function LowPoly.quad(parent: Instance, a: Vector3, b: Vector3, c: Vector3, d: Vector3, look: Look)
	-- the diagonal alternates by chance, so the facets don't line up into stripes
	if rng:NextNumber() < 0.5 then
		LowPoly.triangle(parent, a, b, c, look)
		LowPoly.triangle(parent, a, c, d, look)
	else
		LowPoly.triangle(parent, a, b, d, look)
		LowPoly.triangle(parent, b, c, d, look)
	end
end

-- A skin through a grid of points: point(i, j) for i = 0..n-1 round, j = 0..m up. `look` may depend on the place.
function LowPoly.skin(
	parent: Instance,
	n: number,
	m: number,
	point: (number, number) -> Vector3,
	look: (number, number) -> Look?
)
	for j = 0, m - 1 do
		for i = 0, n - 1 do
			local k = (i + 1) % n
			local l = look(i, j)
			if l then
				LowPoly.quad(parent, point(i, j), point(k, j), point(k, j + 1), point(i, j + 1), l)
			end
		end
		task.wait() -- spread the work over a few frames
	end
end

function LowPoly.light(
	parent: Instance,
	at: Vector3,
	color: Color3,
	range: number,
	brightness: number
): PointLight
	local a = Instance.new("Part")
	a.Name = "GlowLight"
	a.Size = Vector3.one * 0.2
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide, a.CanQuery, a.CanTouch, a.CastShadow = false, false, false, false
	a.Position = at
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = a
	a.Parent = parent
	return l
end

-- A row of rods through points: roots and vines. Thickness runs from w0 to w1.
function LowPoly.root(parent: Instance, points: { Vector3 }, w0: number, w1: number, look: Look)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		if len > 0.05 then
			local w = w0 + (w1 - w0) * (i - 1) / math.max(1, #points - 2)
			LowPoly.part(
				parent,
				Vector3.new(w, w, len + w * 0.5),
				CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, 0, i * 0.9),
				look
			)
		end
	end
end

-- A standing stone with a glowing rune, like the forest's rune stones.
function LowPoly.runeStone(
	parent: Instance,
	at: CFrame,
	height: number,
	broken: boolean,
	stone: Color3,
	rune: Color3
)
	local m = Instance.new("Model")
	m.Name = "RuneStone"
	local w = height * 0.36
	local solid: Look = { color = stone, solid = true, vary = 0.06 }
	LowPoly.part(m, Vector3.new(w * 1.5, height * 0.12, w), at * CFrame.new(0, height * 0.05, 0), solid)
	local base =
		LowPoly.part(m, Vector3.new(w, height * 0.8, w * 0.55), at * CFrame.new(0, height * 0.42, 0), solid)
	base.Name = "Stone"
	if broken then
		LowPoly.wedge(
			m,
			Vector3.new(w * 0.55, height * 0.16, w),
			at * CFrame.new(0, height * 0.9, 0) * CFrame.Angles(0, math.rad(90), 0),
			solid
		)
		LowPoly.part(
			m,
			Vector3.new(w * 0.7, w * 0.5, w * 0.5),
			at * CFrame.new(w * 1.1, w * 0.2, -w * 0.5) * CFrame.Angles(0.3, 0.8, 0.4),
			solid
		)
	else
		for _, side in { 1, -1 } do
			LowPoly.wedge(
				m,
				Vector3.new(w * 0.55, height * 0.24, w / 2),
				at
					* CFrame.new(side * w / 4, height * 0.94, 0)
					* CFrame.Angles(0, math.rad(if side > 0 then -90 else 90), 0),
				solid
			)
		end
	end
	-- the rune: a diamond and a stem, on both faces
	local glow: Look = { color = rune }
	for _, side in { 1, -1 } do
		local face = at * CFrame.new(0, height * 0.52, side * w * 0.285)
		local s = w * 0.3
		for k = 0, 3 do
			LowPoly.part(
				m,
				Vector3.new(s, s * 0.16, 0.12),
				face * CFrame.Angles(0, 0, math.rad(45 + 90 * k)) * CFrame.new(0, s * 0.5, 0),
				glow
			)
		end
		LowPoly.part(
			m,
			Vector3.new(s * 0.16, height * 0.24, 0.12),
			face * CFrame.new(0, -height * 0.24, 0),
			glow
		)
	end
	LowPoly.light(m, (at * CFrame.new(0, height * 0.55, w)).Position, rune, height * 1.5, 0.7)
	m.Parent = parent
	return m
end

-- Kit pieces ---------------------------------------------------------------------------------------------

export type KitOptions = { scale: number?, height: number?, solid: boolean?, veins: number?, tint: Color3? }

local function dress(m: Model, o: KitOptions)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			if o.solid ~= nil then
				-- leaves, veins and plants never block; only trunks and rock do
				local hard = o.solid and (d.Name == "Trunk" or d.Name == "Mesh" or d.Name == "Stone")
				d.CanCollide = hard
				d.CanQuery = hard
			end
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if o.tint and sa and string.sub(d.Name, 1, 4) == "Vein" then
				pcall(function()
					(sa :: any).EmissiveTint = o.tint
				end)
			end
		end
	end
	if o.veins then
		m:SetAttribute("Veins", o.veins) -- Controllers/VeinPulse sends light through its ridges
	end
end

-- A model of the forest kit standing at cf (kit models have their origin on the ground), or nil without the kit.
function LowPoly.kit(kind: string, cf: CFrame, parent: Instance, options: KitOptions?): Model?
	local lib = ServerStorage:FindFirstChild("ForestKit")
	local src = lib and lib:FindFirstChild(kind)
	if not src or not src:IsA("Model") then
		return nil
	end
	local o: KitOptions = options or {}
	local m = src:Clone()
	if o.scale then
		m:ScaleTo(o.scale)
	end
	m:PivotTo(cf)
	dress(m, o)
	m.Parent = parent
	return m
end

-- A model of the prop library, sized by height and set on the ground at cf, or nil when it isn't there.
function LowPoly.prop(kind: string, cf: CFrame, parent: Instance, options: KitOptions?): Model?
	local src: Instance? = nil
	for _, name in { "HubKit", "PropLibrary" } do
		local lib = ServerStorage:FindFirstChild(name)
		src = src or (lib and lib:FindFirstChild(kind))
	end
	if not src or not src:IsA("Model") then
		return nil
	end
	local o: KitOptions = options or {}
	local m = src:Clone()
	local collider = m:FindFirstChild("TrunkMesh") -- sits at the origin in mesh space and would spoil the bounds
	if collider then
		collider:Destroy()
	end
	local _, size = m:GetBoundingBox()
	if o.height and size.Y > 0.01 then
		m:ScaleTo(m:GetScale() * o.height / size.Y)
	end
	m:PivotTo(cf)
	local box, s = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, cf.Position.Y - (box.Position.Y - s.Y / 2), 0))
	dress(m, o)
	m.Parent = parent
	return m
end

return LowPoly
