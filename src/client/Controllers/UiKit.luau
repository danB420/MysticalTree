--!strict
-- The game's UI look (medieval, mythical, enchanted) in one place: colours, fonts and building blocks. Every
-- window, card, button and bar comes from here, so a change of style happens once. API: docs/CONTRACTS.md.
-- Painted frames and icons come from Config/UiArt; an id of 0 falls back to drawn strokes and glyphs.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiArt = require(ReplicatedStorage.Shared.Config.UiArt)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local UiKit = {}

UiKit.Color = table.freeze({
	ink = Color3.fromRGB(28, 22, 26), -- window background: night bark
	bark = Color3.fromRGB(44, 34, 36), -- panels
	card = Color3.fromRGB(58, 46, 46),
	line = Color3.fromRGB(116, 90, 68), -- quiet edges: aged bronze
	gold = Color3.fromRGB(226, 186, 108), -- titles, important edges
	parchment = Color3.fromRGB(240, 228, 204), -- main text
	dim = Color3.fromRGB(186, 168, 148),
	moss = Color3.fromRGB(104, 146, 84), -- confirm
	violet = Color3.fromRGB(122, 92, 178), -- magic, primary
	danger = Color3.fromRGB(178, 70, 70),
	health = Color3.fromRGB(196, 74, 74),
	xp = Color3.fromRGB(150, 206, 120),
})
UiKit.Rarity = table.freeze({
	Common = Color3.fromRGB(190, 184, 172),
	Uncommon = Color3.fromRGB(126, 196, 104),
	Rare = Color3.fromRGB(92, 158, 226),
	Epic = Color3.fromRGB(176, 112, 230),
	Legendary = Color3.fromRGB(242, 184, 74),
	Mythic = Color3.fromRGB(236, 92, 128),
	Secret = Color3.fromRGB(132, 240, 226),
}) :: { [string]: Color3 }
UiKit.Font = table.freeze({ title = Enum.Font.Fondamento, body = Enum.Font.Merriweather })

export type TextOptions = {
	size: number?,
	color: Color3?,
	title: boolean?, -- display font
	bold: boolean?,
	align: Enum.TextXAlignment?,
	order: number?,
	wrap: boolean?,
}
export type Window = {
	name: string,
	root: Frame,
	body: Frame,
	setTitle: (string) -> (),
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
}

-- Basics -------------------------------------------------------------------------------------------------

function UiKit.corner(parent: Instance, px: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
	return c
end

function UiKit.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- True when the painted images are in (Config/UiArt).
function UiKit.hasArt(name: string): boolean
	local f = UiArt.Frames[name]
	return (f ~= nil and f.id ~= 0) or (UiArt.Ornaments[name] or 0) ~= 0
end

-- Lays a painted 9-slice frame (window, panel, button, card, bar) over an element. nil without art.
-- Don't use it on an element with a layout or padding of its own: the frame would join the layout.
function UiKit.frame(parent: Instance, name: string, tint: Color3?): ImageLabel?
	local art = UiArt.Frames[name]
	if not art or art.id == 0 then
		return nil
	end
	local out = art.outset or 0
	local i = Instance.new("ImageLabel")
	i.Name = "Art"
	i.BackgroundTransparency = 1
	i.Image = `rbxassetid://{art.id}`
	i.ScaleType = Enum.ScaleType.Slice
	i.SliceCenter = art.slice
	i.SliceScale = art.scale or 1
	i.Position = UDim2.fromOffset(-out, -out)
	i.Size = UDim2.new(1, out * 2, 1, out * 2)
	i.ImageColor3 = tint or Color3.new(1, 1, 1)
	i.Parent = parent
	return i
end

-- A whole painted picture filling its parent (slot, portrait, disc, divider). nil without art.
function UiKit.ornament(parent: Instance, name: string, tint: Color3?): ImageLabel?
	local id = UiArt.Ornaments[name] or 0
	if id == 0 then
		return nil
	end
	local i = Instance.new("ImageLabel")
	i.Name = "Art"
	i.BackgroundTransparency = 1
	i.Image = `rbxassetid://{id}`
	-- the rings are painted with some air around them: grow them so the ring sits on the element's edge
	local k = if name == "slot" or name == "portrait" then 1.115 else 1
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(k, k)
	i.ScaleType = Enum.ScaleType.Fit
	i.ImageColor3 = tint or Color3.new(1, 1, 1)
	i.Parent = parent
	return i
end

-- A soft top-to-bottom shade that works on any background colour.
function UiKit.shade(parent: Instance, bottom: number?): UIGradient
	local g = Instance.new("UIGradient")
	local b = bottom or 0.72
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(b, b, b))
	g.Rotation = 90
	g.Parent = parent
	return g
