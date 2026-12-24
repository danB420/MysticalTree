--!strict
-- Toxic mushrooms (owner's design: they burst when struck and punish careless fighting; clever players use them).
-- PROVISIONAL values.

local Hazards = {}

Hazards.SwellSeconds = 0.75 -- the warning: it swells, creaks and glows
Hazards.CloudSeconds = 6
Hazards.CloudRadius = 9
Hazards.RegrowSeconds = 55
Hazards.TickSeconds = 0.5

Hazards.BurstDamage = 10 -- to players inside when it bursts
Hazards.PoisonPerSecond = 5 -- to players in the cloud
Hazards.PoisonSeconds = 2 -- goes on for a moment after leaving it
Hazards.CreatureBurstDamage = 30
Hazards.CreatureDamagePerTick = 9

Hazards.StrikeReach = 1.5 -- added to the mushroom's own radius
Hazards.BumpReach = 2.2
Hazards.BumpSpeed = 21 -- studs/s: sprinting or dashing into it sets it off, walking doesn't

-- Stand-ins while the world has none of its own (tag "ToxicMushroom")
Hazards.StandIns = 18
Hazards.StandInHeight = table.freeze({ 3.4, 5.2 })
Hazards.StandInArea = table.freeze({ minR = 345, maxR = 1000, halfAngle = 38 })

return table.freeze(Hazards)
