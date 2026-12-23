-- Loads the pure modules of src/shared/Anim outside Roblox (lune): a tiny script/require stand-in.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")

-- a stand-in for Roblox's Random (only what the animation code uses)
local Random = {}
function Random.new(seed: number?)
	local state = (seed or 1) * 7919 % 2147483647 + 1
	return {
		NextNumber = function(_, lo: number?, hi: number?): number
			state = state * 48271 % 2147483647
			local v = state / 2147483647
			return if lo and hi then lo + (hi - lo) * v else v
		end,
	}
end

local DIR = "src/shared/Anim/"
local cache: { [string]: any } = {}
local parent = setmetatable({}, {
	__index = function(_, name)
		return name
	end,
})

local function load(name: string): any
	if cache[name] == nil then
		local fn = luau.load(fs.readFile(DIR .. name .. ".luau"), {
			debugName = name,
			environment = {
				CFrame = roblox.CFrame,
				Vector3 = roblox.Vector3,
				Enum = roblox.Enum,
				Random = Random,
				script = { Parent = parent },
				require = load,
			},
		})
		cache[name] = (fn :: any)()
	end
	return cache[name]
end

return load
