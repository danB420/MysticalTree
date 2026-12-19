--!strict
-- Crosshair and shift-lock style aim lock (toggle, Q). Locked: the cursor is hidden and centred, the camera
-- sits over the right shoulder and the character turns with the camera, so every shot goes where the
-- crosshair points. Unlocked: the crosshair follows the mouse. Menus get the normal cursor back.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Input = require(script.Parent.Input)
local Menus = require(script.Parent.Menus)

local player = Players.LocalPlayer :: Player
local gameSettings = UserSettings():GetService("UserGameSettings")

local SHOULDER = Vector3.new(1.75, 0.35, 0)
local TICK = Color3.fromRGB(240, 230, 255)

local Aim = {}
Aim.locked = false

local cross: Frame
local wasLocked = false

local function tick(parent: Instance, size: Vector2, pos: UDim2)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size.X, size.Y)
	f.Position = pos
	f.BackgroundColor3 = TICK
	f.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 12, 35)
	stroke.Transparency = 0.3
	stroke.Parent = f
	f.Parent = parent
end

local function buildCrosshair()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.IgnoreGuiInset = true -- GetMouseLocation is in full-screen pixels
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	cross = Instance.new("Frame")
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Size = UDim2.fromOffset(26, 26)
	cross.BackgroundTransparency = 1
	cross.Parent = gui
	tick(cross, Vector2.new(2, 7), UDim2.new(0.5, 0, 0, 3))
	tick(cross, Vector2.new(2, 7), UDim2.new(0.5, 0, 1, -3))
	tick(cross, Vector2.new(7, 2), UDim2.new(0, 3, 0.5, 0))
	tick(cross, Vector2.new(7, 2), UDim2.new(1, -3, 0.5, 0))
	tick(cross, Vector2.new(3, 3), UDim2.fromScale(0.5, 0.5))
end

local function revealOpen(): boolean
	local hatch = player.PlayerGui:FindFirstChild("Hatchery")
	return hatch ~= nil and hatch:FindFirstChild("Reveal") ~= nil
end

local function step()
	local free = Menus.needsCursor() or revealOpen()
	local lock = Aim.locked and not free
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if lock then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		gameSettings.RotationType = Enum.RotationType.CameraRelative
	elseif wasLocked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		gameSettings.RotationType = Enum.RotationType.MovementRelative
	end
	wasLocked = lock
	-- after a respawn the engine leaves the camera Fixed at the death spot: hand it back to the new character
	local cam = workspace.CurrentCamera
	if hum and hum.Health > 0 and cam.CameraType == Enum.CameraType.Fixed then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end
	if hum then
		local target = if lock then SHOULDER else Vector3.zero
		hum.CameraOffset = hum.CameraOffset:Lerp(target, 0.2)
	end
	local mouse = UserInputService.MouseEnabled
	UserInputService.MouseIconEnabled = free or not mouse
	cross.Visible = mouse and not free
	if cross.Visible then
		local pos = if lock
			then workspace.CurrentCamera.ViewportSize / 2
			else UserInputService:GetMouseLocation()
		cross.Position = UDim2.fromOffset(pos.X, pos.Y)
	end
end

function Aim.start()
	buildCrosshair()
	Input.Pressed:Connect(function(verb)
		if verb == "AimLock" then
			Aim.locked = not Aim.locked
			Menus.toast(if Aim.locked then "Shift lock on  (Q)" else "Shift lock off  (Q)", nil, 1.5)
		end
	end)
	RunService:BindToRenderStep("MysticalAim", Enum.RenderPriority.Camera.Value + 1, step)
end

return Aim
