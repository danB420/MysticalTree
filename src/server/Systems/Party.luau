--!strict
-- Parties: invite, accept, decline, leave, remove a member, hand over the lead (GDD §13). Parties live in memory only and
-- end when fewer than two players are left. There is no friendly fire anywhere, so a party changes who shares a boss
-- arena and gives a small co-op bonus (Party.bonus). Rewards and progress stay individual.
-- Clients: section `party`, GameEvent "party", and player attributes PartyHp / Level / Class for the group frames
-- (characters may be streamed out, attributes of players never are).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Party)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

type Group = { leader: Player, members: { Player } }
type Invite = { group: Group?, untilT: number }

local Party = {}

local groupOf: { [Player]: Group } = {}
-- invites[target][sender]
local invites: { [Player]: { [Player]: Invite } } = {}
local lastInvite: { [Player]: { [Player]: number } } = {}

-- Queries ------------------------------------------------------------------------------------------------

-- Everyone in this player's party, the player included. A player without a party is a party of one.
function Party.membersOf(player: Player): { Player }
	local g = groupOf[player]
	return if g then table.clone(g.members) else { player }
end

function Party.sameParty(a: Player, b: Player): boolean
	return a == b or (groupOf[a] ~= nil and groupOf[a] == groupOf[b])
end

function Party.leaderOf(player: Player): Player
	local g = groupOf[player]
	return if g then g.leader else player
end

-- Multiplier for XP and gold: 1 alone, a little more for each party member fighting close by.
function Party.bonus(player: Player): number
	local g = groupOf[player]
	local _, _, root = Character.getAlive(player)
	if not g or not root then
		return 1
	end
	local near = 0
	for _, other in g.members do
		if other ~= player then
			local _, _, r = Character.getAlive(other)
			if r and (r.Position - root.Position).Magnitude <= Config.NearbyStuds then
				near += 1
			end
		end
	end
	return 1 + math.min(Config.BonusMax, near * Config.BonusPerMember)
end

-- Changes ------------------------------------------------------------------------------------------------

local function toast(player: Player, text: string)
	Net.fireClient("GameEvent", player, { t = "toast", text = text })
end

local function refresh(g: Group)
	for _, m in g.members do
		Sync.push(m)
	end
end

local function remove(player: Player)
	local g = groupOf[player]
	if not g then
		return
	end
	groupOf[player] = nil
	player:SetAttribute("PartyHp", nil)
	local i = table.find(g.members, player)
	if i then
		table.remove(g.members, i)
	end
	if #g.members < 2 then
		for _, last in g.members do
			groupOf[last] = nil
			last:SetAttribute("PartyHp", nil)
			toast(last, "The party has parted ways.")
			Sync.push(last)
		end
		table.clear(g.members)
	else
		if g.leader == player then
			g.leader = g.members[1]
			toast(g.leader, "You lead the party now.")
		end
		refresh(g)
	end
	if player.Parent == Players then
		Sync.push(player)
	end
end

local function playerById(id: number?): Player?
	return if id then Players:GetPlayerByUserId(id) else nil
end

local function invite(from: Player, target: Player)
	local g = groupOf[from]
	if target == from or Party.sameParty(from, target) then
		return
	end
	if g and g.leader ~= from then
		toast(from, "Only the party leader can invite.")
		return
	end
	if g and #g.members >= Config.MaxSize then
		toast(from, "Your party is full.")
		return
	end
	if groupOf[target] then
		toast(from, `{target.DisplayName} is already in a party.`)
		return
	end
	local now = os.clock()
	local gaps = lastInvite[from] or {}
	lastInvite[from] = gaps
	if now - (gaps[target] or -math.huge) < Config.InviteGapSeconds then
		return
	end
	gaps[target] = now
	local list = invites[target] or {}
	invites[target] = list
	list[from] = { group = g, untilT = now + Config.InviteSeconds }
	Net.fireClient("GameEvent", target, {
		t = "party",
		kind = "invite",
		from = from.UserId,
		name = from.DisplayName,
		seconds = Config.InviteSeconds,
	})
	toast(from, `Invited {target.DisplayName}.`)
end

local function accept(player: Player, from: Player)
	local list = invites[player]
	local inv = list and list[from]
	if not list or not inv then
		return
	end
	list[from] = nil
	if os.clock() > inv.untilT then
		toast(player, "That invite has faded.")
		return
	end
	if groupOf[player] then
		toast(player, "Leave your party first.")
		return
	end
	local g = groupOf[from]
	if not g then
		g = { leader = from, members = { from } }
		groupOf[from] = g
	end
	if #g.members >= Config.MaxSize then
		toast(player, "That party is full.")
		return
	end
	for _, m in g.members do
		toast(m, `{player.DisplayName} joined the party.`)
	end
	table.insert(g.members, player)
	groupOf[player] = g
	toast(player, `You joined {from.DisplayName}'s party.`)
	refresh(g)
end

local function onAction(player: Player, action: string, id: number?)
	local other = playerById(id)
	if action == "leave" then
		local g = groupOf[player]
		if g then
			remove(player)
			for _, m in g.members do
				toast(m, `{player.DisplayName} left the party.`)
			end
		end
	elseif not other then
		return
	elseif action == "invite" then
		invite(player, other)
	elseif action == "accept" then
		accept(player, other)
	elseif action == "decline" then
		local list = invites[player]
		if list and list[other] then
			list[other] = nil
			toast(other, `{player.DisplayName} declined.`)
		end
	elseif action == "kick" or action == "lead" then
		local g = groupOf[player]
		if not g or g.leader ~= player or groupOf[other] ~= g or other == player then
			return
		end
		if action == "kick" then
			remove(other)
			toast(other, "You were removed from the party.")
		else
			g.leader = other
			for _, m in g.members do
				toast(m, `{other.DisplayName} leads the party now.`)
			end
			refresh(g)
		end
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------

function Party.init()
	Net.on("PartyAction", function(action, id)
		return type(action) == "string"
			and #action <= 12
			and (id == nil or (type(id) == "number" and id == id and math.abs(id) < 1e15))
	end, onAction)
	Sync.register("party", function(player)
		local g = groupOf[player]
		local out = {}
		if g then
			for _, m in g.members do
				table.insert(out, { id = m.UserId, name = m.DisplayName })
			end
		end
		return { leader = if g then g.leader.UserId else 0, members = out }
	end)
	Players.PlayerRemoving:Connect(function(player)
		remove(player)
		invites[player] = nil
		lastInvite[player] = nil
		for _, list in invites do
			list[player] = nil
		end
		for _, list in lastInvite do
			list[player] = nil
		end
	end)
end

function Party.start()
	while true do
		task.wait(Config.VitalsSeconds)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				player:SetAttribute("Level", data.player.level)
				player:SetAttribute("Class", data.player.class)
			end
			if groupOf[player] then
				local _, hum = Character.getAlive(player)
				local f = if hum then hum.Health / math.max(1, hum.MaxHealth) else 0
				player:SetAttribute("PartyHp", math.ceil(f * 100) / 100)
			end
		end
	end
end

return Party
