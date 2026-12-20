--!strict
-- Inventory window (B): sections on the left (Armory, Creatures, Seeds), a card grid in the middle and a
-- detail pane on the right. Armory equips weapons; the Creature Backpack sorts, equips (active team) and
-- releases creatures. Display only: buttons send requests, the server answers with a new snapshot.
-- PLACEHOLDER styling until the mythical/enchanted UI art pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.Creature)
local Net = require(Shared.Net.Net)
local SpeciesDefs = require(Shared.Content.Species)
local WeaponDefs = require(Shared.Content.Weapons)
local CreatureView = require(script.Parent.CreatureView)
local Fx = require(script.Parent.Fx)
local State = require(script.Parent.State)

local player = Players.LocalPlayer :: Player

local BG = Color3.fromRGB(22, 18, 40)
local PANEL = Color3.fromRGB(34, 28, 60)
local CARD = Color3.fromRGB(44, 36, 76)
local ACCENT = Color3.fromRGB(160, 120, 255)
local TEXT = Color3.fromRGB(235, 228, 255)
local DIM = Color3.fromRGB(150, 140, 180)
local DANGER = Color3.fromRGB(200, 70, 90)
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
local RARITY_COLOR: { [string]: Color3 } = {
	Common = Color3.fromRGB(190, 190, 200),
	Uncommon = Color3.fromRGB(110, 220, 120),
	Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(190, 110, 255),
	Legendary = Color3.fromRGB(255, 200, 70),
	Mythic = Color3.fromRGB(255, 90, 140),
	Secret = Color3.fromRGB(140, 255, 245),
}
local STAT_ORDER = { "HP", "Attack", "AttackSpeed", "MovementSpeed", "Defense", "Income" }
local STAT_LABEL: { [string]: string } = {
	HP = "Health",
	Attack = "Attack",
	AttackSpeed = "Attack speed",
	MovementSpeed = "Move speed",
	Defense = "Defense",
	Income = "Income",
}
local KIND_TEXT: { [string]: string } = {
	Combo = "Three-hit combo. Hold to charge a heavy finisher that interrupts windups.",
	Bolt = "Arcane bolt that flies to the cursor.",
	Arrow = "Hold to draw. A full draw hits hardest.",
	Mark = "Marks a creature for your companions to focus.",
	Lunge = "Dash forward and strike everything in front of you.",
	Burst = "A delayed blast at the cursor.",
	Pierce = "A shot that passes through every creature in a line.",
	Rally = "Your companions attack faster for a while.",
}
local SORTS = { "Rarity", "Stats", "Level", "Newest", "Species" }

local Inventory = {}

local gui: ScreenGui
local window: Frame
local grid: ScrollingFrame
local detail: Frame
local toolbar: Frame
local sectionButtons: { [string]: TextButton } = {}
local section = "Armory"
local sortBy = "Rarity"
local selected: { [string]: string? } = {}
local confirmRelease: string? = nil
local open = false

-- helpers --------------------------------------------------------------------------------------------------

local function corner(p: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = p
end

local function stroke(p: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function text(parent: Instance, s: string, size: number, color: Color3?, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 6)
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextSize = size
	l.TextColor3 = color or TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Text = s
	l.Parent = parent
	return l
end

local function button(parent: Instance, s: string, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Size = UDim2.fromOffset(120, 32)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = s
	corner(b, 8)
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

local function vlist(parent: Instance, pad: number)
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, pad)
	l.Parent = parent
end

local function statBar(parent: Instance, name: string, valueText: string, frac: number, color: Color3)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, 30)
	f.Parent = parent
	local l = text(f, name, 13, DIM, true)
	l.Size = UDim2.new(0.6, 0, 0, 16)
	local v = text(f, valueText, 13, TEXT, true)
	v.Size = UDim2.new(0.4, 0, 0, 16)
	v.Position = UDim2.fromScale(0.6, 0)
	v.TextXAlignment = Enum.TextXAlignment.Right
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(16, 12, 30)
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(0, 19)
	back.Size = UDim2.new(1, 0, 0, 7)
	corner(back, 4)
	back.Parent = f
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 4)
	fill.Parent = back
	TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(math.clamp(frac, 0.03, 1), 1),
	}):Play()
