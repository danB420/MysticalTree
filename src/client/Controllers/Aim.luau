--!strict
-- Crosshair and shift-lock style aim lock (toggle, Q). Locked: the cursor is hidden and centred, the camera
-- sits over the right shoulder and the character turns with the camera, so every shot goes where the
-- crosshair points. Unlocked: the crosshair follows the mouse. Menus get the normal cursor back.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local CombatClient = require(script.Parent.CombatClient)
local Input = require(script.Parent.Input)
local Menus = require(script.Parent.Menus)
local Targeting = require(script.Parent.Targeting)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player
local gameSettings = UserSettings():GetService("UserGameSettings")

-- radians per pixel for a finger on an attack button: a bit slower than Roblox's own camera drag, to aim with
local DRAG_TURN = Vector2.new(0.013, 0.0085)
local LINGER = 1.5 -- seconds the touch crosshair stays after an attack

local SHOULDER = Vector3.new(1.75, 0.35, 0)
local TICK = Color3.fromRGB(240, 230, 255)

local Aim = {}
Aim.locked = false

local cross: Frame
local wasLocked = false
local dragged = Vector2.zero -- since the last frame
local attackedAt = -math.huge
-- the four outer ticks (and their direction from the centre) close in while an attack is held
local ticks: { { frame: Frame, dir: Vector2 } } = {}
local chargeBar: Frame
local chargeFill: Frame
local charge: number? = nil

local function tick(parent: Instance, size: Vector2, pos: UDim2): Frame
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
	return f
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
	local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
	for _, dir in dirs do
		local size = if dir.X == 0 then Vector2.new(2, 7) else Vector2.new(7, 2)
		local f = tick(cross, size, UDim2.new(0.5, dir.X * 10, 0.5, dir.Y * 10))
		table.insert(ticks, { frame = f, dir = dir })
	end
	tick(cross, Vector2.new(3, 3), UDim2.fromScale(0.5, 0.5))

	-- meter under the crosshair (bow draw, charged melee blow)
	chargeBar = Instance.new("Frame")
	chargeBar.AnchorPoint = Vector2.new(0.5, 0)
	chargeBar.Size = UDim2.fromOffset(40, 4)
	chargeBar.Position = UDim2.new(0.5, 0, 1, 10)
	chargeBar.BackgroundColor3 = Color3.fromRGB(20, 12, 35)
	chargeBar.BackgroundTransparency = 0.35
	chargeBar.BorderSizePixel = 0
	chargeBar.Visible = false
	chargeBar.Parent = cross
	Instance.new("UICorner", chargeBar).CornerRadius = UDim.new(1, 0)
	chargeFill = Instance.new("Frame")
	chargeFill.Size = UDim2.fromScale(0, 1)
	chargeFill.BackgroundColor3 = TICK
	chargeFill.BorderSizePixel = 0
	chargeFill.Parent = chargeBar
	Instance.new("UICorner", chargeFill).CornerRadius = UDim.new(1, 0)
end

local FULL = Color3.fromRGB(255, 214, 120)

-- Held attack feedback (CombatClient.charge): nil hides it, 0..1 = how far it is drawn or charged (1 = gold).
local function setCharge(alpha: number?)
	if alpha == charge then
		return
	end
	charge = alpha
	local a = alpha or 0
	local gap = 10 - 6 * a
	local full = a >= 1
	for _, t in ticks do
		t.frame.Position = UDim2.new(0.5, t.dir.X * gap, 0.5, t.dir.Y * gap)
		t.frame.BackgroundColor3 = if full then FULL else TICK
	end
	chargeBar.Visible = alpha ~= nil
	chargeFill.Size = UDim2.fromScale(a, 1)
	chargeFill.BackgroundColor3 = if full then FULL else TICK
end

local function revealOpen(): boolean
	local hatch = player.PlayerGui:FindFirstChild("Hatchery")
	return hatch ~= nil and hatch:FindFirstChild("Reveal") ~= nil
end

local turning = false
local rotation: InputAction? = nil

local function rotationAction(): InputAction?
	if not (rotation and rotation.Parent) then
		rotation = nil
		for _, root in { StarterPlayer, player } :: { Instance } do
			local found = root:FindFirstChild("CameraRotationAction", true)
			if found and found:IsA("InputAction") then
				rotation = found
				break
			end
		end
	end
	return rotation
end

-- Through Roblox's own camera, as if the finger dragged on the open screen. Writing the camera's CFrame doesn't
-- do: on phones it follows the character and undoes a sideways turn that it hasn't made itself.
local function turn(dt: number)
	local by = dragged
	dragged = Vector2.zero
	local wanted = by.Magnitude > 0 and dt > 0 and not Menus.needsCursor() and not revealOpen()
	if not wanted and not turning then
		return
	end
	turning = wanted
	local action = rotationAction()
	if action then
		-- the camera reads radians per second; it has the limits for looking up and down
		action:Fire(if wanted then by * DRAG_TURN / dt else Vector2.zero)
	end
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
	if UiScale.touch() then -- shots go to the middle of the view; shown during a fight
		if CombatClient.charge ~= nil or Input.isHeld("Attack") or Input.isHeld("Signature") then
			attackedAt = os.clock()
		end
		cross.Visible = os.clock() - attackedAt < LINGER and not free
	else
		cross.Visible = (mouse or UserInputService.GamepadEnabled) and not free
	end
	Targeting.enabled = not free
	setCharge(CombatClient.charge)
	if cross.Visible then
		local pos = if lock then workspace.CurrentCamera.ViewportSize / 2 else Targeting.cursor()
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
	Input.Dragged:Connect(function(by)
		dragged += by
	end)
	RunService:BindToRenderStep("MysticalDragAim", Enum.RenderPriority.Camera.Value - 1, turn)
	RunService:BindToRenderStep("MysticalAim", Enum.RenderPriority.Camera.Value + 1, step)
end

return Aim
