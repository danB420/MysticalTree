--!strict
-- The HUD. Top left: class, level, XP, gold and rubies. Top centre: carried Soul Seeds. Top right: round dock
-- buttons. Bottom centre: health and the three ability slots (on touch the slots sit in an arc round Roblox's jump
-- button, with a sprint switch). Also: reward cards, status chips, creature health bars and the trip summary.
-- Kept free for others: quest tracker (top left, y 190 on), boss bar (under the seeds), group frames (top right,
-- y 128 on), companion portraits (left of the ability slots).
-- Phones (UiScale.compact): seeds and dock move up beside Roblox's own buttons, which frees the row below them.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local FxConfig = require(Shared.Config.Fx)
local HeartConfig = require(Shared.Config.Heart)
local PlayerConfig = require(Shared.Config.Player)
local UiArt = require(Shared.Config.UiArt)
local Zones = require(Shared.Config.Zones)
local Chests = require(Shared.Content.Chests)
local Classes = require(Shared.Content.Classes)
local Foods = require(Shared.Content.Foods)
local Species = require(Shared.Content.Species)
local WeaponDefs = require(Shared.Content.Weapons)
local Net = require(Shared.Net.Net)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Inventory = require(script.Parent.Inventory)
local Menus = require(script.Parent.Menus)
local Quiet = require(script.Parent.Quiet)
local Settings = require(script.Parent.Settings)
local State = require(script.Parent.State)
local UiScale = require(script.Parent.UiScale)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer :: Player
local Color = UiKit.Color
local CENTRE = Enum.TextXAlignment.Center
local HURT = Color3.fromRGB(230, 130, 110)

local Hud = {}

local onTouch = UiScale.touch

-- Calls place() now and whenever the screen, the input or the interface size changes.
local function placed(gui: ScreenGui, place: () -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	UiScale.Changed:Connect(place)
	task.defer(place)
end

-- How far above the gui's top edge the strip with Roblox's own buttons begins, in design pixels.
local function topStrip(): number
	return GuiService:GetGuiInset().Y / math.max(UiScale.get(), 0.01)
end

-- A controller written elsewhere that may not be there: its toggle(), or nothing.
local function toggleOf(name: string)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return
	end
	local ok, controller = pcall(function(): any
		return (require :: any)(module)
	end)
	local c: any = controller
	local usable = ok and type(c) == "table" and type(c.toggle) == "function"
	if usable then
		c.toggle()
	elseif not ok then
		warn(`[Hud] {name}: {controller}`)
	end
end

-- Top left: who you are and what you own ----------------------------------------------------------------------

local function buildIdentity(gui: ScreenGui): (any) -> ()
	local box = Instance.new("Frame")
	box.Name = "Identity"
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(12, 8)
	box.Size = UDim2.fromOffset(300, 112)
	box.Parent = gui

	local plate = UiKit.panel(box, UDim2.fromOffset(222, 62))
	plate.Position = UDim2.fromOffset(46, 6)
	plate.BackgroundTransparency = 0.12
	local level = UiKit.text(plate, "", { size = 17, bold = true, wrap = false })
	level.Position = UDim2.fromOffset(46, 7)
	level.Size = UDim2.new(1, -56, 0, 22)
	local back, setXp = UiKit.bar(plate, UDim2.new(1, -58, 0, 17), Color.xp)
	back.Position = UDim2.fromOffset(46, 34)

	local disc = Instance.new("Frame")
	disc.Size = UDim2.fromOffset(76, 76)
	disc.BackgroundColor3 = Color.bark
	disc.BorderSizePixel = 0
	disc.ZIndex = 3
	UiKit.corner(disc, 38)
	if not UiKit.ornament(disc, "slot") then
		UiKit.stroke(disc, Color.gold, 2.5)
	end
	disc.Parent = box
	local icon: GuiObject? = nil
	local shownClass = ""

	local purse = Instance.new("Frame")
	purse.BackgroundColor3 = Color.ink
	purse.BackgroundTransparency = 0.25
	purse.BorderSizePixel = 0
	purse.AutomaticSize = Enum.AutomaticSize.X
	purse.Position = UDim2.fromOffset(82, 74)
	purse.Size = UDim2.fromOffset(0, 32)
	UiKit.corner(purse, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 12)
	pad.Parent = purse
	UiKit.list(purse, 14, true)
	local goldRow, gold = UiKit.iconText(purse, "gold", "0", 16)
	local rubyRow, rubies = UiKit.iconText(purse, "ruby", "0", 16)
	goldRow.LayoutOrder, rubyRow.LayoutOrder = 1, 2
	purse.Parent = box

	-- gold counts up to its new value instead of jumping
	local goldValue = Instance.new("NumberValue")
	goldValue.Changed:Connect(function(v)
		gold.Text = UiKit.number(v)
	end)
	local first = true

	return function(snap: any)
		local p = snap.player
		if p then
			local class = p.class or ""
			if class ~= shownClass then
				shownClass = class
				if icon then
					icon:Destroy()
				end
				local new = UiKit.icon(disc, if class == "" then "home" else class, 50)
				new.AnchorPoint = Vector2.new(0.5, 0.5)
				new.Position = UDim2.fromScale(0.5, 0.5)
				new.ZIndex = 2
				icon = new
				local tint = UiArt.ClassColor[class]
				disc.BackgroundColor3 = if tint then tint:Lerp(Color.ink, 0.45) else Color.bark
			end
			level.Text = `Level {p.level}`
			if p.level >= PlayerConfig.MaxLevel then
				setXp(1, "Highest level")
			else
				setXp(p.xp / math.max(1, p.xpToNext), `{UiKit.number(p.xp)} / {UiKit.number(p.xpToNext)}`)
			end
		end
		local w = snap.wallet
		if w then
			rubies.Text = UiKit.number(w.rubies or 0)
			local target = w.gold or 0
			if first then
				first = false
				goldValue.Value = target
				gold.Text = UiKit.number(target)
			elseif goldValue.Value ~= target then
				TweenService:Create(goldValue, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Value = target })
					:Play()
			end
		end
	end
end

