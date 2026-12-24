--!strict
-- The Guardian's fight on screen: F at the gate, the fade, a short look at the boss, its health bar with phase notches
-- and the state of its guard, the heart meter while it calls, and the end of the attempt. Fed by GameEvent "boss"
-- (Systems/Bosses) and by the attributes HP, Phase, Open, Heart, Enraged on the boss model.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Boss)
local Net = require(Shared.Net.Net)
local Announcer = require(script.Parent.Announcer)
local Fx = require(script.Parent.Fx)
local Menus = require(script.Parent.Menus)
local NoticeLane = require(script.Parent.NoticeLane)
local Quiet = require(script.Parent.Quiet)
local ScreenFade = require(script.Parent.ScreenFade)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player
local C = UiKit.Color
local CENTER = Enum.TextXAlignment.Center
local COMPACT = UiScale.compact() -- phones: the row under Roblox's own buttons, beside the player's level
local WIDTH = if COMPACT then 420 else 560
local BARK = Color3.fromRGB(150, 108, 70)
local OPEN = Color3.fromRGB(240, 178, 84)
local HEART = Color3.fromRGB(255, 206, 120)

local BossHud = {}

local gui: ScreenGui
local panel: Frame? = nil
local cleanup: { RBXScriptConnection } = {}
local looking = false -- the opening look at the boss
local current = 0 -- fight id
local quietTurn = 0 -- which fight the quiet belongs to
local leaveArmed = 0
local askedAt = 0

-- Text under the bar ---------------------------------------------------------------------------------------------

local line: TextLabel? = nil
local lineTurn = 0
local function say(text: string, color: Color3, seconds: number)
	local l = line
	if not l then
		return
	end
	lineTurn += 1
	local mine = lineTurn
	l.Text = text
	l.TextColor3 = color
	l.TextTransparency = 1
	TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0.45 })
		:Play()
	task.delay(seconds, function()
		if mine == lineTurn and l.Parent then
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
		end
	end)
end

-- Bar ------------------------------------------------------------------------------------------------------------

local function hide()
	for _, c in cleanup do
		c:Disconnect()
	end
	table.clear(cleanup)
	local p = panel
	panel = nil
	line = nil
	if p then
		p:Destroy()
	end
end

local function leaveButton(parent: Frame)
	local b = UiKit.button(parent, "Leave", function() end, "quiet")
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.fromScale(1, 0)
	b.Size = UDim2.fromOffset(84, 24)
	if COMPACT then -- a finger needs more height: under the end of the bar
		b.Position = UDim2.new(1, 0, 0, 54)
		b.Size = UDim2.fromOffset(92, 48)
	end
	b.TextSize = 14
	b.Selectable = false -- a gamepad reaches it through the menu only on purpose
	b.Activated:Connect(function()
		if os.clock() - leaveArmed < 3 then
			leaveArmed = 0
			Net.fire("BossAction", "leave")
		else
			leaveArmed = os.clock()
			b.Text = "Sure?"
			task.delay(3, function()
				if b.Parent then
					b.Text = "Leave"
				end
			end)
		end
	end)
end

