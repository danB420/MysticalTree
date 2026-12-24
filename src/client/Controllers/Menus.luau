--!strict
-- The shared part of the interface: class picker, Stats window, Seed Vault, simple list windows for other
-- controllers, toasts, seed pickups and the interact hint. The HUD (Controllers/Hud), the bag
-- (Controllers/Inventory) and the Soul Strands (Controllers/Hatchery) build on it.
-- Display only: every button sends a request; the server decides and answers with a new snapshot.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local SeedConfig = require(Shared.Config.SoulSeeds)
local Classes = require(Shared.Content.Classes)
local SpeciesDefs = require(Shared.Content.Species)
local WeaponDefs = require(Shared.Content.Weapons)
local Stats = require(Shared.Logic.Stats)
local CombatConfig = require(Shared.Config.Combat)
local HubConfig = require(Shared.Config.Hub)
local PlayerConfig = require(Shared.Config.Player)
local UiArt = require(Shared.Config.UiArt)
local NoticeLane = require(script.Parent.NoticeLane)
local Quiet = require(script.Parent.Quiet)
local Input = require(script.Parent.Input)
local SeedPointer = require(script.Parent.SeedPointer)
local State = require(script.Parent.State)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local Inventory = require(script.Parent.Inventory)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local Color = UiKit.Color
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
local CLASS_ORDER = { "Warrior", "Mage", "Ranger", "Summoner" }

local Menus = {}

Menus.RARITY_COLOR = UiKit.Rarity
Menus.TIERS = TIERS

local gui: ScreenGui
local picker: ScreenGui? = nil -- the class picker, while it is on screen

local function speciesName(id: string): string
	local d = SpeciesDefs[id]
	return if d then d.displayName else id
end

function Menus.speciesName(id: string): string
	return speciesName(id)
end

