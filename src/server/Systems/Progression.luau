--!strict
-- Class pick, player XP/levels, stat allocation and weapon equipping (GDD §10/§11).
-- Class: chosen once at start; free changes from level 40 (and anytime in Studio for testing).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local PlayerConfig = require(Shared.Config.Player)
local Classes = require(Shared.Content.Classes)
local WeaponDefs = require(Shared.Content.Weapons)
local Curves = require(Shared.Logic.Curves)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Net)
local Bus = require(script.Parent.Bus)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)
local Weapons = require(script.Parent.Weapons)

local XP_PER_HP = 0.4 -- PROVISIONAL: creature XP = max HP * this

local Progression = {}

-- Test tools (class switch, level, finish hatches): in Studio and on the DEV place for anyone who can join it
-- (dan and his invited testers; dan 2026-12-20). Never on a production place.
local function isDev(): boolean
	return RunService:IsStudio() or table.find(PlayerConfig.DevPlaceIds, game.PlaceId) ~= nil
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
	Weapons.grant(player, def.starterWeapon)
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

function Progression.addXp(player: Player, amount: number)
	local data = PlayerData.get(player)
	if not data or amount <= 0 then
		return
	end
	local p = data.player
	if p.level >= PlayerConfig.MaxLevel then
		p.xpBeyondCap += amount
		return
	end
	p.xp += math.floor(amount + 0.5)
	local leveled = false
	while p.level < PlayerConfig.MaxLevel and p.xp >= Curves.xpToNext(PlayerConfig.XpCurve, p.level) do
		p.xp -= Curves.xpToNext(PlayerConfig.XpCurve, p.level)
		p.level += 1
		leveled = true
	end
	if leveled then
		Bus.fire("levelUp", player, p.level)
		local char = player.Character
		if char then
			Net.fireAll("CombatEvent", { t = "levelup", target = char, level = p.level })
		end
	end
	Sync.push(player)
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
		data.player.level = math.clamp(math.floor(arg), 1, PlayerConfig.MaxLevel)
		data.player.xp = 0
	elseif cmd == "resetStats" then
		for _, n in Stats.Names do
			data.player.stats[n] = 0
		end
		Character.applyStats(player)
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
		return type(c) == "string" and #c < 20 and (a == nil or type(a) == "number")
	end, devCommand)
	-- volume sliders (Settings panel): only these keys, 0..1
	Net.on("SaveSettings", function(key, value)
		return (key == "music" or key == "sfx") and type(value) == "number" and value == value
	end, function(player, key: string, value: number)
		local data = PlayerData.get(player)
		if data then
			data.settings[key] = math.clamp(math.floor(value * 100 + 0.5) / 100, 0, 1)
		end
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
			settings = { music = data.settings.music, sfx = data.settings.sfx },
		}
	end)
end

function Progression.start()
	PlayerData.Loaded:Connect(function(player, data)
		if data.player.class then
			local def = Classes[data.player.class]
			if def then
				Weapons.grant(player, def.starterWeapon)
				data.equippedWeaponId = data.equippedWeaponId or def.starterWeapon
			end
		end
		Sync.push(player)
	end)
	Creatures.Defeated:Connect(function(a, killer)
		if killer then
			Bus.fire("kill", killer, a.species.id, true)
			local xp = a.species.hp * XP_PER_HP
			Progression.addXp(killer, xp)
			Net.fireClient("CombatEvent", killer, {
				t = "reward",
				target = a.model,
				pos = a.root.Position,
				xp = math.floor(xp + 0.5),
				name = a.species.displayName,
			})
		end
	end)
end

return Progression
