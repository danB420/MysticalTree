--!strict
-- Scales our screen UI with the window (dan 2026-12-20: the UI didn't scale in the Roblox client). The UI is
-- laid out in pixels for an ~800 px tall view (Studio); every listed ScreenGui gets a UIScale of
-- viewport height / 800, so it keeps the same proportions on any screen. The crosshair isn't listed: it is
-- placed in raw screen pixels.

local Players = game:GetService("Players")

local DESIGN_HEIGHT = 800
local MIN_SCALE, MAX_SCALE = 0.6, 1.8
local SCALED = {
	Hud = true,
	Menus = true,
	Inventory = true,
	Hatchery = true,
	SettingsGui = true,
	PickupFeed = true,
	DevTime = true,
	Windows = true,
	QuestHud = true,
	PartyHud = true,
	BossHud = true,
	TeamHud = true,
	TutorialHud = true,
}

local player = Players.LocalPlayer :: Player

local UiScale = {}

local function current(): number
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(vp.Y / DESIGN_HEIGHT, MIN_SCALE, MAX_SCALE)
end

local function apply(gui: Instance)
	if not gui:IsA("ScreenGui") or not SCALED[gui.Name] then
		return
	end
	local s = gui:FindFirstChild("AutoScale") :: UIScale?
	if not s then
		local new = Instance.new("UIScale")
		new.Name = "AutoScale"
		new.Parent = gui
		s = new
	end
	(s :: UIScale).Scale = current()
end

local function applyAll()
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		apply(g)
	end
end

function UiScale.start()
	local pg = player:WaitForChild("PlayerGui")
	pg.ChildAdded:Connect(apply)
	applyAll()
	local function watchCamera()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyAll)
		applyAll()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

return UiScale
