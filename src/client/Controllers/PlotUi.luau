--!strict
-- Your grove: who lives there, the gold it has gathered, its dressing and whether visitors may look closer. Opens
-- from the "[F] Tend your grove" hint on your own plot; on someone else's plot the hint inspects a creature.
-- Display only: the server owns the list, the income and the clock (section "plot").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local RarityConfig = require(Shared.Config.Rarity)
local PlotThemes = require(Shared.Content.PlotThemes)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureStats = require(Shared.Logic.CreatureStats)
local Net = require(Shared.Net.Net)
local CreatureView = require(script.Parent.CreatureView)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local PlotUi = {}

local C = UiKit.Color
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right
local BOWL_REACH = 8
local INSPECT_REACH = 9
local STAT_LABEL: { [string]: string } = {
	HP = "Health",
	Attack = "Attack",
	AttackSpeed = "Attacks per second",
	MovementSpeed = "Speed",
	Defense = "Defense",
	Income = "Gold per minute",
}

local player = Players.LocalPlayer :: Player
local window: UiKit.Window
local inspect: UiKit.Window
local side: Frame
local main: Frame
local tab = "Creatures"
local drawn = ""
local goldText: TextLabel
local goldBar: (number, string?) -> ()
local collectButton: TextButton
local rateText: TextLabel
local visitorsButton: TextButton
local tabButtons: { [string]: TextButton } = {}

local function plotState(): any
	return State.current.plot or {}
end

-- The bowl's gold right now: the snapshot plus what has grown since.
local function pendingNow(): number
	local p = plotState()
	local pending = tonumber(p.pending) or 0
	local rate = tonumber(p.rate) or 0
	local since = tonumber(p.since) or 0
	if rate <= 0 or since <= 0 then
		return pending
	end
	local grown = pending + rate * math.max(0, Workspace:GetServerTimeNow() - since) / 60
	return math.max(pending, math.min(tonumber(p.cap) or 0, grown))
end

local function nameOf(c: any): string
	if type(c.n) == "string" and c.n ~= "" then
		return c.n
	end
	local def = SpeciesDefs[c.s]
	return if def then def.displayName else "Creature"
end

local function tierOf(c: any): string
	return (RarityConfig.Tiers :: any)[c.r] or "Common"
end

local function incomeOf(c: any): number
	return CreatureStats.derive({ s = c.s, r = c.r, m = c.m, l = c.l or 1, g = c.g, st = c.st }).Income
end

