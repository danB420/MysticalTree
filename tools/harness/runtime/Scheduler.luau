--!nolint
-- Virtual clock, task library and RBXScriptSignals. Nothing here sleeps: time only moves when a test says so.
-- Every thread belongs to a context (the server, or one client); new threads inherit it.

local Api = require("./Api")
local TYPE = Api.TYPE

local Scheduler = {}

local FLUSH_LIMIT = 200000

function Scheduler.new(rt)
	local s = {
		clock = 1000, -- os.clock(): a server that has been up for a while
		unix = 1766480000, -- os.time() at clock == 1000
		ctx = nil,
		immediate = rt.options.immediateSignals == true,
	}
	local unixBase = s.unix - s.clock
	local ctxOf = setmetatable({}, { __mode = "k" })
	local cancelled = setmetatable({}, { __mode = "k" })
	local ready, readyHead, readyTail = {}, 1, 0
	local heap, seq = {}, 0

	function s.time()
		return unixBase + s.clock
	end
	-- moves the wall clock without the uptime clock (a rejoin on another server, for example)
	function s.shiftUnix(seconds)
		unixBase += seconds
	end

	local function resume(co, ...)
		if cancelled[co] or coroutine.status(co) == "dead" then
			return
		end
		local prev = s.ctx
		local ctx = ctxOf[co] or prev
		if ctx and ctx.dead then
			return -- that client has disconnected
		end
		s.ctx = ctx
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			rt.onError(err, co, s.ctx)
		end
		s.ctx = prev
	end
	s.resume = resume

	local function toThread(f)
		if type(f) == "thread" then
			return f
		elseif type(f) == "function" then
			return coroutine.create(f)
		end
		error(`invalid argument #1 (function or thread expected, got {rt.typeof(f)})`, 3)
	end

	-- heap by (time, seq)
	local function less(a, b)
		return a.t < b.t or (a.t == b.t and a.seq < b.seq)
	end
	local function push(e)
		local i = #heap + 1
		heap[i] = e
		while i > 1 do
			local p = i // 2
			if not less(heap[i], heap[p]) then
				break
			end
			heap[i], heap[p] = heap[p], heap[i]
			i = p
		end
	end
	local function pop()
		local top = heap[1]
		local n = #heap
		heap[1] = heap[n]
		heap[n] = nil
		n -= 1
		local i = 1
		while true do
			local l, r, m = i * 2, i * 2 + 1, i
			if l <= n and less(heap[l], heap[m]) then
				m = l
			end
			if r <= n and less(heap[r], heap[m]) then
				m = r
			end
			if m == i then
				break
			end
			heap[i], heap[m] = heap[m], heap[i]
			i = m
		end
		return top
	end

	local function schedule(co, seconds, args)
		if type(seconds) ~= "number" then
			error(`invalid argument #1 (number expected, got {rt.typeof(seconds)})`, 3)
		end
		if seconds ~= seconds then
			error("task: NaN delay", 3)
		end
		seq += 1
		push({ t = s.clock + math.max(0, seconds), seq = seq, co = co, args = args, start = s.clock })
	end

	local function enqueue(fn, ...)
		readyTail += 1
		ready[readyTail] = { fn = fn, args = table.pack(...) }
	end
	s.enqueue = enqueue

	-- Runs everything deferred (task.defer, deferred signal handlers) until nothing is left.
	function s.flush()
		local n = 0
		while true do
			local e = ready[readyHead]
			if not e then
				break
			end
			ready[readyHead] = nil
			readyHead += 1
			n += 1
			if n > FLUSH_LIMIT then
				ready, readyHead, readyTail = {}, 1, 0
				error("[Harness] deferred work never settles (event loop?)")
			end
			e.fn(table.unpack(e.args, 1, e.args.n))
		end
		ready, readyHead, readyTail = {}, 1, 0
	end

	-- Resumes every waiting thread that is due.
	function s.runDue()
		local due = {}
		while heap[1] and heap[1].t <= s.clock + 1e-9 do
			due[#due + 1] = pop()
		end
		for _, e in due do
			if e.args then
				resume(e.co, table.unpack(e.args, 1, e.args.n))
			else
				resume(e.co, s.clock - e.start)
			end
			s.flush()
		end
	end

	local task = {}
	function task.spawn(f, ...)
		local co = toThread(f)
		ctxOf[co] = ctxOf[co] or s.ctx
		resume(co, ...)
		return co
	end
	function task.defer(f, ...)
		local co = toThread(f)
		ctxOf[co] = ctxOf[co] or s.ctx
		enqueue(resume, co, ...)
		return co
	end
	function task.delay(seconds, f, ...)
		local co = toThread(f)
		ctxOf[co] = ctxOf[co] or s.ctx
		schedule(co, seconds or 0, table.pack(...))
		return co
	end
	function task.wait(seconds)
		local co = coroutine.running()
		ctxOf[co] = ctxOf[co] or s.ctx
		schedule(co, seconds or 0, nil)
		return coroutine.yield()
	end
	function task.cancel(co)
		if type(co) ~= "thread" then
			error(`invalid argument #1 to 'cancel' (thread expected, got {rt.typeof(co)})`, 2)
		end
		local status = coroutine.status(co)
		if status == "running" or status == "normal" then
			error("cannot cancel thread", 2)
		end
		cancelled[co] = true
		if status == "suspended" then
			coroutine.close(co)
		end
	end
	function task.synchronize() end
	function task.desynchronize() end
	s.task = task

	-- Runs fn in a context and returns its results; for tests and for module loading.
	function s.withCtx(ctx, fn, ...)
		local prev = s.ctx
		s.ctx = ctx
		local r = table.pack(pcall(fn, ...))
		s.ctx = prev
		if not r[1] then
			error(r[2], 0)
		end
		return table.unpack(r, 2, r.n)
	end

	-- Signals ---------------------------------------------------------------------------------------------

	local connMeta = {}
	connMeta.__index = function(self, k)
		if k == "Disconnect" or k == "disconnect" then
			return function(c)
				if rawget(c, "live") then
					rawset(c, "live", false)
					local list = rawget(c, "signal").list
					local i = table.find(list, c)
					if i then
						table.remove(list, i)
					end
				end
			end
		elseif k == "Connected" then
			return rawget(self, "live")
		end
		error(`{k} is not a valid member of RBXScriptConnection`, 2)
	end
	connMeta.__newindex = function(_, k)
		error(`{k} cannot be assigned to (RBXScriptConnection)`, 2)
	end
	connMeta.__tostring = function()
		return "Connection"
	end

	local function call(c, ...)
		if rawget(c, "live") then
			local co = coroutine.create(rawget(c, "fn"))
			ctxOf[co] = rawget(c, "ctx")
			if rawget(c, "once") then
				c:Disconnect()
			end
			resume(co, ...)
		end
	end

	local sigMeta = {}
	local sigMethods = {}
	local function connect(sig, fn, once)
		if type(fn) ~= "function" then
			error(`Attempt to connect failed: Passed value is not a function ({rt.typeof(fn)})`, 3)
		end
		local d = rawget(sig, "d")
		local c = setmetatable(
			{ [TYPE] = "RBXScriptConnection", live = true, fn = fn, once = once, ctx = s.ctx, signal = d },
			connMeta
		)
		table.insert(d.list, c)
		if d.onConnect then
			d.onConnect(s.ctx)
		end
		return c
	end
	function sigMethods.Connect(self, fn)
		return connect(self, fn, false)
	end
	function sigMethods.Once(self, fn)
		return connect(self, fn, true)
	end
	function sigMethods.ConnectParallel(self, fn)
		return connect(self, fn, false)
	end
	function sigMethods.Wait(self)
		local co = coroutine.running()
		ctxOf[co] = ctxOf[co] or s.ctx
		connect(self, function(...)
			resume(co, ...)
		end, true)
		return coroutine.yield()
	end
	sigMeta.__index = function(self, k)
		return sigMethods[k] or error(`{k} is not a valid member of RBXScriptSignal`, 2)
	end
	sigMeta.__newindex = function(_, k)
		error(`{k} cannot be assigned to (RBXScriptSignal)`, 2)
	end
	sigMeta.__tostring = function(self)
		return `Signal {rawget(self, "d").name}`
	end

	function s.newSignal(name)
		return setmetatable({ [TYPE] = "RBXScriptSignal", d = { name = name, list = {} } }, sigMeta)
	end
	-- Engine-level fire: handlers run right now (Heartbeat and friends are resumption points).
	function s.fireNow(sig, ...)
		local list = rawget(sig, "d").list
		if #list > 0 then
			for _, c in table.clone(list) do
				call(c, ...)
			end
		end
	end
	-- Normal fire: handlers run deferred (SignalBehavior.Deferred), or at once when the runtime asks for Immediate.
	function s.fire(sig, ...)
		if s.immediate then
			s.fireNow(sig, ...)
		else
			local list = rawget(sig, "d").list
			for _, c in list do
				enqueue(call, c, ...)
			end
		end
	end
	function s.disconnectAll(sig)
		local d = rawget(sig, "d")
		for _, c in d.list do
			rawset(c, "live", false)
		end
		table.clear(d.list)
	end
	function s.count(sig)
		return #rawget(sig, "d").list
	end

	return s
end

return Scheduler