end

local function speciesName(id: string): string
	local d = (SpeciesDefs :: any)[id]
	return if d then d.displayName else id
end

local function clear(f: Instance)
	for _, c in f:GetChildren() do
		if not (c:IsA("UIListLayout") or c:IsA("UIGridLayout") or c:IsA("UIPadding")) then
			c:Destroy()
		end
	end
end

-- cards ----------------------------------------------------------------------------------------------------

local function card(order: number, edge: Color3, isSelected: boolean, onClick: () -> ()): TextButton
	local c = Instance.new("TextButton")
	c.Text = ""
	c.AutoButtonColor = false
	c.BackgroundColor3 = if isSelected then CARD:Lerp(edge, 0.18) else CARD
	c.LayoutOrder = order
	corner(c, 10)
	stroke(c, edge, if isSelected then 3 else 1.5)
	c.Activated:Connect(onClick)
	c.MouseEnter:Connect(function()
		TweenService:Create(c, TweenInfo.new(0.1), { BackgroundColor3 = CARD:Lerp(edge, 0.25) }):Play()
	end)
	c.MouseLeave:Connect(function()
		TweenService:Create(c, TweenInfo.new(0.1), {
			BackgroundColor3 = if isSelected then CARD:Lerp(edge, 0.18) else CARD,
		}):Play()
	end)
	c.Parent = grid
	return c
end

local function tag(parent: Instance, s: string, color: Color3)
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.Position = UDim2.new(0.5, 0, 1, -6)
	t.Size = UDim2.new(1, -12, 0, 18)
	t.BackgroundColor3 = color
	t.Font = Enum.Font.GothamBold
	t.TextSize = 11
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = s
	corner(t, 5)
	t.Parent = parent
end

local function cardText(c: Instance, s: string, y: number, size: number, color: Color3, bold: boolean?)
	local l = text(c, s, size, color, bold)
	l.Position = UDim2.fromOffset(8, y)
	l.Size = UDim2.new(1, -16, 0, size + 4)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.TextWrapped = false
	return l
end

-- Armory -----------------------------------------------------------------------------------------------------

local function renderWeaponDetail(w: any, p: any)
	clear(detail)
	local swatch = Instance.new("Frame")
	swatch.BackgroundColor3 = w.fxColor
	swatch.Size = UDim2.new(1, 0, 0, 90)
	corner(swatch, 10)
	swatch.Parent = detail
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(w.fxColor, BG)
	grad.Rotation = 90
	grad.Parent = swatch
	local glyph = text(swatch, string.upper(w.weaponType), 26, Color3.new(1, 1, 1), true)
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.TextXAlignment = Enum.TextXAlignment.Center
	text(detail, w.displayName, 20, TEXT, true)
	text(detail, `{w.rarity} {w.weaponType} · {w.class}`, 13, RARITY_COLOR[w.rarity] or DIM, true)
	statBar(detail, "Damage", tostring(w.damage), w.damage / 40, Color3.fromRGB(255, 140, 110))
	local aps = 1 / math.max(0.1, w.basic.cooldown)
	statBar(detail, "Attack speed", string.format("%.1f /s", aps), aps / 3.5, Color3.fromRGB(110, 190, 255))
	statBar(detail, "Range", `{w.basic.range} studs`, w.basic.range / 90, Color3.fromRGB(170, 235, 120))
	for _, slot in { "basic", "signature" } do
		local ab = w[slot]
		local box = Instance.new("Frame")
		box.BackgroundColor3 = PANEL
		box.Size = UDim2.new(1, 0, 0, 74)
		corner(box, 8)
		box.Parent = detail
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0, 6)
		pad.Parent = box
		local head = if slot == "basic"
			then `LMB · {ab.name}`
			else `E · {ab.name} · {ab.cooldown}s cooldown`
		text(box, head, 14, w.fxColor, true)
		local d = text(box, KIND_TEXT[ab.kind] or "", 12, DIM)
		d.Position = UDim2.fromOffset(0, 22)
		d.Size = UDim2.new(1, 0, 0, 42)
	end
	local equipped = p.equipped == w.id
	if equipped then
		button(detail, "Equipped", Color3.fromRGB(70, 60, 110), function() end):SetAttribute("Sfx", "error")
	elseif w.class ~= p.class then
		button(detail, `{w.class} only`, Color3.fromRGB(70, 60, 110), function() end):SetAttribute(
			"Sfx",
			"error"
		)
	else
		button(detail, "Equip", ACCENT, function()
			Net.fire("EquipWeapon", w.id)
		end):SetAttribute("Sfx", "equip")
	end
