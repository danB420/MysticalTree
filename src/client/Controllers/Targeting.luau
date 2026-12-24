--!strict
-- Target highlight (dan 2026-12-20): outlines the creature the player is aiming at, so it's clear which one
-- a shot or swing goes to. The target is the live creature nearest the crosshair on screen (within its
-- on-screen size plus a small margin) and within reach of the equipped weapon. CombatClient aims at the
-- target's centre, so the highlighted creature is the one that gets hit. Presentation and aim assist
-- only: the server still decides every hit.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local WeaponDefs = require(ReplicatedStorage.Shared.Content.Weapons)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local MARGIN_PX = 28 -- how far outside a creature's on-screen size the crosshair may be
local MARGIN_LOOSE = 90 -- touch and gamepad aim with the camera, so they get more help
local MIN_REACH = 30 -- melee weapons still show what they face from a little way off
local OUTLINE = Color3.fromRGB(240, 230, 255)

local Targeting = {}
Targeting.enabled = true -- Aim turns it off while a menu has the cursor
Targeting.current = nil :: Model?

local highlight: Highlight

local function reach(): number
	local char = player.Character
	local id = char and char:GetAttribute("WeaponId")
	local w = WeaponDefs[id :: any]
	if not w then
		return MIN_REACH
	end
	return math.max(w.basic.range, MIN_REACH)
end

local function aliveCreature(m: Instance): BasePart?
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then
		return nil
	end
	if m:GetAttribute("State") == "Dead" or (tonumber(m:GetAttribute("HP")) or 1) <= 0 then
		return nil
	end
	return m:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Centre of the creature's body (the root can sit low on some rigs).
function Targeting.centre(m: Model): Vector3
	local cf, size = m:GetBoundingBox()
	return cf.Position + Vector3.new(0, -size.Y * 0.1, 0)
end

-- True while the player aims with the camera centre (touch, or the last input came from a gamepad).
local function cameraAim(): boolean
	return UiScale.touch()
		or not UserInputService.MouseEnabled
		or UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
end

-- The point on screen the player aims with, in full-window pixels.
function Targeting.cursor(): Vector2
	return if cameraAim()
		then workspace.CurrentCamera.ViewportSize / 2
		else UserInputService:GetMouseLocation()
end

local function pick(): Model?
	local char = player.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myRoot then
		return nil
	end
	local cam = workspace.CurrentCamera
	-- GetMouseLocation and WorldToViewportPoint both use full-window pixels (no top bar inset)
	local cursor = Targeting.cursor()
	local margin = if cameraAim() then MARGIN_LOOSE else MARGIN_PX
	local maxDist = reach()
	local pxPerStud = (cam.ViewportSize.Y / 2) / math.tan(math.rad(cam.FieldOfView / 2))
	local best: Model? = nil
	local bestScore = math.huge
	for _, m in CollectionService:GetTagged("Creature") do
		local root = aliveCreature(m)
		if root and (root.Position - myRoot.Position).Magnitude <= maxDist then
			local model = m :: Model
			local centre = Targeting.centre(model)
			local v, onScreen = cam:WorldToViewportPoint(centre)
			if onScreen and v.Z > 0 then
				local d = (Vector2.new(v.X, v.Y) - cursor).Magnitude
				local radius = model:GetExtentsSize().Magnitude * 0.35 * pxPerStud / v.Z
				local score = d - radius
				if score <= margin and score < bestScore then
					best = model
					bestScore = score
				end
			end
		end
	end
	return best
end

local nextPick = 0

local function step()
	-- 20 Hz is plenty for a highlight
	local now = os.clock()
	if now < nextPick then
		return
	end
	nextPick = now + 0.05
	local target = if Targeting.enabled then pick() else nil
	if target == Targeting.current then
		return
	end
	Targeting.current = target
	-- a Highlight with no Adornee outlines its Parent: keep it disabled (and parented to an empty folder)
	highlight.Adornee = target
	highlight.Enabled = target ~= nil
	if target then
		highlight.FillTransparency = 1
		highlight.OutlineTransparency = 1
		TweenService
			:Create(highlight, TweenInfo.new(0.12), { FillTransparency = 0.85, OutlineTransparency = 0.15 })
			:Play()
	end
end

function Targeting.start()
	highlight = Instance.new("Highlight")
	highlight.Name = "TargetHighlight"
	highlight.FillColor = Color3.fromRGB(190, 160, 255)
	highlight.OutlineColor = OUTLINE
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.Enabled = false
	local holder = Instance.new("Folder")
	holder.Name = "TargetHighlight"
	holder.Parent = workspace
	highlight.Parent = holder
	RunService.RenderStepped:Connect(step)
end

return Targeting