local function show(ev: any)
	hide()
	local holder = Instance.new("Frame")
	holder.Name = "Boss"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(WIDTH, 92)
	holder.Parent = gui
	panel = holder
	NoticeLane.add(holder, NoticeLane.Guide, function()
		return 110 -- with the guardian's words under the bar
	end, function(aside)
		holder.Visible = not aside
	end)

	local name = UiKit.text(
		holder,
		tostring(ev.name or "Guardian"),
		{ size = 21, title = true, align = CENTER, wrap = false }
	)
	name.Size = UDim2.new(1, 0, 0, 24)
	name.TextStrokeColor3 = C.ink
	name.TextStrokeTransparency = 0.35
	leaveButton(holder)

	local bar, set = UiKit.bar(holder, UDim2.fromOffset(WIDTH, 22), BARK)
	bar.Position = UDim2.fromOffset(0, 27)
	for _, share in if type(ev.phases) == "table" then ev.phases else {} do
		if type(share) == "number" then
			local notch = Instance.new("Frame")
			notch.AnchorPoint = Vector2.new(0.5, 0.5)
			notch.Position = UDim2.fromScale(share, 0.5)
			notch.Size = UDim2.fromOffset(9, 9)
			notch.Rotation = 45
			notch.BackgroundColor3 = C.gold
			notch.BorderSizePixel = 0
			notch.ZIndex = 6
			UiKit.stroke(notch, C.ink, 1.5)
			notch.Parent = bar
		end
	end
	local guard = UiKit.text(holder, "", { size = 14, bold = true, align = CENTER, wrap = false })
	guard.Position = UDim2.fromOffset(0, 50)
	guard.Size = UDim2.new(1, 0, 0, 18)
	guard.TextStrokeColor3 = C.ink
	guard.TextStrokeTransparency = 0.4
	local heart, setHeart = UiKit.bar(holder, UDim2.fromOffset(260, 14), HEART)
	heart.AnchorPoint = Vector2.new(0.5, 0)
	heart.Position = UDim2.new(0.5, 0, 0, 70)
	heart.Visible = false
	local l = UiKit.text(holder, "", { size = 19, title = true, align = CENTER, wrap = false })
	l.Position = UDim2.fromOffset(0, 88)
	l.Size = UDim2.new(1, 0, 0, 24)
	l.TextTransparency = 1
	l.TextStrokeColor3 = C.ink
	line = l

	local model = ev.model
	if typeof(model) ~= "Instance" then
		-- it hasn't streamed in yet: look for it for a moment
		task.spawn(function()
			local untilT = os.clock() + 8
			while panel == holder and os.clock() < untilT do
				task.wait(0.25)
				for _, m in CollectionService:GetTagged("Creature") do
					if m:GetAttribute("Boss") == ev.id and m:GetAttribute("FightId") == ev.fight then
						ev.model = m
						show(ev)
						return
					end
				end
			end
		end)
		set(1, "")
		return
	end
	local m = model :: Instance
	local function health()
		local hp = tonumber(m:GetAttribute("HP")) or 0
		local max = math.max(1, tonumber(m:GetAttribute("MaxHP")) or 1)
		set(hp / max, `{math.ceil(hp / max * 100)}%`)
	end
	local function state()
		local calling = type(m:GetAttribute("Heart")) == "number" or m:GetAttribute("Attack") == "call"
		if m:GetAttribute("Open") == true then
			guard.Text = if calling
				then "Its heart is exposed. Strike it!"
				else "Its guard is down. Strike now!"
			guard.TextColor3 = OPEN
		elseif m:GetAttribute("Enraged") == true then
			guard.Text = "Restless: its blows grow heavier"
			guard.TextColor3 = Color3.fromRGB(236, 128, 104)
		else
			guard.Text = "Thick bark softens your hits"
			guard.TextColor3 = C.dim
		end
	end
	local function heartMeter()
		local share = m:GetAttribute("Heart")
		heart.Visible = type(share) == "number"
		if type(share) == "number" then
			setHeart(share, "")
		end
		state()
	end
	for attribute, fn in
		{ HP = health, Open = state, Enraged = state, Attack = state, Heart = heartMeter } :: { [string]: () -> () }
	do
		table.insert(cleanup, m:GetAttributeChangedSignal(attribute):Connect(fn))
	end
	health()
	state()
end

-- The opening look ---------------------------------------------------------------------------------------------------

