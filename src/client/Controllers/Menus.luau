--!strict
-- Class pick, level/XP, ability bar, stat allocation, inventory (creatures, weapons, seeds), Home Tree
-- panel (Seed Vault), seed pickups and the shared interact hint. The Soul Strand hatchery and its
-- reveal live in Hatchery.luau, which plugs into the hint and the panel through the API below. PLACEHOLDER styling until the UI art pass.
-- Display only: every button sends a request; the server decides and answers with a new snapshot.

local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local Classes = require(Shared.Content.Classes)
local SpeciesDefs = require(Shared.Content.Species)
local WeaponDefs = require(Shared.Content.Weapons)
local Stats = require(Shared.Logic.Stats)
local HubConfig = require(Shared.Config.Hub)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local Inventory = require(script.Parent.Inventory)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer :: Player

local BG = Color3.fromRGB(22, 18, 40)
local PANEL = Color3.fromRGB(34, 28, 60)
local ACCENT = Color3.fromRGB(160, 120, 255)
local TEXT = Color3.fromRGB(235, 228, 255)
local DIM = Color3.fromRGB(150, 140, 180)

local RARITY_COLOR: { [string]: Color3 } = {
	Common = Color3.fromRGB(190, 190, 200),
	Uncommon = Color3.fromRGB(110, 220, 120),
	Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(190, 110, 255),
	Legendary = Color3.fromRGB(255, 200, 70),
	Mythic = Color3.fromRGB(255, 90, 140),
	Secret = Color3.fromRGB(140, 255, 245),
}
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
local SLOT_KEYS = { basic = "LMB", signature = "E", dash = "Ctrl" }

local Menus = {}

local gui: ScreenGui
local panel: Frame
local panelTitle: TextLabel
local panelBody: ScrollingFrame
local openPanel: string? = nil
local customTitle = ""
local customRender: ((ScrollingFrame) -> ())? = nil
local classFrame: Frame

-- Small UI helpers --------------------------------------------------------------------------------------

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 6)
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextSize = size
	l.TextColor3 = color or TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, onClick: () -> (), color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color or ACCENT
	b.Size = UDim2.fromOffset(110, 30)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	corner(b, 8)
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

