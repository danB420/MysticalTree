--!strict
-- Sprint and dash (dan 2026-12-20). The engine's sprint left with server authority, so both live here.
--   Sprint: hold Shift (L2). WalkSpeed = the server's MoveSpeed attribute (stats, slows, stun) x multiplier,
--           plus a slight FOV widen.
--   Dash:   Ctrl (B). A short burst along the move direction (or facing when standing still), with
--           afterimages, a dust ring and a whoosh. The server checks the cooldown and gives a short dodge
--           window (creature hits in it miss); other players see the same effects ("dashfx").
--   Upright: running and in the air, nothing can tip the body over (dashes into terrain, knockback, landings).
--   Swim:   the engine's character sinks like a stone and cannot rise in deep water. Holding jump lifts it,
--           otherwise it sinks slowly.
-- We own our character (Workspace.AuthorityMode Automatic), so both happen instantly on this client.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local PlayerConfig = require(Shared.Config.Player)
local DashPath = require(Shared.Logic.DashPath)
local CombatClient = require(script.Parent.CombatClient)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local WeaponAnim = require(script.Parent.WeaponAnim)

local player = Players.LocalPlayer :: Player

local GHOST_COLOR = Color3.fromRGB(190, 165, 255)
local DUST_COLOR = Color3.fromRGB(200, 190, 230)
local SPRINT_FOV = 6 -- degrees added while sprinting

local Movement = {}

local lastDash = -math.huge
local baseFov: number? = nil

-- The character controller (CCL) moves us through a ControllerManager: its BaseMoveSpeed sets the pace and
-- Humanoid.WalkSpeed / MoveDirection are not used. Read and drive that.
local cache: { char: Model?, cm: ControllerManager? } = {}
local function refresh(char: Model)
	if cache.char ~= char or not (cache.cm and cache.cm.Parent) then
		cache.char = char
		cache.cm = char:FindFirstChildWhichIsA("ControllerManager", true)
	end
end

local function controllerOf(char: Model): ControllerManager?
	refresh(char)
	return cache.cm
end

local function moveDirOf(char: Model, hum: Humanoid): Vector3
	local cm = controllerOf(char)
	local d = if cm then cm.MovingDirection else hum.MoveDirection
	return Vector3.new(d.X, 0, d.Z)
end

-- Holds the body's up axis vertical; turning left and right stays free. The controller's own balance is too weak
-- against a dash pressing the body into a slope or a root.
local upright: { root: BasePart?, align: AlignOrientation? } = {}

local function keepUpright(char: Model, hum: Humanoid)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local align = upright.align
	if upright.root ~= root or not align or not align.Parent then
		local att = Instance.new("Attachment")
		att.Name = "UprightAttachment"
		att.Axis = Vector3.yAxis
		att.Parent = root
		local a = Instance.new("AlignOrientation")
		a.Name = "Upright"
		a.Mode = Enum.OrientationAlignmentMode.OneAttachment
		a.AlignType = Enum.AlignType.PrimaryAxisParallel
		a.Attachment0 = att
		a.PrimaryAxis = Vector3.yAxis
		a.MaxTorque = 1e7
		a.Responsiveness = 200
		a.Parent = root
		upright.root, upright.align, align = root, a, a
	end
	-- not while climbing, swimming, sitting or dead: those pose the body themselves
	local cm = controllerOf(char)
	local active = cm and cm.ActiveController
	local on = hum.Health > 0
		and active ~= nil
		and (active:IsA("GroundController") or active:IsA("AirController"))
	if align and align.Enabled ~= on then
		align.Enabled = on
	end
end

-- Translucent copies of the body that fade where the character was.
local function afterimage(char: Model, delay: number)
	task.delay(delay, function()
		if not char.Parent then
			return
		end
		for _, part in char:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 then
				local p = Fx.part({
					color = GHOST_COLOR,
					size = part.Size,
					cf = part.CFrame,
					transparency = 0.55,
					life = 0.32,
				})
				Fx.tween(p, 0.3, { Transparency = 1 })
			end
		end
	end)
