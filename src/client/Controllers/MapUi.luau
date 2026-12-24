--!strict
-- The map (key M, or the dock): a drawn parchment of the Home Tree and the Enchanted Forest. Paths, water and trees
-- appear where the player has walked, the rest lies under mist; named regions read ??? until found, secrets show
-- nothing at all. Marks the player, the party and a running wild surge. MapUi.toggle() for the dock.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EventsConfig = require(Shared.Config.Events)
local Hub = require(Shared.Config.Hub)
local Places = require(Shared.Content.Places)
local GuideArrow = require(script.Parent.GuideArrow)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer :: Player

local SCALE = 0.366 -- map pixels per stud
local ORIGIN = Vector2.new(112, 279) -- the Mother Tree on the sheet
local SHEET = Vector2.new(512, 558)
local GUIDE_SECONDS = 40
local CELL = EventsConfig.MapCell

local PAPER = Color3.fromRGB(224, 206, 166)
local MIST = Color3.fromRGB(211, 192, 152)
local LAND = Color3.fromRGB(190, 188, 134)
local EARTH = Color3.fromRGB(158, 124, 84)
local INK = Color3.fromRGB(74, 54, 40)
local WATER = Color3.fromRGB(118, 158, 170)
local GROVE = Color3.fromRGB(112, 128, 78)

local MapUi = {}

local window: UiKit.Window
local sheet: Frame
local mist: { [string]: Frame } = {}
local names: { [string]: TextLabel } = {}
local pins: { [string]: Frame } = {}
local me: TextLabel
local groves: { [number]: Frame } = {}
local surgePin: TextLabel
local friends: { [number]: TextLabel } = {}
local side: ScrollingFrame
local drawn = ""

local function at(world: Vector3): Vector2
	return ORIGIN + Vector2.new(world.X, world.Z) * SCALE
end