-- The Heart's blessing under the purse, with the time it has left.
local function buildBlessing(gui: ScreenGui): (any) -> ()
	local chip = Instance.new("Frame")
	chip.Name = "Blessing"
	chip.BackgroundColor3 = Color.ink
	chip.BackgroundTransparency = 0.25
	chip.BorderSizePixel = 0
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Position = UDim2.fromOffset(94, 120)
	chip.Size = UDim2.fromOffset(0, 30)
	chip.Visible = false
	UiKit.corner(chip, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 12)
	pad.Parent = chip
	UiKit.list(chip, 14, true)
	chip.Parent = gui
	local shown = ""
	local label: TextLabel? = nil
	local endsAt = 0
	task.spawn(function()
		while true do
			local b = HeartConfig.Blessings[shown]
			local left = endsAt - os.clock()
			chip.Visible = b ~= nil and left > 0
			if b and label and left > 0 then
				label.Text = `{b.short}  {Menus.fmtTime(left)}`
			end
			task.wait(1)
		end
	end)
	return function(snap: any)
		local h = snap.heart
		local kind = if type(h) == "table" then h.kind or "" else ""
		if kind ~= "" then
			endsAt = os.clock() + (tonumber(h.left) or 0) - State.age()
		end
		if kind == shown then
			return
		end
		shown = kind
		for _, d in chip:GetChildren() do
			if d:IsA("GuiObject") then
				d:Destroy()
			end
		end
		label = nil
		local b = HeartConfig.Blessings[kind]
		if b then
			local _, text = UiKit.iconText(chip, b.icon, b.short, 14, b.color)
			label = text
		end
		chip.Visible = b ~= nil
	end
end

-- Top centre: carried seeds -----------------------------------------------------------------------------------

local function buildSeeds(gui: ScreenGui): (any) -> ()
	local row = Instance.new("Frame")
	row.Name = "Seeds"
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 8)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 54)
	row.BackgroundColor3 = Color.ink
	row.BackgroundTransparency = 0.25
	row.BorderSizePixel = 0
	UiKit.corner(row, 10)
	UiKit.stroke(row, Color.line, 1.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 14)
	pad.Parent = row
	UiKit.list(row, 7, true)
	row.Parent = gui
	placed(gui, function()
		-- phones: between Roblox's buttons and the dock
		row.Position = if UiScale.compact()
			then UDim2.new(0.39, 0, 0, 10 - topStrip())
			else UDim2.new(0.5, 0, 0, 8)
	end)

	local cups: { { frame: Frame, icon: GuiObject, stroke: UIStroke } } = {}
	local function cup(order: number)
		local f = Instance.new("Frame")
		f.LayoutOrder = order
		f.Size = UDim2.fromOffset(42, 42)
		f.BackgroundColor3 = Color3.fromRGB(18, 13, 17)
		f.BorderSizePixel = 0
		UiKit.corner(f, 21)
		local s = UiKit.stroke(f, Color.line, 1.5)
		local i = UiKit.icon(f, "seed", 36, Color3.fromRGB(206, 128, 240))
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Visible = false
		f.Parent = row
		table.insert(cups, { frame = f, icon = i, stroke = s })
	end
	local capacity = 0
	local count = UiKit.text(row, "", { size = 14, bold = true, color = Color.dim, wrap = false, order = 50 })
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromOffset(0, 20)
	local before = -1

	return function(snap: any)
		local seeds = snap.seeds
		if not seeds then
			return
		end
		local carried = seeds.carried or {}
		local room = seeds.capacity or 3
		local kept = if seeds.reserved then 1 else 0
		if room + kept ~= capacity then
			capacity = room + kept
			for _, c in cups do
				c.frame:Destroy()
			end
			table.clear(cups)
			for i = 1, capacity do
				cup(i)
			end
		end
		for i, c in cups do
			local reserved = i > room -- the kept seed sits apart, in gold
			local filled = reserved or carried[i] ~= nil
			c.icon.Visible = filled
			c.stroke.Color = if reserved
				then Color.gold
				elseif filled then Color3.fromRGB(176, 122, 214)
				else Color.line
			c.frame.BackgroundColor3 = if filled
				then Color3.fromRGB(58, 36, 66)
				else Color3.fromRGB(18, 13, 17)
		end
		local full = #carried >= room
		count.Text = if full then "Full" else `{#carried} / {room}`
		count.TextColor3 = if full then Color.gold else Color.dim
		if before >= 0 and #carried > before then
			local newest = cups[math.min(#carried, room)]
			if newest then
				local pop = Instance.new("UIScale")
				pop.Scale = 1.5
				pop.Parent = newest.frame
				local t = TweenService:Create(pop, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 })
				t.Completed:Once(function()
					pop:Destroy()
				end)
				t:Play()
			end
		end
		before = #carried
	end
end

-- Top right: dock ------------------------------------------------------------------------------------------------

type DockButton = { button: TextButton, key: TextLabel, dot: Frame, verb: any }

local function buildDock(gui: ScreenGui): (any) -> ()
	local dock = Instance.new("Frame")
	dock.Name = "Dock"
	dock.AnchorPoint = Vector2.new(1, 0)
	dock.Position = UDim2.new(1, -12, 0, 8)
	dock.Size = UDim2.fromOffset(6 * 60, 78)
	dock.BackgroundTransparency = 1
	local spread = UiKit.list(dock, 8, true)
	spread.HorizontalAlignment = Enum.HorizontalAlignment.Right
	dock.Parent = gui

	local buttons: { [string]: DockButton } = {}
	local function add(order: number, name: string, icon: string, verb: any, open: () -> ())
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Size = UDim2.fromOffset(52, 74)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.Size = UDim2.fromOffset(52, 52)
		b.BackgroundColor3 = Color.bark
		b.BorderSizePixel = 0
		b:SetAttribute("Sfx", "none") -- the window itself makes the sound
		UiKit.corner(b, 26)
		local art = UiKit.ornament(b, "disc")
		if art then
			b.BackgroundTransparency = 1
		else
			UiKit.stroke(b, Color.gold, 2)
			UiKit.shade(b, 0.7)
		end
		local i = UiKit.icon(b, icon, 34)
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.ZIndex = 2
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.new(1, -7, 0, 7)
		dot.Size = UDim2.fromOffset(14, 14)
		dot.BackgroundColor3 = Color3.fromRGB(226, 92, 76)
		dot.BorderSizePixel = 0
		dot.Visible = false
		dot.ZIndex = 4
		UiKit.corner(dot, 7)
		UiKit.stroke(dot, Color.parchment, 1.5)
		dot.Parent = b
		local pop = Instance.new("UIScale")
		pop.Parent = b
		local function hover(on: boolean)
			TweenService:Create(pop, TweenInfo.new(0.12), { Scale = if on then 1.1 else 1 }):Play()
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
		b.Activated:Connect(open)
		b.Parent = holder
		local key = UiKit.text(holder, "", { size = 13, bold = true, align = CENTRE, wrap = false })
		key.Position = UDim2.fromOffset(0, 54)
		key.Size = UDim2.new(1, 0, 0, 17)
		key.TextStrokeColor3 = Color.ink
		key.TextStrokeTransparency = 0.3
		holder.Parent = dock
		buttons[name] = { button = b, key = key, dot = dot, verb = verb }
	end

	local fresh: { [string]: boolean } = {} -- something new since the window was last opened
	local function open(name: string, run: () -> ()): () -> ()
		return function()
			fresh[name] = nil
			buttons[name].dot.Visible = false
			run()
		end
	end
	local quests = open("Quests", function()
		toggleOf("QuestLog")
	end)
	local map = open("Map", function()
		toggleOf("MapUi")
	end)
	local party = open("Party", function()
		toggleOf("PartyUi")
	end)
	add(
		1,
		"Bag",
		"bag",
		"Inventory",
		open("Bag", function()
			Inventory.toggle()
		end)
	)
	add(2, "Stats", "stats", "Stats", open("Stats", Menus.toggleStats))
	add(3, "Quests", "quest", "Quests", quests)
	add(4, "Map", "map", "Map", map)
	add(5, "Party", "party", "Party", party)
	add(6, "Settings", "settings", nil, open("Settings", Settings.toggle))

	-- A window may listen for its own key as well: only step in when nothing opened or closed on this press.
	local lastChange = 0
	UiKit.WindowChanged.Event:Connect(function()
		lastChange = os.clock()
	end)
	local byVerb: { [string]: () -> () } = { Quests = quests, Map = map, Party = party }
	Input.Pressed:Connect(function(verb)
		local run = byVerb[verb]
		if run and not Menus.isChoosing() then
			local pressed = os.clock()
			task.delay(0.03, function()
				if lastChange < pressed - 0.05 then
					run()
				end
			end)
		end
	end)
	local function labels()
		for _, b in buttons do
			b.key.Text = if b.verb then Input.label(b.verb) else ""
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(labels)
	labels()

	Net.listen("GameEvent", function(ev: any)
		if type(ev) ~= "table" then
			return
		elseif ev.t == "discovered" then
			fresh.Map = true
		elseif ev.t == "party" and ev.kind == "invite" then
			fresh.Party = true
		end
	end)
	UiKit.WindowChanged.Event:Connect(function(name, isOpen)
		if isOpen and name == "Inventory" then
			fresh.Bag = nil
		end
	end)

	placed(gui, function()
		local compact = UiScale.compact()
		local px = if compact then 62 else 52
		for _, b in buttons do
			b.button.Size = UDim2.fromOffset(px, px);
			(b.button.Parent :: Frame).Size = UDim2.fromOffset(px, px + 22)
		end
		spread.Padding = UDim.new(0, if compact then 5 else 8)
		dock.Size = UDim2.fromOffset(6 * (px + 8), px + 26)
		dock.Position = if compact then UDim2.new(1, -8, 0, 6 - topStrip()) else UDim2.new(1, -12, 0, 8)
	end)

	local owned = -1
	return function(snap: any)
		local p = snap.player
		if p and snap.seeds then
			local n = #(p.weapons or {}) + #(snap.seeds.creatures or {})
			if owned >= 0 and n > owned and not Inventory.isOpen() then
				fresh.Bag = true
			end
			owned = n
		end
		local chests = false
		for _, n in (snap.bag and snap.bag.chests) or {} do
			chests = chests or (tonumber(n) or 0) > 0
		end
		buttons.Bag.dot.Visible = fresh.Bag == true or chests
		buttons.Stats.dot.Visible = p ~= nil and p.available > 0
		buttons.Quests.dot.Visible = snap.quests ~= nil and #(snap.quests.ready or {}) > 0
		buttons.Map.dot.Visible = fresh.Map == true
		buttons.Party.dot.Visible = fresh.Party == true
	end
end

-- Ability slots ------------------------------------------------------------------------------------------------------

type Slot = {
	frame: TextButton,
	icon: GuiObject,
	key: TextLabel,
	cooldown: TextLabel,
	left: UIGradient,
	right: UIGradient,
	sweep: Frame,
	ready: UIStroke,
	cooling: boolean,
	verb: any,
	size: number,
}

-- One half of the round cooldown shade: a clipped half circle whose gradient turns like a clock hand.
local function halfShade(parent: Instance, rightSide: boolean): UIGradient
	local clip = Instance.new("Frame")
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Position = UDim2.fromScale(if rightSide then 0.5 else 0, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	local disc = Instance.new("Frame")
	disc.BackgroundColor3 = Color3.fromRGB(10, 7, 12)
	disc.BorderSizePixel = 0
	disc.Position = UDim2.fromScale(if rightSide then -1 else 0, 0)
	disc.Size = UDim2.fromScale(2, 1)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = disc
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.499, 1),
		NumberSequenceKeypoint.new(0.5, 0.28),
		NumberSequenceKeypoint.new(1, 0.28),
	})
	g.Parent = disc
	disc.Parent = clip
	clip.Parent = parent
	return g