end

-- The look of a dash, for our own and for other players' characters.
local function dashFx(char: Model, dir: Vector3)
	WeaponAnim.dash(char, dir)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	Fx.groundRing(feet, 4, DUST_COLOR, 0.35)
	Fx.motes(feet + Vector3.new(0, 0.5, 0), DUST_COLOR, 6)
	Fx.sound("dash", root.Position, if char == player.Character then 1 else 0.7)
	for i = 0, if Fx.reduced() then 0 else 2 do
		afterimage(char, i * 0.05)
	end
end

local DASH_BODY = Vector3.new(1.4, 3, 0.8) -- without the feet: a dash runs up low roots and steps
local AFTER_DASH = 0.1 -- seconds in which the leftover upward speed is still held down

-- Every physics step of a dash: slide along walls and steep bark instead of being pushed up them.
local function steerDash(char: Model, root: BasePart, lv: LinearVelocity, dir: Vector3)
	local cfg = PlayerConfig.Dash
	local ignore: { Instance } = { char }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local started, startRise = os.clock(), root.AssemblyLinearVelocity.Y
	local wallUntil = 0
	local step: RBXScriptConnection
	step = RunService.PreSimulation:Connect(function(dt)
		local t = os.clock() - started
		if t > cfg.duration + AFTER_DASH or not root:IsDescendantOf(workspace) then
			step:Disconnect()
			return
		end
		local over = t > cfg.duration
		if not over then
			local box = CFrame.lookAlong(root.Position, dir)
			local hit = workspace:Blockcast(box, DASH_BODY, dir * DashPath.Reach, params)
			local wall = if hit then { normal = hit.Normal, distance = hit.Distance } else nil
			local v = DashPath.velocity(dir, cfg.speed, wall, dt)
			lv.PlaneVelocity = Vector2.new(v.X, v.Z)
			if v ~= dir * cfg.speed then
				wallUntil = t + AFTER_DASH
			end
		end
		local v = root.AssemblyLinearVelocity
		local most = DashPath.maxRise(cfg.speed, t < wallUntil, over, startRise)
		if v.Y > most then
			root.AssemblyLinearVelocity = Vector3.new(v.X, most, v.Z)
		end
	end)
end

local function dash()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 or char:GetAttribute("Stunned") then
		return
	end
	local cfg = PlayerConfig.Dash
	local now = os.clock()
	if now - lastDash < cfg.cooldown then
		return
	end
	lastDash = now
	local dir = moveDirOf(char, hum)
	if dir.Magnitude < 0.1 then
		local look = root.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	dir = dir.Unit
	Net.fire("Dash", dir)
	CombatClient.Cooldown.dash = { untilT = now + cfg.cooldown, duration = cfg.cooldown }

	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * cfg.speed
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	Debris:AddItem(lv, cfg.duration)
	Debris:AddItem(att, cfg.duration)
	steerDash(char, root, lv, dir)
	dashFx(char, dir)
end

