--!strict
-- The bag (B): Armory (weapons and unopened chests), Creatures (team, feeding, names, release) and Seeds.
-- Sections on the left, cards in the middle, the picked card's details on the right. Display only: buttons send
-- requests, the server answers with a new snapshot. Snapshots arrive often (every kill), so cards and details are
-- rebuilt only when what they show has changed, and creature pictures are kept.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.Creature)
local PlayerConfig = require(Shared.Config.Player)
local RarityConfig = require(Shared.Config.Rarity)
local UiArt = require(Shared.Config.UiArt)
local Chests = require(Shared.Content.Chests)
local Companions = require(Shared.Content.Companions)
local Foods = require(Shared.Content.Foods)
local SpeciesDefs = require(Shared.Content.Species)
local WeaponDefs = require(Shared.Content.Weapons)
local CreatureStats = require(Shared.Logic.CreatureStats)
local ForgeLogic = require(Shared.Logic.Forge)
local Net = require(Shared.Net.Net)
local CreatureView = require(script.Parent.CreatureView)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)

local Color = UiKit.Color
local TIERS = RarityConfig.Tiers :: { string }
local CENTRE = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right
local SECTIONS = {
	{ id = "Armory", icon = "sword" },
	{ id = "Creatures", icon = "creature" },
	{ id = "Seeds", icon = "seed" },
}
local TOOLBAR = UiKit.tap(34, 50) -- height of the row of filters
local PANE = UiKit.tap(336, 312) -- width of the details
local SORTS = { "Rarity", "Level", "Stats", "Newest", "Species" }
local STAT_LABEL: { [string]: string } = {
	HP = "Health",
	Attack = "Attack",
	AttackSpeed = "Attack speed",
	MovementSpeed = "Move speed",
	Defense = "Defense",
	Income = "Income",
}
local ROLE_TEXT: { [string]: string } = {
	Tank = "Guardian: takes the hits",
	Damage = "Hunter: strikes hard",
	Support = "Keeper: looks after the team",
	Hybrid = "Wanderer: a little of everything",
}
local COMPANION_ICON: { [string]: string } = {
	Charge = "dash",
	Slam = "Knockback",
	Bolt = "Electric",
	Poison = "Poison",
	Heal = "HP",
	Shield = "Defense",
	Flurry = "AttackSpeed",
	Dive = "Agility",
}
local BIOME_NAME: { [string]: string } = { EnchantedForest = "Enchanted Forest" }

local Inventory = {}

type Any = { [any]: any }

local window: UiKit.Window? = nil
local sideInfo: Frame
local tabs: { [string]: TextButton } = {}
local teamRow: Frame
local toolbar: Frame
local gridHolder: Frame
local grid: ScrollingFrame
local detail: Frame
local empty: TextLabel

local section = "Armory"
local sortBy = "Rarity"
local biome = "All"
local classOnly = true
local selected: { [string]: string? } = {}
local confirmRelease: string? = nil
local renaming: string? = nil
local feedAmount = 1

-- Small parts -----------------------------------------------------------------------------------------------------

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function rarityColor(tier: string): Color3
	return UiKit.Rarity[tier] or Color.dim
end

local function rankOf(tier: string): number
	return table.find(TIERS, tier) or 1
end

local function speciesName(id: string): string
	local d = (SpeciesDefs :: Any)[id]
	return if d then d.displayName else id
end

local function row(parent: Instance, height: number, gap: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, height)
	f.LayoutOrder = nextOrder()
	UiKit.list(f, gap or 8, true)
	f.Parent = parent
	return f
end

local function line(parent: Instance, text: string, options: UiKit.TextOptions?): TextLabel
	local l = UiKit.text(parent, text, options)
	l.LayoutOrder = nextOrder()
	return l
end

-- A box in the detail pane that grows with its content.
local function box(edge: Color3?): Frame
	local f = UiKit.panel(detail, UDim2.fromScale(1, 0), edge)
	f.BackgroundColor3 = Color.card
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	UiKit.pad(f, 10)
	UiKit.list(f, 4)
	return f
end

-- A coloured disc with an icon, the picture of weapons, chests and seeds.
local function emblem(parent: Instance, icon: string, px: number, tint: Color3): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(px, px)
	f.BackgroundColor3 = tint:Lerp(Color.ink, 0.55)
	f.BorderSizePixel = 0
	UiKit.corner(f, math.floor(px / 2))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(130, 120, 140))
	g.Rotation = 60
	g.Parent = f
	if not UiKit.ornament(f, "portrait", tint:Lerp(Color3.new(1, 1, 1), 0.2)) then
		UiKit.stroke(f, tint, 2)
	end
	local i = UiKit.icon(f, icon, math.floor(px * 0.66), tint:Lerp(Color3.new(1, 1, 1), 0.35))
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.ZIndex = 2
	f.Parent = parent
	return f
end

local function cardText(
	c: Instance,
	text: string,
	y: number,
	size: number,
	color: Color3,
	bold: boolean?
): TextLabel
	local l = UiKit.text(c, text, { size = size, color = color, bold = bold, align = CENTRE, wrap = false })
	l.Position = UDim2.fromOffset(7, y)
	l.Size = UDim2.new(1, -14, 0, size + 5)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

-- A ribbon along the foot of a card ("Equipped", "On the team").
local function ribbon(c: Instance, text: string, color: Color3)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -7)
	f.Size = UDim2.new(1, -16, 0, 19)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	UiKit.corner(f, 5)
	UiKit.shade(f, 0.75)
	local l = UiKit.text(f, text, { size = 12, bold = true, align = CENTRE, wrap = false })
	l.Size = UDim2.fromScale(1, 1)
	f.Parent = c
end

local function chip(parent: Instance, text: string, on: boolean, width: number, onClick: () -> ())
	local b = UiKit.button(parent, text, onClick, if on then "confirm" else "quiet")
	b.Size = UDim2.fromOffset(width, UiKit.tap(32, 50))
	b.TextSize = 15
	b.LayoutOrder = nextOrder()
	b:SetAttribute("Sfx", "tab")
end

local function statLine(
	parent: Instance,
	icon: string,
	name: string,
	value: string,
	note: string?,
	noteColor: Color3?
)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, 25)
	f.LayoutOrder = nextOrder()
	UiKit.icon(f, icon, 23).Position = UDim2.fromOffset(0, 1)
	local l = UiKit.text(f, name, { size = 14, color = Color.dim, wrap = false })
	l.Position = UDim2.fromOffset(30, 2)
	l.Size = UDim2.new(0.5, -30, 0, 20)
	local v = UiKit.text(f, value, { size = 15, bold = true, align = RIGHT, wrap = false })
	v.Position = UDim2.fromScale(0.35, 0)
	v.Size = UDim2.new(0.65, if note then -58 else 0, 0, 23)
	if note then
		local n =
			UiKit.text(f, note, { size = 13, bold = true, color = noteColor, align = RIGHT, wrap = false })
		n.AnchorPoint = Vector2.new(1, 0)
		n.Position = UDim2.fromScale(1, 0)
		n.Size = UDim2.fromOffset(54, 23)
	end
	f.Parent = parent
