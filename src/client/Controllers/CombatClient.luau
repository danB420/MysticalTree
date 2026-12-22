--!strict
-- Sends attack requests and plays combat feedback. Presentation only: the server decides hits.
-- Swing arc, hit flash and damage numbers are PLACEHOLDER VFX until the art pass.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local WeaponDefs = require(Shared.Content.Weapons)
local FxConfig = require(Shared.Config.Fx)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Targeting = require(script.Parent.Targeting)
local State = require(script.Parent.State)
local Stats = require(Shared.Logic.Stats)

local player = Players.LocalPlayer :: Player
local SWING_COLOR = Color3.fromRGB(190, 150, 255)

-- The weapon a character holds (server sets attribute WeaponId), for colours and sounds.
local function weaponOfChar(char: Instance?): any
	local id = char and char:GetAttribute("WeaponId")
	return WeaponDefs[id :: any] or WeaponDefs.w_sword_starter
end

local CombatClient = {}
-- Other controllers (hint, hatchery crack mode) set these to take over a verb.
CombatClient.blocked = { Attack = false, Signature = false } :: { [string]: boolean }
-- Fires with each kill reward event (Hud tallies the trip summary from it).
CombatClient.Rewarded = Instance.new("BindableEvent")
-- Bow draw amount 0..1 while the attack is held (nil = not drawing); Aim draws it at the crosshair.
CombatClient.charge = nil :: number?

local function rootOf(model: Instance?): BasePart?
	if not model or not model:IsA("Model") then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function swingFx(char: Model, combo: number)
	local root = rootOf(char)
	if not root then
		return
	end
	local weapon = weaponOfChar(char)
	local color: Color3 = weapon.fxColor or SWING_COLOR
	local heavy = combo == 3
	local len = weapon.basic.range
	Fx.sound("swing", root.Position, if heavy then 1.3 else 1)
	local pivot = Instance.new("Part")
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Material = Enum.Material.Neon
	pivot.Color = color
	pivot.Transparency = 0.35
	pivot.CastShadow = false
	pivot.Size = Vector3.new(0.15, if heavy then 0.5 else 0.25, len)
	local half = math.rad((weapon.arcDegrees or 110) / 2)
	local dir = if combo % 2 == 0 then -1 else 1
	local base = root.CFrame * CFrame.new(0, 0.4, 0)
	local function at(angle: number): CFrame
		return base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -len / 2)
	end
	pivot.CFrame = at(half * dir)
	pivot.Parent = workspace
	local value = Instance.new("NumberValue")
	value.Value = half * dir
	local lastGhost = 0
	value.Changed:Connect(function(a)
		local r = rootOf(char)
		if r then
			base = r.CFrame * CFrame.new(0, 0.4, 0)
		end
		pivot.CFrame = at(a)
		-- afterimages along the sweep read as a crescent trail
		local now = os.clock()
		if now - lastGhost > 0.012 then
			lastGhost = now
			local g = pivot:Clone()
			g.Transparency = 0.55
			g.Size = Vector3.new(0.1, pivot.Size.Y * 0.8, len * 0.55)
			g.CFrame = at(a) * CFrame.new(0, 0, -len * 0.2)
			g.Parent = workspace
			TweenService:Create(g, TweenInfo.new(0.14), { Transparency = 1 }):Play()
			Debris:AddItem(g, 0.16)
		end
	end)
	if heavy then
		Fx.groundRing(root.Position - Vector3.new(0, 2.6, 0), len * 0.9, color, 0.35)
	end
	local info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(value, info, { Value = -half * dir }):Play()
	TweenService:Create(pivot, TweenInfo.new(0.22), { Transparency = 1 }):Play()
	Debris:AddItem(pivot, 0.25)
	Debris:AddItem(value, 0.25)
end

local function flash(model: Instance, color: Color3, seconds: number)
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.45
	h.OutlineColor = color
	h.OutlineTransparency = 0.2
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	Debris:AddItem(h, seconds)
end

