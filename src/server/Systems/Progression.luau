--!strict
-- Class pick, player XP/levels, stat allocation, respec, rebirth, weapon equipping and saved settings (GDD §10/§11).
-- Class: chosen once at start; free changes and a free respec from level 40 (class anytime in Studio for testing).
-- Rebirth (level 40, then 50, 60 ...): level, XP and points start over, everything owned stays, and gold income is
-- permanently higher (Progression.incomeMultiplier, used by whoever pays out income).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local PlayerConfig = require(Shared.Config.Player)
local Classes = require(Shared.Content.Classes)
local WeaponDefs = require(Shared.Content.Weapons)
local Curves = require(Shared.Logic.Curves)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local Blessings = require(script.Parent.Blessings)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)
local Wallet = require(script.Parent.Wallet)
local Weapons = require(script.Parent.Weapons)

local Progression = {}

-- Test tools (class switch, level, finish hatches): in Studio and on the DEV place for anyone who can join it
-- (dan and his invited testers; dan 2026-12-20). Never on a production place.
local function isDev(): boolean
	return RunService:IsStudio() or table.find(PlayerConfig.DevPlaceIds, game.PlaceId) ~= nil
end
Progression.isDev = isDev

-- Test commands of other systems (DevCommand remote): fn(player, data, number?).
local devCommands: { [string]: (Player, any, number?) -> () } = {}
function Progression.addDevCommand(name: string, fn: (Player, any, number?) -> ())
	devCommands[name] = fn
end

-- Team slots reached once stay open, also after a rebirth.
local function rememberSlots(data: any)
	local n = 0
	for _, level in PlayerConfig.ActiveSlotUnlockLevels do
		if data.player.level >= level then
			n += 1
		end
	end
	data.team.unlockedSlots = math.max(data.team.unlockedSlots or 1, n)
end

-- The level the next rebirth asks for.
local function rebirthLevel(p: any): number
	return math.min(
		PlayerConfig.MaxLevel,
		PlayerConfig.RebirthLevel + PlayerConfig.Rebirth.LevelStep * (p.rebirths or 0)
	)
end

-- Permanent multiplier on the grove's gold income from rebirths (1 = none).
function Progression.incomeShare(data: any): number
	local n = data.player.rebirths or 0
	return math.min(PlayerConfig.Rebirth.MaxIncomeMultiplier, 1 + n * PlayerConfig.Rebirth.IncomePerRebirth)
end
function Progression.incomeMultiplier(player: Player): number
	local data = PlayerData.get(player)
	return if data then Progression.incomeShare(data) else 1
end

local function reequip(player: Player)
	local char = player.Character
	if char then
		task.spawn(Weapons.equip, player, char)
	end
end

local function chooseClass(player: Player, className: string)
	local data = PlayerData.get(player)
	local def = Classes[className]
	if not data or not def then
		return
	end
	local p = data.player
	local allowed = p.class == nil
		or isDev()
		or (p.level >= PlayerConfig.RespecAndClassChangeLevel and not Character.inCombat(player))
	if not allowed or p.class == className then
		return
	end
	p.class = className
	-- class changes keep everything; the class's starter weapon is granted if missing (GDD §10)
	if not data.weapons[def.starterWeapon] then
		Weapons.grant(player, def.starterWeapon)
	end
	local current = data.equippedWeaponId and WeaponDefs[data.equippedWeaponId]
	if not current or current.class ~= className then
		data.equippedWeaponId = def.starterWeapon
	end
	reequip(player)
	Bus.fire("classChosen", player, className)
	Sync.push(player)
end

local function allocate(player: Player, stat: string)
	local data = PlayerData.get(player)
	if not data or not table.find(Stats.Names, stat :: any) then
		return
	end
	local p = data.player
	if not Stats.canAdd(p.stats, p.level, stat :: any) then
		return
	end
	p.stats[stat] += 1
	Character.applyStats(player)
	Sync.push(player)
end

local function equip(player: Player, weaponId: string)
	local data = PlayerData.get(player)
	local def = WeaponDefs[weaponId]
	if not data or not def or not data.weapons[weaponId] then
		return
	end
	if def.class ~= data.player.class or Character.inCombat(player) then
		return
	end
	data.equippedWeaponId = weaponId
	reequip(player)
	Bus.fire("weaponEquipped", player, weaponId)
	Sync.push(player)
end

local function clearPoints(player: Player, data: any)
	for _, name in Stats.Names do
		data.player.stats[name] = 0
	end
	Character.applyStats(player)
end

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

