--!strict
-- The Mossy Market window (station panel "shop"): weapon chests with their full odds, food, and plain weapons at a
-- plain price. Everything costs Gold. The odds list comes from Logic/ChestOdds, the same list the server rolls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ChestDefs = require(Shared.Content.Chests)
local Foods = require(Shared.Content.Foods)
local Goods = require(Shared.Content.Shop)
local WeaponDefs = require(Shared.Content.Weapons)
local ChestOdds = require(Shared.Logic.ChestOdds)
local ForgeLogic = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local ChestReveal = require(script.Parent.ChestReveal)
local ForgeUi = require(script.Parent.ForgeUi)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)

local Shop = {}

type Item = Goods.ShopItem

local C = UiKit.Color
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right
local TABS = { "Chests", "Food", "Weapons" }

local window: UiKit.Window
local content: Frame
local purse: TextLabel
local tabButtons: { [string]: TextButton } = {}
local tab = "Chests"
local chosenChest = "chest_standard"
local drawn = ""

local function gold(): number
	local w = State.current.wallet
	return if w then tonumber(w.gold) or 0 else 0
end

local function class(): string?
	local p = State.current.player
	return if p and type(p.class) == "string" then p.class else nil
end

local function chestsOwned(id: string): number
	local bag = State.current.bag
	return if bag and bag.chests then tonumber(bag.chests[id]) or 0 else 0
end

local function randomGoods(): boolean
	local bag = State.current.bag
	return bag ~= nil and bag.randomGoods == true
end

