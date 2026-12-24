--!strict
-- Settings window (dock button): sound, interface size, mouse speed, calmer effects, and a list of the controls.
-- Volumes drive two SoundGroups in SoundService ("Music", "SFX") that every sound we play goes through. Values
-- are saved with the player's data (SaveSettings; ranges in Config/Player). Other controllers read the
-- LocalPlayer attributes "ReducedEffects" and "ReducedShake".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.Player)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local Settings = {}

local groups: { [string]: SoundGroup } = {}
local values: { [string]: any } = {
	music = 0.6,
	sfx = 0.8,
	uiScale = 1,
	cameraSensitivity = 1,
	reducedEffects = false,
	reducedShake = false,
}
local touched: { [string]: boolean } = {} -- changed here since joining: the server's copy no longer wins
local painters: { [string]: (any) -> () } = {}
local window: UiKit.Window? = nil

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

local function apply(key: string, v: any)
	values[key] = v
	if key == "music" or key == "sfx" then
		local g = if key == "music" then groups.Music else groups.SFX
		if g then
			-- a little curve so the low end of the slider is usable
			g.Volume = v ^ 1.5 * 1.25
		end
	elseif key == "uiScale" then
		UiScale.setUser(v)
	elseif key == "cameraSensitivity" then
		UserInputService.MouseDeltaSensitivity = v
	elseif key == "reducedEffects" then
		player:SetAttribute("ReducedEffects", v)
	elseif key == "reducedShake" then
		player:SetAttribute("ReducedShake", v)
	end
	local paint = painters[key]
	if paint then
		paint(v)
	end
end

function Settings.get(key: string): any
	return values[key]
end

-- Saving waits a moment, so a series of small steps is sent once.
local saveToken: { [string]: number } = {}
local function save(key: string)
	local token = (saveToken[key] or 0) + 1
	saveToken[key] = token
	task.delay(0.6, function()
		if saveToken[key] == token then
			Net.fire("SaveSettings", key, values[key])
		end
	end)
end

local function set(key: string, v: any)
	touched[key] = true
	apply(key, v)
end

-- Rows ----------------------------------------------------------------------------------------------------------

local function row(parent: Instance, order: number, title: string, note: string?): Frame
	local f = UiKit.panel(parent, UDim2.new(1, -10, 0, if note then UiKit.tap(58, 66) else UiKit.tap(48, 64)))
	f.LayoutOrder = order
	local name = UiKit.text(f, title, { size = 16, bold = true, wrap = false })
	name.Position = UDim2.fromOffset(16, if note then 8 else UiKit.tap(13, 21))
	name.Size = UDim2.new(0.42, -16, 0, 22)
	if note then
		local n = UiKit.text(f, note, { size = 13, color = UiKit.Color.dim, wrap = false })
		n.Position = UDim2.fromOffset(16, 31)
		n.Size = UDim2.new(0.6, 0, 0, 18)
	end
	return f
end

local STEP = UiKit.tap(32) -- the size of − and +

-- A slider with − and + at its ends (they work with a gamepad too). show(v) writes the value.
local function slider(
	parent: Instance,
	order: number,
	title: string,
	key: string,
	least: number,
	most: number,
	live: boolean
)
	local f = row(parent, order, title)
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.Selectable = false
	track:SetAttribute("Sfx", "none")
	track.BackgroundColor3 = Color3.fromRGB(16, 12, 14)
	track.BorderSizePixel = 0
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(0.42, STEP + 12, 0.5, 0)
	track.Size = UDim2.new(0.58, -102 - STEP * 2, 0, UiKit.tap(12, 14))
	UiKit.corner(track, 6)
	UiKit.stroke(track, UiKit.Color.line, 1)
	track.Parent = f
	-- a taller invisible area around the thin track, for thumbs
	local grab = Instance.new("TextButton")
	grab.Text = ""
	grab.BackgroundTransparency = 1
	grab.Selectable = false
	grab:SetAttribute("Sfx", "none")
	grab.AnchorPoint = Vector2.new(0.5, 0.5)
	grab.Position = UDim2.fromScale(0.5, 0.5)
	grab.Size = UDim2.new(1, 20, 0, UiKit.tap(42, 60))
	grab.ZIndex = 3
	grab.Parent = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = UiKit.Color.moss
	fill.BorderSizePixel = 0
	UiKit.corner(fill, 6)
	UiKit.shade(fill, 0.75)
	fill.Parent = track
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = UiKit.Color.gold
	knob.BorderSizePixel = 0
	knob.Rotation = 45
	knob.Size = UDim2.fromOffset(UiKit.tap(17, 26), UiKit.tap(17, 26))
	knob.ZIndex = 2
	UiKit.stroke(knob, UiKit.Color.ink, 2)
	knob.Parent = track
	local shown =
		UiKit.text(f, "", { size = 15, bold = true, align = Enum.TextXAlignment.Right, wrap = false })
	shown.AnchorPoint = Vector2.new(1, 0.5)
	shown.Position = UDim2.new(1, -14, 0.5, 0)
	shown.Size = UDim2.fromOffset(50, 22)

	local preview: number? = nil -- where the knob is while dragging a value that applies only on release
	local function paint(v: number)
		local a = math.clamp((v - least) / (most - least), 0, 1)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		shown.Text = `{math.floor(v * 100 + 0.5)}%`
	end
	painters[key] = paint
	paint(values[key])

	local function round(v: number): number
		return math.clamp(math.floor(v * 20 + 0.5) / 20, least, most)
	end
	local function stepBy(d: number)
		set(key, round(values[key] + d))
		save(key)
	end
	local minus = UiKit.button(f, "−", function()
		stepBy(-0.05)
	end, "quiet")
	minus.AnchorPoint = Vector2.new(0, 0.5)
	minus.Position = UDim2.fromScale(0.42, 0.5)
	minus.Size = UDim2.fromOffset(STEP, STEP)
	local plus = UiKit.button(f, "+", function()
		stepBy(0.05)
	end, "quiet")
	plus.AnchorPoint = Vector2.new(1, 0.5)
	plus.Position = UDim2.new(1, -78, 0.5, 0)
	plus.Size = UDim2.fromOffset(STEP, STEP)

	local dragging = false
	local function follow(x: number)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local v = round(least + (most - least) * a)
		if live then
			set(key, v)
		else
			preview = v -- the interface size would move the slider away from the finger while dragging
			paint(v)
		end
	end
	grab.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			follow(input.Position.X)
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
			follow(input.Position.X)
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
			if preview then
				set(key, preview)
				preview = nil
			end
			save(key)
		end
	end)
