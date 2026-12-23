--!strict
-- How the active team moves and fights (Systems/Companions). Species numbers are in Content/Companions.
-- Values PROVISIONAL (Claude tunes through playtests). Distances in studs, times in seconds.

local Companion = {}

Companion.TickSeconds = 0.1 -- brain rate

-- Following
Companion.FormationNear = 7 -- first ring behind the owner
Companion.FormationStep = 1.8 -- each further companion hangs back a little more
Companion.FollowStart = 4.5 -- starts walking when its spot is this far away
Companion.FollowStop = 1.6
Companion.CatchUpPerStud = 0.9 -- extra speed per stud of distance, so a sprinting owner never loses the team
Companion.MaxFollowSpeed = 42
Companion.TeleportDistance = 110 -- farther than this from the owner: reappears beside them
Companion.TeleportHeight = 28 -- or this far above/below for TeleportHeightSeconds
Companion.TeleportHeightSeconds = 1.5
Companion.IdleRoamAfter = 4 -- owner standing still this long: the team strolls around them
Companion.IdleRoamRadius = table.freeze({ 6, 13 })
Companion.IdleRoamEvery = table.freeze({ 4, 9 })
Companion.FlyHeight = 5.5 -- flyers travel this high above the ground
Companion.StuckSeconds = 1.2 -- blocked this long: ask for a path
Companion.GiveUpSeconds = 5 -- still blocked: reappear beside the owner
Companion.PathsAtOnce = 2 -- path computations running at the same time, whole server

-- Choosing a fight
Companion.TargetRange = 80 -- marks and the player's own target, from the owner
Companion.LeashRange = 88 -- drops a target beyond this
Companion.AssistRange = 45 -- enemies attacking the owner
Companion.RetreatRange = 26 -- owner running from a target this far away: the team breaks off
Companion.RetreatSpeed = 8 -- studs/s away from the target that counts as running
Companion.RetreatSeconds = 2.5 -- how long it then ignores that target

-- Fighting
Companion.ChaseSpeedMult = 1.15
Companion.WindupSeconds = 0.2 -- between starting a basic attack and its hit
Companion.RecoverSeconds = 0.22
Companion.SignatureWindup = 0.32
Companion.DashSpeed = 70 -- Charge and Dive signatures
Companion.FlurryGap = 0.13
Companion.ShotSpeed = 75
Companion.LobSpeed = 42
Companion.FirstSignatureDelay = 2 -- after spawning, so swapping creatures can't chain signatures
Companion.GiantHp = 700 -- an enemy with at least this much max HP counts as a crowd (bosses, elites)
Companion.MarkBonus = 0.15 -- extra damage against the Summoner's marked creature
-- A Summoner deals no damage alone, so the bond makes the team hit harder; smaller teams bond closer.
Companion.SummonerBond = table.freeze({ 2.4, 2.1, 1.9, 1.75, 1.6 })
Companion.ElementBonus = 0.2 -- a mutated companion's signature deals this much more, as its element

-- Taking hits
Companion.AreaShare = 0.5 -- of an enemy area attack's damage, before the companion's Defense
Companion.MeleeShare = 0.35 -- the companion nearest to a single-target attack is grazed
Companion.GuardShare = 0.3 -- a Tank near its owner takes this much of every blow aimed at them
Companion.GuardRange = 18
Companion.HurtGapSeconds = 0.25 -- a companion can't be hit twice inside this
Companion.RegenPerSecond = 0.04 -- of max HP, out of combat
Companion.HubRegenPerSecond = 0.2
Companion.RegenDelaySeconds = 5 -- after the last hit taken or dealt
Companion.DownSeconds = 25 -- a fallen companion comes back by itself...
Companion.HubDownSeconds = 3 -- ...or right away at the Home Tree
Companion.ReviveFraction = 0.6 -- health it returns with (full at the Home Tree)

Companion.EffectRange = 220 -- players farther away aren't told about attacks

return table.freeze(Companion)
