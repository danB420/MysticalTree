--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Damage = require(Shared.Logic.Damage)
local Weapons = require(Shared.Content.Weapons)
local Species = require(Shared.Content.Species)

return {
	["mitigate never drops below 1"] = function(expect)
		expect.equal(Damage.mitigate(1, 10000, 100), 1)
	end,
	["mitigate with 0 defense keeps raw damage"] = function(expect)
		expect.equal(Damage.mitigate(18, 0, 100), 18)
	end,
	["inArc accepts straight ahead and rejects behind"] = function(expect)
		local o = Vector3.zero
		expect.truthy(Damage.inArc(o, Vector3.new(0, 0, -1), Vector3.new(0, 0, -5), 110))
		expect.equal(Damage.inArc(o, Vector3.new(0, 0, -1), Vector3.new(0, 0, 5), 110), false)
	end,
	["inArc ignores height difference"] = function(expect)
		expect.truthy(Damage.inArc(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(5, 30, 0), 110))
	end,
	["starter sword combo has 3 steps"] = function(expect)
		expect.equal(#Weapons.w_sword_starter.comboMultipliers, 3)
	end,
	["every species attacks slower than its windup"] = function(expect)
		for id, s in Species do
			for _, atk in s.attacks do
				expect.truthy(atk.cooldown > atk.windup, `{id}.{atk.id}`)
			end
		end
	end,
}
