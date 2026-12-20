--!strict
-- Settings panel (gear button, top right): Music and Sound effects volume. Volumes drive two SoundGroups
-- in SoundService ("Music", "SFX") that every sound we play is routed through, and are saved in the
-- player's data (settings.music / settings.sfx) via the SaveSettings remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local State = require(script.Parent.State)

local player = Players.LocalPlayer :: Player

local BG = Color3.fromRGB(22, 18, 40)
local PANEL = Color3.fromRGB(34, 28, 60)
local ACCENT = Color3.fromRGB(160, 120, 255)
local TEXT = Color3.fromRGB(235, 228, 255)
local DIM = Color3.fromRGB(150, 140, 180)

local Settings = {}

local groups: { [string]: SoundGroup } = {}
local values: { [string]: number } = { music = 0.6, sfx = 0.8 }
local touched: { [string]: boolean } = {}
local sliders: { [string]: (number) -> () } = {}

local function group(name: string): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local ng = Instance.new("SoundGroup")
	ng.Name = name
	ng.Parent = SoundService
	return ng
end

-- The SoundGroup a sound should play through: "Music" or "SFX".
function Settings.group(name: string): SoundGroup
	return groups[name] or group(name)
end

local function apply(key: string, v: number)
	values[key] = v
	local g = if key == "music" then groups.Music else groups.SFX
	if g then
		-- a little curve so the low end of the slider is usable
		g.Volume = v ^ 1.5 * 1.25
	end
	local s = sliders[key]
	if s then
		s(v)
	end
end

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function slider(parent: Instance, y: number, title: string, key: string)
	local name = label(parent, title, 16, TEXT)
	name.Position = UDim2.fromOffset(20, y)
	name.Size = UDim2.fromOffset(160, 24)
	local pct = label(parent, "", 15, DIM)
	pct.TextXAlignment = Enum.TextXAlignment.Right
	pct.Position = UDim2.new(1, -70, 0, y)
	pct.Size = UDim2.fromOffset(50, 24)

	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track:SetAttribute("Sfx", "none")
	track.BackgroundColor3 = BG
	track.Position = UDim2.fromOffset(20, y + 32)
	track.Size = UDim2.new(1, -40, 0, 10)
	corner(track, 5)
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0.5, 1)
	corner(fill, 5)
	fill.Parent = track
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = TEXT
	knob.Size = UDim2.fromOffset(20, 20)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	corner(knob, 10)
	knob.Parent = track

	sliders[key] = function(v: number)
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		pct.Text = `{math.floor(v * 100 + 0.5)}%`
	end
	sliders[key](values[key])

	local dragging = false
	local function setFromX(x: number)
		local v = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		touched[key] = true
		apply(key, math.floor(v * 100 + 0.5) / 100)
	end
	track.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragging = false
			Net.fire("SaveSettings", key, values[key])
		end
	end)
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsGui"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")

	local gear = Instance.new("TextButton")
	gear.Name = "SettingsButton"
	gear.AnchorPoint = Vector2.new(1, 0)
	gear.Position = UDim2.new(1, -16, 0, 16)
	gear.Size = UDim2.fromOffset(44, 44)
	gear.BackgroundColor3 = PANEL
	gear.BackgroundTransparency = 0.15
	gear.Text = "⚙"
	gear.TextSize = 26
	gear.TextColor3 = TEXT
	gear.Font = Enum.Font.GothamBold
	gear:SetAttribute("Sfx", "open")
	corner(gear, 22)
	gear.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Settings"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -16, 0, 70)
	panel.Size = UDim2.fromOffset(340, 190)
	panel.BackgroundColor3 = PANEL
	panel.Visible = false
	corner(panel, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = ACCENT
	stroke.Transparency = 0.5
	stroke.Thickness = 1.5
	stroke.Parent = panel
	panel.Parent = gui

	local title = label(panel, "Settings", 20, TEXT)
	title.Position = UDim2.fromOffset(20, 14)
	title.Size = UDim2.fromOffset(200, 28)
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 12)
	close.Size = UDim2.fromOffset(30, 30)
	close.BackgroundColor3 = BG
	close.Text = "X"
	close.TextSize = 16
	close.TextColor3 = DIM
	close.Font = Enum.Font.GothamBold
	close:SetAttribute("Sfx", "close")
	corner(close, 8)
	close.Parent = panel

	slider(panel, 56, "Music", "music")
	slider(panel, 120, "Sound effects", "sfx")

	gear.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
end

function Settings.init()
	groups.Music = group("Music")
	groups.SFX = group("SFX")
	apply("music", values.music)
	apply("sfx", values.sfx)
end

function Settings.start()
	build()
	local function fromState(snap: any)
		local s = snap and snap.player and snap.player.settings
		if type(s) ~= "table" then
			return
		end
		for _, key in { "music", "sfx" } do
			local v = s[key]
			if type(v) == "number" and not touched[key] then
				apply(key, math.clamp(v, 0, 1))
			end
		end
	end
	fromState(State.current)
	State.Changed:Connect(fromState)
end

return Settings
