--!strict
-- The journal (key J, or the dock): every quest by chapter on the left, the chosen one on the right with its story,
-- progress, reward and what can be done with it. QuestLog.toggle() / open(questId?) for other controllers.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Content.Quests)
local QuestLogic = require(Shared.Logic.QuestLogic)
local Net = require(Shared.Net.Net)
local GuideArrow = require(script.Parent.GuideArrow)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local KEY = Enum.KeyCode.J
local GUIDE_SECONDS = 30

local QuestLog = {}

local CATEGORY: { [string]: { name: string, color: Color3 } } = {
	main = { name = "Main Story", color = UiKit.Color.gold },
	biome = { name = "Enchanted Forest", color = UiKit.Color.xp },
	daily = { name = "Today", color = Color3.fromRGB(150, 184, 226) },
}
QuestLog.Category = CATEGORY

local window: UiKit.Window
local list: ScrollingFrame
local detail: ScrollingFrame
local actions: Frame
local selected: string? = nil
local drawn = ""

type Entry = { def: Quests.QuestDef, state: string, p: { number } } -- state: active | ready | done | offered

-- The snapshot as entries by quest id.
local function entries(): { [string]: Entry }
	local q = State.current and State.current.quests
	local out: { [string]: Entry } = {}
	if type(q) ~= "table" then
		return out
	end
	for _, state in { "active", "ready" } do
		for _, e in q[state] or {} do
			local def = Quests.ById[e.id]
			if def then
				out[e.id] = { def = def, state = state, p = e.p or {} }
			end
		end
	end
	for _, state in { "offered", "done" } do
		for _, id in q[state] or {} do
			local def = Quests.ById[id]
			if def then
				out[id] = { def = def, state = state, p = {} }
			end
		end
	end
	return out
end

local function heading(text: string, order: number)
	local l = UiKit.text(list, text, { size = 20, title = true, order = order, wrap = false })
	l.Size = UDim2.new(1, -10, 0, 28)
end

local function row(e: Entry, order: number, tracked: string)
	local look = CATEGORY[e.def.category]
	local isDone = e.state == "done"
	local edge = if e.state == "ready"
		then UiKit.Color.gold
		elseif isDone then UiKit.Color.line
		else look.color:Lerp(UiKit.Color.line, 0.5)
	local c = UiKit.card(list, edge, selected == e.def.id, function()
		selected = e.def.id
		QuestLog.render()
	end)
	c.Size = UDim2.new(1, -12, 0, 46)
	c.LayoutOrder = order
	local name = UiKit.text(c, e.def.title, {
		size = 15,
		bold = true,
		wrap = false,
		color = if isDone then UiKit.Color.dim else UiKit.Color.parchment,
	})
	name.Position = UDim2.fromOffset(12, 4)
	name.Size = UDim2.new(1, -24, 0, 20)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local note = if e.state == "ready"
		then "Complete"
		elseif e.state == "offered" then "New request"
		elseif isDone then "Finished"
		else `{math.floor(QuestLogic.fraction(e.def, e.p) * 100)}%`
	local under = UiKit.text(c, if tracked == e.def.id then `{note}   ·   on your mind` else note, {
		size = 13,
		wrap = false,
		color = if e.state == "ready" then UiKit.Color.gold else UiKit.Color.dim,
	})
	under.Position = UDim2.fromOffset(12, 24)
	under.Size = UDim2.new(1, -24, 0, 18)
end

local STATE_ORDER = { ready = 1, active = 2, offered = 3, done = 4 }

local function renderList(all: { [string]: Entry }, tracked: string)
	local keep = list.CanvasPosition
	UiKit.clear(list)
	local order = 0
	for _, category in { "main", "biome", "daily" } do
		local some: { Entry } = {}
		for _, e in all do
			if e.def.category == category then
				table.insert(some, e)
			end
		end
		table.sort(some, function(a: Entry, b: Entry): boolean
			local x, y = STATE_ORDER[a.state] or 9, STATE_ORDER[b.state] or 9
			if x ~= y then
				return x < y
			end
			return a.def.order < b.def.order
		end)
		if #some > 0 then
			order += 1
			heading(CATEGORY[category].name, order)
			for _, e in some do
				order += 1
				row(e, order, tracked)
			end
		end
	end
	list.CanvasPosition = keep
end

