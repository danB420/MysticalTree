--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Damage = require(Shared.Logic.Damage)
local DashPath = require(Shared.Logic.DashPath)
local Weapons = require(Shared.Content.Weapons) :: any
local Species = require(Shared.Content.Species)
local Classes = require(Shared.Content.Classes)
local CombatConfig = require(Shared.Config.Combat)
local Rarity = require(Shared.Config.Rarity)
local Stats = require(Shared.Logic.Stats)

local TYPES = {
	Warrior = { sword = true, axe = true, mace = true, greatsword = true, dagger = true },
	Mage = { wand = true, staff = true, warstaff = true },
	Ranger = { bow = true, greatbow = true, crossbow = true },
	Summoner = { skull = true },
} :: { [string]: { [string]: boolean } }

-- Average raw basic-attack damage per second against one creature.
local function basicDps(w: any): number
	local ab = w.basic
	if ab.kind == "Arrow" then
		return w.damage * ab.damage / math.max(ab.cooldown, ab.duration)
	end
	local per = 1
	if w.comboMultipliers then
		local sum = 0
		for _, m in w.comboMultipliers do
			sum += m
		end
		per = sum / #w.comboMultipliers
	end
	if ab.kind == "Sweep" then
		per += ab.amount
	elseif ab.kind == "Repeater" then
		per *= ab.count
	end
	return w.damage * ab.damage * per / ab.cooldown
end

