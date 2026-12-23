--!nonstrict
-- Soul Seed life: drop -> claim -> carry (3 + 1 reserved) -> bank -> withdraw -> attach -> hatch -> crack -> creature.

return function(Harness)
	local function solo()
		return Harness.solo({ "Seeds" })
	end

	return {
		["a drop belongs to its owner and can be claimed once"] = function(expect)
			local rt, p = solo()
			local thief = rt:join("eve")
			local id = Harness.dropSeed(p)
			thief:moveTo(p:root().Position)
			thief:act("ClaimSeed", id)
			expect.equal(#thief:snapshot().seeds.carried, 0, "someone else took it")
			p:fire("ClaimSeed", id)
			p:fire("ClaimSeed", id)
			p:fire("ClaimSeed", id)
			rt:advance(0.3)
			expect.equal(#p:snapshot().seeds.carried, 1)
		end,
		["a drop out of reach can't be claimed"] = function(expect)
			local _, p = solo()
			local id = Harness.dropSeed(p)
			Harness.away(p)
			p:act("ClaimSeed", id)
			expect.equal(#p:snapshot().seeds.carried, 0)
		end,
		["an unclaimed drop expires"] = function(expect)
			local rt, p = solo()
			local id = Harness.dropSeed(p)
			rt:skip(rt:shared("Config.SoulSeeds").DropLifetimeSeconds + 1)
			p:act("ClaimSeed", id)
			expect.equal(#p:snapshot().seeds.carried, 0)
			expect.truthy(p:last("SeedEvent", "expired"), "no expired event")
		end,
		["three carried, one reserved, the fifth stays on the ground"] = function(expect)
			local _, p = solo()
			local carried, reserved = Harness.carrySeeds(p, 5)
			expect.equal(carried, 3)
			expect.truthy(reserved, "no reserved seed")
			expect.truthy(p:last("SeedEvent", "full"), "no full event")
		end,
		["banking needs the vault, and the reserved seed moves up"] = function(expect)
			local rt, p = solo()
			Harness.away(p)
			Harness.carrySeeds(p, 4)
			p:act("HomeAction", "bank")
			expect.equal(Harness.count(p:data().seeds.banked), 0, "banked from afar")
			Harness.goStation(p, "vault")
			p:fire("HomeAction", "bank")
			p:fire("HomeAction", "bank")
			p:fire("HomeAction", "bank")
			rt:advance(0.3)
			local s = p:snapshot().seeds
			expect.equal(#s.banked + #s.carried + (if s.reserved then 1 else 0), 4, "seeds lost or doubled")
			expect.equal(#s.banked, 4)
		end,
		["withdraw moves one seed and respects the carry limit"] = function(expect)
			local rt, p = solo()
			Harness.goStation(p, "vault")
			for i = 1, 5 do
				Harness.bankSeed(p, nil, `wseed{i}`)
			end
			p:fire("HomeAction", "withdraw", "wseed1")
			p:fire("HomeAction", "withdraw", "wseed1")
			rt:advance(1)
			expect.equal(#p:snapshot().seeds.carried, 1)
			for i = 2, 5 do
				p:act("HomeAction", "withdraw", `wseed{i}`)
			end
			local s = p:snapshot().seeds
			expect.equal(#s.carried, 3)
			expect.equal(#s.banked, 2)
		end,
		["the whole loop makes exactly one creature"] = function(expect)
			local rt, p = solo()
			Harness.carrySeeds(p, 1, "ef_foxcat")
			Harness.goStation(p, "vault")
			p:act("HomeAction", "bank")
			local id = next(p:data().seeds.banked)
			expect.truthy(id, "nothing banked")
			Harness.goStrand(p, 2)
			p:fire("HomeAction", "attach", `{id}|2`)
			p:fire("HomeAction", "attach", `{id}|3`)
			rt:advance(0.3)
			expect.equal(Harness.count(p:data().seeds.banked), 0)
			expect.equal(Harness.count(p:data().hatchery.slots), 1, "one seed on two strands")
			p:act("HomeAction", "open", 2)
			expect.equal(p:last("SeedEvent", "crackstart"), nil, "opened before it was ready")
			rt:skip(p:data().hatchery.slots["2"].required + 2)
			expect.truthy(p:last("SeedEvent", "ready"), "never became ready")
			Harness.crack(p, 2)
			p:act("HomeAction", "open", 2)
			p:act("HomeAction", "crack", 2)
			expect.equal(Harness.count(p:data().creatures), 1)
			expect.equal(Harness.count(p:data().hatchery.slots), 0)
			local _, c = next(p:data().creatures)
			expect.equal(c.s, "ef_foxcat")
			expect.equal(#p:events("SeedEvent", "hatched"), 1)
			expect.equal(#p:snapshot().seeds.creatures, 1)
		end,
		["mashing crack in one frame counts once"] = function(expect)
			local rt, p = solo()
			local id = Harness.bankSeed(p)
			Harness.goStrand(p, 1)
			p:act("HomeAction", "attach", `{id}|1`)
			rt:skip(p:data().hatchery.slots["1"].required + 2)
			p:act("HomeAction", "open", 1)
			for _ = 1, 8 do
				p:fire("HomeAction", "crack", 1)
			end
			rt:advance(0.1)
			expect.equal(#p:events("SeedEvent", "crack"), 1)
			expect.equal(Harness.count(p:data().creatures), 0)
		end,
		["a used strand refuses a second seed; the seed isn't lost"] = function(expect)
			local _, p = solo()
			local a, b = Harness.bankSeed(p, nil, "seedA"), Harness.bankSeed(p, nil, "seedB")
			Harness.goStrand(p, 1)
			p:act("HomeAction", "attach", `{a}|1`)
			p:act("HomeAction", "attach", `{b}|1`)
			expect.truthy(p:data().seeds.banked[b], "second seed vanished")
			expect.equal(p:data().hatchery.slots["1"].seedId, a)
		end,
		["attach refuses seeds the player doesn't own and strands that don't exist"] = function(expect)
			local _, p = solo()
			local id = Harness.bankSeed(p, nil, "mine")
			Harness.goStrand(p, 1)
			for _, arg in { "nobody|1", `{id}|0`, `{id}|6`, `{id}|9`, "|1", id, `{id}|1|2`, "" } do
				p:act("HomeAction", "attach", arg)
			end
			expect.equal(Harness.count(p:data().hatchery.slots), 0)
			expect.truthy(p:data().seeds.banked[id], "seed vanished")
		end,
		["the x5 event makes hatching five times faster"] = function(expect)
			local rt, p = solo()
			local id = Harness.bankSeed(p, "ef_star_deer")
			Harness.goStrand(p, 1)
			p:act("HomeAction", "attach", `{id}|1`)
			local slot = p:data().hatchery.slots["1"]
			slot.required = 1e6
			local before = slot.progress
			rt:system("Seeds").setEventMultiplier(5)
			rt:advance(6)
			rt:system("Seeds").setEventMultiplier(1)
			expect.near(slot.progress - before, 30, 6)
		end,
		["death destroys unbanked seeds and only those"] = function(expect)
			local rt, p = solo()
			Harness.bankSeed(p, nil, "safe1")
			local pet = Harness.addCreature(p)
			p:data().hatchery.slots["3"] = {
				seedId = "hang",
				speciesId = "ef_star_deer",
				startedAt = 1,
				updatedAt = 1,
				progress = 0,
				required = 1e9,
				done = false,
			}
			Harness.away(p)
			Harness.carrySeeds(p, 4)
			Harness.dropSeed(p)
			p:humanoid().Health = 0
			rt:advance(0.5)
			local s = p:snapshot().seeds
			expect.equal(#s.carried, 0)
			expect.equal(s.reserved, false)
			expect.equal(#s.banked, 1)
			expect.truthy(p:data().creatures[pet], "a creature died with the player")
			expect.truthy(p:data().hatchery.slots["3"], "the strand was emptied")
			expect.equal(p:last("SeedEvent", "lost").count, 4)
			rt:advance(rt:shared("Config.Player").RespawnDelaySeconds + 1)
			expect.truthy(p:humanoid() and p:humanoid().Health > 0, "no respawn")
			Harness.carrySeeds(p, 1)
			p:humanoid().Health = 0
			rt:advance(0.5)
			expect.equal(#p:snapshot().seeds.carried, 0, "the second death kept the seed")
		end,
		["leaving destroys unbanked seeds and only those"] = function(expect)
			local rt, p = solo()
			Harness.bankSeed(p, nil, "safe1")
			Harness.carrySeeds(p, 4)
			p:leave()
			local again = rt:join("dan", p.userId)
			local s = again:snapshot().seeds
			expect.equal(#s.carried, 0)
			expect.equal(s.reserved, false)
			expect.equal(#s.banked, 1)
		end,
		["killing a creature drops one seed for the player with the final blow"] = function(expect)
			local rt, p = solo()
			local helper = rt:join("hal")
			local Creatures = rt:system("Creatures")
			if not Creatures.spawnCustom then
				Harness.pending("Creatures.spawnCustom doesn't exist yet")
			end
			local def = rt:shared("Content.Species").ef_star_deer
			local at = p:root().Position
			local agent = rt:call(Creatures.spawnCustom, def, Vector3.new(at.X + 6, 0, at.Z), {})
			expect.truthy(agent, "spawnCustom gave nothing")
			rt:advance(3) -- spawn protection
			rt:call(Creatures.applyDamage, agent, def.hp * 0.5, helper.player)
			rt:call(Creatures.applyDamage, agent, def.hp * 5, p.player)
			rt:call(Creatures.applyDamage, agent, def.hp * 5, p.player) -- hitting a corpse
			rt:advance(0.5)
			expect.equal(#p:events("SeedEvent", "drop"), 1)
			expect.equal(#helper:events("SeedEvent", "drop"), 0)
		end,
		["hatched rarities follow the odds shown to players"] = function(expect)
			local rt, p = solo()
			local tally, n = {}, 200
			for i = 1, n / 5 do
				for slot = 1, 5 do
					p:data().hatchery.slots[tostring(slot)] = {
						seedId = `r{i}x{slot}`,
						speciesId = "ef_star_deer",
						startedAt = 1,
						updatedAt = rt.sched.time() // 1,
						progress = 1,
						required = 1,
						done = true,
					}
				end
				for slot = 1, 5 do
					Harness.goStrand(p, slot)
					Harness.crack(p, slot)
				end
			end
			local tiers = rt:shared("Config.Rarity").Tiers
			for _, c in p:data().creatures do
				tally[tiers[c.r]] = (tally[tiers[c.r]] or 0) + 1
			end
			expect.equal(Harness.count(p:data().creatures), n, "not every seed hatched")
			local odds = p:snapshot().seeds.odds
			expect.near((tally.Common or 0) / n * 100, odds.Common, 12, "Common %")
			expect.near((tally.Uncommon or 0) / n * 100, odds.Uncommon, 11, "Uncommon %")
			expect.equal(tally.Secret, nil, "a Secret hatched, the odds say 0")
		end,
	}
end