-- Free from level 40: every point comes back to be spent again.
function Progression.respec(player: Player): boolean
	local data = PlayerData.get(player)
	if not data or data.player.level < PlayerConfig.RespecAndClassChangeLevel then
		return false
	end
	if Character.inCombat(player) then
		toast(player, "Catch your breath first. Points can't be reset during a fight.")
		return false
	end
	clearPoints(player, data)
	toast(player, "Your points are yours to spend again.")
	Sync.push(player)
	return true
end

function Progression.rebirth(player: Player): boolean
	local data = PlayerData.get(player)
	if not data or data.player.level < rebirthLevel(data.player) then
		return false
	end
	if Character.inCombat(player) then
		toast(player, "Catch your breath first. A rebirth needs a quiet moment.")
		return false
	end
	rememberSlots(data)
	local p = data.player
	p.rebirths = (p.rebirths or 0) + 1
	p.level = 1
	p.xp = 0
	clearPoints(player, data)
	local percent = math.floor((Progression.incomeMultiplier(player) - 1) * 100 + 0.5)
	Net.fireClient("GameEvent", player, {
		t = "announce",
		title = "Reborn",
		text = `The Mother Tree remembers you. Your gold income is now {percent}% higher, for ever.`,
		kind = "mythic",
		seconds = 7,
	})
	Sync.push(player)
	return true
end

function Progression.addXp(player: Player, amount: number)
	local data = PlayerData.get(player)
	if not data or not (amount > 0) or amount == math.huge then
		return
	end
	local p = data.player
	if p.level >= PlayerConfig.MaxLevel then
		p.xpBeyondCap += amount
		return
	end
	p.xp += math.floor(amount + 0.5)
	local from = p.level
	local gold = 0
	while p.level < PlayerConfig.MaxLevel and p.xp >= Curves.xpToNext(PlayerConfig.XpCurve, p.level) do
		p.xp -= Curves.xpToNext(PlayerConfig.XpCurve, p.level)
		p.level += 1
		gold += PlayerConfig.LevelGold.Base + PlayerConfig.LevelGold.PerLevel * p.level
	end
	if p.level > from then
		rememberSlots(data)
		Wallet.add(player, "gold", gold)
		Net.fireClient("GameEvent", player, { t = "reward", reward = { gold = gold }, reason = "level" })
		Bus.fire("levelUp", player, p.level, from)
		local char = player.Character
		if char then
			Net.fireAll("CombatEvent", { t = "levelup", target = char, level = p.level })
		end
	end
	Sync.push(player)
end

-- Every weapon in a fixed order (class, then rarity), for trying them out. Lent, not given: it isn't added to the
-- save's collection.
local CLASS_ORDER = { Warrior = 1, Mage = 2, Ranger = 3, Summoner = 4 }
local roster: { string } = {}
for id in WeaponDefs :: any do
	table.insert(roster, id)
end
table.sort(roster, function(a: string, b: string): boolean
	local x, y = WeaponDefs[a], WeaponDefs[b]
	if x.class ~= y.class then
		return CLASS_ORDER[x.class] < CLASS_ORDER[y.class]
	end
	local px, py = CombatConfig.RarityPower[x.rarity], CombatConfig.RarityPower[y.rarity]
	return if px ~= py then px < py else a < b
end)

