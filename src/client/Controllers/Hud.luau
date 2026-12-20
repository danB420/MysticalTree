--!strict
-- Minimal M1 HUD: player HP bar, creature name/HP bars, touch attack button, respawn notice.
-- PLACEHOLDER styling until the UI art pass.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FxConfig = require(ReplicatedStorage.Shared.Config.Fx)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)

local player = Players.LocalPlayer :: Player
local VIOLET = Color3.fromRGB(150, 110, 255)

local Hud = {}

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function bar(parent: Instance, size: UDim2, fillColor: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Size = size
	back.BackgroundColor3 = Color3.fromRGB(20, 18, 35)
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	corner(back, 6)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	corner(fill, 6)
	fill.Parent = back
	back.Parent = parent
	return back, fill
end

local function buildPlayerHud(gui: ScreenGui)
	local back, fill = bar(gui, UDim2.fromOffset(320, 18), Color3.fromRGB(120, 220, 140))
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -64)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.ZIndex = 2
	label.Parent = back

	local notice = Instance.new("TextLabel")
	notice.BackgroundTransparency = 1
	notice.AnchorPoint = Vector2.new(0.5, 0.5)
	notice.Position = UDim2.fromScale(0.5, 0.4)
	notice.Size = UDim2.fromOffset(500, 50)
	notice.Font = Enum.Font.GothamBold
	notice.TextSize = 28
	notice.TextColor3 = Color3.fromRGB(230, 220, 255)
	notice.TextStrokeTransparency = 0.4
	notice.Text = "You fell. Returning..."
	notice.Visible = false
	notice.Parent = gui

	local function hook(char: Model)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		notice.Visible = false
		local function update()
			local f = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			fill.Size = UDim2.fromScale(f, 1)
			fill.BackgroundColor3 = if f < 0.3
				then Color3.fromRGB(230, 80, 80)
				else Color3.fromRGB(120, 220, 140)
			label.Text = `{math.ceil(hum.Health)} / {hum.MaxHealth}`
		end
		hum.HealthChanged:Connect(update)
		hum:GetPropertyChangedSignal("MaxHealth"):Connect(update)
		hum.Died:Connect(function()
			notice.Visible = true
		end)
		update()
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook, player.Character)
	end
end

local function buildTouchButton(gui: ScreenGui)
	local btn = Instance.new("TextButton")
	btn.Name = "AttackButton"
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.Position = UDim2.new(1, -40, 1, -150)
	btn.Size = UDim2.fromOffset(90, 90)
	btn.BackgroundColor3 = Color3.fromRGB(40, 30, 70)
	btn.BackgroundTransparency = 0.2
	btn.Text = "⚔"
	btn.TextScaled = true
	btn.TextColor3 = VIOLET
	corner(btn, 45)
	btn.Parent = gui
	Input.bindTouchButton(btn)
	local function refresh()
		btn.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()
end

local function attachCreatureBar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or model:FindFirstChild("HpBar") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	gui.Size = UDim2.fromOffset(130, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	gui.MaxDistance = 90
	gui.Adornee = root
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 16)
	name.Font = Enum.Font.GothamBold
	name.TextSize = 13
	name.TextColor3 = Color3.fromRGB(225, 215, 255)
	name.TextStrokeTransparency = 0.5
	name.Text = tostring(model:GetAttribute("DisplayName") or model.Name)
	name.Parent = gui
	local back, fill = bar(gui, UDim2.new(1, 0, 0, 9), VIOLET)
	back.Position = UDim2.fromOffset(0, 20)
	-- the "damage chunk": a white sliver that lingers where the health was, then drains away
	local chunk = Instance.new("Frame")
	chunk.BackgroundColor3 = Color3.fromRGB(255, 245, 230)
	chunk.BorderSizePixel = 0
	chunk.Size = UDim2.fromScale(1, 1)
	corner(chunk, 6)
	chunk.Parent = back
	fill.ZIndex = 2
	local lastFrac = 1
	local drainToken = 0
	local function update()
		local hp = tonumber(model:GetAttribute("HP")) or 0
		local max = tonumber(model:GetAttribute("MaxHP")) or 1
		local frac = math.clamp(hp / max, 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		gui.Enabled = hp > 0
		if frac < lastFrac then
			drainToken += 1
			local token = drainToken
			fill.BackgroundColor3 = Color3.new(1, 1, 1)
			TweenService:Create(fill, TweenInfo.new(0.15), { BackgroundColor3 = VIOLET }):Play()
			task.delay(0.35, function()
				if token == drainToken then
					TweenService:Create(chunk, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
						Size = UDim2.fromScale(frac, 1),
					}):Play()
				end
			end)
		else
			chunk.Size = UDim2.fromScale(frac, 1)
		end
		lastFrac = frac
	end
	model:GetAttributeChangedSignal("HP"):Connect(update)
	update()
	gui.Parent = model
end

-- Status chips (Slowed 2s, Poisoned...) above the ability bar -------------------------------------------

local STATUS_INFO: { [string]: { text: string, color: Color3 } } = {
	Stun = { text = "Stunned", color = Color3.fromRGB(255, 225, 90) },
	Slow = { text = "Slowed", color = Color3.fromRGB(120, 190, 255) },
	Poison = { text = "Poisoned", color = Color3.fromRGB(130, 230, 90) },
	Knockback = { text = "Knocked back", color = Color3.fromRGB(255, 180, 120) },
	Rally = { text = "Rally", color = Color3.fromRGB(120, 255, 170) },
}

