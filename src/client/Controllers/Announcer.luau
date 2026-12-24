--!strict
-- Title cards in the upper third of the screen: discovered places, events, bosses, wonders. One at a time, in the
-- order they come. Fed by GameEvent "announce" and "discovered"; other controllers can call Announcer.show.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Places = require(Shared.Content.Places)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local Quiet = require(script.Parent.Quiet)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

export type Card = {
	title: string,
	text: string,
	kind: string, -- "event" | "boss" | "discovery" | "mythic"
	seconds: number,
	footer: string?,
	eyebrow: string?, -- small line above the title, instead of the kind's own
}

local WIDTH = 640
local MAX_WAITING = 5
local NEWS_LASTS = 100 -- seconds an event is still news after a boss fight
local LOOK: { [string]: { eyebrow: string, color: Color3, sound: string } } = {
	discovery = { eyebrow = "Discovered", color = UiKit.Color.gold, sound = "safe_zone" },
	event = { eyebrow = "The forest stirs", color = Color3.fromRGB(196, 172, 240), sound = "reveal_Rare" },
	boss = { eyebrow = "Take heart", color = Color3.fromRGB(226, 120, 104), sound = "reveal_Epic" },
	mythic = { eyebrow = "A wonder", color = UiKit.Rarity.Mythic, sound = "reveal_Legendary" },
}

local Announcer = {}

local gui: ScreenGui
local waiting: { Card } = {}
local busy = false

local function rule(parent: Instance, y: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, y)
	f.Size = UDim2.fromOffset(0, 2)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = f
	f.Parent = parent
	return f
end

local function line(
	parent: Instance,
	y: number,
	text: string,
	size: number,
	color: Color3,
	title: boolean
): TextLabel
	local l = UiKit.text(parent, text, {
		size = size,
		color = color,
		title = title,
		align = Enum.TextXAlignment.Center,
	})
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, y)
	l.Size = UDim2.new(1, -60, 0, size + 8)
	l.TextStrokeColor3 = Color3.fromRGB(16, 12, 24)
	l.TextStrokeTransparency = 0.45
	return l
end

-- phones: a slim card in the same style, so the game stays in view (dan 2026-12-24); bosses keep the large one
local SLIM = Vector2.new(470, 78)

local function present(card: Card)
	local look = LOOK[card.kind] or LOOK.event
	local slim = UiScale.compact() and card.kind ~= "boss"
	local top = if slim then 86 elseif UiScale.compact() then 112 else 176
	local group = Instance.new("CanvasGroup")
	group.Name = "TitleCard"
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Position = UDim2.new(0.5, 0, 0, top)
	group.Size = if slim
		then UDim2.fromOffset(SLIM.X, SLIM.Y + if card.footer then 20 else 0)
		else UDim2.fromOffset(WIDTH, 176)
	group.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	group.BackgroundTransparency = 0
	group.GroupTransparency = 1
	-- a soft dark band that fades out to both sides, so the words read on bright grass
	local band = Instance.new("UIGradient")
	local edge, dim = 0.3, 0.45
	if slim then -- its text runs nearly the full width, often over name plates
		edge, dim = 0.1, 0.15
	end
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(edge, dim),
		NumberSequenceKeypoint.new(1 - edge, dim),
		NumberSequenceKeypoint.new(1, 1),
	})
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 1, if slim then 0 else -10)
	back.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	back.BorderSizePixel = 0
	band.Parent = back
	back.Parent = group
	group.BackgroundTransparency = 1

	local bar: Frame
	if slim then
		line(group, 0, card.title, 25, look.color, true)
		bar = rule(group, 34, look.color)
		line(group, 38, card.text, 13, UiKit.Color.parchment, false).Size = UDim2.new(1, -40, 0, 36)
		if card.footer then
			line(group, 76, card.footer, 13, UiKit.Color.xp, false)
		end
	else
		line(group, 8, card.eyebrow or look.eyebrow, 15, look.color, false)
		line(group, 30, card.title, 46, UiKit.Color.parchment, true)
		bar = rule(group, 88, look.color)
		line(group, 98, card.text, 17, UiKit.Color.parchment, false)
		if card.footer then
			line(group, 138, card.footer, 15, UiKit.Color.xp, false)
		end
	end
	group.Parent = gui

	Fx.sound(look.sound)
	TweenService:Create(group, TweenInfo.new(0.5), { GroupTransparency = 0 }):Play()
	TweenService:Create(
		bar,
		TweenInfo.new(0.9, Enum.EasingStyle.Quart),
		{ Size = UDim2.fromOffset(if slim then 300 else 420, 2) }
	):Play()
	task.wait(if slim then math.min(card.seconds, 4.5) else card.seconds)
	local out = TweenService:Create(group, TweenInfo.new(0.6), {
		GroupTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, top - 12),
	})
	out:Play()
	out.Completed:Wait()
	group:Destroy()
end

function Announcer.show(card: Card)
	if
		card.kind ~= "boss"
		and Quiet.hold(`card {card.title}`, NEWS_LASTS, function()
			Announcer.show(card)
		end)
	then
		return
	end
	if #waiting >= MAX_WAITING then
		table.remove(waiting, 1)
	end
	table.insert(waiting, card)
	if busy or not gui then
		return
	end
	busy = true
	task.spawn(function()
		while #waiting > 0 do
			local nextCard = table.remove(waiting, 1) :: Card
			if Quiet.isOn() and nextCard.kind ~= "boss" then
				Announcer.show(nextCard) -- a fight began while it waited
				continue
			end
			local ok, err = pcall(present, nextCard)
			if not ok then
				warn(`[Announcer] {err}`)
			end
			task.wait(0.25)
		end
		busy = false
	end)
end

function Announcer.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "AnnouncerHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	Net.listen("GameEvent", function(ev: any)
		if type(ev) ~= "table" then
			return
		end
		if ev.t == "announce" then
			Announcer.show({
				title = tostring(ev.title or ""),
				text = tostring(ev.text or ""),
				kind = tostring(ev.kind or "event"),
				seconds = math.clamp(tonumber(ev.seconds) or 5, 2, 12),
			})
		elseif ev.t == "discovered" then
			local place = Places.ById[tostring(ev.id)]
			Announcer.show({
				title = tostring(ev.name or (place and place.name) or ""),
				text = if place then place.blurb else "",
				kind = "discovery",
				seconds = 5,
				footer = `+{tonumber(ev.xp) or 0} XP     +{tonumber(ev.gold) or 0} Gold`,
			})
		end
	end)
end

return Announcer
