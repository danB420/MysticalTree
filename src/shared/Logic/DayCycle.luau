--!strict
-- Day/night phase from the shared server clock. The server stamps workspace attribute "CycleStart" (server time at
-- which a day began); workspace attribute "ForcePhase" ("Day" | "Night") pins the time of day for testing.

local World = require(script.Parent.Parent.Config.World)

export type Phase = "Day" | "Dusk" | "Night" | "Dawn"

local DayCycle = {}

local C = World.DayNight
DayCycle.Length = C.DaySeconds + C.DuskSeconds + C.NightSeconds + C.DawnSeconds

-- Returns the phase, seconds into it, and the darkness (0 = full day, 1 = full night).
function DayCycle.at(seconds: number): (Phase, number, number)
	local t = seconds % DayCycle.Length
	if t < C.DaySeconds then
		return "Day", t, 0
	end
	t -= C.DaySeconds
	if t < C.DuskSeconds then
		return "Dusk", t, t / C.DuskSeconds
	end
	t -= C.DuskSeconds
	if t < C.NightSeconds then
		return "Night", t, 1
	end
	t -= C.NightSeconds
	return "Dawn", t, 1 - t / C.DawnSeconds
end

function DayCycle.now(): (Phase, number, number)
	local forced = workspace:GetAttribute("ForcePhase")
	if forced == "Day" then
		return "Day", 0, 0
	elseif forced == "Night" then
		return "Night", 0, 1
	end
	local start = workspace:GetAttribute("CycleStart")
	return DayCycle.at(workspace:GetServerTimeNow() - (if type(start) == "number" then start else 0))
end

return DayCycle