end

local function buildSlot(parent: Instance, name: string, icon: string, px: number, verb: any): Slot
	local f = Instance.new("TextButton")
	f.Name = name
	f.Text = ""
	f.AutoButtonColor = false
	f.Selectable = false -- the gamepad has its own buttons for these
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(px, px)
	f.BackgroundColor3 = Color.bark
	f.BorderSizePixel = 0
	f:SetAttribute("Sfx", "none")
	local corner = UiKit.corner(f, 0)
	corner.CornerRadius = UDim.new(0.5, 0)
	local inner = UiKit.icon(f, icon, math.floor(px * 0.62))
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	local sweep = Instance.new("Frame")
	sweep.BackgroundTransparency = 1
	sweep.Position = UDim2.fromScale(0.09, 0.09)
	sweep.Size = UDim2.fromScale(0.82, 0.82)
	sweep.ZIndex = 2
	sweep.Visible = false
	local right, left = halfShade(sweep, true), halfShade(sweep, false)
	sweep.Parent = f
	local ring = UiKit.ornament(f, "slot")
	if ring then
		ring.ZIndex = 3
		f.BackgroundTransparency = 0
	else
		UiKit.stroke(f, Color.gold, 2.5)
	end
	local glow = Instance.new("Frame") -- "ready again": a bright ring that fades
	glow.BackgroundTransparency = 1
	glow.Size = UDim2.fromScale(1, 1)
	glow.ZIndex = 4
	UiKit.corner(glow, 0).CornerRadius = UDim.new(0.5, 0)
	local ready = UiKit.stroke(glow, Color3.fromRGB(255, 226, 150), 0)
	ready.Transparency = 1
	glow.Parent = f
	local cd = UiKit.text(f, "", { size = math.floor(px * 0.36), bold = true, align = CENTRE, wrap = false })
	cd.Size = UDim2.fromScale(1, 1)
	cd.ZIndex = 5
	cd.TextStrokeColor3 = Color.ink
	cd.TextStrokeTransparency = 0.2
	local key = UiKit.text(f, "", { size = 13, bold = true, align = CENTRE, wrap = false })
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.new(0.5, 0, 1, -1)
	key.Size = UDim2.fromOffset(28, 19)
	key.BackgroundTransparency = 0
	key.BackgroundColor3 = Color.ink
	key.ZIndex = 6
	UiKit.corner(key, 5)
	UiKit.stroke(key, Color.line, 1)
	f.Parent = parent
	if verb == "Sprint" then
		f.Activated:Connect(function()
			Input.toggle(verb)
		end)
	else
		Input.bindTouchButton(f, verb)
	end -- on touch the slot is the button; with a mouse it can be clicked too
	return {
		frame = f,
		icon = inner,
		key = key,
		cooldown = cd,
		left = left,
		right = right,
		sweep = sweep,
		ready = ready,
		cooling = false,
		verb = verb,
		size = px,
	}
