--!strict
-- Floating titles over everything in the tree hub: market, forge, vault, Wayfinder, Elder Rowan, the Soul Strands and
-- all six groves (dan 2026-12-23). A name in the title font and a short line that says what it is for.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HeartConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Heart)
local Hatchery = require(script.Parent.Hatchery)
local Heart = require(script.Parent.Heart)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local FAR, FADE = 150, 40 -- studs from the camera: gone at FAR, fading over the last FADE
local SWEEP = 1

-- how high over its spot a title floats, and the line under the name
local STATIONS: { [string]: { up: number, sub: string } } = {
	guide = { up = 7, sub = "Keeper of the Mother Tree" },
	vault = { up = 11, sub = "Keeps your Soul Seeds safe" },
	forge = { up = 13, sub = "Makes weapons stronger" },
	shop = { up = 12, sub = "Chests, food and weapons" },
	travel = { up = 14, sub = "Fast travel" },
}
local GROVE_UP = 10
local HEART_UP = 14
local STRANDS_UP = 7 -- over the ends of the strands

local STRANDS_OUT = 5 -- in front of the strands, seen from the plaza
local NAME = Color3.fromRGB(255, 218, 138) -- the title gold, lifted to read against bark

local HubTitles = {}

local player = Players.LocalPlayer :: Player

type Title = { spot: Part, name: TextLabel, sub: TextLabel, seen: boolean }
local titles: { [string]: Title } = {}
local holder: Folder

local function make(key: string): Title
	local spot = Instance.new("Part")
	spot.Name = key
	spot.Anchored = true
	spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	spot.CastShadow = false
	spot.Transparency = 1
	spot.Size = Vector3.one * 0.2
	local gui = Instance.new("BillboardGui")
	gui.Name = "HubTitle"
	local small = if UiScale.compact() then 0.62 else 1
	gui.Size = UDim2.fromOffset(360 * small, 62 * small)
	if small < 1 then
		Instance.new("UIScale", gui).Scale = small
	end
	gui.MaxDistance = FAR
	gui.LightInfluence = 0
	gui.Adornee = spot
	local function line(size: number, y: number, title: boolean, color: Color3): TextLabel
		local l = UiKit.text(gui, "", {
			size = size,
			title = title,
			color = color,
			align = Enum.TextXAlignment.Center,
			wrap = false,
		})
		l.Position = UDim2.fromOffset(0, y)
		l.TextStrokeColor3 = UiKit.Color.ink
		l.TextStrokeTransparency = 0
		return l
	end
	local t = {
		spot = spot,
		name = line(30, 0, true, NAME),
		sub = line(15, 37, false, UiKit.Color.parchment),
		seen = true,
	}
	gui.Parent = spot
	spot.Parent = holder
	titles[key] = t
	return t
end

local function set(key: string, at: Vector3, name: string, sub: string, color: Color3?)
	local t = titles[key] or make(key)
	t.seen = true
	t.spot.Position = at
	t.name.Text, t.sub.Text = name, sub
	t.name.TextColor3 = color or NAME
end

local function groves(): { Instance }
	local world = Workspace:FindFirstChild("World")
	local folder = (world and world:FindFirstChild("GroveLife")) or Workspace:FindFirstChild("GroveLife")
	return if folder then folder:GetChildren() else {}
end

-- Parts stream in and out and groves change hands, so everything is looked up again.
local function sweep()
	for _, t in titles do
		t.seen = false
	end
	for _, s in CollectionService:GetTagged("Station") do
		local panel = s:GetAttribute("Panel")
		local label = s:GetAttribute("Label")
		local def = if type(panel) == "string" then STATIONS[panel] else nil
		if def and s:IsA("BasePart") and s:IsDescendantOf(Workspace) then
			local name = if type(label) == "string" then label else s.Name
			set(`{panel} {name}`, s.Position + Vector3.new(0, def.up, 0), name, def.sub)
		end
	end
	if #CollectionService:GetTagged("TreeHeart") > 0 then
		set(
			"heart",
			HeartConfig.At + Vector3.new(0, HEART_UP, 0),
			"Heart of the Home Tree",
			if Heart.state() then "Touch it once a day for a blessing" else "Resting until tomorrow"
		)
	end
	local sum, n, low = Vector3.zero, 0, math.huge
	for _, tip in Hatchery.strandTips() do
		sum += tip.Position
		n += 1
		low = math.min(low, tip.Position.Y)
	end
	if n > 0 then
		local mid = sum / n
		mid += Vector3.new(mid.X, 0, mid.Z).Unit * STRANDS_OUT -- the Home Tree stands at the origin
		set(
			"strands",
			Vector3.new(mid.X, low + STRANDS_UP, mid.Z),
			"Soul Strands",
			"Hang a Soul Seed here to hatch it"
		)
	end
	for _, g in groves() do
		local centre = g:GetAttribute("Centre")
		if typeof(centre) ~= "Vector3" then
			continue
		end
		local owner = tonumber(g:GetAttribute("OwnerId")) or 0
		local at = centre + Vector3.new(0, GROVE_UP, 0)
		if owner == player.UserId then
			set(g.Name, at, "Your Grove", "Your creatures earn gold here", UiKit.Color.xp)
		elseif owner ~= 0 then
			set(
				g.Name,
				at,
				`{g:GetAttribute("OwnerName")}'s Grove`,
				if g:GetAttribute("Visitors") == "closed" then "Closed to visitors" else "Open to visitors"
			)
		else
			set(g.Name, at, "Quiet Grove", "Waiting for a keeper", UiKit.Color.dim)
		end
	end
	for key, t in titles do
		if not t.seen then
			t.spot:Destroy()
			titles[key] = nil
		end
	end
end

local function fade()
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, t in titles do
		local a = math.clamp(((t.spot.Position - eye).Magnitude - (FAR - FADE)) / FADE, 0, 1)
		t.name.TextTransparency, t.sub.TextTransparency = a, a
		t.name.TextStrokeTransparency, t.sub.TextStrokeTransparency = a, a
	end
end

function HubTitles.start()
	holder = Instance.new("Folder")
	holder.Name = "HubTitles"
	holder.Parent = Workspace
	RunService.RenderStepped:Connect(fade)
	while true do
		sweep()
		task.wait(SWEEP)
	end
end

return HubTitles
