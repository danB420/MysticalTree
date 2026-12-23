--!nonstrict
-- The whole client against a running server: every controller loads, starts, and survives keys and clicks.

return function(Harness)
	local function connected(options)
		local rt = Harness.server(nil, options)
		local p = rt:join("dan")
		rt:startClient(p)
		rt:advance(1)
		return rt, p
	end
	local function noWarnings(expect, rt)
		local warnings = rt:logged("warn")
		expect.equal(#warnings, 0, table.concat(warnings, " | "))
	end

	local function visible(b)
		local x = b
		while x and x:IsA("GuiObject") do
			if not x.Visible then
				return false
			end
			x = x.Parent
		end
		return x ~= nil and x:IsA("LayerCollector") and x.Enabled
	end
	local function buttons(p)
		local out = {}
		for _, b in p.player.PlayerGui:GetDescendants() do
			if b:IsA("GuiButton") and visible(b) then
				table.insert(out, b)
			end
		end
		return out
	end
	local function closeWindows(rt, p)
		for _, b in buttons(p) do
			if b.Name == "Close" and b.Parent then
				rt:click(b)
			end
		end
		rt:advance(0.5)
	end
	local function windowTexts(p)
		local out = {}
		local gui = p.player.PlayerGui:FindFirstChild("Windows")
		for _, x in if gui then gui:GetDescendants() else {} do
			if x:IsA("TextLabel") and visible(x) then
				table.insert(out, x.Text)
			end
		end
		return out
	end
	local STATIONS = { "vault", "guide", "shop", "travel", "forge" }

	return {
		["every controller file loads"] = function(expect)
			local rt = Harness.server()
			local p = rt:join("dan")
			p.client = { kind = "client", player = p.player, modules = {} }
			rt.clients[p.player] = p.client
			local broken = {}
			for _, c in rt:find("StarterPlayer.StarterPlayerScripts.Client.Controllers"):GetChildren() do
				if c:IsA("ModuleScript") then
					local ok, err = pcall(rt.controller, rt, p, c.Name)
					if not ok then
						table.insert(broken, `{c.Name}: {(tostring(err):gsub("%[Stack Begin%].*", ""))}`)
					end
				end
			end
			expect.equal(#broken, 0, table.concat(broken, "\n"))
		end,
		["init.client starts every controller and runs 30 s, from class choice to combat"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			rt:advance(5)
			Harness.away(p)
			rt:advance(10)
			Harness.dropSeed(p)
			rt:advance(15)
			noWarnings(expect, rt)
		end,
		["death, respawn and level-up on screen"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Ranger")
			rt:call(rt:system("Progression").addXp, p.player, 5000)
			rt:advance(2)
			p:humanoid().Health = 0
			rt:advance(10)
			noWarnings(expect, rt)
		end,
		["a hatch from strand to reveal"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Mage")
			local id = Harness.bankSeed(p, "ef_foxcat")
			Harness.goStrand(p, 1)
			p:act("HomeAction", "attach", `{id}|1`)
			rt:skip(p:data().hatchery.slots["1"].required + 1)
			Harness.crack(p, 1)
			rt:advance(8)
			expect.equal(Harness.count(p:data().creatures), 1)
			noWarnings(expect, rt)
		end,
		["F at every station opens its window, and Close closes it"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Summoner")
			p:data().currency.gold = 5000
			Harness.addCreature(p)
			local silent = {}
			for _, panel in STATIONS do
				Harness.goStation(p, panel)
				rt:advance(0.6)
				local before = #p.player.PlayerGui:GetDescendants()
				rt:press("F")
				rt:advance(0.6)
				if #windowTexts(p) == 0 and #p.player.PlayerGui:GetDescendants() == before then
					table.insert(silent, panel)
				end
				closeWindows(rt, p)
				expect.equal(#windowTexts(p), 0, `{panel}: something stays open after Close`)
			end
			expect.equal(#silent, 0, `nothing opened at: {table.concat(silent, ", ")}`)
			noWarnings(expect, rt)
		end,
		["mashing every key the client uses"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			Harness.addCreature(p)
			for _, key in
				{
					"MouseButton1",
					"MouseButton2",
					"E",
					"F",
					"Q",
					"R",
					"Tab",
					"B",
					"C",
					"I",
					"J",
					"K",
					"L",
					"M",
					"N",
					"O",
					"P",
					"T",
					"G",
					"H",
					"V",
					"X",
					"Z",
					"One",
					"Two",
					"Three",
					"Four",
					"Five",
					"LeftShift",
					"LeftControl",
					"Escape",
					"Return",
					"Space",
					"W",
					"ButtonX",
					"ButtonB",
					"ButtonY",
					"ButtonL1",
					"ButtonR1",
					"DPadUp",
				}
			do
				rt:press(key)
				rt:advance(0.4)
			end
			noWarnings(expect, rt)
		end,
		["clicking every button of every window"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			local clicked, done = 0, {}
			local function clickAll(open)
				for _ = 1, 12 do -- clicks open more buttons
					local new = {}
					for _, b in buttons(p) do
						if not done[b] and b.Name ~= "Close" then
							table.insert(new, b)
						end
					end
					if #new == 0 then
						break
					end
					for _, b in new do
						if b.Parent and visible(b) and clicked < 800 then
							done[b] = true
							clicked += 1
							rt:click(b)
							rt:advance(0.25, 0.05)
							if not p.player.Parent then
								error(`the client's own buttons got the player kicked ({b:GetFullName()})`)
							end
						end
					end
					open()
					rt:advance(0.4)
				end
				closeWindows(rt, p)
			end
			local function stock()
				p:data().currency.gold = 5000
				p:data().inventory.food.GoldenApple = 20
				p:data().inventory.chests.chest_standard = 2
				Harness.addCreature(p)
				Harness.addCreature(p, "ef_foxcat")
				Harness.bankSeed(p)
			end
			for _, panel in STATIONS do
				stock()
				Harness.goStation(p, panel)
				rt:advance(0.6)
				rt:press("F")
				rt:advance(0.6)
				clickAll(function() end)
			end
			clickAll(function() end) -- the buttons that are always on screen
			expect.truthy(clicked > 40, `only {clicked} buttons`)
			noWarnings(expect, rt)
		end,
		["a touch client starts too"] = function(expect)
			local rt = Harness.server()
			rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
				true, false, false
			local p = rt:join("dan")
			rt:startClient(p)
			p:act("ChooseClass", "Warrior")
			rt:advance(5)
			noWarnings(expect, rt)
		end,
		["two clients at once"] = function(expect)
			local rt, p = connected()
			local q = rt:join("eve")
			rt:startClient(q)
			p:act("ChooseClass", "Warrior")
			q:act("ChooseClass", "Summoner")
			p:act("PartyAction", "invite", q.userId)
			q:act("PartyAction", "accept", p.userId)
			rt:advance(5)
			q:leave()
			rt:advance(5)
			noWarnings(expect, rt)
		end,
	}
end
