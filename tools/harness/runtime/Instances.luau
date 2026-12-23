--!nolint
-- The DataModel: Instance objects with real class/property/event names (Api), parenting, signals, attributes,
-- tags, cloning. Class behaviour lives in Methods.luau. Unknown members, wrong property types and unmocked
-- methods are errors.

local roblox = require("@lune/roblox")
local Api = require("./Api")
local TYPE = Api.TYPE

local D = {} -- raw key of the instance's data

local Instances = { D = D }

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local ZERO = {
	number = 0,
	boolean = false,
	string = "",
	ContentId = "",
	Vector3 = V3.zero,
	CFrame = CF.identity,
	Color3 = C3.new(),
	Vector2 = roblox.Vector2.zero,
	UDim2 = roblox.UDim2.new(),
	UDim = roblox.UDim.new(),
	NumberRange = roblox.NumberRange.new(0),
	NumberSequence = roblox.NumberSequence.new(0),
	ColorSequence = roblox.ColorSequence.new(C3.new(1, 1, 1)),
	Rect = roblox.Rect.new(0, 0, 0, 0),
	Font = roblox.Font.new("rbxasset://fonts/families/SourceSansPro.json"),
	BrickColor = roblox.BrickColor.new("Medium stone grey"),
}
local ATTRIBUTE_TYPES = {
	string = true, boolean = true, number = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true,
	Vector2 = true, Vector3 = true, CFrame = true, NumberSequence = true, ColorSequence = true,
	NumberRange = true, Rect = true, Font = true, EnumItem = true,
}

