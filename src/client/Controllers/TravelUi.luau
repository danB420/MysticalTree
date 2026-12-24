--!strict
-- The Wayfinder's window (station panel "travel"; also the return stone at the forest edge): where you can go and
-- what it costs. Places appear once you have found them on foot. The server checks and moves you.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local Hub = require(Shared.Config.Hub)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local TravelUi = {}

local C = UiKit.Color
local player = Players.LocalPlayer :: Player
local window: UiKit.Window
local list: ScrollingFrame
local drawn = ""

local function gold(): number
	local w = State.current.wallet
	return if w then tonumber(w.gold) or 0 else 0
end

local function discovered(id: string): boolean
	local world = State.current.world
	local found = world and world.discovered
	if type(found) ~= "table" then
		return false
	end
	return found[id] ~= nil or table.find(found, id) ~= nil
end

local function inHub(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return true
	end
	return Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude <= Hub.SafeRadius
end

local function render()
	if not window.isOpen() then
		return
	end
	local home = inHub()
	local sig = `{gold()}|{home}`
	for _, p in EconomyConfig.TravelPlaces do
		sig ..= `|{discovered(p.id)}`
	end
	if sig == drawn then
		return
	end
	drawn = sig
	UiKit.clear(list)
	for i, place in EconomyConfig.TravelPlaces do
		local here = (place.id == "hub" and home) or (place.id == "ef_entrance" and not home)
		if here then
			continue
		end
		local known = not place.needsDiscovery or discovered(place.id)
		local row = UiKit.panel(list, UDim2.new(1, -12, 0, 72), if known then C.gold else C.line)
		row.LayoutOrder = i
		local icon = UiKit.icon(
			row,
			if not known then "lock" elseif place.id == "hub" then "home" else "map",
			36,
			if known then C.gold else C.dim
		)
		icon.Position = UDim2.fromOffset(14, 18)
		local name = UiKit.text(row, if known then place.name else "Unknown place", {
			size = 20,
			title = true,
			color = if known then C.gold else C.dim,
			wrap = false,
		})
		name.Position = UDim2.fromOffset(64, 10)
		name.Size = UDim2.new(1, -230, 0, 26)
		local blurb = UiKit.text(row, if known then place.blurb else "Find it on foot first.", {
			size = 14,
			color = C.dim,
			wrap = false,
		})
		blurb.Position = UDim2.fromOffset(64, 38)
		blurb.Size = UDim2.new(1, -230, 0, 22)
		blurb.TextTruncate = Enum.TextTruncate.AtEnd
		if known then
			local b = UiKit.button(
				row,
				if place.cost > 0 then `Go · {place.cost} gold` else "Go · free",
				function()
					Net.fire("EconomyAction", "travel", place.id)
					window.close()
					Fx.sound("dash")
				end,
				"confirm"
			)
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -14, 0.5, 0)
			b.Size = UDim2.fromOffset(144, UiKit.tap(38))
			UiKit.setEnabled(b, gold() >= place.cost)
		end
	end
end

function TravelUi.open()
	drawn = ""
	window.open()
end

function TravelUi.init()
	window = UiKit.window("Travel", "Wayfinder", Vector2.new(620, 520), function()
		drawn = ""
		render()
	end)
	local note = UiKit.text(window.body, "The old roots remember every road you have walked.", {
		size = 15,
		color = C.dim,
		wrap = false,
	})
	note.Size = UDim2.new(1, 0, 0, 22)
	list = UiKit.scroll(window.body, UDim2.new(1, 0, 1, -32), UDim2.fromOffset(0, 32))
	UiKit.pad(list, 3)
	UiKit.list(list, 8)
end

function TravelUi.start()
	Menus.registerPanel("travel", function()
		TravelUi.open()
	end)
	State.Changed:Connect(render)
end

return TravelUi