local function lendWeapon(player: Player, data: any, index: number)
	local id = roster[(math.floor(index) - 1) % #roster + 1]
	data.player.class = WeaponDefs[id].class
	data.equippedWeaponId = id
	reequip(player)
	Bus.fire("weaponLent", player)
end

local function devCommand(player: Player, cmd: string, arg: any)
	if not isDev() then
		return
	end
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if cmd == "level" and type(arg) == "number" then
		local from = data.player.level
		data.player.level = math.clamp(math.floor(arg), 1, PlayerConfig.MaxLevel)
		data.player.xp = 0
		rememberSlots(data)
		if data.player.level > from then
			Bus.fire("levelUp", player, data.player.level, from)
		end
	elseif cmd == "gold" then
		Wallet.add(player, "gold", math.clamp(tonumber(arg) or 500, 1, 1e7))
	elseif cmd == "weapon" then -- 1..28 = that one
		lendWeapon(player, data, tonumber(arg) or 1)
	elseif cmd == "weaponStep" then -- 1 = the next one, -1 = the one before
		lendWeapon(player, data, (table.find(roster, data.equippedWeaponId) or 0) + (tonumber(arg) or 1))
	elseif cmd == "startOver" then
		PlayerData.startOver(player)
	elseif cmd == "resetStats" then
		clearPoints(player, data)
	elseif devCommands[cmd] then
		devCommands[cmd](player, data, arg)
	elseif cmd == "phase" then -- 0 = the clock runs, 1 = always day, 2 = always night
		workspace:SetAttribute("ForcePhase", if arg == 1 then "Day" elseif arg == 2 then "Night" else nil)
	elseif cmd == "finishHatch" then
		for _, slot in data.hatchery.slots do
			slot.progress = slot.required -- Seeds' tick marks it done within a second
		end
	elseif cmd == "tpCreature" then
		-- Studio test helper: stand ~20 studs from the nearest live creature
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local best: BasePart? = nil
			local bestD = math.huge
			for _, m in CollectionService:GetTagged("Creature") do
				local r = (
					m:FindFirstChild("HumanoidRootPart") or (m:IsA("Model") and m.PrimaryPart)
				) :: BasePart?
				if r and (tonumber(m:GetAttribute("HP")) or 0) > 0 then
					local d = (r.Position - root.Position).Magnitude
					if d < bestD then
						best, bestD = r, d
					end
				end
			end
			if best then
				local at = best.Position + Vector3.new(20, 4, 0)
				local char = root.Parent :: Model
				char:PivotTo(CFrame.lookAt(at, Vector3.new(best.Position.X, at.Y, best.Position.Z)))
			end
		end
	end
	Sync.push(player)
end

function Progression.init()
	Net.on("ChooseClass", function(c)
		return type(c) == "string" and #c < 20
	end, chooseClass)
	Net.on("AllocateStat", function(s)
		return type(s) == "string" and #s < 20
	end, allocate)
	Net.on("EquipWeapon", function(w)
		return type(w) == "string" and #w < 64
	end, equip)
	Net.on("DevCommand", function(c, a)
		return type(c) == "string" and #c < 20 and (a == nil or (type(a) == "number" and a == a))
	end, devCommand)
	-- settings window: only known keys, numbers inside their range (Config/Player)
	Net.on("SaveSettings", function(key, value)
		if type(key) ~= "string" then
			return false
		end
		if PlayerConfig.SettingRanges[key] then
			return type(value) == "number" and value == value
		end
		return table.find(PlayerConfig.SettingToggles, key) ~= nil and type(value) == "boolean"
	end, function(player, key: string, value: any)
		local data = PlayerData.get(player)
		if not data then
			return
		end
		local range = PlayerConfig.SettingRanges[key]
		data.settings[key] = if range
			then math.clamp(math.floor(value * 100 + 0.5) / 100, range[1], range[2])
			else value
	end)
	Sync.register("player", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local p = data.player
		local owned = {}
		for id in data.weapons do
			table.insert(owned, id)
		end
		return {
			class = p.class,
			level = p.level,
			xp = p.xp,
			xpToNext = Curves.xpToNext(PlayerConfig.XpCurve, p.level),
			stats = p.stats,
			available = Stats.available(p.level) - Stats.spent(p.stats),
			cap = Stats.capFor(p.level),
			weapons = owned,
			equipped = data.equippedWeaponId,
			dev = isDev(),
			settings = table.clone(data.settings),
			canRespec = p.level >= PlayerConfig.RespecAndClassChangeLevel,
			rebirths = p.rebirths or 0,
			rebirthLevel = rebirthLevel(p),
			incomeMultiplier = Progression.incomeMultiplier(player),
		}
	end)
end

function Progression.start()
	PlayerData.Loaded:Connect(function(player, data)
		rememberSlots(data)
		if data.player.class then
			local def = Classes[data.player.class]
			if def then
				if not data.weapons[def.starterWeapon] then
					Weapons.grant(player, def.starterWeapon)
				end
				data.equippedWeaponId = data.equippedWeaponId or def.starterWeapon
			end
		end
		Sync.push(player)
	end)
	Creatures.Defeated:Connect(function(a: any, killer: Player?)
		local cfg = PlayerConfig.KillXp
		local full = a.species.hp * cfg.PerHp * (a.rewardScale or 1) -- the scale goes with the creature's level
		full = if a.species.id:sub(1, 5) == "boss_" then 0 else math.min(full, cfg.Max)
		local maxHp = tonumber(a.model:GetAttribute("MaxHP")) or a.species.hp
		local function pay(player: Player, share: number, final: boolean)
			local xp = share * Blessings.multiplier(player, "xp")
			Progression.addXp(player, xp)
			Bus.fire("kill", player, a.species.id, final)
			if xp <= 0 then
				return
			end
			Net.fireClient("CombatEvent", player, {
				t = "reward",
				target = a.model,
				pos = a.root.Position,
				xp = math.floor(xp + 0.5),
				name = a.species.displayName,
				assist = not final,
			})
		end
		if killer and killer.Parent then
			pay(killer, full, true)
		end
		for player, dealt in a.contributors or {} do
			if player ~= killer and player.Parent and dealt >= maxHp * cfg.HelperMinDamage then
				pay(player, full * cfg.HelperShare, false)
			end
		end
	end)
end

return Progression