local function look(ev: any)
	local cam = Workspace.CurrentCamera
	local model = ev.model
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if
		not cam
		or typeof(model) ~= "Instance"
		or not model:IsA("Model")
		or not root
		or not root:IsA("BasePart")
		or typeof(ev.centre) ~= "Vector3"
	then
		return
	end
	looking = true
	local seconds = math.clamp((tonumber(ev.seconds) or 3) - 0.7, 1, 6)
	local before = cam.CameraType
	local boss = model:GetPivot().Position
	local out = (root.Position - boss) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 1 then out.Unit else -Vector3.xAxis
	local side = Vector3.new(-out.Z, 0, out.X)
	local floor = (ev.centre :: Vector3).Y
	local from = boss + out * 34 + side * 18
	from = Vector3.new(from.X, floor + 5, from.Z)
	local to = boss + out * 42 - side * 8
	to = Vector3.new(to.X, floor + 13, to.Z)
	local aim = Vector3.new(boss.X, floor + 21, boss.Z)
	local skip = false
	local input = UserInputService.InputBegan:Connect(function(i)
		if
			i.UserInputType == Enum.UserInputType.MouseButton1
			or i.UserInputType == Enum.UserInputType.Touch
			or i.UserInputType == Enum.UserInputType.Keyboard
			or i.UserInputType.Name:find("^Gamepad")
		then
			skip = true
		end
	end)
	cam.CameraType = Enum.CameraType.Scriptable
	local start = os.clock()
	while looking and not skip and model.Parent and char and char.Parent do
		local a = (os.clock() - start) / seconds
		if a >= 1 then
			break
		end
		local k = a * a * (3 - 2 * a)
		cam.CFrame = CFrame.lookAt(from:Lerp(to, k), aim)
		RunService.RenderStepped:Wait()
	end
	input:Disconnect()
	cam.CameraType = if before == Enum.CameraType.Scriptable then Enum.CameraType.Custom else before
	looking = false
	-- it is as tall as a tree: start from further back (the player can still zoom in)
	local least = player.CameraMinZoomDistance
	player.CameraMinZoomDistance = math.max(least, math.min(27, player.CameraMaxZoomDistance))
	task.wait(0.3)
	player.CameraMinZoomDistance = least
end

-- The stones and leaves round the court don't stop the camera, so it is kept inside: pulled in towards the player.
local COURT_VIEW = 63
local CLOSEST = 8 -- studs from the player, even with their back to the stones
local court: Vector3? = nil
local function keepInside()
	local cam = Workspace.CurrentCamera
	local mid = court
	local char = player.Character
	if not cam or not mid or not char or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local eye = cam.CFrame.Position
	local from = cam.Focus.Position
	local flat = Vector3.new(1, 0, 1)
	local a, b = (from - mid) * flat, (eye - mid) * flat
	local limit = COURT_VIEW
	if b.Magnitude <= limit or a.Magnitude > 120 then
		return
	end
	local far = math.max((eye - from).Magnitude, 0.1)
	-- where the line from the player to the camera leaves the circle
	local d = b - a
	local dd, ad = d:Dot(d), a:Dot(d)
	local t = (-ad + math.sqrt(math.max(0, ad * ad - dd * (a:Dot(a) - limit * limit)))) / math.max(dd, 1e-4)
	cam.CFrame = cam.CFrame.Rotation + from:Lerp(eye, math.clamp(math.max(t, CLOSEST / far), 0, 1))
end

-- Events ---------------------------------------------------------------------------------------------------------------

local function clock(seconds: number): string
	return `{seconds // 60}:{string.format("%02d", seconds % 60)}`
end

local function won(ev: any)
	local seconds = tonumber(ev.seconds) or 0
	Announcer.show({
		eyebrow = "The roots let go",
		title = `{ev.name or "The Guardian"} is free`,
		text = `The grove breathes again after {clock(seconds)}.`
			.. (if ev.record then " Your fastest yet." else ""),
		kind = "boss",
		seconds = 6,
		footer = if ev.first then "Your first victory here: a second gift lies in your bag" else nil,
	})
	if ev.inside ~= true then
		return
	end
	-- a quiet moment in the light, then home; whoever is ready can go at once
	local card = UiKit.panel(gui, UDim2.fromOffset(300, UiKit.tap(86, 106)), C.gold)
	panel = card
	NoticeLane.add(card, NoticeLane.Farewell, function()
		return card.Size.Y.Offset
	end)
	local text = UiKit.text(card, "", { size = 15, align = CENTER, wrap = false })
	text.Position = UDim2.fromOffset(0, 10)
	local go = UiKit.button(card, "Return to the gate", function()
		Net.fire("BossAction", "leave")
	end, "confirm")
	go.AnchorPoint = Vector2.new(0.5, 1)
	go.Position = UDim2.new(0.5, 0, 1, -10)
	go.Size = UDim2.fromOffset(200, UiKit.tap(34))
	task.spawn(function()
		for left = math.floor(tonumber(ev.stay) or Config.VictoryStaySeconds), 0, -1 do
			if panel ~= card then
				return
			end
			text.Text = `The forest calls you back in {left}`
			task.wait(1)
		end
		if panel == card then
			hide()
		end
	end)
