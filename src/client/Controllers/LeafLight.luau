--!strict
-- Light that falls through the gaps of the Enchanted Forest's leaf roof: a small pool of faint beams near the camera,
-- pale gold by day and pale blue by night, and how open the sky is above the camera (ForestSky.Open).
-- Leaves cannot be hit by raycasts, so gaps are found from the crowns: every Leaves mesh counts as an ellipse seen
-- from above. The same place always has the same shafts (hashed squares).

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local ForestSky = require(script.Parent.ForestSky)
local Moods = require(game:GetService("ReplicatedStorage").Shared.Config.ForestSky)

local S, O = Moods.Shafts, Moods.Opening
local LOOK = 0.5 -- seconds between two searches for gaps
local RENEW = 3 -- least seconds between two fresh surveys while trees stream in
local DROP = 320 -- longest shaft
local BUCKET = 64
local TAU = math.pi * 2

export type Crown = { x: number, y: number, z: number, cos: number, sin: number, rx: number, rz: number }
export type Crowns = { [number]: { Crown } }
export type Spot = { x: number, y: number, z: number, width: number, seen: number }
type Slot = { spot: Spot?, level: number, shown: number, top: Attachment, foot: Attachment, beams: { Beam } }

local LeafLight = {}

-- Pure part: no instances ----------------------------------------------------------------------------------
local function bucket(ix: number, iz: number): number
	return ix * 65536 + iz
end

local function eachBucket(c: Crown, visit: (number) -> ())
	local r = math.max(c.rx, c.rz)
	for ix = (c.x - r) // BUCKET, (c.x + r) // BUCKET do
		for iz = (c.z - r) // BUCKET, (c.z + r) // BUCKET do
			visit(bucket(ix, iz))
		end
	end
end

function LeafLight.add(crowns: Crowns, c: Crown)
	eachBucket(c, function(k)
		local l = crowns[k]
		if l then
			table.insert(l, c)
		else
			crowns[k] = { c }
		end
	end)
end

function LeafLight.remove(crowns: Crowns, c: Crown)
	eachBucket(c, function(k)
		local l = crowns[k]
		local i = l and table.find(l, c)
		if i then
			table.remove(l, i)
			if #l == 0 then
				crowns[k] = nil
			end
		end
	end)
end

