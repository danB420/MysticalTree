--!strict
-- Opening a weapon chest: it shudders, light leaks out in the rarity's colour, it bursts, and the weapon rises.
-- Click or tap to skip ahead. The server has already rolled and given the weapon (GameEvent "chest"); this only
-- shows it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local RarityConfig = require(Shared.Config.Rarity)
local Chests = require(Shared.Content.Chests)
local WeaponDefs = require(Shared.Content.Weapons)
local Forge = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local ForgeUi = require(script.Parent.ForgeUi)
local Fx = require(script.Parent.Fx)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local ChestReveal = {}

local SHAKE_SECONDS = 1.5
local LEAK_AT = 0.45 -- of the shake: the rarity colour starts to show
local C = UiKit.Color
local CENTER = Enum.TextXAlignment.Center

local window: UiKit.Window
local rng = Random.new()
local run = 0 -- raised by every new reveal, so an old animation stops
local skip = false
local goBack: (() -> ())? = nil

-- Chest model ----------------------------------------------------------------------------------------------------

type ChestView = {
	view: ViewportFrame,
	glow: BasePart,
	pose: (cf: CFrame, open: number) -> (), -- where the chest is, and how far its lid stands open (radians)
}

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = parent
	return p
end

-- The same chest that stands in the world and the shop (Assets.Chests): its front looks along -Z, attribute Hinge.
local function realChest(id: string): (Model?, Model?, Vector3)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local chests = assets and assets:FindFirstChild("Chests")
	local art = chests and chests:FindFirstChild(id)
	local copy = if art and art:IsA("Model") then art:Clone() else nil
	local lid = copy and copy:FindFirstChild("Lid")
	if not copy or not lid or not lid:IsA("Model") then
		return nil, nil, Vector3.zero
	end
	local hinge = copy:GetAttribute("Hinge")
	return copy, lid, if typeof(hinge) == "Vector3" then hinge else Vector3.new(0, 2.14, 1.65)
end

local function buildChest(parent: GuiObject, def: Chests.ChestDef): ChestView
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(150, 140, 146)
	view.LightColor = Color3.fromRGB(255, 240, 214)
	view.LightDirection = Vector3.new(-0.6, -1, -1)
	view.ZIndex = 3
	view.Parent = parent
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.Parent = view
	view.CurrentCamera = cam
	local realBody, realLid, hingeAt = realChest(def.id)
	if realBody and realLid then
		realBody:PivotTo(CFrame.new())
		local shut = CFrame.new(-hingeAt) * realLid:GetPivot()
		local size = realBody:GetExtentsSize()
		realLid.Parent = view
		local light = block(
			realBody,
			Vector3.new(size.X * 0.8, 0.12, hingeAt.Z * 1.5),
			CFrame.new(0, hingeAt.Y - 0.1, 0),
			def.glow
		)
		light.Material = Enum.Material.Neon
		light.Transparency = 1
		realBody.Parent = view
		cam.CFrame = CFrame.lookAt(Vector3.new(5, 5, 12.6), Vector3.new(0, 0.6, 0))
		local stand = CFrame.new(0, -size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		local function pose(cf: CFrame, open: number)
			local at = cf * stand;
			(realBody :: Model):PivotTo(at);
			(realLid :: Model):PivotTo(at * CFrame.new(hingeAt) * CFrame.Angles(open, 0, 0) * shut)
		end
		pose(CFrame.new(), 0)
		return { view = view, glow = light, pose = pose }
	end
	local body, lid = Instance.new("Model"), Instance.new("Model")
	local wood, trim = def.wood, def.trim
	local dark = wood:Lerp(Color3.new(0, 0, 0), 0.25)
	-- box: planks of slightly different tone, bands and corner feet
	for i = 1, 3 do
		block(
			body,
			Vector3.new(4, 0.72, 2.6),
			CFrame.new(0, -1.5 + i * 0.7, 0),
			if i == 2 then dark else wood
		)
	end
	for _, x in { -1.45, 1.45 } do
		block(body, Vector3.new(0.42, 2.3, 2.8), CFrame.new(x, -0.1, 0), trim)
		block(body, Vector3.new(0.7, 0.4, 3), CFrame.new(x, -1.3, 0), dark)
	end
	local glow = block(body, Vector3.new(3.7, 0.16, 2.3), CFrame.new(0, 0.98, 0), def.glow)
	glow.Material = Enum.Material.Neon -- inside a viewport there is no bloom to wash it out
	glow.Transparency = 1
	-- lid: a low-poly barrel top made of three facets
	for i, a in { -38, 0, 38 } do
		local r = math.rad(a)
		block(
			lid,
			Vector3.new(4.1, 0.5, 1.12),
			CFrame.new(0, 1.2 + math.cos(r) * 0.75, math.sin(r) * 1.05) * CFrame.Angles(r, 0, 0),
			if i == 2 then wood else dark
		)
		for _, x in { -1.45, 1.45 } do
			block(
				lid,
				Vector3.new(0.46, 0.6, 1.16),
				CFrame.new(x, 1.24 + math.cos(r) * 0.78, math.sin(r) * 1.07) * CFrame.Angles(r, 0, 0),
				trim
			)
		end
	end
	block(lid, Vector3.new(4.1, 0.34, 2.66), CFrame.new(0, 1.2, 0), dark)
	block(lid, Vector3.new(0.8, 0.95, 0.3), CFrame.new(0, 1.05, 1.4), trim)
	block(lid, Vector3.new(0.3, 0.36, 0.34), CFrame.new(0, 0.95, 1.42), Color3.fromRGB(40, 32, 30))
	body.WorldPivot = CFrame.new()
	lid.WorldPivot = CFrame.new(0, 1.05, -1.3) -- the hinge
	body.Parent, lid.Parent = view, view
	cam.CFrame = CFrame.lookAt(Vector3.new(4.2, 4, 10.5), Vector3.new(0, 0.5, 0))
	local hinge = lid.WorldPivot
	return {
		view = view,
		glow = glow,
		pose = function(cf: CFrame, open: number)
			body:PivotTo(cf)
			lid:PivotTo(cf * hinge * CFrame.Angles(-open, 0, 0))
		end,
	}
end

-- Burst ------------------------------------------------------------------------------------------------------------

local function rays(parent: Instance, color: Color3, strength: number): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(10, 10)
	holder.ZIndex = 1
	holder.Parent = parent
	for i = 1, 12 do
		local r = Instance.new("Frame")
		r.BackgroundColor3 = color
		r.BorderSizePixel = 0
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.fromOffset(if i % 2 == 0 then 26 else 14, 0)
		r.Rotation = i * 15
		r.ZIndex = 1
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 1 - 0.55 * strength),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = r
		r.Parent = holder
		TweenService:Create(r, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(if i % 2 == 0 then 26 else 14, if i % 2 == 0 then 400 else 300),
		}):Play()
	end
	return holder
