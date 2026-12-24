--!strict
-- Your team at a glance, left of the ability bar: a portrait per companion with health, signature cooldown, level
-- and, for a fallen one, the seconds until it returns. Health and cooldowns are read from the companion models'
-- attributes (live); the "companions" snapshot fills in whoever isn't in the world. Display only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local RarityConfig = require(Shared.Config.Rarity)
local CompanionDefs = require(Shared.Content.Companions)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureView = require(script.Parent.CreatureView)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local player = Players.LocalPlayer :: Player

local PORTRAIT = 48
local GAP = 7
local HEIGHT = PORTRAIT + 15
local RIGHT_EDGE = -205 -- from the screen centre: clear of the health bar and abilities
local BOTTOM = -62
local LOW = 0.3

type Portrait = {
	id: string,
	frame: Frame,
	view: ViewportFrame?,
	hp: Frame,
	cooldown: Frame,
	shade: Frame,
	timer: TextLabel,
	ready: Frame,
	lastHp: number,
	wasReady: boolean,
	cooldownLength: number,
}

local CompanionHud = {}
local row: Frame
local portraits: { Portrait } = {}
local builtFor = ""
local snapshotAt = 0

-- A still picture of the creature (no turning camera: it only renders when it changes).
local function picture(parent: Frame, speciesId: string): ViewportFrame?
	local species: any = (SpeciesDefs :: any)[speciesId]
	local folder = ReplicatedStorage:FindFirstChild("CreatureDisplays")
	local source: Instance? = if folder and species then folder:FindFirstChild(species.modelName) else nil
	if not source or not source:IsA("Model") then
		local name = if species then tostring(species.displayName) else "?"
		local l = UiKit.text(parent, name:sub(1, 1), {
			size = 28,
			title = true,
			align = Enum.TextXAlignment.Center,
			wrap = false,
		})
		l.Size = UDim2.fromScale(1, 1)
		return nil
	end
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(180, 170, 200)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(0.6, -1, 1)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 7)
	round.Parent = vp
	local model = source:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	-- close on the front half: heads tell species apart, tails don't. Models face -Z.
	local focus = cf.Position + Vector3.new(0, size.Y * 0.16, -size.Z * 0.12)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local distance = math.max(size.Y, size.X, size.Z * 0.6) * 1.75
	cam.CFrame = CFrame.lookAt(focus + Vector3.new(-0.55, 0.12, -1).Unit * distance, focus)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

local function bar(parent: Frame, y: number, height: number, color: Color3): Frame
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(14, 11, 20)
	back.BackgroundTransparency = 0.1
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(0, y)
	back.Size = UDim2.new(1, 0, 0, height)
	UiKit.corner(back, 3)
	back.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	UiKit.corner(fill, 3)
	fill.Parent = back
	return fill
end