local function frame(parent: Instance, size: UDim2, position: UDim2?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = size
	f.Position = position or UDim2.new()
	f.Parent = parent
	return f
end

-- Creatures tab ---------------------------------------------------------------------------------------------------

local function renderCreatures()
	local p = plotState()
	local seeds = State.current.seeds or {}
	local byId: { [string]: any } = {}
	for _, c in seeds.creatures or {} do
		byId[c.id] = c
	end
	local stationed: { string } = p.stationed or {}
	local max = tonumber(p.max) or EconomyConfig.StationedMax
	local head = UiKit.text(
		main,
		`Living in your grove  {#stationed} / {max}`,
		{ size = 18, title = true, wrap = false }
	)
	head.Size = UDim2.new(1, 0, 0, 24)
	local slots = frame(main, UDim2.new(1, 0, 0, 150), UDim2.fromOffset(0, 28))
	UiKit.list(slots, 8, true)
	for i = 1, max do
		local id = stationed[i]
		local c = id and byId[id]
		local size = UDim2.new(1 / max, -8, 1, 0)
		if c then
			local edge = UiKit.Rarity[tierOf(c)] or C.line
			local card = UiKit.card(slots, edge, false, function()
				Net.fire("PlotAction", "unstation", id)
			end)
			card.LayoutOrder = i
			card.Size = size
			local def = SpeciesDefs[c.s]
			CreatureView.build(
				frame(card, UDim2.new(1, -8, 0, 84), UDim2.fromOffset(4, 4)),
				def and def.modelName,
				if c.m and c.m > 0 then CreatureView.Mutations[c.m] else nil
			)
			local name = UiKit.text(card, nameOf(c), { size = 13, bold = true, align = CENTER, wrap = false })
			name.Position = UDim2.fromOffset(4, 90)
			name.Size = UDim2.new(1, -8, 0, 18)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local pay = UiKit.text(card, string.format("+%.1f / min", incomeOf(c)), {
				size = 13,
				color = C.gold,
				align = CENTER,
				wrap = false,
			})
			pay.Position = UDim2.fromOffset(4, 108)
			pay.Size = UDim2.new(1, -8, 0, 18)
			local back =
				UiKit.text(card, "Call back", { size = 12, color = C.dim, align = CENTER, wrap = false })
			back.Position = UDim2.fromOffset(4, 127)
			back.Size = UDim2.new(1, -8, 0, 16)
		else
			local empty = UiKit.panel(slots, size)
			empty.LayoutOrder = i
			empty.BackgroundTransparency = 0.5
			local t = UiKit.text(empty, "Empty spot", { size = 13, color = C.dim, align = CENTER })
			t.AnchorPoint = Vector2.new(0, 0.5)
			t.Position = UDim2.fromScale(0, 0.5)
		end
	end
	local rest: { any } = {}
	local team: { any } = seeds.team and seeds.team.active or {}
	for _, c in seeds.creatures or {} do
		if not table.find(stationed, c.id) then
			table.insert(rest, { c = c, income = incomeOf(c), team = table.find(team, c.id) ~= nil })
		end
	end
	table.sort(rest, function(a: any, b: any)
		if a.team ~= b.team then
			return b.team == true
		elseif a.income ~= b.income then
			return a.income > b.income
		end
		return a.c.id < b.c.id
	end)
	local sub = UiKit.text(main, "In your backpack", { size = 18, title = true, wrap = false })
	sub.Position = UDim2.fromOffset(0, 188)
	sub.Size = UDim2.new(1, 0, 0, 24)
	local scroll = UiKit.scroll(main, UDim2.new(1, 0, 1, -218), UDim2.fromOffset(0, 218))
	UiKit.pad(scroll, 3)
	if #rest == 0 then
		UiKit.list(scroll, 4)
		UiKit.text(
			scroll,
			if #stationed > 0
				then "Everyone you have is out here already."
				else "Hatch a Soul Seed on the Soul Strands and its creature can live here.",
			{ size = 15, color = C.dim }
		)
		return
	end
	UiKit.grid(scroll, Vector2.new(182, 66), 8)
	for i, e in rest do
		local c = e.c
		local edge = UiKit.Rarity[tierOf(c)] or C.line
		local card = UiKit.card(scroll, edge, false, function()
			if not e.team then
				Net.fire("PlotAction", "station", c.id)
			end
		end)
		card.LayoutOrder = i
		if e.team then
			card.BackgroundTransparency = 0.5
			card:SetAttribute("Sfx", "error")
		else
			card:SetAttribute("Sfx", "equip")
		end
		local name = UiKit.text(card, nameOf(c), { size = 14, bold = true, wrap = false })
		name.Position = UDim2.fromOffset(10, 6)
		name.Size = UDim2.new(1, -20, 0, 20)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local tier =
			UiKit.text(card, `{tierOf(c)} · Lv {c.l or 1}`, { size = 12, color = edge, wrap = false })
		tier.Position = UDim2.fromOffset(10, 25)
		tier.Size = UDim2.new(1, -20, 0, 16)
		local pay =
			UiKit.text(card, if e.team then "On your team" else string.format("+%.1f gold / min", e.income), {
				size = 13,
				color = if e.team then C.dim else C.gold,
				wrap = false,
			})
		pay.Position = UDim2.fromOffset(10, 42)
		pay.Size = UDim2.new(1, -20, 0, 18)
	end
end

-- Dressings tab ---------------------------------------------------------------------------------------------------

local function renderDressings()
	local p = plotState()
	local wallet = State.current.wallet
	local gold = if wallet then tonumber(wallet.gold) or 0 else 0
	local note = UiKit.text(main, "How your grove looks to everyone. A dressing you buy is yours for good.", {
		size = 15,
		color = C.dim,
		wrap = false,
	})
	note.Size = UDim2.new(1, 0, 0, 22)
	local scroll = UiKit.scroll(main, UDim2.new(1, 0, 1, -30), UDim2.fromOffset(0, 30))
	UiKit.pad(scroll, 3)
	UiKit.list(scroll, 8)
	for id, theme in PlotThemes :: any do
		local using = p.theme == id
		local have = theme.price == 0 or (p.owned ~= nil and p.owned[id] == true)
		local row = UiKit.panel(scroll, UDim2.new(1, -12, 0, 72), if using then C.gold else C.line)
		row.LayoutOrder = theme.order
		local swatch = Instance.new("Frame")
		swatch.BackgroundColor3 = theme.color
		swatch.BorderSizePixel = 0
		swatch.Position = UDim2.fromOffset(12, 12)
		swatch.Size = UDim2.fromOffset(48, 48)
		UiKit.corner(swatch, 24)
		UiKit.stroke(swatch, C.line, 2)
		swatch.Parent = row
		local name = UiKit.text(row, theme.name, { size = 20, title = true, wrap = false })
		name.Position = UDim2.fromOffset(74, 10)
		name.Size = UDim2.new(1, -250, 0, 26)
		local blurb = UiKit.text(row, theme.blurb, { size = 14, color = C.dim, wrap = false })
		blurb.Position = UDim2.fromOffset(74, 38)
		blurb.Size = UDim2.new(1, -250, 0, 22)
		blurb.TextTruncate = Enum.TextTruncate.AtEnd
		local b = UiKit.button(
			row,
			if using then "In use" elseif have then "Use" else `Buy · {theme.price} gold`,
			function()
				Net.fire("PlotAction", "theme", id)
			end,
			if using then "quiet" elseif have then "primary" else "confirm"
		)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -12, 0.5, 0)
		b.Size = UDim2.fromOffset(158, UiKit.tap(38))
		UiKit.setEnabled(b, not using and (have or gold >= theme.price))
	end