local function row(parent: Instance, height: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = PANEL
	f.Size = UDim2.new(1, -8, 0, height)
	corner(f, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = f
	f.Parent = parent
	return f
end

local function rowWithButton(
	parent: Instance,
	text: string,
	color: Color3?,
	btnText: string?,
	onClick: (() -> ())?
)
	local r = row(parent, 40)
	local l = label(r, text, 15, color, true)
	l.Size = UDim2.new(1, -120, 1, 0)
	if btnText and onClick then
		local b = button(r, btnText, onClick)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.fromScale(1, 0.5)
	end
	return r
end

local function speciesName(id: string): string
	local d = SpeciesDefs[id]
	return if d then d.displayName else id
end

local function toast(text: string, color: Color3?, seconds: number?)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, 110)
	l.Size = UDim2.fromOffset(520, 34)
	l.BackgroundColor3 = BG
	l.BackgroundTransparency = 0.25
	l.Font = Enum.Font.GothamBold
	l.TextSize = 17
	l.TextColor3 = color or TEXT
	l.Text = text
	corner(l, 10)
	l.Parent = gui
	Debris:AddItem(l, seconds or 3)
end

local function fmtTime(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Panels -------------------------------------------------------------------------------------------------

local function clearBody()
	for _, c in panelBody:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

local function renderStats(snap: any)
	local p = snap.player
	if not p then
		return
	end
	label(
		panelBody,
		`Level {p.level}   ·   {p.available} point(s) to spend   ·   max {p.cap} per stat`,
		15,
		DIM
	)
	local blurbs = {
		HP = "More health",
		Agility = "Move and attack faster",
		Focus = "Shorter cooldowns",
		Defense = "Take less damage",
		Power = "More damage (Summoner: stronger companions)",
	}
	for _, name in Stats.Names do
		local v = p.stats[name] or 0
		local canAdd = p.available > 0 and v < p.cap
		rowWithButton(
			panelBody,
			`{name}: {v}    {blurbs[name]}`,
			nil,
			if canAdd then "+1" else nil,
			function()
				Net.fire("AllocateStat", name)
			end
		)
	end
	if p.dev then
		label(panelBody, "Test tools (DEV place)", 14, DIM, true)
		local r = row(panelBody, 40)
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.Padding = UDim.new(0, 6)
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Parent = r
		button(r, "Level +10", function()
			Net.fire("DevCommand", "level", p.level + 10)
		end, Color3.fromRGB(90, 80, 130))
		button(r, "Reset stats", function()
			Net.fire("DevCommand", "resetStats")
		end, Color3.fromRGB(90, 80, 130))
		button(r, "Finish hatches", function()
			Net.fire("DevCommand", "finishHatch")
		end, Color3.fromRGB(90, 80, 130))
		local r2 = row(panelBody, 40)
		local list2 = list:Clone()
		list2.Parent = r2
		for _, c in { "Warrior", "Mage", "Ranger", "Summoner" } do
			local b = button(r2, c, function()
				Net.fire("ChooseClass", c)
			end, if p.class == c then ACCENT else Color3.fromRGB(90, 80, 130))
			b.Size = UDim2.fromOffset(100, 30)
		end
	end
end

local function renderVault(snap: any)
	local seeds = snap.seeds or {}
	label(panelBody, "Carried seeds are lost if you fall. Banked seeds are safe forever.", 14, DIM)
	local carried = seeds.carried or {}
	rowWithButton(
		panelBody,
		`Carrying {#carried} seed(s)`,
		nil,
		if #carried > 0 then "Bank all" else nil,
		function()
			Net.fire("HomeAction", "bank")
		end
	)
	label(panelBody, "Banked", 15, DIM, true)
	for _, s in seeds.banked or {} do
		rowWithButton(panelBody, `Soul Seed: {speciesName(s.speciesId)}`, nil, "Withdraw", function()
			Net.fire("HomeAction", "withdraw", s.id)
		end)
	end
end

function Menus.refresh()
	if (openPanel ~= nil) ~= panel.Visible then
		Fx.sound(if openPanel then "ui_open" else "ui_close")
	end
	if not openPanel then
		panel.Visible = false
		return
	end
	panel.Visible = true
	clearBody()
	local snap = State.current
	if openPanel == "stats" then
		panelTitle.Text = "Stats"
		renderStats(snap)
	elseif openPanel == "vault" then
		panelTitle.Text = "Seed Vault"
		renderVault(snap)
	elseif openPanel == "custom" and customRender then
		panelTitle.Text = customTitle
		customRender(panelBody)
	end
end

local function toggle(name: string)
	openPanel = if openPanel == name then nil else name
	Menus.refresh()
end

-- API for other controllers ------------------------------------------------------------------------------

Menus.RARITY_COLOR = RARITY_COLOR
Menus.TIERS = TIERS

function Menus.openCustom(title: string, render: (ScrollingFrame) -> ())
	customTitle = title
	customRender = render
	openPanel = "custom"
	Menus.refresh()
end

function Menus.close()
	openPanel = nil
	Menus.refresh()
end

function Menus.isOpen(): boolean
	return openPanel ~= nil
end

-- True while a panel or the class picker needs the real mouse cursor (aim lock and crosshair step aside).
function Menus.needsCursor(): boolean
	return openPanel ~= nil
		or UiKit.anyOpen()
		or Inventory.isOpen()
		or (classFrame ~= nil and classFrame.Visible)
end

function Menus.rowWithButton(
	parent: Instance,
	text: string,
	color: Color3?,
	btnText: string?,
	onClick: (() -> ())?
): Frame
	return rowWithButton(parent, text, color, btnText, onClick)
end

function Menus.label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	return label(parent, text, size, color, bold)
end

function Menus.toast(text: string, color: Color3?, seconds: number?)
	toast(text, color, seconds)
end

function Menus.speciesName(id: string): string
	return speciesName(id)
end

function Menus.fmtTime(sec: number): string
	return fmtTime(sec)
end

-- A controller that owns a station's window registers it here; open(station) runs when the player interacts.
local panelHandlers: { [string]: (BasePart) -> () } = {}
function Menus.registerPanel(panelName: string, open: (BasePart) -> ())
	panelHandlers[panelName] = open
end

-- Interact sources: fn(rootPosition) -> (text, action, distance, key "F"|"E") or nil.
export type InteractSource = (Vector3) -> (string?, (() -> ())?, number?, string?)
local interactSources: { InteractSource } = {}
function Menus.addInteractSource(fn: InteractSource)
	table.insert(interactSources, fn)
end

-- Soul Seed look (dan 2026-12-19): the hanging glow pod, one pod cut from the GlowPod prop.
local SEED_FALLBACK = Color3.fromRGB(200, 70, 220)
function Menus.makeSeedPod(height: number): BasePart
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("SoulSeedPod")
	local p: BasePart
	if template and template:IsA("BasePart") then
		p = template:Clone()
		p.Size = template.Size * (height / template.Size.Y)
	else
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.SmoothPlastic
		ball.Color = SEED_FALLBACK
		ball.Size = Vector3.new(height * 0.6, height, height * 0.6)
		p = ball
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Class picker -------------------------------------------------------------------------------------------

local function buildClassPicker()
	classFrame = Instance.new("Frame")
	classFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	classFrame.Position = UDim2.fromScale(0.5, 0.5)
	classFrame.Size = UDim2.fromOffset(760, 300)
	classFrame.BackgroundColor3 = BG
	classFrame.BackgroundTransparency = 0.1
	classFrame.Visible = false
	corner(classFrame, 14)
	classFrame.Parent = gui
	local title = label(classFrame, "Choose your class", 24, TEXT, true)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Position = UDim2.fromOffset(0, 12)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(16, 60)
	holder.Size = UDim2.new(1, -32, 1, -76)
	holder.Parent = classFrame
	local grid = Instance.new("UIListLayout")
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.Padding = UDim.new(0, 12)
	grid.Parent = holder
	for _, id in { "Warrior", "Mage", "Ranger", "Summoner" } do
		local c = Classes[id]
		local w = WeaponDefs[c.starterWeapon]
		local card = Instance.new("TextButton")
		card.Text = ""
		card.BackgroundColor3 = PANEL
		card.Size = UDim2.new(0.25, -9, 1, 0)
		corner(card, 12)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.PaddingTop = UDim.new(0, 10)
		pad.Parent = card
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 4)
		l.Parent = card
		label(card, c.displayName, 20, ACCENT, true)
		label(card, c.blurb, 14, TEXT).Size = UDim2.new(1, 0, 0, 40)
		label(card, `Weapon: {w.displayName}`, 13, DIM)
		label(card, `LMB  {w.basic.name}`, 13, TEXT)
		label(card, `E  {w.signature.name}`, 13, TEXT)
		card.Activated:Connect(function()
			Net.fire("ChooseClass", id)
		end)
		card.Parent = holder
	end
end

-- HUD: level, ability bar, seed slots -------------------------------------------------------------------

local levelText: TextLabel
local xpFill: Frame
local abilitySlots: {
	[string]: { name: TextLabel, shade: Frame, cd: TextLabel, ring: UIStroke, wasCooling: boolean },
} =
	{}
local seedSlots: { Frame } = {}

local function buildHud()
	local top = Instance.new("Frame")
	top.BackgroundColor3 = BG
	top.BackgroundTransparency = 0.25
	top.Position = UDim2.fromOffset(12, 60)
	top.Size = UDim2.fromOffset(230, 92)
	corner(top, 10)
	top.Parent = gui
	levelText = label(top, "", 15, TEXT, true)
	levelText.Position = UDim2.fromOffset(10, 4)
	levelText.Size = UDim2.new(1, -20, 0, 20)
	local xpBack = Instance.new("Frame")
	xpBack.BackgroundColor3 = Color3.fromRGB(15, 12, 28)
	xpBack.Position = UDim2.fromOffset(10, 28)
	xpBack.Size = UDim2.new(1, -20, 0, 8)
	corner(xpBack, 4)
	xpBack.Parent = top
	xpFill = Instance.new("Frame")
	xpFill.BackgroundColor3 = RARITY_COLOR.Legendary
	xpFill.Size = UDim2.fromScale(0, 1)
	corner(xpFill, 4)
	xpFill.Parent = xpBack
	local b1 = button(top, "Stats [C]", function()
		toggle("stats")
	end)
	b1.Position = UDim2.fromOffset(10, 48)
	b1.Size = UDim2.fromOffset(100, 34)
	local b2 = button(top, "Bag [B]", function()
		Inventory.toggle()
	end)
	b2.Position = UDim2.fromOffset(118, 48)
	b2.Size = UDim2.fromOffset(100, 34)

	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -92)
	bar.Size = UDim2.fromOffset(2 * 110 + 80 + 30, 54)
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.Parent = bar
	for _, slot in { "basic", "signature", "dash" } do
		local f = Instance.new("TextButton")
		f.Text = ""
		f.AutoButtonColor = false
		f.BackgroundColor3 = BG
		f.BackgroundTransparency = 0.2
		f.Size = UDim2.fromOffset(if slot == "dash" then 80 else 110, 54)
		corner(f, 10)
		f.Parent = bar
		local key = label(f, SLOT_KEYS[slot], 12, DIM, true)
		key.Position = UDim2.fromOffset(8, 2)
		key.Size = UDim2.new(1, -16, 0, 16)
		local name = label(f, "", 13, TEXT, true)
		name.Position = UDim2.fromOffset(8, 20)
		name.Size = UDim2.new(1, -16, 0, 30)
		local shade = Instance.new("Frame")
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		shade.BackgroundTransparency = 0.45
		shade.AnchorPoint = Vector2.new(0, 1)
		shade.Position = UDim2.fromScale(0, 1)
		shade.Size = UDim2.fromScale(1, 0)
		shade.BorderSizePixel = 0
		shade.Parent = f
		local cdText = label(f, "", 20, TEXT, true)
		cdText.Size = UDim2.fromScale(1, 1)
		cdText.TextXAlignment = Enum.TextXAlignment.Center
		cdText.ZIndex = 3
		local ring = Instance.new("UIStroke")
		ring.Color = ACCENT
		ring.Thickness = 0
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		ring.Parent = f
		abilitySlots[slot] = { name = name, shade = shade, cd = cdText, ring = ring, wasCooling = false }
		if slot == "dash" then
			name.Text = "Dash"
		end
		-- touch: the slot itself is the button
		local verb = if slot == "basic" then "Attack" elseif slot == "dash" then "Dash" else "Signature"
		Input.bindTouchButton(f, verb :: any)
	end

	local seedsBar = Instance.new("Frame")
	seedsBar.BackgroundColor3 = BG
	seedsBar.BackgroundTransparency = 0.25
	seedsBar.AnchorPoint = Vector2.new(0.5, 0)
	seedsBar.Position = UDim2.new(0.5, 0, 0, 56)
	seedsBar.Size = UDim2.fromOffset(4 * 46 + 90, 46)
	corner(seedsBar, 10)
	seedsBar.Parent = gui
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.VerticalAlignment = Enum.VerticalAlignment.Center
	sl.Padding = UDim.new(0, 6)
	sl.Parent = seedsBar
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.Parent = seedsBar
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	local t = label(seedsBar, "Seeds", 13, DIM, true)
	t.Size = UDim2.fromOffset(46, 36)
	for i = 1, 4 do
		local s = Instance.new("Frame")
		s.Size = UDim2.fromOffset(36, 36)
		s.BackgroundColor3 = PANEL
		s.LayoutOrder = i
		corner(s, 18)
		local l = label(s, "", 14, TEXT, true)
		l.Size = UDim2.fromScale(1, 1)
		l.TextXAlignment = Enum.TextXAlignment.Center
		if i == 4 then
			s.BackgroundTransparency = 0.6 -- reserved 4th seed slot
		end
		s.Parent = seedsBar
		table.insert(seedSlots, s)
	end