end

function UiKit.pad(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, px), UDim.new(0, px)
	p.Parent = parent
end

function UiKit.list(parent: Instance, gap: number, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	if horizontal then
		l.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	l.Parent = parent
	return l
end

function UiKit.grid(parent: Instance, cell: Vector2, gap: number): UIGridLayout
	local g = Instance.new("UIGridLayout")
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(gap, gap)
	g.Parent = parent
	return g
end

-- Removes the content of a container, keeping its layout objects.
function UiKit.clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- Phones: small print is set a little larger, as long as it still fits its place.
local function legible(l: TextLabel, size: number)
	l.TextSize = size
	if size > 17 or not UiScale.compact() then
		return
	end
	l.TextSize = math.floor(size * (if size <= 14 then 1.22 else 1.15) + 0.5)
	if l:GetAttribute("Legible") == nil then
		l:GetPropertyChangedSignal("TextFits"):Connect(function()
			local plain = l:GetAttribute("Legible")
			if not l.TextFits and type(plain) == "number" and l.TextSize > plain then
				l.TextSize = plain
			end
		end)
	end
	l:SetAttribute("Legible", size)
end

function UiKit.text(parent: Instance, content: string, options: TextOptions?): TextLabel
	local o: TextOptions = options or {}
	local size = o.size or 15
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 6)
	l.AutomaticSize = if o.wrap == false then Enum.AutomaticSize.None else Enum.AutomaticSize.Y
	l.Font = if o.title then UiKit.Font.title else UiKit.Font.body
	if o.bold and not o.title then
		l.FontFace = Font.fromEnum(UiKit.Font.body)
		l.FontFace = Font.new(l.FontFace.Family, Enum.FontWeight.Bold)
	end
	legible(l, size)
	l.TextColor3 = o.color or (if o.title then UiKit.Color.gold else UiKit.Color.parchment)
	l.TextXAlignment = o.align or Enum.TextXAlignment.Left
	l.TextWrapped = o.wrap ~= false
	l.LayoutOrder = o.order or 0
	l.Text = content
	l.Parent = parent
	return l
end

-- The label of a button is drawn by a caption above the painted face; it follows the button's own text
-- properties, so callers just set button.Text, TextSize and so on.
local MIRRORED: { [string]: boolean } = {
	Text = true,
	TextSize = true,
	TextColor3 = true,
	TextXAlignment = true,
	TextWrapped = true,
	TextTruncate = true,
	TextScaled = true,
	RichText = true,
	Font = true,
}

-- The height of something a finger presses, or of the row that holds it: on phones at least TAP, or `phone`. In a
-- window that fills a phone, 54 design pixels are about 40 points, the size a thumb hits without aiming.
local TAP = 54
function UiKit.tap(height: number, phone: number?): number
	return if UiScale.compact() then phone or math.max(height, TAP) else height
end

