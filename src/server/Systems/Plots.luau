--!strict
-- Personal groves (GDD 15/16): one protected plot per player around the Mother Tree. Creatures stationed there
-- roam as visible models and earn gold; the gold waits in a bowl on the plot until its owner collects it.
-- Time is the server's (os.time). data.income.lastCollectedAt = the moment income is counted up to, so no second
-- ever pays twice; time away pays Economy.OfflineIncomeShare, up to the cap.
-- The models are anchored and never simulated: the server only announces each walk (attributes LegFrom, LegTo,
-- LegStart, LegSpeed, State) and every client moves them smoothly (Controllers/PlotView).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Config.Economy)
local Hub = require(Shared.Config.Hub)
local RarityConfig = require(Shared.Config.Rarity)
local PlotThemes = require(Shared.Content.PlotThemes)
local SpeciesDefs = require(Shared.Content.Species)
local CreatureStats = require(Shared.Logic.CreatureStats)
local Net = require(Shared.Net.Net)
local Blessings = require(script.Parent.Blessings)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)
local Stations = require(script.Parent.Stations)
local Sync = require(script.Parent.Sync)
local Travel = require(script.Parent.Travel)
local Wallet = require(script.Parent.Wallet)

local PLOT_TAG = "Plot"
local CREATURE_TAG = "PlotCreature"
local ROAM_RADIUS = Hub.PlotRoam
local BOWL_R, BOWL_DEG = 16, 16 -- where the gold bowl stands, from the plot's front
local SIGN_R, SIGN_DEG = 20, -20
local NUGGETS = 14
local WATCH_RADIUS = 220 -- creatures only stroll while someone could see them
local WELCOME_DELAY = 8 -- seconds after loading before the "while you were away" line
local DEFAULT_THEME = "Grove"
local MUTATIONS = { "Fire", "Ice", "Poison", "Electric" }
local MUTATION_TINT: { [string]: Color3 } = {
	Fire = Color3.fromRGB(255, 140, 90),
	Ice = Color3.fromRGB(150, 210, 255),
	Poison = Color3.fromRGB(150, 255, 120),
	Electric = Color3.fromRGB(255, 240, 120),
}

type Roamer = {
	id: string,
	model: Model,
	root: BasePart,
	stand: number, -- root height above its feet
	at: Vector3, -- feet
	legEnd: number, -- server clock
	nextLeg: number,
	speed: number,
	walking: boolean,
}
type Plot = {
	index: number,
	centre: Vector3,
	folder: Folder,
	dressing: Folder,
	creatures: Folder,
	signs: { TextLabel },
	nuggets: { BasePart },
	owner: Player?,
	roamers: { [string]: Roamer },
	theme: string,
}

local Plots = {}

local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}
local ready = false
local rng = Random.new()

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

-- Income -----------------------------------------------------------------------------------------------------

-- Gold per minute of everything stationed, with what rebirths add for ever.
local function rateOf(data: any): number
	local rate = 0
	for _, id in data.plot.stationedIds do
		local c = data.creatures[id]
		if c then
			rate += CreatureStats.derive(c).Income
		end
	end
	return rate * Progression.incomeShare(data)
end

local function capOf(rate: number): number
	return rate * EconomyConfig.OfflineIncomeCapSeconds / 60
end

-- Counts income up to now. Every change of who is stationed calls this first, so time is paid at the rate it was
-- earned. share < 1 = the owner was away.
local function accrue(data: any, share: number): number
	local now = os.time()
	local income = data.income
	local last = if (income.lastCollectedAt or 0) > 0 then income.lastCollectedAt else now
	income.lastCollectedAt = now
	local dt = math.clamp(now - last, 0, EconomyConfig.OfflineIncomeCapSeconds)
	local rate = rateOf(data)
	if dt <= 0 or rate <= 0 then
		return 0
	end
	local before = income.pending
	-- a full bowl stops filling, but gold already in it never shrinks when the rate drops
	income.pending = math.max(before, math.min(capOf(rate), before + rate * dt / 60 * share))
	return income.pending - before
end

-- Plot parts -------------------------------------------------------------------------------------------------

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- A spot on the plot: r studs from the centre, deg from the front (the side away from the Mother Tree).
local function flatSpot(plot: Plot, r: number, deg: number): Vector3
	return plot.centre + Hub.polar(r, Hub.plotAngle(plot.index) + deg)
end

