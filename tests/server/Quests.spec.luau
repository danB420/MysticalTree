--!nonstrict
-- Quests and guidance: progress from Bus events, every claim pays exactly once.

return function(Harness)
	local function solo()
		return Harness.solo({ "Quests" })
	end
	-- puts a quest into the "ready" state
	local function ready(rt, p, id)
		local defs = rt:shared("Content.Quests").ById
		local def = defs[id]
		local done = {}
		for i, o in def.objectives do
			done[i] = o.count
		end
		p:data().progress.quests[id] = { s = "ready", p = done }
		return def
	end
	local function pick(rt, category)
		for id, def in rt:shared("Content.Quests").ById do
			if def.category == category and (def.rewards.gold or 0) > 0 then
				return id, def
			end
		end
		error(`no {category} quest with gold`)
	end

	return {
		["a claim pays exactly once, however often it is fired"] = function(expect)
			for _, category in { "main", "biome" } do
				local rt, p = solo()
				local id = pick(rt, category)
				local def = ready(rt, p, id)
				if def.turnIn then
					Harness.goStation(p, def.turnIn)
				end
				for _ = 1, 6 do
					p:fire("QuestAction", "claim", id)
				end
				rt:advance(1)
				p:act("QuestAction", "claim", id)
				local paid = 0
				for _, e in p:events("GameEvent", "reward") do
					if e.reason == "quest" then
						paid += 1
					end
				end
				expect.equal(paid, 1, id)
				expect.equal(p:data().progress.quests[id].s, "done")
				-- even a tampered-with state can't pay a once-only quest again
				p:data().progress.quests[id].s = "ready"
				p:act("QuestAction", "claim", id)
				paid = 0
				for _, e in p:events("GameEvent", "reward") do
					paid += if e.reason == "quest" then 1 else 0
				end
				expect.equal(paid, 1, `{id} paid twice`)
			end
		end,
		["unfinished quests can't be claimed"] = function(expect)
			local _, p = solo()
			for id in p:data().progress.quests do
				p:act("QuestAction", "claim", id)
			end
			for _, e in p:events("GameEvent", "reward") do
				expect.truthy(e.reason ~= "quest", "paid for nothing")
			end
		end,
		["story quests are handed in to the elder, not from the forest"] = function(expect)
			local rt, p = solo()
			local id = pick(rt, "main")
			ready(rt, p, id)
			Harness.away(p)
			p:act("QuestAction", "claim", id)
			expect.equal(p:data().progress.quests[id].s, "ready")
		end,
		["talking to the elder finishes the first story step"] = function(expect)
			local rt, p = solo()
			local first = rt:shared("Content.Quests").Main[1]
			expect.truthy(p:data().progress.quests[first.id], "the story didn't start")
			Harness.away(p)
			p:act("QuestAction", "talk", "guide")
			expect.equal(p:data().progress.quests[first.id].s, "active", "talked from the forest")
			Harness.goStation(p, "guide")
			p:act("QuestAction", "talk", "guide")
			expect.equal(p:data().progress.quests[first.id].s, "ready")
			p:act("QuestAction", "claim", first.id)
			local second = rt:shared("Content.Quests").Main[2]
			expect.truthy(p:data().progress.quests[second.id], "the next step didn't start")
		end,
		["three daily quests, a new set the next day, the same after a rejoin"] = function(expect)
			local rt, p = solo()
			local ids = table.clone(p:data().progress.daily.ids)
			expect.equal(#ids, 3)
			p:leave()
			p = rt:join("dan", p.userId)
			expect.equal(table.concat(p:data().progress.daily.ids, ","), table.concat(ids, ","))
			local day = p:data().progress.daily.day
			rt:skip(86400)
			rt:advance(2)
			expect.truthy(p:data().progress.daily.day > day, "no new day")
			expect.equal(#p:data().progress.daily.ids, 3)
		end,
		["a daily quest pays once a day"] = function(expect)
			local rt, p = solo()
			local id = p:data().progress.daily.ids[1]
			ready(rt, p, id)
			local def = rt:shared("Content.Quests").ById[id]
			if def.turnIn then
				Harness.goStation(p, def.turnIn)
			end
			for _ = 1, 5 do
				p:fire("QuestAction", "claim", id)
			end
			p:leave()
			p = rt:join("dan", p.userId)
			p:act("QuestAction", "claim", id)
			local paid = 0
			for _, e in rt.sent do
				local a = e.args[1]
				if e.remote == "GameEvent" and a.t == "reward" and a.reason == "quest" then
					paid += 1
				end
			end
			expect.equal(paid, 1)
		end,
		["every Bus event a system fires counts toward its objective kind"] = function(expect)
			local rt, p = solo()
			local Bus = rt:system("Bus")
			local d = p:data()
			local cases = {
				{ "kill", { "ef_foxcat", true }, "kill" },
				{ "seedClaimed", { "ef_foxcat" }, "claim" },
				{ "seedBanked", { 2 }, "bank" },
				{ "seedAttached", { "ef_foxcat" }, "attach" },
				{ "hatched", { "ef_foxcat", "Common" }, "hatch" },
				{ "fed", { "ef_foxcat", 3 }, "feed" },
				{ "gathered", { "GoldenApple", 2 }, "gather" },
				{ "chestOpened", { "chest_standard", "w_axe_mossbite" }, "chest" },
				{ "weaponUpgraded", { "w_axe_mossbite", 2 }, "forge" },
				{ "incomeCollected", { 12 }, "income" },
				{ "bossDefeated", { "boss_ancient_guardian" }, "boss" },
				{ "ritual", {}, "ritual" },
			}
			for _, c in cases do
				local before = d.progress.stats[c[3]] or 0
				rt:call(Bus.fire, c[1], p.player, table.unpack(c[2]))
				rt:advance(0.1)
				expect.truthy((d.progress.stats[c[3]] or 0) > before, `Bus "{c[1]}" isn't counted as {c[3]}`)
			end
		end,
		["skipping the guidance gives its gifts once"] = function(expect)
			local rt, p = solo()
			local gold = p:data().currency.gold
			p:act("QuestAction", "skipTutorial")
			local after = p:data().currency.gold
			expect.truthy(after >= gold)
			for _ = 1, 4 do
				p:act("QuestAction", "skipTutorial")
			end
			p:leave()
			p = rt:join("dan", p.userId)
			p:act("QuestAction", "skipTutorial")
			expect.equal(p:data().currency.gold, after)
		end,
	}
end
