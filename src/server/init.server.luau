--!strict
-- Mystical Tree server entry point. The ONLY server Script.
-- Two-phase bootstrap: validate config, init() every system, then start() every system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Features = require(Shared.Config.Features)
local Validate = require(Shared.Config.Validate)

-- Refuse to run on broken balance data (odds not summing to 100%, out-of-range values).
Validate.assertAll()

type System = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local loaded: { [string]: System } = {}
for _, child in script.Systems:GetChildren() do
	if child:IsA("ModuleScript") and Features.runs(child.Name) then
		loaded[child.Name] = (require :: any)(child)
	end
end

for name, system in loaded do
	if system.init then
		local ok, err = pcall(system.init)
		if not ok then
			error(`[Server] init failed for {name}: {err}`)
		end
	end
end

for _, system in loaded do
	if system.start then
		task.spawn(system.start)
	end
end

print("[MysticalTree] server started")