end

local function abilityBox(icon: string, head: string, right: string, blurb: string, tint: Color3)
	local f = box()
	local top = Instance.new("Frame")
	top.BackgroundTransparency = 1
	top.LayoutOrder = nextOrder()
	top.Size = UDim2.new(1, 0, 0, 28)
	UiKit.icon(top, icon, 28, tint)
	local name = UiKit.text(top, head, { size = 16, bold = true, color = Color.gold, wrap = false })
	name.Position = UDim2.fromOffset(36, 3)
	name.Size = UDim2.new(1, -110, 0, 22)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local r = UiKit.text(top, right, { size = 13, color = Color.dim, align = RIGHT, wrap = false })
	r.AnchorPoint = Vector2.new(1, 0)
	r.Position = UDim2.new(1, 0, 0, 5)
	r.Size = UDim2.fromOffset(90, 18)
	top.Parent = f
	line(f, blurb, { size = 13 })
end

-- Cards are kept by id and rebuilt only when their key (everything they show) changes.
type Card = { frame: TextButton, key: string }
local cards: { [string]: Card } = {}
local seen: { [string]: boolean } = {}
local portraits: { [string]: Frame } = {}
local waitingPortraits: { { frame: Frame, model: string?, mutation: string? } } = {}

local function card(id: string, key: string, at: number, edge: Color3, on: boolean, fill: (TextButton) -> ())
	seen[id] = true
	local full = `{key}|{on}`
	local old = cards[id]
	if old and old.key == full then
		old.frame.LayoutOrder = at
		return
	end
	local c = UiKit.card(grid, edge, on, function()
		selected[section] = id
		confirmRelease, renaming, feedAmount = nil, nil, 1
		Inventory.refresh()
	end)
	c.Name = id
	c.LayoutOrder = at
	if UiKit.frame(c, "card", edge) then
		local s = c:FindFirstChildOfClass("UIStroke")
		if s then
			s.Enabled = on -- the painted rim is the edge; the stroke stays as the mark of the picked card
		end
	end
	fill(c)
	if old then
		old.frame:Destroy()
	end
	cards[id] = { frame = c, key = full }
end

local function beginCards()
	table.clear(seen)
end

local function endCards()
	for id, c in cards do
		if not seen[id] then
			c.frame:Destroy()
			cards[id] = nil
			portraits[id] = nil
		end
	end
end

-- The creature's picture on its card. Built a few per frame, and moved to the new card when one is redrawn.
local function portrait(c: GuiObject, id: string, speciesId: string, mutation: string?)
	local f = portraits[id]
	if not f then
		f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Position = UDim2.fromOffset(12, 6)
		f.Size = UDim2.new(1, -24, 0, 74)
		portraits[id] = f
		local def = (SpeciesDefs :: Any)[speciesId]
		table.insert(waitingPortraits, { frame = f, model = def and def.modelName, mutation = mutation })
	end
	(f :: Frame).Parent = c
end

-- Armory -----------------------------------------------------------------------------------------------------------

local function seconds(x: number): string
	return if x == math.floor(x) then `{x} s` else string.format("%.1f s", x)
end

local function detailTitle(name: string, sub: string, color: Color3, blurb: string?)
	line(detail, name, { size = 24, title = true, align = CENTRE })
	line(detail, sub, { size = 14, bold = true, color = color, align = CENTRE })
	if blurb and blurb ~= "" then
		line(detail, blurb, { size = 14, color = Color.dim, align = CENTRE })
	end
end

local function picture(icon: string, tint: Color3)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = nextOrder()
	holder.Size = UDim2.new(1, 0, 0, 108)
	local e = emblem(holder, icon, 104, tint)
	e.AnchorPoint = Vector2.new(0.5, 0)
	e.Position = UDim2.fromScale(0.5, 0)
	holder.Parent = detail
end

local function starsOf(snap: Any, id: string): (number, number)
	local rec = snap.weapons and snap.weapons[id]
	return if rec then rec.stars or 1 else 1, if rec then rec.dupes or 0 else 0
end

local function drawWeaponDetail(snap: Any, w: any)
	local p = snap.player or {}
	local stars, dupes = starsOf(snap, w.id)
	picture(w.weaponType, rarityColor(w.rarity))
	detailTitle(w.displayName, `{w.rarity} {w.weaponType}  ·  {w.class}`, rarityColor(w.rarity), w.blurb)
	-- phones: the button comes first, not after a long scroll
	local actionPlace: number? = if UiScale.compact() then nextOrder() else nil

	local forge = box()
	line(forge, UiKit.stars(stars), { size = 22, color = Color.gold, align = CENTRE })
	local need = ForgeLogic.duplicatesFor(stars)
	if need then
		local back, set = UiKit.bar(forge, UDim2.new(1, 0, 0, 18), Color.gold)
		back.LayoutOrder = nextOrder()
		set(dupes / need, `{math.min(dupes, need)} of {need} copies`)
		line(
			forge,
			if dupes >= need
				then "Ready for its next star at the Rootfire Forge."
				else "Find it again in chests to give it another star.",
			{ size = 13, color = if dupes >= need then Color.xp else Color.dim, align = CENTRE }
		)
	else
		line(forge, "As strong as it can be.", { size = 13, color = Color.dim, align = CENTRE })
	end

	local stats = box()
	local worn = (WeaponDefs :: Any)[p.equipped or ""]
	if w.damage > 0 then
		local mine = w.damage * ForgeLogic.damageMult(stars, w.id)
		local note, noteColor = nil, nil
		if worn and worn.id ~= w.id and worn.damage > 0 and worn.weaponType == w.weaponType then
			-- only the same kind of weapon compares fairly: a dagger strikes four times where an axe strikes once
			local wornStars = starsOf(snap, worn.id)
			local diff = mine - worn.damage * ForgeLogic.damageMult(wornStars, worn.id)
			note = `{if diff >= 0 then "+" else ""}{string.format("%.1f", diff)}`
			noteColor = if diff >= 0 then Color.xp else Color3.fromRGB(230, 130, 110)
		end
		statLine(stats, "Attack", "Damage", string.format("%.1f", mine), note, noteColor)
	end
	if w.companionPower and w.companionPower > 0 then
		statLine(stats, "creature", "Companion damage", `+{math.floor(w.companionPower * 100 + 0.5)}%`)
	end
	if w.class ~= "Summoner" then
		local perSecond = 1 / math.max(0.1, w.basic.cooldown)
		statLine(stats, "AttackSpeed", "Attacks", string.format("%.1f a second", perSecond))
	end
	statLine(stats, "arrow", "Reach", `{w.basic.range} studs`)

	local basicKey, signatureKey = Input.label("Attack"), Input.label("Signature")
	abilityBox(w.weaponType, w.basic.name, basicKey, w.basic.blurb or "", w.fxColor)
	abilityBox(
		UiArt.Signatures[w.signature.kind] or "Power",
		w.signature.name,
		`{signatureKey}{if signatureKey ~= "" then "  ·  " else ""}{seconds(w.signature.cooldown)}`,
		w.signature.blurb or "",
		w.fxColor
	)

	local action = row(detail, UiKit.tap(46, 56))
	if actionPlace then
		action.LayoutOrder = actionPlace
	end
	local equipped = p.equipped == w.id
	local usable = w.class == p.class
	local b = UiKit.button(
		action,
		if equipped then "In your hand" elseif usable then "Equip" else `For a {w.class}`,
		function()
			Net.fire("EquipWeapon", w.id)
		end,
		"confirm"
	)
	b.Size = UDim2.new(1, 0, 0, UiKit.tap(44))
	b.TextSize = 21
	b:SetAttribute("Sfx", "equip")
	UiKit.setEnabled(b, usable and not equipped)
