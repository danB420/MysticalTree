--!strict
-- Starts the day/night cycle: a new server begins with a full day. Clients read the phase from Logic/DayCycle.

local WorldClock = {}

function WorldClock.init()
	workspace:SetAttribute("CycleStart", workspace:GetServerTimeNow())
end

return WorldClock
