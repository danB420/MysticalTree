--!nonstrict
-- Market, chests and forge: every purchase happens once or not at all, and the shown odds are the real ones.

return function(Harness)
	local function shopItem(rt, kind)
		for id, item in rt:shared("Content.Shop") do
			if item.kind == kind then
				return id, item
			end
		end
		error(`the shop sells no {kind}`)
	end

	local function market()
		local rt, p = Harness.solo({ "Economy" })
		rt:advance(1) -- PolicyService answers
		Harness.goStation(p, "shop")
		p:data().currency.gold = 0
		p:data().inventory.food, p:data().inventory.chests = {}, {}
		return rt, p
	end

	return {
		["double-fired buy pays and delivers per payment, never more"] = function(expect)
			local rt, p = market()
			local id, item = shopItem(rt, "food")
			p:data().currency.gold = item.price -- exactly one
			for _ = 1, 5 do
				p:fire("EconomyAction", "buy", id, 1)
			end
			rt:advance(0.3)
			expect.equal(p:data().currency.gold, 0)
			expect.equal(p:data().inventory.food[item.food], item.amount or 1)
		end,
		["buying needs the shop and enough gold"] = function(expect)
			local rt, p = market()
			local id = shopItem(rt, "food")
			p:act("EconomyAction", "buy", id, 1)
			expect.equal(next(p:data().inventory.food), nil, "bought without gold")
			p:data().currency.gold = 1000
			Harness.away(p)
			p:act("EconomyAction", "buy", id, 1)
			expect.equal(p:data().currency.gold, 1000, "bought from the forest")
		end,
		["quantity can't be negative, zero, fractional or huge"] = function(expect)
			local rt, p = market()
			local id, item = shopItem(rt, "food")
			for _, qty in { -5, 0, 0.5, 2.7, 1e5, 1e300, 0 / 0, math.huge } do
				p:data().currency.gold, p:data().inventory.food = 100000, {}
				p:act("EconomyAction", "buy", id, qty)
				local got = p:data().inventory.food[item.food] or 0
				local paid = 100000 - p:data().currency.gold
				expect.truthy(got >= 0 and got % 1 == 0, `qty {qty}: got {got}`)
				expect.equal(got * item.price, paid * (item.amount or 1), `qty {qty}: got {got}, paid {paid}`)
			end
		end,
		["double-fired openChest opens one chest"] = function(expect)
			local rt, p = market()
			p:data().inventory.chests.chest_standard = 1
			for _ = 1, 5 do
				p:fire("EconomyAction", "openChest", "chest_standard")
			end
			rt:advance(0.3)
			expect.equal(p:data().inventory.chests.chest_standard or 0, 0)
			expect.equal(#p:events("GameEvent", "chest"), 1)
			local copies = 0
			for _, w in p:data().weapons do
				copies += 1 + w.dupes
			end
			expect.equal(copies, 2, "starter + one from the chest")
		end,
		["chests only give weapons of the player's class"] = function(expect)
			local rt, p = market()
			local defs = rt:shared("Content.Weapons")
			p:data().inventory.chests.chest_guardian = 40
			for _ = 1, 40 do
				p:act("EconomyAction", "openChest", "chest_guardian")
			end
			expect.equal(#p:events("GameEvent", "chest"), 40)
			for id in p:data().weapons do
				expect.equal(defs[id].class, "Warrior", id)
			end
		end,
		["every chest's odds total 100 for every class"] = function(expect)
			local rt = Harness.runtime()
			if not rt:hasFile("src/shared/Logic/ChestOdds.luau") then
				Harness.pending("Logic/ChestOdds doesn't exist yet")
			end
			local Odds, Chests = rt:shared("Logic.ChestOdds"), rt:shared("Content.Chests")
			for chestId, chest in Chests do
				local sum = 0
				for _, v in chest.odds do
					sum += v
				end
				expect.near(sum, 100, 1e-6, chestId)
				for class in rt:shared("Content.Classes") do
					local shown, total = Odds.entries(chestId, class), 0
					for _, e in shown do
						total += e.percent
					end
					expect.near(total, 100, 1e-6, `{chestId} / {class}`)
				end
			end
		end,
		["20000 simulated rolls match the disclosed odds"] = function(expect)
			local rt = Harness.server({ "Economy" })
			local Economy, defs = rt:system("Economy"), rt:shared("Content.Weapons")
			local n = 20000
			for chestId, chest in rt:shared("Content.Chests") do
				local tally = {}
				for _ = 1, n do
					local id = Economy.rollChest(chestId, "Mage")
					expect.equal(defs[id].class, "Mage")
					tally[defs[id].rarity] = (tally[defs[id].rarity] or 0) + 1
				end
				for tier, share in chest.odds do
					local p = share / 100
					local tolerance = 5 * math.sqrt(p * (1 - p) / n) * 100 + 0.02
					expect.near((tally[tier] or 0) / n * 100, share, tolerance, `{chestId} {tier} %`)
				end
			end
		end,
		["random goods aren't sold where policy forbids them; earned chests still open"] = function(expect)
			local rt = Harness.server({ "Economy" })
			rt.paidRandomRestricted = true
			local p = rt:join("dan")
			p:act("ChooseClass", "Mage")
			rt:advance(1)
			Harness.goStation(p, "shop")
			p:data().currency.gold = 100000
			for id, item in rt:shared("Content.Shop") do
				if item.random then
					p:act("EconomyAction", "buy", id, 1)
				end
			end
			expect.equal(p:data().currency.gold, 100000)
			p:data().inventory.chests.chest_standard = 1
			p:act("EconomyAction", "openChest", "chest_standard")
			expect.equal(#p:events("GameEvent", "chest"), 1)
		end,
		["forge: 1, 2, 4 and 6 duplicates, one star per payment"] = function(expect)
			local rt, p = Harness.solo({ "Forge" })
			Harness.goStation(p, "forge")
			local rec = p:data().weapons.w_sword_starter
			for stars, need in { 1, 2, 4, 6 } do
				p:data().currency.gold = 1e6
				rec.dupes = need - 1
				p:act("ForgeAction", "upgrade", "w_sword_starter")
				expect.equal(rec.stars, stars, `{need - 1} duplicates were enough`)
				expect.equal(p:data().currency.gold, 1e6, "paid for nothing")
				rec.dupes = need
				for _ = 1, 4 do
					p:fire("ForgeAction", "upgrade", "w_sword_starter")
				end
				rt:advance(1)
				expect.equal(rec.stars, stars + 1, `{need} duplicates`)
				expect.equal(rec.dupes, 0, "duplicates left")
			end
			rec.dupes = 50
			p:act("ForgeAction", "upgrade", "w_sword_starter")
			expect.equal(rec.stars, 5, "over the star cap")
			expect.equal(rec.dupes, 50)
		end,
		["forge needs gold, the forge, and an owned weapon"] = function(expect)
			local _, p = Harness.solo({ "Forge" })
			local rec = p:data().weapons.w_sword_starter
			rec.dupes = 1
			p:data().currency.gold = 0
			Harness.goStation(p, "forge")
			p:act("ForgeAction", "upgrade", "w_sword_starter")
			expect.equal(rec.stars, 1, "upgraded without gold")
			expect.equal(rec.dupes, 1)
			p:data().currency.gold = 1e6
			p:act("ForgeAction", "upgrade", "w_staff_moonwell")
			expect.equal(p:data().weapons.w_staff_moonwell, nil)
			Harness.away(p)
			p:act("ForgeAction", "upgrade", "w_sword_starter")
			expect.equal(rec.stars, 1, "upgraded from the forest")
		end,
		["travel: undiscovered places are closed, and a journey is paid once"] = function(expect)
			local rt, p = Harness.solo({ "Economy", "Travel" })
			p:data().currency.gold = 100
			Harness.goStation(p, "travel")
			p:act("EconomyAction", "travel", "ef_lotus_lake")
			expect.equal(p:data().currency.gold, 100, "paid for a place nobody found")
			p:fire("EconomyAction", "travel", "ef_entrance")
			p:fire("EconomyAction", "travel", "ef_entrance")
			rt:advance(1)
			local spent = 100 - p:data().currency.gold
			local cost
			for _, place in rt:shared("Config.Economy").TravelPlaces do
				if place.id == "ef_entrance" then
					cost = place.cost
				end
			end
			expect.equal(spent, cost)
			local r = p:root().Position
			expect.truthy(Vector3.new(r.X, 0, r.Z).Magnitude > 270, "didn't arrive in the forest")
		end,
	}
end
