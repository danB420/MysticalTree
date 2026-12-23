--!nonstrict
-- Saving: a rejoin (same server or another) brings back everything that counts.

return function(Harness)
	local function fill(p)
		local d = p:data()
		d.currency.gold, d.currency.rubies = 321, 7
		d.player.level, d.player.xp = 12, 34
		Harness.bankSeed(p, "ef_foxcat", "bankedseed")
		Harness.goStrand(p, 4)
		Harness.bankSeed(p, "ef_prancy", "strandseed")
		p:act("HomeAction", "attach", "strandseed|4")
		local a, b = Harness.addCreature(p, "ef_witch_frog", { l = 9, x = 5 }), Harness.addCreature(p)
		p:act("HomeAction", "equip", a)
		d.inventory.food.GoldenApple = 3
		d.inventory.chests.chest_guardian = 2
		return a, b
	end
	local function check(expect, p, a, b)
		local d = p:data()
		expect.equal(d.currency.gold, 321)
		expect.equal(d.currency.rubies, 7)
		expect.equal(d.player.class, "Warrior")
		expect.equal(d.player.level, 12)
		expect.equal(d.player.xp, 34)
		expect.truthy(d.seeds.banked.bankedseed, "banked seed")
		expect.equal(d.hatchery.slots["4"].speciesId, "ef_prancy")
		expect.equal(d.creatures[a].l, 9)
		expect.truthy(d.creatures[b], "second creature")
		expect.equal(d.team.activeIds[1], a)
		expect.equal(d.inventory.food.GoldenApple, 3)
		expect.equal(d.inventory.chests.chest_guardian, 2)
		expect.truthy(d.weapons.w_sword_starter, "weapon")
	end

	return {
		["rejoining the same server keeps everything"] = function(expect)
			local rt, p = Harness.solo({ "Seeds" })
			local a, b = fill(p)
			p:leave()
			check(expect, rt:join("dan", p.userId), a, b)
		end,
		["rejoining another server keeps everything, and time passed for the seeds"] = function(expect)
			local rt, p = Harness.solo({ "Seeds" })
			local a, b = fill(p)
			p:leave()
			local rt2 = Harness.server(
				{ "Seeds" },
				{ storage = rt.storage, unix = rt.sched.time() + 3 * 3600 }
			)
			local q = rt2:join("dan", p.userId)
			check(expect, q, a, b)
			rt2:advance(2)
			expect.equal(q:data().hatchery.slots["4"].done, true, "three hours weren't enough to hatch")
			Harness.goStrand(q, 4)
			Harness.crack(q, 4)
			expect.equal(Harness.count(q:data().creatures), 3)
		end,
		["leaving while the profile loads doesn't lock the data"] = function(expect)
			local rt = Harness.server({ "PlayerData" })
			local p = rt:join("dan", 42, false)
			p:leave()
			rt:advance(1)
			expect.equal(next(rt.sessions), nil, "session still locked")
			expect.truthy(rt:join("dan", 42):data(), "can't join again")
		end,
		["an old profile without newer fields still loads"] = function(expect)
			local rt = Harness.server({ "PlayerData" }, {
				storage = {
					PlayerData_v1 = {
						User_9 = {
							schemaVersion = 1,
							createdAt = 1,
							player = { class = "Mage", level = 3, xp = 1 },
							currency = { gold = 5 },
							creatures = {
								old1 = { s = "ef_star_deer", r = 1, m = 0, l = 2, x = 0, g = 1.2, t = 1 },
							},
							weapons = {
								w_wand_starter = { w = "w_wand_starter", stars = 1, dupes = 0, t = 1 },
							},
							equippedWeaponId = "w_wand_starter",
						},
					},
				},
			})
			local p = rt:join("vet", 9)
			rt:advance(3)
			expect.equal(p:data().player.class, "Mage")
			expect.equal(p:data().currency.gold, 5)
			expect.equal(p:data().currency.rubies, 0)
			expect.equal(#p:snapshot().seeds.creatures, 1)
		end,
		["a profile that names removed content still loads"] = function(expect)
			local rt, p = Harness.solo({ "PlayerData" })
			local d = p:data()
			d.equippedWeaponId = "w_gone"
			d.weapons.w_gone = { w = "w_gone", stars = 1, dupes = 0, t = 1 }
			d.creatures.ghost = { s = "ef_gone", r = 1, m = 0, l = 1, x = 0, g = 1, t = 1 }
			d.team.activeIds = { "ghost" }
			d.progress.quests.gone = { s = "active", p = { 0 } }
			p:leave()
			p = rt:join("dan", p.userId)
			rt:advance(3)
			expect.truthy(p:snapshot(), "no snapshot")
		end,
	}
end