local function frame(parent: Instance, size: UDim2, position: UDim2?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = size
	f.Position = position or UDim2.new()
	f.Parent = parent
	return f
end

local function goods(kind: { [string]: boolean }): { Item }
	local out: { Item } = {}
	for _, item in Goods :: any do
		if kind[item.kind] and (not item.random or randomGoods()) then
			table.insert(out, item)
		end
	end
	table.sort(out, function(a: Item, b: Item)
		return a.order < b.order
	end)
	return out
end

local function buyButton(parent: Instance, price: number, label: string?, onBuy: () -> ()): TextButton
	local b = UiKit.button(parent, `{label or "Buy"} · {price} gold`, onBuy, "confirm")
	b.Size = UDim2.fromOffset(170, UiKit.tap(38))
	UiKit.setEnabled(b, gold() >= price)
	return b
end

-- Chests ---------------------------------------------------------------------------------------------------------

local render: () -> ()

local function renderOdds(parent: Instance)
	local chest = ChestDefs[chosenChest]
	local head = UiKit.text(parent, `What a {chest.name} can hold`, { size = 20, title = true, wrap = false })
	head.Size = UDim2.new(1, 0, 0, 26)
	local mine = class()
	if not mine then
		local t = UiKit.text(parent, "Choose your class to see its weapons.", { size = 15, color = C.dim })
		t.Position = UDim2.fromOffset(0, 34)
		return
	end
	local scroll = UiKit.scroll(parent, UDim2.new(1, 0, 1, -62), UDim2.fromOffset(0, 32))
	UiKit.pad(scroll, 2)
	UiKit.list(scroll, 5)
	for i, e in ChestOdds.entries(chosenChest, mine) do
		local def = WeaponDefs[e.weaponId]
		local color = UiKit.Rarity[e.rarity] or C.line
		local row = UiKit.panel(scroll, UDim2.new(1, -12, 0, 44), color)
		row.LayoutOrder = i
		local icon = UiKit.icon(row, def.weaponType, 32, def.fxColor)
		icon.Position = UDim2.fromOffset(6, 6)
		local name = UiKit.text(row, def.displayName, { size = 15, bold = true, wrap = false })
		name.Position = UDim2.fromOffset(46, 3)
		name.Size = UDim2.new(1, -130, 0, 20)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local rec = State.current.weapons and State.current.weapons[e.weaponId]
		local sub =
			UiKit.text(row, `{e.rarity}{if rec then ` · yours {ForgeUi.stars(rec.stars)}` else ""}`, {
				size = 13,
				color = color,
				wrap = false,
			})
		sub.Position = UDim2.fromOffset(46, 22)
		sub.Size = UDim2.new(1, -130, 0, 18)
		local odds = UiKit.text(
			row,
			ChestOdds.format(e.percent),
			{ size = 17, bold = true, align = RIGHT, wrap = false }
		)
		odds.AnchorPoint = Vector2.new(1, 0)
		odds.Position = UDim2.new(1, -12, 0, 0)
		odds.Size = UDim2.new(0, 80, 1, 0)
	end
	local note = UiKit.text(parent, "One weapon per chest. These are the exact chances, every time.", {
		size = 13,
		color = C.dim,
		wrap = false,
	})
	note.AnchorPoint = Vector2.new(0, 1)
	note.Position = UDim2.fromScale(0, 1)
end

local function renderChests()
	local left = UiKit.scroll(content, UDim2.new(0, 360, 1, 0))
	UiKit.pad(left, 3)
	UiKit.list(left, 10)
	local shown: { string } = {}
	for _, item in goods({ chest = true }) do
		if item.chest then
			table.insert(shown, item.chest)
		end
	end
	for _, id in { "chest_standard", "chest_guardian", "chest_secret1" } do
		if chestsOwned(id) > 0 and not table.find(shown, id) then
			table.insert(shown, id)
		end
	end
	if #shown == 0 then
		UiKit.text(left, "Chests can't be bought where you live. Any you earn can be opened here.", {
			size = 15,
			color = C.dim,
		})
		return
	end
	if not table.find(shown, chosenChest) then
		chosenChest = shown[1]
	end
	for i, id in shown do
		local chest = ChestDefs[id]
		local owned = chestsOwned(id)
		local card = UiKit.card(left, chest.trim, id == chosenChest, function()
			chosenChest = id
			render()
		end)
		card.LayoutOrder = i
		card.Size = UDim2.new(1, -12, 0, UiKit.tap(128, 144))
		local icon = UiKit.icon(card, chest.icon, 54, chest.glow)
		icon.Position = UDim2.fromOffset(12, 12)
		local name = UiKit.text(card, chest.name, { size = 22, title = true, wrap = false })
		name.Position = UDim2.fromOffset(78, 10)
		name.Size = UDim2.new(1, -140, 0, 26)
		if owned > 0 then
			local count =
				UiKit.text(card, `×{owned}`, { size = 20, bold = true, align = RIGHT, wrap = false })
			count.Position = UDim2.new(1, -72, 0, 10)
			count.Size = UDim2.fromOffset(58, 26)
		end
		local blurb = UiKit.text(card, chest.blurb, { size = 14, color = C.dim })
		blurb.Position = UDim2.fromOffset(78, 38)
		blurb.Size = UDim2.new(1, -92, 0, 36)
		local x = 12
		for _, item in goods({ chest = true }) do
			if item.chest == id then
				local b = buyButton(card, item.price, nil, function()
					chosenChest = id
					Net.fire("EconomyAction", "buy", item.id, 1)
				end)
				b.Position = UDim2.fromOffset(x, 80)
				x += 180
			end
		end
		if owned > 0 then
			local b = UiKit.button(card, "Open", function()
				chosenChest = id
				ChestReveal.returnTo(Shop.open)
				Net.fire("EconomyAction", "openChest", id)
			end, "primary")
			b.Position = UDim2.fromOffset(x, 80)
			b.Size = UDim2.fromOffset(130, UiKit.tap(38))
		end
	end
	renderOdds(frame(content, UDim2.new(1, -384, 1, 0), UDim2.fromOffset(384, 0)))
end

-- Food -----------------------------------------------------------------------------------------------------------

local function renderFood()
	local bag = State.current.bag
	local have = if bag and bag.food then tonumber(bag.food.GoldenApple) or 0 else 0
	local note = UiKit.text(
		content,
		`You carry {have} {if have == 1 then Foods.GoldenApple.name else Foods.GoldenApple.plural}. They also grow on trees in the Enchanted Forest.`,
		{ size = 15, color = C.dim, wrap = false }
	)
	note.Size = UDim2.new(1, 0, 0, 22)
	local scroll = UiKit.scroll(content, UDim2.new(1, 0, 1, -32), UDim2.fromOffset(0, 32))
	UiKit.pad(scroll, 3)
	UiKit.list(scroll, 10)
	for _, item in goods({ food = true, bag = true }) do
		local row = UiKit.panel(scroll, UDim2.new(1, -12, 0, 76))
		row.LayoutOrder = item.order
		local icon = UiKit.icon(row, item.icon, 46, Foods.GoldenApple.color)
		icon.Position = UDim2.fromOffset(14, 15)
		local name = UiKit.text(row, item.name, { size = 20, title = true, wrap = false })
		name.Position = UDim2.fromOffset(76, 12)
		name.Size = UDim2.new(1, -280, 0, 26)
		local blurb = UiKit.text(row, item.blurb, { size = 14, color = C.dim, wrap = false })
		blurb.Position = UDim2.fromOffset(76, 40)
		blurb.Size = UDim2.new(1, -280, 0, 22)
		local b = buyButton(row, item.price, nil, function()
			Net.fire("EconomyAction", "buy", item.id, 1)
		end)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -14, 0.5, 0)
	end
end

-- Weapons --------------------------------------------------------------------------------------------------------

local function classWeapon(rarity: string?): string?
	local mine = class()
	local best: string? = nil
	for id, w in WeaponDefs :: any do
		if w.class == mine and w.rarity == rarity and (best == nil or id < best) then
			best = id
		end
	end
	return best
end