-- kind: "primary" (violet) | "confirm" (moss) | "danger" | "quiet"
function UiKit.button(parent: Instance, label: string, onClick: () -> (), kind: string?): TextButton
	local colors: { [string]: Color3 } = {
		primary = UiKit.Color.violet,
		confirm = UiKit.Color.moss,
		danger = UiKit.Color.danger,
		quiet = Color3.fromRGB(82, 64, 56),
	}
	local base = colors[kind or "primary"] or UiKit.Color.violet
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = base
	b.Size = UDim2.fromOffset(130, UiKit.tap(38))
	b.Font = UiKit.Font.title
	b.TextSize = 18
	b.TextColor3 = UiKit.Color.parchment
	b.TextTransparency = 1
	b.Text = label
	UiKit.corner(b, 6)
	local art = UiKit.frame(b, "button")
	local s = UiKit.stroke(b, base:Lerp(UiKit.Color.gold, 0.6), 1.5)
	if art then
		s.Color = UiKit.Color.gold
		s.Transparency = 1
	else
		UiKit.shade(b)
	end

	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.BackgroundTransparency = 1
	caption.Size = UDim2.new(1, -8, 1, 0)
	caption.Position = UDim2.fromOffset(4, 0)
	caption.ZIndex = 3
	caption.TextStrokeColor3 = Color3.fromRGB(24, 14, 20)
	caption.TextStrokeTransparency = 0.55
	for property in MIRRORED do
		(caption :: any)[property] = (b :: any)[property]
	end
	legible(caption, b.TextSize)
	b.Changed:Connect(function(property)
		if property == "TextSize" then
			legible(caption, b.TextSize)
		elseif MIRRORED[property] then
			(caption :: any)[property] = (b :: any)[property]
		end
	end)
	caption.Parent = b

	-- Callers may recolour the face at any time (tabs), also in the middle of a touch: a colour that isn't on the way
	-- between resting and lifted came from a caller, and the hover tint starts from and returns to that.
	local WHITE = Color3.new(1, 1, 1)
	local rest, lifted = base, base:Lerp(WHITE, 0.16)
	local hovering = false
	local fade: Tween? = nil
	local function ours(c: Color3): boolean
		local a, d = Vector3.new(rest.R, rest.G, rest.B), Vector3.new(lifted.R, lifted.G, lifted.B)
		local at, way = Vector3.new(c.R, c.G, c.B), d - a
		local t = math.clamp((at - a):Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)
		return (at - (a + way * t)).Magnitude < 0.03
	end
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		local now = b.BackgroundColor3
		if ours(now) then
			return
		end
		if fade then
			fade:Cancel()
			fade = nil
		end
		rest, lifted = now, now:Lerp(WHITE, 0.16)
	end)
	local function hover(on: boolean)
		if b:GetAttribute("Disabled") == true then
			on = false
		end
		if on == hovering then
			return
		end
		hovering = on
		if not ours(b.BackgroundColor3) then
			rest, lifted = b.BackgroundColor3, b.BackgroundColor3:Lerp(WHITE, 0.16)
		end
		local t =
			TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = if on then lifted else rest })
		fade = t
		t:Play()
		if art then
			TweenService:Create(s, TweenInfo.new(0.12), { Transparency = if on then 0.35 else 1 }):Play()
		end
		s.Thickness = if on then 2.5 else 1.5
	end
	b.MouseEnter:Connect(function()
		hover(true)
	end)
	b.MouseLeave:Connect(function()
		hover(false)
	end)
	b.SelectionGained:Connect(function()
		hover(true)
	end)
	b.SelectionLost:Connect(function()
		hover(false)
	end)
	-- pressed: the face sinks a little
	b.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			caption.Position = UDim2.fromOffset(4, 2)
		end
	end)
	b.InputEnded:Connect(function()
		caption.Position = UDim2.fromOffset(4, 0)
	end)
	b.Activated:Connect(function()
		if b:GetAttribute("Disabled") ~= true then
			onClick()
		end
	end)
	b.Parent = parent
	return b
end