local function fadeOut(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
		end
	end
end

-- Telegraph markers (GDD: readable, heavy attacks more pronounced, no generic red circles):
-- a dim gold area shows where it lands, a brighter fill grows to the edge as the windup runs out.
local TELL_COLOR = Color3.fromRGB(255, 186, 72)
local TELL_FILL = Color3.fromRGB(255, 225, 140)

local function groundY(pos: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local world = workspace:FindFirstChild("World")
	local creatures = world and world:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else pos.Y
end

local function flatPart(color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	-- not Neon: bloom turns neon markers white and glaring at night; a matte gold reads better
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	p.Parent = workspace
	return p
end

local function ringMarker(
	pos: Vector3,
	radius: number,
	duration: number,
	areaColor: Color3?,
	fillColor: Color3?
)
	local y = groundY(pos) + 0.12
	local base = CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local area = flatPart(areaColor or TELL_COLOR, 0.55, Enum.PartType.Cylinder)
	area.Size = Vector3.new(0.1, radius * 2, radius * 2)
	area.CFrame = base
	local fill = flatPart(fillColor or TELL_FILL, 0.3, Enum.PartType.Cylinder)
	fill.Size = Vector3.new(0.12, 0.2, 0.2)
	fill.CFrame = base * CFrame.new(0.02, 0, 0)
	TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.12, radius * 2, radius * 2),
	}):Play()
	Debris:AddItem(area, duration + 0.1)
	Debris:AddItem(fill, duration + 0.1)
end

local function laneMarker(pos: Vector3, dir: Vector3, length: number, width: number, duration: number)
	local y = groundY(pos) + 0.12
	local origin = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X + dir.X, y, pos.Z + dir.Z))
	local area = flatPart(TELL_COLOR, 0.55)
	area.Size = Vector3.new(width, 0.1, length)
	area.CFrame = origin * CFrame.new(0, 0, -length / 2)
	local fill = flatPart(TELL_FILL, 0.3)
	fill.Size = Vector3.new(width, 0.12, 0.2)
	fill.CFrame = origin * CFrame.new(0, 0.01, -0.1)
	TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = Vector3.new(width, 0.12, length),
		CFrame = origin * CFrame.new(0, 0.01, -length / 2),
	}):Play()
	Debris:AddItem(area, duration + 0.1)
	Debris:AddItem(fill, duration + 0.1)
end

