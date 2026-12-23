--!strict
-- Parties (GDD §13): size, invites and the modest co-op bonus. PROVISIONAL.

local Party = {}

Party.MaxSize = 6 -- APPROVED: a full server can play together
Party.InviteSeconds = 30 -- an unanswered invite fades
Party.InviteGapSeconds = 4 -- before the same player can be invited again
Party.NearbyStuds = 120 -- members this close count for the co-op bonus
Party.BonusPerMember = 0.08 -- extra XP and gold for each nearby member besides yourself
Party.BonusMax = 0.24
Party.VitalsSeconds = 0.4 -- how often health is shared with the group

return table.freeze(Party)
