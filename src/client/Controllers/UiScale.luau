--!strict
-- Scales our screen UI with the window (dan 2026-12-20: the UI didn't scale in the Roblox client). The UI is
-- laid out in pixels for an ~800 px tall view (Studio); every listed ScreenGui gets a UIScale of
-- viewport height / 800, so it keeps the same proportions on any screen. The crosshair isn't listed: it is
-- placed in raw screen pixels. The player's own "Interface size" setting (UiScale.setUser) multiplies it, and
-- touch screens never go below a size a thumb can hit.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local DESIGN_HEIGHT = 800
local MIN_SCALE, MIN_TOUCH_SCALE, MAX_SCALE = 0.6, 0.66, 1.9
local SCALED = {
	Hud = true,
	Menus = true,
	Inventory = true,
	Hatchery = true,
	SettingsGui = true,
	PickupFeed = true,
	DevTime = true,
	ClassPicker = true,
	Windows = true,
	QuestHud = true,
	PartyHud = true,
	BossHud = true,
	TeamHud = true,
	TutorialHud = true,
}

local player = Players.LocalPlayer :: Player

local UiScale = {}

local userScale = 1

local function current(): number
	local vp = workspace.CurrentCamera.ViewportSize
	local least = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
		then MIN_TOUCH_SCALE
		else MIN_SCALE
	-- narrow views (portrait, small windows) follow the width instead
	local fit = math.min(vp.Y / DESIGN_HEIGHT, vp.X / 1080)
	return math.clamp(math.max(fit, math.min(least, vp.X / 900)) * userScale, 0.4, MAX_SCALE)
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

-- The current factor from design pixels to screen pixels.
function UiScale.get(): number
	return current()
end

function UiScale.setUser(k: number)
	if k == k then
		userScale = math.clamp(k, 0.7, 1.4)
		applyAll()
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
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyAll)
end

return UiScale