end

local function updateHud(snap: any)
	local p = snap.player
	if p then
		levelText.Text = `{p.class or "No class"}  ·  Level {p.level}`
		xpFill.Size = UDim2.fromScale(math.clamp(p.xp / math.max(1, p.xpToNext), 0, 1), 1)
		classFrame.Visible = p.class == nil
		local w = WeaponDefs[p.equipped or ""] or (p.class and WeaponDefs[Classes[p.class].starterWeapon])
		if w then
			abilitySlots.basic.name.Text = w.basic.name
			abilitySlots.signature.name.Text = w.signature.name
		end
	end
	local seeds = snap.seeds
	if seeds then
		for i, s in seedSlots do
			local seed = if i <= 3 then (seeds.carried or {})[i] else (seeds.reserved or nil)
			local l = s:FindFirstChildOfClass("TextLabel") :: TextLabel
			if seed then
				s.BackgroundColor3 = Color3.fromRGB(120, 255, 170)
				l.Text = speciesName(seed.speciesId):sub(1, 1)
				l.TextColor3 = BG
			else
				s.BackgroundColor3 = PANEL
				l.Text = ""
			end
		end
	end
end

-- Seed pickups (only the owner sees and can claim them) -------------------------------------------------

local drops: { [string]: BasePart } = {}
local AUTO_CLAIM = 7

