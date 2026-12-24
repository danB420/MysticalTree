--!strict
-- The dark breath between two places (boss gate, hidden cave). A forgotten fade always lifts by itself.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local FADE = 0.4
local LONGEST = 11 -- seconds; a teleport that never answers must not leave the screen dark
local DARK = Color3.fromRGB(12, 9, 18)

local ScreenFade = {}

local cover: Frame? = nil
local turn = 0

local function build(): Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = "ScreenFade"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- also beside a phone's camera notch
	gui.DisplayOrder = 90
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	cover = f
	return f
end

function ScreenFade.set(dark: boolean)
	local f = cover or build()
	turn += 1
	local mine = turn
	TweenService:Create(f, TweenInfo.new(FADE), { BackgroundTransparency = if dark then 0 else 1 }):Play()
	if dark then
		task.delay(LONGEST, function()
			if turn == mine then
				ScreenFade.set(false)
			end
		end)
	end
end

return ScreenFade