local function dot(pos: Vector2, size: number, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(pos.X, pos.Y)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = sheet
	return f
end

local function stroke(a: Vector2, b: Vector2, width: number, color: Color3, z: number)
	local d = b - a
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	local mid = (a + b) / 2
	f.Position = UDim2.fromOffset(mid.X, mid.Y)
	f.Size = UDim2.fromOffset(d.Magnitude + width * 0.6, width)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	UiKit.corner(f, math.ceil(width / 2))
	f.Parent = sheet
end

local function mark(text: string, pos: Vector2, size: number, color: Color3, z: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromOffset(pos.X, pos.Y)
	l.Size = UDim2.fromOffset(150, size + 6)
	l.Font = UiKit.Font.title
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.ZIndex = z
	l.Parent = sheet
	return l
end

-- Drawing the sheet (once) -------------------------------------------------------------------------------------

local function drawLand()
	local F = Places.Forest
	local slope = math.tan(math.rad(F.halfAngle))
	local step = 12
	local x = F.inner * math.cos(math.rad(F.halfAngle))
	while x < F.outer do
		local mid = x + step / 2
		local outer = math.min(mid * slope, math.sqrt(math.max(0, F.outer ^ 2 - mid ^ 2)))
		local inner = if mid < F.inner then math.sqrt(F.inner ^ 2 - mid ^ 2) else 0
		-- a wavering hand-drawn edge
		outer += math.sin(mid * 0.05) * 5 + math.sin(mid * 0.017) * 6
		if outer > inner then
			local function strip(z0: number, z1: number)
				local a, b = at(Vector3.new(x, 0, z0)), at(Vector3.new(x + step, 0, z1))
				local f = Instance.new("Frame")
				f.Position = UDim2.fromOffset(a.X, a.Y)
				f.Size = UDim2.fromOffset(b.X - a.X + 1, b.Y - a.Y)
				f.BackgroundColor3 = LAND
				f.BorderSizePixel = 0
				f.ZIndex = 2
				f.Parent = sheet
			end
			if inner > 0 then
				strip(-outer, -inner)
				strip(inner, outer)
			else
				strip(-outer, outer)
			end
		end
		x += step
	end
end

local function drawLines(lines: { { Vector3 } }, width: number, color: Color3, z: number)
	for _, points in lines do
		for i = 2, #points do
			stroke(at(points[i - 1]), at(points[i]), width, color, z)
		end
	end
end

local function nearLine(p: Vector3, within: number): boolean
	for _, lines in { Places.Paths, Places.Streams } do
		for _, points in lines do
			for i = 2, #points do
				local a, b = points[i - 1], points[i]
				local ab = b - a
				local t = math.clamp((p - a):Dot(ab) / math.max(1, ab:Dot(ab)), 0, 1)
				if (a + ab * t - p).Magnitude < within then
					return true
				end
			end
		end
	end
	return false
end

local function drawTrees()
	local rng = Random.new(41) -- the same little trees every time
	local F = Places.Forest
	local lake = Places.ById.ef_lotus_lake
	for _ = 1, 170 do
		local r = math.sqrt(rng:NextNumber((F.inner + 40) ^ 2, (F.outer - 30) ^ 2))
		local p = Hub.polar(r, rng:NextNumber(-F.halfAngle + 3, F.halfAngle - 3))
		if not nearLine(p, 26) and (p - lake.centre).Magnitude > F.lakeRadius + 22 then
			local s = at(p)
			local size = rng:NextInteger(8, 13)
			local crown = dot(s, size, GROVE:Lerp(LAND, rng:NextNumber(0, 0.45)), 4)
			crown.Size = UDim2.fromOffset(size, size - 1)
		end
	end
end

local function drawHub()
	local river = dot(ORIGIN, 278 * 2 * SCALE, WATER, 2)
	river.Name = "RingRiver"
	dot(ORIGIN, 248 * 2 * SCALE, Color3.fromRGB(202, 200, 148), 3)
	stroke(at(Hub.polar(238, 0)), at(Hub.polar(292, 0)), 6, EARTH, 5) -- the bridge
	dot(ORIGIN, 46, GROVE, 4)
	dot(ORIGIN + Vector2.new(-4, -5), 32, GROVE:Lerp(PAPER, 0.25), 4)
	dot(ORIGIN, 11, EARTH, 5)
	local title = mark("Home Tree", ORIGIN + Vector2.new(0, 38), 19, INK, 8)
	title.TextStrokeColor3 = PAPER
	title.TextStrokeTransparency = 0.3
	for panel, def in Hub.Stations do
		local d = dot(at(def.at), 7, INK, 6)
		d.Name = panel
	end
	-- the six groves the tree carries, along their root path
	local last: Vector2? = nil
	for i = 1, Hub.PlotCount do
		local s = at(Hub.plotCentre(i))
		if last then
			stroke(last, s, 2, EARTH, 5)
		end
		last = s
		groves[i] = dot(s, 9, GROVE:Lerp(PAPER, 0.45), 6)
		groves[i].Name = `Grove{i}`
	end
end

local function drawMist()
	local F = Places.Forest
	for x = 2, math.ceil(F.outer / CELL) do
		for z = -9, 8 do
			local c = Vector3.new((x + 0.5) * CELL, 0, (z + 0.5) * CELL)
			local r = c.Magnitude
			local angle = math.deg(math.atan2(math.abs(c.Z), c.X))
			if r > F.inner - 20 and r < F.outer + 70 and angle < F.halfAngle + 8 then
				local blob = dot(at(c), CELL * 1.72 * SCALE, MIST, 7)
				blob.BackgroundTransparency = 0.04
				mist[`{x}:{z}`] = blob
			end
		end
	end
end

local function drawCompass()
	local c = Vector2.new(46, SHEET.Y - 52)
	dot(c, 46, INK, 8)
	dot(c, 42, PAPER, 8)
	for i = 0, 3 do
		local a = math.rad(i * 90 - 90)
		local tip = c + Vector2.new(math.cos(a), math.sin(a)) * 16
		stroke(c, tip, if i == 0 then 4 else 2, INK, 9)
	end
	mark("N", c + Vector2.new(0, -32), 16, INK, 9)
end

local function drawPlaces()
	for _, place in Places.List do
		local p = at(place.mapAt or place.centre)
		local pin = dot(p, 12, UiKit.Color.gold, 9)
		pin.Rotation = 45
		local c = pin:FindFirstChildOfClass("UICorner")
		if c then
			c.CornerRadius = UDim.new(0, 2)
		end
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = 1.5
		s.Parent = pin
		pin.Visible = false
		pins[place.id] = pin
		local label = mark("???", p + Vector2.new(0, 16), 18, INK, 10)
		label.TextStrokeColor3 = PAPER
		label.TextStrokeTransparency = 0.2
		label.Visible = false
		names[place.id] = label
	end
end

-- State --------------------------------------------------------------------------------------------------------

local function renderSide(discovered: { [string]: any })
	UiKit.clear(side)
	local found = 0
	for _, place in Places.List do
		if discovered[place.id] then
			found += 1
		end
	end
	UiKit.text(side, "Enchanted Forest", { size = 22, title = true, order = 1 })
	UiKit.text(
		side,
		`{found} of {#Places.List} places found`,
		{ size = 14, color = UiKit.Color.dim, order = 2 }
	)
	local order = 3
	for _, place in Places.List do
		local known = discovered[place.id] ~= nil
		if known or place.kind == "subregion" then
			order += 1
			local c = UiKit.card(side, if known then UiKit.Color.gold else UiKit.Color.line, false, function()
				if known then
					GuideArrow.show(`place:{place.id}`, GUIDE_SECONDS)
					window.close()
				end
			end)
			c.Size = UDim2.new(1, -12, 0, UiKit.tap(50))
			c.LayoutOrder = order
			local name = UiKit.text(c, if known then place.name else "???", {
				size = 15,
				bold = true,
				wrap = false,
				color = if known then UiKit.Color.parchment else UiKit.Color.dim,
			})
			name.Position = UDim2.fromOffset(12, 5)
			name.Size = UDim2.new(1, -20, 0, 20)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local under = UiKit.text(c, if known then "Show the way" else "Not found yet", {
				size = 13,
				wrap = false,
				color = if known then UiKit.Color.gold else UiKit.Color.dim,
			})
			under.Position = UDim2.fromOffset(12, 26)
			under.Size = UDim2.new(1, -20, 0, 18)
		end
	end
	if found < #Places.List then
		UiKit.text(side, "The forest keeps a few secrets no map will show.", {
			size = 13,
			color = UiKit.Color.dim,
			order = 90,
		})
	end
end

local function render()
	local world = State.current and State.current.world
	if not world then
		return
	end
	local discovered = world.discovered or {}
	local explored = tostring(world.explored or "")
	local keys = {}
	for id in discovered do
		table.insert(keys, id)
	end
	table.sort(keys)
	local now = `{#explored}|{table.concat(keys, ",")}`
	if now == drawn then
		return
	end
	drawn = now
	local seen: { [string]: boolean } = {}
	for key in explored:gmatch("%S+") do
		seen[key] = true
	end
	for key, blob in mist do
		blob.Visible = not seen[key]
	end
	for _, place in Places.List do
		local known = discovered[place.id] ~= nil
		pins[place.id].Visible = known
		names[place.id].Visible = known or place.kind == "subregion"
		names[place.id].Text = if known then place.name else "???"
	end
	renderSide(discovered)
end

local function place(label: TextLabel, root: BasePart?): boolean
	local p = root and root.Position
	-- the arena and other far-off places have no spot on this map
	if not p or p.X < -300 or p.X > Places.Forest.outer + 40 or math.abs(p.Z) > 780 then
		label.Visible = false
		return false
	end
	local s = at(p)
	label.Position = UDim2.fromOffset(s.X, s.Y)
	label.Visible = true
	return true
end

local function rootOf(who: Player?): BasePart?
	local char = who and who.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function follow()
	local root = rootOf(player)
	local plot = State.current and State.current.plot
	for i, d in groves do -- your own grove shines
		d.BackgroundColor3 = if plot and plot.index == i then UiKit.Color.gold else GROVE:Lerp(PAPER, 0.45)
	end
	if place(me, root) and root then
		local look = root.CFrame.LookVector
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))
	end
	local party = State.current and State.current.party
	local here: { [number]: boolean } = {}
	for _, m in (type(party) == "table" and party.members) or {} do
		local id = tonumber(m.id)
		if id and id ~= player.UserId then
			here[id] = true
			local label = friends[id]
			if not label then
				label = mark("●", Vector2.zero, 16, Color3.fromRGB(64, 98, 156), 11)
				local name = mark(tostring(m.name or ""), Vector2.new(75, 27), 14, INK, 11)
				name.TextStrokeColor3 = PAPER
				name.TextStrokeTransparency = 0.3
				name.Parent = label
				friends[id] = label
			end
			place(label, rootOf(Players:GetPlayerByUserId(id)))
		end
	end
	for id, label in friends do
		if not here[id] then
			label:Destroy()
			friends[id] = nil
		end
	end
	local world = State.current and State.current.world
	local surge = world and world.surge
	local on = type(surge) == "table" and (tonumber(surge.ends) or 0) > Workspace:GetServerTimeNow()
	surgePin.Visible = on
	if on then
		local s = at(surge.at)
		surgePin.Position = UDim2.fromOffset(s.X, s.Y)
		surgePin.TextSize = 24 + math.sin(os.clock() * 4) * 4
	end
