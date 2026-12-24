--!strict
-- Boss encounters: gate, arena copies, party scaling, attempts and rewards (GDD §12, §14). What a boss does and how hard
-- it hits is in Content/Bosses. PROVISIONAL values.

local Boss = {}

-- Gate (tag "BossGate"; a stand-in is built here when the world has none)
Boss.GateAt = Vector3.new(math.cos(math.rad(5)) * 930, 0, math.sin(math.rad(5)) * 930)
Boss.GateReach = 16
Boss.GatherRadius = 50 -- party members this close to the gate go in together

-- Arena copies: one per party, far from the world. Site i = Origin + Step * i, i = 0..Sites-1.
Boss.Sites = 6
Boss.SiteOrigin = Vector3.new(4000, 0, -4000)
Boss.SiteStep = Vector3.new(600, 0, 0)
Boss.CourtRadius = 60 -- the invisible wall players stay inside: in front of the standing stones
Boss.BossLimit = 50 -- how far from the middle the boss may stand
Boss.EntryDistance = 48 -- where fighters appear
Boss.LeftDistance = 240 -- further from the arena than this = no longer part of the attempt

-- Health with 1..6 fighters (multiplier). Grows slower than the party, so helping each other always pays.
Boss.HpScale = table.freeze({ 1, 1.72, 2.36, 2.92, 3.42, 3.86 })
Boss.DamagePerFighter = 0.04 -- extra damage per fighter beyond the first

Boss.FadeSeconds = 0.45
Boss.IntroSeconds = 3.4
Boss.RetrySeconds = 15 -- after a wipe
Boss.VictoryStaySeconds = 16 -- time to enjoy the light before the forest calls everyone back
Boss.StreamTimeout = 6

-- Who earned the reward: enough damage, or long enough on their feet (shares of the fight). Leaving earns nothing.
Boss.MinDamageShare = 0.05 -- of the fair share (total damage / fighters)
Boss.MinAliveShare = 0.25 -- of the fight's length

return table.freeze(Boss)