end

local function drawChestDetail(chest: any, count: number)
	picture(UiArt.Chests[chest.id] or "chest", chest.glow)
	detailTitle(chest.name, if count == 1 then "1 unopened" else `{count} unopened`, Color.gold, chest.blurb)
	local b = UiKit.button(detail, "Open", function()
		-- the reveal is a window of its own (Controllers/ChestReveal); its "Done" comes back here
		local module = script.Parent:FindFirstChild("ChestReveal")
		if module then
			pcall(function()
				(require :: any)(module).returnTo(function()
					Inventory.setOpen(true)
				end)
			end)
		end
		Net.fire("EconomyAction", "openChest", chest.id)
	end, "confirm")
	b.LayoutOrder = nextOrder()
	b.Size = UDim2.new(1, 0, 0, UiKit.tap(46))
	b.TextSize = 22
	local odds = box()
	line(odds, "What may be inside", { size = 17, title = true })
	for _, tier in TIERS do
		local o = chest.odds[tier] or 0
		if o > 0 then
			local r = Instance.new("Frame")
			r.BackgroundTransparency = 1
			r.LayoutOrder = nextOrder()
			r.Size = UDim2.new(1, 0, 0, 20)
			UiKit.text(r, tier, { size = 14, bold = true, color = rarityColor(tier), wrap = false })
			UiKit.text(r, `{o}%`, { size = 14, align = RIGHT, wrap = false })
			r.Parent = odds
		end
	end
end

