--!nonstrict
-- The Ancient Guardian: the gate, one reward per participant and kill, wipes, leaving.

return function(Harness)
	local BOSS = "boss_ancient_guardian"

	local function offUnless()
		if not Harness.server({}):shared("Config.Features").Boss then
			Harness.pending("switched off in Config/Features")
		end
	end

	local function atGate(rt, p)
		for _, g in rt.service("CollectionService"):GetTagged("BossGate") do
			local at = g:GetPivot().Position
			local out = Vector3.new(-at.X, 0, -at.Z).Unit * 6
			p:moveTo(at + out)
			return
		end
		error("no BossGate in the world")
	end

	local function findBoss(rt)
		local found
		rt:system("Creatures").Defeated:Connect(function() end)
		for i = 0, 5 do
			for _, a in rt:system("Creatures").query(Vector3.new(4000 + 600 * i, 0, -4000), 400) do
				if a.species.id == BOSS then
					found = a
				end
			end
		end
		return found
	end

	local function fight(n, also)
		local rt = Harness.server({ "Bosses", "Party", also })
		Harness.needsRemote(rt, "BossAction")
		local list = {}
		for i = 1, n do
			list[i] = rt:join(`p{i}`)
			list[i]:act("ChooseClass", "Warrior")
		end
		for i = 2, n do
			list[1]:act("PartyAction", "invite", list[i].userId)
			list[i]:act("PartyAction", "accept", list[1].userId)
		end
		for _, p in list do
			atGate(rt, p)
		end
		list[1]:act("BossAction", "enter")
		for _ = 1, 40 do
			rt:advance(0.5)
			local b = findBoss(rt)
			if b and os and rt.sched.clock > (b.safeUntil or 0) then
				return rt, list, b
			end
			for _, p in list do -- nobody falls while we wait
				if p:humanoid() then
					p:humanoid().Health = p:humanoid().MaxHealth
				end
			end
		end
		error("no vulnerable boss 20 s after entering")
	end

	local function rewards(p)
		local n = 0
		for _, e in p:events("GameEvent", "reward") do
			if e.reason == "boss" then
				n += 1
			end
		end
		return n
	end
	local function kill(rt, boss, players)
		local C = rt:system("Creatures")
		for _ = 1, 400 do
			for _, p in players do
				if p:humanoid() then
					p:humanoid().Health = p:humanoid().MaxHealth
				end
				rt:call(C.applyDamage, boss, boss.maxHp / 60, p.player)
			end
			rt:advance(0.1)
			if boss.hp <= 0 then
				return
			end
		end
		error(`the boss still has {boss.hp} hp`)
	end

	return {
		["every companion uses its basic attack on the boss, not only its signature"] = function(expect)
			offUnless()
			local rt, l, boss = fight(1, "Companions")
			local p = l[1]
			rt:system("Combat").lastTarget = function()
				return boss
			end
			local defs = rt:shared("Content.Companions").list
			local at = boss.root.Position
			-- as tall as the real model, whose chest is far over a companion's head
			boss.root.CFrame = CFrame.new(at.X, 17, at.Z)
			for species in defs do
				local id = Harness.addCreature(p, species)
				p:data().team.activeIds = { id }
				rt:system("Bus").fire("teamChanged", p.player)
				local before = #p:events("CombatEvent", "companionHit")
				local basic = 0
				for _ = 1, 120 do
					boss.hp = boss.maxHp
					if p:humanoid() then
						p:humanoid().Health = p:humanoid().MaxHealth
					end
					rt:call(rt:system("Creatures").applyDamage, boss, 1, p.player)
					rt:advance(0.1)
				end
				for k, e in p:events("CombatEvent", "companionHit") do
					if k > before and e.style == "basic" then
						basic += 1
					end
				end
				expect.truthy(basic >= 3, `{species}: {basic} basic hits in 12 s`)
			end
		end,
		["a kill pays every participant once"] = function(expect)
			offUnless()
			local rt, l, boss = fight(2)
			local outsider = rt:join("out")
			kill(rt, boss, l)
			rt:advance(1)
			-- the same death reported again must not pay again
			rt:system("Creatures").Defeated:Fire(boss, l[1].player)
			rt:advance(1)
			for _, p in l do
				expect.equal(rewards(p), 1, `{p.name} reward count`)
				expect.equal(p:data().progress.stats[BOSS] or 0, 1, "kill counter")
			end
			expect.equal(rewards(outsider), 0, "someone outside was paid")
			rt:advance(25)
			local r = l[1]:root().Position
			expect.truthy(r.Z > -2000, "still in the arena after the victory")
			expect.equal(findBoss(rt), nil, "the boss is still there")
		end,
		["the first-kill gift comes once ever"] = function(expect)
			offUnless()
			local rt, l, boss = fight(1)
			local function first()
				local n = 0
				for _, e in l[1]:events("GameEvent", "reward") do
					n += if e.reason == "bossFirst" then 1 else 0
				end
				return n
			end
			kill(rt, boss, l)
			rt:advance(30)
			expect.equal(first(), 1)
			atGate(rt, l[1])
			l[1]:act("BossAction", "enter")
			rt:advance(8)
			boss = findBoss(rt)
			expect.truthy(boss, "can't fight it again")
			kill(rt, boss, l)
			rt:advance(1)
			expect.equal(first(), 1)
			expect.equal(rewards(l[1]), 2)
		end,
		["entering needs the gate and happens once"] = function(expect)
			offUnless()
			local rt = Harness.server({ "Bosses" })
			Harness.needsRemote(rt, "BossAction")
			local p = rt:join("dan")
			p:act("ChooseClass", "Warrior")
			p:act("BossAction", "enter")
			rt:advance(6)
			expect.equal(findBoss(rt), nil, "entered from the hub")
			atGate(rt, p)
			p:fire("BossAction", "enter")
			p:fire("BossAction", "enter")
			p:fire("BossAction", "enter")
			rt:advance(6)
			local n = 0
			for i = 0, 5 do
				for _, a in rt:system("Creatures").query(Vector3.new(4000 + 600 * i, 0, -4000), 250) do
					n += if a.species.id == BOSS then 1 else 0
				end
			end
			expect.equal(n, 1, "bosses")
		end,
		["leaving earns nothing and ends an empty fight"] = function(expect)
			offUnless()
			local rt, l, boss = fight(1)
			rt:call(rt:system("Creatures").applyDamage, boss, boss.maxHp * 0.5, l[1].player)
			l[1]:act("BossAction", "leave")
			rt:advance(5)
			expect.equal(rewards(l[1]), 0)
			expect.equal(findBoss(rt), nil, "an empty arena keeps its boss")
			expect.truthy(l[1]:root().Position.Z > -2000, "still in the arena")
		end,
		["disconnecting in the arena cleans up"] = function(expect)
			offUnless()
			local rt, l = fight(2)
			l[1]:leave()
			rt:advance(2)
			expect.truthy(findBoss(rt), "the fight ended for the one who stayed")
			l[2]:leave()
			rt:advance(5)
			expect.equal(findBoss(rt), nil)
		end,
		["a wipe ends the attempt and everybody respawns"] = function(expect)
			offUnless()
			local rt, l = fight(2)
			l[1]:humanoid().Health = 0
			rt:advance(1)
			l[2]:humanoid().Health = 0
			rt:advance(12)
			expect.equal(findBoss(rt), nil)
			for _, p in l do
				expect.equal(rewards(p), 0)
				expect.truthy(p:humanoid() and p:humanoid().Health > 0, `{p.name} didn't respawn`)
				expect.truthy(p:root().Position.Z > -2000, `{p.name} respawned in the arena`)
			end
		end,
		["the Guardian fights back for a minute without errors"] = function(expect)
			offUnless()
			local rt, l = fight(2)
			for _ = 1, 120 do
				for _, p in l do
					if p:humanoid() then
						p:humanoid().Health = p:humanoid().MaxHealth
					end
				end
				rt:advance(0.5)
			end
			local warnings = rt:logged("warn")
			expect.equal(#warnings, 0, table.concat(warnings, " | "))
		end,
	}
end