local function buildStatusChips(gui: ScreenGui)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -152)
	row.Size = UDim2.fromOffset(420, 26)
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	local chips: { [string]: Frame } = {}
	local function show(kind: string, duration: number)
		local info = STATUS_INFO[kind]
		if not info or duration <= 0 then
			return
		end
		local old = chips[kind]
		if old then
			old:Destroy()
		end
		local chip = Instance.new("Frame")
		chip.BackgroundColor3 = Color3.fromRGB(20, 16, 36)
		chip.BackgroundTransparency = 0.15
		chip.Size = UDim2.fromOffset(110, 24)
		corner(chip, 6)
		local s = Instance.new("UIStroke")
		s.Color = info.color
		s.Thickness = 1.5
		s.Parent = chip
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 1, -4)
		l.Font = Enum.Font.GothamBold
		l.TextSize = 13
		l.TextColor3 = info.color
		l.Text = info.text
		l.Parent = chip
		local timer = Instance.new("Frame")
		timer.BackgroundColor3 = info.color
		timer.BorderSizePixel = 0
		timer.AnchorPoint = Vector2.new(0, 1)
		timer.Position = UDim2.fromScale(0, 1)
		timer.Size = UDim2.new(1, 0, 0, 3)
		timer.Parent = chip
		chip.Parent = row
		chips[kind] = chip
		TweenService
			:Create(
				timer,
				TweenInfo.new(duration, Enum.EasingStyle.Linear),
				{ Size = UDim2.fromOffset(0, 3) }
			)
			:Play()
		task.delay(duration, function()
			if chips[kind] == chip then
				chips[kind] = nil
				chip:Destroy()
			end
		end)
	end
	Net.listen("CombatEvent", function(ev: any)
		if type(ev) ~= "table" or ev.target ~= player.Character or player.Character == nil then
			return
		end
		if ev.t == "status" then
			show(tostring(ev.kind), tonumber(ev.duration) or 0)
		elseif ev.t == "rally" then
			show("Rally", tonumber(ev.duration) or 6)
		end
	end)
end

-- Trip summary: what you brought home, shown when you cross back into the Mother Tree hub ----------------

local function buildTripSummary(gui: ScreenGui)
	local tally = { kills = 0, xp = 0, seeds = 0, lost = 0 }
	local away = false
	CombatClient.Rewarded.Event:Connect(function(ev: any)
		tally.kills += 1
		tally.xp += tonumber(ev.xp) or 0
	end)
	Net.listen("SeedEvent", function(ev: any)
		if type(ev) ~= "table" then
			return
		end
		if ev.t == "claimed" then
			tally.seeds += 1
		elseif ev.t == "lost" then
			tally.lost += tonumber(ev.count) or 0
			tally.seeds = 0
		end
	end)

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(380, 250)
	panel.BackgroundColor3 = Color3.fromRGB(22, 18, 40)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	corner(panel, 14)
	local ps = Instance.new("UIStroke")
	ps.Color = Color3.fromRGB(150, 110, 255)
	ps.Thickness = 2
	ps.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	panel.Parent = gui
	local function line(y: number, size: number, color: Color3, bold: boolean): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(20, y)
		l.Size = UDim2.new(1, -40, 0, size + 8)
		l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
		l.TextSize = size
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = panel
		return l
	end
	local title = line(14, 22, Color3.fromRGB(235, 228, 255), true)
	title.Text = "Back at the Mother Tree"
	local sub = line(44, 14, Color3.fromRGB(150, 140, 180), false)
	sub.Text = "Collected this trip"
	local rows = {
		line(76, 18, Color3.fromRGB(255, 215, 110), true),
		line(106, 18, Color3.fromRGB(235, 228, 255), true),
		line(136, 18, Color3.fromRGB(220, 130, 255), true),
		line(166, 15, Color3.fromRGB(255, 120, 120), true),
	}
	local ok = Instance.new("TextButton")
	ok.AnchorPoint = Vector2.new(0.5, 1)
	ok.Position = UDim2.new(0.5, 0, 1, -14)
	ok.Size = UDim2.fromOffset(140, 34)
	ok.BackgroundColor3 = Color3.fromRGB(160, 120, 255)
	ok.Font = Enum.Font.GothamBold
	ok.TextSize = 15
	ok.TextColor3 = Color3.new(1, 1, 1)
	ok.Text = "Accept"
	corner(ok, 8)
	ok.Parent = panel
	ok.Activated:Connect(function()
		panel.Visible = false
	end)

	local function showSummary()
		rows[1].Text = `XP   +{tally.xp}`
		rows[2].Text = `Creatures defeated   {tally.kills}`
		rows[3].Text = `Soul Seeds carried home   {tally.seeds}`
		rows[4].Text = if tally.lost > 0 then `Seeds lost on the way   {tally.lost}` else ""
		if tally.seeds > 0 then
			sub.Text = "Bank your seeds at the Seed Vault"
		else
			sub.Text = "Collected this trip"
		end
		panel.Visible = true
		scale.Scale = 0.85
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(8, function()
			panel.Visible = false
		end)
		tally.kills, tally.xp, tally.seeds, tally.lost = 0, 0, 0, 0
	end

	task.spawn(function()
		while true do
			task.wait(0.5)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local d = Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude
				if d > FxConfig.SafeRadius + 20 then
					away = true
				elseif away and d < FxConfig.SafeRadius - 10 then
					away = false
					Fx.sound("safe_zone")
					if tally.kills > 0 or tally.seeds > 0 or tally.lost > 0 then
						showSummary()
					end
				end
			end
		end
	end)
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = player:WaitForChild("PlayerGui")
	buildPlayerHud(gui)
	buildTouchButton(gui)
	buildStatusChips(gui)
	buildTripSummary(gui)
	for _, m in CollectionService:GetTagged("Creature") do
		task.spawn(attachCreatureBar, m)
	end
	CollectionService:GetInstanceAddedSignal("Creature"):Connect(attachCreatureBar)
end

return Hud