local function renderWeapons()
	if not class() then
		UiKit.text(content, "Choose your class to see its weapons.", { size = 16, color = C.dim })
		return
	end
	local note =
		UiKit.text(content, "No luck involved. A weapon you already own becomes a copy for the forge.", {
			size = 15,
			color = C.dim,
			wrap = false,
		})
	note.Size = UDim2.new(1, 0, 0, 22)
	local row = frame(content, UDim2.new(1, 0, 1, -36), UDim2.fromOffset(0, 36))
	UiKit.list(row, 14, true).VerticalAlignment = Enum.VerticalAlignment.Top
	for _, item in goods({ weapon = true }) do
		local id = classWeapon(item.rarity)
		local def = id and WeaponDefs[id]
		if id and def then
			local color = UiKit.Rarity[def.rarity] or C.line
			local card = UiKit.panel(row, UDim2.new(1 / 3, -10, 1, -4), color)
			card.LayoutOrder = item.order
			ForgeUi.weaponArt(
				frame(card, UDim2.new(1, -24, 0, UiKit.tap(150, 76)), UDim2.fromOffset(12, UiKit.tap(10, 6))),
				id,
				true
			)
			local info = frame(card, UDim2.new(1, -24, 0, 150), UDim2.fromOffset(12, UiKit.tap(164, 84)))
			UiKit.list(info, 3)
			UiKit.text(info, def.displayName, { size = 21, title = true, align = CENTER, order = 1 })
			UiKit.text(info, def.rarity, { size = 14, bold = true, color = color, align = CENTER, order = 2 })
			if def.damage > 0 then
				UiKit.text(info, `Damage {def.damage}`, { size = 14, align = CENTER, order = 3 })
			end
			UiKit.text(info, `Ability: {def.signature.name}`, { size = 14, align = CENTER, order = 4 })
			local rec = State.current.weapons and State.current.weapons[id]
			local full = false
			if rec then
				full = ForgeLogic.copiesLeft(rec.stars, rec.dupes) == 0
				UiKit.text(
					info,
					`Yours: {ForgeUi.stars(rec.stars)}{if rec.dupes > 0 then ` +{rec.dupes}` else ""}`,
					{
						size = 14,
						color = C.gold,
						align = CENTER,
						order = 5,
					}
				)
			end
			local b: TextButton
			if full then
				b = UiKit.button(card, "You have every copy", function() end, "quiet")
				UiKit.setEnabled(b, false)
				b.TextSize = 15
			else
				b = buyButton(card, item.price, if rec then "Copy" else nil, function()
					Net.fire("EconomyAction", "buy", item.id, 1)
				end)
			end
			b.AnchorPoint = Vector2.new(0.5, 1)
			b.Position = UDim2.new(0.5, 0, 1, -12)
			b.Size = UDim2.new(1, -24, 0, UiKit.tap(40))
		end
	end
end

-- Window ---------------------------------------------------------------------------------------------------------

function render()
	if not window.isOpen() then
		return
	end
	local snap = State.current
	local sig = `{tab}|{chosenChest}|{gold()}|{class()}|{randomGoods()}`
	for _, id in { "chest_standard", "chest_guardian", "chest_secret1" } do
		sig ..= `|{chestsOwned(id)}`
	end
	sig ..= `|{if snap.bag and snap.bag.food then snap.bag.food.GoldenApple else 0}`
	local ids: { string } = {}
	for id, rec in snap.weapons or {} do
		table.insert(ids, `{id}:{rec.stars}:{rec.dupes}`)
	end
	table.sort(ids)
	sig ..= table.concat(ids, ",")
	if sig == drawn then
		return
	end
	drawn = sig
	purse.Text = `{UiKit.number(gold())} gold`
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then C.violet else C.card
	end
	UiKit.clear(content)
	if tab == "Chests" then
		renderChests()
	elseif tab == "Food" then
		renderFood()
	else
		renderWeapons()
	end
end

function Shop.open()
	drawn = ""
	window.open()
end

function Shop.init()
	window = UiKit.window("Shop", "Mossy Market", Vector2.new(900, 560), function()
		drawn = ""
		render()
	end)
	local bar = frame(window.body, UDim2.new(1, 0, 0, UiKit.tap(38)))
	UiKit.list(bar, 8, true)
	for i, name in TABS do
		local b = UiKit.button(bar, name, function()
			tab = name
			render()
		end, "quiet")
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(130, UiKit.tap(36))
		b:SetAttribute("Sfx", "tab")
		tabButtons[name] = b
	end
	purse =
		UiKit.text(window.body, "", { size = 18, bold = true, color = C.gold, align = RIGHT, wrap = false })
	purse.AnchorPoint = Vector2.new(1, 0)
	purse.Position = UDim2.fromScale(1, 0)
	purse.Size = UDim2.fromOffset(260, UiKit.tap(36))
	content =
		frame(window.body, UDim2.new(1, 0, 1, -UiKit.tap(50, 62)), UDim2.fromOffset(0, UiKit.tap(50, 62)))
end

function Shop.start()
	Menus.registerPanel("shop", function()
		Shop.open()
	end)
	State.Changed:Connect(function()
		render()
	end)
end

return Shop