-- "Dodged" pop over a character whose dash made a creature hit miss.
local function dodgeText(char: Instance)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 30)
	bb.StudsOffset = Vector3.new(0, 3.5, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = root
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 18
	l.TextColor3 = GHOST_COLOR
	l.TextStrokeTransparency = 0.4
	l.Text = "Dodged"
	l.Parent = bb
	bb.Parent = root
	TweenService:Create(bb, TweenInfo.new(0.7), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(bb, 0.75)
end

local function update()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum then
		return
	end
	keepUpright(char, hum)
	local base = char:GetAttribute("MoveSpeed")
	if type(base) ~= "number" then
		return -- server hasn't set it yet: leave the server's WalkSpeed alone
	end
	local sprinting = Input.isHeld("Sprint") and base > 0 and moveDirOf(char, hum).Magnitude > 0.1
	local want = if sprinting then base * PlayerConfig.SprintMultiplier else base
	if math.abs(hum.WalkSpeed - want) > 0.01 then
		hum.WalkSpeed = want
	end
	local cm = controllerOf(char)
	if cm and math.abs(cm.BaseMoveSpeed - want) > 0.01 then
		cm.BaseMoveSpeed = want
	end
	local cam = workspace.CurrentCamera
	baseFov = baseFov or cam.FieldOfView
	local fov = (baseFov :: number) + (if sprinting then SPRINT_FOV else 0)
	cam.FieldOfView += (fov - cam.FieldOfView) * 0.15
end

-- Roblox's keybind bar for the controller's own actions; we show ours in the HUD (dan 2026-12-20).
local function hideCclBar(gui: Instance)
	if gui.Name == "AbilitiesGui" and gui:IsA("ScreenGui") then
		gui.Enabled = false
		gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if gui.Enabled then
				gui.Enabled = false
			end
		end)
	end
end

-- After a spawn the camera stands behind the character, so the first thing a new player sees is the Home Tree.
local function lookAhead(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	for _ = 1, 3 do -- the default camera settles over the first frames
		RunService.RenderStepped:Wait()
	end
	local head = root.Position + Vector3.new(0, 2, 0)
	workspace.CurrentCamera.CFrame =
		CFrame.lookAt(head - root.CFrame.LookVector * 12 + Vector3.new(0, 1.5, 0), head)
end

-- Swimming ---------------------------------------------------------------------------------------------------------------

local RISE, SINK = 15, -5 -- studs per second
local JUMP_HELD = 0.2 -- seconds a jump request counts as held (it repeats while the button is down)
local askedUp = -math.huge
local water: { root: BasePart?, sensor: BuoyancySensor? } = {}

local function swim()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or root.Anchored then
		return
	end
	if water.root ~= root or not water.sensor then
		water.root = root
		water.sensor = root:FindFirstChildWhichIsA("BuoyancySensor")
	end
	if not water.sensor or not water.sensor.FullySubmerged then
		return
	end
	local up = os.clock() - askedUp < JUMP_HELD
		or UserInputService:IsKeyDown(Enum.KeyCode.Space) and UserInputService:GetFocusedTextBox() == nil
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA)
	local v = root.AssemblyLinearVelocity
	local y = if up then math.max(v.Y, RISE) else math.max(v.Y, SINK)
	if y ~= v.Y then
		root.AssemblyLinearVelocity = Vector3.new(v.X, y, v.Z)
	end
end

function Movement.start()
	local playerGui = player:WaitForChild("PlayerGui")
	playerGui.ChildAdded:Connect(hideCclBar)
	for _, gui in playerGui:GetChildren() do
		hideCclBar(gui)
	end
	Input.Pressed:Connect(function(verb)
		if verb == "Dash" then
			dash()
		end
	end)
	Net.listen("CombatEvent", function(ev: any)
		if type(ev) ~= "table" or typeof(ev.target) ~= "Instance" then
			return
		end
		if ev.t == "dashfx" and ev.target:IsA("Model") then
			local root = ev.target:FindFirstChild("HumanoidRootPart")
			local ahead = if root and root:IsA("BasePart") then root.CFrame.LookVector else Vector3.zAxis
			dashFx(ev.target, if typeof(ev.dir) == "Vector3" then ev.dir else ahead)
		elseif ev.t == "dodge" then
			dodgeText(ev.target)
		end
	end)
	RunService.RenderStepped:Connect(update)
	UserInputService.JumpRequest:Connect(function()
		askedUp = os.clock()
	end)
	RunService.Heartbeat:Connect(swim)
	player.CharacterAdded:Connect(lookAhead)
	if player.Character then
		task.spawn(lookAhead, player.Character)
	end
end

return Movement
