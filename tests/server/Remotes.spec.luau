--!nonstrict
-- Exploiters' input: every client -> server remote and action gets junk. Nothing may error, and nothing may change
-- a profile into something invalid.

return function(Harness)
	-- every action from docs/CONTRACTS.md, so junk reaches the code behind the action switch
	local ACTIONS = {
		HomeAction = { "bank", "withdraw", "attach", "open", "crack", "equip", "unequip", "release" },
		CreatureAction = { "feed", "feedAll", "rename", "favorite", "release" },
		EconomyAction = { "buy", "openChest", "travel" },
		ForgeAction = { "upgrade" },
		PlotAction = { "station", "unstation", "collect", "visitors", "theme", "goHome" },
		QuestAction = { "accept", "claim", "track", "talk", "skipTutorial", "respec", "rebirth" },
		PartyAction = { "invite", "accept", "decline", "leave", "kick", "lead" },
		BossAction = { "enter", "leave" },
		WorldAction = { "gather", "openWorldChest", "enterCave", "leaveCave" },
		UseAbility = { "basic", "signature" },
		DevCommand = {
			"level",
			"gold",
			"food",
			"chest",
			"seed",
			"quest",
			"phase",
			"finishHatch",
			"resetStats",
		},
		SaveSettings = { "music", "sfx", "uiScale", "reducedShake" },
	}
	local PLAIN = { "ChooseClass", "Dash", "AllocateStat", "EquipWeapon", "ClaimSeed" }

	local function junk(rt)
		local deep = {}
		local at = deep
		for _ = 1, 40 do
			at.x = {}
			at = at.x
		end
		return {
			{ "nothing" },
			{ "NaN", 0 / 0 },
			{ "inf", math.huge },
			{ "-inf", -math.huge },
			{ "-1", -1 },
			{ "0.5", 0.5 },
			{ "1e300", 1e300 },
			{ "empty string", "" },
			{ "huge string", string.rep("x", 200000) },
			{ "pattern chars", "%d+|[%w]*|%" },
			{ "zero byte", "\0\255\254" },
			{ "__index", "__index" },
			{ "true", true },
			{ "empty table", {} },
			-- selene: allow(mixed_table)
			{ "table", { 1, 2, a = {} } },
			{ "deep table", deep },
			{ "instance", rt.workspace },
			{ "NaN vector", Vector3.new(0 / 0, 0, 0) },
			{ "huge vector", Vector3.new(1e30, 1e30, 1e30) },
			{ "zero vector", Vector3.zero },
			{ "CFrame", CFrame.new() },
			{ "enum", Enum.KeyCode.E },
		}
	end

	local function valid(expect, p, what)
		local d = p:data()
		for _, k in { "gold", "rubies" } do
			local n = d.currency[k]
			expect.truthy(type(n) == "number" and n >= 0 and n < 1e15 and n % 1 == 0, `{what}: {k} = {n}`)
		end
		expect.truthy(d.player.level >= 1 and d.player.xp == d.player.xp, `{what}: level/xp`)
		for id, n in d.inventory.food do
			expect.truthy(n >= 0 and n % 1 == 0, `{what}: {n} {id}`)
		end
		for id, n in d.inventory.chests do
			expect.truthy(n >= 0 and n % 1 == 0, `{what}: {n} {id}`)
		end
		expect.truthy(#d.team.activeIds <= 5, `{what}: team size`)
	end

	-- Sends each argument list as a well-equipped player; a kicked player (too many violations) rejoins.
	local function barrage(expect, rt, remote, calls)
		local p = rt:join("mallory")
		local function arm()
			if p:data().player.class == nil then
				p:act("ChooseClass", "Mage")
			end
			local d = p:data()
			d.currency.gold = 5000
			d.inventory.food.GoldenApple = 50
			d.inventory.chests.chest_standard = 3
			d.player.level = 40
			if next(d.creatures) == nil then
				Harness.addCreature(p)
			end
			Harness.goStation(p, "shop")
		end
		arm()
		for _, c in calls do
			if rt.kicks[p.userId] then
				rt.kicks[p.userId] = nil
				p = rt:join("mallory", p.userId)
				arm()
			end
			p:fire(remote, table.unpack(c.args, 1, c.n))
			rt:advance(0.21, 0.07)
			if p:data() then
				valid(expect, p, `{remote}({c.label})`)
			end
			local errors = rt:logged("error")
			if #errors > 0 then
				error(`{remote}({c.label}): {errors[1]}`, 0)
			end
		end
		rt:advance(3)
		if p.player.Parent then
			p:leave() -- saving checks that nothing unsaveable got in
		end
	end

	local cases = {}
	for remote, actions in ACTIONS do
		cases[`{remote}: junk never errors or corrupts`] = function(expect)
			local rt = Harness.server(nil, { studio = remote == "DevCommand" })
			Harness.needsRemote(rt, remote)
			local list = junk(rt)
			local calls = {}
			for _, j in list do
				table.insert(calls, { label = j[1], args = { j[2] }, n = 1 })
			end
			for _, action in actions do
				for _, j in list do
					table.insert(calls, { label = `"{action}", {j[1]}`, args = { action, j[2] }, n = 2 })
				end
			end
			barrage(expect, rt, remote, calls)
		end
	end
	for _, remote in PLAIN do
		cases[`{remote}: junk never errors or corrupts`] = function(expect)
			local rt = Harness.server()
			Harness.needsRemote(rt, remote)
			local calls = {}
			for _, j in junk(rt) do
				table.insert(calls, { label = j[1], args = { j[2] }, n = 1 })
				table.insert(calls, { label = `{j[1]} twice`, args = { j[2], j[2] }, n = 2 })
				table.insert(calls, { label = `vector, {j[1]}`, args = { Vector3.xAxis, j[2] }, n = 2 })
			end
			barrage(expect, rt, remote, calls)
		end
	end

	cases["buy, feed, rename and attacks with a junk third argument"] = function(expect)
		local rt = Harness.server()
		local calls = {}
		for _, j in junk(rt) do
			for _, slot in { "basic", "signature" } do
				local args = { slot, Vector3.xAxis, j[2] }
				table.insert(calls, { label = `{slot}, forward, {j[1]}`, args = args, n = 3 })
			end
		end
		barrage(expect, rt, "UseAbility", calls)
		calls = {}
		for _, j in junk(rt) do
			table.insert(calls, { label = `buy apple_1, {j[1]}`, args = { "buy", "apple_1", j[2] }, n = 3 })
		end
		barrage(expect, rt, "EconomyAction", calls)
		calls = {}
		for _, j in junk(rt) do
			for _, action in { "feed", "rename" } do
				table.insert(calls, { label = `{action}, {j[1]}`, args = { action, "nobody", j[2] }, n = 3 })
			end
		end
		barrage(expect, rt, "CreatureAction", calls)
	end

	cases["every remote ignores players whose profile isn't loaded"] = function()
		local rt = Harness.server()
		local p = rt:join("early", 900, false)
		for remote, actions in ACTIONS do
			for _, action in actions do
				p:fire(remote, action, "x")
				p:fire(remote, action, 1)
			end
		end
		for _, remote in PLAIN do
			p:fire(remote, "Warrior")
			p:fire(remote, Vector3.xAxis, Vector3.zero)
		end
		rt:advance(2)
	end

	cases["every remote is safe for a dead player"] = function()
		local rt, p = Harness.solo()
		p:humanoid().Health = 0
		rt:advance(0.2)
		for remote, actions in ACTIONS do
			for _, action in actions do
				p:fire(remote, action, "x")
				p:fire(remote, action, 1)
			end
		end
		for _, remote in PLAIN do
			p:fire(remote, Vector3.xAxis, Vector3.zero)
		end
		rt:advance(1)
	end

	cases["a flood of calls gets the sender kicked, not the server"] = function(expect)
		local rt = Harness.server()
		local p = rt:join("mallory")
		for _ = 1, 200 do
			if not rt.kicks[p.userId] then
				p:fire("HomeAction", "bank")
			end
		end
		rt:advance(1)
		expect.truthy(rt.kicks[p.userId], "200 calls in one frame and still here")
		expect.truthy(rt:join("ok"):data(), "nobody else can join")
	end

	return cases
end
