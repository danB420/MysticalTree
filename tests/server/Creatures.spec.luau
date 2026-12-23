--!nonstrict
-- Owned creatures: feeding, names, favourites, release, team.

return function(Harness)
	local function solo()
		local rt, p = Harness.solo()
		Harness.needsRemote(rt, "CreatureAction")
		p:data().inventory.food = { GoldenApple = 10 }
		return rt, p
	end
	local function release(p, id)
		p:act("CreatureAction", "release", id)
		p:act("HomeAction", "release", id) -- the older route must not be a way around the rules
		return p:data().creatures[id] == nil
	end

	return {
		["feeding consumes exactly the food given and adds its XP"] = function(expect)
			local rt, p = solo()
			local id = Harness.addCreature(p)
			p:act("CreatureAction", "feed", id, 3)
			expect.equal(p:data().inventory.food.GoldenApple, 7)
			local cfg, curves = rt:shared("Config.Creature"), rt:shared("Logic.Curves")
			local c = p:data().creatures[id]
			local total = c.x
			for l = 1, c.l - 1 do
				total += curves.xpToNext(cfg.XpCurve, l)
			end
			expect.near(total, 3 * cfg.FoodXp.GoldenApple, 0.01, "XP")
			expect.truthy(p:last("GameEvent", "fed"), "no fed event")
		end,
		["double-fired feed never spends food that isn't there"] = function(expect)
			local rt, p = solo()
			local id = Harness.addCreature(p)
			for _ = 1, 6 do
				p:fire("CreatureAction", "feed", id, 4)
			end
			rt:advance(0.3)
			local left = p:data().inventory.food.GoldenApple or 0
			expect.truthy(left >= 0, `food went to {left}`)
			local cfg, curves = rt:shared("Config.Creature"), rt:shared("Logic.Curves")
			local c = p:data().creatures[id]
			local total = c.x
			for l = 1, c.l - 1 do
				total += curves.xpToNext(cfg.XpCurve, l)
			end
			expect.near(total, (10 - left) * cfg.FoodXp.GoldenApple, 0.01, "XP doesn't match the food eaten")
		end,
		["negative, zero, NaN and fractional amounts do nothing bad"] = function(expect)
			local _, p = solo()
			local id = Harness.addCreature(p)
			for _, n in { -5, 0, 0 / 0, math.huge, -math.huge, 0.4 } do
				p:data().inventory.food.GoldenApple = 10
				local before = p:data().creatures[id].x
				p:act("CreatureAction", "feed", id, n)
				local left = p:data().inventory.food.GoldenApple or 0
				expect.truthy(left <= 10 and left >= 0 and left % 1 == 0, `feed({n}) left {left} apples`)
				expect.truthy(left < 10 or p:data().creatures[id].x == before, `feed({n}) gave free XP`)
			end
		end,
		["the level cap holds and a full-grown creature eats nothing"] = function(expect)
			local rt, p = solo()
			local max = rt:shared("Config.Creature").MaxLevel
			local id = Harness.addCreature(p, nil, { l = max - 1 })
			p:data().inventory.food.GoldenApple = 5000
			p:act("CreatureAction", "feed", id, 4000)
			p:act("CreatureAction", "feedAll", id)
			expect.equal(p:data().creatures[id].l, max)
			local left = p:data().inventory.food.GoldenApple or 0
			expect.truthy(left > 4000, `feeding past the cap wasted food ({left} left of 5000)`)
			p:act("CreatureAction", "feed", id, 5)
			p:act("CreatureAction", "feedAll", id)
			expect.equal(p:data().inventory.food.GoldenApple, left, "a full-grown creature still eats")
		end,
		["feeding someone else's creature does nothing"] = function(expect)
			local rt, p = solo()
			local q = rt:join("eve")
			local id = Harness.addCreature(q)
			p:act("CreatureAction", "feed", id, 3)
			expect.equal(p:data().inventory.food.GoldenApple, 10)
			expect.equal(q:data().creatures[id].x, 0)
		end,
		["an ordinary creature can be released, once"] = function(expect)
			local rt, p = solo()
			local id, other = Harness.addCreature(p), Harness.addCreature(p)
			p:fire("CreatureAction", "release", id)
			p:fire("CreatureAction", "release", id)
			rt:advance(0.3)
			expect.equal(p:data().creatures[id], nil)
			expect.truthy(p:data().creatures[other], "released the wrong one")
		end,
		["a favourite can't be released"] = function(expect)
			local _, p = solo()
			local id = Harness.addCreature(p)
			p:act("CreatureAction", "favorite", id)
			expect.equal(release(p, id), false, "a favourite was released")
			p:act("CreatureAction", "favorite", id) -- off again
			expect.equal(release(p, id), true, "still locked after unfavouriting")
		end,
		["a creature on the team can't be released"] = function(expect)
			local _, p = solo()
			local id = Harness.addCreature(p)
			p:act("HomeAction", "equip", id)
			expect.equal(p:data().team.activeIds[1], id, "equip had no effect")
			expect.equal(release(p, id), false, "an active creature was released")
		end,
		["a stationed creature can't be released"] = function(expect)
			local _, p = solo()
			local id = Harness.addCreature(p)
			table.insert(p:data().plot.stationedIds, id)
			expect.equal(release(p, id), false, "a stationed creature was released")
		end,
		["renaming is filtered and trimmed to size"] = function(expect)
			local rt, p = solo()
			local id = Harness.addCreature(p)
			p:act("CreatureAction", "rename", id, "badword Bo")
			rt:advance(1)
			local n = p:data().creatures[id].n
			expect.truthy(n == nil or not n:find("badword"), "an unfiltered name was saved")
			local id2 = Harness.addCreature(p)
			rt:skip(rt:shared("Config.Creature").RenameCooldownSeconds or 60)
			p:act("CreatureAction", "rename", id2, "Moss")
			rt:advance(1)
			expect.equal(p:data().creatures[id2].n, "Moss")
			local id3 = Harness.addCreature(p)
			rt:skip(rt:shared("Config.Creature").RenameCooldownSeconds or 60)
			p:act("CreatureAction", "rename", id3, string.rep("a", 40))
			rt:advance(1)
			local long = p:data().creatures[id3].n
			expect.truthy(long == nil or #long <= 20, `a name of {long and #long} characters was saved`)
		end,
		["a filter outage keeps the old name"] = function(expect)
			local rt, p = solo()
			local id = Harness.addCreature(p, nil, { n = "Fern" })
			rt.textFilterFails = true
			p:act("CreatureAction", "rename", id, "Bramble")
			rt:advance(1)
			expect.equal(p:data().creatures[id].n, "Fern")
		end,
		["renaming survives the creature or player disappearing meanwhile"] = function(expect)
			local rt, p = solo()
			local id = Harness.addCreature(p)
			p:fire("CreatureAction", "rename", id, "Moss")
			p:data().creatures[id] = nil
			rt:advance(1)
			expect.equal(p:data().creatures[id], nil, "the creature came back")
			local id2 = Harness.addCreature(p)
			p:fire("CreatureAction", "rename", id2, "Moss")
			p:leave()
			rt:advance(1)
		end,
		["team size follows the player's level; no creature twice"] = function(expect)
			local rt, p = Harness.solo({ "Seeds" })
			local levels = rt:shared("Config.Player").ActiveSlotUnlockLevels
			local ids = {}
			for i = 1, 6 do
				ids[i] = Harness.addCreature(p)
			end
			p:act("HomeAction", "equip", ids[1])
			p:act("HomeAction", "equip", ids[1])
			p:act("HomeAction", "equip", ids[2])
			expect.equal(#p:data().team.activeIds, 1, "level 1 has one slot")
			p:data().player.level = levels[#levels]
			for i = 2, 6 do
				p:act("HomeAction", "equip", ids[i])
			end
			expect.equal(#p:data().team.activeIds, 5)
			p:act("HomeAction", "unequip", ids[3])
			expect.equal(#p:data().team.activeIds, 4)
			expect.equal(table.find(p:data().team.activeIds, ids[3]), nil)
		end,
		["companions appear for the team, follow, and leave with their owner"] = function(expect)
			local rt, p = Harness.solo({ "Companions" })
			local C = rt:system("Companions")
			local id = Harness.addCreature(p)
			p:act("HomeAction", "equip", id)
			rt:advance(3)
			expect.equal(C.activeCount(p.player), 1)
			expect.equal(#p:snapshot().companions.list, 1)
			Harness.away(p)
			rt:advance(5)
			expect.equal(C.activeCount(p.player), 1)
			p:act("HomeAction", "unequip", id)
			rt:advance(2)
			expect.equal(C.activeCount(p.player), 0)
			p:act("HomeAction", "equip", id)
			rt:advance(2)
			p:leave()
			rt:advance(2)
			local folder = rt.workspace:FindFirstChild("Companions")
			if folder then
				expect.equal(#folder:GetChildren(), 0, "a companion stayed behind")
			end
		end,
	}
end