local function spawnDrop(ev: any)
	if typeof(ev.pos) ~= "Vector3" or type(ev.id) ~= "string" then
		return
	end
	local p = Menus.makeSeedPod(2.2)
	p.Name = "SoulSeed"
	p.CFrame = CFrame.new(ev.pos + Vector3.new(0, 1.4, 0))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(220, 90, 255)
	light.Range = 8
	light.Brightness = 0.6
	light.Parent = p
	local id: string = ev.id
	p:SetAttribute("Label", `{ev.name or "Soul"} Seed`)
	local rest = p.CFrame
	p.CFrame = CFrame.new(ev.pos)
	p.Parent = workspace
	drops[id] = p
	-- pops out of the fallen creature in an arc, lands, then bobs. Same look for every rarity (veiled).
	local k = Instance.new("NumberValue")
	k.Changed:Connect(function(a)
		p.CFrame = CFrame.new(ev.pos:Lerp(rest.Position, a) + Vector3.new(0, 6 * 4 * a * (1 - a), 0))
			* CFrame.Angles(0, a * math.pi * 2, 0)
	end)
	TweenService:Create(k, TweenInfo.new(0.6, Enum.EasingStyle.Linear), { Value = 1 }):Play()
	Fx.sound("seed", ev.pos)
	task.delay(0.6, function()
		k:Destroy()
		if not p.Parent then
			return
		end
		p.CFrame = rest
		Fx.motes(rest.Position, Color3.fromRGB(220, 90, 255), 18)
		local beam = Instance.new("Part")
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Material = Enum.Material.SmoothPlastic
		beam.Shape = Enum.PartType.Cylinder
		beam.Color = Color3.fromRGB(200, 110, 255)
		beam.Transparency = 0.75
		beam.Size = Vector3.new(14, 0.6, 0.6)
		beam.CFrame = CFrame.new(rest.Position + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beam.Parent = p
		TweenService
			:Create(beam, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				Transparency = 0.9,
			})
			:Play()
		TweenService
			:Create(p, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				CFrame = rest + Vector3.new(0, 0.8, 0),
			})
			:Play()
	end)
