--!strict
-- The one place for everything that tells the player something: announcements, toasts, status chips, pickup lines. It is
-- a column at the top centre of the screen, filled from the top down, so no notice stands in front of the character
-- (dan 2026-12-24). Only prompts the player answers belong in the middle. A new kind of notice joins with NoticeLane.add.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local UiScale = require(script.Parent.UiScale)

export type Item = {
	gui: GuiObject, -- anchored top centre, in a ScreenGui that UiScale scales
	order: number, -- smaller = higher up
	height: () -> number, -- design pixels; 0 = nothing to show, takes no room
	aside: ((boolean) -> ())?, -- told to step aside while an announcement shows
	y: number?,
}

local GAP = 6
local TOP, TOP_PHONE = 70, 8 -- under the seed cups; phones: under Roblox's own buttons, beside the player's level
local LOWEST, LOWEST_PHONE = 340, 170 -- the character begins below: what doesn't fit waits out of sight
local TOP_COVERED = 8 -- over an open window: its title row, not its contents

local NoticeLane = {
	-- who comes first
	Card = 0,
	Guide = 1, -- the tutorial's line, or a boss's health
	Farewell = 2,
	Trip = 3,
	Toast = 4,
	Status = 5,
	Feed = 6,
}

NoticeLane.covered = (function()
	return false
end) :: () -> boolean -- is a window open? (set by Menus)

local items: { Item } = {}

local function top(): number
	if NoticeLane.covered() then
		return if UiScale.compact()
			then TOP_COVERED - GuiService:GetGuiInset().Y / math.max(UiScale.get(), 0.01)
			else TOP_COVERED
	end
	return if UiScale.compact() then TOP_PHONE else TOP
end

local function shown(o: GuiObject): boolean
	local g = o:FindFirstAncestorWhichIsA("LayerCollector")
	return o.Visible and g ~= nil and g.Enabled
end

local function arrange(dt: number)
	if #items == 0 then
		return
	end
	local announcing = false
	for i = #items, 1, -1 do
		local item = items[i]
		if not item.gui.Parent then
			table.remove(items, i)
		elseif item.order == NoticeLane.Card or item.order == NoticeLane.Trip then
			announcing = true
		end
	end
	local covered = NoticeLane.covered()
	local lowest = if UiScale.compact() then LOWEST_PHONE else LOWEST
	local y = top()
	for _, item in items do
		if item.aside then
			item.aside(announcing)
		end
		if covered and item.order == NoticeLane.Guide then
			continue -- stands behind the window anyway
		end
		local h = if shown(item.gui) then item.height() else 0
		if h <= 0 then
			item.y = nil
			continue
		end
		if y + h > lowest and item.order > NoticeLane.Toast then
			item.y = nil
			item.gui.Position = UDim2.new(0.5, 0, 0, -2000)
			continue
		end
		local from = item.y
		local at = if from and math.abs(from - y) > 0.5 then from + (y - from) * math.min(1, dt * 14) else y
		if at ~= from then
			item.y = at
			item.gui.Position = UDim2.new(0.5, 0, 0, math.round(at))
		end
		y += h + GAP
	end
end

-- The object leaves the lane when it is destroyed.
function NoticeLane.add(gui: GuiObject, order: number, height: () -> number, aside: ((boolean) -> ())?)
	gui.AnchorPoint = Vector2.new(0.5, 0)
	local at = #items + 1
	for i, item in items do
		if item.order > order then
			at = i
			break
		end
	end
	table.insert(items, at, { gui = gui, order = order, height = height, aside = aside })
	arrange(1)
end

function NoticeLane.start()
	RunService.Heartbeat:Connect(arrange)
end

return NoticeLane