end

local function renderArmory(snap: any)
	local p = snap.player or {}
	local ids = table.clone(p.weapons or {})
	table.sort(ids, function(a, b)
		return (if a == p.equipped then 0 else 1) < (if b == p.equipped then 0 else 1)
	end)
	if not selected.Armory or not table.find(ids, selected.Armory) then
		selected.Armory = p.equipped or ids[1]
	end
	for i, id in ids do
		local w = (WeaponDefs :: any)[id]
		if w then
			local c = card(i, RARITY_COLOR[w.rarity] or DIM, selected.Armory == id, function()
				selected.Armory = id
				Inventory.refresh()
			end)
			local sw = Instance.new("Frame")
			sw.BackgroundColor3 = w.fxColor
			sw.Position = UDim2.fromOffset(10, 10)
			sw.Size = UDim2.new(1, -20, 0, 54)
			corner(sw, 8)
			sw.Parent = c
			local g = text(sw, string.upper(w.weaponType), 15, Color3.new(1, 1, 1), true)
			g.Size = UDim2.fromScale(1, 1)
			g.TextXAlignment = Enum.TextXAlignment.Center
			cardText(c, w.displayName, 70, 13, TEXT, true)
			cardText(c, w.class, 88, 12, DIM)
			if p.equipped == id then
				tag(c, "EQUIPPED", ACCENT)
			end
		end
	end
	local w = selected.Armory and (WeaponDefs :: any)[selected.Armory]
	if w then
		renderWeaponDetail(w, p)
	else
		clear(detail)
		text(detail, "No weapons yet.", 15, DIM)
	end
end

-- Creature backpack ---------------------------------------------------------------------------------------

local function sortCreatures(list: { any })
	table.sort(list, function(a, b)
		if sortBy == "Stats" and a.g ~= b.g then
			return a.g > b.g
		elseif sortBy == "Level" and a.l ~= b.l then
			return a.l > b.l
		elseif sortBy == "Newest" and (a.t or 0) ~= (b.t or 0) then
			return (a.t or 0) > (b.t or 0)
		elseif sortBy == "Species" and a.s ~= b.s then
			return speciesName(a.s) < speciesName(b.s)
		end
		if a.r ~= b.r then
			return a.r > b.r
		end
		return a.g > b.g
	end)
end

