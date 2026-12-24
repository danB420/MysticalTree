--!strict
-- Latest snapshot of this player's own state from the server (class, stats, weapons, seeds, creatures).
-- Display only: the server owns the truth.

local Net = require(game:GetService("ReplicatedStorage").Shared.Net.Net)
local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)

local State = {}
State.Changed = Signal.new() :: Signal.Signal<any>
State.current = {} :: any

local receivedAt = os.clock()
-- Seconds since the last snapshot, to count its timers on.
function State.age(): number
	return os.clock() - receivedAt
end

function State.start()
	Net.listen("StateSnapshot", function(snap: any)
		if type(snap) == "table" then
			State.current = snap
			receivedAt = os.clock()
			State.Changed:Fire(snap)
		end
	end)
end

return State
