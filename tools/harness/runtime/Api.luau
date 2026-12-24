--!nolint
-- Roblox API surface (from ../api.txt, see gen_api.py) plus default property values and enum numbers from lune's
-- reflection database. Shared by every Runtime in the process; immutable.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local TYPE = {} -- raw key that holds typeof() of every mock object

local Api = { TYPE = TYPE, classes = {}, enums = {} }

local db = roblox.getReflectionDatabase()

local function dbClass(name)
	local ok, c = pcall(function()
		return db:GetClass(name)
	end)
	return if ok then c else nil
end

local function split(s)
	return if s == "" then {} else string.split(s, ",")
end

-- Enums: interned items, so they work as table keys and compare by identity ------------------------------

local EnumItemMeta = {}
EnumItemMeta.__index = function(self, k)
	if k == "IsA" then
		return function(_, name)
			return name == "EnumItem" or name == rawget(self, "enumName")
		end
	end
	error(`{k} is not a valid member of EnumItem {tostring(self)}`, 2)
end
EnumItemMeta.__newindex = function(self)
	error(`EnumItem {tostring(self)} is read-only`, 2)
end
EnumItemMeta.__tostring = function(self)
	return `Enum.{rawget(self, "enumName")}.{rawget(self, "Name")}`
end
EnumItemMeta.__metatable = "The metatable is locked"

local EnumMeta = {}
EnumMeta.__tostring = function(self)
	return rawget(self, "enumName")
end
EnumMeta.__metatable = "The metatable is locked"
EnumMeta.__index = function(self, k)
	local items = rawget(self, "items")
	local item = items[k]
	if item then
		return item
	end
	if k == "GetEnumItems" then
		return function()
			return table.clone(rawget(self, "list"))
		end
	elseif k == "FromName" then
		return function(_, name)
			return items[name]
		end
	elseif k == "FromValue" then
		return function(_, value)
			for _, it in rawget(self, "list") do
				if it.Value == value then
					return it
				end
			end
			return nil
		end
	end
	error(`{k} is not a valid member of "Enum.{rawget(self, "enumName")}"`, 2)
end

local enumSource = {}
local function getEnum(name)
	local e = Api.enums[name]
	if e then
		return e
	end
	local names = enumSource[name]
	if not names then
		return nil
	end
	local ok, info = pcall(function()
		return db:GetEnum(name)
	end)
	local values = if ok and info then info.Items else {}
	e = setmetatable({ [TYPE] = "Enum", enumName = name, items = {}, list = {} }, EnumMeta)
	names = table.clone(names)
	for itemName in values do
		if not table.find(names, itemName) then
			table.insert(names, itemName)
		end
	end
	for i, itemName in names do
		local item = setmetatable({
			[TYPE] = "EnumItem",
			enumName = name,
			Name = itemName,
			Value = values[itemName] or (100000 + i),
			EnumType = e,
		}, EnumItemMeta)
		rawget(e, "items")[itemName] = item
		table.insert(rawget(e, "list"), item)
	end
	table.sort(rawget(e, "list"), function(a, b)
		return a.Value < b.Value
	end)
	Api.enums[name] = e
	return e
end
Api.getEnum = getEnum

Api.Enum = setmetatable({ [TYPE] = "Enums" }, {
	__index = function(_, k)
		if k == "GetEnums" then
			return function()
				local out = {}
				for name in enumSource do
					table.insert(out, getEnum(name))
				end
				return out
			end
		end
		return getEnum(k) or error(`{k} is not a valid member of "Enum"`, 2)
	end,
	__tostring = function()
		return "Enums"
	end,
	__metatable = "The metatable is locked",
})

-- mock EnumItem -> lune EnumItem (needed when calling lune datatype constructors)
function Api.nativeEnum(item)
	return (roblox.Enum :: any)[rawget(item, "enumName")][rawget(item, "Name")]
end

function Api.fromNativeEnum(item)
	local enumName, name = tostring(item):match("Enum%.(%w+)%.(%w+)")
	local e = enumName and getEnum(enumName)
	return if e then rawget(e, "items")[name] else nil
end

-- Classes -------------------------------------------------------------------------------------------------

local raw = {}
do
	for _, line in string.split(fs.readFile("tools/harness/api.txt"), "\n") do -- run.sh starts us in the repo root
		local f = string.split(line, "|")
		if f[1] == "C" then
			raw[f[2]] = { super = f[3], props = f[4], methods = f[5], events = f[6] }
		elseif f[1] == "E" then
			enumSource[f[2]] = split(f[3])
		end
	end
end

-- Flattened class info: isA, props (name -> type), methods, events, defaults, readonly.
function Api.getClass(name)
	local c = Api.classes[name]
	if c then
		return c
	end
	local r = raw[name]
	if not r then
		return nil
	end
	local parent = if raw[r.super] then Api.getClass(r.super) else nil
	c = {
		name = name,
		super = r.super,
		isA = if parent then table.clone(parent.isA) else {},
		props = if parent then table.clone(parent.props) else {},
		methods = if parent then table.clone(parent.methods) else {},
		events = if parent then table.clone(parent.events) else {},
		readonly = if parent then table.clone(parent.readonly) else {},
		defaults = {},
		creatable = true,
		service = false,
	}
	c.isA[name] = true
	for _, p in split(r.props) do
		local n, t = p:match("^([%w_]+):(.+)$")
		c.props[n] = t
	end
	for _, m in split(r.methods) do
		c.methods[m] = true
	end
	for _, e in split(r.events) do
		c.events[e] = true
	end
	local info = dbClass(name)
	if info then
		for _, tag in info.Tags or {} do
			tag = tostring(tag)
			if tag == "NotCreatable" then
				c.creatable = false
			elseif tag == "Service" then
				c.service = true
			end
		end
		for n, p in info.Properties do
			if p.Scriptability == "Read" then
				c.readonly[n] = true
			end
		end
		for n, v in info.DefaultProperties do
			if typeof(v) == "EnumItem" then
				v = Api.fromNativeEnum(v)
			end
			c.defaults[n] = v
		end
	end
	Api.classes[name] = c
	return c
end

return table.freeze(Api)
