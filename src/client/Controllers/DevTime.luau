--!strict
-- Test tools: a small folded tag at the lower right, only where the server allows dev commands (Studio and the
-- DEV place). Level, class, gifts, finishing hatches, day/night (also on the N key), and starting over as a new
-- player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local DeathScreen = require(script.Parent.DeathScreen)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local KEY = Enum.KeyCode.N
local AUTO, DAY, NIGHT = 0, 1, 2 -- DevCommand "phase"

local DevTime = {}

local function isDark(): boolean
	local _, _, dark = DayCycle.now()
	return dark >= 0.5
end

local function swap()
	Net.fire("DevCommand", "phase", if isDark() then DAY else NIGHT)
end

local function command(name: string, n: number?): () -> ()
	return function()
		Net.fire("DevCommand", name, n)
	end
end

-- The whole save goes, so it takes a second, clearly worded press.
local function addStartOver(box: GuiObject, order: number): () -> ()
	local open = UiKit.button(box, "Start over", function() end, "danger")
	open.Name = "StartOver"
	open.LayoutOrder = order
	open.Size = UDim2.new(1, 0, 0, 32)
	open.TextSize = 15
	local ask = Instance.new("Frame")
	ask.Name = "ConfirmStartOver"
	ask.BackgroundTransparency = 1
	ask.LayoutOrder = order
	ask.Size = UDim2.fromScale(1, 0)
	ask.AutomaticSize = Enum.AutomaticSize.Y
	ask.Visible = false
	UiKit.list(ask, 8)
	UiKit.text(
		ask,
		"Delete all your progress and begin as a new player? Level, creatures, seeds, weapons, gold and quests are"
			.. " gone for good. Your settings stay.",
		{ size = 14, order = 1 }
	)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.LayoutOrder = 2
	row.Size = UDim2.new(1, 0, 0, 34)
	UiKit.list(row, 8, true)
	row.Parent = ask
	local function fold()
		open.Visible, ask.Visible = true, false
	end
	local yes = UiKit.button(row, "Delete and start over", function()
		fold()
		box.Visible = false
		UiKit.closeAll()
		DeathScreen.pass("A new story takes root", command("startOver"))
	end, "danger")
	yes.Name = "Yes"
	yes.LayoutOrder = 1
	yes.Size = UDim2.new(0.6, -4, 1, 0)
	yes.TextSize = 15
	local no = UiKit.button(row, "Keep it", fold, "quiet")
	no.LayoutOrder = 2
	no.Size = UDim2.new(0.4, -4, 1, 0)
	no.TextSize = 15
	open.Activated:Connect(function()
		open.Visible, ask.Visible = false, true
	end)
	ask.Parent = box
	return fold
end

local function build(gui: ScreenGui): TextButton
	local tag = UiKit.button(gui, "Test tools", function() end, "quiet")
	tag.AnchorPoint = Vector2.new(1, 1)
	tag.Size = UDim2.fromOffset(104, 32)
	tag.TextSize = 15
	local box = UiKit.panel(gui, UDim2.fromOffset(330, 0))
	box.AnchorPoint = Vector2.new(1, 1)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.Visible = false
	UiKit.pad(box, 12)
	UiKit.list(box, 8)
	local function place()
		-- touch: the lower right belongs to the thumb buttons
		local y = if UiScale.touch() then 0.5 else 1
		tag.Position = UDim2.new(1, -12, y, -12)
		box.Position = UDim2.new(1, -12, y, -50)
		if UiScale.compact() then
			tag.Position = UDim2.new(1, -12, 0, 60)
			box.Position = UDim2.new(1, -130, 1, -6)
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	place()

	local order = 0
	local function group(title: string, entries: { { label: string, run: () -> () } })
		order += 1
		UiKit.text(box, title, { size = 14, bold = true, color = UiKit.Color.dim, order = order })
		order += 1
		local rows = math.ceil(#entries / 3)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Size = UDim2.new(1, 0, 0, rows * 38 - 6)
		UiKit.grid(holder, Vector2.new(98, 32), 6)
		for i, e in entries do
			local b = UiKit.button(holder, e.label, e.run, "quiet")
			b.TextSize = 15
			b.LayoutOrder = i
		end
		holder.Parent = box
	end
	local function level(by: number): () -> ()
		return function()
			local p = State.current.player
			if p then
				Net.fire("DevCommand", "level", p.level + by)
			end
		end
	end
	local function class(id: string): () -> ()
		return function()
			Net.fire("ChooseClass", id)
		end
	end
	group("Character", {
		{ label = "Level +1", run = level(1) },
		{ label = "Level +10", run = level(10) },
		{ label = "Reset points", run = command("resetStats") },
		{ label = "Warrior", run = class("Warrior") },
		{ label = "Mage", run = class("Mage") },
		{ label = "Ranger", run = class("Ranger") },
		{ label = "Summoner", run = class("Summoner") },
	})
	group("Try every weapon", {
		{ label = "Next", run = command("weaponStep", 1) },
		{ label = "Previous", run = command("weaponStep", -1) },
	})
	group("Gifts", {
		{ label = "1,000 gold", run = command("gold", 1000) },
		{ label = "20 apples", run = command("food", 20) },
		{ label = "Chest", run = command("chest") },
		{ label = "Soul Seed", run = command("seed") },
		{ label = "Finish hatch", run = command("finishHatch") },
		{ label = "Finish quest", run = command("quest") },
	})
	group("World", {
		{ label = "Day / night [N]", run = swap },
		{ label = "Clock runs", run = command("phase", AUTO) },
		{ label = "Know it all", run = command("discoverAll") },
		{ label = "To creature", run = command("tpCreature") },
	})
	order += 1
	UiKit.text(box, "New player", { size = 14, bold = true, color = UiKit.Color.dim, order = order })
	local fold = addStartOver(box, order + 1)
	tag.Activated:Connect(function()
		box.Visible = not box.Visible
		fold()
	end)
	return tag
end

function DevTime.start()
	while not (State.current.player and State.current.player.dev) do
		task.wait(1)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "DevTime"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 30
	build(gui)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	UserInputService.InputBegan:Connect(function(input, handled)
		if input.KeyCode == KEY and not handled then
			swap()
		end
	end)
end

return DevTime
