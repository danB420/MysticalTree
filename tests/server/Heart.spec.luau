--!nonstrict
-- The Heart of the Home Tree: one blessing a day, only where it hangs, and it does what it says.

return function(Harness)
	local function atHeart()
		local rt, p = Harness.solo({ "Heart" })
		local Config = rt:shared("Config.Heart")
		p:moveTo(Config.At - Vector3.new(0, 4, 16))
		return rt, p, Config
	end
	local function bless(rt, p, kind, left)
		p:data().heart = { day = 0, kind = kind, untilAt = math.floor(rt.sched.time()) + (left or 1000) }
	end

	return {
		["one touch a day gives one blessing, however often it is asked"] = function(expect)
			local rt, p, Config = atHeart()
			for _ = 1, 5 do
				p:fire("WorldAction", "touchHeart")
			end
			rt:advance(0.5)
			local got = p:events("GameEvent", "blessing")
			expect.equal(#got, 1)
			expect.truthy(Config.Blessings[got[1].kind], "unknown blessing")
			expect.equal(p:data().heart.kind, got[1].kind)
			local snap = p:snapshot().heart
			expect.equal(snap.ready, false)
			expect.equal(snap.kind, got[1].kind)
			expect.near(snap.left, Config.Seconds, 3)
			p:data().heart.day -= 1 -- the next day
			p:act("WorldAction", "touchHeart")
			expect.equal(#p:events("GameEvent", "blessing"), 2)
		end,
		["it can't be touched from elsewhere"] = function(expect)
			local _, p = atHeart()
			Harness.away(p)
			p:act("WorldAction", "touchHeart")
			expect.equal(p:data().heart.day, 0)
		end,
		["blessings raise what is paid and end on time"] = function(expect)
			local rt, p, Config = atHeart()
			local Rewards = rt:system("Rewards")
			local function paid()
				local before = p:data().currency.gold
				rt:call(Rewards.give, p.player, { gold = 100 }, "test")
				return p:data().currency.gold - before
			end
			expect.equal(paid(), 100)
			bless(rt, p, "gold")
			expect.equal(paid(), 100 * Config.Blessings.gold.gold)
			bless(rt, p, "xp")
			expect.equal(paid(), 100)
			local xp = p:data().player.xp
			rt:call(Rewards.give, p.player, { xp = 8 }, "test")
			expect.equal(p:data().player.xp - xp, 8 * Config.Blessings.xp.xp)
			bless(rt, p, "gold", 2)
			rt:advance(3)
			expect.equal(paid(), 100, "still running after its time")
		end,
		["luck raises the shown odds, and they still add up"] = function(expect)
			local rt, p, Config = atHeart()
			local Odds = rt:shared("Logic.Odds")
			local plain = rt:shared("Config.Rarity").BiomeHatchOdds.EnchantedForest
			bless(rt, p, "luck")
			local odds = p:snapshot().seeds.odds
			expect.truthy(Odds.check(odds, 100))
			expect.near(odds.Legendary, plain.Legendary * Config.Blessings.luck.luck, 1e-6)
			expect.truthy(odds.Common < plain.Common)
			expect.truthy(Odds.check(Odds.favour(plain, "Common", 1000), 100), "too much luck")
		end,
	}
end