function Instances.new(rt)
	local I = {}
	local sched = rt.sched
	local typeofAny = rt.typeof
	local impl = {} -- className -> { methods, get, set }
	local flat = {} -- className -> flattened { methods, get, set }
	I.impl = impl
	local meta = {}
	local tagged = {} -- tag -> { list = {inst}, added = Signal?, removed = Signal? }
	I.tagged = tagged
	I.root = nil

	local function data(inst)
		return rawget(inst, D)
	end
	I.data = data
	local function isInstance(v)
		return type(v) == "table" and rawget(v, D) ~= nil
	end
	I.isInstance = isInstance

	local function flatten(name)
		local f = flat[name]
		if f then
			return f
		end
		local c = Api.getClass(name)
		local up = if c.super ~= "" and Api.getClass(c.super) then flatten(c.super) else nil
		f = { methods = {}, get = {}, set = {} }
		for kind, list in f do
			if up then
				for k, v in up[kind] do
					list[k] = v
				end
			end
			local own = impl[name] and impl[name][kind]
			if own then
				for k, v in own do
					list[k] = v
				end
			end
		end
		flat[name] = f
		return f
	end

	local function fullName(inst)
		local parts = {}
		local x = inst
		while x and x ~= I.root do
			table.insert(parts, 1, data(x).name)
			x = data(x).parent
		end
		return table.concat(parts, ".")
	end
	I.fullName = fullName

	local function signal(inst, name)
		local d = data(inst)
		local s = d.signals[name]
		if not s then
			s = sched.newSignal(`{d.name}.{name}`)
			d.signals[name] = s
			local hook = d.flat.methods["__on" .. name]
			if hook then
				hook(inst, s)
			end
		end
		return s
	end
	I.signal = signal
	local function fire(inst, name, ...)
		local s = data(inst).signals[name]
		if s then
			sched.fire(s, ...)
		end
	end
	I.fire = fire

	local function changed(inst, prop)
		local d = data(inst)
		if d.propSignals then
			local s = d.propSignals[prop]
			if s then
				sched.fire(s)
			end
		end
		fire(inst, "Changed", if d.class.isA.ValueBase and prop == "Value" then d.props.Value else prop)
	end
	I.changed = changed

	-- Property types ----------------------------------------------------------------------------------------

	local function coerce(d, prop, want, v)
		local optional = want:sub(-1) == "?"
		if optional then
			want = want:sub(1, -2)
		end
		if want == "any" then
			return v
		end
		local got = typeofAny(v)
		if got == want then
			if want == "number" or want == "string" or want == "boolean" then
				return v
			end
			return v
		end
		if want == "string" or want == "ContentId" then
			if got == "string" then
				return v
			elseif got == "number" then
				return tostring(v)
			end
		elseif want == "number" then
			local n = if got == "string" then tonumber(v) else nil
			if n then
				return n
			end
		elseif want:sub(1, 4) == "Enum" then
			local e = Api.getEnum(want:sub(5))
			if got == "EnumItem" and v.EnumType == e then
				return v
			elseif got == "string" or got == "number" then
				local item = if got == "string" then e:FromName(v) else e:FromValue(v)
				if item then
					return item
				end
			end
		elseif Api.getClass(want) then
			if v == nil or (got == "Instance" and data(v).class.isA[want]) then
				return v
			end
		elseif ZERO[want] == nil then
			return v -- a type the harness doesn't model; accept
		end
		if v == nil and optional then
			return v
		end
		error(
			`Unable to assign property {prop} of {d.class.name} "{d.name}". {want} expected, got {got}{if got == "EnumItem"
				then ` ({tostring(v)})`
				else ""}`,
			0
		)
	end

	local function default(d, prop, want)
		local v = d.class.defaults[prop]
		if v ~= nil then
			return v
		end
		if ZERO[want] ~= nil then
			return ZERO[want]
		end
		if want:sub(1, 4) == "Enum" then
			local e = Api.getEnum(want:sub(5))
			return e and e:GetEnumItems()[1]
		end
		return nil
	end

	-- Hierarchy ---------------------------------------------------------------------------------------------

	local function inGame(inst)
		local x = inst
		while x do
			if x == I.root then
				return true
			end
			x = data(x).parent
		end
		return false
	end
	I.inGame = inGame

	local function each(inst, fn)
		fn(inst)
		for _, c in table.clone(data(inst).children) do
			each(c, fn)
		end
	end

	local function tagEntry(tag)
		local t = tagged[tag]
		if not t then
			t = { list = {}, added = sched.newSignal("added:" .. tag), removed = sched.newSignal("removed:" .. tag) }
			tagged[tag] = t
		end
		return t
	end
	I.tagEntry = tagEntry
	local function tagEnter(inst, tag)
		local t = tagEntry(tag)
		if not table.find(t.list, inst) then
			table.insert(t.list, inst)
			sched.fire(t.added, inst)
		end
	end
	local function tagLeave(inst, tag)
		local t = tagEntry(tag)
		local i = table.find(t.list, inst)
		if i then
			table.remove(t.list, i)
			sched.fire(t.removed, inst)
		end
	end

	local function fireUp(from, name, inst)
		local x = from
		while x do
			local s = data(x).signals[name]
			if s and sched.count(s) > 0 then
				each(inst, function(desc)
					sched.fire(s, desc)
				end)
			end
			x = data(x).parent
		end
	end

	local function setParent(inst, parent)
		local d = data(inst)
		if d.parent == parent then
			return
		end
		if d.locked then
			error(
				`The Parent property of {d.name} is locked, current parent: {if d.parent
					then data(d.parent).name
					else "NULL"}, new parent {if parent then data(parent).name else "NULL"}`,
				0
			)
		end
		if parent ~= nil then
			if not isInstance(parent) then
				error(`invalid argument #3 (Instance expected, got {typeofAny(parent)})`, 0)
			end
			local x = parent
			while x do
				if x == inst then
					error(`Attempt to set parent of {fullName(inst)} to {fullName(parent)} would result in circular reference`, 0)
				end
				x = data(x).parent
			end
		end
		local was = inGame(inst)
		local old = d.parent
		if old then
			fireUp(old, "DescendantRemoving", inst)
			local list = data(old).children
			local i = table.find(list, inst)
			if i then
				table.remove(list, i)
			end
			d.parent = nil
			fire(old, "ChildRemoved", inst)
		end
		d.parent = parent
		if parent then
			table.insert(data(parent).children, inst)
			fire(parent, "ChildAdded", inst)
			fireUp(parent, "DescendantAdded", inst)
		end
		local now = parent ~= nil and inGame(inst)
		each(inst, function(x)
			local xd = data(x)
			xd.wasInGame = xd.wasInGame or now
			if was ~= now then
				for tag in xd.tags do
					if now then
						tagEnter(x, tag)
					else
						tagLeave(x, tag)
					end
				end
			end
			fire(x, "AncestryChanged", inst, parent)
		end)
		changed(inst, "Parent")
	end
	I.setParent = setParent

	local function destroy(inst)
		local d = data(inst)
		if d.locked then
			return
		end
		fire(inst, "Destroying")
		setParent(inst, nil)
		d.locked = true
		for _, c in table.clone(d.children) do
			destroy(c)
		end
		-- Roblox disconnects everything; handlers already queued by the calls above still count as delivered
		local signals, props = d.signals, d.propSignals
		sched.enqueue(function()
			for _, s in signals do
				sched.disconnectAll(s)
			end
			if props then
				for _, s in props do
					sched.disconnectAll(s)
				end
			end
		end)
	end
	I.destroy = destroy

	function I.findFirstChild(inst, name)
		for _, c in data(inst).children do
			if data(c).name == name then
				return c
			end
		end
		return nil
	end

	-- Creation ----------------------------------------------------------------------------------------------

	-- Any class, also ones Instance.new refuses (services, Player, tracks).
	function I.create(className, name)
		local c = Api.getClass(className)
		if not c then
			error(`Unable to create an Instance of type "{className}"`, 0)
		end
		local inst = setmetatable({
			[TYPE] = "Instance",
			[D] = {
				class = c,
				flat = flatten(className),
				name = name or className,
				props = {},
				children = {},
				attrs = {},
				tags = {},
				signals = {},
				propSignals = nil,
				parent = nil,
				locked = false,
			},
		}, meta)
		local created = data(inst).flat.methods.__created
		if created then
			created(inst)
		end
		return inst
	end

	function I.new(className, parent)
		if type(className) ~= "string" then
			error(`invalid argument #1 to 'new' (string expected, got {typeofAny(className)})`, 2)
		end
		local c = Api.getClass(className)
		if not c or not c.creatable then
			error(`Unable to create an Instance of type "{className}"`, 2)
		end
		local inst = I.create(className)
		if parent ~= nil then
			setParent(inst, parent)
		end
		return inst
	end

	function I.clone(inst)
		if data(inst).props.Archivable == false then
			return nil
		end
		local map = {}
		local function copy(src)
			local sd = data(src)
			if sd.props.Archivable == false then
				return nil
			end
			local out = I.create(sd.class.name, sd.name)
			local od = data(out)
			for k, v in sd.props do
				od.props[k] = v
			end
			for k, v in sd.attrs do
				od.attrs[k] = v
			end
			for t in sd.tags do
				od.tags[t] = true
			end
			od.source = sd.source
			map[src] = out
			for _, c in sd.children do
				local cc = copy(c)
				if cc then
					data(cc).parent = out
					table.insert(od.children, cc)
				end
			end
			return out
		end
		local root = copy(inst)
		for _, out in map do
			for k, v in data(out).props do
				if map[v] then
					data(out).props[k] = map[v]
				end
			end
		end
		return root
	end

	-- Members -----------------------------------------------------------------------------------------------

	meta.__index = function(self, k)
		local d = rawget(self, D)
		if k == "Parent" then
			return d.parent
		elseif k == "Name" then
			return d.name
		elseif k == "ClassName" then
			return d.class.name
		end
		local f = d.flat
		local m = f.methods[k]
		if m then
			return m
		end
		local g = f.get[k]
		if g then
			return g(self, d)
		end
		local v = d.props[k]
		if v ~= nil then
			return v
		end
		local c = d.class
		local t = c.props[k]
		if t then
			return default(d, k, t)
		end
		if c.events[k] then
			return signal(self, k)
		end
		if c.methods[k] then
			error(`[Harness] {c.name}:{k} is real Roblox API without a mock: add it to tools/harness/runtime/Methods.luau`, 2)
		end
		if type(k) == "string" then
			local child = I.findFirstChild(self, k)
			if child then
				return child
			end
		end
		error(`{tostring(k)} is not a valid member of {c.name} "{fullName(self)}"`, 2)
	end

	-- Writes that only the harness makes: no read-only check, still fires Changed.
	function I.rawSet(inst, k, v)
		local d = data(inst)
		if d.props[k] ~= v then
			d.props[k] = v
			changed(inst, k)
		end
	end

	meta.__newindex = function(self, k, v)
		local d = rawget(self, D)
		if k == "Parent" then
			local ok, err = pcall(setParent, self, v)
			if not ok then
				error(err, 2)
			end
			return
		elseif k == "Name" then
			if type(v) ~= "string" then
				error(`Unable to assign property Name. string expected, got {typeofAny(v)}`, 2)
			end
			d.name = v
			changed(self, "Name")
			return
		end
		local c = d.class
		local t = c.props[k]
		if not t then
			error(`{tostring(k)} is not a valid member of {c.name} "{fullName(self)}"`, 2)
		end
		if c.readonly[k] and not d.flat.set[k] then
			error(`Unable to assign property {k}. Property is read only`, 2)
		end
		local ok, value = pcall(coerce, d, k, t, v)
		if not ok then
			error(value, 2)
		end
		local set = d.flat.set[k]
		if set then
			set(self, value, d)
			return
		end
		if d.props[k] ~= value or v == nil then
			d.props[k] = value
			changed(self, k)
		end
	end
	meta.__tostring = function(self)
		return rawget(self, D).name
	end
	meta.__iter = function(self)
		error(`attempt to iterate over an Instance ({fullName(self)}); use :GetChildren()`, 2)
	end
	meta.__len = function()
		error("attempt to get length of an Instance value", 2)
	end
	meta.__metatable = "The metatable is locked"

	-- Object / Instance ---------------------------------------------------------------------------------------

	local function name(v, method)
		if type(v) ~= "string" then
			error(`invalid argument #1 to '{method}' (string expected, got {typeofAny(v)})`, 3)
		end
		return v
	end

	local M = {}
	impl.Object = { methods = {} }
	impl.Instance = { methods = M }
	function impl.Object.methods.IsA(self, class)
		if not Api.getClass(name(class, "IsA")) then
			rt.harnessWarn(`:IsA("{class}"): no such class`)
		end
		return data(self).class.isA[class] == true
	end
	function impl.Object.methods.GetPropertyChangedSignal(self, prop)
		local d = data(self)
		if d.class.props[prop] == nil and prop ~= "Parent" and prop ~= "Name" then
			error(`{tostring(prop)} is not a valid property name.`, 2)
		end
		d.propSignals = d.propSignals or {}
		local s = d.propSignals[prop]
		if not s then
			s = sched.newSignal(`{d.name}.{prop}`)
			d.propSignals[prop] = s
		end
		return s
	end
	function M.FindFirstChild(self, n, recursive)
		name(n, "FindFirstChild")
		local found = I.findFirstChild(self, n)
		if found or not recursive then
			return found
		end
		for _, x in M.GetDescendants(self) do
			if data(x).name == n then
				return x
			end
		end
		return nil
	end
	function M.WaitForChild(self, n, timeout)
		name(n, "WaitForChild")
		local waited = 0
		while true do
			local c = I.findFirstChild(self, n)
			if c then
				return c
			end
			if timeout and waited >= timeout then
				return nil
			end
			if not timeout and waited < 5 and waited + 1 / 30 >= 5 then
				rt.warn(`Infinite yield possible on '{fullName(self)}:WaitForChild("{n}")'\n{debug.traceback(nil, 2)}`)
			end
			waited += sched.task.wait(1 / 30)
		end
	end
	function M.FindFirstChildOfClass(self, class)
		name(class, "FindFirstChildOfClass")
		for _, c in data(self).children do
			if data(c).class.name == class then
				return c
			end
		end
		return nil
	end
	function M.FindFirstChildWhichIsA(self, class, recursive)
		name(class, "FindFirstChildWhichIsA")
		for _, c in if recursive then M.GetDescendants(self) else data(self).children do
			if data(c).class.isA[class] then
				return c
			end
		end
		return nil
	end
	local function ancestor(self, test)
		local x = data(self).parent
		while x do
			if test(data(x)) then
				return x
			end
			x = data(x).parent
		end
		return nil
	end
	function M.FindFirstAncestor(self, n)
		return ancestor(self, function(d)
			return d.name == n
		end)
	end
	function M.FindFirstAncestorOfClass(self, class)
		return ancestor(self, function(d)
			return d.class.name == class
		end)
	end
	function M.FindFirstAncestorWhichIsA(self, class)
		return ancestor(self, function(d)
			return d.class.isA[class] == true
		end)
	end
	function M.GetChildren(self)
		return table.clone(data(self).children)
	end
	function M.GetDescendants(self)
		local out = {}
		local function walk(x)
			for _, c in data(x).children do
				table.insert(out, c)
				walk(c)
			end
		end
		walk(self)
		return out
	end
	function M.IsDescendantOf(self, other)
		if other ~= nil and not isInstance(other) then
			error(`invalid argument #1 to 'IsDescendantOf' (Instance expected, got {typeofAny(other)})`, 2)
		end
		local x = data(self).parent
		while x do
			if x == other then
				return true
			end
			x = data(x).parent
		end
		return other == nil
	end
	function M.IsAncestorOf(self, other)
		return M.IsDescendantOf(other, self)
	end
	function M.GetFullName(self)
		return fullName(self)
	end
	function M.Destroy(self)
		destroy(self)
	end
	function M.ClearAllChildren(self)
		for _, c in table.clone(data(self).children) do
			destroy(c)
		end
	end
	function M.Clone(self)
		return I.clone(self)
	end
	function M.GetDebugId(self)
		return tostring(data(self))
	end

	function M.SetAttribute(self, k, v)
		name(k, "SetAttribute")
		if k:match("[^%w_]") or #k > 100 or k == "" then
			error(`"{k}" is not a valid attribute name`, 2)
		end
		if v ~= nil and not ATTRIBUTE_TYPES[typeofAny(v)] then
			error(`{typeofAny(v)} is not a supported attribute type`, 2)
		end
		local d = data(self)
		if d.attrs[k] == v then
			return
		end
		d.attrs[k] = v
		fire(self, "AttributeChanged", k)
		local s = d.attrSignals and d.attrSignals[k]
		if s then
			sched.fire(s)
		end
	end
	function M.GetAttribute(self, k)
		return data(self).attrs[name(k, "GetAttribute")]
	end
	function M.GetAttributes(self)
		return table.clone(data(self).attrs)
	end
	function M.GetAttributeChangedSignal(self, k)
		name(k, "GetAttributeChangedSignal")
		local d = data(self)
		d.attrSignals = d.attrSignals or {}
		local s = d.attrSignals[k]
		if not s then
			s = sched.newSignal(`{d.name}@{k}`)
			d.attrSignals[k] = s
		end
		return s
	end

	function M.AddTag(self, tag)
		name(tag, "AddTag")
		local d = data(self)
		if not d.tags[tag] then
			d.tags[tag] = true
			if inGame(self) then
				tagEnter(self, tag)
			end
		end
	end
	function M.RemoveTag(self, tag)
		local d = data(self)
		if d.tags[tag] then
			d.tags[tag] = nil
			tagLeave(self, tag)
		end
	end
	function M.HasTag(self, tag)
		return data(self).tags[name(tag, "HasTag")] == true
	end
	function M.GetTags(self)
		local out = {}
		for t in data(self).tags do
			table.insert(out, t)
		end
		return out
	end

	return I
end

return Instances