end

-- fraction of the cooldown still to go: 1 = just used, 0 = ready
local function setSweep(s: Slot, fraction: number)
	s.sweep.Visible = fraction > 0
	local angle = (1 - fraction) * 360
	s.right.Rotation = math.min(angle, 180)
	s.left.Rotation = math.max(angle, 180)
end

local function buildAbilities(gui: ScreenGui): (any) -> ()
	local slots: { [string]: Slot } = {
		basic = buildSlot(gui, "Basic", "sword", 64, "Attack"),
		signature = buildSlot(gui, "Signature", "Power", 78, "Signature"),
		dash = buildSlot(gui, "Dash", "dash", 58, "Dash"),
	}
	-- touch only: a switch, because there is no key to hold
	local sprint = buildSlot(gui, "Sprint", "MovementSpeed", 58, "Sprint")
	sprint.key.Text = "Run" -- the picture alone was overlooked on a real phone (dan 2026-12-24)
	local running: boolean? = nil

	local function jumpButton(): GuiObject?
		local touchGui = (gui.Parent :: Instance):FindFirstChild("TouchGui")
		local button = touchGui and touchGui:FindFirstChild("JumpButton", true)
		return if button and button:IsA("GuiObject") and button.AbsoluteSize.X > 0 then button else nil
	end

	local function place()
		local touch = onTouch()
		sprint.frame.Visible = touch
		for _, s in slots do
			s.key.Text = Input.label(s.verb)
			s.key.Visible = not touch
			s.key.Size = UDim2.fromOffset(math.max(24, 12 + 9 * #s.key.Text), 19)
		end
		if not touch then
			local sizes = { basic = 64, signature = 78, dash = 58 }
			local at = { basic = -82, signature = 0, dash = 79 }
			for name, s in slots do
				s.frame.Size = UDim2.fromOffset(sizes[name], sizes[name])
				s.frame.Position = UDim2.new(0.5, at[name], 1, -100)
			end
			return
		end
		-- The buttons stand round Roblox's jump button, so the thumb rolls from one to the next. Its place differs
		-- between devices and control schemes: ask it, and guess only while it isn't there (70 px on phones, 120 px
		-- on tablets, lower right corner; screen pixels).
		local k = math.max(UiScale.get(), 0.01)
		local view = gui.AbsoluteSize
		local small = math.min(view.X, view.Y) <= 500
		local px = if small then 70 else 120
		local jumpX = (if small then px * 1.5 - 10 else px * 1.5 - 10) - px / 2
		local jumpY = (if small then px + 20 else px * 1.75) - px / 2
		local jump = jumpButton()
		if jump then
			local centre = jump.AbsolutePosition + jump.AbsoluteSize / 2 - gui.AbsolutePosition
			px, jumpX, jumpY = jump.AbsoluteSize.X, view.X - centre.X, view.Y - centre.Y
		end
		local radius = px / 2 / k
		-- Phones differ in how close the jump button is to the edge, and what crosses the edge is cut off (dan's
		-- iPhone 14, 2026-12-24: half of the sprint button). x to the right, y up, from the jump button's centre.
		local EDGE, GAP = 10, 6
		local right, bottom = jumpX / k - EDGE, EDGE - jumpY / k
		local function put(s: Slot, size: number, x: number, y: number)
			s.frame.Size = UDim2.fromOffset(size, size)
			s.frame.Position = UDim2.new(1, -jumpX / k + x, 1, -jumpY / k - y)
		end
		-- counterclockwise; each stands at its angle, or as far on as the edge and the one before it ask for
		local arc = {
			{ slot = slots.dash, size = 68, angle = 76 },
			{ slot = slots.signature, size = 80, angle = 128 },
			{ slot = slots.basic, size = 96, angle = 184 },
		}
		local before: { size: number, angle: number, d: number, x: number, y: number }? = nil
		local dashX, dashY = 0, 0
		for _, a in arc do
			local d = radius + a.size / 2 + 16
			local angle = math.max(a.angle, math.deg(math.acos(math.clamp((right - a.size / 2) / d, -1, 1))))
			local apart = 0
			if before then
				apart = (before.size + a.size) / 2 + GAP
				local cos = (before.d ^ 2 + d ^ 2 - apart ^ 2) / (2 * before.d * d)
				angle = math.max(angle, before.angle + math.deg(math.acos(math.clamp(cos, -1, 1))))
			end
			local x, y = math.cos(math.rad(angle)) * d, math.sin(math.rad(angle)) * d
			if y < bottom + a.size / 2 then -- no room below: along the bottom edge instead
				y = bottom + a.size / 2
				x = -math.sqrt(math.max(d ^ 2 - y ^ 2, 0))
				if before then
					x = math.min(x, before.x - math.sqrt(math.max(apart ^ 2 - (y - before.y) ^ 2, 0)))
				end
			end
			before = { size = a.size, angle = angle, d = d, x = x, y = y }
			if a.slot == slots.dash then
				dashX, dashY = x, y
			end
			put(a.slot, a.size, x, y)
		end
		-- sprint: right of the jump button, or above dash where there is no room (16 = its label hangs below)
		local size = 70
		local d = radius + size / 2 + 16
		local x, y = math.cos(math.rad(24)) * d, math.sin(math.rad(24)) * d
		if x > right - size / 2 then
			x = math.min(right - size / 2, dashX + 14)
			y = dashY + math.sqrt(((size + 68) / 2 + 16) ^ 2 - (x - dashX) ^ 2)
		end
		put(sprint, size, x, y)
		sprint.key.Size = UDim2.fromOffset(54, 26)
		sprint.key.TextSize = 18
	end
	placed(gui, place)
	task.spawn(function() -- Roblox makes its touch buttons late, and anew when the way of moving changes
		local at, size, view, scale = Vector2.zero, Vector2.zero, Vector2.zero, 0
		while true do
			local jump = if onTouch() then jumpButton() else nil
			if
				jump
				and (
					jump.AbsolutePosition ~= at
					or jump.AbsoluteSize ~= size
					or gui.AbsoluteSize ~= view
					or UiScale.get() ~= scale
				)
			then
				at, size, view, scale =
					jump.AbsolutePosition, jump.AbsoluteSize, gui.AbsoluteSize, UiScale.get()
				place()
			end
			task.wait(0.5)
		end
	end)

	local swap: { [string]: string } = {}
	local function setIcon(name: string, icon: string, tint: Color3)
		local s = slots[name]
		if swap[name] ~= icon then
			swap[name] = icon
			UiKit.setIcon(s.icon, icon)
		end
		s.frame.BackgroundColor3 = tint
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local on = Input.isHeld("Sprint")
		if on ~= running then
			running = on
			sprint.frame.BackgroundColor3 = if on then Color.moss else Color3.fromRGB(38, 52, 50)
			sprint.ready.Transparency = if on then 0 else 1
			sprint.ready.Thickness = if on then 3 else 0
			sprint.key.BackgroundColor3 = if on then Color.gold else Color.ink
			sprint.key.TextColor3 = if on then Color.ink else Color.parchment
		end
		for name, s in slots do
			local cd = CombatClient.Cooldown[name]
			local left = if cd then cd.untilT - now else 0
			local f = if cd and cd.duration > 0 then math.clamp(left / cd.duration, 0, 1) else 0
			setSweep(s, f)
			local cooling = f > 0 and cd ~= nil and cd.duration > 1
			s.cooldown.Text = if not cooling
				then ""
				elseif left < 1 then string.format("%.1f", left)
				else tostring(math.ceil(left))
			if s.cooling and not cooling and name ~= "dash" then
				s.ready.Thickness, s.ready.Transparency = 6, 0
				TweenService:Create(s.ready, TweenInfo.new(0.55), { Thickness = 0, Transparency = 1 }):Play()
				Fx.sound("ready")
			end
			s.cooling = cooling
		end
	end)

	return function(snap: any)
		local p = snap.player
		if not p then
			return
		end
		local class = p.class and Classes[p.class]
		local w = WeaponDefs[p.equipped or ""] or (class and WeaponDefs[class.starterWeapon])
		if w then
			local tint = w.fxColor:Lerp(Color.ink, 0.68)
			setIcon("basic", w.weaponType, tint)
			setIcon("signature", UiArt.Signatures[w.signature.kind] or "Power", tint)
		end
		slots.dash.frame.BackgroundColor3 = Color3.fromRGB(38, 52, 50)
	end
