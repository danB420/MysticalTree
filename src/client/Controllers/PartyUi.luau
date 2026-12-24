--!strict
-- The party window: your party (hand over the lead, remove, leave) and everyone else in this world (invite).
-- Opened with PartyUi.toggle() by the dock and by the group frames (PartyHud).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PartyConfig = require(Shared.Config.Party)
local Net = require(Shared.Net.Net)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer :: Player

local PartyUi = {}

local window: UiKit.Window? = nil
local list: ScrollingFrame
local footer: Frame
local invited: { [number]: number } = {} -- userId -> os.clock() until the button can be used again
local queued = false

local function partyState(): (number, { any })
	local p = State.current and State.current.party
	if type(p) ~= "table" or type(p.members) ~= "table" then
		return 0, {}
	end
	return tonumber(p.leader) or 0, p.members
end

local function subtitle(other: Player?): string
	if not other then
		return ""
	end
	local class, level = other:GetAttribute("Class"), other:GetAttribute("Level")
	if type(level) ~= "number" then
		return "Arriving"
	end
	return if type(class) == "string" then `Level {level} {class}` else `Level {level}`
end

local function row(order: number, name: string, other: Player?, crowned: boolean): (Frame, Frame)
	local f =
		UiKit.panel(list, UDim2.new(1, -10, 0, UiKit.tap(58, 66)), if crowned then UiKit.Color.gold else nil)
	f.LayoutOrder = order
	local face = Instance.new("ImageLabel")
	face.BackgroundColor3 = UiKit.Color.ink
	face.Position = UDim2.fromOffset(8, 7)
	face.Size = UDim2.fromOffset(44, 44)
	face.Image = if other then `rbxthumb://type=AvatarHeadShot&id={other.UserId}&w=100&h=100` else ""
	UiKit.corner(face, 22)
	face.Parent = f
	local title = UiKit.text(f, name, { size = 17, bold = true, wrap = false })
	title.Position = UDim2.fromOffset(62, 7)
	title.Size = UDim2.new(1, -290, 0, 22)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local sub = UiKit.text(f, subtitle(other) .. (if crowned then "  ·  Party leader" else ""), {
		size = 13,
		color = UiKit.Color.dim,
		wrap = false,
	})
	sub.Position = UDim2.fromOffset(62, 30)
	sub.Size = UDim2.new(1, -290, 0, 18)
	local buttons = Instance.new("Frame")
	buttons.BackgroundTransparency = 1
	buttons.AnchorPoint = Vector2.new(1, 0.5)
	buttons.Position = UDim2.new(1, -10, 0.5, 0)
	buttons.Size = UDim2.fromOffset(220, UiKit.tap(36))
	local layout = UiKit.list(buttons, 8, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	buttons.Parent = f
	return f, buttons
end

local function heading(order: number, text: string)
	UiKit.text(list, text, { size = 18, title = true, order = order })
end

local function render()
	local w = window
	if not w or not w.isOpen() then
		return
	end
	UiKit.clear(list)
	UiKit.clear(footer)
	local leader, members = partyState()
	local inParty = #members > 0
	local leading = not inParty or leader == player.UserId
	local mine: { [number]: boolean } = {}
	if inParty then
		heading(1, `Your party  ({#members} / {PartyConfig.MaxSize})`)
		for i, m in members do
			mine[m.id] = true
			local _, buttons = row(1 + i, tostring(m.name), Players:GetPlayerByUserId(m.id), m.id == leader)
			if leading and m.id ~= player.UserId then
				UiKit.button(buttons, "Make leader", function()
					Net.fire("PartyAction", "lead", m.id)
				end, "quiet").Size =
					UDim2.fromOffset(116, UiKit.tap(34))
				UiKit.button(buttons, "Remove", function()
					Net.fire("PartyAction", "kick", m.id)
				end, "danger").Size =
					UDim2.fromOffset(88, UiKit.tap(34))
			end
		end
	else
		heading(1, "You travel alone")
	end
	heading(50, "In this forest")
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and not mine[other.UserId] then
			others += 1
			local _, buttons = row(50 + others, other.DisplayName, other, false)
			if leading and #members < PartyConfig.MaxSize then
				local id = other.UserId
				local waiting = os.clock() < (invited[id] or 0)
				local b = UiKit.button(buttons, if waiting then "Invited" else "Invite", function()
					invited[id] = os.clock() + PartyConfig.InviteGapSeconds
					Net.fire("PartyAction", "invite", id)
					render()
					task.delay(PartyConfig.InviteGapSeconds + 0.1, render)
				end, "confirm")
				b.Size = UDim2.fromOffset(100, UiKit.tap(34))
				UiKit.setEnabled(b, not waiting)
			end
		end
	end
	if others == 0 then
		UiKit.text(
			list,
			if inParty then "Everyone here walks with you." else "Nobody else is here right now.",
			{
				size = 14,
				color = UiKit.Color.dim,
				order = 90,
			}
		)
	end
	local note = UiKit.text(
		footer,
		"Friends in a party earn a little more side by side.",
		{ size = 13, color = UiKit.Color.dim }
	)
	note.Size = UDim2.new(1, -150, 0, 36)
	if inParty then
		local b = UiKit.button(footer, "Leave party", function()
			Net.fire("PartyAction", "leave")
		end, "danger")
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.fromScale(1, 0)
	end
end

-- Several things can change in one frame; draw once.
local function refresh()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		render()
	end)
end

local function build(): UiKit.Window
	local w = UiKit.window("Party", "Party", Vector2.new(580, 520), refresh)
	list = UiKit.scroll(w.body, UDim2.new(1, 0, 1, -UiKit.tap(50, 64)))
	UiKit.list(list, 8)
	footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, UiKit.tap(40))
	footer.Parent = w.body
	return w
end

function PartyUi.toggle()
	local w = window
	if not w then
		w = build()
		window = w
	end
	(w :: UiKit.Window).toggle()
end

function PartyUi.start()
	State.Changed:Connect(function()
		refresh()
	end)
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function(other)
		invited[other.UserId] = nil
		task.delay(0.2, refresh)
	end)
end

return PartyUi