local function weaponList(snap: Any): { any }
	local p = snap.player or {}
	local list: { any } = {}
	for _, id in p.weapons or {} do
		local w = (WeaponDefs :: Any)[id]
		if w then
			table.insert(list, w)
		end
	end
	table.sort(list, function(a: any, b: any): boolean
		if (a.id == p.equipped) ~= (b.id == p.equipped) then
			return a.id == p.equipped
		elseif (a.class == p.class) ~= (b.class == p.class) then
			return a.class == p.class
		end
		local ra, rb = rankOf(a.rarity), rankOf(b.rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a.displayName < b.displayName
	end)
	return list
end

local function drawArmory(snap: Any): (string, () -> ())
	local p = snap.player or {}
	local list = weaponList(snap)
	local others = 0
	for _, w in list do
		if w.class ~= p.class then
			others += 1
		end
	end
	if others > 0 then
		chip(toolbar, `{p.class or "Class"} weapons`, classOnly, 170, function()
			classOnly = true
			Inventory.refresh()
		end)
		chip(toolbar, "All weapons", not classOnly, 130, function()
			classOnly = false
			Inventory.refresh()
		end)
	else
		local l =
			UiKit.text(toolbar, "Weapons and unopened chests", { size = 15, color = Color.dim, wrap = false })
		l.Size = UDim2.fromOffset(300, 24)
	end

	local ids: { string } = {}
	local at = 0
	local chestIds: { string } = {}
	for id, n in (snap.bag and snap.bag.chests) or {} do
		if (tonumber(n) or 0) > 0 and Chests[id] then
			table.insert(chestIds, id)
		end
	end
	table.sort(chestIds)
	for _, id in chestIds do
		local n = snap.bag.chests[id]
		local chest = Chests[id]
		at += 1
		table.insert(ids, id)
		card(id, `chest{n}`, at, Color.gold, selected.Armory == id, function(c)
			local e = emblem(c, UiArt.Chests[id] or "chest", 78, chest.glow)
			e.Position = UDim2.new(0.5, -39, 0, 12)
			cardText(c, chest.name, 96, 14, Color.parchment, true)
			ribbon(c, if n == 1 then "Open me" else `{n} to open`, Color.moss)
		end)
	end
	for _, w in list do
		if classOnly and others > 0 and w.class ~= p.class then
			continue
		end
		at += 1
		table.insert(ids, w.id)
		local stars = starsOf(snap, w.id)
		local edge = rarityColor(w.rarity)
		local held = p.equipped == w.id
		card(w.id, `{stars}|{held}|{w.class == p.class}`, at, edge, selected.Armory == w.id, function(c)
			local e = emblem(c, w.weaponType, 78, edge)
			e.Position = UDim2.new(0.5, -39, 0, 12)
			cardText(c, w.displayName, 96, 14, Color.parchment, true)
			cardText(c, UiKit.stars(stars), 114, 14, Color.gold)
			if held then
				ribbon(c, "In your hand", Color.moss)
			elseif w.class ~= p.class then
				cardText(c, w.class, 133, 12, Color.dim)
			end
		end)
	end
	if not selected.Armory or not table.find(ids, selected.Armory) then
		selected.Armory = p.equipped or ids[1]
	end
	empty.Text = if #ids == 0 then "No weapons yet. Choose a class to receive your first one." else ""
	local id = selected.Armory or ""
	local chest, w = Chests[id], (WeaponDefs :: Any)[id]
	local stars, dupes = starsOf(snap, id)
	local count = if chest then (snap.bag and snap.bag.chests[id]) or 0 else 0
	return `{id}|{stars}|{dupes}|{count}|{p.equipped}|{p.class}`,
		function()
			if chest and count > 0 then
				drawChestDetail(chest, count)
			elseif w then
				drawWeaponDetail(snap, w)
			end
		end
end

-- Creatures --------------------------------------------------------------------------------------------------------

local function nameOf(c: any): string
	return if type(c.n) == "string" and c.n ~= "" then c.n else speciesName(c.s)
end

local function mutationOf(c: any): string?
	return if c.m and c.m > 0 then CreatureView.Mutations[c.m] else nil
end

local function sortCreatures(list: { any }, team: { any })
	table.sort(list, function(a: any, b: any): boolean
		local ta, tb = table.find(team, a.id) ~= nil, table.find(team, b.id) ~= nil
		if ta ~= tb then
			return ta
		elseif (a.f == true) ~= (b.f == true) then
			return a.f == true
		end
		local x, y = 0, 0
		if sortBy == "Stats" then
			x, y = a.g or 0, b.g or 0
		elseif sortBy == "Level" then
			x, y = a.l or 1, b.l or 1
		elseif sortBy == "Newest" then
			x, y = a.t or 0, b.t or 0
		elseif sortBy == "Species" and a.s ~= b.s then
			return speciesName(a.s) < speciesName(b.s)
		end
		if x ~= y then
			return x > y
		elseif a.r ~= b.r then
			return (a.r or 1) > (b.r or 1)
		elseif (a.g or 0) ~= (b.g or 0) then
			return (a.g or 0) > (b.g or 0)
		end
		return tostring(a.id) < tostring(b.id)
	end)
end

local function qualityColor(q: number): Color3
	local low, mid, high =
		Color3.fromRGB(226, 122, 104), Color3.fromRGB(236, 200, 116), Color3.fromRGB(150, 214, 128)
	return if q < 0.5 then low:Lerp(mid, q * 2) else mid:Lerp(high, (q - 0.5) * 2)
end

local function formatStat(name: string, v: number): string
	if name == "AttackSpeed" then
		return string.format("%.2f a second", v)
	elseif name == "MovementSpeed" then
		return string.format("%.1f", v)
	elseif name == "Income" then
		return string.format("%.1f a minute", v)
	end
	return UiKit.number(v)
end

local spinning: { id: string, frame: Frame }? = nil

local function drawFeed(snap: Any, c: any, def: any)
	local food = Foods[def.food]
	local have = math.floor(tonumber(snap.bag and snap.bag.food and snap.bag.food[def.food]) or 0)
	local per = CreatureStats.foodXp(c.s, def.food)
	local f = box()
	local need = CreatureStats.xpToNext(c.l)
	if not need then
		line(
			f,
			"Full grown: level 50, the highest there is.",
			{ size = 14, color = Color.gold, align = CENTRE }
		)
		return
	end
	local head = row(f, 28, 6)
	UiKit.icon(head, if food then food.icon else "apple", 28).LayoutOrder = 1
	local title = UiKit.text(head, `{if food then food.plural else "Food"}: {UiKit.number(have)}`, {
		size = 15,
		bold = true,
		wrap = false,
		order = 2,
	})
	title.Size = UDim2.new(1, -40, 0, 22)
	if have <= 0 or per <= 0 then
		line(f, "Pick them from the golden trees in the forest, or buy some at the market.", {
			size = 13,
			color = Color.dim,
		})
		return
	end
	-- never more than reaches the level cap: food is not for wasting
	local most = math.max(1, math.min(have, CreatureStats.foodToCap(c.l, c.x or 0, per)))
	feedAmount = math.clamp(feedAmount, 1, most)
	local function after(n: number): string
		local level, xp = CreatureStats.addXp(c.l, c.x or 0, n * per)
		if level > c.l then
			return `Level {c.l} to {level}`
		end
		return `+{n * per} XP  ({math.floor(xp / need * 100)}% to level {c.l + 1})`
	end
	local step = row(f, UiKit.tap(36), 6)
	local function stepper(text: string, by: number, width: number)
		local b = UiKit.button(step, text, function()
			feedAmount = math.clamp(feedAmount + by, 1, most)
			Inventory.refresh()
		end, "quiet")
		b.LayoutOrder = nextOrder()
		b.Size = UDim2.fromOffset(UiKit.tap(width, math.max(width, 54)), UiKit.tap(34))
		UiKit.setEnabled(b, if by < 0 then feedAmount > 1 else feedAmount < most)
	end
	stepper("−", -1, 38)
	local amount =
		UiKit.text(step, tostring(feedAmount), { size = 18, bold = true, align = CENTRE, wrap = false })
	amount.LayoutOrder = nextOrder()
	amount.Size = UDim2.fromOffset(UiKit.tap(52, 44), 26)
	stepper("+", 1, 38)
	stepper("+10", 10, 52)
	line(f, after(feedAmount), { size = 14, color = Color.xp })
	local go = row(f, UiKit.tap(38), 8)
	local one = UiKit.button(go, `Feed {feedAmount}`, function()
		Net.fire("CreatureAction", "feed", c.id, feedAmount)
		feedAmount = 1
	end, "confirm")
	one.LayoutOrder = 1
	one.Size = UDim2.new(0.5, -4, 0, UiKit.tap(38))
	local all = UiKit.button(go, `Feed all ({most})`, function()
		Net.fire("CreatureAction", "feedAll", c.id)
		feedAmount = 1
	end, "quiet")
	all.LayoutOrder = 2
	all.Size = UDim2.new(0.5, -4, 0, UiKit.tap(38))
	if most > 1 then
		line(f, `All: {after(most)}`, { size = 13, color = Color.dim })
	end
end

local function drawName(c: any)
	if renaming ~= c.id then
		line(detail, nameOf(c), { size = 24, title = true, align = CENTRE })
		return
	end
	local r = row(detail, UiKit.tap(40), 6)
	local input = Instance.new("TextBox")
	input.LayoutOrder = 1
	input.Size = UDim2.new(1, -160, 0, UiKit.tap(38))
	input.BackgroundColor3 = Color3.fromRGB(18, 13, 16)
	input.Font = UiKit.Font.body
	input.TextSize = 16
	input.TextColor3 = Color.parchment
	input.PlaceholderText = speciesName(c.s)
	input.PlaceholderColor3 = Color.dim
	input.Text = if c.n then tostring(c.n) else ""
	input.ClearTextOnFocus = false
	input.TextTruncate = Enum.TextTruncate.AtEnd
	UiKit.corner(input, 6)
	UiKit.stroke(input, Color.gold, 1.5)
	input.Parent = r
	local most = (CreatureConfig :: any).NameMaxLength or 20
	input:GetPropertyChangedSignal("Text"):Connect(function()
		local n = utf8.len(input.Text)
		if n and n > most then
			input.Text = input.Text:sub(1, (utf8.offset(input.Text, most + 1) or most + 1) - 1)
		end
	end)
	local function save()
		if renaming == c.id then
			renaming = nil
			if input.Text ~= (c.n or "") then
				Net.fire("CreatureAction", "rename", c.id, input.Text)
			end
			Inventory.refresh()
		end
	end
	local ok = UiKit.button(r, "Save", save, "confirm")
	ok.LayoutOrder = 2
	ok.Size = UDim2.fromOffset(74, UiKit.tap(38))
	local no = UiKit.button(r, "Back", function()
		renaming = nil
		Inventory.refresh()
	end, "quiet")
	no.LayoutOrder = 3
	no.Size = UDim2.fromOffset(74, UiKit.tap(38))
	input.FocusLost:Connect(function(enter)
		if enter then
			save()
		end
	end)
	task.defer(function()
		if input.Parent then
			input:CaptureFocus()
		end
	end)
end

local function isStationed(snap: Any, id: string): boolean
	local list = snap.plot and snap.plot.stationed
	if type(list) ~= "table" then
		return false
	end
	for k, v in list do
		if v == id or (type(v) == "table" and v.id == id) or (k == id and v == true) then
			return true
		end
	end
	return false
end

local function drawCreatureDetail(snap: Any, c: any, team: { any }, slots: number)
	local tier = TIERS[c.r] or "Common"
	local tint = rarityColor(tier)
	local mutation = mutationOf(c)
	local def = Companions.get(c.s)

	-- the turning 3D picture is kept while the same creature stays selected
	local view: Frame
	if spinning and spinning.id == c.id then
		view = spinning.frame
	else
		if spinning then
			spinning.frame:Destroy()
		end
		view = Instance.new("Frame")
		view.Size = UDim2.new(1, 0, 0, UiKit.tap(164, 140))
		view.BackgroundColor3 = tint:Lerp(Color.ink, 0.62)
		view.BorderSizePixel = 0
		UiKit.corner(view, 8)
		UiKit.shade(view, 0.45)
		if not UiKit.frame(view, "card", tint) then
			UiKit.stroke(view, tint, 2)
		end
		local species = (SpeciesDefs :: Any)[c.s]
		CreatureView.build(view, species and species.modelName, mutation)
		spinning = { id = c.id, frame = view }
	end
	view.LayoutOrder = nextOrder()
	view.Parent = detail
	local oldHeart = view:FindFirstChild("Favourite")
	if oldHeart then
		oldHeart:Destroy()
	end
	local heart = Instance.new("TextButton")
	heart.Name = "Favourite"
	heart.Text = ""
	heart.BackgroundTransparency = 1
	heart.AnchorPoint = Vector2.new(1, 0)
	heart.Position = UDim2.new(1, -8, 0, 8)
	heart.Size = UDim2.fromOffset(UiKit.tap(40), UiKit.tap(40))
	heart.ZIndex = 5
	UiKit.icon(heart, if c.f then "heart" else "heartEmpty", 36, Color3.fromRGB(226, 112, 142))
	heart.Activated:Connect(function()
		Net.fire("CreatureAction", "favorite", c.id)
	end)
	heart.Parent = view

	drawName(c)
	local bits = tier
	if c.n then
		bits ..= ` {speciesName(c.s)}`
	end
	if mutation then
		bits ..= `  ·  {mutation} mutation`
	end
	line(detail, bits, { size = 14, bold = true, color = tint, align = CENTRE })
	local need = CreatureStats.xpToNext(c.l)
	local back, set = UiKit.bar(detail, UDim2.new(1, 0, 0, 20), Color.xp)
	back.LayoutOrder = nextOrder()
	set(
		if need then (c.x or 0) / need else 1,
		if need then `Level {c.l}   {UiKit.number(c.x or 0)} / {UiKit.number(need)} XP` else `Level {c.l}`
	)

	local actions = row(detail, UiKit.tap(44), 8)
	local inTeam = table.find(team, c.id) ~= nil
	local working = isStationed(snap, c.id)
	local full = #team >= slots
	local equip = UiKit.button(
		actions,
		if inTeam then "Take off team" elseif full then "Team is full" else "Add to team",
		function()
			Net.fire("HomeAction", if inTeam then "unequip" else "equip", c.id)
		end,
		if inTeam then "quiet" else "confirm"
	)
	equip.LayoutOrder = 1
	equip.Size = UDim2.new(0.62, -4, 0, UiKit.tap(42))
	equip:SetAttribute("Sfx", if inTeam then "unequip" else "equip")
	UiKit.setEnabled(equip, inTeam or not full)
	local rename = UiKit.button(actions, "Rename", function()
		renaming = c.id
		Inventory.refresh()
	end, "quiet")
	rename.LayoutOrder = 2
	rename.Size = UDim2.new(0.38, -4, 0, UiKit.tap(42))
	if working then
		line(detail, "Tending your grove", { size = 13, color = Color.gold, align = CENTRE })
	end

	local stats = box()
	line(stats, ROLE_TEXT[def.role] or def.role, { size = 15, bold = true, color = Color.gold })
	local values = CreatureStats.derive(c) :: any
	local range = (CreatureConfig.RarityStatMultiplier :: Any)[tier] or { 1, 1.5 }
	for _, name in CreatureStats.Names do
		local m = (c.st and c.st[name]) or c.g or 1
		local q = math.clamp((m - range[1]) / math.max(0.01, range[2] - range[1]), 0, 1)
		statLine(
			stats,
			name,
			STAT_LABEL[name],
			formatStat(name, values[name]),
			`x{string.format("%.2f", m)}`,
			qualityColor(q)
		)
	end
	local s = def.signature
	abilityBox(COMPANION_ICON[s.kind] or "Power", s.name, seconds(s.cooldown), s.blurb, tint)
	drawFeed(snap, c, def)
	if def.lore ~= "" then
		line(detail, def.lore, { size = 13, color = Color.dim, align = CENTRE })
	end

	local why = if c.f
		then "Favourites can't be released."
		elseif inTeam then "Take it off the team before letting it go."
		elseif working then "Call it back from your grove before letting it go."
		else nil
	if why then
		line(detail, why, { size = 13, color = Color.dim, align = CENTRE })
	elseif confirmRelease == c.id then
		local ask = box(Color.danger)
		line(ask, `Let {nameOf(c)} go? It returns to the forest for ever.`, { size = 14, align = CENTRE })
		local r = row(ask, UiKit.tap(40), 8)
		local no = UiKit.button(r, "Keep", function()
			confirmRelease = nil
			Inventory.refresh()
		end, "confirm")
		no.LayoutOrder = 1
		no.Size = UDim2.new(0.5, -4, 0, UiKit.tap(38))
		local yes = UiKit.button(r, "Let it go", function()
			confirmRelease = nil
			selected.Creatures = nil
			Net.fire("CreatureAction", "release", c.id)
		end, "danger")
		yes.LayoutOrder = 2
		yes.Size = UDim2.new(0.5, -4, 0, UiKit.tap(38))
		yes:SetAttribute("Sfx", "release")
	else
		local b = UiKit.button(detail, "Release", function()
			confirmRelease = c.id
			Inventory.refresh()
		end, "danger")
		b.LayoutOrder = nextOrder()
		b.Size = UDim2.new(1, 0, 0, UiKit.tap(36))
	end
end

local teamKey = ""
local function drawTeam(byId: { [string]: any }, team: { any }, slots: number)
	local key = tostring(slots)
	for i = 1, CreatureConfig.MaxActiveTeam do
		local c = byId[tostring(team[i])]
		key ..= if c then `|{c.id},{c.l},{c.id == selected.Creatures}` else "|"
	end
	if key == teamKey then
		return
	end
	teamKey = key
	UiKit.clear(teamRow)
	for i = 1, CreatureConfig.MaxActiveTeam do
		local c = byId[tostring(team[i])]
		local open = i <= slots
		local tint = if c then rarityColor(TIERS[c.r] or "Common") else Color.line
		local slot = Instance.new("TextButton")
		slot.Text = ""
		slot.AutoButtonColor = false
		slot.LayoutOrder = i
		slot.Size = UDim2.fromOffset(62, 62)
		slot.BackgroundColor3 = if c then tint:Lerp(Color.ink, 0.6) else Color3.fromRGB(20, 15, 18)
		slot.BackgroundTransparency = if open then 0 else 0.4
		UiKit.corner(slot, 31)
		if open and UiKit.ornament(slot, "portrait", tint:Lerp(Color3.new(1, 1, 1), 0.15)) then
			(slot:FindFirstChild("Art") :: ImageLabel).ZIndex = 3
		else
			UiKit.stroke(slot, tint, if c then 2.5 else 1.5)
		end
		if c then
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromOffset(9, 7)
			holder.Size = UDim2.fromOffset(44, 44)
			holder.Parent = slot
			local species = (SpeciesDefs :: Any)[c.s]
			CreatureView.portrait(holder, species and species.modelName, mutationOf(c))
			local l =
				UiKit.text(slot, tostring(c.l), { size = 13, bold = true, align = CENTRE, wrap = false })
			l.AnchorPoint = Vector2.new(0.5, 1)
			l.Position = UDim2.new(0.5, 0, 1, 3)
			l.Size = UDim2.fromOffset(28, 17)
			l.BackgroundTransparency = 0
			l.BackgroundColor3 = Color.ink
			l.ZIndex = 4
			UiKit.corner(l, 6)
			slot.Activated:Connect(function()
				selected.Creatures = c.id
				confirmRelease, renaming, feedAmount = nil, nil, 1
				Inventory.refresh()
			end)
		else
			slot.Selectable = false
			local l =
				UiKit.text(slot, if open then "+" else `Lv {PlayerConfig.ActiveSlotUnlockLevels[i] or "?"}`, {
					size = if open then 26 else 13,
					bold = true,
					color = Color.dim,
					align = CENTRE,
					wrap = false,
				})
			l.Size = UDim2.fromScale(1, 1)
		end
		slot.Parent = teamRow
	end
	local note =
		UiKit.text(teamRow, if UiScale.compact() then `{#team} / {slots}` else `Team {#team} of {slots}`, {
			size = 15,
			bold = true,
			color = Color.dim,
			wrap = false,
			order = 9,
		})
	note.Size = UDim2.fromOffset(UiKit.tap(110, 50), 24)
end

local function drawCreatures(snap: Any): (string, () -> ())
	local seeds = snap.seeds or {}
	local info = seeds.team or {}
	local team: { any } = info.active or {}
	local slots = info.slots or 1
	local byId: { [string]: any } = {}
	local biomes: { string } = {}
	local list = {}
	for _, c in seeds.creatures or {} do
		byId[c.id] = c
		local def = (SpeciesDefs :: Any)[c.s]
		local home = if def then def.biome else "?"
		if not table.find(biomes, home) then
			table.insert(biomes, home)
		end
	end
	if not table.find(biomes, biome) then
		biome = "All"
	end
	for _, c in seeds.creatures or {} do
		local def = (SpeciesDefs :: Any)[c.s]
		if biome == "All" or (def and def.biome == biome) then
			table.insert(list, c)
		end
	end
	sortCreatures(list, team)

	for _, name in SORTS do
		chip(toolbar, name, sortBy == name, 82, function()
			sortBy = name
			Inventory.refresh()
		end)
	end
	if #biomes > 1 then -- a filter only helps once creatures come from more than one place
		table.sort(biomes)
		chip(
			toolbar,
			if biome == "All" then "Every biome" else BIOME_NAME[biome] or biome,
			biome ~= "All",
			130,
			function()
				local i = table.find(biomes, biome) or 0
				biome = biomes[i + 1] or "All"
				Inventory.refresh()
			end
		)
	end

	if not selected.Creatures or not byId[selected.Creatures] then
		selected.Creatures = if list[1] then list[1].id else nil
	end
	drawTeam(byId, team, slots)
	for i, c in list do
		local tier = TIERS[c.r] or "Common"
		local edge = rarityColor(tier)
		local mutation = mutationOf(c)
		local inTeam = table.find(team, c.id) ~= nil
		local working = isStationed(snap, c.id)
		card(c.id, `{c.l}|{c.n}|{c.f}|{inTeam}|{working}`, i, edge, selected.Creatures == c.id, function(b)
			local glow = Instance.new("Frame")
			glow.BackgroundColor3 = edge:Lerp(Color.ink, 0.5)
			glow.BorderSizePixel = 0
			glow.Position = UDim2.fromOffset(8, 8)
			glow.Size = UDim2.new(1, -16, 0, 74)
			glow.ZIndex = 0
			UiKit.corner(glow, 6)
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new(0.15, 1)
			fade.Parent = glow
			glow.Parent = b
			portrait(b, c.id, c.s, mutation)
			if c.f then
				UiKit.icon(b, "heart", 22, Color3.fromRGB(226, 112, 142)).Position = UDim2.new(1, -29, 0, 7)
			end
			if mutation then
				UiKit.icon(b, mutation, 24, CreatureView.MutationTint[mutation]).Position =
					UDim2.fromOffset(7, 7)
			end
			cardText(b, nameOf(c), 86, 14, Color.parchment, true)
			cardText(b, `{tier}  ·  Lv {c.l}`, 105, 13, edge, true)
			if inTeam then
				ribbon(b, "On the team", Color.moss)
			elseif working then
				ribbon(b, "In the grove", Color3.fromRGB(140, 104, 58))
			end
		end)
	end
	empty.Text = if #list == 0
		then "No creatures yet. Defeat one in the forest, bring its Soul Seed home and hatch it on a Soul Strand."
		else ""
	local c = byId[selected.Creatures or ""]
	if not c then
		return "none", function() end
	end
	local def = Companions.get(c.s)
	local food = (snap.bag and snap.bag.food and snap.bag.food[def.food]) or 0
	local inTeam = table.find(team, c.id) ~= nil
	return `{c.id}|{c.l}|{c.x}|{c.n}|{c.f}|{food}|{inTeam}|{#team}|{slots}|{isStationed(snap, c.id)}|{confirmRelease}|{renaming}|{feedAmount}`,
		function()
			drawCreatureDetail(snap, c, team, slots)
		end
end

-- Seeds --------------------------------------------------------------------------------------------------------------

type SeedGroup = { id: string, species: string, where: string, count: number, note: string, color: Color3 }

local function drawSeeds(snap: Any): (string, () -> ())
	local seeds = snap.seeds or {}
	local groups: { SeedGroup } = {}
	local byKey: { [string]: SeedGroup } = {}
	local function add(species: string, where: string, note: string, color: Color3, apart: string?)
		local key = `{where}:{species}:{apart or ""}`
		local g = byKey[key]
		if g then
			g.count += 1
			return
		end
		g = { id = key, species = species, where = where, count = 1, note = note, color = color }
		byKey[key] = g
		table.insert(groups, g)
	end
	for _, s in seeds.carried or {} do
		add(s.speciesId, "Carried", "Lost if you fall", Color3.fromRGB(226, 140, 110))
	end
	if seeds.reserved then
		add(seeds.reserved.speciesId, "Kept safe", "Yours when you bank", Color.gold)
	end
	for i, s in seeds.slots or {} do
		if type(s) == "table" then
			add(
				s.speciesId,
				"On a strand",
				if s.done then "Ready to hatch" else "Growing",
				if s.done then Color.gold else Color3.fromRGB(180, 150, 230),
				tostring(i)
			)
		end
	end
	for _, s in seeds.banked or {} do
		add(s.speciesId, "In the vault", "Safe for ever", Color.xp)
	end
	local l = UiKit.text(toolbar, `Carrying {#(seeds.carried or {})} of {seeds.capacity or 3}`, {
		size = 16,
		bold = true,
		wrap = false,
	})
	l.Size = UDim2.fromOffset(300, 24)
	if not byKey[selected.Seeds or ""] then
		selected.Seeds = if groups[1] then groups[1].id else nil
	end
	for i, g in groups do
		card(g.id, `{g.count}|{g.note}`, i, g.color, selected.Seeds == g.id, function(c)
			local e = emblem(c, "seed", 78, Color3.fromRGB(176, 104, 214))
			e.Position = UDim2.new(0.5, -39, 0, 10)
			cardText(
				c,
				`{speciesName(g.species)}{if g.count > 1 then `  x{g.count}` else ""}`,
				92,
				14,
				Color.parchment,
				true
			)
			cardText(c, g.where, 112, 13, g.color, true)
			cardText(c, g.note, 131, 12, Color.dim)
		end)
	end
	empty.Text = if #groups == 0
		then "No Soul Seeds. Creatures leave them behind when they are defeated."
		else ""
	local g = byKey[selected.Seeds or ""]
	return `{selected.Seeds}|{if g then `{g.count}{g.note}` else ""}`,
		function()
			if not g then
				line(detail, "Soul Seeds", { size = 24, title = true, align = CENTRE })
				line(
					detail,
					"Defeat a creature, claim the seed it leaves, and bring it home before you fall.",
					{
						size = 14,
						align = CENTRE,
					}
				)
				return
			end
			local def = (SpeciesDefs :: Any)[g.species]
			picture("seed", Color3.fromRGB(176, 104, 214))
			detailTitle(
				`{speciesName(g.species)} Seed`,
				`{g.where}{if g.count > 1 then `  ·  {g.count}` else ""}`,
				g.color
			)
			line(
				detail,
				if g.where == "Carried"
					then "Bank it at the Seed Vault, or hang it on a Soul Strand by the Mother Tree."
					elseif
						g.where == "On a strand"
					then "Return to the Soul Strands when it is ready, and crack it open."
					else "Hang it on a Soul Strand by the Mother Tree to hatch it.",
				{ size = 14, align = CENTRE }
			)
			local wild = def and RarityConfig.SpawnRarity[def.spawnRarity]
			if wild then
				local facts = box()
				statLine(facts, "seed", "Time on the strand", `{math.ceil(wild.hatchSeconds / 60)} min`)
			end
			local odds = seeds.odds
			if type(odds) == "table" then
				local f = box()
				line(f, "What it may become", { size = 17, title = true })
				for _, tier in TIERS do
					local o = tonumber(odds[tier]) or 0
					if o > 0 then
						local r = Instance.new("Frame")
						r.BackgroundTransparency = 1
						r.LayoutOrder = nextOrder()
						r.Size = UDim2.new(1, 0, 0, 20)
						UiKit.text(
							r,
							tier,
							{ size = 14, bold = true, color = rarityColor(tier), wrap = false }
						)
						UiKit.text(r, `{o}%`, { size = 14, align = RIGHT, wrap = false })
						r.Parent = f
					end
				end
			end
		end
end

-- Window ---------------------------------------------------------------------------------------------------------------

local detailKey = ""
local detailId: string? = nil
local detailScroll: ScrollingFrame
local toolKey = ""
local shownSection = ""

local function paintTabs()
	for id, b in tabs do
		local on = id == section
		b.BackgroundColor3 = if on then Color.card:Lerp(Color.gold, 0.24) else Color.bark
		local s = b:FindFirstChildOfClass("UIStroke")
		if s then
			s.Color = if on then Color.gold else Color.line
			s.Thickness = if on then 2.5 else 1.5
		end
	end
end

local sideKey = ""
local function paintSide(snap: Any)
	local wallet = snap.wallet or {}
	local lines: { { string } } = {
		{ "gold", UiKit.number(wallet.gold or 0) },
		{ "ruby", UiKit.number(wallet.rubies or 0) },
	}
	for id, food in Foods do
		table.insert(
			lines,
			{ food.icon, UiKit.number((snap.bag and snap.bag.food and snap.bag.food[id]) or 0) }
		)
	end
	local key = ""
	for _, l in lines do
		key ..= l[2] .. "|"
	end
	if key == sideKey then
		return
	end
	sideKey = key
	UiKit.clear(sideInfo)
	for i, l in lines do
		UiKit.iconText(sideInfo, l[1], l[2], 16).LayoutOrder = i
	end
end

function Inventory.refresh()
	local w = window
	if not w or not w.isOpen() then
		return
	end
	local snap: Any = State.current or {}
	if section ~= shownSection then
		shownSection = section
		grid.CanvasPosition = Vector2.zero
		detailKey, toolKey = "", ""
		table.clear(waitingPortraits)
		for id, c in cards do
			c.frame:Destroy()
			cards[id] = nil
		end
		table.clear(portraits)
		paintTabs()
		local creatures = section == "Creatures"
		teamRow.Visible = creatures
		local top = if creatures then 74 else 0
		toolbar.Position = UDim2.fromOffset(0, top)
		gridHolder.Position = UDim2.fromOffset(0, top + TOOLBAR + 6)
		gridHolder.Size = UDim2.new(1, 0, 1, -top - TOOLBAR - 6)
	end
	paintSide(snap)

	-- the toolbar is cheap but holds buttons: redraw it only when it would look different
	local p = snap.player or {}
	local seeds = snap.seeds or {}
	local newTool =
		`{section}|{sortBy}|{biome}|{classOnly}|{p.class}|{#(p.weapons or {})}|{#(seeds.carried or {})}|{#(seeds.creatures or {})}`
	local keep = newTool == toolKey
	local realToolbar = toolbar
	local scratch: Frame? = nil
	if keep then
		scratch = Instance.new("Frame")
		toolbar = scratch :: Frame
	else
		toolKey = newTool
		UiKit.clear(toolbar)
	end

	beginCards()
	local key, draw
	if section == "Armory" then
		key, draw = drawArmory(snap)
	elseif section == "Creatures" then
		key, draw = drawCreatures(snap)
	else
		key, draw = drawSeeds(snap)
	end
	endCards()
	toolbar = realToolbar
	if scratch then
		scratch:Destroy()
	end
	empty.Visible = empty.Text ~= ""

	key = `{section}|{key}`
	if key == detailKey then
		return
	end
	detailKey = key
	if detailId ~= selected[section] then
		detailId = selected[section]
		detailScroll.CanvasPosition = Vector2.zero
	end
	-- keep the turning picture out of the sweep; drawCreatureDetail puts it back or replaces it
	if spinning then
		spinning.frame.Parent = nil
	end
	UiKit.clear(detail)
	order = 0
	draw()
	if spinning and spinning.frame.Parent == nil then
		spinning.frame:Destroy()
		spinning = nil
	end
end

local function build(): UiKit.Window
	local w = UiKit.window("Inventory", "Bag", Vector2.new(1060, 620), function()
		confirmRelease, renaming, feedAmount = nil, nil, 1
		shownSection = "" -- draw everything afresh
		teamKey, sideKey = "", ""
		Inventory.refresh()
	end)
	local side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.Size = UDim2.new(0, 142, 1, 0)
	UiKit.list(side, 8)
	side.Parent = w.body
	for i, s in SECTIONS do
		local b = Instance.new("TextButton")
		b.Name = s.id
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.Size = UDim2.new(1, 0, 0, 58)
		b.BackgroundColor3 = Color.bark
		b:SetAttribute("Sfx", "tab")
		UiKit.corner(b, 8)
		UiKit.shade(b, 0.8)
		UiKit.stroke(b, Color.line, 1.5)
		UiKit.icon(b, s.icon, 38).Position = UDim2.fromOffset(8, 10)
		local l = UiKit.text(b, s.id, { size = 19, title = true, wrap = false })
		l.Position = UDim2.fromOffset(52, 16)
		l.Size = UDim2.new(1, -54, 0, 26)
		b.Activated:Connect(function()
			if section ~= s.id then
				section = s.id
				confirmRelease, renaming, feedAmount = nil, nil, 1
				Inventory.refresh()
			end
		end)
		b.Parent = side
		tabs[s.id] = b
	end
	sideInfo = Instance.new("Frame")
	sideInfo.BackgroundTransparency = 1
	sideInfo.AnchorPoint = Vector2.new(0, 1)
	sideInfo.Position = UDim2.new(0, 6, 1, 0)
	sideInfo.Size = UDim2.fromOffset(130, 90)
	UiKit.list(sideInfo, 4).VerticalAlignment = Enum.VerticalAlignment.Bottom
	sideInfo.Parent = w.body

	local middle = Instance.new("Frame")
	middle.BackgroundTransparency = 1
	middle.Position = UDim2.fromOffset(156, 0)
	middle.Size = UDim2.new(1, -156 - PANE - 10, 1, 0)
	middle.Parent = w.body
	teamRow = Instance.new("Frame")
	teamRow.BackgroundTransparency = 1
	teamRow.Size = UDim2.new(1, 0, 0, 68)
	UiKit.list(teamRow, UiKit.tap(12, 8), true)
	teamRow.Parent = middle
	toolbar = Instance.new("Frame")
	toolbar.BackgroundTransparency = 1
	toolbar.Size = UDim2.new(1, 0, 0, TOOLBAR)
	UiKit.list(toolbar, UiKit.tap(6, 4), true)
	toolbar.Parent = middle
	gridHolder = UiKit.panel(middle, UDim2.new(1, 0, 1, -TOOLBAR - 6))
	gridHolder.BackgroundColor3 = Color3.fromRGB(24, 18, 21)
	grid = UiKit.scroll(gridHolder, UDim2.new(1, -10, 1, -12), UDim2.fromOffset(8, 6))
	UiKit.grid(
		grid,
		if UiScale.compact() then Vector2.new(126, 152) else Vector2.new(156, 158),
		UiKit.tap(9, 8)
	)
	UiKit.pad(grid, 4)
	empty = UiKit.text(gridHolder, "", { size = 16, color = Color.dim, align = CENTRE })
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.fromScale(0.5, 0.42)
	empty.Size = UDim2.new(1, -90, 0, 24)

	local pane = UiKit.panel(w.body, UDim2.new(0, PANE, 1, 0))
	pane.AnchorPoint = Vector2.new(1, 0)
	pane.Position = UDim2.fromScale(1, 0)
	local scroll = UiKit.scroll(pane, UDim2.new(1, -8, 1, -12), UDim2.fromOffset(4, 6))
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	detailScroll = scroll
	-- inset by position, not UIPadding: scale children ignored the padding inside the scroller
	detail = Instance.new("Frame")
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.fromOffset(9, 6)
	detail.Size = UDim2.new(1, -16, 0, 0)
	detail.AutomaticSize = Enum.AutomaticSize.Y
	UiKit.list(detail, 8)
	detail.Parent = scroll
	return w
end

function Inventory.isOpen(): boolean
	return window ~= nil and window.isOpen()
end

function Inventory.setOpen(on: boolean)
	local w = window or build()
	window = w
	if on then
		w.open()
	else
		w.close()
	end
end

-- which: "Armory" | "Creatures" | "Seeds" (nil = where it was left)
function Inventory.toggle(which: string?)
	if which and (which ~= section or not Inventory.isOpen()) then
		section = which
		if Inventory.isOpen() then
			Inventory.refresh()
		else
			Inventory.setOpen(true)
		end
	else
		Inventory.setOpen(not Inventory.isOpen())
	end
end

function Inventory.start()
	State.Changed:Connect(function()
		if renaming == nil then -- never pull the name box away while someone is typing
			Inventory.refresh()
		end
	end)
	RunService.Heartbeat:Connect(function()
		for _ = 1, 3 do
			local job = table.remove(waitingPortraits, 1)
			if not job then
				break
			elseif job.frame.Parent then
				CreatureView.portrait(job.frame, job.model, job.mutation)
			end
		end
	end)
end

return Inventory