end

local function toggleRow(parent: Instance, order: number, title: string, note: string, key: string)
	local f = row(parent, order, title, note)
	local b = UiKit.button(f, "", function()
		set(key, not values[key])
		save(key)
	end, "quiet")
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -14, 0.5, 0)
	b.Size = UDim2.fromOffset(UiKit.tap(84, 96), UiKit.tap(36))
	local function paint(v: boolean)
		b.Text = if v then "On" else "Off"
		b.TextColor3 = if v then UiKit.Color.gold else UiKit.Color.dim
	end
	painters[key] = paint
	paint(values[key])
end

local CONTROLS: { { verb: any, text: string } } = {
	{ verb = "Attack", text = "Attack (hold for a heavy hit or a full draw)" },
	{ verb = "Signature", text = "Signature ability" },
	{ verb = "Dash", text = "Dash" },
	{ verb = "Sprint", text = "Sprint" },
	{ verb = "AimLock", text = "Lock the camera behind you" },
	{ verb = "Interact", text = "Talk, open, gather" },
	{ verb = "Inventory", text = "Bag" },
	{ verb = "Stats", text = "Stats" },
	{ verb = "Quests", text = "Quest log" },
	{ verb = "Map", text = "Map" },
	{ verb = "Party", text = "Party" },
}

local controlsBox: Frame? = nil
local function renderControls()
	local box = controlsBox
	if not box then
		return
	end
	UiKit.clear(box)
	local shown = 0
	for i, c in CONTROLS do
		local label = Input.label(c.verb)
		if label ~= "" then
			shown += 1
			local line = Instance.new("Frame")
			line.BackgroundTransparency = 1
			line.LayoutOrder = i
			line.Size = UDim2.new(1, 0, 0, 24)
			local key = UiKit.text(line, label, {
				size = 14,
				bold = true,
				color = UiKit.Color.gold,
				align = Enum.TextXAlignment.Center,
				wrap = false,
			})
			key.Size = UDim2.fromOffset(60, 22)
			key.BackgroundTransparency = 0
			key.BackgroundColor3 = UiKit.Color.ink
			UiKit.corner(key, 5)
			local text = UiKit.text(line, c.text, { size = 14, wrap = false })
			text.Position = UDim2.fromOffset(74, 0)
			text.Size = UDim2.new(1, -74, 0, 22)
			line.Parent = box
		end
	end
	if shown == 0 then
		UiKit.text(
			box,
			"Move with the left thumb and look around with the right. The round buttons on the right fight, dash and"
				.. " switch sprinting on and off. Hold the big one for a heavy hit or a full draw. Tap the prompts"
				.. " to talk, open and gather.",
			{ size = 14 }
		)
	end
end

local function build(): UiKit.Window
	local w = UiKit.window("Settings", "Settings", Vector2.new(UiKit.tap(600, 780), 560), renderControls)
	local list = UiKit.scroll(w.body, UDim2.fromScale(1, 1))
	UiKit.list(list, 8)
	local function heading(order: number, text: string)
		UiKit.text(list, text, { size = 20, title = true, order = order })
	end
	heading(1, "Sound")
	slider(list, 2, "Music", "music", 0, 1, true)
	slider(list, 3, "Sound effects", "sfx", 0, 1, true)
	heading(4, "Comfort")
	slider(list, 5, "Interface size", "uiScale", 0.8, 1.3, false)
	if UserInputService.MouseEnabled then
		slider(list, 6, "Mouse look speed", "cameraSensitivity", 0.2, 3, true)
	end
	toggleRow(list, 7, "Calmer effects", "Fewer sparks and particles.", "reducedEffects")
	toggleRow(list, 8, "Less screen shake", "The camera stays still when things hit hard.", "reducedShake")
	heading(9, "Controls")
	local box = UiKit.panel(list, UDim2.new(1, -10, 0, 0))
	box.LayoutOrder = 10
	box.AutomaticSize = Enum.AutomaticSize.Y
	UiKit.pad(box, 14)
	UiKit.list(box, 4)
	controlsBox = box
	return w
end

function Settings.toggle()
	local w = window or build()
	window = w
	w.toggle()
end

function Settings.init()
	groups.Music = group("Music")
	groups.SFX = group("SFX")
	apply("music", values.music)
	apply("sfx", values.sfx)
end

function Settings.start()
	local function fromState(snap: any)
		local s = snap and snap.player and snap.player.settings
		if type(s) ~= "table" then
			return
		end
		for key, current in values do
			local v = s[key]
			if type(v) == type(current) and v ~= current and not touched[key] then
				local range = PlayerConfig.SettingRanges[key]
				apply(key, if range then math.clamp(v, range[1], range[2]) else v)
			end
		end
	end
	fromState(State.current)
	State.Changed:Connect(fromState)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(renderControls)
end

return Settings