-- The floor of the plot under a spot, or nil where the plot has ended (plots grow at different heights: the ray starts
-- just above the pad, below the branches, and ground far under the pad doesn't count).
local function floorAt(plot: Plot, at: Vector3): Vector3?
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local skip: { Instance } = { plot.folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(Vector3.new(at.X, plot.centre.Y + 9, at.Z), Vector3.new(0, -30, 0), params)
	if
		hit
		and hit.Material ~= Enum.Material.Water
		and math.abs(hit.Position.Y - plot.centre.Y) <= Hub.PlotStep
	then
		return hit.Position
	end
	return nil
end

-- The same, moved towards the middle until there is floor.
local function onGround(plot: Plot, at: Vector3): Vector3
	local out = at - plot.centre
	for i = 0, 4 do
		local hit = floorAt(plot, plot.centre + out * (1 - i * 0.12))
		if hit then
			return hit
		end
	end
	return Vector3.new(at.X, plot.centre.Y, at.Z)
end

local function kitModel(name: string): Model?
	local kit = ServerStorage:FindFirstChild("HubKit")
	local m = kit and kit:FindFirstChild(name)
	return if m and m:IsA("Model") then m:Clone() else nil
end

local function signLabel(board: BasePart, face: Enum.NormalId): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.6
	gui.MaxDistance = 90
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.04, 0.12)
	label.Size = UDim2.fromScale(0.92, 0.76)
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(246, 226, 178)
	label.TextStrokeColor3 = Color3.fromRGB(44, 30, 22)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	return label
end

local function buildSign(plot: Plot)
	local ground = onGround(plot, flatSpot(plot, SIGN_R, SIGN_DEG))
	local cf = CFrame.lookAt(ground, Vector3.new(plot.centre.X, ground.Y, plot.centre.Z))
	local art = kitModel("ClaimPost")
	if art then -- a leaf on a sprouting root carries the name
		art.Name = "NameSign"
		art:PivotTo(cf)
		local spot = art:FindFirstChild("Sign", true)
		local size = art:GetAttribute("SignSize")
		if spot and spot:IsA("Attachment") and typeof(size) == "Vector2" then
			local face = part(
				art,
				"Board",
				Vector3.new(size.X, size.Y, 0.05),
				CFrame.new(spot.WorldPosition) * cf.Rotation,
				Color3.new(1, 1, 1)
			)
			face.Transparency = 1
			table.insert(plot.signs, signLabel(face, Enum.NormalId.Front))
			art.Parent = plot.folder
			return
		end
		art:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "NameSign"
	local wood, dark = Color3.fromRGB(122, 90, 62), Color3.fromRGB(84, 60, 44)
	part(
		model,
		"PostL",
		Vector3.new(0.5, 5.4, 0.5),
		cf * CFrame.new(-2.7, 2.4, 0) * CFrame.Angles(0, 0, 0.05),
		dark,
		Enum.Material.Wood
	)
	part(
		model,
		"PostR",
		Vector3.new(0.5, 5, 0.5),
		cf * CFrame.new(2.7, 2.3, 0) * CFrame.Angles(0, 0.2, -0.04),
		dark,
		Enum.Material.Wood
	)
	local board = part(
		model,
		"Board",
		Vector3.new(6.4, 2.1, 0.35),
		cf * CFrame.new(0, 3.7, -0.1),
		wood,
		Enum.Material.Wood
	)
	part(model, "Rail", Vector3.new(6.8, 0.3, 0.5), cf * CFrame.new(0, 4.85, -0.1), dark, Enum.Material.Wood)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		table.insert(plot.signs, signLabel(board, face))
	end
	model.Parent = plot.folder
end

-- A hollowed stump that fills with gold nuggets.
local function buildBowl(plot: Plot)
	local ground = onGround(plot, flatSpot(plot, BOWL_R, BOWL_DEG))
	local model = Instance.new("Model")
	model.Name = "GoldBowl"
	local bark, inner = Color3.fromRGB(100, 74, 54), Color3.fromRGB(166, 128, 86)
	local flip = CFrame.Angles(0, 0, math.pi / 2)
	local art = kitModel("IncomeBowl") -- a flower grown on roots; the stump below then only carries light and gold
	local brim = 0
	if art then
		art:PivotTo(CFrame.new(ground))
		art.Parent = model
		local spot = art:FindFirstChild("Gold", true)
		brim = if spot and spot:IsA("Attachment") then spot.WorldPosition.Y - ground.Y - 1.75 else 0
	end
	local base = CFrame.new(ground + Vector3.new(0, brim, 0))
	local stump = part(
		model,
		"Stump",
		Vector3.new(1.7, 3.4, 3.4),
		base * CFrame.new(0, 0.7, 0) * flip,
		bark,
		Enum.Material.Wood
	)
	stump.Shape = Enum.PartType.Cylinder
	local heart = part(
		model,
		"Heart",
		Vector3.new(0.1, 2.7, 2.7),
		base * CFrame.new(0, 1.56, 0) * flip,
		inner,
		Enum.Material.Wood
	)
	heart.Shape = Enum.PartType.Cylinder
	stump.Transparency = if art then 1 else 0
	heart.Transparency = stump.Transparency
	for i = 1, if art then 0 else 6 do -- bark rim and little roots
		local a = CFrame.Angles(0, i / 6 * math.pi * 2, 0)
		part(
			model,
			"Rim",
			Vector3.new(1.75, 0.5, 0.4),
			base * a * CFrame.new(0, 1.7, 1.5),
			bark,
			Enum.Material.Wood
		)
		if i % 2 == 0 then
			part(
				model,
				"Root",
				Vector3.new(0.7, 0.7, 1.7),
				base * a * CFrame.new(0, 0.25, 1.9) * CFrame.Angles(0.35, 0, 0),
				bark,
				Enum.Material.Wood
			)
		end
	end
	for i = 1, NUGGETS do
		local layer = if i <= 7 then 0 elseif i <= 12 then 1 else 2
		local a = i * 2.4
		local r = (if layer == 0 then 0.85 elseif layer == 1 then 0.55 else 0.2) * (if i == 1 then 0 else 1)
		local n = part(
			model,
			"Nugget",
			Vector3.new(0.62, 0.4, 0.52),
			base
				* CFrame.new(math.cos(a) * r, 1.8 + layer * 0.34, math.sin(a) * r)
				* CFrame.Angles(i * 0.7, i * 1.9, i * 0.5),
			if i % 3 == 0 then Color3.fromRGB(255, 214, 110) else Color3.fromRGB(230, 176, 72)
		)
		n.Transparency = 1
		table.insert(plot.nuggets, n)
	end
	local light = Instance.new("PointLight")
	light.Name = "Gleam"
	light.Color = Color3.fromRGB(255, 206, 110)
	light.Range = 9
	light.Brightness = 0
	light.Parent = stump
	model.PrimaryPart = stump
	model.Parent = plot.folder
	plot.folder:SetAttribute("BowlAt", ground + Vector3.new(0, 1.8 + brim, 0))
end

-- How full the bowl looks: the first coins show early, the brim means the cap is near.
local function showGold(plot: Plot)
	local data = plot.owner and PlayerData.get(plot.owner)
	local shown = 0
	if data and data.income.pending >= 1 then
		local cap = math.max(1, capOf(rateOf(data)))
		shown = math.clamp(math.ceil(math.sqrt(data.income.pending / cap) * NUGGETS), 1, NUGGETS)
	end
	for i, n in plot.nuggets do
		n.Transparency = if i <= shown then 0 else 1
	end
	local stump = plot.folder:FindFirstChild("GoldBowl")
	local light = stump and stump:FindFirstChild("Gleam", true)
	if light and light:IsA("PointLight") then
		light.Brightness = shown / NUGGETS * 0.8
	end
end

-- Dressings --------------------------------------------------------------------------------------------------

local function dressingModel(names: { string }): Model?
	for _, name in names do
		for _, kitName in { "HubKit", "ForestKit" } do
			local kit = ServerStorage:FindFirstChild(kitName)
			local m = kit and kit:FindFirstChild(name)
			if m and m:IsA("Model") then
				return m
			end
		end
	end
	return nil
end

-- Plain part shapes in the forest's colours, for props whose model isn't in the kits.
local function fallbackProp(shape: string, cf: CFrame, s: number): Model
	local m = Instance.new("Model")
	m.Name = "Dressing"
	local rock = Color3.fromRGB(112, 114, 112)
	local moss = Color3.fromRGB(98, 126, 74)
	local wood = Color3.fromRGB(104, 78, 56)
	if shape == "rock" then
		part(
			m,
			"Rock",
			Vector3.new(5, 3.4, 4) * s,
			cf * CFrame.new(0, 0.9 * s, 0) * CFrame.Angles(0.3, 0.5, 0.2),
			rock,
			Enum.Material.Slate
		)
		part(
			m,
			"Moss",
			Vector3.new(4, 1, 3.4) * s,
			cf * CFrame.new(0, 2.4 * s, 0) * CFrame.Angles(0.3, 0.5, 0.2),
			moss,
			Enum.Material.Grass
		)
	elseif shape == "stump" then
		local p = part(
			m,
			"Stump",
			Vector3.new(3, 5, 5) * s,
			cf * CFrame.new(0, 1.2 * s, 0) * CFrame.Angles(0, 0, math.pi / 2),
			wood,
			Enum.Material.Wood
		)
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "bush" then
		for i = 1, 3 do
			part(
				m,
				"Leaves",
				Vector3.new(3, 2.2, 2.6) * s,
				cf
					* CFrame.new((i - 2) * 1.5 * s, (if i == 2 then 1.3 else 0.8) * s, (i % 2) * 0.8 * s)
					* CFrame.Angles(i * 0.4, i, 0.2),
				moss:Lerp(Color3.fromRGB(70, 98, 60), i / 4)
			)
		end
	elseif shape == "flowers" then
		for i = 1, 6 do
			local a = i * 1.9
			local at = cf
				* CFrame.new(math.cos(a) * 1.2 * s, 0, math.sin(a) * 1.2 * s)
				* CFrame.Angles(0.12, i, 0.1)
			part(m, "Stem", Vector3.new(0.12, 1.2 * s, 0.12), at * CFrame.new(0, 0.6 * s, 0), moss)
			part(
				m,
				"Bloom",
				Vector3.new(0.6, 0.35, 0.6) * s,
				at * CFrame.new(0, 1.3 * s, 0),
				if i % 2 == 0 then Color3.fromRGB(244, 236, 224) else Color3.fromRGB(226, 158, 198)
			)
		end
	elseif shape == "mushroom" then
		local stem = part(
			m,
			"Stem",
			Vector3.new(11 * s, 1.8 * s, 1.8 * s),
			cf * CFrame.new(0, 5 * s, 0) * CFrame.Angles(0, 0, math.pi / 2 + 0.06),
			Color3.fromRGB(214, 206, 188)
		)
		stem.Shape = Enum.PartType.Cylinder
		for i = 1, 2 do
			local c = part(
				m,
				"Cap",
				Vector3.new(1.4, 9 - i * 2.6, 9 - i * 2.6) * s,
				cf * CFrame.new(0, (9.6 + i * 1.2) * s, 0) * CFrame.Angles(0, 0, math.pi / 2 + 0.06),
				Color3.fromRGB(92, 178, 172)
			)
			c.Shape = Enum.PartType.Cylinder
		end
	elseif shape == "lantern" then
		part(
			m,
			"Post",
			Vector3.new(0.5, 7, 0.5) * s,
			cf * CFrame.new(0, 3.4 * s, 0) * CFrame.Angles(0, 0.4, 0.04),
			wood,
			Enum.Material.Wood
		)
		part(
			m,
			"Arm",
			Vector3.new(0.35, 0.35, 2) * s,
			cf * CFrame.new(0, 6.6 * s, -0.7 * s),
			wood,
			Enum.Material.Wood
		)
		part(
			m,
			"Glass",
			Vector3.new(0.9, 1.2, 0.9) * s,
			cf * CFrame.new(0, 5.7 * s, -1.4 * s),
			Color3.fromRGB(255, 214, 140)
		)
		part(
			m,
			"Lid",
			Vector3.new(1.3, 0.3, 1.3) * s,
			cf * CFrame.new(0, 6.4 * s, -1.4 * s),
			Color3.fromRGB(70, 62, 60)
		)
	else -- standing stone
		part(
			m,
			"Stone",
			Vector3.new(2.4, 6.4, 1.5) * s,
			cf * CFrame.new(0, 2.8 * s, 0) * CFrame.Angles(0.05, 0, -0.05),
			rock,
			Enum.Material.Slate
		)
		local cap = Instance.new("WedgePart")
		cap.Name = "Cap"
		cap.Anchored, cap.CanCollide, cap.CanTouch, cap.CanQuery = true, false, false, false
		cap.Material = Enum.Material.Slate
		cap.Color = rock
		cap.Size = Vector3.new(2.4, 1.4, 1.5) * s
		cap.CFrame = cf
			* CFrame.new(0, 2.8 * s, 0)
			* CFrame.Angles(0.05, 0, -0.05)
			* CFrame.new(0, 3.9 * s, 0)
		cap.Parent = m
		part(
			m,
			"Rune",
			Vector3.new(0.7, 0.7, 0.1) * s,
			cf * CFrame.new(0, 4 * s, -0.78 * s) * CFrame.Angles(0.05, 0, math.pi / 4),
			Color3.fromRGB(150, 232, 214)
		)
	end
	return m
end

local function dress(plot: Plot, themeId: string)
	if plot.theme == themeId then
		return
	end
	plot.theme = themeId
	plot.dressing:ClearAllChildren()
	local theme = PlotThemes[themeId]
	if not theme then
		return
	end
	for _, prop in theme.props do
		local ground = onGround(plot, flatSpot(plot, prop.r, prop.deg))
		local cf = CFrame.lookAt(ground, Vector3.new(plot.centre.X, ground.Y, plot.centre.Z))
		local art = dressingModel(prop.models)
		local m: Model
		if art then
			m = art:Clone()
			m:ScaleTo(m:GetScale() * prop.scale)
			m:PivotTo(cf * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) - Vector3.new(0, 0.15, 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
				end
			end
		else
			m = fallbackProp(prop.fallback, cf, prop.scale)
		end
		if prop.light then
			local holder = part(
				m,
				"Glow",
				Vector3.one * 0.2,
				CFrame.new(ground + Vector3.new(0, prop.light.height, 0)),
				prop.light.color
			)
			holder.Transparency = 1
			local l = Instance.new("PointLight")
			l.Color = prop.light.color
			l.Range = prop.light.range
			l.Brightness = prop.light.brightness
			l.Parent = holder
		end
		m.Parent = plot.dressing
	end
end

-- Roaming creatures ------------------------------------------------------------------------------------------

local function describe(model: Model, rec: any)
	local def = SpeciesDefs[rec.s]
	local stats = CreatureStats.derive(rec)
	model:SetAttribute("SpeciesId", rec.s)
	model:SetAttribute(
		"DisplayName",
		if type(rec.n) == "string" and rec.n ~= "" then rec.n else (if def then def.displayName else rec.s)
	)
	model:SetAttribute("Rarity", (RarityConfig.Tiers :: any)[rec.r] or "Common")
	model:SetAttribute("Mutation", MUTATIONS[rec.m or 0] or "")
	model:SetAttribute("Level", rec.l)
	for _, name in CreatureStats.Names do
		model:SetAttribute(`Stat{name}`, math.floor((stats :: any)[name] * 100 + 0.5) / 100)
	end
end

local function spawnRoamer(plot: Plot, id: string, rec: any)
	local def = SpeciesDefs[rec.s]
	local lib = ServerStorage:FindFirstChild("Creatures")
	local tpl = lib and def and lib:FindFirstChild(def.modelName)
	if not tpl or not tpl:IsA("Model") or not tpl.PrimaryPart then
		return -- no model: it still earns
	end
	local model = tpl:Clone()
	local root = model.PrimaryPart :: BasePart
	local box, size = model:GetBoundingBox()
	local scale = EconomyConfig.PlotCreatureScale
	local stand = (root.Position.Y - (box.Position.Y - size.Y / 2)) * scale
	model:ScaleTo(model:GetScale() * scale)
	local tint = MUTATION_TINT[MUTATIONS[rec.m or 0] or ""]
	local skin, body = model:FindFirstChild("TintSkin"), model:FindFirstChild("Body")
	if tint and skin and body then
		skin.Parent = body
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Anchored = d == root
		elseif d:IsA("Humanoid") or d:IsA("BaseScript") then
			d:Destroy()
		elseif tint and d:IsA("SurfaceAppearance") then
			pcall(function()
				(d :: any).Color = tint
			end)
		end
	end
	model.Name = id
	local at = onGround(plot, plot.centre + Hub.polar(rng:NextNumber(3, ROAM_RADIUS), rng:NextNumber(0, 360)))
	model:PivotTo(CFrame.new(at + Vector3.new(0, stand, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	model:SetAttribute("CreatureId", id)
	model:SetAttribute("OwnerId", if plot.owner then plot.owner.UserId else 0)
	model:SetAttribute("PlotIndex", plot.index)
	model:SetAttribute("Flying", def ~= nil and def.locomotion == "Fly")
	model:SetAttribute("State", "Idle")
	describe(model, rec)
	model.Parent = plot.creatures
	CollectionService:AddTag(model, CREATURE_TAG)
	plot.roamers[id] = {
		id = id,
		model = model,
		root = root,
		stand = stand,
		at = at,
		legEnd = 0,
		nextLeg = Workspace:GetServerTimeNow() + rng:NextNumber(1, 6),
		speed = math.clamp((if def then def.walkSpeed else 8) * 0.55, 3, 7),
		walking = false,
	}
end

local function removeRoamer(plot: Plot, id: string)
	local r = plot.roamers[id]
	if r then
		plot.roamers[id] = nil
		r.model:Destroy()
	end
end

-- Stationed list and models brought in line with what the player owns and has on the team.
local function reconcile(player: Player, data: any): boolean
	local changed = false
	local list = data.plot.stationedIds
	local keep: { [string]: boolean } = {}
	for i = #list, 1, -1 do
		local id = list[i]
		if
			not data.creatures[id]
			or table.find(data.team.activeIds, id)
			or keep[id]
			or i > EconomyConfig.StationedMax
		then
			if not changed then
				accrue(data, 1) -- paid up to now at the old rate
				changed = true
			end
			table.remove(list, i)
		else
			keep[id] = true
		end
	end
	local plot = plotOf[player]
	if plot then
		for id in plot.roamers do
			if not keep[id] then
				removeRoamer(plot, id)
			end
		end
		for id in keep do
			local r = plot.roamers[id]
			if r then
				describe(r.model, data.creatures[id])
			else
				spawnRoamer(plot, id, data.creatures[id])
			end
		end
	end
	return changed
end

local function someoneNear(at: Vector3): boolean
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - at).Magnitude < WATCH_RADIUS then
			return true
		end
	end
	return false
end

local function stroll(plot: Plot, r: Roamer, now: number)
	if r.walking then
		if now >= r.legEnd then
			r.walking = false
			r.model:SetAttribute("State", "Idle")
			r.nextLeg = now + rng:NextNumber(4, 13)
		end
		return
	end
	if now < r.nextLeg then
		return
	end
	local to: Vector3? = nil
	for _ = 1, 5 do -- a spot worth walking to that nobody else stands on
		local try = plot.centre + Hub.polar(ROAM_RADIUS * math.sqrt(rng:NextNumber()), rng:NextNumber(0, 360))
		local clear = (try - r.at).Magnitude > 5
		for _, other in plot.roamers do
			if other ~= r and Vector3.new(try.X - other.at.X, 0, try.Z - other.at.Z).Magnitude < 5 then
				clear = false
			end
		end
		if clear then
			to = floorAt(plot, try)
			if to then
				break
			end
		end
	end
	if not to then
		r.nextLeg = now + 3
		return
	end
	local from = r.at
	local flatWay = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	r.at = to
	r.walking = true
	r.legEnd = now + flatWay.Magnitude / r.speed
	local up = Vector3.new(0, r.stand, 0)
	r.model:SetAttribute("LegFrom", from + up)
	r.model:SetAttribute("LegTo", to + up)
	r.model:SetAttribute("LegSpeed", r.speed)
	r.model:SetAttribute("LegStart", now)
	r.model:SetAttribute("State", "Wander")
	r.root.CFrame = CFrame.lookAt(to + up, to + up + flatWay) -- its place for anyone who arrives later
end

-- Ownership --------------------------------------------------------------------------------------------------

local function padFor(index: number): BasePart
	for _, inst in CollectionService:GetTagged(PLOT_TAG) do
		if inst:IsA("BasePart") and inst:GetAttribute("Index") == index then
			return inst
		end
	end
	-- no plots in the world yet: a plain round of grass where the tree will carry one
	local at = Hub.plotCentre(index)
	local world = Workspace:FindFirstChild("World")
	local pad = part(
		(world and world:FindFirstChild("HomeTreeHub")) or world or Workspace,
		`Plot{index}`,
		Vector3.new(1, Hub.PlotFlat * 2, Hub.PlotFlat * 2),
		CFrame.new(at.X, at.Y - 0.5, at.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(112, 138, 78),
		Enum.Material.Grass
	)
	pad.Shape = Enum.PartType.Cylinder
	pad.CanCollide = true
	pad.CanQuery = true
	pad:SetAttribute("PLACEHOLDER", true)
	pad:SetAttribute("Index", index)
	CollectionService:AddTag(pad, PLOT_TAG)
	return pad
end

-- The middle of the pad's upper face, however the part is turned.
local function topOf(pad: BasePart): Vector3
	local cf, half = pad.CFrame, pad.Size / 2
	local rise = math.abs(cf.RightVector.Y) * half.X
		+ math.abs(cf.UpVector.Y) * half.Y
		+ math.abs(cf.LookVector.Y) * half.Z
	return pad.Position + Vector3.new(0, rise, 0)
end

local function buildPlots()
	local root = Instance.new("Folder")
	root.Name = "GroveLife" -- clients find it by name (Controllers/PlotView)
	root.Parent = Workspace:FindFirstChild("World") or Workspace
	for i = 1, Hub.PlotCount do
		local pad = padFor(i)
		local folder = Instance.new("Folder")
		folder.Name = `Grove{i}`
		folder:SetAttribute("Index", i)
		folder.Parent = root
		local dressing = Instance.new("Folder")
		dressing.Name = "Dressing"
		dressing.Parent = folder
		local creatures = Instance.new("Folder")
		creatures.Name = "Creatures"
		creatures.Parent = folder
		local plot: Plot = {
			index = i,
			centre = topOf(pad),
			folder = folder,
			dressing = dressing,
			creatures = creatures,
			signs = {},
			nuggets = {},
			owner = nil,
			roamers = {},
			theme = "",
		}
		plot.centre = onGround(plot, plot.centre)
		folder:SetAttribute("Centre", plot.centre)
		plots[i] = plot
		buildSign(plot)
		buildBowl(plot)
	end
end

local function showOwner(plot: Plot)
	local owner = plot.owner
	local data = owner and PlayerData.get(owner)
	for _, label in plot.signs do
		label.Text = if owner then `{owner.DisplayName}'s Grove` else "A quiet grove"
	end
	plot.folder:SetAttribute("OwnerId", if owner then owner.UserId else 0)
	plot.folder:SetAttribute("OwnerName", if owner then owner.DisplayName else "")
	plot.folder:SetAttribute("Visitors", if data then data.plot.visitors else "open")
end

local function release(player: Player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	plotOf[player] = nil
	plot.owner = nil
	for id in plot.roamers do
		removeRoamer(plot, id)
	end
	dress(plot, "")
	showGold(plot)
	showOwner(plot)
end

local function assign(player: Player, data: any)
	if plotOf[player] or not ready or player.Parent ~= Players then
		return
	end
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plotOf[player] = plot
			break
		end
	end
	local plot = plotOf[player]
	if not plot then
		warn(`[Plots] no free plot for {player.UserId}`)
		return
	end
	if not PlotThemes[data.plot.theme] then
		data.plot.theme = DEFAULT_THEME
	end
	dress(plot, data.plot.theme)
	reconcile(player, data)
	showGold(plot)
	showOwner(plot)
	Sync.push(player)
end

local function onLoaded(player: Player, data: any)
	local earned = accrue(data, EconomyConfig.OfflineIncomeShare)
	assign(player, data)
	if earned >= 1 then
		task.delay(WELCOME_DELAY, function()
			if player.Parent == Players then
				toast(player, `While you were away, your grove gathered {math.floor(earned)} gold.`)
			end
		end)
	end
end

function Plots.indexOf(player: Player): number?
	local plot = plotOf[player]
	return if plot then plot.index else nil
end

function Plots.centreOf(player: Player): Vector3?
	local plot = plotOf[player]
	return if plot then plot.centre else nil
end

-- Actions ----------------------------------------------------------------------------------------------------

local function nearOwn(player: Player): boolean
	local plot = plotOf[player]
	local _, _, root = Character.getAlive(player)
	if not plot or not root then
		return false
	end
	local d = root.Position - plot.centre
	return Vector3.new(d.X, 0, d.Z).Magnitude <= EconomyConfig.PlotReachStuds + 6
		and math.abs(d.Y) <= EconomyConfig.PlotReachHeight + 4
end

local function station(player: Player, data: any, id: string)
	local list = data.plot.stationedIds
	if not data.creatures[id] or table.find(list, id) or not Stations.inHub(player) then
		return
	end
	if table.find(data.team.activeIds, id) then
		toast(player, "That creature is on your team. Take it off the team first.")
		return
	end
	if #list >= EconomyConfig.StationedMax then
		toast(player, `Your grove has room for {EconomyConfig.StationedMax} creatures.`)
		return
	end
	accrue(data, 1)
	table.insert(list, id)
	reconcile(player, data)
	Bus.fire("stationed", player, #list)
end

local function unstation(player: Player, data: any, id: string)
	local i = table.find(data.plot.stationedIds, id)
	if not i or not Stations.inHub(player) then
		return
	end
	accrue(data, 1)
	table.remove(data.plot.stationedIds, i)
	reconcile(player, data)
end

local function collect(player: Player, data: any)
	if not nearOwn(player) then
		return
	end
	accrue(data, 1)
	local gold = math.floor(data.income.pending)
	if gold < 1 then
		return
	end
	-- one step: out of the bowl, into the purse
	data.income.pending -= gold
	gold = math.floor(gold * Blessings.multiplier(player, "gold") + 0.5)
	Wallet.add(player, "gold", gold)
	Net.fireClient("GameEvent", player, { t = "income", gold = gold })
	Bus.fire("incomeCollected", player, gold)
	showGold(plotOf[player])
end

local function setTheme(player: Player, data: any, themeId: string)
	local theme = PlotThemes[themeId]
	local plot = plotOf[player]
	if not theme or not plot or not Stations.inHub(player) or data.plot.theme == themeId then
		return
	end
	if theme.price > 0 and not data.plot.cosmetics[themeId] then
		if not Wallet.spend(player, "gold", theme.price) then
			toast(player, "Not enough gold for that dressing.")
			return
		end
		data.plot.cosmetics[themeId] = true
	end
	data.plot.theme = themeId
	dress(plot, themeId)
end

-- Home from the hub at any time; from the wilds only without seeds, because carrying them back is the risk.
local function goHome(player: Player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	local function allowed(): boolean
		if Character.inCombat(player) then
			toast(player, "You can't go home while fighting.")
			return false
		end
		if not Stations.inHub(player) then
			local seeds = (require :: any)(script.Parent.Seeds) -- late: Seeds sits above us in the require order
			local count = if seeds.carriedCount then seeds.carriedCount(player) else 1
			if count > 0 then
				toast(player, "Soul Seeds have to be carried home on foot.")
				return false
			end
		end
		return true
	end
	if not allowed() then
		return
	end
	local ground = onGround(plot, flatSpot(plot, 12, 0))
	task.spawn(function()
		Travel.teleport(player, ground, plot.centre, function()
			return plotOf[player] == plot and allowed()
		end)
	end)
end

local function onAction(player: Player, action: string, arg: string?)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if action == "station" and arg then
		station(player, data, arg)
	elseif action == "unstation" and arg then
		unstation(player, data, arg)
	elseif action == "collect" then
		collect(player, data)
	elseif action == "visitors" and (arg == "open" or arg == "closed") then
		data.plot.visitors = arg
		local plot = plotOf[player]
		if plot then
			showOwner(plot)
		end
	elseif action == "theme" and arg then
		setTheme(player, data, arg)
	elseif action == "goHome" then
		goHome(player)
	else
		return
	end
	Sync.push(player)
end

-- Lifecycle --------------------------------------------------------------------------------------------------

function Plots.init()
	Net.on("PlotAction", function(action, arg)
		return type(action) == "string"
			and #action <= 16
			and (arg == nil or (type(arg) == "string" and #arg <= 48))
	end, onAction)
	Sync.register("plot", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local rate = rateOf(data)
		local plot = plotOf[player]
		return {
			index = if plot then plot.index else 0,
			stationed = table.clone(data.plot.stationedIds),
			max = EconomyConfig.StationedMax,
			pending = data.income.pending,
			since = data.income.lastCollectedAt, -- pending is counted up to here (os.time)
			rate = rate,
			cap = capOf(rate),
			visitors = data.plot.visitors,
			theme = data.plot.theme,
			owned = table.clone(data.plot.cosmetics),
		}
	end)
	PlayerData.Loaded:Connect(onLoaded)
	Players.PlayerRemoving:Connect(release)
	PlayerData.Reset:Connect(release)
	Bus.on("teamChanged", function(player)
		local data = PlayerData.get(player)
		if data and reconcile(player, data) then
			Sync.push(player)
		end
	end)
end

function Plots.start()
	buildPlots()
	ready = true
	for _, plot in plots do
		showOwner(plot)
	end
	for _, player in Players:GetPlayers() do -- anyone whose profile was faster than the plots
		local data = PlayerData.get(player)
		if data then
			assign(player, data)
		end
	end
	local lastTick = os.clock()
	while true do
		task.wait(1)
		local now = Workspace:GetServerTimeNow()
		for _, plot in plots do
			if next(plot.roamers) and someoneNear(plot.centre) then
				for _, r in plot.roamers do
					stroll(plot, r, now)
				end
			end
		end
		if os.clock() - lastTick >= EconomyConfig.IncomeTickSeconds then
			lastTick = os.clock()
			for player, plot in plotOf do
				local data = PlayerData.get(player)
				if data then
					accrue(data, 1)
					if reconcile(player, data) then
						Sync.push(player)
					end
					showGold(plot)
				end
			end
		end
	end
end

return Plots
