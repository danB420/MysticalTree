--!nonstrict
-- The real entry point (init.server.luau) with every system, then a minute of play.

return function(Harness)
	local function minute(expect, options)
		local rt = Harness.runtime(options)
		rt:boot()
		local a, b = rt:join("ada"), rt:join("bo")
		expect.truthy(a:data(), "first player has no profile")
		expect.truthy(b:data(), "second player has no profile")
		a:act("ChooseClass", "Warrior")
		b:act("ChooseClass", "Summoner")
		rt:advance(20)
		Harness.away(a) -- into the forest, among creatures
		rt:advance(20)
		b:leave()
		rt:advance(20)
		expect.truthy(a:snapshot(), "no StateSnapshot arrived")
		local warnings = rt:logged("warn")
		expect.equal(#warnings, 0, `warnings while playing: {table.concat(warnings, " | ")}`)
	end

	return {
		["init.server boots every system and plays 60 s without errors or warnings"] = function(expect)
			minute(expect, nil)
		end,
		["the same with immediate signals"] = function(expect)
			minute(expect, { immediateSignals = true })
		end,
		["the same in Studio (test tools on)"] = function(expect)
			minute(expect, { studio = true })
		end,
		["an empty server idles for 60 s"] = function(expect)
			local rt = Harness.runtime()
			rt:boot()
			rt:advance(60)
			local warnings = rt:logged("warn")
			expect.equal(#warnings, 0, table.concat(warnings, " | "))
		end,
		["every system file loads and starts on its own"] = function(expect)
			local rt = Harness.runtime()
			rt:bootSystems()
			local broken = {}
			for name, err in rt.bootErrors do
				table.insert(broken, `{name}: {err}`)
			end
			expect.equal(#broken, 0, table.concat(broken, "\n"))
		end,
		["every hub station exists"] = function(expect)
			local rt = Harness.server()
			for panel in rt:shared("Config.Hub").Stations do
				expect.truthy(Harness.station(rt, panel), panel)
			end
		end,
		["a player is kicked, not given a blank profile, when data can't load"] = function(expect)
			local rt = Harness.server()
			rt.dataFails = true
			local p = rt:join("dan", 77, false)
			rt:advance(3)
			expect.truthy(rt.kicks[77], "not kicked")
			expect.equal(p.player.Parent, nil)
		end,
	}
end