end

local function removeDrop(id: any)
	local p = drops[id]
	if p then
		p:Destroy()
		drops[id] = nil
	end
end

local lastAuto = 0
local bagFullUntil = 0 -- after a "full" answer, wait before asking again
local function autoClaim()
	local now = os.clock()
	if now - lastAuto < 0.3 or now < bagFullUntil then
		return
	end
	lastAuto = now
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	for id, p in drops do
		if (p.Position - root.Position).Magnitude <= AUTO_CLAIM then
			Net.fire("ClaimSeed", id)
		end
	end
end

-- Interact hint: one "[F] ..." button for the nearest station or seed. Built here instead of
-- ProximityPrompts, which never show in this place (playtest 2026-12-19).

local SEED_REACH = 12
local hint: TextButton
local hintAction: (() -> ())? = nil
local openStation: BasePart? = nil

local hintKey = "F"

local function nearestInteract(): (string?, (() -> ())?, string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, nil, "F"
	end
	local bestText, bestFn, bestD, bestKey = nil, nil, math.huge, "F"
	for id, p in drops do
		local d = (p.Position - root.Position).Magnitude
		if d <= SEED_REACH and d < bestD then
			bestText, bestD = `Claim {p:GetAttribute("Label")}`, d
			bestFn = function()
				Net.fire("ClaimSeed", id)
			end
		end
	end
	for _, st in CollectionService:GetTagged("Station") do
		local panelName = st:GetAttribute("Panel")
		if st:IsA("BasePart") and type(panelName) == "string" then
			local d = (st.Position - root.Position) * Vector3.new(1, 0, 1)
			local reach = tonumber(st:GetAttribute("Reach")) or HubConfig.StationReach
			if d.Magnitude <= reach and d.Magnitude < bestD then
				bestText, bestD = tostring(st:GetAttribute("Prompt") or `Open {st.Name}`), d.Magnitude
				local part = st
				bestFn = function()
					openStation = part
					local custom = panelHandlers[panelName]
					if custom then
						custom(part)
					else
						openPanel = panelName
						Menus.refresh()
					end
				end
			end
		end
	end
	for _, source in interactSources do
		local text, fn, d, key = source(root.Position)
		if text and d and d < bestD then
			bestText, bestFn, bestD, bestKey = text, fn, d, key or "F"
		end
	end
	return bestText, bestFn, bestKey
end

local function buildHint()
	hint = Instance.new("TextButton")
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -156)
	hint.Size = UDim2.fromOffset(240, 36)
	hint.BackgroundColor3 = BG
	hint.BackgroundTransparency = 0.2
	hint.Font = Enum.Font.GothamBold
	hint.TextSize = 16
	hint.TextColor3 = TEXT
	hint.Visible = false
	corner(hint, 10)
	hint.Parent = gui
	hint.Activated:Connect(function()
		if hintAction then
			hintAction()
		end
	end)
