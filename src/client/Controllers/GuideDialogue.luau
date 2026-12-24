--!strict
-- Talking with Elder Rowan (station panel "guide"): story steps are told and handed in here, forest requests are
-- offered and rewarded, and there is always a piece of advice. The words appear letter by letter; a click or tap
-- shows the whole line, the next one turns the page. Text: Content/Dialogue. The server decides every claim.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Hub = require(Shared.Config.Hub)
local Dialogue = require(Shared.Content.Dialogue)
local Quests = require(Shared.Content.Quests)
local QuestLogic = require(Shared.Logic.QuestLogic)
local Net = require(Shared.Net.Net)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local TutorialHud = require(script.Parent.TutorialHud)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local LETTERS_PER_SECOND = 48
local ANSWER_SECONDS = 3 -- how long to wait for the server before moving on
local FIRST = "ms_quiet_tree"

local GuideDialogue = {}

local window: UiKit.Window
local speech: TextLabel
local choices: ScrollingFrame
local turn: TextLabel -- "continue" mark

local talk = 0 -- counts up whenever new words begin; older typing stops
local typing = false
local onward: (() -> ())? = nil -- what a click does once the words are complete
local waitingFor: string? = nil -- quest id whose claim is under way
local afterClaim: (() -> ())? = nil
local rng = Random.new()
local tipOrder: { number } = {}

-- Words ------------------------------------------------------------------------------------------------------

local function say(text: string, whenDone: (() -> ())?)
	talk += 1
	local mine = talk
	speech.Text = TutorialHud.controls(text)
	speech.MaxVisibleGraphemes = 0
	turn.Visible = false
	typing = true
	task.spawn(function()
		local total = utf8.len(speech.ContentText) or #speech.ContentText
		local began = os.clock()
		while talk == mine and typing and window.isOpen() do
			local n = math.floor((os.clock() - began) * LETTERS_PER_SECOND)
			if n >= total then
				break
			end
			speech.MaxVisibleGraphemes = n
			task.wait()
		end
		if talk ~= mine then
			return
		end
		speech.MaxVisibleGraphemes = -1
		typing = false
		turn.Visible = onward ~= nil
		if whenDone then
			whenDone()
		end
	end)
end

local function advance()
	if typing then
		typing = false -- show the whole line at once
	elseif onward then
		local go = onward
		onward = nil
		go()
	end
end

type Choice = { text: string, kind: string, act: () -> () }

local function offerChoices(list: { Choice })
	UiKit.clear(choices)
	local first: TextButton? = nil
	for i, c in list do
		local b = UiKit.button(choices, c.text, c.act, c.kind)
		b.Size = UDim2.new(1, -14, 0, UiKit.tap(36))
		b.LayoutOrder = i
		first = first or b
	end
	if first and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = first
	end
end

-- Says pages one after another, then runs `after`.
local function tell(pages: { string }, after: () -> ())
	local i = 0
	local function nextPage()
		i += 1
		if i > #pages then
			after()
			return
		end
		onward = nextPage
		offerChoices({
			{
				text = if i < #pages then "Go on" else "I understand",
				kind = "quiet",
				act = advance,
			},
		})
		say(pages[i])
	end
	nextPage()
end

-- Quests -----------------------------------------------------------------------------------------------------

local function snapshot(): any
	local q = State.current and State.current.quests
	return if type(q) == "table" then q else { active = {}, ready = {}, done = {}, offered = {} }
end

local function find(state: string, category: string): { Quests.QuestDef }
	local out = {}
	for _, e in snapshot()[state] or {} do
		local id = if type(e) == "table" then e.id else e
		local def = Quests.ById[id]
		if def and def.category == category then
			table.insert(out, def)
		end
	end
	table.sort(out, function(a: Quests.QuestDef, b: Quests.QuestDef): boolean
		return a.order < b.order
	end)
	return out
end