local function renderCreatureDetail(c: any, team: { any }, slots: number)
	clear(detail)
	local tier = TIERS[c.r] or "Common"
	local mutation = if c.m and c.m > 0 then CreatureView.Mutations[c.m] else nil
	local view = Instance.new("Frame")
	view.BackgroundColor3 = PANEL
	view.Size = UDim2.new(1, 0, 0, 150)
	corner(view, 10)
	stroke(view, RARITY_COLOR[tier], 2)
	view.Parent = detail
	local def = (SpeciesDefs :: any)[c.s]
	CreatureView.build(view, def and def.modelName, mutation)
	text(detail, speciesName(c.s), 20, TEXT, true)
	text(
		detail,
		`{tier}{if mutation then ` · {mutation}` else ""} · Lv {c.l} · stats x{c.g}`,
		13,
		RARITY_COLOR[tier],
		true
	)
	local range = (CreatureConfig.RarityStatMultiplier :: any)[tier] or { 1, 1.5 }
	for _, name in STAT_ORDER do
		local m = (c.st and c.st[name]) or c.g or 1
		local base = (CreatureConfig.BaselineStats :: any)[name] or 1
		local v = base * m
		local q = math.clamp((m - range[1]) / math.max(0.01, range[2] - range[1]), 0, 1)
		local col = if q < 0.5
			then Color3.fromRGB(255, 120, 110):Lerp(Color3.fromRGB(255, 220, 120), q * 2)
			else Color3.fromRGB(255, 220, 120):Lerp(Color3.fromRGB(120, 255, 160), (q - 0.5) * 2)
		local shown = if name == "AttackSpeed"
			then string.format("%.2f /s", v)
			elseif name == "MovementSpeed" then string.format("%.1f", v)
			elseif name == "Income" then string.format("%.2f g/min", v)
			else tostring(math.floor(v + 0.5))
		statBar(detail, STAT_LABEL[name], `{shown}  (x{m})`, q, col)
	end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 34)
	row.Parent = detail
	local h = Instance.new("UIListLayout")
	h.FillDirection = Enum.FillDirection.Horizontal
	h.Padding = UDim.new(0, 8)
	h.Parent = row
	local inTeam = table.find(team, c.id) ~= nil
	if inTeam then
		button(row, "Unequip", Color3.fromRGB(90, 80, 130), function()
			Net.fire("HomeAction", "unequip", c.id)
		end)
	else
		local full = #team >= slots
		button(
			row,
			if full then "Team full" else "Equip",
			if full then Color3.fromRGB(70, 60, 110) else ACCENT,
			function()
				if not full then
					Net.fire("HomeAction", "equip", c.id)
				end
			end
		):SetAttribute("Sfx", if full then "error" else "equip")
	end
	local confirming = confirmRelease == c.id
	button(row, if confirming then "Confirm release" else "Release", DANGER, function()
		if confirming then
			confirmRelease = nil
			selected.Creatures = nil
			Net.fire("HomeAction", "release", c.id)
		else
			confirmRelease = c.id
			Inventory.refresh()
		end
	end):SetAttribute("Sfx", if confirming then "release" else "click")
	if confirming then
		text(detail, "Released creatures are gone forever.", 12, DANGER, true)
	end
end

local function renderCreatures(snap: any)
	local seeds = snap.seeds or {}
	local list = table.clone(seeds.creatures or {})
	local teamInfo = seeds.team or { active = {}, slots = 1 }
	local team: { any } = teamInfo.active or {}
	local slots = teamInfo.slots or 1
	sortCreatures(list)
	-- toolbar: sort buttons + team counter
	local label = text(toolbar, `Team {#team}/{slots}`, 14, ACCENT, true)
	label.Size = UDim2.fromOffset(80, 30)
	label.LayoutOrder = 99
	for i, name in SORTS do
		local b = button(
			toolbar,
			name,
			if sortBy == name then ACCENT else Color3.fromRGB(60, 50, 100),
			function()
				sortBy = name
				Inventory.refresh()
			end
		)
		b.Size = UDim2.fromOffset(68, 28)
		b.TextSize = 12
		b.LayoutOrder = i
	end
	if #list == 0 then
		clear(detail)
		text(
			detail,
			"No creatures yet. Defeat one, claim its Soul Seed and hatch it on a Soul Strand.",
			14,
			DIM
		)
		return
	end
	local found = false
	for _, c in list do
		if c.id == selected.Creatures then
			found = true
		end
	end
	if not found then
		selected.Creatures = list[1].id
	end
	local current
	for i, c in list do
		local tier = TIERS[c.r] or "Common"
		local edge = RARITY_COLOR[tier]
		if c.id == selected.Creatures then
			current = c
		end
		local cd = card(i, edge, c.id == selected.Creatures, function()
			selected.Creatures = c.id
			confirmRelease = nil
			Inventory.refresh()
		end)
		local badge = Instance.new("Frame")
		badge.BackgroundColor3 = edge
		badge.Position = UDim2.fromOffset(10, 10)
		badge.Size = UDim2.new(1, -20, 0, 54)
		corner(badge, 8)
		badge.Parent = cd
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(edge, CARD)
		grad.Rotation = 90
		grad.Parent = badge
		local initial =
			text(badge, string.upper(string.sub(speciesName(c.s), 1, 1)), 30, Color3.new(1, 1, 1), true)
		initial.Size = UDim2.fromScale(1, 1)
		initial.TextXAlignment = Enum.TextXAlignment.Center
		if c.m and c.m > 0 then
			local mut = CreatureView.Mutations[c.m]
			local dot = Instance.new("Frame")
			dot.BackgroundColor3 = CreatureView.MutationTint[mut] or TEXT
			dot.Position = UDim2.new(1, -16, 0, 6)
			dot.Size = UDim2.fromOffset(10, 10)
			corner(dot, 5)
			dot.Parent = badge
		end
		cardText(cd, speciesName(c.s), 70, 13, TEXT, true)
		cardText(cd, `{tier} · Lv {c.l} · x{c.g}`, 88, 11, edge)
		if table.find(team, c.id) then
			tag(cd, "EQUIPPED", ACCENT)
		end
	end
	if current then
		renderCreatureDetail(current, team, slots)
	end
