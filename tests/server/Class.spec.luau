--!nonstrict
-- Class, weapons, stat points, levels, rebirth.

return function(Harness)
	return {
		["the first class is free, a change needs level 40"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			local level = rt:shared("Config.Player").RespecAndClassChangeLevel
			p:act("ChooseClass", "Mage")
			expect.equal(p:data().player.class, "Warrior", "changed at level 1")
			p:data().player.level = level
			p:act("ChooseClass", "Mage")
			expect.equal(p:data().player.class, "Mage")
			expect.truthy(p:data().weapons.w_wand_starter, "no starter weapon")
			expect.truthy(p:data().weapons.w_sword_starter, "the old weapon is gone")
			expect.equal(p:data().equippedWeaponId, "w_wand_starter")
		end,
		["not during a fight"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			p:data().player.level = 50
			rt:system("Character").markCombat(p.player)
			p:act("ChooseClass", "Mage")
			expect.equal(p:data().player.class, "Warrior")
		end,
		["an unknown class changes nothing"] = function(expect)
			local rt = Harness.server({ "Progression" })
			local p = rt:join("dan")
			p:act("ChooseClass", "Wizard")
			expect.equal(p:data().player.class, nil)
		end,
		["switching classes back and forth doesn't farm duplicates"] = function(expect)
			local _, p = Harness.solo({ "Progression" })
			p:data().player.level = 50
			for _ = 1, 5 do
				p:act("ChooseClass", "Mage")
				p:act("ChooseClass", "Warrior")
			end
			expect.equal(p:data().weapons.w_sword_starter.dupes, 0, "Warrior starter copies")
			expect.equal(p:data().weapons.w_wand_starter.dupes, 0, "Mage starter copies")
		end,
		["rejoining doesn't farm duplicates"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			for _ = 1, 4 do
				p:leave()
				p = rt:join("dan", p.userId)
			end
			expect.equal(p:data().weapons.w_sword_starter.dupes, 0)
		end,
		["equip: owned, right class, out of combat"] = function(expect)
			local rt, p = Harness.solo({ "Progression", "Weapons" })
			local function try(id)
				p:act("EquipWeapon", id)
				return p:data().equippedWeaponId
			end
			expect.equal(try("w_axe_mossbite"), "w_sword_starter", "equipped an unowned weapon")
			rt:system("Weapons").grant(p.player, "w_axe_mossbite")
			rt:system("Weapons").grant(p.player, "w_staff_dewlight")
			expect.equal(try("w_staff_dewlight"), "w_sword_starter", "equipped another class's weapon")
			rt:system("Character").markCombat(p.player)
			expect.equal(try("w_axe_mossbite"), "w_sword_starter", "equipped in combat")
			rt:advance(6)
			expect.equal(try("w_axe_mossbite"), "w_axe_mossbite")
			expect.equal(p.player.Character:GetAttribute("WeaponId"), "w_axe_mossbite")
		end,
		["stat points: never more than earned, 65% cap"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			local Stats = rt:shared("Logic.Stats")
			p:data().player.level = 21
			for _ = 1, 40 do
				p:act("AllocateStat", "Power")
			end
			local power = p:data().player.stats.Power
			expect.equal(power, Stats.capFor(21))
			for _ = 1, 40 do
				p:act("AllocateStat", "HP")
			end
			expect.equal(Stats.spent(p:data().player.stats), Stats.available(21))
			p:act("AllocateStat", "Luck")
			expect.equal(p:data().player.stats.Luck, nil)
		end,
		["XP levels up through several levels and stops at the cap"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			local P = rt:system("Progression")
			rt:call(P.addXp, p.player, 1e9)
			expect.equal(p:data().player.level, rt:shared("Config.Player").MaxLevel)
			rt:call(P.addXp, p.player, 100)
			expect.equal(p:data().player.level, rt:shared("Config.Player").MaxLevel)
		end,
		["NaN XP can't corrupt a profile"] = function(expect)
			local rt, p = Harness.solo({ "Progression" })
			rt:call(rt:system("Progression").addXp, p.player, 0 / 0)
			local xp = p:data().player.xp
			expect.equal(xp, xp, "XP became NaN")
			if xp ~= xp then
				p:data().player.xp = 0
			end
		end,
		["respec and rebirth from level 40, keeping everything owned"] = function(expect)
			local rt, p = Harness.solo({ "Quests" })
			p:act("QuestAction", "rebirth")
			expect.equal(p:data().player.rebirths, 0, "reborn at level 1")
			p:data().player.level = 40
			p:act("AllocateStat", "Power")
			p:act("QuestAction", "respec")
			expect.equal(p:data().player.stats.Power, 0)
			local pet = Harness.addCreature(p)
			local gold = p:data().currency.gold
			p:fire("QuestAction", "rebirth")
			p:fire("QuestAction", "rebirth")
			rt:advance(0.5)
			expect.equal(p:data().player.rebirths, 1)
			expect.equal(p:data().player.level, 1)
			expect.truthy(p:data().creatures[pet])
			expect.truthy(p:data().weapons.w_sword_starter)
			expect.truthy(p:data().currency.gold >= gold)
			expect.truthy(rt:system("Progression").incomeMultiplier(p.player) > 1)
		end,
		["test commands do nothing in a live game and work in Studio"] = function(expect)
			local _, p = Harness.solo({ "Progression" })
			p:act("DevCommand", "level", 50)
			p:act("DevCommand", "gold", 5000)
			expect.equal(p:data().player.level, 1, "anyone can set their level")
			local _, q = Harness.solo({ "Progression" }, { studio = true })
			q:act("DevCommand", "level", 50)
			expect.equal(q:data().player.level, 50)
		end,
	}
end
