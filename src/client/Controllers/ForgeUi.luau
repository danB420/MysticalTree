--!strict
-- The Rootfire Forge window (station panel "forge"): pick a weapon, see its stars, its copies and exactly what the
-- next star changes, then forge it. Also home of the weapon picture other windows use (ForgeUi.weaponArt).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local RarityConfig = require(Shared.Config.Rarity)
local WeaponDefs = require(Shared.Content.Weapons)
local Forge = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local Fx = require(script.Parent.Fx)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local ForgeUi = {}

local player = Players.LocalPlayer :: Player
local C = UiKit.Color
local CENTER = Enum.TextXAlignment.Center

local window: UiKit.Window
local list: ScrollingFrame
local detail: Frame
local selected: string? = nil
local drawn = "" -- what is on screen, so unrelated snapshots don't rebuild it
local waiting = false
local celebrate: string? = nil

-- Weapon picture -----------------------------------------------------------------------------------------------

-- Fills parent with the weapon's own model (slowly turning when spin is on), or its icon when there is no model.
function ForgeUi.weaponArt(parent: GuiObject, weaponId: string, spin: boolean?)
	local def = WeaponDefs[weaponId]
	if not def then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Weapons")
	local src = lib and (lib:FindFirstChild(weaponId) or lib:FindFirstChild(def.weaponType))
	if not src or not (src:IsA("Model") or src:IsA("BasePart")) then
		local icon = UiKit.icon(parent, def.weaponType, 48, def.fxColor)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		return
	end
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(168, 158, 160)
	view.LightColor = Color3.fromRGB(255, 244, 222)
	view.LightDirection = Vector3.new(-1, -1, -0.6)
	view.Parent = parent
	local model = Instance.new("Model")
	src:Clone().Parent = model
	model.Parent = view
	local box, size = model:GetBoundingBox()
	-- lay the weapon across the frame on a diagonal, whatever its length
	local turn = CFrame.Angles(0, 0, math.rad(-35))
	model:PivotTo(turn * box:ToObjectSpace(model:GetPivot()))
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = view
	view.CurrentCamera = cam
	local dist = math.max(size.X, size.Y, size.Z) * 0.55 / math.tan(math.rad(15)) + size.Z
	local function aim(a: number)
		cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(a), 0.12, math.cos(a)) * dist, Vector3.zero)
	end
	aim(0.5)
	if spin then
		local start = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not view:IsDescendantOf(game) then
				conn:Disconnect()
				return
			end
			aim(0.5 + math.sin((os.clock() - start) * 0.8) * 0.7)
		end)
	end
end

function ForgeUi.stars(n: number): string
	return string.rep("★", n) .. string.rep("☆", Forge.MaxStars - n)
end

-- Window -------------------------------------------------------------------------------------------------------

local function gold(): number
	local w = State.current.wallet
	return if w then tonumber(w.gold) or 0 else 0
end

local function owned(): { { id: string, stars: number, dupes: number } }
	local out: { { id: string, stars: number, dupes: number } } = {}
	local myClass = State.current.player and State.current.player.class
	for id, rec in State.current.weapons or {} do
		if WeaponDefs[id] then
			table.insert(out, { id = id, stars = tonumber(rec.stars) or 1, dupes = tonumber(rec.dupes) or 0 })
		end
	end
	local function rank(e: any): number
		local def = WeaponDefs[e.id]
		local need = Forge.duplicatesFor(e.stars)
		return (if need and e.dupes >= need then 1000 else 0) -- can be forged now: first
			+ (if def.class == myClass then 100 else 0)
			+ (table.find(RarityConfig.Tiers :: any, def.rarity) or 0)
	end
	table.sort(out, function(a, b)
		local ra, rb = rank(a), rank(b)
		return if ra ~= rb then ra > rb else tostring(a.id) < tostring(b.id)
	end)
	return out
end