function Menus.fmtTime(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Toasts -------------------------------------------------------------------------------------------------------

type Toast = { frame: Frame, text: string, token: number }
local toastStack: Frame
local toasts: { Toast } = {}
local toastOrder = 0
local MAX_TOASTS = if UiScale.compact() then 2 else 3

local function dropToast(t: Toast)
	local i = table.find(toasts, t)
	if i then
		table.remove(toasts, i)
		t.frame:Destroy()
	end
end

function Menus.toast(text: string, color: Color3?, seconds: number?)
	if not toastStack then
		return
	end
	-- the same line again: keep it on screen instead of stacking copies
	local mine: Toast? = nil
	for _, t in toasts do
		if t.text == text then
			mine = t
		end
	end
	if not mine then
		while #toasts >= MAX_TOASTS do
			dropToast(toasts[1])
		end
		toastOrder += 1
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color.ink
		f.BackgroundTransparency = 0.12
		f.AutomaticSize = Enum.AutomaticSize.XY
		f.LayoutOrder = toastOrder
		UiKit.corner(f, 8)
		UiKit.stroke(f, if color then color:Lerp(Color.line, 0.45) else Color.line, 1.5)
		local p = Instance.new("UIPadding")
		p.PaddingLeft, p.PaddingRight = UDim.new(0, 18), UDim.new(0, 18)
		p.PaddingTop, p.PaddingBottom = UDim.new(0, 7), UDim.new(0, 8)
		p.Parent = f
		local l = UiKit.text(f, text, {
			size = 17,
			bold = true,
			color = color or Color.parchment,
			align = Enum.TextXAlignment.Center,
		})
		l.Size = UDim2.new()
		l.AutomaticSize = Enum.AutomaticSize.XY
		local most = Instance.new("UISizeConstraint")
		most.MaxSize = Vector2.new(if UiScale.compact() then 390 else 520, 200)
		most.Parent = l
		local pop = Instance.new("UIScale")
		pop.Scale = 0.85
		pop.Parent = f
		f.Parent = toastStack
		TweenService:Create(pop, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		mine = { frame = f, text = text, token = 0 }
		table.insert(toasts, mine :: Toast)
	end
	local t = mine :: Toast
	t.token += 1
	local token = t.token
	task.delay(seconds or 3, function()
		if t.token == token then
			dropToast(t)
		end
	end)
end

-- Building blocks other controllers use ------------------------------------------------------------------------

function Menus.rowWithButton(
	parent: Instance,
	text: string,
	color: Color3?,
	btnText: string?,
	onClick: (() -> ())?
): Frame
	local r = UiKit.panel(parent, UDim2.new(1, -8, 0, UiKit.tap(48, 66)))
	local l = UiKit.text(r, text, { size = 15, color = color, bold = true })
	l.AutomaticSize = Enum.AutomaticSize.None
	l.Position = UDim2.fromOffset(14, 0)
	l.Size = UDim2.new(1, if btnText then -160 else -28, 1, 0)
	if btnText and onClick then
		local b = UiKit.button(r, btnText, onClick, "confirm")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -8, 0.5, 0)
		b.Size = UDim2.fromOffset(120, UiKit.tap(36))
	end
	return r
end

function Menus.label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	return UiKit.text(parent, text, { size = size, color = color, bold = bold })
end

-- Windows opened at a spot in the world close when the player walks away from it.
local anchor: { window: UiKit.Window, at: Vector3, reach: number }? = nil
local function anchorTo(w: UiKit.Window, at: Vector3?, reach: number)
	anchor = if at then { window = w, at = at, reach = reach } else nil
end

local function rootPosition(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

local FLAT = Vector3.new(1, 0, 1)

-- A simple list window: render fills the scrolling body, again on every new snapshot.
local custom: UiKit.Window? = nil
local customBody: ScrollingFrame
local customRender: ((ScrollingFrame) -> ())? = nil

local function drawCustom()
	UiKit.clear(customBody)
	if customRender then
		customRender(customBody)
	end
end

function Menus.openCustom(title: string, render: (ScrollingFrame) -> ())
	local w = custom
	if not w then
		w = UiKit.window("Custom", title, Vector2.new(560, 460), drawCustom)
		customBody = UiKit.scroll((w :: UiKit.Window).body, UDim2.fromScale(1, 1))
		UiKit.list(customBody, 8)
		custom = w
	end
	local win = w :: UiKit.Window
	customRender = render
	win.setTitle(title)
	if win.isOpen() then
		drawCustom()
	else
		win.open()
	end
	anchorTo(win, rootPosition(), HubConfig.StationReach + 4)
end

-- Seed Vault ---------------------------------------------------------------------------------------------------

local vault: UiKit.Window? = nil
local vaultList: ScrollingFrame

local function seedRow(order: number, text: string, note: string, btn: string?, onClick: (() -> ())?)
	local r = UiKit.panel(vaultList, UDim2.new(1, -10, 0, UiKit.tap(58, 66)))
	r.LayoutOrder = order
	UiKit.icon(r, "seed", 42).Position = UDim2.fromOffset(10, 8)
	local name = UiKit.text(r, text, { size = 16, bold = true, wrap = false })
	name.Position = UDim2.fromOffset(62, 8)
	name.Size = UDim2.new(1, -210, 0, 22)
	local sub = UiKit.text(r, note, { size = 13, color = Color.dim, wrap = false })
	sub.Position = UDim2.fromOffset(62, 31)
	sub.Size = UDim2.new(1, -210, 0, 18)
	if btn and onClick then
		local b = UiKit.button(r, btn, onClick, "quiet")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -12, 0.5, 0)
		b.Size = UDim2.fromOffset(120, UiKit.tap(38))
	end
end

local function drawVault()
	UiKit.clear(vaultList)
	local seeds = State.current.seeds or {}
	local carried = seeds.carried or {}
	local top = UiKit.panel(vaultList, UDim2.new(1, -10, 0, 74), if #carried > 0 then Color.gold else nil)
	top.LayoutOrder = 1
	local capacity = seeds.capacity or 3
	local title =
		UiKit.text(top, `Carrying {#carried} of {capacity}`, { size = 18, bold = true, wrap = false })
	title.Position = UDim2.fromOffset(16, 12)
	title.Size = UDim2.new(1, -190, 0, 24)
	local note = UiKit.text(
		top,
		if #carried > 0
			then "Carried seeds are lost if you fall."
			else "Seeds in the vault are safe for ever.",
		{ size = 14, color = Color.dim, wrap = false }
	)
	note.Position = UDim2.fromOffset(16, 40)
	note.Size = UDim2.new(1, -190, 0, 20)
	local bank = UiKit.button(top, "Bank all", function()
		Net.fire("HomeAction", "bank")
	end, "confirm")
	bank.AnchorPoint = Vector2.new(1, 0.5)
	bank.Position = UDim2.new(1, -14, 0.5, 0)
	bank.Size = UDim2.fromOffset(140, UiKit.tap(44))
	UiKit.setEnabled(bank, #carried > 0)

	-- one row per species
	local bySpecies: { [string]: { any } } = {}
	local names: { string } = {}
	for _, s in seeds.banked or {} do
		if not bySpecies[s.speciesId] then
			bySpecies[s.speciesId] = {}
			table.insert(names, s.speciesId)
		end
		table.insert(bySpecies[s.speciesId], s)
	end
	table.sort(names, function(a, b)
		return speciesName(a) < speciesName(b)
	end)
	UiKit.text(vaultList, "In the vault", { size = 20, title = true, order = 2 })
	if #names == 0 then
		UiKit.text(vaultList, "Nothing yet. Bring Soul Seeds home from the forest.", {
			size = 15,
			color = Color.dim,
			order = 3,
		})
	end
	for i, id in names do
		local list = bySpecies[id]
		seedRow(
			3 + i,
			`{speciesName(id)} Seed`,
			if #list == 1 then "1 seed, ready for a Soul Strand" else `{#list} seeds, ready for a Soul Strand`,
			"Take one",
			function()
				Net.fire("HomeAction", "withdraw", list[1].id)
			end
		)
	end
end

function Menus.openVault()
	local w = vault
	if not w then
		w = UiKit.window("Vault", "Seed Vault", Vector2.new(600, 500), drawVault)
		vaultList = UiKit.scroll((w :: UiKit.Window).body, UDim2.fromScale(1, 1))
		UiKit.list(vaultList, 8)
		vault = w
	end
	(w :: UiKit.Window).open()
	anchorTo(w :: UiKit.Window, rootPosition(), HubConfig.StationReach + 4)
end

-- Stats window -------------------------------------------------------------------------------------------------

local STAT_ICON: { [string]: string } =
	{ HP = "HP", Agility = "Agility", Focus = "Focus", Defense = "Defense", Power = "Power" }
local STAT_TITLE: { [string]: string } =
	{ HP = "Health", Agility = "Agility", Focus = "Focus", Defense = "Defense", Power = "Power" }

local statsWindow: UiKit.Window? = nil
local statsList: ScrollingFrame
local statsSide: ScrollingFrame
local confirming: string? = nil -- "respec" | "rebirth" while its question is showing

local function percent(x: number): string
	local v = math.floor(x * 1000 + 0.5) / 10
	return if v == math.floor(v) then `{math.floor(v)}%` else `{v}%`
end

local function blocked(defense: number): number
	return 1 - CombatConfig.DefenseK / (CombatConfig.DefenseK + defense)
end

-- What a stat does now, and what one more point adds. Everything comes from Logic/Stats.derive.
local function statText(name: string, points: any): (string, string)
	local now = Stats.derive(points, CombatConfig.PlayerBaseHP)
	local more = table.clone(points)
	more[name] += 1
	local after = Stats.derive(more, CombatConfig.PlayerBaseHP)
	if name == "HP" then
		return `{UiKit.number(now.maxHp)} health`, `+{UiKit.number(after.maxHp - now.maxHp)} health`
	elseif name == "Agility" then
		return `Move and attack {percent(now.speedMult - 1)} faster`,
			`+{percent(after.speedMult - now.speedMult)} speed`
	elseif name == "Focus" then
		local gain = now.cdrMult - after.cdrMult
		return `Signature returns {percent(1 - now.cdrMult)} sooner`,
			if gain > 0 then `{percent(gain)} sooner` else "at its limit"
	elseif name == "Defense" then
		return `Blocks {percent(blocked(now.defense))} of each hit`,
			`+{percent(blocked(after.defense) - blocked(now.defense))} blocked`
	end
	local class = State.current.player and State.current.player.class
	return if class == "Summoner"
		then `Companions {percent(now.powerMult - 1)} stronger`
		else `{percent(now.powerMult - 1)} more damage`,
		`+{percent(after.powerMult - now.powerMult)}`
end

-- Points are sent one by one, no faster than the server accepts them.
local queue = 0
local queueStat = ""
local function allocate(name: string, n: number)
	if queue > 0 then
		return
	end
	queue, queueStat = n, name
	task.spawn(function()
		while queue > 0 do
			queue -= 1
			Net.fire("AllocateStat", queueStat)
			task.wait(0.22)
		end
	end)
end

local function drawPoints(p: any)
	UiKit.clear(statsList)
	local head = UiKit.panel(statsList, UDim2.new(1, -10, 0, 50), if p.available > 0 then Color.gold else nil)
	local text = if p.available == 1
		then "1 point to spend"
		elseif p.available > 1 then `{p.available} points to spend`
		else "Every level gives one point"
	local l = UiKit.text(head, text, { size = 19, title = true, wrap = false })
	l.Position = UDim2.fromOffset(16, 11)
	l.Size = UDim2.new(1, -170, 0, 26)
	local cap = UiKit.text(head, `Up to {p.cap} in one`, {
		size = 13,
		color = Color.dim,
		align = Enum.TextXAlignment.Right,
		wrap = false,
	})
	cap.AnchorPoint = Vector2.new(1, 0)
	cap.Position = UDim2.new(1, -16, 0, 15)
	cap.Size = UDim2.fromOffset(150, 20)
	for i, name in Stats.Names do
		local v = p.stats[name] or 0
		local r = UiKit.panel(statsList, UDim2.new(1, -10, 0, 74))
		r.LayoutOrder = i
		UiKit.icon(r, STAT_ICON[name], 46).Position = UDim2.fromOffset(12, 13)
		local title = UiKit.text(r, `{STAT_TITLE[name]}  {v}`, { size = 18, bold = true, wrap = false })
		title.Position = UDim2.fromOffset(70, 7)
		title.Size = UDim2.new(1, -210, 0, 24)
		local nowText, nextText = statText(name, p.stats)
		local now = UiKit.text(r, nowText, { size = 14, wrap = false })
		now.Position = UDim2.fromOffset(70, 30)
		now.Size = UDim2.new(1, -200, 0, 19)
		local full = v >= p.cap
		local nxt = UiKit.text(r, if full then "Full for your level" else `Next point: {nextText}`, {
			size = 13,
			color = if full then Color.dim else Color.xp,
			wrap = false,
		})
		nxt.Position = UDim2.fromOffset(70, 49)
		nxt.Size = UDim2.new(1, -200, 0, 18)
		local can = p.available > 0 and not full
		local five = math.min(5, p.available, p.cap - v)
		local one = UiKit.button(r, "+1", function()
			allocate(name, 1)
		end, "confirm")
		one.AnchorPoint = Vector2.new(1, 0.5)
		one.Position = UDim2.new(1, -14, 0.5, 0)
		one.Size = UDim2.fromOffset(UiKit.tap(52, 64), UiKit.tap(42))
		UiKit.setEnabled(one, can)
		if five > 1 then
			local many = UiKit.button(r, `+{five}`, function()
				allocate(name, five)
			end, "quiet")
			many.AnchorPoint = Vector2.new(1, 0.5)
			many.Position = UDim2.new(1, -UiKit.tap(72, 86), 0.5, 0)
			many.Size = UDim2.fromOffset(UiKit.tap(52, 64), UiKit.tap(42))
		end
	end
end

local function sideBox(order: number, title: string, edge: Color3?): Frame
	local box = UiKit.panel(statsSide, UDim2.new(1, -10, 0, 0), edge)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.LayoutOrder = order
	UiKit.pad(box, 14)
	UiKit.list(box, 6)
	UiKit.text(box, title, { size = 20, title = true, order = 0 })
	return box
end

local function question(
	order: number,
	title: string,
	gone: { string },
	stays: { string },
	yes: string,
	action: () -> ()
)
	local box = sideBox(order, title, Color.danger)
	UiKit.text(
		box,
		"Starts over",
		{ size = 14, bold = true, color = Color3.fromRGB(230, 140, 120), order = 1 }
	)
	for i, line in gone do
		UiKit.text(box, `·  {line}`, { size = 14, order = 1 + i })
	end
	UiKit.text(box, "Stays with you", { size = 14, bold = true, color = Color.xp, order = 20 })
	for i, line in stays do
		UiKit.text(box, `·  {line}`, { size = 14, order = 20 + i })
	end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.LayoutOrder = 60
	row.Size = UDim2.new(1, 0, 0, UiKit.tap(44, 56))
	UiKit.list(row, 8, true)
	row.Parent = box
	local no = UiKit.button(row, "Not now", function()
		confirming = nil
		Menus.refresh()
	end, "quiet")
	no.LayoutOrder = 1
	no.Size = UDim2.fromOffset(104, UiKit.tap(40))
	local b = UiKit.button(row, yes, function()
		confirming = nil
		action()
		Menus.refresh()
	end, "danger")
	b.LayoutOrder = 2
	b.Size = UDim2.fromOffset(150, UiKit.tap(40))
end

local function drawSide(p: any)
	UiKit.clear(statsSide)
	local d = Stats.derive(p.stats, CombatConfig.PlayerBaseHP)
	local box = sideBox(1, `{p.class or "Wanderer"}, level {p.level}`)
	local weapon = WeaponDefs[p.equipped or ""]
	local damage = if p.class == "Summoner"
		then `x{string.format("%.2f", d.powerMult)}`
		elseif weapon then UiKit.number(weapon.damage * d.powerMult)
		else "0"
	local lines: { { string } } = {
		{ "HP", "Health", UiKit.number(d.maxHp) },
		{ "Attack", if p.class == "Summoner" then "Companion power" else "Weapon damage", damage },
		{ "Defense", "Damage blocked", percent(blocked(d.defense)) },
		{ "MovementSpeed", "Move and attack speed", `+{percent(d.speedMult - 1)}` },
		{ "Focus", "Signature cooldown", `-{percent(1 - d.cdrMult)}` },
		{ "star", "Critical hits", percent(d.critChance) },
	}
	for i, line in lines do
		local r = Instance.new("Frame")
		r.BackgroundTransparency = 1
		r.LayoutOrder = i
		r.Size = UDim2.new(1, 0, 0, 28)
		UiKit.icon(r, line[1], 26)
		local name = UiKit.text(r, line[2], { size = 14, color = Color.dim, wrap = false })
		name.Position = UDim2.fromOffset(34, 3)
		name.Size = UDim2.new(1, -100, 0, 20)
		local v = UiKit.text(r, line[3], {
			size = 15,
			bold = true,
			wrap = false,
			align = Enum.TextXAlignment.Right,
		})
		v.Position = UDim2.fromScale(0.5, 0)
		v.Size = UDim2.new(0.5, 0, 0, 24)
		r.Parent = box
	end
	if (p.rebirths or 0) > 0 then
		UiKit.text(
			box,
			`Reborn {p.rebirths} time{if p.rebirths == 1 then "" else "s"}: gold income x{p.incomeMultiplier}`,
			{
				size = 14,
				color = Color.gold,
				order = 20,
			}
		)
	end

	local canChange = p.level >= PlayerConfig.RespecAndClassChangeLevel
	local rebirthAt = p.rebirthLevel or PlayerConfig.RebirthLevel
	if canChange then
		if confirming == "respec" then
			question(
				2,
				"Take back your points?",
				{ "All five stats go back to 0" },
				{
					"Your level, and every point to spend again",
					"Creatures, weapons, gold",
				},
				"Take them back",
				function()
					Net.fire("QuestAction", "respec")
				end
			)
		else
			local again = sideBox(2, "A different path")
			UiKit.text(again, "Spend your points another way, or take up another class. Both are free.", {
				size = 14,
				order = 1,
			})
			local row = Instance.new("Frame")
			row.BackgroundTransparency = 1
			row.LayoutOrder = 2
			row.Size = UDim2.new(1, 0, 0, UiKit.tap(42, 56))
			UiKit.list(row, 8, true)
			row.Parent = again
			local b = UiKit.button(row, "Reset points", function()
				confirming = "respec"
				Menus.refresh()
			end, "quiet")
			b.LayoutOrder = 1
			b.Size = UDim2.fromOffset(128, UiKit.tap(38))
			UiKit.setEnabled(b, Stats.spent(p.stats) > 0)
			local c = UiKit.button(row, "Change class", function()
				Menus.chooseClass()
			end, "quiet")
			c.LayoutOrder = 2
			c.Size = UDim2.fromOffset(128, UiKit.tap(38))
		end
	end
	if canChange or (p.rebirths or 0) > 0 then
		local step = PlayerConfig.Rebirth.IncomePerRebirth
		if confirming == "rebirth" and p.level >= rebirthAt then
			question(
				3,
				"Begin again?",
				{
					`Your level goes back to 1, and its XP to 0`,
					"All five stats go back to 0",
				},
				{
					"Creatures, seeds and team places",
					"Weapons with their stars, chests, gold and rubies",
					`+{percent(step)} gold income, for ever`,
				},
				"Be reborn",
				function()
					Net.fire("QuestAction", "rebirth")
				end
			)
		else
			local box2 = sideBox(3, "Rebirth", if p.level >= rebirthAt then Color.gold else nil)
			UiKit.text(
				box2,
				`Return to level 1 and keep everything you own. Your gold income grows by {percent(step)} for ever.`,
				{ size = 14, order = 1 }
			)
			local b = UiKit.button(
				box2,
				if p.level >= rebirthAt then "Rebirth" else `At level {rebirthAt}`,
				function()
					confirming = "rebirth"
					Menus.refresh()
				end,
				"primary"
			)
			b.LayoutOrder = 2
			b.Size = UDim2.fromOffset(150, UiKit.tap(40))
			UiKit.setEnabled(b, p.level >= rebirthAt)
		end
	end
end

local function drawStats()
	local p = State.current.player
	if not p then
		return
	end
	drawPoints(p)
	drawSide(p)
end

function Menus.toggleStats()
	local w = statsWindow
	if not w then
		w = UiKit.window("Stats", "Stats", Vector2.new(860, 540), function()
			confirming = nil
			drawStats()
		end)
		local body = (w :: UiKit.Window).body
		statsList = UiKit.scroll(body, UDim2.new(1, -336, 1, 0))
		UiKit.list(statsList, 8)
		statsSide = UiKit.scroll(body, UDim2.new(0, 326, 1, 0), UDim2.new(1, -326, 0, 0))
		UiKit.list(statsSide, 8)
		statsWindow = w
	end
	(w :: UiKit.Window).toggle()
end

-- API for other controllers ------------------------------------------------------------------------------------

-- Draws the open window of this module again (new snapshot, a question opened or closed).
function Menus.refresh()
	if statsWindow and statsWindow.isOpen() then
		drawStats()
	end
	if vault and vault.isOpen() then
		drawVault()
	end
	if custom and custom.isOpen() then
		drawCustom()
	end
end

function Menus.close()
	for _, w in { custom, vault, statsWindow } do
		if w then
			w.close()
		end
	end
end

function Menus.isOpen(): boolean
	return (custom ~= nil and custom.isOpen())
		or (vault ~= nil and vault.isOpen())
		or (statsWindow ~= nil and statsWindow.isOpen())
end

-- True while a window or the class picker needs the real mouse cursor (aim lock and crosshair step aside).
function Menus.needsCursor(): boolean
	return UiKit.anyOpen() or picker ~= nil
end

-- True while the class picker is on screen.
function Menus.isChoosing(): boolean
	return picker ~= nil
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

-- Class picker ---------------------------------------------------------------------------------------------------
-- Four tall cards rise from below; choosing one shows a button to confirm it.

local PLAYSTYLE: { [string]: string } = {
	Warrior = "Up close",
	Mage = "Spells from afar",
	Ranger = "Long range",
	Summoner = "Leads the team",
}
local CARD = Vector2.new(268, 446)

local function buildPicker(canCancel: boolean)
	local g = Instance.new("ScreenGui")
	g.Name = "ClassPicker" -- listed in UiScale
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 40
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	picker = g
	local current = State.current.player and State.current.player.class

	local back = Instance.new("Frame")
	-- wider than the safe area, so the strips beside a phone's notch go dark too
	g.ClipToDeviceSafeArea = false
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.Position = UDim2.fromScale(0.5, 0.5)
	back.Size = UDim2.new(1, 400, 1, 100)
	back.BackgroundColor3 = Color3.fromRGB(16, 12, 18)
	back.BackgroundTransparency = 1
	back.BorderSizePixel = 0
	back.Active = true
	back.Parent = g
	local shade = Instance.new("UIGradient") -- the forest stays visible through the middle
	shade.Rotation = 90
	shade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	shade.Parent = back
	TweenService:Create(back, TweenInfo.new(0.8), { BackgroundTransparency = 0.08 }):Play()

	local stage = Instance.new("Frame")
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromOffset(CARD.X * 4 + 60, 690)
	stage.BackgroundTransparency = 1
	stage.Parent = g
	local fit = Instance.new("UIScale")
	fit.Parent = stage

	local title = UiKit.text(stage, "Choose your path", {
		size = 46,
		title = true,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	title.Size = UDim2.new(1, 0, 0, 52)
	title.TextTransparency = 1
	TweenService:Create(title, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
	local rule = Instance.new("Frame")
	rule.BackgroundTransparency = 1
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, 54)
	rule.Size = UDim2.fromOffset(420, 34)
	UiKit.ornament(rule, "divider")
	rule.Parent = stage
	local sub = UiKit.text(
		stage,
		`The weapon you hold is the way you fight. From level {PlayerConfig.RespecAndClassChangeLevel} you may take another path.`,
		{ size = 16, align = Enum.TextXAlignment.Center, wrap = false }
	)
	sub.Position = UDim2.fromOffset(0, 90)
	sub.TextTransparency = 1
	TweenService:Create(sub, TweenInfo.new(0.8), { TextTransparency = 0.1 }):Play()

	local footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Position = UDim2.fromScale(0.5, 1)
	footer.Size = UDim2.fromOffset(620, 56)
	local row = UiKit.list(footer, 14, true)
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	footer.Parent = stage

	local chosen: string? = nil
	local sent = false
	local begin: TextButton
	local strokes: { [string]: UIStroke } = {}
	local faces: { [string]: TextButton } = {}
	local function choose(id: string)
		chosen = id
		for other, s in strokes do
			local on = other == id
			s.Color = if on then Color.gold else Color.line
			s.Thickness = if on then 4 else 1.5
			TweenService
				:Create(faces[other], TweenInfo.new(0.2), {
					BackgroundColor3 = if on
						then Color.card:Lerp(UiArt.ClassColor[other], 0.32)
						else Color.bark,
				})
				:Play()
		end
		begin.Text = if id == current then `You are a {id}` else `Begin as a {id}`
		UiKit.setEnabled(begin, id ~= current)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			game:GetService("GuiService").SelectedObject = begin
		end
	end
	begin = UiKit.button(footer, "Choose a card", function()
		if chosen and not sent then
			sent = true
			begin.Text = "..."
			Net.fire("ChooseClass", chosen)
			task.delay(4, function() -- no answer: let the player try again
				if picker == g then
					sent = false
					choose(chosen :: string)
				end
			end)
		end
	end, "confirm")
	begin.LayoutOrder = 2
	begin.Size = UDim2.fromOffset(300, 54)
	begin.TextSize = 24
	begin:SetAttribute("Sfx", "equip")
	UiKit.setEnabled(begin, false)
	if canCancel then
		local no = UiKit.button(footer, "Stay as I am", function()
			picker = nil
			g:Destroy()
		end, "quiet")
		no.LayoutOrder = 1
		no.Size = UDim2.fromOffset(180, 54)
	end

	for i, id in CLASS_ORDER do
		local def = Classes[id]
		local weapon = WeaponDefs[def.starterWeapon]
		local card = Instance.new("TextButton")
		card.Name = id
		card.Text = ""
		card.AutoButtonColor = false
		card.BackgroundColor3 = Color.bark
		card.Size = UDim2.fromOffset(CARD.X, CARD.Y)
		UiKit.corner(card, 12)
		UiKit.shade(card, 0.7)
		strokes[id] = UiKit.stroke(card, Color.line, 1.5)
		faces[id] = card
		local rest = UDim2.fromOffset((i - 1) * (CARD.X + 20), 134)
		card.Position = rest + UDim2.fromOffset(0, 720)
		TweenService:Create(
			card,
			TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.25 + i * 0.12),
			{ Position = rest }
		):Play()

		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0)
		disc.Position = UDim2.new(0.5, 0, 0, 18)
		disc.Size = UDim2.fromOffset(112, 112)
		disc.BackgroundColor3 = UiArt.ClassColor[id]:Lerp(Color.ink, 0.35)
		UiKit.corner(disc, 56)
		if not UiKit.ornament(disc, "slot") then
			UiKit.stroke(disc, Color.gold, 3)
		end
		local icon = UiKit.icon(disc, id, 74)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 2
		disc.Parent = card

		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(18, 136)
		info.Size = UDim2.new(1, -36, 1, -144)
		UiKit.list(info, 3)
		info.Parent = card
		local centre = Enum.TextXAlignment.Center
		UiKit.text(info, def.displayName, { size = 30, title = true, align = centre, order = 1 })
		UiKit.text(
			info,
			PLAYSTYLE[id],
			{ size = 14, bold = true, color = Color.dim, align = centre, order = 2 }
		)
		UiKit.text(info, def.blurb, { size = 14, align = centre, order = 3 })
		local gap = Instance.new("Frame")
		gap.BackgroundTransparency = 1
		gap.LayoutOrder = 4
		gap.Size = UDim2.new(1, 0, 0, 4)
		gap.Parent = info
		for k, slot in { "basic", "signature" } do
			local ability = (weapon :: any)[slot]
			local head = UiKit.iconText(
				info,
				if slot == "basic" then weapon.weaponType else (UiArt.Signatures[ability.kind] or "Power"),
				ability.name,
				15,
				Color.gold
			)
			head.LayoutOrder = 3 + k * 2
			UiKit.text(info, ability.blurb or "", { size = 13, order = 4 + k * 2 })
		end
		card.MouseEnter:Connect(function()
			if chosen ~= id then
				strokes[id].Color = Color.gold
			end
		end)
		card.MouseLeave:Connect(function()
			if chosen ~= id then
				strokes[id].Color = Color.line
			end
		end)
		card.Activated:Connect(function()
			choose(id)
		end)
		card.Parent = stage
	end
	g.Parent = player:WaitForChild("PlayerGui")

	local function refit()
		local auto = g:FindFirstChildOfClass("UIScale")
		local room = g.AbsoluteSize / math.max(0.01, if auto then auto.Scale else 1)
		fit.Scale = math.clamp(math.min((room.X - 40) / stage.Size.X.Offset, (room.Y - 30) / 690), 0.4, 1.1)
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	task.defer(refit)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.delay(1.4, function()
			if picker == g then
				game:GetService("GuiService").SelectedObject = faces.Warrior
			end
		end)
	end
end

-- The picker again, for a player who may change class (level 40).
function Menus.chooseClass()
	UiKit.closeAll()
	if not picker then
		buildPicker(true)
	end
end

local lastClass: string? = nil
local function updatePicker(p: any)
	if p.class == nil then
		if not picker then
			buildPicker(false)
		end
	elseif picker and (lastClass ~= p.class) then
		local g = picker :: ScreenGui
		picker = nil
		for _, c in g:GetChildren() do
			if c:IsA("Frame") then
				TweenService:Create(
					c,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = c.Position + UDim2.fromScale(0, 1.1) }
				):Play()
			end
		end
		task.delay(0.5, function()
			g:Destroy()
		end)
	end
	lastClass = p.class
end

-- Seed pickups (only the owner sees and can claim them) -------------------------------------------------

local drops: { [string]: BasePart } = {}
local AUTO_CLAIM = 7

local function spawnDrop(ev: any)
	if typeof(ev.pos) ~= "Vector3" or type(ev.id) ~= "string" then
		return
	end
	local p = Menus.makeSeedPod(SeedConfig.DropHeight)
	p.Name = "SoulSeed"
	p.CFrame = CFrame.new(ev.pos + Vector3.new(0, 1.4, 0))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(220, 90, 255)
	light.Range = 11
	light.Brightness = 0.7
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
		beam.Size = Vector3.new(16, 0.9, 0.9)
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

-- Seeds lying on the ground for this player (Controllers/Interactables).
function Menus.seedDrops(): { [any]: BasePart }
	return drops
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
			break -- one at a time; the next look takes the next
		end
	end
end

-- Interact hint: one "[F] ..." button for the nearest station or seed. Built here instead of
-- ProximityPrompts, which never show in this place (playtest 2026-12-19).

local SEED_REACH = 12
local hint: TextButton
local hintBox: Frame
local hintGlyph: TextLabel
local hintText: TextLabel
local hintAction: (() -> ())? = nil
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
			local gap = st.Position - root.Position
			local d = gap * Vector3.new(1, 0, 1)
			local reach = tonumber(st:GetAttribute("Reach")) or HubConfig.StationReach
			if
				math.abs(gap.Y) <= HubConfig.StationHeight
				and d.Magnitude <= reach
				and d.Magnitude < bestD
			then
				bestText, bestD = tostring(st:GetAttribute("Prompt") or `Open {st.Name}`), d.Magnitude
				local part = st
				bestFn = function()
					local openPanel = panelHandlers[panelName]
					if openPanel then
						openPanel(part)
						local w = UiKit.openWindow()
						if w then
							anchorTo(w, part.Position, reach + 5)
						end
					elseif panelName == "vault" then
						Menus.openVault()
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
	hint.Name = "Interact"
	hint.AutoButtonColor = false
	hint.Text = ""
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -160)
	hint.AutomaticSize = Enum.AutomaticSize.X
	hint.Size = UDim2.fromOffset(0, 44)
	hint.BackgroundColor3 = Color.ink
	hint.BackgroundTransparency = 0.1
	hint.Selectable = false
	hint.Visible = false
	UiKit.corner(hint, 10)
	UiKit.stroke(hint, Color.gold, 1.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 9), UDim.new(0, 18)
	pad.Parent = hint
	UiKit.list(hint, 10, true)
	hintBox = Instance.new("Frame")
	hintBox.LayoutOrder = 1
	hintBox.Size = UDim2.fromOffset(30, 30)
	hintBox.BackgroundColor3 = Color.gold
	UiKit.corner(hintBox, 6)
	UiKit.shade(hintBox, 0.75)
	hintGlyph = UiKit.text(hintBox, "F", {
		size = 17,
		bold = true,
		color = Color.ink,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	hintGlyph.Size = UDim2.fromScale(1, 1)
	hintBox.Parent = hint
	hintText = UiKit.text(hint, "", { size = 17, bold = true, wrap = false, order = 2 })
	hintText.AutomaticSize = Enum.AutomaticSize.X
	hintText.Size = UDim2.fromOffset(0, 30)
	hint.Parent = gui
	local function place()
		-- phones: the ability slots are at the side, so it comes down to the companions; a finger needs the height
		local compact = UiScale.compact()
		hint.Position = UDim2.new(0.5, 0, 1, if compact then -120 else -160)
		hint.Size = UDim2.fromOffset(0, if compact then 60 else 44)
		pad.PaddingLeft = UDim.new(0, if UiScale.touch() then 18 else 9)
	end
	UiScale.Changed:Connect(place)
	place()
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
	hint.Visible = text ~= nil and not UiKit.anyOpen() and picker == nil
	-- E doubles as the signature ability; while E means "interact", the ability waits.
	CombatClient.blocked.Signature = text ~= nil and fn ~= nil and key == "E" and not UiKit.anyOpen()
	if text then
		hintText.Text = text
		hintText.TextColor3 = if fn then Color.parchment else Color.dim
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		hintBox.Visible = fn ~= nil and not touch
		hintGlyph.Text = Input.label(if key == "E" then "Signature" else "Interact")
	end
	local a = anchor
	if a then
		local at = rootPosition()
		if not a.window.isOpen() then
			anchor = nil
		elseif at == nil or ((a.at - at) * FLAT).Magnitude > a.reach then
			a.window.close()
			anchor = nil
		end
	end
end

local onSeedEvent: (any) -> ()
function onSeedEvent(ev: any)
	if type(ev) ~= "table" then
		return
	end
	if
		(ev.t == "announce" or ev.t == "ready")
		and Quiet.hold(`seed {ev.t}`, 60, function()
			onSeedEvent(ev)
		end)
	then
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
		Menus.toast(
			"Soul Seed claimed. Bank it at the Home Tree before you fall!",
			Color3.fromRGB(120, 255, 170)
		)
	elseif t == "expired" then
		removeDrop(ev.id)
	elseif t == "teamfull" then
		Menus.toast("Your team is full. Unequip a creature first.", UiKit.Rarity.Legendary)
	elseif t == "full" then
		bagFullUntil = os.clock() + 8
		Menus.toast("Seed bag full. Bank your seeds at the Seed Vault.", UiKit.Rarity.Legendary)
	elseif t == "lost" then
		for id in drops do
			removeDrop(id)
		end
		if (tonumber(ev.count) or 0) > 0 then
			Menus.toast(`{ev.count} unbanked seed(s) lost.`, Color3.fromRGB(255, 120, 120), 4)
		end
	elseif t == "banked" then
		Menus.toast("Seeds banked. They're safe now.", Color3.fromRGB(120, 200, 255))
	elseif t == "ready" then
		Menus.toast("A seed on the Soul Strands is ready to hatch!", UiKit.Rarity.Legendary, 4)
	elseif t == "announce" then
		Menus.toast(`{ev.player} hatched a {ev.rarity} {ev.name}!`, UiKit.Rarity[tostring(ev.rarity)], 5)
	elseif t == "open" then
		if ev.panel == "vault" then
			Menus.openVault()
		end
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------------

function Menus.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 25 -- toasts stay readable above an open window
	toastStack = Instance.new("Frame")
	toastStack.Name = "Toasts"
	toastStack.Size = UDim2.fromOffset(560, 120)
	toastStack.BackgroundTransparency = 1
	local stack = UiKit.list(toastStack, 6)
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastStack.Parent = gui
	NoticeLane.covered = UiKit.anyOpen
	NoticeLane.add(toastStack, NoticeLane.Toast, function()
		return math.max(stack.AbsoluteContentSize.Y / math.max(UiScale.get(), 0.01), #toasts * 34)
	end)
	buildHint()
	gui.Parent = player:WaitForChild("PlayerGui")

	local function onSnapshot(snap: any)
		if snap.player then
			updatePicker(snap.player)
		end
		Menus.refresh()
	end
	State.Changed:Connect(onSnapshot)
	onSnapshot(State.current)

	UiKit.WindowChanged.Event:Connect(function(_name, isOpen)
		Fx.sound(if isOpen then "ui_open" else "ui_close")
	end)
	Input.Pressed:Connect(function(verb)
		if picker then
			return
		elseif verb == "Inventory" then
			Inventory.toggle()
		elseif verb == "Stats" then
			Menus.toggleStats()
		elseif (verb == "Interact" or verb == "Signature") and hintAction and not UiKit.anyOpen() then
			-- each hint names its own key (all F today; E stays possible for future sources)
			if hintKey == (if verb == "Interact" then "F" else "E") then
				hintAction()
			end
		end
	end)
	Net.listen("SeedEvent", onSeedEvent)
	SeedPointer.add(function()
		local at = rootPosition()
		local out = {}
		for id, p in if at then drops else {} do
			if (p.Position - at :: Vector3).Magnitude <= SEED_REACH then
				table.insert(out, {
					part = p,
					act = function()
						Net.fire("ClaimSeed", id)
					end,
				})
			end
		end
		return out
	end)
	RunService.Heartbeat:Connect(function()
		autoClaim()
		updateHint()
	end)
	player.CharacterAdded:Connect(function()
		-- windows that belong to a place in the world don't survive a respawn somewhere else
		if vault then
			vault.close()
		end
		if custom then
			custom.close()
		end
	end)
end

return Menus
