-- Loads the pure modules of src/shared/Anim outside Roblox (lune): a tiny script/require stand-in.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")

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
				script = { Parent = parent },
				require = load,
			},
		})
		cache[name] = (fn :: any)()
	end
	return cache[name]
end

return load