end

-- Seeds -------------------------------------------------------------------------------------------------------

local function renderSeeds(snap: any)
	local seeds = snap.seeds or {}
	local all = {}
	for _, s in seeds.carried or {} do
		table.insert(all, { s = s, where = "Carried" })
	end
	if seeds.reserved then
		table.insert(all, { s = seeds.reserved, where = "Reserved" })
	end
	for _, s in seeds.banked or {} do
		table.insert(all, { s = s, where = "Banked" })
	end
	for i, e in all do
		local edge = if e.where == "Banked"
			then Color3.fromRGB(120, 255, 170)
			else Color3.fromRGB(220, 90, 255)
		local c = card(i, edge, false, function() end)
		local pod = Instance.new("Frame")
		pod.BackgroundColor3 = Color3.fromRGB(200, 80, 240)
		pod.AnchorPoint = Vector2.new(0.5, 0)
		pod.Position = UDim2.new(0.5, 0, 0, 12)
		pod.Size = UDim2.fromOffset(36, 50)
		corner(pod, 18)
		pod.Parent = c
		cardText(c, `{speciesName(e.s.speciesId)} Seed`, 70, 13, TEXT, true)
		cardText(c, e.where, 88, 12, edge, true)
	end
	clear(detail)
	text(detail, "Soul Seeds", 20, TEXT, true)
	text(
		detail,
		`Carrying {#(seeds.carried or {})}/{seeds.capacity or 3}. Carried seeds are lost if you fall; bank them at the Seed Vault in the hub. Rarity stays hidden until the seed hatches.`,
		13,
		DIM
	)
end

-- window ------------------------------------------------------------------------------------------------------

function Inventory.refresh()
	if not open then
		return
	end
	clear(grid)
	clear(toolbar)
	for name, b in sectionButtons do
		b.BackgroundColor3 = if name == section then ACCENT else PANEL
	end
	local snap = State.current or {}
	if section == "Armory" then
		renderArmory(snap)
	elseif section == "Creatures" then
		renderCreatures(snap)
	else
		renderSeeds(snap)
	end
end

function Inventory.isOpen(): boolean
	return open
end

function Inventory.setOpen(on: boolean)
	if on ~= open then
		Fx.sound(if on then "ui_open" else "ui_close")
	end
	open = on
	window.Visible = on
	confirmRelease = nil
	if on then
		local scale = window:FindFirstChildOfClass("UIScale") :: UIScale
		scale.Scale = 0.92
		TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		Inventory.refresh()
	end
