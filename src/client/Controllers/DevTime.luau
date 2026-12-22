--!strict
-- Test tool (dan 2026-12-22): a button beside the settings gear, or the N key, that swaps day and night.
-- "Auto" lets the normal clock run. Shown only where the server allows dev commands (Studio and the DEV place).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local State = require(script.Parent.State)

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

local function button(parent: Instance, width: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(width, 44)
	b.BackgroundColor3 = Color3.fromRGB(22, 18, 40)
	b.BackgroundTransparency = 0.2
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = Color3.fromRGB(235, 228, 255)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function DevTime.start()
	while not (State.current.player and State.current.player.dev) do
		task.wait(1)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "DevTime"
	gui.ResetOnSpawn = false
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -70, 0, 16)
	bar.Size = UDim2.fromOffset(0, 44)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.BackgroundTransparency = 1
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 6)
	list.Parent = bar
	bar.Parent = gui
	local auto = button(bar, 60, function()
		Net.fire("DevCommand", "phase", AUTO)
	end)
	auto.Text = "Auto"
	local toggle = button(bar, 150, swap)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	UserInputService.InputBegan:Connect(function(input, handled)
		if input.KeyCode == KEY and not handled then
			swap()
		end
	end)
	while true do
		local dark = isDark()
		toggle.Text = if dark then "☀ Switch to day [N]" else "🌙 Switch to night [N]"
		auto.TextTransparency = if workspace:GetAttribute("ForcePhase") then 0 else 0.5
		task.wait(0.2)
	end
end

return DevTime