function UiKit.setEnabled(b: GuiButton, enabled: boolean)
	b:SetAttribute("Disabled", not enabled)
	b.BackgroundTransparency = if enabled then 0 else 0.6
	local caption = b:FindFirstChild("Caption")
	if caption and caption:IsA("TextLabel") then
		caption.TextTransparency = if enabled then 0 else 0.5
		caption.TextStrokeTransparency = if enabled then 0.55 else 1
	end
	local art = b:FindFirstChild("Art")
	if art and art:IsA("ImageLabel") then
		art.ImageTransparency = if enabled then 0 else 0.55
	end
end

function UiKit.panel(parent: Instance, size: UDim2, edge: Color3?): Frame
	local art = UiArt.Frames.panel
	local f: any
	if art and art.id ~= 0 then
		-- the panel itself carries the image, so callers can put layouts and padding inside it
		local i = Instance.new("ImageLabel")
		i.Image = `rbxassetid://{art.id}`
		i.ScaleType = Enum.ScaleType.Slice
		i.SliceCenter = art.slice
		i.SliceScale = art.scale or 1
		i.ImageColor3 = if edge then edge:Lerp(Color3.new(1, 1, 1), 0.25) else Color3.new(1, 1, 1)
		f = i
	else
		f = Instance.new("Frame")
		UiKit.stroke(f, edge or UiKit.Color.line, 1.5)
	end
	f.BackgroundColor3 = UiKit.Color.bark
	f.BorderSizePixel = 0
	f.Size = size
	UiKit.corner(f, 8)
	f.Parent = parent
	return f
end

-- A clickable card with a coloured edge (rarity) and a selected state.
function UiKit.card(parent: Instance, edge: Color3, selected: boolean, onClick: () -> ()): TextButton
	local c = Instance.new("TextButton")
	c.Text = ""
	c.AutoButtonColor = false
	local base = UiKit.Color.card:Lerp(edge, if selected then 0.26 else 0.06)
	c.BackgroundColor3 = base
	UiKit.corner(c, 8)
	UiKit.shade(c, 0.8)
	local s = UiKit.stroke(c, edge, if selected then 3 else 1.5)
	s.Transparency = if selected then 0 else 0.25
	local function hover(on: boolean)
		TweenService:Create(c, TweenInfo.new(0.1), {
			BackgroundColor3 = if on then base:Lerp(edge, 0.16) else base,
		}):Play()
		s.Transparency = if on or selected then 0 else 0.25
	end
	c.MouseEnter:Connect(function()
		hover(true)
	end)
	c.MouseLeave:Connect(function()
		hover(false)
	end)
	c.SelectionGained:Connect(function()
		hover(true)
	end)
	c.SelectionLost:Connect(function()
		hover(false)
	end)
	c.Activated:Connect(onClick)
	c.Parent = parent
	return c
end

function UiKit.scroll(parent: Instance, size: UDim2, position: UDim2?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = size
	s.Position = position or UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = UiKit.tap(5, 9)
	s.ScrollBarImageColor3 = UiKit.Color.gold
	s.ScrollBarImageTransparency = 0.2
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Selectable = false
	s.Parent = parent
	return s
end

-- Progress bar. Returns the back frame and a setter (fraction 0..1, optional caption).
function UiKit.bar(parent: Instance, size: UDim2, color: Color3): (Frame, (number, string?) -> ())
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(14, 11, 20)
	back.BorderSizePixel = 0
	back.Size = size
	UiKit.corner(back, 5)
	local tall = size.Y.Offset >= 14 -- thin bars stay plain: the painted frame needs some height
	if not (tall and UiKit.hasArt("bar")) then
		UiKit.stroke(back, UiKit.Color.line, 1)
	end
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	UiKit.corner(fill, 5)
	UiKit.shade(fill, 0.7)
	fill.Parent = back
	if tall then
		local art = UiKit.frame(back, "bar")
		if art then
			art.ZIndex = 2
		end
	end
	local caption = UiKit.text(back, "", { size = 12, align = Enum.TextXAlignment.Center, wrap = false })
	caption.Size = UDim2.fromScale(1, 1)
	caption.ZIndex = 3
	caption.TextStrokeColor3 = Color3.fromRGB(20, 12, 16)
	caption.TextStrokeTransparency = 0.4
	back.Parent = parent
	return back,
		function(f: number, label: string?)
			local x = if f == f then math.clamp(f, 0, 1) else 0
			fill.Visible = x > 0
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(x, 1) }):Play()
			caption.Text = label or ""
		end
