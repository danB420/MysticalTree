--!strict
-- The quest on your mind: a small card at the left edge with the tracked quest's objectives (the journal chooses it,
-- or the server picks the most sensible one), a button that asks the fireflies for the way, and one line per running
-- event with its time left. Also says when quests begin, finish or are offered (GameEvent "quest").

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Content.Quests)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local GuideArrow = require(script.Parent.GuideArrow)
local Menus = require(script.Parent.Menus)
local QuestLog = require(script.Parent.QuestLog)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local LEFT, TOP, WIDTH = 12, 196, 262
local GUIDE_SECONDS = 25

local QuestHud = {}

local gui: ScreenGui
local column: Frame
local card: TextButton
local edge: UIStroke?
local content: Frame
local events: Frame
local drawn = ""

local function entryOf(q: any): (Quests.QuestDef?, { number }, boolean)
	for _, state in { "active", "ready" } do
		for _, e in q[state] or {} do
			if e.id == q.tracked and Quests.ById[e.id] then
				return Quests.ById[e.id], e.p or {}, state == "ready"
			end
		end
	end
	return nil, {}, false
end

local function wayOf(def: Quests.QuestDef, p: { number }, ready: boolean): string?
	if ready then
		return if def.turnIn then `station:{def.turnIn}` else nil
	end
	-- the first open objective that has a place to go to
	for i, o in def.objectives do
		if (p[i] or 0) < o.count and o.guide then
			return o.guide
		end
	end
	return nil
end

local function pulse(color: Color3)
	local s = edge
	if s then
		s.Color = color
		s.Thickness = 4
		TweenService:Create(s, TweenInfo.new(0.9), { Thickness = 1.5, Color = UiKit.Color.line }):Play()
	end
end

local function render(q: any)
	local def, p, ready = entryOf(q)
	local class = State.current.player and State.current.player.class
	card.Visible = def ~= nil and class ~= nil
	if not def then
		drawn = ""
		return
	end
	local key = HttpService:JSONEncode({ def.id, p, ready })
	if key == drawn then
		return
	end
	local moved = drawn ~= ""
	drawn = key
	UiKit.clear(content)
	local look = QuestLog.Category[def.category]
	local compact = UiScale.compact()
	if not compact then -- on a phone the thumbstick starts right below; the journal has the names
		UiKit.text(content, look.name, { size = 12, color = look.color, order = 1, wrap = false })
		local title = UiKit.text(content, def.title, { size = 20, title = true, order = 2 })
		title.Size = UDim2.new(1, -4, 0, 24)
	end
	if ready then
		UiKit.text(
			content,
			if def.turnIn then "Return to Elder Rowan" else "Complete! Claim it in your journal",
			{ size = 14, color = UiKit.Color.xp, order = 3 }
		)
	else
		for i, o in def.objectives do
			local have = math.min(o.count, p[i] or 0)
			local met = have >= o.count
			local text = if o.count > 1 then `{o.text}  {have}/{o.count}` else o.text
			UiKit.text(content, `{if met then "✓" else "◇"} {text}`, {
				size = 14,
				color = if met then UiKit.Color.dim else UiKit.Color.parchment,
				order = 2 + i,
			})
		end
	end
	local guide = wayOf(def, p, ready)
	if guide then
		local b = UiKit.button(content, "Show the way", function()
			GuideArrow.show(guide, GUIDE_SECONDS)
		end, "quiet")
		b.Size = if compact then UDim2.fromOffset(170, 44) else UDim2.fromOffset(118, 26)
		b.TextSize = 15
		b.LayoutOrder = 20
	end
	if moved then
		pulse(if ready then UiKit.Color.xp else UiKit.Color.gold)
	end
end

-- Running events ---------------------------------------------------------------------------------------------

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local chips: { [string]: TextLabel } = {}

local function chip(id: string, text: string?)
	local l = chips[id]
	if not text then
		if l then
			(l.Parent :: Frame).Visible = false
		end
		return
	end
	if not l then
		local f = UiKit.panel(events, UDim2.fromOffset(WIDTH, 28))
		f.BackgroundTransparency = 0.25
		l = UiKit.text(f, "", { size = 14, color = Color3.fromRGB(206, 186, 244), wrap = false })
		l.Position = UDim2.fromOffset(12, 0)
		l.Size = UDim2.new(1, -20, 1, 0)
		chips[id] = l
	end
	(l.Parent :: Frame).Visible = true
	l.Text = text
end

local function updateEvents()
	local world = State.current and State.current.world
	local now = Workspace:GetServerTimeNow()
	local ends = world and tonumber(world.eventEnds) or 0
	chip(
		"hatchery",
		if world and ends > now then `Hatching {world.eventMultiplier}x faster   {clock(ends - now)}` else nil
	)
	local surge = world and world.surge
	local surgeEnds = if type(surge) == "table" then tonumber(surge.ends) or 0 else 0
	chip("surge", if surgeEnds > now then `Wild Surge, {surge.site}   {clock(surgeEnds - now)}` else nil)
end

-- Lifecycle ----------------------------------------------------------------------------------------------------

local function onQuest(ev: any)
	local def = Quests.ById[tostring(ev.id)]
	if not def then
		return
	end
	if ev.state == "ready" then
		Fx.sound("ready")
		if def.turnIn ~= "guide" then
			Menus.toast(`{def.title}: complete! Claim your reward in the journal.`, UiKit.Color.xp, 4)
		elseif def.id ~= "ms_quiet_tree" then
			Menus.toast(`{def.title}: Elder Rowan will want to hear this.`, UiKit.Color.gold, 4)
		end
	elseif ev.state == "offered" then
		Menus.toast(`Elder Rowan has a request for you: {def.title}`, UiKit.Color.gold, 4)
	elseif ev.state == "done" then
		Fx.sound("level_up", nil, 0.7)
		pulse(UiKit.Color.gold)
	end
end

function QuestHud.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "QuestHud" -- listed in UiScale
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	column = Instance.new("Frame")
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(LEFT, if UiScale.compact() then TOP - 74 else TOP)
	column.Size = UDim2.fromOffset(WIDTH, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	UiKit.list(column, 8)
	column.Parent = gui
	card = UiKit.card(column, UiKit.Color.line, false, function()
		local q = State.current and State.current.quests
		QuestLog.open(q and q.tracked)
	end)
	card.Name = "Tracked"
	card.Size = UDim2.fromOffset(WIDTH, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = UiKit.Color.ink
	card.BackgroundTransparency = 0.25
	card.LayoutOrder = 1
	card.Visible = false
	edge = card:FindFirstChildOfClass("UIStroke")
	content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	UiKit.pad(content, 12)
	UiKit.list(content, 4)
	content.Parent = card
	events = Instance.new("Frame")
	events.BackgroundTransparency = 1
	events.Size = UDim2.fromOffset(WIDTH, 0)
	events.AutomaticSize = Enum.AutomaticSize.Y
	events.LayoutOrder = 2
	UiKit.list(events, 6)
	events.Parent = column
	gui.Parent = player:WaitForChild("PlayerGui")

	local function fromState(snap: any)
		if snap and type(snap.quests) == "table" then
			render(snap.quests)
		end
	end
	fromState(State.current)
	State.Changed:Connect(fromState)
	Net.listen("GameEvent", function(ev: any)
		if type(ev) == "table" and ev.t == "quest" then
			onQuest(ev)
		end
	end)
	while true do
		updateEvents()
		task.wait(0.5)
	end
end

return QuestHud
