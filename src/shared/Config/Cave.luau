--!strict
-- The Drowned Hollow: a cave hidden under Lotus Lake. Swim into the glowing hollow on the lake bed, find the chest that
-- opens once in a lifetime, come out on the shore. PROVISIONAL values.

local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local Cave = {}

Cave.At = Vector3.new(655, -400, 0) -- middle of the cave floor (ServerStorage.HubKit.HiddenCave is placed here)
Cave.EntranceAt = polar(690, -3) -- on the lake bed
Cave.EntranceReach = 14 -- flat studs to the hollow
Cave.EntranceHeight = 11 -- and this far above or below it: the lake is 22 deep there, so the player has to dive
Cave.GlowFrom, Cave.GlowFull = 40, 20 -- studs: the glow of the way in is asleep beyond the first, awake within the second
Cave.ExitReach = 11
Cave.ChestReach = 11
Cave.ReachSlack = 6 -- latency allowance on the server
Cave.ShoreAt = polar(535, 1) -- where the lake lets you go
Cave.FadeSeconds = 0.45
Cave.LostBelow = 40 -- studs under the floor: put back at the arrival point
Cave.Radius = 130 -- flat studs round At that count as being in the cave
Cave.Ceiling = 110 -- and up to this height above it

Cave.ChestId = "chest_secret1"
Cave.OnceKey = "cave_secret"

-- True for a position inside the cave.
function Cave.contains(at: Vector3): boolean
	local d = at - Cave.At
	return Vector3.new(d.X, 0, d.Z).Magnitude < Cave.Radius and d.Y < Cave.Ceiling
end

return table.freeze(Cave)