local function impactFx(pos: Vector3, radius: number)
	local y = groundY(pos) + 0.15
	local ring = flatPart(Color3.fromRGB(255, 240, 200), 0.3, Enum.PartType.Cylinder)
	ring.Size = Vector3.new(0.15, 1, 1)
	ring.CFrame = CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
	TweenService:Create(ring, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
		Size = Vector3.new(0.15, radius * 2.2, radius * 2.2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.35)
end

local function beamFx(from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	if len < 0.5 then
		return
	end
	local tongue = flatPart(Color3.fromRGB(235, 110, 170), 0.1)
	tongue.Material = Enum.Material.SmoothPlastic
	tongue.Size = Vector3.new(0.5, 0.5, len)
	tongue.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	TweenService:Create(tongue, TweenInfo.new(0.25), { Transparency = 1 }):Play()
	Debris:AddItem(tongue, 0.3)
end

local function projectileFx(from: Vector3, to: Vector3, duration: number, radius: number)
	ringMarker(to, radius, duration)
	local orb = flatPart(Color3.fromRGB(120, 230, 90), 0.1, Enum.PartType.Ball)
	orb.Size = Vector3.new(1.4, 1.4, 1.4)
	orb.CFrame = CFrame.new(from)
	local light = Instance.new("PointLight")
	light.Color = orb.Color
	light.Range = 8
	light.Brightness = 1
	light.Parent = orb
	local k = Instance.new("NumberValue")
	k.Changed:Connect(function(a)
		local p = from:Lerp(to, a) + Vector3.new(0, 6 * 4 * a * (1 - a), 0)
		orb.CFrame = CFrame.new(p)
	end)
	TweenService:Create(k, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Value = 1 }):Play()
	task.delay(duration, function()
		orb:Destroy()
		k:Destroy()
		impactFx(to, radius)
	end)
end

local STATUS_TEXT: { [string]: { text: string, color: Color3 } } = {
	Stun = { text = "Stunned", color = Color3.fromRGB(255, 225, 90) },
	Slow = { text = "Slowed", color = Color3.fromRGB(120, 190, 255) },
	Poison = { text = "Poisoned", color = Color3.fromRGB(130, 230, 90) },
	Interrupt = { text = "Interrupted!", color = Color3.fromRGB(255, 255, 255) },
}

local function floatText(model: Instance, text: string, color: Color3, seconds: number)
	local anchor = rootOf(model) or (model:IsA("Model") and model.PrimaryPart) or nil
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	Debris:AddItem(gui, math.max(0.6, seconds))
end

local function onTelegraph(target: Instance, ev: any)
	local duration = tonumber(ev.duration) or 0.5
	flash(target, TELL_COLOR, duration)
	local body = rootOf(target)
	Fx.sound("telegraph", if body then body.Position else nil)
	if typeof(ev.name) == "string" then
		task.delay(duration, function()
			if target.Parent then
				Fx.creature(target, ev.name)
			end
		end)
	end
	local pos = ev.pos
	if typeof(pos) ~= "Vector3" then
		return
	end
	if ev.shape == "ring" then
		ringMarker(pos, tonumber(ev.radius) or 6, duration)
	elseif ev.shape == "lane" and typeof(ev.dir) == "Vector3" then
		laneMarker(pos, ev.dir, tonumber(ev.length) or 10, tonumber(ev.width) or 4, duration)
	end
end

-- Ability input ----------------------------------------------------------------------------------------

local pressedAt: { [string]: number } = {}
-- Hold-to-charge kinds fire on release; the rest fire on press.
local HOLD_KINDS = { Combo = true, Arrow = true }
local cooldownUntil: { [string]: number } = {}
CombatClient.Cooldown = {} :: { [string]: { untilT: number, duration: number } }

local function equippedWeapon(): any
	local char = player.Character
	local id = char and char:GetAttribute("WeaponId")
	return WeaponDefs[id :: any] or WeaponDefs.w_sword_starter
end

-- Point under the mouse (or screen centre on touch/gamepad), ignoring characters and effects.
-- With a highlighted target (Controllers/Targeting) shots go to its centre.
local function aimPoint(): Vector3?
	local target = Targeting.current
	if target and target.Parent then
		return Targeting.centre(target)
	end
	local cam = workspace.CurrentCamera
	local pos = if UserInputService.MouseEnabled
		then UserInputService:GetMouseLocation()
		else cam.ViewportSize / 2
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local wisps = workspace:FindFirstChild("SpiritWisps")
	if wisps then
		table.insert(ignore, wisps)
	end
	params.FilterDescendantsInstances = ignore
	-- only solid things count (leaves, bushes and effects don't), and the ray starts level with the player:
	-- with the shift-lock shoulder camera, anything between the camera and the player gave an aim point
	-- behind the player (dan 2026-12-20)
	params.RespectCanCollide = true
	local origin = ray.Origin
	local root = rootOf(player.Character)
	if root then
		origin += ray.Direction * math.max(0, (root.Position - ray.Origin):Dot(ray.Direction))
	end
	local hit = workspace:Raycast(origin, ray.Direction * 400, params)
	return if hit then hit.Position else origin + ray.Direction * 120
end

-- Unit direction from the chest to the point under the cursor (3D: the server flattens it for melee).
local function aimDir(): Vector3?
	local root = rootOf(player.Character)
	if not root then
		return nil
	end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local point = aimPoint()
	local dir = if point then point - origin else Vector3.zero
	if Vector3.new(dir.X, 0, dir.Z).Magnitude < 1 then
		local look = workspace.CurrentCamera.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	return dir.Unit
end

local function alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

-- Our own basic attacks are drawn here at once (no wait for the server); the server's copy of the same
-- effect is skipped for our character. Hits, damage numbers and sounds still come from the server.
local predictBasic: (ab: any, dir: Vector3, hold: number?) -> () = function() end
local lastBasicAt = -math.huge

-- Basic-attack spacing as the server counts it (weapon cooldown / Agility speed).
local function basicCooldown(ab: any): number
	local p = State.current and State.current.player
	local speed = 1
	if p and type(p.stats) == "table" then
		local ok, d = pcall(Stats.derive, p.stats, 100)
		if ok then
			speed = d.speedMult
		end
	end
	return (ab.cooldown or 0) / math.max(speed, 0.1)
end

local function use(slot: string, extra: any)
	local dir = aimDir()
	if dir and alive() then
		-- face the attack (we own our character, so turning here is instant)
		local root = rootOf(player.Character)
		local flatDir = Vector3.new(dir.X, 0, dir.Z)
		if root and flatDir.Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flatDir)
		end
		Net.fire("UseAbility", slot, dir, extra)
		if slot == "basic" then
			predictBasic(equippedWeapon().basic, dir, if type(extra) == "number" then extra else nil)
			lastBasicAt = os.clock()
		end
	end
end

-- Press kinds (wand, skull): a click always gives one shot as soon as the cooldown allows, and holding
-- keeps firing. Clicks during the cooldown are queued, not dropped.
local basicQueued = false
local basicLoop = false
local function queueBasic()
	basicQueued = true
	if basicLoop then
		return
	end
	basicLoop = true
	task.spawn(function()
		while alive() and not CombatClient.blocked.Attack do
			local w = equippedWeapon()
			if HOLD_KINDS[w.basic.kind] or not (basicQueued or pressedAt.Attack ~= nil) then
				break
			end
			if os.clock() >= lastBasicAt + basicCooldown(w.basic) then
				basicQueued = false
				use("basic", nil)
			end
			RunService.Heartbeat:Wait()
		end
		basicQueued = false
		basicLoop = false
	end)
end

-- Hold kinds (sword, bow) fire on release; a release during the cooldown fires the moment it ends.
local function releaseBasic(hold: number)
	local w = equippedWeapon()
	local wait = lastBasicAt + basicCooldown(w.basic) - os.clock()
	if wait <= 0 then
		use("basic", hold)
	elseif wait < 0.5 then
		local id = w.id
		task.delay(wait, function()
			if equippedWeapon().id == id and not CombatClient.blocked.Attack then
				use("basic", hold)
			end
		end)
	end
end

-- Tracks a held bow draw into CombatClient.charge (no sound at full draw: dan found the chime too much).
local function drawBow(ab: any, startedAt: number)
	task.spawn(function()
		local full = ab.duration or 1
		while pressedAt.Attack == startedAt and alive() do
			CombatClient.charge = math.clamp((os.clock() - startedAt) / full, 0, 1)
			RunService.RenderStepped:Wait()
		end
		if pressedAt.Attack == nil or pressedAt.Attack == startedAt then
			CombatClient.charge = nil
		end
	end)
end

local function onPressed(verb: string)
	if CombatClient.blocked[verb] then
		return
	end
	local w = equippedWeapon()
	local now = os.clock()
	if verb == "Attack" then
		pressedAt.Attack = now
		if not HOLD_KINDS[w.basic.kind] then
			queueBasic()
		elseif w.basic.kind == "Arrow" then
			Fx.sound("bow_draw")
			drawBow(w.basic, now)
		end
	elseif verb == "Signature" then
		if now < (cooldownUntil.signature or 0) then
			Fx.sound("denied")
			return
		end
		use("signature", if w.signature.kind == "Burst" then aimPoint() else nil)
	end
end

local function onReleased(verb: string)
	if verb == "Attack" then
		CombatClient.charge = nil
	end
	if CombatClient.blocked[verb] then
		pressedAt.Attack = nil
		return
	end
	local w = equippedWeapon()
	if verb == "Attack" and pressedAt.Attack and HOLD_KINDS[w.basic.kind] then
		local hold = math.min(os.clock() - pressedAt.Attack, 9)
		pressedAt.Attack = nil
		-- the bow fires on the draw: a tap shorter than minDraw doesn't loose an arrow
		if w.basic.kind == "Arrow" and hold < (w.basic.minDraw or 0) then
			return
		end
		releaseBasic(hold)
	elseif verb == "Attack" and not HOLD_KINDS[w.basic.kind] then
		pressedAt.Attack = nil
	end
end

-- Effects ------------------------------------------------------------------------------------------------

local function streak(from: Vector3, to: Vector3, color: Color3, width: number, life: number)
	local len = (to - from).Magnitude
	if len < 0.3 then
		return
	end
	local p = flatPart(color, 0.2)
	p.Material = Enum.Material.Neon
	p.Size = Vector3.new(width, width, len)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	TweenService:Create(p, TweenInfo.new(life), { Transparency = 1 }):Play()
	Debris:AddItem(p, life + 0.05)
end

local function missile(
	from: Vector3,
	to: Vector3,
	duration: number,
	color: Color3,
	size: Vector3,
	shape: Enum.PartType?
)
	local p = flatPart(color, 0.05, shape)
	p.Material = Enum.Material.Neon
	p.Size = size
	p.CFrame = CFrame.lookAt(from, to)
	TweenService:Create(p, TweenInfo.new(math.max(duration, 0.03), Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(to, to + (to - from)),
	}):Play()
	Debris:AddItem(p, duration + 0.05)
end

local markHighlight: Highlight? = nil
local function showMark(model: Instance)
	if markHighlight then
		markHighlight:Destroy()
	end
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = Color3.fromRGB(120, 255, 170)
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = model
	markHighlight = h
end

-- Red edge flash when the local player is hurt.
local hurtGui: ScreenGui? = nil
local function hurtFlash(strength: number)
	if not hurtGui or not hurtGui.Parent then
		local g = Instance.new("ScreenGui")
		g.Name = "HurtFlash"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = -1
		g.Parent = player:WaitForChild("PlayerGui")
		for i = 0, 3 do
			local f = Instance.new("Frame")
			f.Name = "Edge"
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(200, 20, 30)
			f.BackgroundTransparency = 1
			local horiz = i < 2
			f.Size = if horiz then UDim2.fromScale(1, 0.22) else UDim2.fromScale(0.16, 1)
			f.Position = if i == 0
				then UDim2.fromScale(0, 0)
				elseif i == 1 then UDim2.fromScale(0, 0.78)
				elseif i == 2 then UDim2.fromScale(0, 0)
				else UDim2.fromScale(0.84, 0)
			local grad = Instance.new("UIGradient")
			grad.Rotation = if i == 0 then 90 elseif i == 1 then -90 elseif i == 2 then 0 else 180
			grad.Transparency = NumberSequence.new(0, 1)
			grad.Parent = f
			f.Parent = g
		end
		hurtGui = g
	end
	for _, f in (hurtGui :: ScreenGui):GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundTransparency = 1 - math.clamp(strength, 0.25, 0.7)
			TweenService:Create(f, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		end
	end
end

-- Little XP orbs that pop out of a fallen creature and fly into the player.
local function xpOrbs(pos: Vector3, count: number)
	for i = 1, count do
		local orb = Instance.new("Part")
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(0.45, 0.45, 0.45)
		orb.Anchored = true
		orb.CanCollide = false
		orb.CanQuery = false
		orb.CanTouch = false
		orb.CastShadow = false
		orb.Material = Enum.Material.Neon
		orb.Color = Color3.fromRGB(255, 215, 110)
		orb.Transparency = 0.2
		orb.Parent = workspace
		local start = pos + Vector3.new(0, 1.5, 0)
		local pop = start
			+ Vector3.new(math.random(-30, 30) / 10, 2.5 + math.random() * 2, math.random(-30, 30) / 10)
		local k = Instance.new("NumberValue")
		k.Changed:Connect(function(a)
			local r = rootOf(player.Character)
			local goal = if r then r.Position else pop
			-- first third: burst out; then home in on the player
			local p = if a < 0.35
				then start:Lerp(pop, math.sin(a / 0.35 * math.pi / 2))
				else pop:Lerp(goal, ((a - 0.35) / 0.65) ^ 2)
			orb.CFrame = CFrame.new(p)
		end)
		local life = 0.75 + i * 0.05
		TweenService:Create(k, TweenInfo.new(life, Enum.EasingStyle.Linear), { Value = 1 }):Play()
		task.delay(life, function()
			orb:Destroy()
			k:Destroy()
			if i == count then
				Fx.sound("xp")
			end
		end)
	end
end

local MAGE = Color3.fromRGB(170, 120, 255)
local ARROW = Color3.fromRGB(240, 230, 200)
local NECRO = Color3.fromRGB(120, 255, 170)

-- Own basic attacks, drawn the moment we fire (same numbers the server uses in Combat.projectile).
local predictedCombo = 0
predictBasic = function(ab: any, dir: Vector3, hold: number?)
	local char = player.Character
	local root = rootOf(char)
	if not char or not root then
		return
	end
	local w = equippedWeapon()
	local now = os.clock()
	if ab.kind == "Combo" then
		local mults = w.comboMultipliers or { 1 }
		predictedCombo = if now - lastBasicAt <= (w.comboWindow or 1) then predictedCombo % #mults + 1 else 1
		local heavy = (hold or 0) >= 0.6
		swingFx(char, if heavy then 3 else predictedCombo)
		return
	end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.1 then
		return
	end
	flatDir = flatDir.Unit
	local pitch = math.clamp(dir.Y, -0.866, 0.866)
	local aim3 = (flatDir * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)).Unit
	local reach = 1
	if ab.kind == "Arrow" then
		local full = ab.duration or 1
		local minDraw = ab.minDraw or 0
		local draw = math.clamp(hold or full, 0, full)
		local t = if full > minDraw then math.clamp((draw - minDraw) / (full - minDraw), 0, 1) else 1
		reach = 0.55 + 0.45 * t
	end
	local range = (ab.range or 40) * reach
	local dist = range
	local target = Targeting.current
	if target and target.Parent then
		dist = math.min(range, (Targeting.centre(target) - origin).Magnitude)
	end
	local to = origin + aim3 * dist
	if ab.kind == "Bolt" then
		local travel = dist / ((ab.speed or 90) * (0.6 + 0.4 * reach))
		missile(origin, to, travel, MAGE, Vector3.new(0.7, 0.7, 0.7), Enum.PartType.Ball)
		Fx.sound("shoot_bolt", origin)
	elseif ab.kind == "Arrow" then
		local travel = dist / ((ab.speed or 90) * (0.6 + 0.4 * reach))
		missile(origin, to, travel, ARROW, Vector3.new(0.15, 0.15, 2.2))
		Fx.sound("shoot_arrow", origin)
	elseif ab.kind == "Mark" then
		streak(origin, to, NECRO, 0.2, 0.25)
		Fx.sound("shoot_spirit", origin)
	end
end

function CombatClient.start()
	Input.Pressed:Connect(onPressed)
	local spawns = 0
	local function onCharacter(char: Model)
		spawns += 1
		if spawns > 1 then
			Fx.sound("player_respawn")
		end
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum then
			hum.Died:Once(function()
				Fx.sound("player_death")
			end)
		end
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	Input.Released:Connect(onReleased)
	Net.listen("CombatEvent", function(ev: any)
		if typeof(ev) ~= "table" then
			return
		end
		local target: Instance? = if typeof(ev.target) == "Instance" then ev.target else nil
		local from: Vector3? = if typeof(ev.from) == "Vector3" then ev.from else nil
		local to: Vector3? = if typeof(ev.to) == "Vector3" then ev.to else nil
		local t = ev.t
		if t == "dash" or t == "push" then
			-- our own character is client-owned: the server asks us to move it
			local root = rootOf(player.Character)
			if not root then
				return
			end
			if t == "push" and typeof(ev.vel) == "Vector3" then
				root.AssemblyLinearVelocity = ev.vel
			elseif t == "dash" and typeof(ev.dir) == "Vector3" then
				local att = Instance.new("Attachment")
				att.Parent = root
				local lv = Instance.new("LinearVelocity")
				lv.Attachment0 = att
				lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
				lv.PrimaryTangentAxis = Vector3.xAxis
				lv.SecondaryTangentAxis = Vector3.zAxis
				lv.PlaneVelocity = Vector2.new(ev.dir.X, ev.dir.Z) * (tonumber(ev.speed) or 70)
				lv.MaxForce = 1e6
				lv.RelativeTo = Enum.ActuatorRelativeTo.World
				lv.Parent = root
				local seconds = math.clamp(tonumber(ev.duration) or 0.2, 0, 1)
				Debris:AddItem(lv, seconds)
				Debris:AddItem(att, seconds)
			end
			return
		elseif t == "cooldown" then
			local d = tonumber(ev.duration) or 0
			cooldownUntil[ev.slot] = os.clock() + d
			CombatClient.Cooldown[ev.slot] = { untilT = os.clock() + d, duration = d }
			return
		elseif
			(t == "bolt" or t == "arrow" or t == "markbolt" or (t == "swing" and not ev.sig))
			and target == player.Character
		then
			return -- already drawn by predictBasic
		elseif t == "bolt" and from and to then
			missile(
				from,
				to,
				tonumber(ev.duration) or 0.2,
				MAGE,
				Vector3.new(0.7, 0.7, 0.7),
				Enum.PartType.Ball
			)
			Fx.sound("shoot_bolt", from)
			return
		elseif t == "arrow" and from and to then
			missile(from, to, tonumber(ev.duration) or 0.2, ARROW, Vector3.new(0.15, 0.15, 2.2))
			Fx.sound("shoot_arrow", from)
			return
		elseif t == "markbolt" and from and to then
			streak(from, to, NECRO, 0.2, 0.25)
			Fx.sound("shoot_spirit", from)
			return
		elseif t == "pierce" and from and to then
			streak(from, to, ARROW, 0.35, 0.4)
			Fx.sound("shoot_pierce", from)
			return
		elseif t == "wispzap" and from and to then
			streak(from, to, NECRO, 0.15, 0.15)
			Fx.sound("wisp_zap", from)
			return
		elseif t == "burst" and typeof(ev.pos) == "Vector3" then
			-- the player's own area attack wears the weapon colour (gold stays reserved for enemy telegraphs)
			local r, d = tonumber(ev.radius) or 8, tonumber(ev.duration) or 0.9
			local c: Color3 = weaponOfChar(target).fxColor
			ringMarker(ev.pos, r, d, c, c:Lerp(Color3.new(1, 1, 1), 0.4))
			local caster = rootOf(target)
			Fx.sound("cast_burst", if caster then caster.Position else ev.pos)
			task.delay(d, function()
				Fx.groundRing(ev.pos, r * 1.15, c, 0.4)
				Fx.sparks(ev.pos + Vector3.new(0, 1, 0), c, 30, 30)
				Fx.sound("arcane", ev.pos, 1.2)
			end)
			return
		elseif t == "lunge" and from and to then
			local c: Color3 = weaponOfChar(target).fxColor
			streak(from - Vector3.new(0, 2.4, 0), to - Vector3.new(0, 2.4, 0), c, 1.2, 0.45)
			Fx.sound("rising_slash", from)
		end
		if not target then
			return
		end
		if t == "swing" and target:IsA("Model") then
			swingFx(target, tonumber(ev.combo) or 1)
		elseif t == "hit" then
			local mine = target == player.Character
			local amount = tonumber(ev.amount) or 0
			if amount <= 0 then
				floatText(target, "Blocked", Color3.fromRGB(200, 220, 255), 0.6)
				return
			end
			flash(target, if mine then Color3.fromRGB(255, 60, 60) else Color3.fromRGB(255, 255, 255), 0.12)
			if mine then
				local hum = target:FindFirstChildOfClass("Humanoid")
				local frac = amount / math.max(1, if hum then hum.MaxHealth else 100)
				Fx.damageNumber(target, amount, "hurt")
				Fx.shake(FxConfig.ShakeHurt * math.clamp(frac * 6, 0.4, 1.5), 0.25)
				Fx.sound("hurt")
				hurtFlash(frac * 4)
				return
			end
			Fx.creature(target, "hurt")
			local def = WeaponDefs[ev.w :: any]
			local color: Color3 = if def then def.fxColor else Color3.new(1, 1, 1)
			local style = if ev.style == "heavy" then "heavy" elseif ev.style == "sig" then "sig" else "normal"
			Fx.damageNumber(target, amount, style :: any, color)
			local anchor = rootOf(target)
			if anchor then
				local hitPos = anchor.Position + Vector3.new(0, 1, 0)
				if from then
					local d = from - hitPos
					if d.Magnitude > 0.1 then
						hitPos += d.Unit * 1.2 -- on the side facing the attacker
					end
				end
				Fx.sparks(hitPos, color, if style == "normal" then 10 else 22)
				if ev.by == player.UserId then
					-- one hit sound for every weapon (dan 2026-12-20); heavy/ability hits play it deeper
					Fx.sound(if style == "normal" then "hit" else "hit_heavy", hitPos)
				end
			end
			if ev.by == player.UserId then
				Fx.hitStop(target, if style == "normal" then FxConfig.HitStop else FxConfig.HitStopHeavy)
				if style ~= "normal" then
					Fx.shake(FxConfig.ShakeHeavy, 0.18)
				end
			end
		elseif t == "telegraph" then
			onTelegraph(target, ev)
		elseif t == "impact" and typeof(ev.pos) == "Vector3" then
			impactFx(ev.pos, tonumber(ev.radius) or 6)
		elseif t == "beam" and from and to then
			beamFx(from, to)
		elseif t == "projectile" and from and to then
			projectileFx(from, to, tonumber(ev.duration) or 0.5, tonumber(ev.radius) or 4)
			task.delay(tonumber(ev.duration) or 0.5, function()
				Fx.creature(target, "land", to)
			end)
		elseif t == "status" or t == "interrupt" then
			local info = STATUS_TEXT[if t == "interrupt" then "Interrupt" else tostring(ev.kind)]
			if info then
				flash(target, info.color, 0.25)
				floatText(target, info.text, info.color, tonumber(ev.duration) or 0.8)
			end
			if t == "status" then
				if target == player.Character then
					Fx.sound(`status_{ev.kind}`)
				elseif ev.kind == "Slow" and target:GetAttribute("SpeciesId") then
					local r = rootOf(target)
					Fx.sound("pinned", if r then r.Position else nil)
				end
			end
		elseif t == "mark" then
			showMark(target)
		elseif t == "rally" then
			flash(target, NECRO, tonumber(ev.duration) or 6)
			floatText(target, "Rally!", NECRO, 1)
			local r = rootOf(target)
			if r then
				Fx.groundRing(r.Position - Vector3.new(0, 2.6, 0), 14, NECRO, 0.6)
				Fx.sound("spirit", r.Position, 1.3)
			end
		elseif t == "levelup" then
			floatText(target, `Level {ev.level}!`, Color3.fromRGB(255, 220, 120), 2)
			local r = rootOf(target)
			if r then
				Fx.motes(r.Position, Color3.fromRGB(255, 220, 120), 40)
				Fx.groundRing(r.Position - Vector3.new(0, 2.6, 0), 10, Color3.fromRGB(255, 220, 120), 0.8)
			end
			if target == player.Character then
				Fx.sound("level_up")
			end
		elseif t == "alert" then
			Fx.alert(target)
			Fx.creature(target, "aggro")
			if ev.player == player.UserId then
				local r = rootOf(target)
				Fx.sound("alert", if r then r.Position else nil)
			end
		elseif t == "reward" then
			local pos = if typeof(ev.pos) == "Vector3" then ev.pos else nil
			local xp = tonumber(ev.xp) or 0
			if pos then
				xpOrbs(pos, math.clamp(math.floor(xp / 4), 3, 8))
				Fx.sound("kill", pos)
			end
			if xp > 0 then
				Fx.feed("xp", "XP", Color3.fromRGB(255, 215, 110), xp)
			end
			CombatClient.Rewarded:Fire(ev)
		elseif t == "death" then
			fadeOut(target)
			Fx.creature(target, "death")
			local r = rootOf(target)
			if r then
				Fx.motes(r.Position, Color3.fromRGB(190, 150, 255), 24)
				Fx.groundRing(r.Position - Vector3.new(0, 2, 0), 6, Color3.fromRGB(190, 150, 255), 0.5)
			end
		end
	end)
end

return CombatClient