end

-- Icon by name (Config/UiArt.Icons); falls back to its glyph, which is the only thing `color` changes: painted
-- icons keep their own colours. Change it later with UiKit.setIcon.
function UiKit.icon(parent: Instance, name: string, px: number, color: Color3?): GuiObject
	local art = UiArt.Icons[name]
	if art and art.id ~= 0 then
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.Size = UDim2.fromOffset(px, px)
		i.Image = `rbxassetid://{art.id}`
		if art.rect then
			i.ImageRectOffset = art.rect.offset
			i.ImageRectSize = art.rect.size
		end
		i.Parent = parent
		return i
	end
	local l = UiKit.text(parent, if art then art.glyph else "◆", {
		size = math.floor(px * 0.75),
		color = color or UiKit.Color.gold,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	l.Size = UDim2.fromOffset(px, px)
	return l
end

-- Shows another icon in an object made by UiKit.icon.
function UiKit.setIcon(object: GuiObject, name: string)
	local art = UiArt.Icons[name]
	if object:IsA("ImageLabel") then
		if art and art.rect then
			object.ImageRectOffset = art.rect.offset
			object.ImageRectSize = art.rect.size
		end
	elseif object:IsA("TextLabel") then
		object.Text = if art then art.glyph else "◆"
	end
end

-- Icon + text on one line; grows with its text. Returns the row and the label.
function UiKit.iconText(
	parent: Instance,
	name: string,
	content: string,
	size: number,
	color: Color3?
): (Frame, TextLabel)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, size + 8)
	UiKit.list(row, 5, true)
	UiKit.icon(row, name, size + 6, color).LayoutOrder = 1
	local l = UiKit.text(row, content, { size = size, color = color, bold = true, wrap = false, order = 2 })
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, size + 6)
	row.Parent = parent
	return row, l
end

-- 1234567 -> "1,234,567"
function UiKit.number(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^(%-?),", "%1"))
end

-- "★★★☆☆"
function UiKit.stars(n: number, most: number?): string
	local m = most or 5
	local k = math.clamp(math.floor(n), 0, m)
	return string.rep("★", k) .. string.rep("☆", m - k)
end

-- Windows --------------------------------------------------------------------------------------------------
-- One window is open at a time; opening another closes it. Escape-style closing: the X button, ButtonB.

local current: Window? = nil
local layer: ScreenGui? = nil
local refits: { [string]: () -> () } = {} -- window name -> takes its size from the screen again

local function onGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

-- Gamepad: picks the button nearest to a screen point, or the first one of the window's body.
local lastSelected: Vector2? = nil
local function selectIn(w: Window, near: Vector2?)
	local best: GuiButton? = nil
	local bestScore = math.huge
	for _, where in { w.body, w.root } do
		for _, d in where:GetDescendants() do
			if d:IsA("GuiButton") and d.Selectable and d.Visible and d.AbsoluteSize.X > 0 then
				local at = d.AbsolutePosition
				local score = if near then (at - near).Magnitude else at.Y * 4 + at.X
				if score < bestScore then
					best, bestScore = d, score
				end
			end
		end
		if best then
			break
		end
	end
	GuiService.SelectedObject = best
end

local function screen(): ScreenGui
	if layer then
		return layer
	end
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local g = Instance.new("ScreenGui")
	g.Name = "Windows" -- listed in UiScale
	g.ResetOnSpawn = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 20
	g.Parent = playerGui
	layer = g
	local function refit()
		-- phones need the strip beside Roblox's own buttons too; the notch stays free
		g.ScreenInsets = if UiScale.compact()
			then Enum.ScreenInsets.DeviceSafeInsets
			else Enum.ScreenInsets.CoreUISafeInsets
		local w = current
		local fn = w and refits[w.name]
		if fn then
			fn()
		end
	end
	refit()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	UiScale.Changed:Connect(refit)

	local ring = Instance.new("Frame")
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.new(1, 6, 1, 6)
	ring.Position = UDim2.fromOffset(-3, -3)
	UiKit.corner(ring, 9)
	UiKit.stroke(ring, UiKit.Color.gold, 3)
	playerGui.SelectionImageObject = ring

	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local object = GuiService.SelectedObject
		if object then
			lastSelected = object.AbsolutePosition
		elseif current and onGamepad() then
			-- the window redrew itself and the selected button went away: stay in the same place
			task.delay(0.05, function()
				if current and not GuiService.SelectedObject and onGamepad() then
					selectIn(current :: Window, lastSelected)
				end
			end)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB and current then
			current.close()
		end
	end)
	return g
