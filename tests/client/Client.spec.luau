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
			local body = p.player.Character
			p:humanoid().Health = 0
			rt:advance(0.6)
			expect.truthy(rt.workspace:FindFirstChild("RootGrip"), "no roots around the body")
			local screen = p.player.PlayerGui:FindFirstChild("DeathScreen")
			rt:advance(1.75)
			expect.truthy(screen.Enabled, "the screen stays open")
			expect.truthy(screen.Night.BackgroundTransparency < 0.05, "not black before the respawn")
			expect.equal(p.player.Character, body, "back before the screen was black")
			rt:advance(3)
			expect.truthy(p.player.Character ~= body and p:humanoid().Health > 0, "not back at the tree")
			expect.equal(screen.Enabled, false, "the screen stays dark")
			expect.equal(rt.workspace:FindFirstChild("RootGrip"), nil, "the roots stay in the world")
			rt:advance(6)
			noWarnings(expect, rt)
		end,
		["starting over asks first, then goes through the dark to the class choice"] = function(expect)
			local rt, p = connected({ studio = true })
			p:act("ChooseClass", "Ranger")
			rt:advance(4)
			local gui = p.player.PlayerGui
			local function button(name)
				for _, b in buttons(p) do
					if b.Name == name or b.Text == name then
						return b
					end
				end
				return nil
			end
			expect.truthy(not button("Warrior"), "test tools stand open")
			rt:click(button("Test tools"))
			rt:click(button("StartOver"))
			rt:advance(2)
			expect.equal(p:data().player.class, "Ranger", "wiped without asking")
			rt:click(button("Keep it"))
			rt:advance(2)
			expect.equal(p:data().player.class, "Ranger", "wiped after a no")
			rt:click(button("StartOver"))
			local body = p.player.Character
			rt:click(button("Yes"))
			rt:advance(1)
			local screen = gui:FindFirstChild("DeathScreen")
			expect.truthy(screen.Night.BackgroundTransparency < 0.05, "not black")
			expect.equal(p.player.Character, body, "wiped before the screen was black")
			rt:advance(3)
			expect.equal(p:data().player.class, nil, "not wiped")
			expect.equal(screen.Enabled, false, "the screen stays dark")
			expect.truthy(gui:FindFirstChild("ClassPicker"), "no class choice")
			for _, x in gui.TutorialHud:GetDescendants() do
				expect.truthy(not (x:IsA("TextLabel") and visible(x)), "guidance before the class choice")
			end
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
		["a seed on a strand grows, and a click on it opens it"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Mage")
			local sizes = rt:shared("Config.SoulSeeds").PodHeight
			local id = Harness.bankSeed(p, "ef_foxcat")
			Harness.goStrand(p, 1)
			p:act("HomeAction", "attach", `{id}|1`)
			local slot = p:data().hatchery.slots["1"]
			slot.required = 1000
			local function orb()
				return rt:find("Workspace.SoulSeedOrb")
			end
			local function click(part)
				local cam = rt.service("Workspace").CurrentCamera
				cam.CFrame = CFrame.new(part.Position + Vector3.new(0, 0, 9)) -- looks along -Z
				rt.mouse = cam.ViewportSize / 2
				rt:press("MouseButton1")
			end
			rt:advance(2)
			local first = orb().Size.Y
			expect.near(first, sizes.new, 0.25) -- the first seed takes 15 s, 2 have passed
			click(orb())
			expect.equal(#p:events("SeedEvent", "crackstart"), 0, "opened too early")
			slot.progress = 500
			p:act("HomeAction", "release", "none")
			rt:system("Seeds").setEventMultiplier(5) -- sends the timers again
			rt:advance(2)
			expect.near(orb().Size.Y, (sizes.new + sizes.ripe) / 2, 0.15)
			rt:system("Seeds").setEventMultiplier(1)
			slot.progress = 1000
			rt:advance(3)
			expect.near(orb().Size.Y, sizes.ripe, 0.2)
			click(orb())
			expect.equal(#p:events("SeedEvent", "crackstart"), 1, "the click didn't open it")
			noWarnings(expect, rt)
		end,
		["everything in the hub has a title, and your own grove is named as yours"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			rt:advance(4)
			local seen: { [string]: boolean } = {}
			for _, d in rt.workspace:FindFirstChild("HubTitles"):GetDescendants() do
				if d:IsA("TextLabel") then
					seen[d.Text] = true
				end
			end
			for _, name in
				{
					"Mossy Market",
					"Rootfire Forge",
					"Seed Vault",
					"Return Stone",
					"Elder Rowan",
					"Soul Strands",
					"Your Grove",
				}
			do
				expect.truthy(seen[name], `no title "{name}"`)
			end
			noWarnings(expect, rt)
		end,
		["wild creatures wear their level on the colour of their zone"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			Harness.away(p)
			rt:advance(4)
			local Zones = rt:shared("Config.Zones")
			local seen = 0
			for _, m in rt.service("CollectionService"):GetTagged("Creature") do
				local bar = m:FindFirstChild("HpBar")
				if bar then
					seen += 1
					local badge = bar:FindFirstChild("Level")
					expect.truthy(badge, `{m.Name} has no level badge`)
					expect.equal(badge.BackgroundColor3, Zones.List.blue.color)
					expect.equal(
						badge:FindFirstChildOfClass("TextLabel").Text,
						tostring(m:GetAttribute("Level"))
					)
				end
			end
			expect.truthy(seen > 0, "no creature with a bar")
			noWarnings(expect, rt)
		end,
		["what you can use gets an outline near you, and loses it when you leave"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			local function outlined(): { [string]: boolean }
				local out: { [string]: boolean } = {}
				for _, h in rt.workspace:FindFirstChild("InteractableOutlines"):GetChildren() do
					if h.Enabled then
						expect.truthy(h.Adornee, "an outline without a target")
						out[h.Adornee.Name] = true
					end
				end
				return out
			end
			for _, panel in STATIONS do
				Harness.goStation(p, panel)
				rt:advance(1.5)
				local spot = Harness.station(rt, panel)
				local hit = false
				for _, h in rt.workspace:FindFirstChild("InteractableOutlines"):GetChildren() do
					local a = h.Enabled and h.Adornee
					if a and (a == spot or spot:IsDescendantOf(a)) then
						hit = true
					end
				end
				expect.truthy(hit, `{panel} has no outline`)
			end
			p:moveTo(Vector3.new(0, 900, 0))
			rt:advance(3)
			expect.equal(next(outlined()), nil, "outlines stay on far away")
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
		["the Guardian on screen: F at the gate, bar, every warning, victory, back"] = function(expect)
			local rt, p = connected()
			if not rt:shared("Config.Features").Boss then
				Harness.pending("switched off in Config/Features")
			end
			p:act("ChooseClass", "Warrior")
			local gate = rt.service("CollectionService"):GetTagged("BossGate")[1]
			p:moveTo(gate.Position + Vector3.new(-4, 0, 0))
			rt:advance(1)
			rt:press("F")
			rt:advance(6)
			local gui = p.player.PlayerGui
			expect.truthy(gui.BossHud:FindFirstChild("Boss"), "no boss bar")
			expect.equal(p.player:GetAttribute("Realm"), "Arena")
			expect.equal(
				gui.ScreenFade:FindFirstChildOfClass("Frame").BackgroundTransparency,
				1,
				"still dark"
			)
			local model
			for _, m in rt.service("CollectionService"):GetTagged("Creature") do
				model = if m:GetAttribute("Boss") then m else model
			end
			local at = model:GetPivot().Position
			local list = { at + Vector3.new(12, 0, 0), at + Vector3.new(0, 0, 14) }
			local effects = {
				{
					fx = "sector",
					pos = at,
					dir = Vector3.xAxis,
					radius = 24,
					angle = 200,
					seconds = 1,
					left = true,
				},
				{ fx = "ring", pos = at, radius = 16, seconds = 1, heavy = true },
				{ fx = "ring", pos = at, radius = 9, seconds = 2, id = "pod1" },
				{ fx = "podbroken", pos = at, radius = 12 },
				{ fx = "impact", pos = at, radius = 16 },
				{ fx = "impact", pos = at, radius = 9, toxic = true },
				{ fx = "wave", pos = at, radius = 16, speed = 27, width = 5, reach = 146 },
				{
					fx = "lanes",
					pos = at,
					dirs = { Vector3.xAxis, Vector3.zAxis },
					length = 60,
					width = 7,
					seconds = 1,
					erupt = true,
				},
				{
					fx = "lanes",
					pos = at,
					dirs = { Vector3.xAxis },
					length = 50,
					width = 12,
					seconds = 1,
					charge = true,
				},
				{ fx = "cast", seconds = 1, kind = "spores" },
				{ fx = "spores", from = at, points = list, radius = 7, seconds = 1.2, linger = 2 },
				{ fx = "vines", points = list, radius = 7, seconds = 1, thorns = 1.35 },
				{ fx = "podfall", points = list, radius = 5, seconds = 1.5 },
				{ fx = "bossheal", from = list[1] },
				{ fx = "call", pos = at, radius = 73, safe = list, safeRadius = 9, seconds = 2 },
				{ fx = "nova", pos = at, radius = 73, safe = list, safeRadius = 9 },
				{ fx = "crash", pos = at },
				{ fx = "heartbreak" },
				{ fx = "stagger", seconds = 2, why = "heart" },
			}
			local Net = rt:shared("Net.Net")
			for _, ev in effects do
				ev.t, ev.phase, ev.floor, ev.model = "boss", "fx", 0, model
				rt:call(Net.fireClient, "GameEvent", p.player, ev)
				rt:advance(0.1)
				p:humanoid().Health = p:humanoid().MaxHealth
			end
			rt:advance(1)
			local boss = rt:system("Creatures").fromModel(model)
			expect.truthy(boss, "no agent for the boss")
			for _ = 1, 400 do
				if boss.hp <= 0 then
					break
				end
				rt:call(rt:system("Creatures").applyDamage, boss, boss.maxHp / 30, p.player)
				p:humanoid().Health = p:humanoid().MaxHealth
				rt:advance(0.5)
			end
			rt:advance(8)
			local world = rt:find("Workspace")
			rt:advance(rt:shared("Config.Boss").VictoryStaySeconds + 4)
			local left = world:FindFirstChild("BossFx")
			expect.equal(if left then #left:GetChildren() else 0, 0, "effects stay behind")
			expect.equal(gui.BossHud:FindFirstChildOfClass("Frame"), nil, "the boss bar stays")
			expect.equal(p.player:GetAttribute("Realm"), "World")
			noWarnings(expect, rt)
		end,
		["the hidden cave on screen: F in, F at the chest, F out"] = function(expect)
			local rt, p = connected()
			if not rt:shared("Config.Features").Cave then
				Harness.pending("switched off in Config/Features")
			end
			p:act("ChooseClass", "Warrior")
			local function go(tag)
				local inst = rt.service("CollectionService"):GetTagged(tag)[1]
				p.player.Character:PivotTo(CFrame.new(inst:GetPivot().Position + Vector3.new(2, 1, 0)))
				rt:advance(1.2)
				rt:press("F")
			end
			go("CaveEntrance")
			rt:advance(3)
			expect.equal(p.player:GetAttribute("Realm"), "Cave")
			expect.truthy(p:root().Position.Y < -300, "not in the cave")
			go("WorldChest")
			rt:advance(9)
			expect.truthy(p:data().progress.claimedOnce.cave_secret, "the chest stayed shut")
			closeWindows(rt, p)
			go("CaveExit")
			rt:advance(3)
			expect.equal(p.player:GetAttribute("Realm"), "World")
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
		["wild, companion and grove creatures are all animated"] = function(expect)
			local rt, p = connected()
			p:act("ChooseClass", "Warrior")
			local at = p.player.Character.HumanoidRootPart.Position
			local Collection = rt.service("CollectionService")
			for _, tag in { "Creature", "Companion", "PlotCreature" } do
				local make, frame, v = rt.I.create, CFrame.new, Vector3.new
				local m = make("Model")
				local function part(name, parent, size, offset)
					local b = make("Part")
					b.Name, b.Size, b.Anchored = name, size, true
					b.CFrame = frame(at) * offset
					b.Parent = m
					if parent then
						local j = make("Motor6D")
						j.Name = if name == "Body" then "Root" else name
						j.Part0, j.Part1, j.C0 = parent, b, parent.CFrame:ToObjectSpace(b.CFrame)
						j.Parent = parent
						return b, j
					end
					return b
				end
				local root = part("HumanoidRootPart", nil, v(2, 2, 3), frame(6, 2, 0))
				local body, spine = part("Body", root, v(2, 2, 4), frame(6, 2, 0))
				local _, neck = part("Head", body, v(1, 1, 1), frame(6, 3, -2.5))
				m:SetAttribute("Motion", "bear")
				m.Parent = rt.workspace
				Collection:AddTag(m, tag)
				rt:advance(1.5)
				local a, b = spine.Transform, neck.Transform
				rt:advance(0.4)
				expect.truthy(spine.Transform ~= a or neck.Transform ~= b, `{tag} stands stiff`)
				m:Destroy()
			end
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
		["a finger on the attack button aims while it holds"] = function(expect)
			local rt = Harness.server()
			rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
				true, false, false
			local p = rt:join("dan")
			rt:startClient(p)
			p:act("ChooseClass", "Ranger")
			rt:advance(5)
			local input = rt:controller(p, "Input")
			-- stands in for the one in Roblox's camera script
			local action = rt.I.create("InputAction")
			action.Name = "CameraRotationAction"
			action.Parent = rt.service("StarterPlayer")
			local attack = p.player.PlayerGui:FindFirstChild("Hud"):FindFirstChild("Basic")
			local turned = Vector2.zero
			rt:inClient(p, function()
				rt.service("RunService")
					:BindToRenderStep("camera", Enum.RenderPriority.Camera.Value, function(dt)
						turned += (rt.fired.CameraRotationAction or Vector2.zero) * dt
					end)
			end)
			local finger = rt:finger(attack)
			expect.truthy(input.isHeld("Attack"), "the button attacks")
			finger.move(100, 10)
			rt:advance(0.5)
			expect.near(turned.X, 1.3, 0.01, "a drag turns the view, once")
			expect.near(turned.Y, 0.085, 0.01, "and tilts it")
			expect.truthy(input.isHeld("Attack"), "still held after sliding off the button")
			finger.lift()
			expect.equal(input.isHeld("Attack"), false, "lifting lets go")
			noWarnings(expect, rt)
		end,
		["the thumb buttons fit on every phone"] = function(expect)
			local rt = Harness.server()
			rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
				true, false, false
			local cam = rt.service("Workspace").CurrentCamera
			local props = rt.I.data(cam).props
			props.ViewportSize = Vector2.new(750, 390)
			local p = rt:join("dan")
			rt:startClient(p)
			p:act("ChooseClass", "Ranger")
			rt:advance(5)
			local gui = p.player.PlayerGui
			local hud = gui:FindFirstChild("Hud")
			local scale = rt:controller(p, "UiScale")
			local touchGui = rt.I.create("ScreenGui")
			touchGui.Name, touchGui.Parent = "TouchGui", gui
			local jump = rt.I.create("ImageButton")
			jump.Name, jump.Parent = "JumpButton", touchGui
			-- view, size of the jump button, distance of its centre from the right and the bottom edge
			for _, case in
				{
					{ 750, 390, 70, 95, 90 },
					{ 750, 390, 70, 60, 55 }, -- dan's iPhone 14
					{ 750, 390, 70, 38, 38 },
					{ 568, 320, 70, 95, 55 },
					{ 667, 375, 70, 60, 55 },
					{ 832, 440, 70, 45, 90 },
					{ 1180, 820, 120, 80, 130 },
				}
			do
				local w, h, size, right, bottom = table.unpack(case)
				props.ViewportSize = Vector2.new(w, h)
				local view = props.ViewportSize
				jump.Size = UDim2.fromOffset(size, size)
				jump.Position = UDim2.new(1, -right - size / 2, 1, -bottom - size / 2)
				rt:advance(1.5)
				local circles =
					{ { name = "jump", at = jump.AbsolutePosition + jump.AbsoluteSize / 2, r = size / 2 } }
				for _, name in { "Basic", "Signature", "Dash", "Sprint" } do
					local f = hud:FindFirstChild(name)
					-- the harness has no UIScale: from design pixels to the screen by hand
					local k = scale.get()
					local at = view + Vector2.new(f.Position.X.Offset, f.Position.Y.Offset) * k
					local r = f.Size.X.Offset * k / 2
					local where = `{name} at {w}x{h}, jump {right}/{bottom}`
					expect.truthy(at.X + r <= view.X and at.Y + r <= view.Y, where .. " crosses the edge")
					expect.truthy(at.X - r >= 0 and at.Y - r >= 0, where .. " crosses the far edge")
					for _, c in circles do
						expect.truthy((c.at - at).Magnitude >= c.r + r - 0.5, `{where} covers {c.name}`)
					end
					table.insert(circles, { name = name, at = at, r = r })
				end
			end
		end,
		["far trees become one light mesh on touch devices only"] = function(expect)
			for _, touch in { true, false } do
				local rt = Harness.server()
				rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
					touch, not touch, not touch
				local make = rt.I.create
				local function part(name, parent, at, size)
					local p = make("MeshPart")
					p.Name, p.Size, p.CFrame = name, size, CFrame.new(at)
					p.Parent = parent
					return p
				end
				local kinds = make("Folder")
				kinds.Name = "FarTrees"
				local kind = part("Ash", kinds, Vector3.zero, Vector3.new(10, 20, 10))
				kind:SetAttribute("Trunk", Vector3.new(4, 10, 4))
				kind:SetAttribute("Offset", Vector3.new(0, 5, 0))
				kinds.Parent = rt.game:GetService("ReplicatedStorage")
				local ws = rt.game:GetService("Workspace")
				local world = ws:FindFirstChild("World") or make("Folder")
				world.Name, world.Parent = "World", ws
				local area = make("Folder")
				area.Name, area.Parent = "FarTreeTest", world
				local trees = make("Folder")
				trees.Name, trees.Parent = "Trees", area
				local function tree(x)
					local m = make("Model")
					m.Name, m.Parent = "Ash", trees
					-- the trunk comes last, as it may when streaming
					local leaves = part("Leaves", m, Vector3.new(x, 30, 0), Vector3.new(8, 8, 8))
					part("Under", m, Vector3.new(x, 25, 0), Vector3.new(6, 6, 6))
					part("Trunk", m, Vector3.new(x, 10, 0), Vector3.new(8, 20, 8))
					return leaves, m
				end
				local far = tree(900)
				local near, nearModel = tree(100)
				local p = rt:join("dan")
				rt:startClient(p)
				rt:advance(2)
				local home = ws:FindFirstChild("FarTrees")
				if not touch then
					expect.equal(home, nil, "a computer draws every tree as before")
					expect.equal(far.LocalTransparencyModifier, 0)
					continue
				end
				expect.equal(#home:GetChildren(), 1, "one stand-in, for the far tree")
				local stand = home:GetChildren()[1]
				expect.equal(stand.Size, Vector3.new(20, 40, 20), "as big as its tree")
				expect.equal(stand.Position, Vector3.new(900, 20, 0))
				expect.equal(far.LocalTransparencyModifier, 1)
				expect.equal(near.LocalTransparencyModifier, 0)
				near:Destroy()
				rt:advance(2)
				expect.equal(
					#home:GetChildren(),
					2,
					"a tree that lost its leaves to streaming is not left bare"
				)
				nearModel:Destroy()
				tree(100)
				rt:advance(2)
				expect.equal(#home:GetChildren(), 1, "streamed in again: the real tree is back")
				noWarnings(expect, rt)
			end
		end,
		["a boss fight keeps other news back"] = function(expect)
			local rt, p = connected()
			rt:advance(12)
			local quiet, announcer = rt:controller(p, "Quiet"), rt:controller(p, "Announcer")
			local hud = p.player.PlayerGui:FindFirstChild("AnnouncerHud")
			local function show(title, kind)
				rt:inClient(p, function()
					announcer.show({ title = title, text = "", kind = kind, seconds = 2 })
				end)
				rt:advance(0.5)
				return hud:FindFirstChild("TitleCard") ~= nil
			end
			rt:advance(10)
			expect.truthy(show("Before", "event"), "events show outside a fight")
			rt:advance(6)
			quiet.set(true)
			expect.equal(show("During", "event"), false, "an event waits")
			expect.truthy(show("The Guardian", "boss"), "the boss itself speaks")
			rt:advance(6)
			rt:inClient(p, function()
				quiet.set(false)
			end)
			rt:advance(0.5)
			expect.truthy(hud:FindFirstChild("TitleCard") ~= nil, "the event follows after the fight")
			noWarnings(expect, rt)
		end,
		["notices stay in the upper part of the screen"] = function(expect)
			for _, phone in { false, true } do
				local rt = Harness.server()
				if phone then
					rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
						true, false, false
					rt.I.data(rt.service("Workspace").CurrentCamera).props.ViewportSize =
						Vector2.new(750, 390)
				end
				local p = rt:join("dan")
				rt:startClient(p)
				p:act("ChooseClass", "Ranger")
				rt:advance(12)
				rt:inClient(p, function()
					rt:controller(p, "Announcer").show({
						title = "Event",
						text = "",
						kind = "event",
						seconds = 5,
						footer = "+1 XP",
					})
					for i = 1, 4 do
						rt:controller(p, "Menus").toast(`Toast {i}`)
					end
					rt:controller(p, "Fx").feed("xp", "XP", Color3.new(1, 1, 1), 5)
				end)
				rt:advance(1)
				local gui = p.player.PlayerGui
				local card = gui.AnnouncerHud:FindFirstChild("TitleCard")
				local toasts = gui.Menus:FindFirstChild("Toasts")
				local feed = gui.PickupFeed:FindFirstChildOfClass("Frame")
				expect.truthy(card and toasts and feed, "all three show")
				local bottom = card.Position.Y.Offset + card.Size.Y.Offset
				expect.truthy(toasts.Position.Y.Offset >= bottom, "toasts stand under the card")
				expect.truthy(
					feed.Position.Y.Offset < 0,
					"no room for pickup lines above the character: they wait"
				)
				for _, o in { card, toasts, feed } do
					expect.equal(o.Position.Y.Scale, 0, "measured from the top")
				end
				expect.truthy(bottom <= (if phone then 110 else 260), `the card ends at {bottom}`)
				rt:advance(4)
				rt:inClient(p, function()
					rt:controller(p, "Fx").feed("xp", "XP", Color3.new(1, 1, 1), 5)
				end)
				rt:advance(3)
				expect.truthy(feed.Position.Y.Offset > 0, "then there is room")
				noWarnings(expect, rt)
			end
		end,
		["on a phone every button in a window suits a thumb"] = function(expect)
			local rt = Harness.server()
			rt.inputFlags.TouchEnabled, rt.inputFlags.KeyboardEnabled, rt.inputFlags.MouseEnabled =
				true, false, false
			rt.I.data(rt.service("Workspace").CurrentCamera).props.ViewportSize = Vector2.new(750, 390)
			local p = rt:join("dan")
			rt:startClient(p)
			p:act("ChooseClass", "Ranger")
			rt:advance(5)
			local function onScreen(o, root)
				while o ~= root do
					if o:IsA("GuiObject") and not o.Visible then
						return false
					end
					o = o.Parent
				end
				return true
			end
			local seen = 0
			for name, open in
				{
					Inventory = "toggle",
					Settings = "toggle",
					PartyUi = "toggle",
					MapUi = "toggle",
					QuestLog = "toggle",
					Shop = "open",
					ForgeUi = "open",
					PlotUi = "open",
				}
			do
				rt:inClient(p, function()
					rt:controller(p, name)[open]()
				end)
				rt:advance(0.5)
				local windows = p.player.PlayerGui:FindFirstChild("Windows")
				for _, b in windows:GetDescendants() do
					if b:IsA("TextButton") and b:FindFirstChild("Caption") and onScreen(b, windows) then
						seen += 1
						local h = b.Size.Y.Offset
						expect.truthy(h >= 50, `{name}: "{b.Text}" is only {h} high`)
					end
				end
			end
			expect.truthy(seen > 25, `only {seen} buttons seen`)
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