end

local function updateHint()
	local text, fn, key = nearestInteract()
	hintAction = fn
	hintKey = key
	hint.Visible = text ~= nil and openPanel == nil and not UiKit.anyOpen()
	-- E doubles as the signature ability; while E means "interact", the ability waits.
	CombatClient.blocked.Signature = text ~= nil and fn ~= nil and key == "E" and openPanel == nil
	if text then
		hint.Text = if UserInputService.TouchEnabled or not fn
			then text
			else `Press {key} to {text:sub(1, 1):lower()}{text:sub(2)}`
	end
	if openPanel == "vault" then
		-- walked away from the station: close it
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local stillNear = openStation ~= nil
			and root ~= nil
			and ((openStation.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude
				<= HubConfig.StationReach + 4
		if not stillNear then
			openPanel = nil
			Menus.refresh()
		end
	end
end

local function onSeedEvent(ev: any)
	if type(ev) ~= "table" then
		return
	end
	local t = ev.t
	if t == "drop" then
		spawnDrop(ev)
	elseif t == "claimed" then
		local p = drops[ev.id]
		if p then
			Fx.sparks(p.Position, Color3.fromRGB(220, 90, 255), 16)
		end
		removeDrop(ev.id)
		Fx.sound("seed_claim")
		Fx.feed("seed", "Soul Seed", Color3.fromRGB(220, 130, 255))
		toast("Soul Seed claimed. Bank it at the Home Tree before you fall!", Color3.fromRGB(120, 255, 170))
	elseif t == "expired" then
		removeDrop(ev.id)
	elseif t == "teamfull" then
		toast("Your team is full. Unequip a creature first.", RARITY_COLOR.Legendary)
	elseif t == "full" then
		bagFullUntil = os.clock() + 8
		toast("Seed bag full. Bank your seeds at the Seed Vault.", RARITY_COLOR.Legendary)
	elseif t == "lost" then
		for id in drops do
			removeDrop(id)
		end
		if (tonumber(ev.count) or 0) > 0 then
			toast(`{ev.count} unbanked seed(s) lost.`, Color3.fromRGB(255, 120, 120), 4)
		end
	elseif t == "banked" then
		toast("Seeds banked. They're safe now.", Color3.fromRGB(120, 200, 255))
	elseif t == "ready" then
		toast("A seed on the Soul Strands is ready to hatch!", RARITY_COLOR.Legendary, 4)
	elseif t == "announce" then
		toast(`{ev.player} hatched a {ev.rarity} {ev.name}!`, RARITY_COLOR[tostring(ev.rarity)], 5)
	elseif t == "open" then
		openPanel = tostring(ev.panel)
		Menus.refresh()
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------

local function buildPanel()
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(620, 460)
	panel.BackgroundColor3 = BG
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	corner(panel, 14)
	panel.Parent = gui
	panelTitle = label(panel, "", 22, TEXT, true)
	panelTitle.Position = UDim2.fromOffset(16, 10)
	panelTitle.Size = UDim2.new(1, -80, 0, 30)
	local close = button(panel, "X", function()
		openPanel = nil
		Menus.refresh()
	end, Color3.fromRGB(90, 70, 120))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(36, 30)
	panelBody = Instance.new("ScrollingFrame")
	panelBody.BackgroundTransparency = 1
	panelBody.Position = UDim2.fromOffset(12, 52)
	panelBody.Size = UDim2.new(1, -24, 1, -64)
	panelBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panelBody.CanvasSize = UDim2.new()
	panelBody.ScrollBarThickness = 6
	panelBody.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panelBody
end

function Menus.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	buildHud()
	buildPanel()
	buildClassPicker()
	buildHint()
	State.Changed:Connect(function(snap)
		updateHud(snap)
		if openPanel then
			Menus.refresh()
		end
	end)
	Input.Pressed:Connect(function(verb)
		if verb == "Inventory" then
			Inventory.toggle()
		elseif verb == "Stats" then
			toggle("stats")
		elseif
			(verb == "Interact" or verb == "Signature")
			and hintAction
			and openPanel == nil
			and not UiKit.anyOpen()
		then
			-- each hint names its own key (all F today; E stays possible for future sources)
			if hintKey == (if verb == "Interact" then "F" else "E") then
				hintAction()
			end
		end
	end)
	Net.listen("SeedEvent", onSeedEvent)
	RunService.Heartbeat:Connect(function()
		autoClaim()
		updateHint()
		local now = os.clock()
		for slot, s in abilitySlots do
			local cd = CombatClient.Cooldown[slot]
			local f = if cd and cd.duration > 0 then math.clamp((cd.untilT - now) / cd.duration, 0, 1) else 0
			s.shade.Size = UDim2.fromScale(1, f)
			local cooling = f > 0 and cd ~= nil and cd.duration > 1
			s.cd.Text = if cooling and cd then string.format("%.0f", math.ceil(cd.untilT - now)) else ""
			s.name.TextTransparency = if cooling then 0.6 else 0
			if s.wasCooling and not cooling and slot ~= "dash" then
				-- ready again: a bright ring pulse and a soft chime
				s.ring.Thickness = 4
				s.ring.Transparency = 0
				TweenService:Create(s.ring, TweenInfo.new(0.5), { Thickness = 0, Transparency = 1 }):Play()
				Fx.sound("ready")
			end
			s.wasCooling = cooling
		end
	end)
	-- panels close on walking away from a station is handled by the server refusing; close on death
	player.CharacterAdded:Connect(function()
		if openPanel == "vault" or openPanel == "custom" then
			openPanel = nil
			Menus.refresh()
		end
	end)
	if UserInputService.TouchEnabled then
		toast("Tap the ability slots to fight.", DIM, 4)
	end
end

return Menus
