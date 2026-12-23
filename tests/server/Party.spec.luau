--!nonstrict
-- Parties: invites, the leader's rights, size, leaving.

return function(Harness)
	local function group(n)
		local rt = Harness.server({ "Party" })
		local list = {}
		for i = 1, n do
			list[i] = rt:join(`p{i}`)
		end
		return rt, rt:system("Party"), list
	end
	local function pair(a, b)
		a:act("PartyAction", "invite", b.userId)
		b:act("PartyAction", "accept", a.userId)
	end

	return {
		["alone, a player is a party of one"] = function(expect)
			local _, Party, l = group(1)
			local m = Party.membersOf(l[1].player)
			expect.equal(#m, 1)
			expect.equal(m[1], l[1].player)
		end,
		["invite and accept"] = function(expect)
			local _, Party, l = group(3)
			l[1]:act("PartyAction", "invite", l[2].userId)
			expect.equal(l[2]:last("GameEvent", "party").from, l[1].userId)
			expect.equal(Party.sameParty(l[1].player, l[2].player), false, "joined without accepting")
			l[2]:act("PartyAction", "accept", l[1].userId)
			expect.equal(Party.sameParty(l[1].player, l[2].player), true)
			expect.equal(#Party.membersOf(l[2].player), 2)
			expect.equal(Party.sameParty(l[1].player, l[3].player), false)
			local s = l[2]:snapshot().party
			expect.equal(s.leader, l[1].userId)
			expect.equal(#s.members, 2)
		end,
		["accepting without an invite, twice, or after declining does nothing"] = function(expect)
			local rt, Party, l = group(3)
			l[2]:act("PartyAction", "accept", l[1].userId)
			expect.equal(#Party.membersOf(l[1].player), 1)
			l[1]:act("PartyAction", "invite", l[2].userId)
			l[2]:act("PartyAction", "decline", l[1].userId)
			l[2]:act("PartyAction", "accept", l[1].userId)
			expect.equal(#Party.membersOf(l[1].player), 1, "accepted a declined invite")
			rt:advance(5)
			l[1]:act("PartyAction", "invite", l[2].userId)
			l[2]:fire("PartyAction", "accept", l[1].userId)
			l[2]:fire("PartyAction", "accept", l[1].userId)
			rt:advance(0.3)
			expect.equal(#Party.membersOf(l[1].player), 2)
		end,
		["an old invite fades"] = function(expect)
			local rt, Party, l = group(2)
			l[1]:act("PartyAction", "invite", l[2].userId)
			rt:skip(rt:shared("Config.Party").InviteSeconds + 1)
			l[2]:act("PartyAction", "accept", l[1].userId)
			expect.equal(#Party.membersOf(l[1].player), 1)
		end,
		["only the leader invites, kicks and hands over"] = function(expect)
			local _, Party, l = group(4)
			pair(l[1], l[2])
			pair(l[1], l[3])
			expect.equal(#Party.membersOf(l[1].player), 3)
			l[2]:act("PartyAction", "kick", l[3].userId)
			l[2]:act("PartyAction", "lead", l[2].userId)
			l[2]:act("PartyAction", "invite", l[4].userId)
			l[4]:act("PartyAction", "accept", l[2].userId)
			expect.equal(#Party.membersOf(l[1].player), 3)
			expect.equal(l[1]:snapshot().party.leader, l[1].userId)
			l[1]:act("PartyAction", "lead", l[2].userId)
			expect.equal(l[1]:snapshot().party.leader, l[2].userId)
			l[2]:act("PartyAction", "kick", l[1].userId)
			expect.equal(#Party.membersOf(l[2].player), 2)
			expect.equal(#Party.membersOf(l[1].player), 1)
		end,
		["the size limit holds"] = function(expect)
			local rt, Party, l = group(8)
			for i = 2, 8 do
				pair(l[1], l[i])
			end
			expect.equal(#Party.membersOf(l[1].player), rt:shared("Config.Party").MaxSize)
		end,
		["leader leaves: someone else leads; the last two: the party ends"] = function(expect)
			local _, Party, l = group(3)
			pair(l[1], l[2])
			pair(l[1], l[3])
			l[1]:leave()
			expect.equal(#Party.membersOf(l[2].player), 2)
			local leader = l[2]:snapshot().party.leader
			expect.truthy(leader == l[2].userId or leader == l[3].userId, `leader is {leader}`)
			l[3]:act("PartyAction", "leave")
			expect.equal(#Party.membersOf(l[2].player), 1)
			expect.equal(#l[2]:snapshot().party.members, 0)
		end,
		["inviting yourself or nobody does nothing"] = function(expect)
			local _, Party, l = group(1)
			l[1]:act("PartyAction", "invite", l[1].userId)
			l[1]:act("PartyAction", "accept", l[1].userId)
			l[1]:act("PartyAction", "invite", 123456)
			expect.equal(#Party.membersOf(l[1].player), 1)
		end,
	}
end
