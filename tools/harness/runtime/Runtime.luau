--!nolint
-- A fake Roblox server (and optional clients) that runs the real src/ tree headless. See tools/harness/README.md.
--
--   local rt = Runtime.new({ studio = false })
--   rt:boot()                       -- loads src/server/init.server.luau
--   local p = rt:join("dan")        -- fake player with a character and a loaded profile
--   p:fire("HomeAction", "bank")    -- a client's RemoteEvent
--   rt:advance(5)                   -- five virtual seconds
--   rt:system("Wallet").get(p.player, "gold")

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Api = require("./Api")
local Instances = require("./Instances")
local Methods = require("./Methods")
local ProfileStore = require("./ProfileStore")
local Scheduler = require("./Scheduler")
local Types = require("./Types")
local Fixtures = require("./Fixtures")

local TYPE = Api.TYPE
local V3, CF = roblox.Vector3, roblox.CFrame
local nativeTypeof = typeof

local Runtime = {}
Runtime.__index = Runtime

local function typeofAny(v)
	if type(v) == "table" then
		return rawget(v, TYPE) or "table"
	end
	return nativeTypeof(v)
end

-- fs calls yield to lune's own scheduler, which game threads must never do: files are read while mounting.
local sourceCache = {}
local bytecodeCache = {}

-- Files -> instances (the rules Rojo uses) -----------------------------------------------------------------

local function exists(path)
	return fs.isFile(path) or fs.isDir(path)
end

local function scriptClass(file)
	if file:match("%.server%.luau?$") then
		return "Script", (file:gsub("%.server%.luau?$", ""))
	elseif file:match("%.client%.luau?$") then
		return "LocalScript", (file:gsub("%.client%.luau?$", ""))
	elseif file:match("%.luau?$") then
		return "ModuleScript", (file:gsub("%.luau?$", ""))
	end
	return nil
end

function Runtime:_mount(path, name)
	local I = self.I
	local function script(class, scriptName, file)
		local s = I.create(class, scriptName)
		I.data(s).source = file
		if not sourceCache[file] then
			sourceCache[file] = fs.readFile(file)
		end
		return s
	end
	if fs.isFile(path) then
		local file = path:match("[^/]+$")
		local class, base = scriptClass(file)
		if class then
			return script(class, name or base, path)
		elseif file:match("%.json$") and not file:match("%.meta%.json$") and not file:match("%.model%.json$") then
			return script("ModuleScript", name or file:gsub("%.json$", ""), path)
		end
		return nil
	end
	if not fs.isDir(path) then
		return nil
	end
	local folderName = name or path:match("[^/]+$")
	local entries = fs.readDir(path)
	table.sort(entries)
	local me
	for _, e in entries do
		if e:match("^init%.") then
			local class = scriptClass(e)
			if class then
				me = script(class, folderName, `{path}/{e}`)
			end
		end
	end
	me = me or I.create("Folder", folderName)
	for _, e in entries do
		if not e:match("^init%.") then
			local child = self:_mount(`{path}/{e}`)
			if child then
				I.setParent(child, me)
			end
		end
	end
	return me
end

function Runtime:_mountProject()
	local project = serde.decode("json", fs.readFile("default.project.json"))
	local function build(node, parent)
		for key, child in node do
			if key:sub(1, 1) ~= "$" and type(child) == "table" then
				local inst
				if child["$path"] then
					if exists(child["$path"]) then
						inst = self:_mount(child["$path"], key)
					else
						inst = self.I.create("Folder", key)
					end
					self.I.setParent(inst, parent)
				elseif parent == self.game then
					inst = self.service(key)
				else
					inst = self.I.findFirstChild(parent, key)
						or self.I.create(child["$className"] or (if Api.getClass(key) then key else "Folder"), key)
					self.I.setParent(inst, parent)
				end
				build(child, inst)
			end
		end
	end
	build(project.tree, self.game)