local function compareRow(parent: Instance, name: string, now: string, after: string?, order: number)
	local row = UiKit.panel(parent, UDim2.new(1, 0, 0, 34))
	row.LayoutOrder = order
	local l = UiKit.text(row, name, { size = 15, color = C.dim, wrap = false })
	l.Position = UDim2.fromOffset(12, 0)
	l.Size = UDim2.fromScale(0.5, 1)
	local v = UiKit.text(row, if after then `{now}   →   {after}` else now, {
		size = 16,
		bold = true,
		align = Enum.TextXAlignment.Right,
		color = if after then C.xp else C.parchment,
		wrap = false,
	})
	v.Position = UDim2.new(0.4, -12, 0, 0)
	v.Size = UDim2.fromScale(0.6, 1)
end

local function renderDetail(entry: { id: string, stars: number, dupes: number }?)
	UiKit.clear(detail)
	if not entry then
		UiKit.text(
			detail,
			"The forge is warm, but you have no weapon to lay in it yet.",
			{ size = 16, color = C.dim }
		)
		return
	end
	local def = WeaponDefs[entry.id]
	local edge = UiKit.Rarity[def.rarity] or C.line
	local top = UiKit.panel(detail, UDim2.new(1, 0, 0, 150), edge)
	top.LayoutOrder = 1
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Position = UDim2.fromOffset(8, 8)
	art.Size = UDim2.new(0, 190, 1, -16)
	art.Parent = top
	ForgeUi.weaponArt(art, entry.id, true)
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(210, 20)
	info.Size = UDim2.new(1, -222, 1, -28)
	info.Parent = top
	UiKit.list(info, 4)
	UiKit.text(info, def.displayName, { size = 24, title = true, order = 1 })
	UiKit.text(info, `{def.rarity} · {def.class}`, { size = 15, color = edge, bold = true, order = 2 })
	UiKit.text(info, ForgeUi.stars(entry.stars), { size = 26, color = C.gold, order = 3, wrap = false })

	local need = Forge.duplicatesFor(entry.stars)
	local cost = Forge.goldFor(entry.stars, def.rarity)
	local function damage(stars: number): string
		return string.format("%.1f", def.damage * Forge.damageMult(stars, entry.id))
	end
	local function ability(stars: number): string
		return string.format("+%d%%", math.floor((Forge.abilityMult(stars) - 1) * 100 + 0.5))
	end
	local nextStars = entry.stars + 1
	if def.damage > 0 then
		compareRow(detail, "Damage", damage(entry.stars), if need then damage(nextStars) else nil, 2)
	end
	compareRow(
		detail,
		`{def.signature.name} strength`,
		ability(entry.stars),
		if need then ability(nextStars) else nil,
		3
	)
	if not need or not cost then
		UiKit.text(detail, "Five stars. The forge has nothing left to teach this weapon.", {
			size = 16,
			color = C.gold,
			align = CENTER,
			order = 4,
		})
		return
	end
	local bar, set =
		UiKit.bar(detail, UDim2.new(1, 0, 0, 22), if entry.dupes >= need then C.moss else C.violet)
	bar.LayoutOrder = 4
	set(entry.dupes / need, `Copies {entry.dupes} / {need}`)
	local state = Forge.check(entry.stars, entry.dupes, gold(), def.rarity)
	local foot = Instance.new("Frame")
	foot.BackgroundTransparency = 1
	foot.Size = UDim2.new(1, 0, 0, UiKit.tap(48, 58))
	foot.LayoutOrder = 5
	foot.Parent = detail
	local why = UiKit.text(
		foot,
		if state == "copies"
			then `{need - entry.dupes} more of the same weapon needed. Chests and the market have them.`
			elseif state == "gold" then `Costs {cost} gold. You have {gold()}.`
			else `Uses {need} {if need == 1 then "copy" else "copies"} and {cost} gold.`,
		{ size = 14, color = if state == "gold" then C.danger else C.dim }
	)
	why.Position = UDim2.fromOffset(0, 6)
	why.Size = UDim2.new(1, -190, 0, 36)
	local b = UiKit.button(foot, `Forge {string.rep("★", nextStars)}`, function()
		if not waiting then
			waiting = true
			task.delay(1.5, function()
				waiting = false
			end)
			Net.fire("ForgeAction", "upgrade", entry.id)
		end
	end, "confirm")
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.fromScale(1, 0)
	b.Size = UDim2.fromOffset(176, UiKit.tap(44))
	UiKit.setEnabled(b, state == "ready")
	if celebrate == entry.id then
		celebrate = nil
		local flash = Instance.new("Frame")
		flash.BackgroundColor3 = C.gold
		flash.BackgroundTransparency = 0.15
		flash.BorderSizePixel = 0
		flash.Size = UDim2.fromScale(1, 1)
		flash.ZIndex = 5
		UiKit.corner(flash, 8)
		flash.Parent = top
		TweenService:Create(flash, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
		local pop = Instance.new("UIScale")
		pop.Scale = 1.12
		pop.Parent = top
		TweenService
			:Create(pop, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
end

local function render()
	if not window.isOpen() then
		return
	end
	local all = owned()
	local sig = `{selected}|{gold()}|{celebrate}`
	for _, e in all do
		sig ..= `|{e.id}:{e.stars}:{e.dupes}`
	end
	if sig == drawn then
		return
	end
	drawn = sig
	local current = nil
	for _, e in all do
		if e.id == selected then
			current = e
		end
	end
	if not current and all[1] then
		current = all[1]
		selected = all[1].id
	end
	UiKit.clear(list)
	for i, e in all do
		local def = WeaponDefs[e.id]
		local edge = UiKit.Rarity[def.rarity] or C.line
		local row = UiKit.card(list, edge, e.id == selected, function()
			selected = e.id
			render()
		end)
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -14, 0, 58)
		local art = Instance.new("Frame")
		art.BackgroundTransparency = 1
		art.Size = UDim2.fromOffset(52, 52)
		art.Position = UDim2.fromOffset(4, 3)
		art.Parent = row
		local icon = UiKit.icon(art, def.weaponType, 40, def.fxColor)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		local name = UiKit.text(row, def.displayName, { size = 15, bold = true, wrap = false })
		name.Position = UDim2.fromOffset(60, 8)
		name.Size = UDim2.new(1, -66, 0, 20)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local need = Forge.duplicatesFor(e.stars)
		local ready = need ~= nil and e.dupes >= need
		local sub = UiKit.text(
			row,
			`{ForgeUi.stars(e.stars)}  {if not need
				then ""
				elseif ready then "Ready to forge"
				else `{e.dupes}/{need} copies`}`,
			{ size = 14, color = if ready then C.xp else C.dim, wrap = false }
		)
		sub.Position = UDim2.fromOffset(60, 30)
		sub.Size = UDim2.new(1, -66, 0, 20)
	end
	renderDetail(current)
end

function ForgeUi.open()
	drawn = ""
	window.open()
end

function ForgeUi.init()
	window = UiKit.window("Forge", "Rootfire Forge", Vector2.new(860, 520), function()
		drawn = ""
		render()
	end)
	list = UiKit.scroll(window.body, UDim2.new(0, 300, 1, 0))
	UiKit.pad(list, 3)
	UiKit.list(list, 8)
	detail = Instance.new("Frame")
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.fromOffset(320, 0)
	detail.Size = UDim2.new(1, -320, 1, 0)
	detail.Parent = window.body
	UiKit.list(detail, 10)
end

function ForgeUi.start()
	Menus.registerPanel("forge", function()
		ForgeUi.open()
	end)
	State.Changed:Connect(render)
	Net.listen("GameEvent", function(ev: any)
		if type(ev) ~= "table" or ev.t ~= "forged" then
			return
		end
		waiting = false
		celebrate = tostring(ev.weaponId)
		local def = WeaponDefs[tostring(ev.weaponId)]
		Fx.sound("hit_heavy")
		Fx.sound("arcane")
		Fx.shake(0.6, 0.25)
		task.delay(0.3, function()
			Fx.sound(if ev.stars == Forge.MaxStars then "reveal_Legendary" else "level_up")
		end)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local color = Color3.fromRGB(255, 176, 84)
			Fx.sparks(root.Position + Vector3.new(0, 2, 0), color, 40, 34)
			Fx.motes(root.Position, color, 24)
			Fx.groundRing(root.Position - Vector3.new(0, 2.8, 0), 9, color, 0.6)
		end
		if def then
			Menus.toast(`{def.displayName} now has {ev.stars} stars.`, C.gold, 3)
		end
		render()
	end)
end

return ForgeUi