local function build(id: string, rec: any, order: number): Portrait
	local tier = RarityConfig.Tiers[tonumber(rec.r) or 1] or "Common"
	local edge = UiKit.Rarity[tier] or UiKit.Color.line
	local frame = Instance.new("Frame")
	frame.Name = "Companion"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(PORTRAIT, HEIGHT)
	frame.LayoutOrder = order
	frame.Parent = row
	local face = Instance.new("Frame")
	face.BackgroundColor3 = UiKit.Color.bark:Lerp(edge, 0.16)
	face.BackgroundTransparency = 0.08
	face.BorderSizePixel = 0
	face.Size = UDim2.fromOffset(PORTRAIT, PORTRAIT)
	UiKit.corner(face, 8)
	UiKit.stroke(face, edge, if (tonumber(rec.r) or 1) >= 4 then 2.5 else 1.5)
	face.Parent = frame
	local view = picture(face, rec.s)
	local level = UiKit.text(face, tostring(rec.l or 1), {
		size = 12,
		bold = true,
		align = Enum.TextXAlignment.Right,
		wrap = false,
	})
	level.Position = UDim2.new(0, 0, 1, -16)
	level.Size = UDim2.new(1, -4, 0, 15)
	level.TextStrokeTransparency = 0.3
	level.ZIndex = 3
	local element = CreatureView.Mutations[tonumber(rec.m) or 0]
	if element then
		local dot = Instance.new("Frame")
		dot.BackgroundColor3 = CreatureView.MutationTint[element]
		dot.BorderSizePixel = 0
		dot.Position = UDim2.fromOffset(4, 4)
		dot.Size = UDim2.fromOffset(9, 9)
		dot.ZIndex = 3
		UiKit.corner(dot, 5)
		UiKit.stroke(dot, UiKit.Color.ink, 1)
		dot.Parent = face
	end
	-- signature ready: a small gold gem on the corner
	local ready = Instance.new("Frame")
	ready.AnchorPoint = Vector2.new(0.5, 0.5)
	ready.Position = UDim2.new(1, -3, 0, 3)
	ready.Size = UDim2.fromOffset(9, 9)
	ready.Rotation = 45
	ready.BackgroundColor3 = UiKit.Color.gold
	ready.BorderSizePixel = 0
	ready.ZIndex = 4
	ready.Visible = false
	UiKit.stroke(ready, UiKit.Color.ink, 1.5)
	ready.Parent = face
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = UiKit.Color.ink
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 5
	shade.Visible = false
	UiKit.corner(shade, 8)
	shade.Parent = face
	local timer = UiKit.text(shade, "", {
		size = 20,
		title = true,
		color = UiKit.Color.parchment,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	timer.Size = UDim2.fromScale(1, 1)
	timer.ZIndex = 6
	return {
		id = id,
		frame = frame,
		view = view,
		hp = bar(frame, PORTRAIT + 4, 6, UiKit.Color.xp),
		cooldown = bar(frame, PORTRAIT + 12, 3, UiKit.Color.violet),
		shade = shade,
		timer = timer,
		ready = ready,
		lastHp = 1,
		wasReady = true,
		cooldownLength = math.max(1, CompanionDefs.get(rec.s).signature.cooldown),
	}
end

-- Rebuilds the portraits when the team, a level or a rarity changed (not on every snapshot).
local function rebuild(snap: any)
	snapshotAt = os.clock()
	local seeds = snap.seeds
	local team = seeds and seeds.team
	local out: { { id: string, rec: any } } = {}
	local key = ""
	if team and type(team.active) == "table" then
		local byId: { [string]: any } = {}
		for _, c in seeds.creatures or {} do
			byId[c.id] = c
		end
		for i, id in team.active do
			local rec = byId[id]
			if rec and i <= (tonumber(team.slots) or 1) then
				table.insert(out, { id = id, rec = rec })
				key ..= `{id}:{rec.l}:{rec.r}|`
			end
		end
	end
	if key == builtFor then
		return
	end
	builtFor = key
	for _, p in portraits do
		p.frame:Destroy()
	end
	table.clear(portraits)
	for i, entry in out do
		table.insert(portraits, build(entry.id, entry.rec, i))
	end
	row.Visible = #portraits > 0
end

local models: { [string]: Model } = {}
local function findModels()
	table.clear(models)
	for _, m in CollectionService:GetTagged("Companion") do
		if
			m:IsA("Model")
			and m:GetAttribute("OwnerId") == player.UserId
			and m:GetAttribute("State") ~= "Dead"
		then
			local id = m:GetAttribute("CreatureId")
			if type(id) == "string" then
				models[id] = m
			end
		end
	end
end

local function snapshotOf(id: string): any
	local section = State.current.companions
	if section and type(section.list) == "table" then
		for _, e in section.list do
			if e.id == id then
				return e
			end
		end
	end
	return nil
end

local function refresh(p: Portrait)
	local model = models[p.id]
	local hp, maxHp, left = 0, 1, 0
	local down: number? = nil
	if model and model.Parent then
		hp = tonumber(model:GetAttribute("HP")) or 0
		maxHp = tonumber(model:GetAttribute("MaxHP")) or 1
		left = (tonumber(model:GetAttribute("SignatureAt")) or 0) - Workspace:GetServerTimeNow()
	else
		local e = snapshotOf(p.id)
		local since = os.clock() - snapshotAt
		if e and type(e.down) == "number" then
			down = math.max(0, e.down - since)
		elseif e then
			hp, maxHp = tonumber(e.hp) or 0, tonumber(e.maxHp) or 1
			left = (tonumber(e.cd) or 0) - since
		end
	end
	local f = math.clamp(hp / math.max(1, maxHp), 0, 1)
	if math.abs(f - p.lastHp) > 0.004 then
		if f < p.lastHp then
			p.hp.BackgroundColor3 = UiKit.Color.parchment -- a short blink on every hit
		end
		TweenService:Create(p.hp, TweenInfo.new(0.2), {
			Size = UDim2.fromScale(f, 1),
			BackgroundColor3 = if f < LOW then UiKit.Color.health else UiKit.Color.xp,
		}):Play()
		p.lastHp = f
	end
	p.shade.Visible = down ~= nil
	if p.view then
		p.view.ImageTransparency = if down then 0.5 else 0
	end
	if down then
		p.timer.Text = if down > 0.5 then tostring(math.ceil(down)) else ""
	end
	local ready = down == nil and left <= 0
	p.cooldown.Size = UDim2.fromScale(if down then 0 else math.clamp(1 - left / p.cooldownLength, 0, 1), 1)
	p.cooldown.BackgroundColor3 = if ready then UiKit.Color.gold else UiKit.Color.violet
	if ready ~= p.wasReady then
		p.wasReady = ready
		p.ready.Visible = ready
		if ready then
			p.ready.Size = UDim2.fromOffset(17, 17)
			TweenService:Create(p.ready, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
				Size = UDim2.fromOffset(9, 9),
			}):Play()
		end
	end
end

function CompanionHud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TeamHud" -- listed in UiScale
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	row = Instance.new("Frame")
	row.Name = "Team"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(1, 1)
	row.Position = UDim2.new(0.5, RIGHT_EDGE, 1, BOTTOM)
	row.Size = UDim2.fromOffset(5 * PORTRAIT + 4 * GAP, HEIGHT)
	row.Visible = false
	row.Parent = gui
	local layout = UiKit.list(row, GAP, true)
	local function place()
		-- phones: the left thumb is there, so the team stands over the health bar
		local compact = UiScale.compact()
		row.AnchorPoint = Vector2.new(if compact then 0.5 else 1, 1)
		row.Position = UDim2.new(0.5, if compact then 0 else RIGHT_EDGE, 1, if compact then -50 else BOTTOM)
		layout.HorizontalAlignment = if compact
			then Enum.HorizontalAlignment.Center
			else Enum.HorizontalAlignment.Right
	end
	UiScale.Changed:Connect(place)
	place()
	State.Changed:Connect(rebuild)
	if State.current and State.current.seeds then
		rebuild(State.current)
	end
	-- creature pictures may arrive after the first snapshot (they are published once the server has started)
	ReplicatedStorage.ChildAdded:Connect(function(child)
		if child.Name == "CreatureDisplays" then
			task.wait(1)
			builtFor = ""
			rebuild(State.current)
		end
	end)
	while true do
		task.wait(0.12)
		if #portraits > 0 then
			findModels()
			for _, p in portraits do
				refresh(p)
			end
		end
	end
end

return CompanionHud
