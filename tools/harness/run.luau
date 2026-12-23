--!nolint
-- Spec runner. usage: tools/harness/run.sh [part of a file or case name ...]
--   tests/*.spec.luau          shared logic; same files run in Studio through tests/TestRunner.luau
--   tests/server/*.spec.luau   whole-server specs; return function(Harness) -> { [name] = function(expect) }
--   tests/client/*.spec.luau   the same, with a client attached

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local serde = require("@lune/serde")
local task = require("@lune/task")

-- Every spec file runs in its own lune process, a few at a time; the first process only collects the results.
-- (`--child <file>` is that inner mode.)
local WORKERS = tonumber(process.env.HARNESS_WORKERS) or 4
local MARK = "\n@@RESULT@@"
local child = if process.args[1] == "--child" then process.args[2] else nil
local filters = table.clone(process.args)
if child then
	table.remove(filters, 1)
	table.remove(filters, 1)
end
local verbose = process.env.HARNESS_VERBOSE == "1"

local function paint(color, s)
	return if process.env.NO_COLOR then s else stdio.color(color) .. s .. stdio.color("reset")
end

local function matches(s)
	if #filters == 0 then
		return true
	end
	for _, f in filters do
		if s:lower():find(f:lower(), 1, true) then
			return true
		end
	end
	return false
end

local Kit, Runtime -- only loaded in the inner mode

local function makeExpect()
	return {
		equal = function(actual, expected, msg)
			if actual ~= expected then
				error(`{msg or "expected equal"}: got {tostring(actual)}, expected {tostring(expected)}`, 2)
			end
		end,
		near = function(actual, expected, tolerance, msg)
			if type(actual) ~= "number" or not (math.abs(actual - expected) <= tolerance) then
				error(`{msg or "expected near"}: got {tostring(actual)}, expected {expected} +- {tolerance}`, 2)
			end
		end,
		truthy = function(value, msg)
			if not value then
				error(msg or "expected truthy", 2)
			end
		end,
		pending = Kit.pending,
	}
end

local function firstLine(s)
	return (tostring(s):gsub("^runtime error: ", ""):gsub("%s*\n.*", ""))
end

-- What went wrong in the background (a thread of the game threw, or data can't be sent or saved).
local function background()
	local out, seen = {}, {}
	for _, rt in Kit.current do
		for _, e in rt.log do
			if e.kind == "error" or e.kind == "harness" then
				local ok = false
				for _, pattern in rt.allowed or {} do
					ok = ok or e.text:find(pattern) ~= nil
				end
				local key = firstLine(e.text)
				if not ok and not seen[key] then
					seen[key] = true
					table.insert(out, { key = key, text = e.text })
				end
			end
		end
	end
	return out
end


local function runFile(path)
	local result = { cases = {}, causes = {}, pass = 0, fail = 0, pending = 0 }
	local file = path:gsub("^tests/", ""):gsub("%.spec%.luau$", "")
	local started = os.clock()
	local cases, before
	local ok, err = pcall(function()
		if file:find("/") then -- harness spec
			local env = table.clone(Runtime.new({ world = false }).baseEnv)
			env.print, env.warn, env.os = print, warn, os
			env.task = nil -- specs drive time through the runtime
			cases = luau.load(fs.readFile(path), { debugName = "=" .. path, environment = env })()(Kit)
		else -- shared spec: a module of the game tree
			local rt = Runtime.new({})
			cases = rt:require(rt.I.findFirstChild(rt:find("ServerStorage.Tests"), file .. ".spec"))
			before = function()
				Kit.current = { rt }
				table.clear(rt.log)
				rt.sched.ctx = rt.server
			end
		end
	end)
	if not ok then
		cases = {
			["(file loads)"] = function()
				error(err, 0)
			end,
		}
	end
	local names = {}
	for name in cases do
		if matches(file) or matches(name) or not ok then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for _, name in names do
		Kit.current = {}
		if before then
			before()
		end
		local t = os.clock()
		local passed, why = pcall(cases[name], makeExpect())
		local text = tostring(why)
		local case = { name = name, state = "pass", text = "" }
		local mark = text:find(Kit.PENDING, 1, true)
		if not passed and mark then
			case.state = "pending"
			case.text = firstLine(text:sub(mark + #Kit.PENDING))
		else
			local bg = background()
			for _, b in bg do
				table.insert(result.causes, { key = b.key, text = b.text, case = name })
			end
			if not passed or #bg > 0 then
				case.state = "fail"
				case.text = if passed then `background error: {bg[1].key}` else text:gsub("%[Stack Begin%].*", "")
			end
		end
		case.ms = (os.clock() - t) * 1000
		result[case.state] += 1
		table.insert(result.cases, case)
	end
	result.seconds = os.clock() - started
	return result
end

if child then
	Kit = require("./kit")
	Runtime = Kit.Runtime
	-- error texts can hold any bytes; JSON can't
	local function clean(v)
		if type(v) == "table" then
			local out = {}
			for k, x in v do
				out[k] = clean(x)
			end
			return out
		elseif type(v) == "string" then
			return (v:gsub("[^\t\n\32-\126]", "?"):sub(1, 6000))
		end
		return v
	end
	stdio.write(MARK .. serde.encode("json", clean(runFile(child))) .. "\n")
	process.exit(0)
end

-- Parent ----------------------------------------------------------------------------------------------------------

local files = {}
for _, dir in { "tests", "tests/server", "tests/client" } do
	if fs.isDir(dir) then
		local list = fs.readDir(dir)
		table.sort(list)
		for _, f in list do
			if f:match("%.spec%.luau$") then
				table.insert(files, `{dir}/{f}`)
			end
		end
	end
end

local started = os.clock()
local results = {}
local nextFile, running = 1, 0
local function worker()
	while files[nextFile] do
		local path = files[nextFile]
		nextFile += 1
		local out = process.exec(
			process.env.LUNE or "lune",
			{ "run", "tools/harness/run.luau", "--child", path, table.unpack(filters) }
		)
		local at = out.stdout:find(MARK, 1, true)
		if at then
			results[path] = serde.decode("json", out.stdout:sub(at + #MARK))
			if at > 1 then
				stdio.write(out.stdout:sub(1, at - 1) .. "\n") -- what specs printed
			end
		else
			results[path] = {
				cases = { { name = "(file loads)", state = "fail", text = out.stdout .. out.stderr, ms = 0 } },
				causes = {},
				pass = 0,
				fail = 1,
				pending = 0,
				seconds = 0,
			}
		end
	end
	running -= 1
end
for _ = 1, WORKERS do
	running += 1
	task.spawn(worker)
end
while running > 0 do
	task.wait(0.02)
end

local totals = { pass = 0, fail = 0, pending = 0 }
local failures, pendings, causes, causeOrder = {}, {}, {}, {}
for _, path in files do
	local r = results[path]
	local file = path:gsub("^tests/", ""):gsub("%.spec%.luau$", "")
	if #r.cases > 0 then
		for k in totals do
			totals[k] += r[k]
		end
		local label = if r.fail > 0
			then paint("red", "FAIL")
			elseif r.pass == 0 then paint("yellow", "PEND")
			else paint("green", "PASS")
		local extra = (if r.fail > 0 then `, {r.fail} failed` else "")
			.. (if r.pending > 0 then `, {r.pending} pending` else "")
		print(string.format("%s  %-22s %3d passed%s  (%.1f s)", label, file, r.pass, extra, r.seconds))
		for _, c in r.cases do
			if verbose then
				print(string.format("      %-7s %5.0f ms  %s", c.state, c.ms, c.name))
			end
			if c.state == "pending" then
				table.insert(pendings, `{file} > {c.name}: {c.text}`)
			elseif c.state == "fail" then
				table.insert(failures, { name = `{file} > {c.name}`, err = c.text })
			end
		end
		for _, c in r.causes do
			if not causes[c.key] then
				causes[c.key] = { text = c.text, n = 0, first = `{file} > {c.case}` }
				table.insert(causeOrder, c.key)
			end
			causes[c.key].n += 1
		end
	end
end

local function indent(s)
	return (s:gsub("%s+$", ""):gsub("\n", "\n      "))
end
if #pendings > 0 then
	print(paint("yellow", "\nPending"))
	for _, p in pendings do
		print("  " .. p)
	end
end
if #failures > 0 then
	print(paint("red", "\nFailures"))
	for _, f in failures do
		print(`  {f.name}\n      {indent(f.err)}`)
	end
end
if #causeOrder > 0 then
	print(paint("red", "\nErrors inside the game code (with the number of specs they hit)"))
	for _, key in causeOrder do
		local c = causes[key]
		print(`  x{c.n}  {indent(c.text)}\n      first in: {c.first}`)
	end
end
print(
	string.format(
		"\n%d passed, %d failed, %d pending in %.1f s",
		totals.pass,
		totals.fail,
		totals.pending,
		os.clock() - started
	)
)
process.exit(if totals.fail > 0 or totals.pass == 0 then 1 else 0)