local function renderDetail(e: Entry?, tracked: string)
	UiKit.clear(detail)
	UiKit.clear(actions)
	if not e then
		UiKit.text(detail, "Choose a quest to read about it.", { size = 16, color = UiKit.Color.dim })
		return
	end
	local def = e.def
	local look = CATEGORY[def.category]
	UiKit.text(detail, look.name, { size = 14, color = look.color, order = 1 })
	UiKit.text(detail, def.title, { size = 28, title = true, order = 2 })
	UiKit.text(detail, def.story, { size = 16, order = 3 })
	UiKit.text(detail, "", { size = 4, order = 4 })
	for i, o in def.objectives do
		local have = if e.state == "ready" or e.state == "done"
			then o.count
			else math.min(o.count, e.p[i] or 0)
		local met = have >= o.count
		local caption = if o.count > 1 then `{o.text}   {have} / {o.count}` else o.text
		UiKit.text(detail, `{if met then "✓" else "◇"}  {caption}`, {
			size = 15,
			color = if met then UiKit.Color.xp else UiKit.Color.parchment,
			order = 10 + i * 2,
		})
		if o.count > 1 and not met then
			local back, set = UiKit.bar(detail, UDim2.new(1, -30, 0, 8), look.color)
			back.LayoutOrder = 11 + i * 2
			set(have / o.count)
		end
	end
	UiKit.text(detail, "Reward", { size = 18, title = true, order = 60 })
	UiKit.text(detail, table.concat(QuestLogic.rewardLines(def.rewards), "   ·   "), {
		size = 15,
		color = UiKit.Color.gold,
		order = 61,
	})
	if e.state == "ready" and def.turnIn then
		UiKit.text(detail, "Elder Rowan will want to hear about this. Speak with them at the Home Tree.", {
			size = 15,
			color = UiKit.Color.dim,
			order = 62,
		})
	elseif def.category == "daily" and e.state == "done" then
		UiKit.text(detail, "New requests arrive with the new day.", {
			size = 15,
			color = UiKit.Color.dim,
			order = 62,
		})
	end

	local function button(text: string, kind: string, order: number, fn: () -> ())
		local b = UiKit.button(actions, text, fn, kind)
		b.Size = UDim2.fromOffset(142, 38)
		b.LayoutOrder = order
	end
	if e.state == "offered" then
		button("Accept", "confirm", 1, function()
			Net.fire("QuestAction", "accept", def.id)
		end)
		return
	elseif e.state == "done" then
		return
	end
	if e.state == "ready" and not def.turnIn then
		button("Claim reward", "confirm", 1, function()
			Net.fire("QuestAction", "claim", def.id)
		end)
	end
	if tracked ~= def.id then
		button("Follow", "quiet", 2, function()
			Net.fire("QuestAction", "track", def.id)
		end)
	end
	local open = QuestLogic.openObjective(def, e.p)
	local guide = if e.state == "ready" and def.turnIn then `station:{def.turnIn}` else open and open.guide
	if guide then
		button("Show the way", "primary", 3, function()
			GuideArrow.show(guide :: string, GUIDE_SECONDS)
			window.close()
		end)
	end
end

function QuestLog.render()
	if not window or not window.isOpen() then
		return
	end
	local all = entries()
	local q = State.current and State.current.quests
	local tracked = if q then tostring(q.tracked) else ""
	if not selected or not all[selected] then
		selected = if all[tracked] then tracked else nil
	end
	drawn = HttpService:JSONEncode({
		q and { q.active, q.ready, q.done, q.offered, q.tracked } or {},
		selected or "",
	})
	renderList(all, tracked)
	renderDetail(if selected then all[selected] else nil, tracked)
end

function QuestLog.toggle()
	if window then
		window.toggle()
	end
end

function QuestLog.open(questId: string?)
	if window then
		selected = questId or selected
		if window.isOpen() then
			QuestLog.render()
		else
			window.open()
		end
	end
end

function QuestLog.init()
	window = UiKit.window("QuestLog", "Journal", Vector2.new(860, 600), function()
		QuestLog.render()
	end)
	list = UiKit.scroll(window.body, UDim2.new(0, 300, 1, 0))
	UiKit.list(list, 6)
	UiKit.pad(list, 3)
	local page = UiKit.panel(window.body, UDim2.new(1, -316, 1, 0))
	page.Position = UDim2.fromOffset(316, 0)
	detail = UiKit.scroll(page, UDim2.new(1, -36, 1, -78), UDim2.fromOffset(18, 14))
	UiKit.list(detail, 8)
	actions = Instance.new("Frame")
	actions.BackgroundTransparency = 1
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.new(0, 18, 1, -12)
	actions.Size = UDim2.new(1, -36, 0, 42)
	UiKit.list(actions, 10, true)
	actions.Parent = page
end

function QuestLog.start()
	UserInputService.InputBegan:Connect(function(input, handled)
		if input.KeyCode == KEY and not handled and not UserInputService:GetFocusedTextBox() then
			local player = State.current and State.current.player
			if player and player.class then
				QuestLog.toggle()
			end
		end
	end)
	-- redraw only when the quests really changed: snapshots come often and would reset the scroll
	State.Changed:Connect(function(snap: any)
		if not window.isOpen() then
			return
		end
		local q = snap.quests
		local now = HttpService:JSONEncode({
			q and { q.active, q.ready, q.done, q.offered, q.tracked } or {},
			selected or "",
		})
		if now ~= drawn then
			QuestLog.render()
		end
	end)
end

return QuestLog