end

function MapUi.toggle()
	if window then
		window.toggle()
	end
end

function MapUi.init()
	window = UiKit.window("Map", "Map", Vector2.new(776, 640), function()
		render()
	end)
	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.Size = UDim2.fromOffset(SHEET.X, SHEET.Y)
	sheet.BackgroundColor3 = PAPER
	sheet.ClipsDescendants = true
	UiKit.corner(sheet, 6)
	UiKit.stroke(sheet, EARTH, 3)
	local shrink = Instance.new("UIScale")
	shrink.Scale = UiKit.tap(1, 0.7) -- phones: the sheet is taller than the window
	shrink.Parent = sheet
	sheet.Parent = window.body
	local beside = SHEET.X * shrink.Scale + 16
	side = UiKit.scroll(window.body, UDim2.new(1, -beside, 1, 0), UDim2.fromOffset(beside, 0))
	UiKit.list(side, 8)
	UiKit.pad(side, 3)
	drawLand()
	drawHub()
	drawLines(Places.Streams, 5, WATER, 3)
	dot(at(Places.ById.ef_lotus_lake.centre), Places.Forest.lakeRadius * 2 * SCALE, WATER, 3)
	drawLines(Places.Paths, 3, EARTH, 5)
	drawTrees()
	drawMist()
	drawCompass()
	drawPlaces()
	surgePin = mark("◆", Vector2.zero, 24, Color3.fromRGB(142, 84, 176), 11)
	surgePin.Visible = false
	me = mark("▲", ORIGIN, 22, UiKit.Color.danger, 12)
	me.Size = UDim2.fromOffset(28, 28)
	me.TextStrokeColor3 = PAPER
	me.TextStrokeTransparency = 0
end

function MapUi.start()
	State.Changed:Connect(function()
		if window.isOpen() then
			render()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if window.isOpen() then
			follow()
		end
	end)
end

return MapUi