end

-- Module environment -----------------------------------------------------------------------------------------

function Runtime:_makeEnv(script)
	local rt = self
	local sched = self.sched
	local env = table.clone(self.baseEnv)
	env.script = script
	env.require = function(target)
		return rt:_require(target)
	end
	return setmetatable(env, {
		__index = function(_, k)
			error(`unknown global '{k}' ({self.I.fullName(script)})`, 2)
		end,
	})
end

function Runtime:_buildBaseEnv()
	local rt, sched = self, self.sched
	local env = {}
	for _, k in {
		"assert", "error", "getmetatable", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawlen",
		"rawset", "select", "setmetatable", "tonumber", "tostring", "unpack", "xpcall", "newproxy", "gcinfo",
		"bit32", "buffer", "coroutine", "debug", "math", "string", "table", "utf8", "vector",
	} do
		env[k] = getfenv()[k]
	end
	env.typeof = typeofAny
	env.type = function(v)
		if type(v) == "table" and rawget(v, TYPE) then
			return "userdata"
		end
		local t = nativeTypeof(v)
		return if t == "Vector3" then "vector" else type(v)
	end
	env.getmetatable = function(v)
		return getmetatable(v)
	end
	env.print = function(...)
		rt:_log("print", ...)
	end
	env.warn = function(...)
		rt:_log("warn", ...)
	end
	env.task = sched.task
	env.wait = function()
		error("wait() is deprecated: use task.wait()", 2)
	end
	env.spawn = function()
		error("spawn() is deprecated: use task.spawn()", 2)
	end
	env.delay = function()
		error("delay() is deprecated: use task.delay()", 2)
	end
	env.tick = sched.time
	env.time = function()
		return sched.clock - 1000
	end
	env.elapsedTime = env.time
	env.os = table.freeze({
		clock = function()
			return sched.clock
		end,
		time = function(t)
			return if t then os.time(t) else math.floor(sched.time())
		end,
		date = function(format, t)
			return os.date(format, t or math.floor(sched.time()))
		end,
		difftime = function(a, b)
			return a - b
		end,
	})
	local newDateTime = Types.record("DateTime", { UnixTimestamp = true, UnixTimestampMillis = true }, true, {
		ToUniversalTime = function(self)
			local d = os.date("!*t", self.UnixTimestamp)
			return { Year = d.year, Month = d.month, Day = d.day, Hour = d.hour, Minute = d.min, Second = d.sec, Millisecond = 0 }
		end,
		ToIsoDate = function(self)
			return os.date("!%Y-%m-%dT%H:%M:%SZ", self.UnixTimestamp)
		end,
	})
	local function dateTime(t)
		return newDateTime({ UnixTimestamp = math.floor(t), UnixTimestampMillis = math.floor(t * 1000) })
	end
	env.DateTime = {
		now = function()
			return dateTime(sched.time())
		end,
		fromUnixTimestamp = dateTime,
		fromUnixTimestampMillis = function(ms)
			return dateTime(ms / 1000)
		end,
	}
	env.Instance = table.freeze({ new = self.I.new })
	env.Enum = Api.Enum
	env.Random = Types.newRandom(function()
		return rt.rng:NextInteger(1, 2 ^ 31)
	end)
	env.TweenInfo = Types.TweenInfo
	env.RaycastParams = Types.RaycastParams
	env.OverlapParams = Types.OverlapParams
	env.PathWaypoint = Types.PathWaypoint
	env.Font = Types.Font
	env.Vector3 = Types.Vector3
	env.CFrame = Types.CFrame
	for _, k in {
		"Color3", "Vector2", "Vector2int16", "Vector3int16", "UDim", "UDim2", "BrickColor", "ColorSequence",
		"ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Rect", "Region3",
		"Region3int16", "Ray", "PhysicalProperties", "Faces", "Axes", "Content",
	} do
		env[k] = (roblox :: any)[k]
	end
	local userSettings, gameSettings
	env.UserSettings = function()
		if sched.ctx and sched.ctx.kind ~= "client" then
			error("UserSettings() is for the client", 2)
		end
		if not userSettings then
			userSettings = self.I.create("UserSettings")
			gameSettings = self.I.create("UserGameSettings")
			self.gameSettings = gameSettings
		end
		return userSettings
	end
	env.game = self.game
	env.workspace = self.workspace
	env.Game = self.game
	env.Workspace = self.workspace
	env._G = {}
	env.shared = {}
	env._VERSION = "Luau"
	self.baseEnv = env