end

local function sparks(parent: Instance, color: Color3, count: number)
	for i = 1, count do
		local a = i / count * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local d = rng:NextNumber(110, 230)
		local s = rng:NextInteger(5, 11)
		local p = Instance.new("Frame")
		p.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.5))
		p.BorderSizePixel = 0
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromScale(0.5, 0.5)
		p.Size = UDim2.fromOffset(s, s)
		p.Rotation = 45
		p.ZIndex = 6
		p.Parent = parent
		local t = rng:NextNumber(0.5, 0.95)
		TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(a) * d, 0.5, math.sin(a) * d * 0.75),
			Rotation = rng:NextNumber(90, 400),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(t, function()
			p:Destroy()
		end)
	end
end

-- Reveal -----------------------------------------------------------------------------------------------------------

local function left(chestId: string): number
	local bag = State.current.bag
	return if bag and bag.chests then tonumber(bag.chests[chestId]) or 0 else 0
end

local function finish()
	window.close()
	local back = goBack
	goBack = nil
	if back then
		back()
	end
end

local function showResult(stage: Frame, ev: any, def: any, color: Color3)
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.new(0, 0, 1, -UiKit.tap(196, 206))
	info.Size = UDim2.new(1, 0, 0, 140)
	info.ZIndex = 5
	info.Parent = window.body
	UiKit.list(info, 4)
	UiKit.text(info, if ev.isNew then "New weapon" else "Another copy", {
		size = 15,
		bold = true,
		color = if ev.isNew then C.xp else C.dim,
		align = CENTER,
		order = 1,
	})
	UiKit.text(info, def.displayName, { size = 30, title = true, align = CENTER, order = 2, color = color })
	UiKit.text(
		info,
		`{def.rarity} · {def.signature.name}`,
		{ size = 15, color = color, align = CENTER, order = 3 }
	)
	local stars = tonumber(ev.stars) or 1
	local dupes = tonumber(ev.dupes) or 0
	local need = Forge.duplicatesFor(stars)
	local gold = tonumber(ev.gold) or 0
	if gold > 0 then
		UiKit.text(info, `You have every copy it can use. This one turned into {gold} gold.`, {
			size = 14,
			color = C.gold,
			align = CENTER,
			order = 4,
		})
	elseif ev.isNew then
		UiKit.text(info, "It is in your armory now.", { size = 14, color = C.dim, align = CENTER, order = 4 })
	elseif need then
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 24)
		holder.LayoutOrder = 4
		holder.Parent = info
		local bar, set = UiKit.bar(holder, UDim2.fromOffset(300, 20), color)
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.fromScale(0.5, 0)
		set((dupes - 1) / need, "")
		task.delay(0.25, function()
			if bar.Parent then
				set(
					dupes / need,
					if dupes >= need
						then `Ready to forge: {string.rep("★", stars + 1)}`
						else `Copies {dupes} / {need} for {string.rep("★", stars + 1)}`
				)
			end
		end)
	else
		UiKit.text(
			info,
			"Yours already has five stars.",
			{ size = 14, color = C.dim, align = CENTER, order = 4 }
		)
	end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.fromScale(0.5, 1)
	row.Size = UDim2.new(1, 0, 0, UiKit.tap(42))
	row.Parent = window.body
	local layout = UiKit.list(row, 12, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local chestId = tostring(ev.chestId)
	local more = left(chestId)
	if more > 0 then
		UiKit.button(row, `Open another ({more})`, function()
			Net.fire("EconomyAction", "openChest", chestId)
		end, "primary").Size =
			UDim2.fromOffset(200, UiKit.tap(40))
	end
	UiKit.button(row, "Done", finish, "confirm").Size = UDim2.fromOffset(140, UiKit.tap(40))
	stage.ZIndex = 2
end

local function play(ev: any)
	local def = WeaponDefs[tostring(ev.weaponId)]
	local chest = Chests[tostring(ev.chestId)]
	if not def or not chest then
		return
	end
	run += 1
	local mine = run
	skip = false
	local rank = table.find(RarityConfig.Tiers :: any, def.rarity) or 1
	local color = UiKit.Rarity[def.rarity] or C.gold
	window.setTitle(chest.name)
	window.open()
	UiKit.clear(window.body)
	local stage = Instance.new("Frame")
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.new(1, 0, 1, -UiKit.tap(190, 200))
	stage.Parent = window.body
	local hint = UiKit.text(
		window.body,
		"Click to open at once",
		{ size = 14, color = C.dim, align = CENTER, wrap = false }
	)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, 0, 1, -6)
	hint.Size = UDim2.new(1, 0, 0, 20)
	local catcher = Instance.new("TextButton")
	catcher.BackgroundTransparency = 1
	catcher.Text = ""
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 10
	catcher:SetAttribute("Sfx", "none")
	catcher.Parent = window.body
	catcher.Activated:Connect(function()
		skip = true
	end)
	local box = buildChest(stage, chest)
	local start = os.clock()
	local lastKnock = 0
	-- it shudders in waves that grow stronger
	while not skip do
		local t = (os.clock() - start) / SHAKE_SECONDS
		if t >= 1 or mine ~= run or not window.isOpen() then
			break
		end
		local wave = math.max(0, math.sin(t * math.pi * 7)) * (0.25 + t)
		local wobble = math.sin(os.clock() * 46) * 0.09 * wave
		local hop = math.abs(math.sin(t * math.pi * 7)) * 0.28 * t
		local cf = CFrame.new(0, hop, 0) * CFrame.Angles(0, wobble * 0.6, wobble)
		box.pose(cf, 0.12 * wave * t)
		if t > LEAK_AT then
			local k = (t - LEAK_AT) / (1 - LEAK_AT)
			box.glow.Color = chest.glow:Lerp(color, k)
			box.glow.Transparency = 1 - k * 0.9
			box.view.LightColor = Color3.fromRGB(255, 240, 214):Lerp(color, k * 0.6)
		end
		local knock = math.floor(t * 7)
		if knock ~= lastKnock then
			lastKnock = knock
			Fx.sound("hatch_tick", nil, 0.6 + t * 0.6)
		end
		RunService.RenderStepped:Wait()
	end
	if mine ~= run then
		return
	end
	if not window.isOpen() then
		-- closed halfway: the weapon is theirs all the same, so say which one
		Fx.feed(`weapon_{def.id}`, def.displayName, color)
		goBack = nil
		return
	end
	catcher:Destroy()
	hint:Destroy()
	-- burst
	Fx.sound("hatch_burst")
	Fx.sound(`reveal_{def.rarity}`)
	Fx.shake(0.3 + rank * 0.15, 0.2 + rank * 0.05)
	box.glow.Color, box.glow.Transparency = color, 0
	local opened = Instance.new("NumberValue")
	opened.Changed:Connect(function(v)
		box.pose(CFrame.new(), math.rad(108) * v)
	end)
	TweenService
		:Create(opened, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
		:Play()
	local flash = Instance.new("Frame")
	flash.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 0.1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 9
	UiKit.corner(flash, 10)
	flash.Parent = window.body
	TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	local wheel = rays(stage, color, math.clamp(rank / 5, 0.35, 1))
	sparks(stage, color, 10 + rank * 6)
	-- the chest sinks away while the weapon rises out of it
	TweenService:Create(box.view, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0, 0.35),
		ImageTransparency = 1,
	}):Play()
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.72)
	art.Size = UDim2.fromOffset(70, 70)
	art.ZIndex = 4
	art.Parent = stage
	ForgeUi.weaponArt(art, def.id, true)
	TweenService:Create(art, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(250, 250),
	}):Play()
	showResult(stage, ev, def, color)
	while mine == run and window.isOpen() and wheel.Parent do
		wheel.Rotation += RunService.RenderStepped:Wait() * 14
	end
	opened:Destroy()
end

-- Where "Done" leads: the window the chest was opened from.
function ChestReveal.returnTo(open: (() -> ())?)
	goBack = open
end

function ChestReveal.init()
	window = UiKit.window("ChestReveal", "Chest", Vector2.new(560, 560))
end

function ChestReveal.start()
	Net.listen("GameEvent", function(ev: any)
		if type(ev) == "table" and ev.t == "chest" then
			task.spawn(play, ev)
		end
	end)
end

return ChestReveal