local function claim(def: Quests.QuestDef, after: () -> ())
	waitingFor = def.id
	afterClaim = after
	Net.fire("QuestAction", "claim", def.id)
	task.delay(ANSWER_SECONDS, function()
		if waitingFor == def.id then
			waitingFor = nil
			afterClaim = nil
			after()
		end
	end)
end

local accepted: { [string]: boolean } = {} -- accepted in this talk, the snapshot may not know yet
local menu: () -> ()
local story: () -> ()

local function rewardButton(def: Quests.QuestDef): string
	return "Accept: " .. table.concat(QuestLogic.rewardLines(def.rewards), ", ")
end

local function handIn(def: Quests.QuestDef, pages: { string }, after: () -> ())
	-- the last page stays up while the reward is taken
	local last = pages[#pages]
	local before = table.clone(pages)
	table.remove(before)
	local function reward()
		onward = nil
		offerChoices({
			{
				text = rewardButton(def),
				kind = "confirm",
				act = function()
					if waitingFor == nil then
						claim(def, after)
					end
				end,
			},
		})
		say(last)
	end
	if #before > 0 then
		tell(before, reward)
	else
		reward()
	end
end

local function offer(def: Quests.QuestDef)
	onward = nil
	offerChoices({
		{
			text = "I'll see to it",
			kind = "confirm",
			act = function()
				accepted[def.id] = true
				Net.fire("QuestAction", "accept", def.id)
				menu()
			end,
		},
		{
			text = "Another time",
			kind = "quiet",
			act = function()
				menu()
			end,
		},
	})
	say(def.story)
end

local function tip()
	if #tipOrder == 0 then
		for i = 1, #Dialogue.Tips do
			table.insert(tipOrder, rng:NextInteger(1, #tipOrder + 1), i)
		end
	end
	local i = table.remove(tipOrder) or 1
	onward = menu
	offerChoices({
		{ text = "Another?", kind = "quiet", act = tip },
		{ text = "Thank you", kind = "quiet", act = menu },
	})
	say(Dialogue.Tips[i])
end

function menu()
	onward = nil
	local list: { Choice } = {}
	for _, def in find("ready", "biome") do
		table.insert(list, {
			text = `It is done: {def.title}`,
			kind = "confirm",
			act = function()
				handIn(def, { Dialogue.BiomeDone }, menu)
			end,
		})
	end
	for _, def in find("offered", "biome") do
		if not accepted[def.id] then
			table.insert(list, {
				text = `A request: {def.title}`,
				kind = "primary",
				act = function()
					offer(def)
				end,
			})
		end
	end
	local current = find("active", "main")[1]
	local lines = current and Dialogue.Story[current.id]
	if current and lines then
		table.insert(list, {
			text = "Tell me again",
			kind = "quiet",
			act = function()
				tell(lines.intro, menu)
			end,
		})
	end
	table.insert(list, { text = "Do you have any advice?", kind = "quiet", act = tip })
	table.insert(list, {
		text = "Farewell",
		kind = "quiet",
		act = function()
			window.close()
		end,
	})
	offerChoices(list)
	local final = Quests.Main[#Quests.Main]
	local text: string
	if #find("offered", "biome") > 0 and rng:NextNumber() < 0.5 then
		text = Dialogue.Offer
	elseif lines then
		text = lines.waiting
	elseif table.find(snapshot().done or {}, final.id) then
		text = Dialogue.Epilogue[rng:NextInteger(1, #Dialogue.Epilogue)]
	else
		text = Dialogue.Greetings[rng:NextInteger(1, #Dialogue.Greetings)]
	end
	say(text)
end

-- A finished story step comes first, then what follows from it, then the open choices.
function story()
	local ready = find("ready", "main")[1]
	local lines = ready and Dialogue.Story[ready.id]
	if ready and lines then
		handIn(ready, lines.done, function()
			local nextStep = find("active", "main")[1] or find("ready", "main")[1]
			local words = nextStep and nextStep.id ~= ready.id and Dialogue.Story[nextStep.id]
			if words then
				tell(words.intro, story)
			else
				story()
			end
		end)
	else
		menu()
	end
end

-- Window -----------------------------------------------------------------------------------------------------

local function begin()
	waitingFor = nil
	afterClaim = nil
	table.clear(accepted)
	Net.fire("QuestAction", "talk", "guide")
	local first = find("active", "main")[1]
	if first and first.id == FIRST then
		tell(Dialogue.Story[FIRST].intro, story) -- the very first words; the greeting reaches the server meanwhile
	else
		story()
	end
end

local function build()
	window = UiKit.window("GuideDialogue", Dialogue.GuideName, Vector2.new(720, UiKit.tap(420, 464)), begin)
	-- Low, so the elder stays in view; a phone has no room for that.
	window.root.Position = UDim2.fromScale(0.5, if UiScale.compact() then 0.5 else 0.64)
	local body = window.body
	local under = UiKit.text(body, Dialogue.GuideTitle, {
		size = 14,
		color = UiKit.Color.dim,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	under.Position = UDim2.fromOffset(0, if UiScale.compact() then 2 else -8)
	under.Size = UDim2.new(1, 0, 0, 20)
	local page = Instance.new("TextButton") -- the whole speech area turns the page
	page.Name = "Speech"
	page.Text = ""
	page.AutoButtonColor = false
	page.Selectable = false
	page:SetAttribute("Sfx", "none")
	page.BackgroundColor3 = UiKit.Color.bark
	page.BackgroundTransparency = 0.35
	page.Position = UDim2.fromOffset(0, UiKit.tap(16, 26))
	page.Size = UDim2.new(1, 0, 0, UiKit.tap(150, 136))
	UiKit.corner(page, 8)
	page.Activated:Connect(advance)
	page.Parent = body
	speech = UiKit.text(page, "", { size = 19 })
	speech.RichText = true
	speech.AutomaticSize = Enum.AutomaticSize.None
	speech.TextYAlignment = Enum.TextYAlignment.Top
	speech.Position = UDim2.fromOffset(20, 14)
	speech.Size = UDim2.new(1, -40, 1, -26)
	speech.LineHeight = 1.1
	turn = UiKit.text(page, "▼", { size = 18, color = UiKit.Color.gold, wrap = false })
	turn.AnchorPoint = Vector2.new(1, 1)
	turn.Position = UDim2.new(1, -10, 1, -6)
	turn.Size = UDim2.fromOffset(20, 20)
	turn.Visible = false
	choices =
		UiKit.scroll(body, UDim2.new(1, 0, 1, -UiKit.tap(178, 168)), UDim2.fromOffset(0, UiKit.tap(178, 168)))
	UiKit.list(choices, 7)
	UiKit.pad(choices, 3)
end

function GuideDialogue.init()
	build()
end

function GuideDialogue.start()
	Menus.registerPanel("guide", function(station: BasePart)
		window.open()
		-- walking away ends the talk
		task.spawn(function()
			while window.isOpen() do
				task.wait(0.4)
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local reach = (tonumber(station:GetAttribute("Reach")) or Hub.StationReach) + 5
				local d = root and (root.Position - station.Position) * Vector3.new(1, 0, 1)
				if not d or d.Magnitude > reach then
					window.close()
				end
			end
		end)
	end)
	State.Changed:Connect(function()
		local id = waitingFor
		if id and table.find(snapshot().done or {}, id) then
			waitingFor = nil
			local go = afterClaim
			afterClaim = nil
			if go and window.isOpen() then
				go()
			end
		end
	end)
	UiKit.WindowChanged.Event:Connect(function(name: string, open: boolean)
		if name == "GuideDialogue" and not open then
			talk += 1 -- stop typing
			typing = false
			onward = nil
			waitingFor = nil
			afterClaim = nil
		end
	end)
end

return GuideDialogue
