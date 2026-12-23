--!strict
-- The game's UI look (medieval, mythical, enchanted) in one place: colours, fonts and building blocks. Every
-- window, card, button and bar comes from here, so a change of style happens once. API: docs/CONTRACTS.md.
-- Painted frames and icons come from Config/UiArt; an id of 0 falls back to drawn strokes and glyphs.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiArt = require(ReplicatedStorage.Shared.Config.UiArt)

local player = Players.LocalPlayer :: Player

local UiKit = {}

UiKit.Color = table.freeze({
	ink = Color3.fromRGB(24, 20, 34), -- window background: night bark
	bark = Color3.fromRGB(38, 31, 46), -- panels
	card = Color3.fromRGB(50, 42, 60),
	line = Color3.fromRGB(104, 86, 74), -- quiet edges: aged bronze
	gold = Color3.fromRGB(226, 186, 108), -- titles, important edges
	parchment = Color3.fromRGB(240, 228, 204), -- main text
	dim = Color3.fromRGB(172, 158, 150),
	moss = Color3.fromRGB(104, 146, 84), -- confirm
	violet = Color3.fromRGB(134, 104, 196), -- magic, primary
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
	l.TextSize = size
	l.TextColor3 = o.color or (if o.title then UiKit.Color.gold else UiKit.Color.parchment)
	l.TextXAlignment = o.align or Enum.TextXAlignment.Left
	l.TextWrapped = o.wrap ~= false
	l.LayoutOrder = o.order or 0
	l.Text = content
	l.Parent = parent
	return l
end

-- kind: "primary" (violet) | "confirm" (moss) | "danger" | "quiet"
function UiKit.button(parent: Instance, label: string, onClick: () -> (), kind: string?): TextButton
	local colors: { [string]: Color3 } = {
		primary = UiKit.Color.violet,
		confirm = UiKit.Color.moss,
		danger = UiKit.Color.danger,
		quiet = UiKit.Color.card,
	}
	local base = colors[kind or "primary"] or UiKit.Color.violet
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = base
	b.Size = UDim2.fromOffset(130, 36)
	b.Font = UiKit.Font.title
	b.TextSize = 18
	b.TextColor3 = UiKit.Color.parchment
	b.Text = label
	UiKit.corner(b, 6)
	local s = UiKit.stroke(b, base:Lerp(UiKit.Color.gold, 0.55), 1.5)
	local function hover(on: boolean)
		TweenService:Create(b, TweenInfo.new(0.12), {
			BackgroundColor3 = if on then base:Lerp(Color3.new(1, 1, 1), 0.14) else base,
		}):Play()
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
	if b:IsA("TextButton") then
		b.TextTransparency = if enabled then 0 else 0.5
	end
end

function UiKit.panel(parent: Instance, size: UDim2, edge: Color3?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = UiKit.Color.bark
	f.BorderSizePixel = 0
	f.Size = size
	UiKit.corner(f, 8)
	UiKit.stroke(f, edge or UiKit.Color.line, 1.5)
	f.Parent = parent
	return f
end

-- A clickable card with a coloured edge (rarity) and a selected state.
function UiKit.card(parent: Instance, edge: Color3, selected: boolean, onClick: () -> ()): TextButton
	local c = Instance.new("TextButton")
	c.Text = ""
	c.AutoButtonColor = false
	c.BackgroundColor3 = if selected then UiKit.Color.card:Lerp(edge, 0.25) else UiKit.Color.card
	UiKit.corner(c, 8)
	UiKit.stroke(c, edge, if selected then 3 else 1.5)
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
	s.ScrollBarThickness = 5
	s.ScrollBarImageColor3 = UiKit.Color.gold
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
	UiKit.stroke(back, UiKit.Color.line, 1)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	UiKit.corner(fill, 5)
	fill.Parent = back
	local caption = UiKit.text(back, "", { size = 12, align = Enum.TextXAlignment.Center, wrap = false })
	caption.Size = UDim2.fromScale(1, 1)
	caption.ZIndex = 3
	back.Parent = parent
	return back,
		function(f: number, label: string?)
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(f, 0, 1), 1) })
				:Play()
			caption.Text = label or ""
		end
end

-- Icon by name (Config/UiArt.Icons); falls back to its glyph.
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
		if color then
			i.ImageColor3 = color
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

-- Windows --------------------------------------------------------------------------------------------------
-- One window is open at a time; opening another closes it. Escape-style closing: the X button, ButtonB.

local current: Window? = nil
local layer: ScreenGui? = nil

local function screen(): ScreenGui
	if layer then
		return layer
	end
	local g = Instance.new("ScreenGui")
	g.Name = "Windows" -- listed in UiScale
	g.ResetOnSpawn = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 20
	g.Parent = player:WaitForChild("PlayerGui")
	layer = g
	return g
end

function UiKit.anyOpen(): boolean
	return current ~= nil
end

function UiKit.closeAll()
	if current then
		current.close()
	end
end

UiKit.WindowChanged = Instance.new("BindableEvent") -- (name: string, isOpen: boolean)

function UiKit.window(name: string, title: string, size: Vector2, onOpen: (() -> ())?): Window
	local root = Instance.new("Frame")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(size.X, size.Y)
	root.BackgroundColor3 = UiKit.Color.ink
	root.BackgroundTransparency = 0.04
	root.Visible = false
	root.Active = true
	UiKit.corner(root, 10)
	UiKit.stroke(root, UiKit.Color.gold, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local heading = UiKit.text(root, title, { size = 28, title = true, wrap = false })
	heading.Position = UDim2.fromOffset(20, 10)
	heading.Size = UDim2.new(1, -80, 0, 36)
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = UiKit.Color.gold
	rule.BackgroundTransparency = 0.4
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromOffset(20, 50)
	rule.Size = UDim2.new(1, -40, 0, 1)
	rule.Parent = root
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(20, 60)
	body.Size = UDim2.new(1, -40, 1, -76)
	body.Parent = root

	local open = false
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
			scale.Scale = 0.94
			TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			if onOpen then
				onOpen()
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
	local x = UiKit.button(root, "✕", function()
		w.close()
	end, "quiet")
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -14, 0, 12)
	x.Size = UDim2.fromOffset(34, 32)
	return w
end

return UiKit