end

function Runtime:_compile(file)
	if self.options.sources and self.options.sources[file] then
		return self.options.sources[file] -- replaced by a test
	end
	local code = bytecodeCache[file]
	if not code then
		local text = sourceCache[file]
		if file:match("%.json$") then
			code = { json = serde.decode("json", text) }
		else
			local ok, result = pcall(luau.compile, text, { debugLevel = 2, optimizationLevel = 1 })
			if not ok then
				error(`{file}: {tostring(result):gsub("\n.*", "")}`, 0)
			end
			code = result
		end
		bytecodeCache[file] = code
	end
	return code
end

function Runtime:_run(script)
	local file = self.I.data(script).source
	local code = self:_compile(file)
	if type(code) == "table" then
		return code.json
	end
	local fn = luau.load(code, { debugName = "=" .. file, codegenEnabled = false })
	setfenv(fn, self:_makeEnv(script)) -- (lune's own `environment` option drops the metatable)
	return fn()
end

local LOADING = {}

function Runtime:_require(target)
	if typeofAny(target) ~= "Instance" or not target:IsA("ModuleScript") then
		error(`Attempted to call require with invalid argument(s): {typeofAny(target)} {tostring(target)}`, 3)
	end
	local ctx = self.sched.ctx
	local cached = ctx.modules[target]
	if cached == LOADING then
		error(`Requested module was required recursively: {self.I.fullName(target)}`, 3)
	elseif cached then
		if cached.err then
			error(`Requested module experienced an error while loading: {self.I.fullName(target)}`, 3)
		end
		return cached.value
	end
	local override = self.overrides[self.I.data(target).source]
	if override then
		ctx.modules[target] = { value = override }
		return override
	end
	ctx.modules[target] = LOADING
	local r = table.pack(pcall(self._run, self, target))
	if not r[1] then
		ctx.modules[target] = { err = r[2] }
		error(`{self.I.fullName(target)}: {tostring(r[2])}`, 0)
	end
	if r.n ~= 2 then
		ctx.modules[target] = { err = "return count" }
		error(`Module code did not return exactly one value: {self.I.fullName(target)}`, 0)
	end
	ctx.modules[target] = { value = r[2] }
	return r[2]
end

-- Log ----------------------------------------------------------------------------------------------------------

function Runtime:_log(kind, ...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	local ctx = self.sched.ctx
	local entry = { kind = kind, text = table.concat(parts, " "), side = if ctx then ctx.kind else "server", at = self.sched.clock }
	table.insert(self.log, entry)
	if self.options.echo then
		print(`    [{entry.side} {kind}] {entry.text}`)
	end
end

-- Everything of a kind ("error", "warn", "harness", "print"), as text.
function Runtime:logged(kind, pattern)
	local out = {}
	for _, e in self.log do
		if e.kind == kind and (not pattern or e.text:find(pattern)) then
			table.insert(out, e.text)
		end
	end
	return out
end

-- Creation -------------------------------------------------------------------------------------------------------

-- options: studio (IsStudio), placeId, seed, storage (saved profiles of an earlier Runtime), immediateSignals,
-- echo (print the game's output), world = false (no fixtures)
function Runtime.new(options)
	local self = setmetatable({}, Runtime)
	self.options = options or {}
	self.options.seed = self.options.seed or tonumber(process.env.HARNESS_SEED)
	self.typeof = typeofAny
	self.log = {}
	self.sent = {} -- server -> client events: { remote, player, args, at }
	self.clientSent = {} -- client -> server events
	self.players = {}
	self.clients = {}
	self.kicks = {}
	self.closing = {}
	self.storage = self.options.storage or {}
	self.sessions = {}
	self.nextUserId = 1001
	self.services = {}
	self.rng = Types.newRandom(function()
		return 1
	end).new(self.options.seed or 20261223)
	math.randomseed(self.options.seed or 20261223)
	function self.warn(text)
		self:_log("warn", text)
	end
	function self.harnessWarn(text)
		self:_log("harness", text)
	end
	function self.onError(err, co, _ctx)
		local text = tostring(err)
		if co then
			text ..= "\n" .. debug.traceback(co)
		end
		self:_log("error", text)
	end
	self.sched = Scheduler.new(self)
	if self.options.unix then
		self.sched.shiftUnix(self.options.unix - self.sched.time())
	end
	self.I = Instances.new(self)
	Methods.install(self)
	self.game = self.I.create("DataModel", "Game")
	self.I.root = self.game
	function self.service(name)
		local s = self.services[name]
		if s then
			return s
		end
		local c = type(name) == "string" and Api.getClass(name)
		if not c or not c.service then
			error(`'{tostring(name)}' is not a valid Service name`, 0)
		end
		s = self.I.create(name)
		self.services[name] = s
		self.I.setParent(s, self.game)
		return s
	end
	self.workspace = self.service("Workspace")
	self.terrain = self.I.create("Terrain")
	self.I.setParent(self.terrain, self.workspace)
	local camera = self.I.create("Camera")
	self.I.data(camera).props.ViewportSize = roblox.Vector2.new(1422, 800)
	camera.CFrame = CF.new(0, 12, 20)
	self.I.setParent(camera, self.workspace)
	self.I.data(self.workspace).props.CurrentCamera = camera
	for _, s in { "Players", "Lighting", "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPlayer", "SoundService", "RunService" } do
		self.service(s)
	end
	for _, s in { "StarterPlayerScripts", "StarterCharacterScripts" } do
		self.I.setParent(self.I.create(s), self.service("StarterPlayer"))
	end
	self.server = { kind = "server", modules = {} }
	self.sched.ctx = self.server
	self.overrides = { ["src/server/Vendor/ProfileStore.luau"] = ProfileStore.new(self) }
	self:_mountProject()
	self:_buildBaseEnv()
	function self.removePlayer(player)
		self:_remove(player)
	end
	function self.loadCharacter(player)
		self:_loadCharacter(player)
	end
	if self.options.world ~= false then
		Fixtures.world(self)
	end
	return self
end

-- Time -------------------------------------------------------------------------------------------------------------

function Runtime:step(dt)
	local sched = self.sched
	sched.clock += dt
	sched.flush()
	local run = self.service("RunService")
	local signals = self.I.data(run).signals
	local function now(name, ...)
		if signals[name] then
			sched.fireNow(signals[name], ...)
			sched.flush()
		end
	end
	for _, b in table.clone(self.renderSteps) do
		sched.withCtx(b.ctx, function()
			sched.task.spawn(b.fn, dt)
		end)
	end
	now("PreRender", dt)
	now("RenderStepped", dt)
	now("PreAnimation", dt)
	now("Stepped", sched.clock - 1000, dt)
	now("PreSimulation", dt)
	self.physics(dt)
	sched.flush()
	now("PostSimulation", dt)
	now("Heartbeat", dt)
	sched.runDue()
	sched.flush()
end

-- Plays `seconds` of game time in steps of dt (default 1/30).
function Runtime:advance(seconds, dt)
	dt = dt or 1 / 30
	local left = seconds
	while left > 1e-6 do
		local d = math.min(dt, left)
		self:step(d)
		left -= d
	end
end

-- Jumps the clocks (hatching, offline income) without simulating the time in between.
function Runtime:skip(seconds)
	self.sched.clock += seconds
	self:advance(1.2)
end

-- Boot and modules ---------------------------------------------------------------------------------------------------

function Runtime:find(path)
	local x = self.game
	for _, name in string.split(path, ".") do
		x = if x == self.game then self.service(name) else self.I.findFirstChild(x, name)
		if not x then
			return nil
		end
	end
	return x
end

-- Runs fn as a game thread and returns its results; it may yield (time advances up to `limit` seconds).
function Runtime:call(fn, ...)
	local args = table.pack(...)
	local result
	self.sched.withCtx(self.server, function()
		self.sched.task.spawn(function()
			result = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
		end)
	end)
	self.sched.flush()
	local waited = 0
	while not result do
		self:step(1 / 30)
		waited += 1 / 30
		if waited > 60 then
			error("Runtime:call: still yielding after 60 s", 2)
		end
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

function Runtime:hasFile(path)
	return exists(path)
end

function Runtime:require(path)
	local m = if type(path) == "string" then self:find(path) else path
	if not m then
		error(`no module at {path}`, 2)
	end
	return self:call(function()
		return self:_require(m)
	end)
end

function Runtime:shared(path)
	return self:require("ReplicatedStorage.Shared." .. path)
end

function Runtime:hasSystem(name)
	return self:find("ServerScriptService.Server.Systems." .. name) ~= nil
end

function Runtime:system(name)
	return self:require("ServerScriptService.Server.Systems." .. name)
end

-- Runs init.server.luau. Errors are thrown.
function Runtime:boot()
	local script = self:find("ServerScriptService.Server")
	self:call(function()
		self:_run(script)
	end)
	self.booted = true
	self:advance(0.5)
	return self
end

-- Same steps as init.server.luau, but a system that fails to load or init is left out instead of stopping the
-- boot, so one broken file doesn't fail every spec. rt.bootErrors[name] says why. (tests/server/Boot.spec.luau
-- runs the real entry point.)
function Runtime:bootSystems()
	self.bootErrors = {}
	local folder = self:find("ServerScriptService.Server.Systems")
	local loaded = {}
	self:call(function()
		for _, child in folder:GetChildren() do
			if child:IsA("ModuleScript") then
				local ok, result = pcall(self._require, self, child)
				if ok then
					loaded[child.Name] = result
				else
					self.bootErrors[child.Name] = tostring(result)
				end
			end
		end
		for name, system in loaded do
			if system.init then
				local ok, err = pcall(system.init)
				if not ok then
					self.bootErrors[name] = "init: " .. tostring(err)
					loaded[name] = nil
				end
			end
		end
		for _, system in loaded do
			if system.start then
				self.sched.task.spawn(system.start)
			end
		end
	end)
	self.booted = true
	self:advance(0.5)
	return self
end

-- Players -----------------------------------------------------------------------------------------------------------------

function Runtime:_loadCharacter(player)
	local I = self.I
	if I.data(player).parent == nil then
		error("LoadCharacterAsync: player has left", 0)
	end
	local old = player.Character
	if old then
		I.fire(player, "CharacterRemoving", old)
		I.rawSet(player, "Character", nil)
		old:Destroy()
	end
	local char = Fixtures.character(self, player.Name)
	char:PivotTo(CF.new(self.spawnAt or V3.new(0, 3, 0)))
	I.rawSet(player, "Character", char)
	I.setParent(char, self.workspace)
	self.sched.fire(I.signal(player, "CharacterAdded"), char)
	self.sched.fire(I.signal(player, "CharacterAppearanceLoaded"), char)
end

function Runtime:_remove(player)
	local i = table.find(self.players, player)
	if not i then
		return
	end
	local I = self.I
	self.sched.fire(I.signal(self.service("Players"), "PlayerRemoving"), player)
	self.sched.flush()
	i = table.find(self.players, player)
	if i then
		table.remove(self.players, i)
	end
	local char = player.Character
	if char then
		I.fire(player, "CharacterRemoving", char)
		char:Destroy()
	end
	local ctx = self.clients[player]
	if ctx then
		ctx.dead = true
		for j = #self.renderSteps, 1, -1 do
			if self.renderSteps[j].ctx == ctx then
				table.remove(self.renderSteps, j)
			end
		end
	end
	self.clients[player] = nil
	player:Destroy()
end

local Fake = {}
Fake.__index = Fake

-- A player joins; returns once the profile and character are there (unless wait == false).
function Runtime:join(name, userId, wait)
	local I = self.I
	local player = I.create("Player", name or "Player")
	local d = I.data(player)
	userId = userId or self.nextUserId
	self.nextUserId = math.max(self.nextUserId, userId) + 1
	d.props.UserId = userId
	d.props.DisplayName = name or "Player"
	d.props.Presence = Api.Enum.PlayerPresence.Connected
	d.props.AccountAge = 100
	for _, c in { "PlayerGui", "Backpack", "PlayerScripts" } do
		I.setParent(I.create(c), player)
	end
	table.insert(self.players, player)
	I.setParent(player, self.service("Players"))
	self.sched.fire(I.signal(self.service("Players"), "PlayerAdded"), player)
	self.sched.flush()
	local fake = setmetatable({ rt = self, player = player, name = player.Name, userId = userId }, Fake)
	if wait ~= false then
		for _ = 1, 100 do
			if player.Character then
				break
			end
			self:advance(0.1)
		end
		self:advance(0.3)
	end
	return fake
end

-- A RemoteEvent from this player's client, raw: nothing is checked or reported. Handlers have run on return.
function Fake:fire(remote, ...)
	local rt = self.rt
	local folder = rt:find("ReplicatedStorage.Remotes")
	local r = folder and rt.I.findFirstChild(folder, remote)
	if not r then
		error(`no remote named {remote}`, 2)
	end
	local args = rt.wireAll(r, "to server", table.pack(...), nil)
	rt.sched.withCtx(rt.server, function()
		rt.sched.fire(rt.I.signal(r, "OnServerEvent"), self.player, table.unpack(args, 1, args.n))
		rt.sched.flush()
	end)
end

-- fire, then enough time for a few steps and for the rate limiter to refill.
function Fake:act(remote, ...)
	self:fire(remote, ...)
	self.rt:advance(0.25)
end

function Fake:root()
	local c = self.player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

function Fake:humanoid()
	local c = self.player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

function Fake:moveTo(pos)
	self.player.Character:PivotTo(CF.new(V3.new(pos.X, math.max(pos.Y, 3), pos.Z)))
end

function Fake:data()
	return self.rt:system("PlayerData").get(self.player)
end

function Fake:leave()
	self.rt:_remove(self.player)
	self.rt:advance(0.5)
end

-- Events this player's client got: list of argument 1 (or everything with full = true).
function Fake:events(remote, t)
	local out = {}
	for _, e in self.rt.sent do
		if e.player == self.player and e.remote == remote then
			local a = e.args[1]
			if t == nil or (type(a) == "table" and a.t == t) then
				table.insert(out, a)
			end
		end
	end
	return out
end

function Fake:last(remote, t)
	local list = self:events(remote, t)
	return list[#list]
end

-- A snapshot made after this call (Sync may hold pushes back for a moment, so an earlier push is let through first).
function Fake:snapshot()
	local rt = self.rt
	rt:advance(0.4)
	local before = #self:events("StateSnapshot")
	rt:system("Sync").push(self.player)
	for _ = 1, 20 do
		rt:advance(0.05)
		if #self:events("StateSnapshot") > before then
			break
		end
	end
	return self:last("StateSnapshot")
end

function Runtime:forgetEvents()
	table.clear(self.sent)
end

-- Clients -----------------------------------------------------------------------------------------------------------------

-- Runs init.client.luau for a joined player. Errors are thrown.
function Runtime:startClient(fake)
	local ctx = { kind = "client", player = fake.player, modules = {} }
	self.clients[fake.player] = ctx
	fake.client = ctx
	local script = self:find("StarterPlayer.StarterPlayerScripts.Client")
	self:inClient(fake, function()
		self:_run(script)
	end)
	return ctx
end

-- Runs fn on the client, as a thread that may yield.
function Runtime:inClient(fake, fn)
	local result
	self.sched.withCtx(fake.client, function()
		self.sched.task.spawn(function()
			result = table.pack(pcall(fn))
		end)
	end)
	self.sched.flush()
	local waited = 0
	while not result do
		self:step(1 / 30)
		waited += 1 / 30
		if waited > 60 then
			error("client still yielding after 60 s", 2)
		end
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

function Runtime:controller(fake, name)
	return self:inClient(fake, function()
		return self:_require(self:find("StarterPlayer.StarterPlayerScripts.Client.Controllers." .. name))
	end)
end

-- Keyboard / mouse for the client.
function Runtime:key(keyName, down)
	local E = Api.Enum
	local io = self.I.create("InputObject")
	local p = self.I.data(io).props
	local mouse = keyName:match("^MouseButton")
	p.KeyCode = if mouse then E.KeyCode.Unknown else E.KeyCode[keyName]
	p.UserInputType = if mouse then E.UserInputType[keyName] else E.UserInputType.Keyboard
	p.UserInputState = if down then E.UserInputState.Begin else E.UserInputState.End
	p.Position = V3.new(self.mouse.X, self.mouse.Y, 0)
	self.keysDown[if mouse then p.UserInputType else p.KeyCode] = if down then true else nil
	local uis = self.service("UserInputService")
	self.sched.fire(self.I.signal(uis, if down then "InputBegan" else "InputEnded"), io, false)
	self.sched.flush()
end

-- A finger that comes down on a button: move(x, y) slides it, lift() takes it away.
function Runtime:finger(button)
	local E = Api.Enum
	local io = self.I.create("InputObject")
	local p = self.I.data(io).props
	p.KeyCode, p.UserInputType, p.UserInputState = E.KeyCode.Unknown, E.UserInputType.Touch, E.UserInputState.Begin
	p.Position = V3.new(600, 300, 0)
	local uis = self.service("UserInputService")
	self.sched.fire(self.I.signal(button, "InputBegan"), io)
	self.sched.fire(self.I.signal(uis, "InputBegan"), io, true)
	self.sched.flush()
	local finger = {}
	finger.move = function(x, y)
		p.UserInputState = E.UserInputState.Change
		p.Position += V3.new(x, y, 0)
		self.sched.fire(self.I.signal(uis, "InputChanged"), io, true)
		self.sched.flush()
	end
	finger.lift = function()
		p.UserInputState = E.UserInputState.End
		self.sched.fire(self.I.signal(uis, "InputEnded"), io, true)
		self.sched.flush()
	end
	return finger
end

function Runtime:press(keyName)
	self:key(keyName, true)
	self:advance(0.1)
	self:key(keyName, false)
	self:advance(0.1)
end

-- Activates a GuiButton (Activated and MouseButton1Click).
function Runtime:click(button)
	local I = self.I
	I.fire(button, "MouseButton1Down", 0, 0)
	I.fire(button, "MouseButton1Up", 0, 0)
	local io = I.create("InputObject")
	I.data(io).props.UserInputType = Api.Enum.UserInputType.MouseButton1
	I.fire(button, "Activated", io, 1)
	I.fire(button, "MouseButton1Click")
	self.sched.flush()
end

return Runtime
