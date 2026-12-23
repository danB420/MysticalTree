--!nonstrict
-- Gold and Rubies: whole, never negative, never NaN.

return function(Harness)
	return {
		["add and spend move whole amounts"] = function(expect)
			local rt, p = Harness.solo({ "Wallet" })
			local W = rt:system("Wallet")
			p:data().currency.gold = 0
			expect.equal(W.add(p.player, "gold", 100), 100)
			expect.equal(W.spend(p.player, "gold", 40), true)
			expect.equal(W.get(p.player, "gold"), 60)
			expect.equal(p:snapshot().wallet.gold, 60)
		end,
		["spending more than there is changes nothing"] = function(expect)
			local rt, p = Harness.solo({ "Wallet" })
			local W = rt:system("Wallet")
			p:data().currency.gold = 10
			expect.equal(W.spend(p.player, "gold", 11), false)
			expect.equal(W.get(p.player, "gold"), 10)
			expect.equal(W.spend(p.player, "gold", math.huge), false, "spent infinity")
			expect.equal(W.get(p.player, "gold"), 10)
		end,
		["NaN, infinity and negative amounts are refused"] = function(expect)
			local rt, p = Harness.solo({ "Wallet" })
			local W = rt:system("Wallet")
			p:data().currency.gold = 10
			for _, bad in { 0 / 0, math.huge, -math.huge, -5 } do
				W.add(p.player, "gold", bad)
				expect.equal(W.get(p.player, "gold"), 10, `add({bad})`)
				expect.equal(W.spend(p.player, "gold", bad), false, `spend({bad})`)
				expect.equal(W.get(p.player, "gold"), 10, `after spend({bad})`)
			end
		end,
		["rubies are separate"] = function(expect)
			local rt, p = Harness.solo({ "Wallet" })
			local W = rt:system("Wallet")
			p:data().currency.gold, p:data().currency.rubies = 0, 0
			W.add(p.player, "rubies", 7)
			expect.equal(W.get(p.player, "gold"), 0)
			expect.equal(W.spend(p.player, "gold", 1), false)
			expect.equal(W.get(p.player, "rubies"), 7)
		end,
		["a player without a profile has nothing and gets nothing"] = function(expect)
			local rt = Harness.server({ "Wallet" })
			local W = rt:system("Wallet")
			local p = rt:join("late", 500, false) -- profile still loading
			expect.equal(W.get(p.player, "gold"), 0)
			expect.equal(W.add(p.player, "gold", 5), 0)
			expect.equal(W.spend(p.player, "gold", 0), false)
		end,
		["Rewards pays a onceKey one time, also after a rejoin"] = function(expect)
			local rt, p = Harness.solo({ "Rewards" })
			local R = rt:system("Rewards")
			p:data().currency.gold = 0
			expect.equal(R.give(p.player, { gold = 5 }, "test", "k1"), true)
			expect.equal(R.give(p.player, { gold = 5 }, "test", "k1"), false)
			p:leave()
			local q = rt:join("dan", p.userId)
			expect.equal(R.give(q.player, { gold = 5 }, "test", "k1"), false)
			expect.equal(q:data().currency.gold, 5)
		end,
		["Rewards hands out every kind"] = function(expect)
			local rt, p = Harness.solo({ "Rewards" })
			local d = p:data()
			d.currency.gold, d.currency.rubies = 0, 0
			local seeds = Harness.count(d.seeds.banked)
			rt:system("Rewards").give(p.player, {
				gold = 3,
				rubies = 2,
				food = { GoldenApple = 4 },
				chests = { chest_standard = 1 },
				weapon = "w_axe_mossbite",
				seeds = { "ef_foxcat", "ef_prancy" },
			}, "test")
			expect.equal(d.currency.gold, 3)
			expect.equal(d.currency.rubies, 2)
			expect.equal(d.inventory.food.GoldenApple, 4)
			expect.equal(d.inventory.chests.chest_standard, 1)
			expect.truthy(d.weapons.w_axe_mossbite, "no weapon")
			expect.equal(Harness.count(d.seeds.banked), seeds + 2)
			expect.truthy(p:last("GameEvent", "reward"), "client wasn't told")
		end,
	}
end