return {
	["mitigate never drops below 1"] = function(expect: any)
		expect.equal(Damage.mitigate(1, 10000, 100), 1)
	end,
	["mitigate with 0 defense keeps raw damage"] = function(expect: any)
		expect.equal(Damage.mitigate(18, 0, 100), 18)
	end,
	["inArc accepts straight ahead and rejects behind"] = function(expect: any)
		local o = Vector3.zero
		expect.truthy(Damage.inArc(o, Vector3.new(0, 0, -1), Vector3.new(0, 0, -5), 110))
		expect.equal(Damage.inArc(o, Vector3.new(0, 0, -1), Vector3.new(0, 0, 5), 110), false)
	end,
	["inArc ignores height difference"] = function(expect: any)
		expect.truthy(Damage.inArc(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(5, 30, 0), 110))
	end,
	["starter sword combo has 3 steps"] = function(expect: any)
		expect.equal(#Weapons.w_sword_starter.comboMultipliers, 3)
	end,
	["every species attacks slower than its windup"] = function(expect: any)
		for id, s in Species do
			for _, atk in s.attacks do
				expect.truthy(atk.cooldown > atk.windup, `{id}.{atk.id}`)
			end
		end
	end,
	["every weapon is complete"] = function(expect: any)
		local count = 0
		for id, w in Weapons do
			count += 1
			expect.equal(w.id, id)
			expect.truthy(#w.displayName > 0 and #w.blurb > 0, `{id} name and flavour`)
			expect.truthy(Classes[w.class] ~= nil, `{id} class`)
			expect.truthy(TYPES[w.class][w.weaponType], `{id}: a {w.class} can't hold a {w.weaponType}`)
			expect.truthy(table.find(Rarity.Tiers, w.rarity) ~= nil, `{id} rarity`)
			expect.truthy(#w.basic.blurb > 0 and #w.signature.blurb > 0, `{id} ability blurbs`)
			expect.truthy(w.basic.cooldown > 0 and w.signature.cooldown > 0, `{id} cooldowns`)
			expect.truthy(typeof(w.fxColor) == "Color3", `{id} colour`)
		end
		expect.equal(count, 28)
	end,
	["each class has one weapon of every rarity"] = function(expect: any)
		local seen: { [string]: number } = {}
		for _, w in Weapons do
			local key = `{w.class} {w.rarity}`
			seen[key] = (seen[key] or 0) + 1
		end
		for class in Classes do
			for _, tier in Rarity.Tiers do
				expect.equal(seen[`{class} {tier}`], 1, `{class} {tier}`)
			end
		end
	end,
	["starter weapons are Common and exist"] = function(expect: any)
		for id, c in Classes do
			local w = Weapons[c.starterWeapon]
			expect.truthy(w ~= nil and w.class == id and w.rarity == "Common", c.starterWeapon)
		end
	end,
	["summoner weapons never deal damage"] = function(expect: any)
		for id, w in Weapons do
			if w.class == "Summoner" then
				expect.equal(w.damage, 0, id)
				expect.equal(w.basic.damage, 0, id)
				expect.equal(w.signature.damage, 0, id)
				expect.truthy(w.signature.companion ~= nil, `{id} does something for the companions`)
			else
				expect.truthy(w.damage > 0, id)
			end
		end
	end,
	["signatures are distinct within a class"] = function(expect: any)
		local seen: { [string]: string } = {}
		for id, w in Weapons do
			if w.class ~= "Summoner" then
				local key = `{w.class} {w.signature.kind}`
				expect.equal(seen[key], nil, `{id} repeats {key}`)
				seen[key] = id
			end
		end
	end,
	["starters beat a level 1 deer in 4 to 8 seconds"] = function(expect: any)
		for _, c in Classes do
			local w = Weapons[c.starterWeapon]
			if w.damage > 0 then
				local dps = basicDps(w)
				local seconds = 140 / (dps * CombatConfig.DefenseK / (CombatConfig.DefenseK + 5))
				expect.truthy(seconds > 4 and seconds < 8, `{w.id}: {seconds}`)
			end
		end
	end,
	["rarity adds about 12 to 18 percent power per tier"] = function(expect: any)
		for i = 2, #Rarity.Tiers do
			local step = CombatConfig.RarityPower[Rarity.Tiers[i]]
				/ CombatConfig.RarityPower[Rarity.Tiers[i - 1]]
			expect.truthy(step >= 1.11 and step <= 1.18, `{Rarity.Tiers[i]}: x{step}`)
		end
	end,
	["crit multiplies only below its chance"] = function(expect: any)
		local dmg, crit = Damage.crit(10, 0.2, 1.5, 0.1)
		expect.equal(dmg, 15)
		expect.equal(crit, true)
		dmg, crit = Damage.crit(10, 0.2, 1.5, 0.9)
		expect.equal(dmg, 10)
		expect.equal(crit, false)
	end,
	["crit chance is capped"] = function(expect: any)
		local d = Stats.derive({ HP = 0, Agility = 500, Focus = 0, Defense = 0, Power = 500 }, 100)
		expect.equal(d.critChance, CombatConfig.CritChanceCap)
	end,
	["basic attacks stay under the remote rate limit"] = function(expect: any)
		expect.truthy(1 / Stats.basicInterval(0.1, 3) < 5)
	end,
	["bow draw runs from weak to full"] = function(expect: any)
		expect.equal(Damage.drawAmount(0.2, 0.2, 1), 0)
		expect.equal(Damage.drawAmount(5, 0.2, 1), 1)
		expect.truthy(Damage.drawDamage(0) < Damage.drawDamage(1))
	end,
	["repeated hits grow or fade"] = function(expect: any)
		expect.equal(Damage.ramp(1, 0.5), 1)
		expect.truthy(Damage.ramp(3, 0.1) > 1)
		expect.truthy(Damage.ramp(3, -0.2) < 1)
	end,
	["a dash slides along steep bark instead of up it"] = function(expect: any)
		local dt = 1 / 60
		local ahead = Vector3.new(1, 0, 0)
		local function tilted(degrees: number): Vector3
			return Vector3.new(-math.sin(math.rad(degrees)), math.cos(math.rad(degrees)), 0)
		end
		-- free ground and slopes one can walk up: full speed
		expect.near(DashPath.velocity(ahead, 85, nil, dt).X, 85, 0.01)
		expect.near(DashPath.velocity(ahead, 85, { normal = tilted(35), distance = 0.5 }, dt).X, 85, 0.01)
		-- steep bark straight ahead: up to it, never into it
		local far = DashPath.velocity(ahead, 85, { normal = tilted(75), distance = 1 }, dt)
		expect.truthy(far.X > 0 and far.X * dt < 1, "stops before the bark")
		expect.near(
			DashPath.velocity(ahead, 85, { normal = tilted(75), distance = 0 }, dt).Magnitude,
			0,
			0.01
		)
		-- at an angle it goes on along the wall
		local slant = Vector3.new(1, 0, 1).Unit
		local along = DashPath.velocity(slant, 85, { normal = tilted(90), distance = 0 }, dt)
		expect.near(along.X, 0, 0.01)
		expect.near(along.Z, 85 * slant.Z, 0.01)
		-- and it doesn't throw anybody into the air
		expect.truthy(DashPath.maxRise(85, true, false, 0) < 20)
		expect.truthy(DashPath.maxRise(85, false, true, 0) <= 50)
		expect.equal(DashPath.maxRise(85, true, false, 45), 45)
	end,
}
