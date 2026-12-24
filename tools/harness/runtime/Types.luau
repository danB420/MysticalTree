--!nolint
-- Datatypes lune doesn't have (Random, TweenInfo, RaycastParams, ...) and thin wrappers for the ones whose
-- constructors take enums. Everything else comes straight from @lune/roblox.

local roblox = require("@lune/roblox")
local Api = require("./Api")
local TYPE = Api.TYPE

local Types = {}

-- A plain record with fixed fields: reading or writing any other field is an error.
local function record(typeName, fields, readonly, methods)
	local meta = {}
	meta.__index = function(self, k)
		local m = methods and methods[k]
		if m then
			return m
		end
		if fields[k] ~= nil then
			return nil
		end
		error(`{k} is not a valid member of {typeName}`, 2)
	end
	meta.__newindex = function(self, k, v)
		if readonly or fields[k] == nil then
			error(`{k} cannot be assigned to on {typeName}`, 2)
		end
		rawset(self, k, v)
	end
	meta.__tostring = function()
		return typeName
	end
	return function(values)
		values[TYPE] = typeName
		return setmetatable(values, meta)
	end
end
Types.record = record

-- Random: Lehmer generator, seeded from the runtime so every run is the same.
local M = 2147483647
function Types.newRandom(nextSeed)
	local function make(seed)
		local state = 1
		do
			local x = math.abs(seed) % 9007199254740991
			state = (math.floor(x % M) + math.floor(x / M) * 16807 + 12345) % (M - 1) + 1
			for _ = 1, 8 do
				state = state * 48271 % M
			end
		end
		local methods = {}
		local function unit()
			state = state * 48271 % M
			local hi = state
			state = state * 48271 % M
			return ((hi - 1) * (M - 1) + (state - 1)) / ((M - 1) * (M - 1))
		end
		function methods.NextNumber(_, a, b)
			if a == nil then
				return unit()
			end
			assert(type(a) == "number" and type(b) == "number", "Random:NextNumber expects two numbers")
			return a + unit() * (b - a)
		end
		function methods.NextInteger(_, a, b)
			assert(type(a) == "number" and type(b) == "number", "Random:NextInteger expects two numbers")
			if a > b then
				error("invalid argument #2 to 'NextInteger' (interval is empty)", 2)
			end
			return math.min(b, math.floor(a + unit() * (b - a + 1)))
		end
		function methods.NextUnitVector()
			local z = unit() * 2 - 1
			local t = unit() * math.pi * 2
			local r = math.sqrt(1 - z * z)
			return roblox.Vector3.new(r * math.cos(t), r * math.sin(t), z)
		end
		function methods.Shuffle(_, t)
			for i = #t, 2, -1 do
				local j = methods.NextInteger(nil, 1, i)
				t[i], t[j] = t[j], t[i]
			end
		end
		function methods.Clone()
			return make(state)
		end
		return record("Random", {}, true, methods)({})
	end
	return table.freeze({
		new = function(seed)
			assert(seed == nil or type(seed) == "number", "Random.new expects a number")
			return make(seed or nextSeed())
		end,
	})
end

local E = Api.Enum
local newTweenInfo = record("TweenInfo", {
	Time = true,
	EasingStyle = true,
	EasingDirection = true,
	RepeatCount = true,
	Reverses = true,
	DelayTime = true,
}, true)
local function enumArg(v, enumName, default)
	if v == nil then
		return default
	end
	if type(v) == "table" and rawget(v, TYPE) == "EnumItem" and rawget(v, "enumName") == enumName then
		return v
	end
	error(`expected Enum.{enumName}, got {tostring(v)}`, 3)
end
local function numArg(v, default)
	if v == nil then
		return default
	end
	return if type(v) == "number" then v else error(`expected number, got {tostring(v)}`, 3)
end
Types.TweenInfo = table.freeze({
	new = function(t, style, dir, rep, reverses, delay)
		return newTweenInfo({
			Time = numArg(t, 1),
			EasingStyle = enumArg(style, "EasingStyle", E.EasingStyle.Quad),
			EasingDirection = enumArg(dir, "EasingDirection", E.EasingDirection.Out),
			RepeatCount = numArg(rep, 0),
			Reverses = reverses == true,
			DelayTime = numArg(delay, 0),
		})
	end,
})

local function filterMethods()
	return {
		AddToFilter = function(self, list)
			local new = table.clone(self.FilterDescendantsInstances)
			if rawget(list, TYPE) then
				table.insert(new, list)
			else
				for _, x in list do
					table.insert(new, x)
				end
			end
			self.FilterDescendantsInstances = new
		end,
	}
end
local newRaycastParams = record("RaycastParams", {
	BruteForceAllSlow = true,
	CollisionGroup = true,
	ExcludeInstances = true,
	FilterDescendantsInstances = true,
	FilterType = true,
	IgnoreWater = true,
	IncludeInstances = true,
	RespectCanCollide = true,
}, false, filterMethods())
Types.RaycastParams = table.freeze({
	new = function()
		return newRaycastParams({
			BruteForceAllSlow = false,
			CollisionGroup = "Default",
			FilterDescendantsInstances = {},
			FilterType = E.RaycastFilterType.Exclude,
			IgnoreWater = false,
			RespectCanCollide = false,
		})
	end,
})
local newOverlapParams = record("OverlapParams", {
	BruteForceAllSlow = true,
	CollisionGroup = true,
	FilterDescendantsInstances = true,
	FilterType = true,
	MaxParts = true,
	RespectCanCollide = true,
	Tolerance = true,
}, false, filterMethods())
Types.OverlapParams = table.freeze({
	new = function()
		return newOverlapParams({
			BruteForceAllSlow = false,
			CollisionGroup = "Default",
			FilterDescendantsInstances = {},
			FilterType = E.RaycastFilterType.Exclude,
			MaxParts = 0,
			RespectCanCollide = false,
			Tolerance = 0,
		})
	end,
})
Types.newRaycastResult = record(
	"RaycastResult",
	{ Instance = true, Position = true, Normal = true, Material = true, Distance = true },
	true
)
local newWaypoint = record("PathWaypoint", { Position = true, Action = true, Label = true }, true)
Types.PathWaypoint = table.freeze({
	new = function(pos, action, label)
		return newWaypoint({
			Position = pos or roblox.Vector3.zero,
			Action = action or E.PathWaypointAction.Walk,
			Label = label or "",
		})
	end,
})
local newKeypoint = record("FloatCurveKey", {}, true)
Types.newKeypoint = newKeypoint

-- Constructors that take enums: translate our interned items to lune's.
local function native(v)
	if type(v) == "table" and rawget(v, TYPE) == "EnumItem" then
		return Api.nativeEnum(v)
	end
	return v
end
local function wrapEnums(source, names)
	return setmetatable({}, {
		__index = function(_, k)
			local v = source[k]
			if names[k] then
				return function(...)
					local args = table.pack(...)
					for i = 1, args.n do
						args[i] = native(args[i])
					end
					return v(table.unpack(args, 1, args.n))
				end
			end
			return v
		end,
	})
end
Types.Font = wrapEnums(roblox.Font, { new = true, fromEnum = true, fromId = true, fromName = true })
Types.Vector3 = wrapEnums(roblox.Vector3, { fromNormalId = true, fromAxis = true })
Types.CFrame = wrapEnums(roblox.CFrame, { fromEulerAngles = true })

return Types
