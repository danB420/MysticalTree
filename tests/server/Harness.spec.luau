--!nonstrict
-- The harness itself: a mock that accepts everything would make every other spec worthless.

return function(Harness)
	-- runs code as a server module and returns ok, error
	local function run(rt, source)
		local m = rt.I.create("ModuleScript", "Probe")
		rt.I.data(m).source = "probe"
		rt.options.sources = { probe = source }
		return pcall(rt.require, rt, m)
	end
	local function fails(expect, source, pattern)
		local ok, err = run(Harness.runtime({ world = false }), source)
		expect.equal(ok, false, `accepted: {source}`)
		expect.truthy(tostring(err):find(pattern, 1, true), `wrong message for {source}: {err}`)
	end

	return {
		["unknown services, members, properties and globals are errors"] = function(expect)
			fails(expect, 'return game:GetService("NopeService")', "not a valid Service name")
			fails(expect, "return workspace.Nope", "Nope is not a valid member of Workspace")
			fails(expect, "return workspace:GetNope()", "GetNope is not a valid member")
			fails(
				expect,
				'local p = Instance.new("Part") p.Colour = 1 return p',
				"Colour is not a valid member of Part"
			)
			fails(
				expect,
				'local p = Instance.new("Part") p.Color = 1 return p',
				"Color3 expected, got number"
			)
			fails(expect, 'local p = Instance.new("Part") p.Material = Enum.Material.Mud2 return p', "Mud2")
			fails(expect, 'return Instance.new("Players")', "Unable to create")
			fails(expect, "return undefinedGlobal", "unknown global 'undefinedGlobal'")
			fails(expect, 'return game:GetService("Players"):BanAsync({})', "without a mock")
			fails(
				expect,
				'Instance.new("Part"):SetAttribute("x", {}) return 1',
				"not a supported attribute type"
			)
			fails(
				expect,
				'return game:GetService("TweenService"):Create(Instance.new("Frame"), TweenInfo.new(1), { Sise = 1 })',
				"Sise"
			)
		end,
		["errors in threads and handlers are caught, with the place"] = function(expect)
			local rt = Harness.runtime({ world = false })
			rt:allow("boom")
			run(
				rt,
				'task.delay(1, function() error("boom 1") end) workspace.ChildAdded:Connect(function() error("boom 2") end) return 1'
			)
			expect.equal(#rt:logged("error"), 0)
			rt.I.new("Folder", rt.workspace)
			rt:advance(2)
			expect.equal(#rt:logged("error", "boom 1"), 1)
			expect.equal(#rt:logged("error", "boom 2"), 1)
			expect.truthy(rt:logged("error", "boom 1")[1]:find("probe:1", 1, true), "no line number")
		end,
		["time only moves when a spec says so"] = function(expect)
			local rt = Harness.runtime({ world = false })
			local _, r = run(
				rt,
				"local r = {} task.spawn(function() local a, b, c = os.clock(), os.time(), workspace:GetServerTimeNow() "
					.. "r.waited = task.wait(5) r.clock, r.time, r.server = os.clock() - a, os.time() - b, workspace:GetServerTimeNow() - c end) return r"
			)
			rt:advance(4.9)
			expect.equal(r.waited, nil)
			rt:advance(0.2)
			expect.near(r.waited, 5, 0.05)
			expect.near(r.clock, 5, 0.05)
			expect.near(r.time, 5, 1)
			expect.near(r.server, 5, 0.05)
		end,
		["tags, attributes, clones and destroying behave"] = function(expect)
			local rt = Harness.runtime({ world = false })
			local CS = rt.service("CollectionService")
			local seen = 0
			CS:GetInstanceAddedSignal("T"):Connect(function()
				seen += 1
			end)
			local m = rt.I.new("Model")
			local part = rt.I.new("Part", m)
			m.PrimaryPart = part
			part:AddTag("T")
			expect.equal(#CS:GetTagged("T"), 0, "tagged outside the game")
			m.Parent = rt.workspace
			rt:advance(0.1)
			expect.equal(#CS:GetTagged("T"), 1)
			expect.equal(seen, 1)
			local copy = m:Clone()
			expect.equal(copy.PrimaryPart, copy.Part, "clone points at the original's part")
			m:Destroy()
			expect.equal(#CS:GetTagged("T"), 0)
			expect.equal(
				pcall(function()
					m.Parent = rt.workspace
				end),
				false,
				"a destroyed instance was parented"
			)
		end,
		["data that a remote or a DataStore would mangle is reported"] = function(expect)
			local rt = Harness.server()
			rt:allow("array with holes")
			rt:allow("mixed")
			rt:allow("unsaveable")
			local p = rt:join("dan")
			local remote = rt:find("ReplicatedStorage.Remotes.GameEvent")
			remote:FireClient(p.player, { list = { [1] = 1, [3] = 3 } })
			-- selene: allow(mixed_table)
			remote:FireClient(p.player, { 1, 2, x = 3 })
			expect.equal(#rt:logged("harness"), 2)
			p:data().progress.stats.bad = 0 / 0
			p:leave()
			expect.equal(#rt:logged("error", "progress.stats.bad"), 1)
		end,
	}
end