end

local function buildHealth(gui: ScreenGui)
	local back, set = UiKit.bar(gui, UDim2.fromOffset(340, 24), Color.health)
	back.Name = "Health"
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -18)

	-- the screen's edges redden when health is low
	local warn_ = Instance.new("Frame")
	warn_.Name = "LowHealth"
	warn_.BackgroundTransparency = 1
	warn_.AnchorPoint = Vector2.new(0.5, 0.5)
	warn_.Position = UDim2.fromScale(0.5, 0.5)
	warn_.Size = back.Size + UDim2.fromOffset(10, 10)
	UiKit.corner(warn_, 8)
	local pulse = UiKit.stroke(warn_, HURT, 3)
	pulse.Transparency = 1
	warn_.Parent = back

	local low = false
	RunService.Heartbeat:Connect(function()
		if low then
			pulse.Transparency = 0.45 + 0.4 * math.sin(os.clock() * 5)
		end
	end)
	local function hook(char: Model)
		local hum = char:WaitForChild("Humanoid", 20) :: Humanoid?
		if not hum then
			return
		end
		local function update()
			local f = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			set(f, `{UiKit.number(math.ceil(hum.Health))} / {UiKit.number(hum.MaxHealth)}`)
			low = f > 0 and f < 0.3
			if not low then
				pulse.Transparency = 1
			end
		end
		hum.HealthChanged:Connect(update)
		hum:GetPropertyChangedSignal("MaxHealth"):Connect(update)
		update()
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook, player.Character)
	end
end

-- Creature health bars ---------------------------------------------------------------------------------------------

local TIER_COLOR: { [string]: Color3 } = { Elite = Color.gold }

local BADGE = 38

-- The creature's level on the left of its bar: a number over a small paw, on the colour of its zone (Config/Zones).
local function levelBadge(gui: BillboardGui, model: Model, tint: Color3)
	local species = Species[tostring(model:GetAttribute("SpeciesId"))]
	local zone = Zones.of(if species then species.biome else nil)
	local disc = Instance.new("Frame")
	disc.Name = "Level"
	disc.AnchorPoint = Vector2.new(0, 0.5)
	disc.Position = UDim2.new(0, 2, 0.5, 0)
	disc.Size = UDim2.fromOffset(BADGE - 4, BADGE - 4)
	disc.BackgroundColor3 = zone.color
	disc.BorderSizePixel = 0
	disc.ZIndex = 3
	UiKit.corner(disc, BADGE)
	UiKit.stroke(disc, tint:Lerp(Color.ink, 0.35), 2)
	UiKit.shade(disc, 0.62)
	local paw = UiKit.icon(disc, "creature", BADGE - 8, Color.ink)
	paw.AnchorPoint = Vector2.new(0.5, 0.5)
	paw.Position = UDim2.fromScale(0.5, 0.5)
	paw.ZIndex = 4
	if paw:IsA("ImageLabel") then
		paw.ImageColor3 = zone.color:Lerp(Color.ink, 0.35)
		paw.ImageTransparency = 0.35
	end
	local number = UiKit.text(disc, "", { size = 18, bold = true, align = CENTRE, wrap = false })
	number.Size = UDim2.fromScale(1, 1)
	number.TextYAlignment = Enum.TextYAlignment.Center
	number.TextStrokeColor3 = Color.ink
	number.TextStrokeTransparency = 0
	number.ZIndex = 5
	local function show()
		local level = tonumber(model:GetAttribute("Level"))
		disc.Visible = level ~= nil
		number.Text = tostring(level or "")
	end
	show()
	model:GetAttributeChangedSignal("Level"):Connect(show)
	disc.Parent = gui
