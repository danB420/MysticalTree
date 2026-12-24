--!strict
-- Do not disturb: during the Guardian's fight nothing that belongs to the rest of the world may cover the screen
-- (dan 2026-12-24, on a phone). BossHud switches it; whoever shows such news asks hold() first.

local Quiet = {}

export type Held = { key: string, until_: number, show: () -> () }

local MOST = 3 -- shown afterwards at most; the newest matter
local on = false
local held: { Held } = {}

function Quiet.isOn(): boolean
	return on
end

-- True = kept back: `show` runs when the quiet ends, unless the news is older than `lasts` seconds by then or newer
-- news with the same key took its place.
function Quiet.hold(key: string, lasts: number, show: () -> ()): boolean
	if not on then
		return false
	end
	for i, h in held do
		if h.key == key then
			table.remove(held, i)
			break
		end
	end
	table.insert(held, { key = key, until_ = os.clock() + lasts, show = show })
	return true
end

function Quiet.set(value: boolean)
	if value == on then
		return
	end
	on = value
	if on then
		return
	end
	local now = os.clock()
	local fresh: { Held } = {}
	for _, h in held do
		if h.until_ > now then
			table.insert(fresh, h)
		end
	end
	table.clear(held)
	for i = math.max(1, #fresh - MOST + 1), #fresh do
		task.spawn(fresh[i].show)
	end
end

return Quiet