end

-- Window ----------------------------------------------------------------------------------------------------------

local function refreshGold()
	local p = plotState()
	local pending = pendingNow()
	local cap = tonumber(p.cap) or 0
	goldText.Text = tostring(math.floor(pending))
	goldBar(
		if cap > 0 then pending / cap else 0,
		if cap > 0 and pending >= cap then "The bowl is full" else `Holds {math.floor(cap)}`
	)
	UiKit.setEnabled(collectButton, pending >= 1)
end

local function render()
	if not window.isOpen() then
		return
	end
	local p = plotState()
	refreshGold()
	rateText.Text = string.format("+%.1f gold per minute", tonumber(p.rate) or 0)
	visitorsButton.Text = if p.visitors == "closed" then "Visitors: keep out" else "Visitors: welcome"
	-- rebuild the right side only when something on it changed
	local sig = `{tab}|{p.theme}|{table.concat(p.stationed or {}, ",")}`
	if tab == "Creatures" then
		for _, c in State.current.seeds and State.current.seeds.creatures or {} do
			sig ..= `|{c.id}{c.l}{c.n or ""}`
		end
		local team = State.current.seeds and State.current.seeds.team
		sig ..= if team then table.concat(team.active or {}, ",") else ""
	else
		sig ..= `|{State.current.wallet and State.current.wallet.gold}`
		for id in p.owned or {} do
			sig ..= id
		end
	end
	if sig == drawn then
		return
	end
	drawn = sig
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then C.violet else C.card
	end
	UiKit.clear(main)
	if tab == "Creatures" then
		renderCreatures()
	else
		renderDressings()
	end
end

function PlotUi.open()
	drawn = ""
	window.open()
end

-- Inspecting ------------------------------------------------------------------------------------------------------

local function openInspect(model: Model, ownerName: string)
	local species = tostring(model:GetAttribute("SpeciesId"))
	local rarity = tostring(model:GetAttribute("Rarity"))
	local mutation = tostring(model:GetAttribute("Mutation") or "")
	local color = UiKit.Rarity[rarity] or C.line
	local def = SpeciesDefs[species]
	inspect.setTitle(tostring(model:GetAttribute("DisplayName")))
	UiKit.clear(inspect.body)
	local view = UiKit.panel(inspect.body, UDim2.new(1, 0, 0, UiKit.tap(210, 150)), color)
	view.LayoutOrder = 1
	CreatureView.build(view, def and def.modelName, if mutation ~= "" then mutation else nil)
	UiKit.text(
		inspect.body,
		`{rarity}{if mutation ~= "" then ` · {mutation}` else ""} · Level {model:GetAttribute("Level") or 1}`,
		{ size = 16, bold = true, color = color, align = CENTER, order = 2 }
	)
	UiKit.text(
		inspect.body,
		`Lives in {ownerName}'s grove`,
		{ size = 14, color = C.dim, align = CENTER, order = 3 }
	)
	for i, stat in CreatureStats.Names do
		local value = tonumber(model:GetAttribute(`Stat{stat}`)) or 0
		local row = frame(inspect.body, UDim2.new(1, 0, 0, 24))
		row.LayoutOrder = 3 + i
		local l = UiKit.text(row, STAT_LABEL[stat] or stat, { size = 15, color = C.dim, wrap = false })
		l.Size = UDim2.fromScale(0.6, 1)
		local v = UiKit.text(
			row,
			if value >= 20 then tostring(math.floor(value + 0.5)) else string.format("%.1f", value),
			{ size = 15, bold = true, align = RIGHT, wrap = false }
		)
		v.Position = UDim2.fromScale(0.6, 0)
		v.Size = UDim2.fromScale(0.4, 1)
	end
	inspect.open()
end

-- Hints -----------------------------------------------------------------------------------------------------------

