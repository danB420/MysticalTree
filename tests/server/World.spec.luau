--!nonstrict
-- The forest: gathering, discoveries, the hidden cave and its chest, combat basics.

return function(Harness)
	local function tagged(rt, tag)
		return rt.service("CollectionService"):GetTagged(tag)
	end
	local function solo(tag)
		local rt, p = Harness.solo()
		Harness.needsRemote(rt, "WorldAction")
		if tag and #tagged(rt, tag) == 0 then
			Harness.pending(`nothing in the world is tagged {tag} and no system makes a stand-in yet`)
		end
		return rt, p
	end
	local function goTo(p, inst, dy)
		local at = inst:GetPivot().Position
		p.player.Character:PivotTo(CFrame.new(at + Vector3.new(2, dy or 1, 0)))
	end

	return {
		["a tree gives apples once until they grow back"] = function(expect)
			local rt, p = solo("FoodNode")
			local tree = tagged(rt, "FoodNode")[1]
			local id = tree:GetAttribute("NodeId")
			p:data().inventory.food = {}
			p:act("WorldAction", "gather", id)
			expect.equal(p:data().inventory.food.GoldenApple, nil, "gathered from the hub")
			goTo(p, tree)
			for _ = 1, 5 do
				p:fire("WorldAction", "gather", id)
			end
			rt:advance(2)
			local cfg = rt:shared("Config.Economy").Gather
			local got = p:data().inventory.food.GoldenApple or 0
			expect.truthy(got >= cfg.Min and got <= cfg.Max, `{got} apples from one tree`)
			p:leave()
			local q = rt:join("dan", p.userId)
			goTo(q, tree)
			q:act("WorldAction", "gather", id)
			rt:advance(1)
			expect.equal(q:data().inventory.food.GoldenApple, got, "a rejoin refilled the tree")
			rt:skip(cfg.RespawnSeconds + 2)
			goTo(q, tree)
			q:act("WorldAction", "gather", id)
			rt:advance(1)
			expect.truthy(q:data().inventory.food.GoldenApple > got, "the apples never grew back")
		end,
		["everyone has their own apples"] = function(expect)
			local rt, p = solo("FoodNode")
			local q = rt:join("eve")
			local tree = tagged(rt, "FoodNode")[1]
			for _, x in { p, q } do
				x:data().inventory.food = {}
				goTo(x, tree)
				x:act("WorldAction", "gather", tree:GetAttribute("NodeId"))
			end
			rt:advance(1)
			expect.truthy((p:data().inventory.food.GoldenApple or 0) > 0)
			expect.truthy((q:data().inventory.food.GoldenApple or 0) > 0)
		end,
		["a discovery pays once, also after a rejoin"] = function(expect)
			local rt, p = Harness.solo({ "Discovery" })
			local place
			for _, x in rt:shared("Content.Places").List do
				if not x.underground then
					place = x
					break
				end
			end
			p:moveTo(place.centre)
			rt:advance(4)
			expect.truthy(p:data().progress.discovered[place.id], `{place.id} wasn't discovered`)
			local function told(who)
				local n = 0
				for _, e in who:events("GameEvent", "discovered") do
					n += if e.id == place.id then 1 else 0
				end
				return n
			end
			expect.equal(told(p), 1)
			Harness.goStation(p, "vault")
			rt:advance(2)
			p:moveTo(place.centre)
			rt:advance(4)
			expect.equal(told(p), 1, "discovered twice")
			p:leave()
			local q = rt:join("dan", p.userId)
			q:moveTo(place.centre)
			rt:advance(4)
			expect.equal(told(q), 0, "paid again")
		end,
		["the hidden cave: in, chest once ever, out"] = function(expect)
			local rt, p = solo("CaveEntrance")
			if not rt:shared("Config.Features").Cave then
				Harness.pending("switched off in Config/Features")
			end
			if #tagged(rt, "WorldChest") == 0 then
				Harness.pending("no WorldChest yet")
			end
			p:act("WorldAction", "enterCave")
			rt:advance(3)
			expect.truthy(p:root().Position.Y > -200, "entered from the hub")
			goTo(p, tagged(rt, "CaveEntrance")[1])
			p:act("WorldAction", "enterCave")
			rt:advance(6)
			expect.truthy(p:root().Position.Y < -200, `not in the cave (y = {p:root().Position.Y})`)
			local chest = tagged(rt, "WorldChest")[1]
			local id = chest:GetAttribute("ChestId")
			goTo(p, chest)
			local function secrets()
				local n = p:data().inventory.chests[id] or 0
				for wid, w in p:data().weapons do
					if rt:shared("Content.Weapons")[wid].rarity == "Secret" then
						n += 1 + w.dupes
					end
				end
				return n
			end
			for _ = 1, 5 do
				p:fire("WorldAction", "openWorldChest", id)
			end
			rt:advance(3)
			expect.equal(secrets(), 1, "Secret weapons or chests")
			p:act("WorldAction", "openWorldChest", id)
			rt:advance(2)
			expect.equal(secrets(), 1, "opened twice")
			goTo(p, tagged(rt, "CaveExit")[1])
			p:act("WorldAction", "leaveCave")
			rt:advance(6)
			expect.truthy(p:root().Position.Y > -200, "still in the cave")
		end,
		["a basic attack hurts a creature in front and never the players"] = function(expect)
			local rt, p = Harness.solo({ "Combat" })
			Harness.needsRemote(rt, "UseAbility")
			local q = rt:join("eve")
			Harness.away(p)
			local C = rt:system("Creatures")
			local def = rt:shared("Content.Species").ef_star_deer
			local agent = rt:call(C.spawnCustom, def, p:root().Position + Vector3.new(5, -3, 0), {})
			rt:advance(2.5)
			local hp, swings = agent.hp, 0
			while agent.hp >= hp and swings < 20 do
				swings += 1
				p:moveTo(agent.root.Position - Vector3.new(4, 0, 0))
				q:moveTo(agent.root.Position + Vector3.new(0, 0, 2))
				p:fire("UseAbility", "basic", Vector3.xAxis)
				rt:advance(0.4)
			end
			expect.truthy(agent.hp < hp, "twenty swings and not one hit")
			for _, e in p:events("CombatEvent", "hit") do
				expect.truthy(
					not (e.target == q.player.Character and e.source == p.player.Character),
					"friendly fire"
				)
			end
		end,
		["every weapon: basic and signature work, and holding the button doesn't beat the cooldown"] = function(
			expect
		)
			local rt = Harness.server({ "Combat", "Weapons" })
			Harness.needsRemote(rt, "UseAbility")
			local C = rt:system("Creatures")
			local def = rt:shared("Content.Species").ef_star_deer
			local ids = {}
			for id, w in rt:shared("Content.Weapons") do
				if type(w) == "table" and w.class then
					table.insert(ids, id)
				end
			end
			table.sort(ids)
			local weak = {}
			for _, id in ids do
				local w = rt:shared("Content.Weapons")[id]
				local p = rt:join("dan", nil)
				p:act("ChooseClass", w.class)
				rt:system("Weapons").grant(p.player, id)
				p:act("EquipWeapon", id)
				expect.equal(p:data().equippedWeaponId, id)
				if w.class == "Summoner" then
					p:act("HomeAction", "equip", Harness.addCreature(p)) -- a Summoner fights through the team
				end
				Harness.away(p)
				local agent = rt:call(C.spawnCustom, def, p:root().Position + Vector3.new(6, -3, 0), {})
				rt:advance(2.5)
				local hp = agent.hp
				local rounds = 0
				while agent.hp >= hp and rounds < 25 or rounds < 6 do
					rounds += 1
					if agent.hp <= 0 then
						break
					end
					p:humanoid().Health = p:humanoid().MaxHealth
					p:moveTo(agent.root.Position - Vector3.new(4, 0, 0))
					p:fire("UseAbility", "basic", Vector3.xAxis, 1)
					p:fire("UseAbility", "signature", Vector3.xAxis, agent.root.Position)
					rt:advance(0.6)
				end
				if agent.hp >= hp then
					table.insert(weak, id)
				end
				local casts = 0
				for _, e in p:events("CombatEvent", "cooldown") do
					casts += if e.slot == "signature" then 1 else 0
				end
				local most = math.ceil(rounds * 0.6 / math.max(0.5, w.signature.cooldown * 0.3)) + 1
				expect.truthy(casts >= 1 and casts <= most, `{id}: {casts} signatures in {rounds * 0.6} s`)
				C.despawn(agent)
				p:leave()
			end
			expect.equal(#weak, 0, `no damage in 25 attacks: {table.concat(weak, ", ")}`)
		end,
	}
end