end

function UiKit.anyOpen(): boolean
	return current ~= nil
end

function UiKit.openWindow(): Window?
	return current
end

function UiKit.closeAll()
	if current then
		current.close()
	end
end

UiKit.WindowChanged = Instance.new("BindableEvent") -- (name: string, isOpen: boolean)

-- How much a window of this size must shrink to fit the screen (phones, narrow views).
local function fit(size: Vector2): number
	local g = screen()
	local k = math.max(UiScale.get(), 0.01)
	local room = g.AbsoluteSize / k
	if room.X < 1 or room.Y < 1 then
		return 1
	end
	if UiScale.compact() then
		-- as large as the screen allows: 54 is the painted frame round the window
		return math.clamp(math.min((room.X - 54) / size.X, (room.Y - 54) / size.Y), 0.4, 1.15)
	end
	return math.clamp(math.min((room.X - 56) / size.X, (room.Y - 56) / size.Y), 0.4, 1)
end

-- Phones: a window is no larger than the screen, so nothing in it is shrunk; its contents scroll instead.
local PHONE_WINDOW = Vector2.new(940, 464)

function UiKit.window(name: string, title: string, wanted: Vector2, onOpen: (() -> ())?): Window
	local size = if UiScale.compact() then wanted:Min(PHONE_WINDOW) else wanted
	local root = Instance.new("Frame")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(size.X, size.Y)
	root.BackgroundColor3 = UiKit.Color.ink
	root.BackgroundTransparency = 0.03
	root.Visible = false
	root.Active = true
	UiKit.corner(root, 10)
	UiKit.shade(root, 0.82)
	local frame = UiKit.frame(root, "window")
	if frame then
		frame.ZIndex = 0
	else
		UiKit.stroke(root, UiKit.Color.gold, 2)
		-- an inner bronze line and four gold studs stand in for the carved frame
		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.Position = UDim2.fromOffset(6, 6)
		inner.Size = UDim2.new(1, -12, 1, -12)
		inner.ZIndex = 0
		UiKit.corner(inner, 7)
		UiKit.stroke(inner, UiKit.Color.line, 1)
		inner.Parent = root
		for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			local stud = Instance.new("Frame")
			stud.AnchorPoint = Vector2.new(0.5, 0.5)
			stud.Position = UDim2.fromScale(corner.X, corner.Y)
			stud.Size = UDim2.fromOffset(15, 15)
			stud.Rotation = 45
			stud.BorderSizePixel = 0
			stud.BackgroundColor3 = UiKit.Color.gold
			stud.ZIndex = 2
			UiKit.stroke(stud, UiKit.Color.ink, 2)
			stud.Parent = root
		end
	end
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local heading = UiKit.text(root, title, {
		size = 30,
		title = true,
		wrap = false,
		align = Enum.TextXAlignment.Center,
	})
	heading.Position = UDim2.fromOffset(60, 6)
	heading.Size = UDim2.new(1, -120, 0, 36)
	heading.TextTruncate = Enum.TextTruncate.AtEnd
	if UiKit.hasArt("divider") then
		local rule = Instance.new("Frame")
		rule.BackgroundTransparency = 1
		rule.AnchorPoint = Vector2.new(0.5, 0)
		rule.Position = UDim2.new(0.5, 0, 0, 35)
		rule.Size = UDim2.fromOffset(math.min(300, size.X - 120), 24)
		UiKit.ornament(rule, "divider")
		rule.Parent = root
	else
		for _, side in { 0, 1 } do
			local rule = Instance.new("Frame")
			rule.BackgroundColor3 = UiKit.Color.gold
			rule.BorderSizePixel = 0
			rule.AnchorPoint = Vector2.new(1 - side, 0)
			rule.Position = UDim2.new(0.5, side * 24 - 12, 0, 49)
			rule.Size = UDim2.new(0.5, -40, 0, 1)
			local fade = Instance.new("UIGradient")
			fade.Transparency = NumberSequence.new(if side == 0 then 1 else 0.2, if side == 0 then 0.2 else 1)
			fade.Parent = rule
			rule.Parent = root
		end
		local gem = Instance.new("Frame")
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Position = UDim2.new(0.5, 0, 0, 49)
		gem.Size = UDim2.fromOffset(9, 9)
		gem.Rotation = 45
		gem.BorderSizePixel = 0
		gem.BackgroundColor3 = UiKit.Color.moss
		UiKit.stroke(gem, UiKit.Color.gold, 1.5)
		gem.Parent = root
	end
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(20, 60)
	body.Size = UDim2.new(1, -40, 1, -76)
	if UiScale.compact() then
		body.Position = UDim2.fromOffset(16, 56)
		body.Size = UDim2.new(1, -32, 1, -68)
	end
	body.Parent = root

	local open = false
	refits[name] = function()
		scale.Scale = fit(size)
	end
	local w: Window
	w = {
		name = name,
		root = root,
		body = body,
		setTitle = function(t: string)
			heading.Text = t
		end,
		open = function()
			if open then
				return
			end
			if current then
				current.close()
			end
			open = true
			current = w
			root.Parent = screen()
			root.Visible = true
			local full = fit(size)
			scale.Scale = full * 0.94
			TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = full }):Play()
			if onOpen then
				onOpen()
			end
			if onGamepad() then
				lastSelected = nil
				task.delay(0.05, function()
					if open and current == w then
						selectIn(w)
					end
				end)
			end
			UiKit.WindowChanged:Fire(name, true)
		end,
		close = function()
			if not open then
				return
			end
			open = false
			if current == w then
				current = nil
			end
			root.Visible = false
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(root) then
				GuiService.SelectedObject = nil
			end
			UiKit.WindowChanged:Fire(name, false)
		end,
		toggle = function()
			if open then
				w.close()
			else
				w.open()
			end
		end,
		isOpen = function()
			return open
		end,
	}
	local x = UiKit.button(root, "×", function()
		w.close()
	end, "danger")
	x.Name = "Close"
	local cross = x:FindFirstChild("Caption")
	if cross and cross:IsA("TextLabel") then -- the title font has no cross
		cross.Font = UiKit.Font.body
		cross.TextSize = 30
	end
	x:SetAttribute("Sfx", "none") -- closing has its own sound
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -16, 0, 14)
	x.Size = UDim2.fromOffset(38, 36)
	if UiScale.compact() then -- a finger is wider than a pointer
		x.Position = UDim2.new(1, 2, 0, -2)
		x.Size = UDim2.fromOffset(68, 58)
	end
	return w
end

return UiKit
