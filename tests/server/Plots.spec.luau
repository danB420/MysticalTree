--!nonstrict
-- Groves: stationing, income over time, the offline cap, collecting once.

return function(Harness)
	local function grove()
		local rt, p = Harness.solo({ "Plots" })
		local id = Harness.addCreature(p, nil, {
			st = { HP = 1, Attack = 1, AttackSpeed = 1, MovementSpeed = 1, Defense = 1, Income = 10 },
		})
		p:moveTo(rt:system("Plots").centreOf(p.player))
		p:data().currency.gold = 0
		return rt, p, id
	end

	return {
		["each player gets their own plot; it frees up when they leave"] = function(expect)
			local rt = Harness.server({ "Plots" })
			local Plots = rt:system("Plots")
			local seen, players = {}, {}
			for i = 1, 6 do
				players[i] = rt:join(`p{i}`)
				local n = Plots.indexOf(players[i].player)
				expect.truthy(n and not seen[n], `player {i} got plot {n}`)
				seen[n] = true
			end
			local freed = Plots.indexOf(players[3].player)
			players[3]:leave()
			expect.equal(Plots.indexOf(rt:join("p7").player), freed)
		end,
		["plots hang at the heights of the Home Tree: home, reach and strolls follow"] = function(expect)
			local rt = Harness.server({ "Plots" })
			local Hub, Plots = rt:shared("Config.Hub"), rt:system("Plots")
			-- the floors of the tree: solid within the flat radius, the hub's ground elsewhere
			rt.raycast = function(origin, dir)
				local y = 0
				for i = 1, Hub.PlotCount do
					local c = Hub.plotCentre(i)
					local off = Vector3.new(origin.X - c.X, 0, origin.Z - c.Z).Magnitude
					if off <= Hub.PlotFlat and origin.Y >= c.Y and origin.Y + dir.Y <= c.Y then
						y = c.Y
					end
				end
				if origin.Y < y or origin.Y + dir.Y > y then
					return nil
				end
				return {
					Position = Vector3.new(origin.X, y, origin.Z),
					Normal = Vector3.yAxis,
					Material = Enum.Material.Grass,
					Instance = rt.workspace.Terrain,
					Distance = origin.Y - y,
				}
			end
			for i = 1, 6 do
				local p = rt:join(`p{i}`)
				p:act("ChooseClass", "Warrior")
				local n = Plots.indexOf(p.player)
				local want = Hub.plotCentre(n)
				expect.near((Plots.centreOf(p.player) - want).Magnitude, 0, 0.6, `plot {n}`)
				local id = Harness.addCreature(p)
				p:act("PlotAction", "station", id)
				p:act("PlotAction", "goHome")
				rt:advance(2)
				expect.truthy(
					math.abs(p:root().Position.Y - want.Y) < 6,
					`home of plot {n} at y {p:root().Position.Y}`
				)
				p:data().income.pending = 100
				p:moveTo(Vector3.new(want.X, 3, want.Z))
				p:act("PlotAction", "collect")
				if want.Y > 20 then
					expect.equal(
						p:data().income.pending >= 100,
						true,
						`collected from the ground under plot {n}`
					)
				end
				rt:advance(60)
				for _, m in rt.service("CollectionService"):GetTagged("PlotCreature") do
					if m:GetAttribute("PlotIndex") == n then
						local to = m:GetAttribute("LegTo")
						if to then
							expect.truthy(
								math.abs(to.Y - want.Y) < 8,
								`a creature of plot {n} walks to y {to.Y}`
							)
						end
					end
				end
			end
		end,
		["a rebirth raises the grove's income"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			local before = p:snapshot().plot.rate
			p:data().player.rebirths = 2
			rt:advance(0.1)
			p:act("PlotAction", "visitors", "open")
			local share = rt:system("Progression").incomeMultiplier(p.player)
			expect.truthy(share > 1, "no bonus")
			expect.near(p:snapshot().plot.rate, before * share, 1e-6)
		end,
		["stationing earns the creature's income per minute"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			expect.equal(#p:data().plot.stationedIds, 1)
			local rate = p:snapshot().plot.rate
			local real = rt:shared("Logic.CreatureStats").derive(p:data().creatures[id]).Income
			expect.near(rate, real, 1e-6, "rate")
			rt:skip(600)
			p:act("PlotAction", "collect")
			expect.near(p:data().currency.gold, rate * 10, rate * 0.2 + 1, "ten minutes of income")
		end,
		["double-fired station and collect count once"] = function(expect)
			local rt, p, id = grove()
			p:fire("PlotAction", "station", id)
			p:fire("PlotAction", "station", id)
			rt:advance(0.3)
			expect.equal(#p:data().plot.stationedIds, 1)
			rt:skip(1200)
			for _ = 1, 5 do
				p:fire("PlotAction", "collect")
			end
			rt:advance(0.5)
			local paid = 0
			for _, e in p:events("GameEvent", "income") do
				paid += e.gold
			end
			expect.equal(p:data().currency.gold, paid)
			local rate = p:snapshot().plot.rate
			expect.near(paid, rate * 20, rate * 0.3 + 1)
		end,
		["income stops at the cap"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			local s = p:snapshot().plot
			rt:skip(rt:shared("Config.Economy").OfflineIncomeCapSeconds * 3)
			rt:advance(12)
			p:act("PlotAction", "collect")
			expect.near(p:data().currency.gold, s.cap, 2)
			expect.near(s.cap, s.rate * rt:shared("Config.Economy").OfflineIncomeCapSeconds / 60, 1)
		end,
		["time away pays the offline share, up to the cap"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			local cfg = rt:shared("Config.Economy")
			local rate = p:snapshot().plot.rate
			p:leave()
			rt:skip(3600)
			local q = rt:join("dan", p.userId)
			expect.near(
				q:data().income.pending,
				rate * 60 * cfg.OfflineIncomeShare,
				rate * 2,
				"one hour away"
			)
			q:leave()
			rt:skip(cfg.OfflineIncomeCapSeconds * 20)
			q = rt:join("dan", p.userId)
			local cap = q:snapshot().plot.cap
			expect.truthy(
				q:data().income.pending <= cap + 1,
				`pending {q:data().income.pending} over the cap {cap}`
			)
		end,
		["unstationing keeps what was earned and stops the rest"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			local rate = p:snapshot().plot.rate
			rt:skip(600)
			p:act("PlotAction", "unstation", id)
			rt:skip(1500) -- shorter than the idle kick
			p:act("PlotAction", "collect")
			expect.near(p:data().currency.gold, rate * 10, rate * 0.3 + 1)
		end,
		["team members can't be stationed, stationed creatures leave when equipped"] = function(expect)
			local rt, p, id = grove()
			p:act("HomeAction", "equip", id)
			p:act("PlotAction", "station", id)
			expect.equal(#p:data().plot.stationedIds, 0, "an active creature was stationed")
			p:act("HomeAction", "unequip", id)
			p:act("PlotAction", "station", id)
			expect.equal(#p:data().plot.stationedIds, 1)
			p:act("HomeAction", "equip", id)
			rt:advance(2)
			local both = table.find(p:data().plot.stationedIds, id)
				and table.find(p:data().team.activeIds, id)
			expect.equal(both, nil, "one creature fights and earns at once")
		end,
		["the plot has a creature limit and takes only owned creatures"] = function(expect)
			local rt, p = grove()
			local max = rt:shared("Config.Economy").StationedMax
			for _ = 1, max + 2 do
				p:act("PlotAction", "station", Harness.addCreature(p))
			end
			expect.equal(#p:data().plot.stationedIds, max)
			p:data().plot.stationedIds = {}
			p:act("PlotAction", "station", "nobody")
			expect.equal(#p:data().plot.stationedIds, 0)
		end,
		["collecting needs the own plot"] = function(expect)
			local rt, p, id = grove()
			p:act("PlotAction", "station", id)
			rt:skip(1200)
			Harness.away(p)
			p:act("PlotAction", "collect")
			expect.equal(p:data().currency.gold, 0)
		end,
		["a theme is paid once and stays owned"] = function(expect)
			local rt, p = grove()
			local id, price
			for k, theme in rt:shared("Content.PlotThemes") do
				if type(theme) == "table" and (theme.price or 0) > 0 then
					id, price = k, theme.price
				end
			end
			p:act("PlotAction", "theme", id)
			expect.truthy(p:data().plot.theme ~= id, "a theme without gold")
			p:data().currency.gold = price * 3
			p:fire("PlotAction", "theme", id)
			p:fire("PlotAction", "theme", id)
			rt:advance(0.5)
			p:act("PlotAction", "theme", "Grove")
			p:act("PlotAction", "theme", id)
			expect.equal(p:data().currency.gold, price * 2)
			expect.equal(p:data().plot.theme, id)
		end,
	}
end