end

local function onEvent(ev: any)
	if type(ev) ~= "table" or ev.t ~= "boss" then
		return
	end
	local phase = ev.phase
	if phase == "fade" then
		ScreenFade.set(ev.fade == true)
	elseif phase == "start" then
		current = tonumber(ev.fight) or 0
		quietTurn += 1
		Quiet.set(true)
		show(ev)
		court = if typeof(ev.centre) == "Vector3" then ev.centre else nil
		Announcer.show({
			eyebrow = tostring(ev.title or ""),
			title = tostring(ev.name or ""),
			text = "Watch the ground. Dash through its blows, strike when its guard falls.",
			kind = "boss",
			seconds = 3.2,
		})
		task.spawn(look, ev)
	elseif phase == "phase" then
		say(tostring(ev.text or ""), HEART, 4)
		Fx.shake(0.9, 1)
	elseif phase == "enrage" then
		say(tostring(ev.text or ""), Color3.fromRGB(236, 128, 104), 5)
	elseif phase == "out" then
		looking = false
		court = nil
		hide()
		Quiet.set(false)
		if ev.fallen and ev.alone ~= true then
			Menus.toast(
				"You fell. Your party fights on, and shares the reward if you did your part.",
				C.parchment,
				6
			)
		end
	elseif phase == "end" and (current == 0 or ev.fight == nil or ev.fight == current) then
		looking = false
		current = 0
		hide()
		if ev.won then
			won(ev)
			-- the victory and its rewards have the screen to themselves first
			local mine = quietTurn
			task.delay(tonumber(ev.stay) or Config.VictoryStaySeconds, function()
				if mine == quietTurn then
					Quiet.set(false)
				end
			end)
		else
			court = nil
			Quiet.set(false)
			Menus.toast(
				`The Guardian sinks back to rest. The gate opens again in {Config.RetrySeconds} seconds.`,
				C.parchment,
				6
			)
		end
	end
end

-- F at the gate ----------------------------------------------------------------------------------------------------------

local function interact(at: Vector3): (string?, (() -> ())?, number?, string?)
	for _, gate in CollectionService:GetTagged("BossGate") do
		if gate:IsA("BasePart") then
			local d = gate.Position - at
			local far = Vector3.new(d.X, 0, d.Z).Magnitude
			if far <= Config.GateReach and math.abs(d.Y) < 40 then
				local boss = State.current.boss
				if type(boss) == "table" and boss.partyFighting then
					return "Your party is inside. The gate is sealed.", nil, far, "F"
				end
				local party = State.current.party
				local group = type(party) == "table" and type(party.members) == "table" and #party.members > 1
				return if group
					then "Enter the Guardian's court with those beside you"
					else "Enter the Guardian's court",
					function()
						if os.clock() - askedAt > 1 then
							askedAt = os.clock()
							Net.fire("BossAction", "enter")
						end
					end,
					far,
					"F"
			end
		end
	end
	return nil, nil, nil, nil
end

function BossHud.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "BossHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	Menus.addInteractSource(interact)
	Net.listen("GameEvent", onEvent)
	-- after the camera and the aim, before the shake
	RunService:BindToRenderStep("MysticalCourt", Enum.RenderPriority.Camera.Value + 1, keepInside)
end

return BossHud