end

local function attachCreatureBar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or model:FindFirstChild("HpBar") then
		return
	end
	if
		model:GetAttribute("Tier") == "Boss"
		or tostring(model:GetAttribute("SpeciesId")):sub(1, 5) == "boss_"
	then
		return -- bosses have their own bar at the top of the screen
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	local small = if UiScale.compact() then 0.78 else 1
	gui.Size = UDim2.fromOffset(186 * small, 40 * small)
	if small < 1 then
		Instance.new("UIScale", gui).Scale = small
	end
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	gui.MaxDistance = 90
	gui.Adornee = root
	local tint = TIER_COLOR[tostring(model:GetAttribute("Tier"))] or Color.parchment
	local name = UiKit.text(gui, tostring(model:GetAttribute("DisplayName") or model.Name), {
		size = 15,
		bold = true,
		color = tint,
		align = CENTRE,
		wrap = false,
	})
	name.Position = UDim2.fromOffset(BADGE, 0)
	name.Size = UDim2.new(1, -BADGE, 0, 19)
	name.TextStrokeColor3 = Color.ink
	name.TextStrokeTransparency = 0.3
	levelBadge(gui, model, tint)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(18, 12, 16)
	back.BackgroundTransparency = 0.15
	back.BorderSizePixel = 0
	-- tucked behind the badge, so that both read as one piece
	back.Position = UDim2.fromOffset(BADGE - 4, 22)
	back.Size = UDim2.new(1, 4 - BADGE, 0, 9)
	UiKit.corner(back, 4)
	UiKit.stroke(back, tint:Lerp(Color.ink, 0.45), 1)
	back.Parent = gui
	-- the "damage chunk": a pale sliver that lingers where the health was, then drains away
	local chunk = Instance.new("Frame")
	chunk.BackgroundColor3 = Color3.fromRGB(255, 236, 200)
	chunk.BorderSizePixel = 0
	chunk.Size = UDim2.fromScale(1, 1)
	UiKit.corner(chunk, 4)
	chunk.Parent = back
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color.health
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 2
	UiKit.corner(fill, 4)
	UiKit.shade(fill, 0.7)
	fill.Parent = back
	local lastFrac = 1
	local drainToken = 0
	local function update()
		local hp = tonumber(model:GetAttribute("HP")) or 0
		local max = tonumber(model:GetAttribute("MaxHP")) or 1
		local frac = math.clamp(hp / math.max(1, max), 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		gui.Enabled = hp > 0
		if frac < lastFrac then
			drainToken += 1
			local token = drainToken
			fill.BackgroundColor3 = Color3.new(1, 1, 1)
			TweenService:Create(fill, TweenInfo.new(0.15), { BackgroundColor3 = Color.health }):Play()
			task.delay(0.35, function()
				if token == drainToken then
					TweenService:Create(chunk, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
						Size = UDim2.fromScale(frac, 1),
					}):Play()
				end
			end)
		else
			chunk.Size = UDim2.fromScale(frac, 1)
		end
		lastFrac = frac
	end
	model:GetAttributeChangedSignal("HP"):Connect(update)
	update()
	gui.Parent = model
end

-- Status chips (Slowed, Poisoned...) above the ability slots ----------------------------------------------------------

local STATUS_INFO: { [string]: { text: string, color: Color3 } } = {
	Stun = { text = "Stunned", color = Color3.fromRGB(255, 217, 104) },
	Slow = { text = "Slowed", color = Color3.fromRGB(140, 176, 232) },
	Poison = { text = "Poisoned", color = Color3.fromRGB(150, 206, 100) },
	Knockback = { text = "Knocked back", color = Color3.fromRGB(236, 160, 110) },
	Haste = { text = "Tailwind", color = Color3.fromRGB(150, 226, 246) },
	Rally = { text = "Rally", color = Color3.fromRGB(240, 214, 160) },
}