-- Height of the highest crown above x, z; nil = open sky.
function LeafLight.roof(crowns: Crowns, x: number, z: number): number?
	local l = crowns[bucket(x // BUCKET, z // BUCKET)]
	local best: number? = nil
	if l then
		for _, c in l do
			local dx, dz = x - c.x, z - c.z
			local u = (dx * c.cos + dz * c.sin) / c.rx
			local v = (dz * c.cos - dx * c.sin) / c.rz
			if u * u + v * v < 1 and (not best or c.y > best) then
				best = c.y
			end
		end
	end
	return best
end

-- Share of open sky round x, z (0..1).
function LeafLight.openness(crowns: Crowns, x: number, z: number, radius: number): number
	local open = 0
	for i = 0, 15 do
		local r = radius * math.sqrt((i + 0.5) / 16)
		local a = i * 2.39996 -- even spread over a disc
		if not LeafLight.roof(crowns, x + math.cos(a) * r, z + math.sin(a) * r) then
			open += 1
		end
	end
	return open / 16
end

local function hash(a: number, b: number, c: number): number -- 0..1
	local n = bit32.bxor((a + 5000) * 73856, (b + 5000) * 19349, c * 83492 + 77)
	n = bit32.band(bit32.bxor(n, bit32.rshift(n, 13)) * 48271, 0xFFFFFFFF)
	n = bit32.band(bit32.bxor(n, bit32.rshift(n, 15)) * 69621, 0xFFFFFFFF)
	return bit32.bxor(n, bit32.rshift(n, 16)) / 4294967296
end

-- The gap in the roof of one square, or nil: free above, but with leaves all round it.
function LeafLight.gap(crowns: Crowns, ix: number, iz: number): Spot?
	for try = 1, S.Tries do
		local x, z = (ix + hash(ix, iz, try * 2)) * S.Cell, (iz + hash(ix, iz, try * 2 + 1)) * S.Cell
		local free = LeafLight.roof(crowns, x, z) == nil
		for i = 0, 5 do
			if not free then
				break
			end
			local a = i / 6 * TAU
			free = LeafLight.roof(crowns, x + math.cos(a) * S.Gap, z + math.sin(a) * S.Gap) == nil
		end
		if free then
			local n, sum = 0, 0
			for i = 0, 7 do
				local a = i / 8 * TAU
				local y = LeafLight.roof(crowns, x + math.cos(a) * S.Rim, z + math.sin(a) * S.Rim)
				if y then
					n += 1
					sum += y
				end
			end
			if n >= S.RimLeaves then
				local w = S.Width
				return {
					x = x,
					y = sum / n,
					z = z,
					width = w.Min + (w.Max - w.Min) * hash(ix, iz, 1),
					seen = 0,
				}
			end
		end
	end
	return nil
end

-- 0 outside edge a, 1 beyond edge b
local function ramp(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Instances ------------------------------------------------------------------------------------------------
local function crownOf(p: BasePart): Crown
	local right, size = p.CFrame.RightVector, p.Size
	local flat = math.max(math.sqrt(right.X * right.X + right.Z * right.Z), 1e-3)
	return {
		x = p.Position.X,
		y = p.Position.Y,
		z = p.Position.Z,
		cos = right.X / flat,
		sin = right.Z / flat,
		rx = math.max(size.X * 0.5 * S.Fill, 0.1),
		rz = math.max(size.Z * 0.5 * S.Fill, 0.1),
	}
end

local function makeSlot(holder: BasePart): Slot
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Parent, foot.Parent = holder, holder
	local beams = {}
	for _ in S.Layers do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = top, foot
		b.FaceCamera = true
		b.Segments = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, S.Transparency),
			NumberSequenceKeypoint.new(0.65, S.Transparency),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.Brightness = 0
		b.Enabled = false
		b.Parent = holder
		table.insert(beams, b)
	end
	return { spot = nil, level = 0, shown = 0, top = top, foot = foot, beams = beams }
end

local function show(slot: Slot, brightness: number)
	if math.abs(brightness - slot.shown) < 0.01 and (brightness > 0 or slot.shown == 0) then
		return
	end
	slot.shown = brightness
	for _, b in slot.beams do
		b.Brightness = brightness
		b.Enabled = brightness > 0
	end
end

function LeafLight.start()
	local world = workspace:WaitForChild("World", 30)
	local forest = world and world:WaitForChild("EnchantedForest", 60)
	local trees = forest and forest:WaitForChild("Trees", 60)
	if not trees then
		return
	end

	local crowns: Crowns = {}
	local known: { [Instance]: Crown } = {}
	local cells: { [number]: Spot | false } = {} -- squares already searched
	local changed = false -- trees streamed in or out since the last search
	local function track(d: Instance)
		if d.Name == "Leaves" and d:IsA("BasePart") and not known[d] then
			local c = crownOf(d)
			known[d] = c
			LeafLight.add(crowns, c)
			changed = true
		end
	end
	trees.DescendantAdded:Connect(track)
	trees.DescendantRemoving:Connect(function(d)
		local c = known[d]
		if c then
			known[d] = nil
			LeafLight.remove(crowns, c)
			changed = true
		end
	end)
	for _, d in trees:GetDescendants() do
		track(d)
	end

	local holder = Instance.new("Part")
	holder.Name = "LeafLight"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = false, false, false, false
	holder.CFrame = CFrame.identity
	holder.Parent = workspace
	local slots: { Slot } = {}
	for _ = 1, S.Count do
		table.insert(slots, makeSlot(holder))
	end

	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }

	local function place(slot: Slot, spot: Spot): boolean
		local sun = Lighting:GetSunDirection()
		local flat = math.max(math.sqrt(sun.X * sun.X + sun.Z * sun.Z), 1e-3)
		local k = math.tan(math.rad(S.Lean)) / flat
		local from = Vector3.new(spot.x, spot.y, spot.z)
		local hit = workspace:Raycast(from, Vector3.new(-sun.X * k, -1, -sun.Z * k) * DROP, ground)
		if not hit or hit.Distance < 15 then
			return false
		end
		slot.spot = spot
		slot.top.Position, slot.foot.Position = from, hit.Position
		for i, b in slot.beams do
			local w = spot.width * S.Layers[i]
			b.Width0, b.Width1 = w, w * S.Spread
		end
		return true
	end

	local function look(ix: number, iz: number): Spot?
		local k = bucket(ix, iz)
		local old = cells[k]
		if old == nil then
			local spot = LeafLight.gap(crowns, ix, iz)
			if spot then
				cells[k] = spot
			else
				cells[k] = false
			end
			return spot
		end
		return old or nil
	end

	local round = 0
	local surveyed = -RENEW
	local isNight: boolean? = nil
	-- keeps the shafts that still have their gap and gives free beams to the nearest new gaps
	local function search(cam: Vector3)
		if changed and os.clock() - surveyed > RENEW then
			changed = false
			surveyed = os.clock()
			table.clear(cells)
		end
		round += 1
		for _, slot in slots do
			local spot = slot.spot
			if spot then
				local ix, iz = spot.x // S.Cell, spot.z // S.Cell
				local now = look(ix, iz)
				if now and now.x == spot.x and now.z == spot.z then
					now.seen = round
					spot.seen = round
				end
			end
		end
		while true do
			local free: Slot? = nil
			for _, slot in slots do
				if not slot.spot then
					free = slot
					break
				end
			end
			if not free then
				return
			end
			local best: Spot?, bestD = nil, S.Range
			for ix = (cam.X - S.Range) // S.Cell, (cam.X + S.Range) // S.Cell do
				for iz = (cam.Z - S.Range) // S.Cell, (cam.Z + S.Range) // S.Cell do
					local spot = look(ix, iz)
					if spot and spot.seen ~= round then
						local dx, dz = spot.x - cam.X, spot.z - cam.Z
						local d = math.sqrt(dx * dx + dz * dz)
						if d < bestD then
							best, bestD = spot, d
						end
					end
				end
			end
			if not best then
				return
			end
			best.seen = round
			place(free, best)
		end
	end

	local wait = 0
	local open = 0
	RunService.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera.CFrame.Position
		local night = ForestSky.Dark >= 0.5
		if night ~= isNight then -- all shafts are out at this moment
			isNight = night
			local color = ColorSequence.new(if night then S.Night else S.Day)
			for _, slot in slots do
				slot.spot, slot.level = nil, 0
				show(slot, 0)
				for _, b in slot.beams do
					b.Color = color
				end
			end
		end
		wait -= dt
		if wait <= 0 then
			wait = LOOK
			if next(known) then
				search(cam)
				open = ramp(O.From, O.Full, LeafLight.openness(crowns, cam.X, cam.Z, O.Radius))
			end
		end
		ForestSky.Open += (open - ForestSky.Open) * (1 - math.exp(-dt / O.Seconds))

		local strength = math.abs(1 - 2 * ForestSky.Dark) * (if night then S.NightStrength else S.DayStrength)
		for _, slot in slots do
			local spot = slot.spot
			if spot then
				local wanted = spot.seen == round
				slot.level = math.clamp(slot.level + (if wanted then dt else -dt) / S.FadeSeconds, 0, 1)
				local dx, dz = spot.x - cam.X, spot.z - cam.Z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > S.Range + 8 or (slot.level == 0 and not wanted) then
					slot.spot, slot.level = nil, 0
					show(slot, 0)
				else
					-- distance to the leaning shaft at the height of the camera
					local top, foot = slot.top.Position, slot.foot.Position
					local h = math.clamp((top.Y - cam.Y) / (top.Y - foot.Y), 0, 1)
					local sx, sz = top.X + (foot.X - top.X) * h - cam.X, top.Z + (foot.Z - top.Z) * h - cam.Z
					local near = ramp(S.Near.Min, S.Near.Max, math.sqrt(sx * sx + sz * sz))
					show(slot, slot.level * strength * near * (1 - ramp(S.Range * 0.65, S.Range, d)))
				end
			end
		end
	end)
end

return LeafLight
