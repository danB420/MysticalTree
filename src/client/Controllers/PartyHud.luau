--!strict
-- Group frames at the top right: each party member's name and health, a crown for the leader, and the card of an
-- incoming invite. Health comes from player attributes (Systems/Party), so it also works for members far away.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local PartyUi = require(script.Parent.PartyUi)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local TOP = if UiScale.compact() then 12 else 128 -- below the settings button and the dock (phones: the dock is higher up)
local WIDTH = 190

local PartyHud = {}

local gui: ScreenGui
local column: Frame
local card: Frame? = nil
local setters: { [number]: (number, string?) -> () } = {}
local shown = "" -- which members are drawn

local function drawHealth(id: number)
	local set = setters[id]
	local other = Players:GetPlayerByUserId(id)
	if set and other then
		local f = other:GetAttribute("PartyHp")
		local v = if type(f) == "number" then f else 1
		set(v, if v <= 0 then "Fallen" else nil)
	end
end

local function render()
	local p = State.current and State.current.party
	local members = if type(p) == "table" and type(p.members) == "table" then p.members else {}
	local key = tostring(p and p.leader)
	for _, m in members do
		key ..= "," .. tostring(m.id)
	end
	if key == shown then
		return
	end
	shown = key
	UiKit.clear(column)
	table.clear(setters)
	local order = 0
	for _, m in members do
		if m.id ~= player.UserId then
			order += 1
			local b = UiKit.card(column, UiKit.Color.line, false, function()
				PartyUi.toggle()
			end)
			b.BackgroundTransparency = 0.25
			b.Size = UDim2.fromOffset(WIDTH, 40)
			b.LayoutOrder = order
			local lead = m.id == p.leader
			local name = UiKit.text(b, tostring(m.name), { size = 14, bold = true, wrap = false })
			name.Position = UDim2.fromOffset(10, 2)
			name.Size = UDim2.new(1, if lead then -34 else -20, 0, 20)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			if lead then
				local star = UiKit.text(b, "★", { size = 14, color = UiKit.Color.gold, wrap = false })
				star.AnchorPoint = Vector2.new(1, 0)
				star.Position = UDim2.new(1, -8, 0, 2)
				star.Size = UDim2.fromOffset(16, 20)
			end
			local back, set = UiKit.bar(b, UDim2.new(1, -20, 0, 10), UiKit.Color.health)
			back.Position = UDim2.fromOffset(10, 25)
			setters[m.id] = set
			drawHealth(m.id)
		end
	end
end

-- Invite card -------------------------------------------------------------------------------------------

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

local function showInvite(from: number, name: string, seconds: number)
	closeCard()
	local f = UiKit.panel(gui, UDim2.fromOffset(290, UiKit.tap(104, 124)), UiKit.Color.gold)
	f.BackgroundTransparency = 0.05
	f.AnchorPoint = Vector2.new(1, 0)
	f.Position = UDim2.new(1, 300, 0, TOP)
	f.ZIndex = 5
	card = f
	local text = UiKit.text(f, `{name} asks you to join their party.`, { size = 15 })
	text.Position = UDim2.fromOffset(14, 10)
	text.Size = UDim2.new(1, -28, 0, 38)
	local yes = UiKit.button(f, "Join", function()
		Net.fire("PartyAction", "accept", from)
		closeCard()
	end, "confirm")
	yes.Position = UDim2.fromOffset(14, 58)
	yes.Size = UDim2.fromOffset(126, UiKit.tap(34))
	local no = UiKit.button(f, "Not now", function()
		Net.fire("PartyAction", "decline", from)
		closeCard()
	end, "quiet")
	no.Position = UDim2.fromOffset(150, 58)
	no.Size = UDim2.fromOffset(126, UiKit.tap(34))
	local timer = Instance.new("Frame")
	timer.BackgroundColor3 = UiKit.Color.gold
	timer.BorderSizePixel = 0
	timer.AnchorPoint = Vector2.new(0, 1)
	timer.Position = UDim2.new(0, 8, 1, -2)
	timer.Size = UDim2.new(1, -16, 0, 2)
	timer.Parent = f
	TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(1, -16, 0, TOP),
	}):Play()
	TweenService
		:Create(timer, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 2) })
		:Play()
	Fx.sound("pickup")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and not GuiService.SelectedObject then
		GuiService.SelectedObject = yes
	end
	task.delay(seconds, function()
		if card == f then
			closeCard()
		end
	end)
end

function PartyHud.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "PartyHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	column = Instance.new("Frame")
	column.BackgroundTransparency = 1
	column.AnchorPoint = Vector2.new(1, 0)
	column.Position = UDim2.new(1, -16, 0, TOP)
	column.Size = UDim2.fromOffset(WIDTH, 260)
	column.Parent = gui
	UiKit.list(column, 6)

	Net.listen("GameEvent", function(ev: any)
		if type(ev) == "table" and ev.t == "party" and ev.kind == "invite" then
			local from = tonumber(ev.from)
			if from then
				showInvite(
					from,
					tostring(ev.name or "Someone"),
					math.clamp(tonumber(ev.seconds) or 30, 3, 60)
				)
			end
		end
	end)
	local function watch(other: Player)
		other:GetAttributeChangedSignal("PartyHp"):Connect(function()
			drawHealth(other.UserId)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	State.Changed:Connect(render)
	render()
end

return PartyHud