local function buildStatusChips(gui: ScreenGui)
	local row = Instance.new("Frame")
	row.Name = "Statuses"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -212)
	row.Size = UDim2.fromOffset(520, 34)
	placed(gui, function()
		row.Position = UDim2.new(0.5, 0, 1, if UiScale.compact() then -186 else -212)
	end)
	UiKit.list(row, 6, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.Parent = gui
	local chips: { [string]: Frame } = {}
	local function show(kind: string, duration: number)
		local info = STATUS_INFO[kind]
		if not info or duration <= 0 then
			return
		end
		local old = chips[kind]
		if old then
			old:Destroy()
		end
		local chip = Instance.new("Frame")
		chip.BackgroundColor3 = Color.ink
		chip.BackgroundTransparency = 0.12
		chip.BorderSizePixel = 0
		chip.Size = UDim2.fromOffset(128, 32)
		UiKit.corner(chip, 7)
		UiKit.stroke(chip, info.color:Lerp(Color.ink, 0.25), 1.5)
		UiKit.icon(chip, kind, 26, info.color).Position = UDim2.fromOffset(4, 2)
		local l = UiKit.text(chip, info.text, { size = 14, bold = true, color = info.color, wrap = false })
		l.Position = UDim2.fromOffset(34, 5)
		l.Size = UDim2.new(1, -38, 0, 20)
		local timer = Instance.new("Frame")
		timer.BackgroundColor3 = info.color
		timer.BorderSizePixel = 0
		timer.AnchorPoint = Vector2.new(0, 1)
		timer.Position = UDim2.new(0, 5, 1, -2)
		timer.Size = UDim2.new(1, -10, 0, 2)
		timer.Parent = chip
		chip.Parent = row
		chips[kind] = chip
		TweenService
			:Create(
				timer,
				TweenInfo.new(duration, Enum.EasingStyle.Linear),
				{ Size = UDim2.fromOffset(0, 2) }
			)
			:Play()
		task.delay(duration, function()
			if chips[kind] == chip then
				chips[kind] = nil
				chip:Destroy()
			end
		end)
	end
	Net.listen("CombatEvent", function(ev: any)
		if type(ev) ~= "table" or ev.target ~= player.Character or player.Character == nil then
			return
		end
		if ev.t == "status" then
			show(tostring(ev.kind), tonumber(ev.duration) or 0)
		elseif ev.t == "rally" then
			show("Rally", tonumber(ev.duration) or 6)
		end
	end)
end

-- Reward cards -------------------------------------------------------------------------------------------------------
-- A small card at the right edge for everything worth a look. Gold from kills and picked apples only join the
-- pickup lines next to the character (Fx.feed), so a fight never fills the screen with cards.

type Entry = { icon: string, text: string, color: Color3? }

local REASON: { [string]: string } = {
	shop = "From the market",
	quest = "Quest reward",
	milestone = "A gift for your level",
	level = "Level up",
	pouch = "Elder Rowan's pouch",
	tutorial = "Well done",
	discovery = "Discovery",
	boss = "Spoils of the Guardian",
	chest = "Chest",
	cave = "Hidden treasure",
	event = "Event reward",
	test = "Test gift",
}
local QUIET = { kill = true, gather = true }
local MAX_CARDS = 3

local function seedName(id: string): string
	return `{Menus.speciesName(id)} Seed`
end

local function entriesOf(reward: any): { Entry }
	local list: { Entry } = {}
	if reward.weapon then
		local w = WeaponDefs[reward.weapon]
		if w then
			table.insert(list, { icon = w.weaponType, text = w.displayName, color = UiKit.Rarity[w.rarity] })
		end
	end
	for id, n in reward.chests or {} do
		local c = Chests[id]
		local name = if c then c.name else "Chest"
		table.insert(list, {
			icon = UiArt.Chests[id] or "chest",
			text = if n == 1 then name else `{name}  x{n}`,
			color = Color.gold,
		})
	end
	local seeds: { [string]: number } = {}
	for _, id in reward.seeds or {} do
		seeds[id] = (seeds[id] or 0) + 1
	end
	for id, n in seeds do
		table.insert(list, { icon = "seed", text = if n == 1 then seedName(id) else `{seedName(id)}  x{n}` })
	end
	if reward.gold then
		table.insert(list, { icon = "gold", text = `{UiKit.number(reward.gold)} gold` })
	end
	if reward.rubies then
		table.insert(list, { icon = "ruby", text = `{UiKit.number(reward.rubies)} rubies` })
	end
	for id, n in reward.food or {} do
		local f = Foods[id]
		table.insert(list, {
			icon = if f then f.icon else "apple",
			text = if f then `{n} {if n == 1 then f.name else f.plural}` else tostring(n),
		})
	end
	if reward.xp then
		table.insert(list, { icon = "xp", text = `{UiKit.number(reward.xp)} XP`, color = Color.xp })
	end
	return list
end

local rewardColumn: Frame
local rewardCards: { Frame } = {}
local rewardOrder = 0

-- Shows a reward card: a heading and up to five lines with icons.
function Hud.showReward(title: string, entries: { Entry })
	if not rewardColumn or #entries == 0 then
		return
	end
	while #rewardCards >= MAX_CARDS do
		(table.remove(rewardCards, 1) :: Frame):Destroy()
	end
	rewardOrder += 1
	local shown = math.min(5, #entries)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = rewardOrder
	holder.Size = UDim2.fromOffset(264, 44 + shown * 32)
	local f = UiKit.panel(holder, UDim2.fromScale(1, 1), Color.gold)
	f.BackgroundTransparency = 0.08
	f.Position = UDim2.fromScale(1.3, 0)
	local head = UiKit.text(f, title, { size = 18, title = true, wrap = false })
	head.Position = UDim2.fromOffset(14, 8)
	head.Size = UDim2.new(1, -28, 0, 24)
	head.TextTruncate = Enum.TextTruncate.AtEnd
	for i = 1, shown do
		local e = entries[i]
		local y = 6 + i * 32
		UiKit.icon(f, e.icon, 28).Position = UDim2.fromOffset(12, y)
		local l = UiKit.text(f, e.text, { size = 15, bold = true, color = e.color, wrap = false })
		l.Position = UDim2.fromOffset(48, y + 3)
		l.Size = UDim2.new(1, -58, 0, 22)
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	holder.Parent = rewardColumn
	table.insert(rewardCards, holder)
	TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0, 0) })
		:Play()
	task.delay(4.5, function()
		local i = table.find(rewardCards, holder)
		if not i then
			return
		end
		TweenService:Create(
			f,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromScale(1.3, 0) }
		):Play()
		task.wait(0.28)
		local at = table.find(rewardCards, holder)
		if at then
			table.remove(rewardCards, at)
			holder:Destroy()
		end
	end)
end

local tripGold = 0

local function creatureName(id: any): string
	for _, c in (State.current.seeds and State.current.seeds.creatures) or {} do
		if c.id == id then
			return if type(c.n) == "string" and c.n ~= "" then c.n else Menus.speciesName(c.s)
		end
	end
	return "Your creature"
end

local onGameEvent: (any) -> ()
function onGameEvent(ev: any)
	if type(ev) ~= "table" then
		return
	elseif
		(ev.t == "toast" or ev.t == "income")
		and Quiet.hold(tostring(ev.text or ev.t), 60, function()
			onGameEvent(ev)
		end)
	then
		return
	elseif ev.t == "toast" then
		Menus.toast(tostring(ev.text), if typeof(ev.color) == "Color3" then ev.color else nil)
	elseif ev.t == "reward" and type(ev.reward) == "table" then
		local reason = tostring(ev.reason)
		if reason == "kill" then
			tripGold += tonumber(ev.reward.gold) or 0
		end
		if QUIET[reason] then
			if ev.reward.gold then
				Fx.feed("gold", "gold", Color3.fromRGB(240, 200, 112), ev.reward.gold)
			end
			for id, n in ev.reward.food or {} do
				local food = Foods[id]
				Fx.feed(`food_{id}`, if food then food.plural else "food", Color3.fromRGB(244, 214, 130), n)
			end
		else
			-- a reason written as a sentence ("The Elder's thanks") is its own heading
			local title = REASON[reason] or (if reason:find("%s") then reason else "Reward")
			Hud.showReward(title, entriesOf(ev.reward))
		end
	elseif ev.t == "income" then
		local n = tonumber(ev.gold) or 0
		if n > 0 then
			Hud.showReward("From your grove", { { icon = "gold", text = `{UiKit.number(n)} gold` } })
		end
	elseif ev.t == "fed" then
		local levels = tonumber(ev.levels) or 0
		if levels > 0 then
			Hud.showReward(creatureName(ev.id), {
				{ icon = "xp", text = `Level {ev.level}`, color = Color.gold },
				{
					icon = "apple",
					text = `{UiKit.number(tonumber(ev.gained) or 0)} XP from food`,
					color = Color.xp,
				},
			})
		else
			Menus.toast(`{creatureName(ev.id)}: +{UiKit.number(tonumber(ev.gained) or 0)} XP`, Color.xp, 2)
		end
	elseif ev.t == "forged" then
		local w = WeaponDefs[tostring(ev.weaponId)]
		if w then
			Hud.showReward("Forged", {
				{ icon = w.weaponType, text = w.displayName, color = UiKit.Rarity[w.rarity] },
				{ icon = "star", text = UiKit.stars(tonumber(ev.stars) or 1), color = Color.gold },
			})
		end
	end