local function groves(): { Instance }
	local world = Workspace:FindFirstChild("World")
	local folder = (world and world:FindFirstChild("GroveLife")) or Workspace:FindFirstChild("GroveLife")
	return if folder then folder:GetChildren() else {}
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function interact(at: Vector3): (string?, (() -> ())?, number?, string?)
	for _, g in groves() do
		local centre = g:GetAttribute("Centre")
		if
			typeof(centre) ~= "Vector3"
			or flatDist(centre, at) > EconomyConfig.PlotReachStuds
			or math.abs(at.Y - centre.Y) > EconomyConfig.PlotReachHeight
		then
			continue
		end
		if g:GetAttribute("OwnerId") == player.UserId then
			local bowl = g:GetAttribute("BowlAt")
			local pending = math.floor(pendingNow())
			if typeof(bowl) == "Vector3" and pending >= 1 and flatDist(bowl, at) <= BOWL_REACH then
				return `Collect {pending} gold`,
					function()
						Net.fire("PlotAction", "collect")
					end,
					flatDist(bowl, at),
					"F"
			end
			return "Tend your grove", PlotUi.open, flatDist(centre, at), "F"
		elseif (tonumber(g:GetAttribute("OwnerId")) or 0) ~= 0 and g:GetAttribute("Visitors") ~= "closed" then
			local best: Model? = nil
			local bestD = INSPECT_REACH
			for _, m in CollectionService:GetTagged("PlotCreature") do
				if m:IsA("Model") and m:GetAttribute("PlotIndex") == g:GetAttribute("Index") then
					local d = flatDist(m:GetPivot().Position, at)
					if d < bestD then
						best, bestD = m, d
					end
				end
			end
			local found = best
			if found then
				return `Meet {found:GetAttribute("DisplayName")}`,
					function()
						if found.Parent then
							openInspect(found, tostring(g:GetAttribute("OwnerName")))
						end
					end,
					bestD,
					"F"
			end
		end
	end
	return nil, nil, nil, nil
end

-- Lifecycle -------------------------------------------------------------------------------------------------------

function PlotUi.init()
	window = UiKit.window("Grove", "Your Grove", Vector2.new(940, 580), function()
		drawn = ""
		render()
	end)
	if UiScale.compact() then -- all the buttons fit; the note below them is a short scroll away
		local scroll = UiKit.scroll(window.body, UDim2.new(0, 240, 1, 0))
		scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
		side = scroll
	else
		side = frame(window.body, UDim2.new(0, 230, 1, 0))
	end
	UiKit.list(side, UiKit.tap(10, 7))
	local bowl = UiKit.panel(side, UDim2.new(1, 0, 0, UiKit.tap(226, 206)), C.gold)
	bowl.LayoutOrder = 1
	local inner =
		frame(bowl, UDim2.new(1, -24, 1, -UiKit.tap(20, 12)), UDim2.fromOffset(12, UiKit.tap(10, 6)))
	UiKit.list(inner, UiKit.tap(6, 4))
	UiKit.text(inner, "Gold in the bowl", { size = 15, color = C.dim, align = CENTER, order = 1 })
	goldText = UiKit.text(
		inner,
		"0",
		{ size = UiKit.tap(42, 32), title = true, align = CENTER, order = 2, wrap = false }
	)
	rateText = UiKit.text(inner, "", { size = 14, color = C.xp, align = CENTER, order = 3 })
	local bar, set = UiKit.bar(inner, UDim2.new(1, 0, 0, 20), C.gold)
	bar.LayoutOrder = 4
	goldBar = set
	collectButton = UiKit.button(inner, "Collect", function()
		Net.fire("PlotAction", "collect")
	end, "confirm")
	collectButton.LayoutOrder = 5
	collectButton.Size = UDim2.new(1, 0, 0, UiKit.tap(40))
	UiKit.text(
		side,
		`While you are away the grove earns half as much, for up to {EconomyConfig.OfflineIncomeCapSeconds // 3600} hours.`,
		{ size = 13, color = C.dim, order = UiKit.tap(2, 9) }
	)
	for i, name in { "Creatures", "Dressings" } do
		local b = UiKit.button(side, name, function()
			tab = name
			render()
		end, "quiet")
		b.LayoutOrder = 2 + i
		b.Size = UDim2.new(1, 0, 0, UiKit.tap(40))
		b:SetAttribute("Sfx", "tab")
		tabButtons[name] = b
	end
	visitorsButton = UiKit.button(side, "", function()
		Net.fire("PlotAction", "visitors", if plotState().visitors == "closed" then "open" else "closed")
	end, "quiet")
	visitorsButton.LayoutOrder = 6
	visitorsButton.Size = UDim2.new(1, 0, 0, UiKit.tap(40))
	visitorsButton.TextSize = 16
	main = frame(window.body, UDim2.new(1, -250, 1, 0), UDim2.fromOffset(250, 0))

	inspect = UiKit.window("GroveVisitor", "", Vector2.new(400, 520))
	UiKit.list(inspect.body, 6)
end

function PlotUi.start()
	Menus.addInteractSource(interact)
	State.Changed:Connect(render)
	while true do -- the bowl fills while you watch
		task.wait(1)
		if window.isOpen() then
			refreshGold()
		end
	end
end

return PlotUi