end

function Inventory.toggle(which: string?)
	if which and (which ~= section or not open) then
		section = which
		Inventory.setOpen(true)
	else
		Inventory.setOpen(not open)
	end
end

function Inventory.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Inventory"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(960, 540)
	window.BackgroundColor3 = BG
	window.BackgroundTransparency = 0.05
	window.Visible = false
	corner(window, 14)
	stroke(window, Color3.fromRGB(110, 80, 190), 2)
	Instance.new("UIScale").Parent = window
	local fit = Instance.new("UISizeConstraint")
	fit.MaxSize = Vector2.new(960, 540)
	fit.Parent = window
	window.Parent = gui

	local title = text(window, "Inventory", 22, TEXT, true)
	title.Position = UDim2.fromOffset(18, 10)
	title.Size = UDim2.new(1, -80, 0, 30)
	local close = button(window, "X", Color3.fromRGB(90, 60, 110), function()
		Inventory.setOpen(false)
	end)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 10)
	close.Size = UDim2.fromOffset(34, 30)

	-- sections
	local side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.Position = UDim2.fromOffset(14, 54)
	side.Size = UDim2.new(0, 140, 1, -68)
	side.Parent = window
	vlist(side, 8)
	for i, name in { "Armory", "Creatures", "Seeds" } do
		local b = button(side, if name == "Creatures" then "Creature Backpack" else name, PANEL, function()
			section = name
			confirmRelease = nil
			Inventory.refresh()
		end)
		b.Size = UDim2.new(1, 0, 0, 40)
		b.TextWrapped = true
		b.LayoutOrder = i
		sectionButtons[name] = b
	end

	-- middle
	toolbar = Instance.new("Frame")
	toolbar.BackgroundTransparency = 1
	toolbar.Position = UDim2.fromOffset(166, 54)
	toolbar.Size = UDim2.new(1, -166 - 330, 0, 32)
	toolbar.Parent = window
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Padding = UDim.new(0, 5)
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.Parent = toolbar

	grid = Instance.new("ScrollingFrame")
	grid.BackgroundColor3 = PANEL
	grid.BackgroundTransparency = 0.1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(166, 92)
	grid.Size = UDim2.new(1, -166 - 330, 1, -106)
	grid.ScrollBarThickness = 6
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	corner(grid, 10)
	grid.Parent = window
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(122, 140)
	gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local gp = Instance.new("UIPadding")
	gp.PaddingLeft = UDim.new(0, 10)
	gp.PaddingTop = UDim.new(0, 10)
	gp.PaddingRight = UDim.new(0, 10)
	gp.PaddingBottom = UDim.new(0, 10)
	gp.Parent = grid

	-- detail
	local dScroll = Instance.new("ScrollingFrame")
	dScroll.BackgroundColor3 = PANEL
	dScroll.BackgroundTransparency = 0.1
	dScroll.BorderSizePixel = 0
	dScroll.AnchorPoint = Vector2.new(1, 0)
	dScroll.Position = UDim2.new(1, -14, 0, 54)
	dScroll.Size = UDim2.new(0, 310, 1, -68)
	dScroll.ScrollBarThickness = 4
	dScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dScroll.CanvasSize = UDim2.new()
	corner(dScroll, 10)
	dScroll.Parent = window
	-- inset by position, not UIPadding: scale children ignored the padding inside the scroller
	dScroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	detail = Instance.new("Frame")
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.fromOffset(12, 12)
	detail.Size = UDim2.new(1, -24, 0, 0)
	detail.AutomaticSize = Enum.AutomaticSize.Y
	detail.Parent = dScroll
	vlist(detail, 8)
	-- children keep their creation order in the list
	local order = 0
	detail.ChildAdded:Connect(function(c)
		if c:IsA("GuiObject") then
			order += 1
			c.LayoutOrder = order
		end
	end)

	State.Changed:Connect(function()
		Inventory.refresh()
	end)
end

return Inventory