end

local function buildRewards(gui: ScreenGui)
	rewardColumn = Instance.new("Frame")
	rewardColumn.Name = "Rewards"
	rewardColumn.BackgroundTransparency = 1
	rewardColumn.AnchorPoint = Vector2.new(1, 1)
	rewardColumn.Size = UDim2.fromOffset(264, 400)
	UiKit.list(rewardColumn, 8).VerticalAlignment = Enum.VerticalAlignment.Bottom
	rewardColumn.Parent = gui
	local function place()
		-- touch: stay above the thumb buttons
		rewardColumn.Position = if UiScale.compact()
			then UDim2.new(1, -8, 0.4, 0)
			elseif onTouch() then UDim2.new(1, -12, 0.58, 0)
			else UDim2.new(1, -12, 1, -70)
	end
	placed(gui, place)
	Net.listen("GameEvent", onGameEvent)
end

-- Trip summary: what you brought home, shown when you cross back into the Mother Tree hub ----------------------------

local function buildTripSummary(gui: ScreenGui)
	local tally = { kills = 0, xp = 0, seeds = 0, lost = 0 }
	local away = false
	CombatClient.Rewarded.Event:Connect(function(ev: any)
		if not ev.assist then
			tally.kills += 1
		end
		tally.xp += tonumber(ev.xp) or 0
	end)
	Net.listen("SeedEvent", function(ev: any)
		if type(ev) ~= "table" then
			return
		end
		if ev.t == "claimed" then
			tally.seeds += 1
		elseif ev.t == "lost" then
			tally.lost += tonumber(ev.count) or 0
			tally.seeds = 0
		end
	end)

	local panel: Frame? = nil
	local function close()
		if panel then
			panel:Destroy()
			panel = nil
		end
	end
	local function showSummary()
		close()
		local lines: { Entry } =
			{ { icon = "Attack", text = `{UiKit.number(tally.kills)} creatures defeated` } }
		table.insert(lines, { icon = "xp", text = `{UiKit.number(tally.xp)} XP`, color = Color.xp })
		if tripGold > 0 then
			table.insert(lines, { icon = "gold", text = `{UiKit.number(tripGold)} gold` })
		end
		if tally.seeds > 0 then
			table.insert(lines, {
				icon = "seed",
				text = if tally.seeds == 1
					then "1 Soul Seed carried home"
					else `{tally.seeds} Soul Seeds carried home`,
				color = Color.gold,
			})
		end
		if tally.lost > 0 then
			table.insert(lines, {
				icon = "seed",
				text = if tally.lost == 1
					then "1 seed lost on the way"
					else `{tally.lost} seeds lost on the way`,
				color = HURT,
			})
		end
		local f = UiKit.panel(gui, UDim2.fromOffset(360, 128 + #lines * 36), Color.gold)
		f.Name = "TripSummary"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.42)
		f.BackgroundTransparency = 0.05
		local title = UiKit.text(f, "Home again", { size = 26, title = true, align = CENTRE, wrap = false })
		title.Position = UDim2.fromOffset(0, 12)
		local sub = UiKit.text(
			f,
			if tally.seeds > 0 then "Bank your seeds at the Seed Vault." else "What this trip brought you",
			{ size = 14, color = Color.dim, align = CENTRE, wrap = false }
		)
		sub.Position = UDim2.fromOffset(0, 44)
		for i, e in lines do
			local y = 36 + i * 36
			UiKit.icon(f, e.icon, 30).Position = UDim2.fromOffset(48, y)
			local l = UiKit.text(f, e.text, { size = 16, bold = true, color = e.color, wrap = false })
			l.Position = UDim2.fromOffset(90, y + 4)
			l.Size = UDim2.new(1, -100, 0, 22)
		end
		local ok = UiKit.button(f, "Accept", close, "confirm")
		ok.AnchorPoint = Vector2.new(0.5, 1)
		ok.Position = UDim2.new(0.5, 0, 1, -12)
		ok.Size = UDim2.fromOffset(150, 38)
		local scale = Instance.new("UIScale")
		scale.Scale = 0.85
		scale.Parent = f
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		panel = f
		task.delay(8, function()
			if panel == f then
				close()
			end
		end)
		tally.kills, tally.xp, tally.seeds, tally.lost = 0, 0, 0, 0
		tripGold = 0
	end

	task.spawn(function()
		while true do
			task.wait(0.5)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local d = Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude
				if d > FxConfig.SafeRadius + 20 then
					away = true
				elseif away and d < FxConfig.SafeRadius - 10 then
					away = false
					Fx.sound("safe_zone")
					if (tally.kills > 0 or tally.seeds > 0 or tally.lost > 0) and not UiKit.anyOpen() then
						showSummary()
					end
				end
			end
		end
	end)
end

-- Roblox's own interface: our group window and quest tracker use the corners its lists stand in.
local function arrangeCoreGui()
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
		for _ = 1, 8 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false) then
				break
			end
			task.wait(0.5)
		end
	end
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat and not onTouch() then
		pcall(function()
			chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
			chat.WidthScale = 0.7
			chat.HeightScale = 0.6
		end)
	end
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local updates =
		{ buildIdentity(gui), buildSeeds(gui), buildDock(gui), buildAbilities(gui), buildBlessing(gui) }
	buildHealth(gui)
	buildStatusChips(gui)
	buildRewards(gui)
	buildTripSummary(gui)
	local function onSnapshot(snap: any)
		for _, update in updates do
			update(snap)
		end
	end
	State.Changed:Connect(onSnapshot)
	onSnapshot(State.current)
	for _, m in CollectionService:GetTagged("Creature") do
		task.spawn(attachCreatureBar, m)
	end
	CollectionService:GetInstanceAddedSignal("Creature"):Connect(attachCreatureBar)
	arrangeCoreGui()
end

return Hud
