--!strict
-- Mystical Tree client entry point. The ONLY LocalScript.
-- Client code is presentation and input only; the server decides outcomes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Features = require(ReplicatedStorage:WaitForChild("Shared").Config.Features)

type Controller = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local loaded: { [string]: Controller } = {}
for _, child in script.Controllers:GetChildren() do
	if child:IsA("ModuleScript") and Features.runs(child.Name) then
		loaded[child.Name] = (require :: any)(child)
	end
end

for _, controller in loaded do
	if controller.init then
		controller.init()
	end
end

for _, controller in loaded do
	if controller.start then
		task.spawn(controller.start)
	end
end

print("[MysticalTree] client started")
