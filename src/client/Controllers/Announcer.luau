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

local function present(card: Card)
	local look = LOOK[card.kind] or LOOK.event
	local top = if UiScale.compact() then 112 else 176
	local group = Instance.new("CanvasGroup")
	group.Name = "TitleCard"
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Position = UDim2.new(0.5, 0, 0, top)
	group.Size = UDim2.fromOffset(WIDTH, 176)
	group.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	group.BackgroundTransparency = 0
	group.GroupTransparency = 1
	-- a soft dark band that fades out to both sides, so the words read on bright grass
	local band = Instance.new("UIGradient")
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 1, -10)
	back.BackgroundColor3 = Color3.fromRGB(16, 12, 24)
	back.BorderSizePixel = 0
	band.Parent = back
	back.Parent = group
	group.BackgroundTransparency = 1

	line(group, 8, card.eyebrow or look.eyebrow, 15, look.color, false)
	line(group, 30, card.title, 46, UiKit.Color.parchment, true)
	local bar = rule(group, 88, look.color)
	line(group, 98, card.text, 17, UiKit.Color.parchment, false)
	if card.footer then
		line(group, 138, card.footer, 15, UiKit.Color.xp, false)
	end
	group.Parent = gui

	Fx.sound(look.sound)
	TweenService:Create(group, TweenInfo.new(0.5), { GroupTransparency = 0 }):Play()
	TweenService:Create(bar, TweenInfo.new(0.9, Enum.EasingStyle.Quart), { Size = UDim2.fromOffset(420, 2) })
		:Play()
	task.wait(card.seconds)
	local out = TweenService:Create(group, TweenInfo.new(0.6), {
		GroupTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, top - 12),
	})
	out:Play()
	out.Completed:Wait()
	group:Destroy()
end

function Announcer.show(card: Card)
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
