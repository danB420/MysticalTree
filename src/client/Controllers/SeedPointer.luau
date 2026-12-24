--!strict
-- Clicking or tapping a Soul Seed itself does what its [F] hint does. The seeds have no collision, so the pointer is
-- compared with a ball round each seed, a bit bigger than the seed looks.

local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UiKit = require(script.Parent.UiKit)

export type Target = { part: BasePart, act: () -> () }

local SLACK = 0.5 -- studs round the seed
local SPREAD = 0.02 -- and this share of the distance: far seeds are small on screen

local SeedPointer = {}

local sources: { () -> { Target } } = {}

-- fn lists the seeds that can be used right now, from where the player stands.
function SeedPointer.add(fn: () -> { Target })
	table.insert(sources, fn)
end

-- The nearest seed under a ray (direction = unit vector).
function SeedPointer.pick(origin: Vector3, direction: Vector3): Target?
	local best: Target?, bestT = nil, math.huge
	for _, source in sources do
		for _, target in source() do
			local to = target.part.Position - origin
			local t = to:Dot(direction)
			local radius = target.part.Size.Y / 2 + SLACK + t * SPREAD
			if t > 0 and t < bestT and (to - direction * t).Magnitude <= radius then
				best, bestT = target, t
			end
		end
	end
	return best
end

local function press(at: Vector2)
	local cam = Workspace.CurrentCamera
	if UiKit.anyOpen() or not cam then
		return
	end
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	local target = SeedPointer.pick(ray.Origin, ray.Direction.Unit)
	if target then
		target.act()
	end
end

function SeedPointer.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(UserInputService:GetMouseLocation())
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(at, processed)
		if not processed then
			press(at)
		end
	end)
end

return SeedPointer
