--!strict
-- First-hour guidance on screen: one short line at a time, small dots for the way still ahead, and a button to walk
-- on alone (the gifts come either way). The steps are decided on the server (Systems/Tutorial); this shows the
-- current one and points the fireflies (GuideArrow) at its goal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Dialogue = require(Shared.Content.Dialogue)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local GuideArrow = require(script.Parent.GuideArrow)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

-- phones: in the free row under Roblox's own buttons, beside the player's level
local COMPACT = UiScale.compact()
local WIDTH = if COMPACT then 430 else 520
local TOP = if COMPACT then 8 else 150
local DONE_SECONDS = 5

local TutorialHud = {}

local CONTROLS: { [string]: { [string]: string } } = {
	keys = { attack = "Left-click", signature = "E", interact = "F", bag = "B", dash = "Ctrl" },
	pad = { attack = "R2", signature = "Y", interact = "X", bag = "D-pad up", dash = "B" },
	touch = {
		attack = "Tap the attack button",
		signature = "the button beside it",
		interact = "the prompt",
		bag = "the bag button",
		dash = "the dash button",
	},
}

-- Puts the player's own controls into a line of text ({attack}, {signature}, {interact}, {bag}, {dash}); rich text.
function TutorialHud.controls(text: string): string
	local input = UserInputService.PreferredInput
	local set = if input == Enum.PreferredInput.Touch
		then CONTROLS.touch
		elseif input == Enum.PreferredInput.Gamepad then CONTROLS.pad
		else CONTROLS.keys
	return (text:gsub("{(%w+)}", function(key: string): string
		return `<b>{set[key] or key}</b>`
	end))
end

local STEP: { [string]: Dialogue.Step } = {}
for _, s in Dialogue.Tutorial do
	STEP[s.id] = s
end

local gui: ScreenGui
local box: Frame
local label: TextLabel
local dots: Frame
local skip: TextButton
local scale: UIScale
local current = "" -- step id on screen
local wasGuiding = false

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "TutorialHud" -- listed in UiScale
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	box = Instance.new("Frame")
	box.Name = "Guidance"
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, TOP)
	box.Size = UDim2.fromOffset(WIDTH, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = UiKit.Color.ink
	box.BackgroundTransparency = 0.18
	box.Visible = false
	UiKit.corner(box, 8)
	UiKit.stroke(box, UiKit.Color.line, 1.5)
	scale = Instance.new("UIScale")
	scale.Parent = box
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 18), UDim.new(0, 12)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = box
	label = UiKit.text(box, "", { size = 17 })
	label.RichText = true
	label.Size = UDim2.new(1, -96, 0, 24)
	dots = Instance.new("Frame")
	dots.BackgroundTransparency = 1
	dots.AnchorPoint = Vector2.new(1, 0)
	dots.Position = UDim2.new(1, 0, 0, if COMPACT then 52 else 36)
	dots.Size = UDim2.fromOffset(84, 8)
	local row = UiKit.list(dots, 3, true)
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dots.Parent = box
	skip = UiKit.button(box, "Skip", function()
		Net.fire("QuestAction", "skipTutorial")
	end, "quiet")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.fromScale(1, 0)
	skip.Size = UDim2.fromOffset(84, if COMPACT then 46 else 28)
	skip.TextSize = 16
	box.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function drawDots(index: number, count: number)
	UiKit.clear(dots)
	for i = 1, count do
		local d = Instance.new("Frame")
		d.Size = UDim2.fromOffset(4, 4)
		d.LayoutOrder = i
		d.BorderSizePixel = 0
		d.BackgroundColor3 = if i <= index then UiKit.Color.gold else UiKit.Color.line
		d.BackgroundTransparency = if i <= index then 0 else 0.4
		UiKit.corner(d, 2)
		d.Parent = dots
	end
end

local function pop()
	box.Visible = true
	scale.Scale = 0.92
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function show(view: any, newcomer: boolean)
	local id = if type(view) == "table" then tostring(view.id) else ""
	if id == current then
		return
	end
	local step = STEP[id] or Dialogue.Hints[id]
	local finished = wasGuiding and id == "" and not newcomer
	current = id
	wasGuiding = step ~= nil and view.hint ~= true
	if step then
		GuideArrow.setTutorial(step.guide)
		label.Text = TutorialHud.controls(step.line)
		skip.Visible = true
		skip.Text = if view.hint then "Got it" else "Skip"
		drawDots(tonumber(view.index) or 0, tonumber(view.count) or 0)
		pop()
		Fx.sound("ready")
	else
		GuideArrow.setTutorial(nil)
		if finished then
			label.Text = Dialogue.TutorialDone
			skip.Visible = false
			UiKit.clear(dots)
			pop()
			Fx.sound("safe_zone")
			task.delay(DONE_SECONDS, function()
				if current == "" then
					box.Visible = false
				end
			end)
		else
			box.Visible = false
		end
	end
end

function TutorialHud.start()
	build()
	if COMPACT then
		-- on a phone the boss's health takes the same row
		task.spawn(function()
			local bossGui = player:WaitForChild("PlayerGui"):WaitForChild("BossHud")
			local function yield()
				gui.Enabled = not bossGui:FindFirstChild("Boss")
			end
			bossGui.ChildAdded:Connect(yield)
			bossGui.ChildRemoved:Connect(yield)
			yield()
		end)
	end
	local function fromState(snap: any)
		local quests = snap and snap.quests
		if quests then
			-- no class yet: the guidance waits for that choice (also after starting over halfway through it)
			show(quests.tutorial, not (snap.player and snap.player.class))
		end
	end
	fromState(State.current)
	State.Changed:Connect(fromState)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		local step = STEP[current] or Dialogue.Hints[current]
		if step then
			label.Text = TutorialHud.controls(step.line)
		end
	end)
end

return TutorialHud
