--!strict
-- Owns player profiles: ProfileStore session lock, load/save, reconcile, schema version.
-- Gameplay reads/mutates PlayerData.get(player) (in-memory); ProfileStore autosaves and saves on leave.
-- Load failure kicks the player: never play on a default profile over live data (Data_Schema_v1 §1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore) :: any
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local STORE_NAME = "PlayerData_v1"
local SCHEMA_VERSION = 1

local TEMPLATE = {
	schemaVersion = SCHEMA_VERSION,
	createdAt = 0,
	lastSeenAt = 0,
	player = {
		class = nil :: string?,
		level = 1,
		xp = 0,
		xpBeyondCap = 0,
		stats = { Agility = 0, Focus = 0, Defense = 0, Power = 0, HP = 0 },
		rebirths = 0,
	},
	currency = { gold = 0, rubies = 0 },
	seeds = { banked = {} },
	hatchery = { slots = {} },
	creatures = {},
	team = { activeIds = {}, unlockedSlots = 1 },
	plot = { stationedIds = {}, displayIds = {}, visitors = "open", cosmetics = {}, theme = "Grove" },
	weapons = {},
	equippedWeaponId = nil :: string?,
	inventory = { food = {}, chests = {}, resources = {} },
	income = { lastCollectedAt = 0, pending = 0 },
	heart = { day = 0, kind = "", untilAt = 0 }, -- the Heart's last blessing: UTC day, which, until when
	progress = {
		discovered = {},
		unlockedBiomes = {},
		quests = {},
		tutorial = {},
		claimedOnce = {},
		tracked = "", -- quest id shown on the HUD ("" = automatic)
		daily = { day = 0, ids = {} },
		stats = {}, -- lifetime counters (kills, hatches, ...)
	},
	ledger = { recent = {} },
	settings = {
		cameraSensitivity = 1,
		uiScale = 1,
		reducedEffects = false,
		reducedShake = false,
		music = 0.6,
		sfx = 0.8,
	},
}

-- fromVersion -> fn(data). v1 has none (Data_Schema_v1 §4).
local MIGRATIONS: { [number]: (any) -> () } = {}

local PlayerData = {}
-- A profile is ready to play on: once after joining, and again after startOver.
PlayerData.Loaded = Signal.new() :: Signal.Signal<Player, any>
-- startOver is about to wipe the save: systems drop what they remember about this player, as when they leave.
PlayerData.Reset = Signal.new() :: Signal.Signal<Player>

local store: any
local profiles: { [Player]: any } = {}

local function migrate(data: any)
	local v = data.schemaVersion or 1
	while v < SCHEMA_VERSION do
		local step = MIGRATIONS[v]
		assert(step, `missing migration from v{v}`)
		step(data)
		v += 1
	end
	data.schemaVersion = SCHEMA_VERSION
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`User_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick("Your data couldn't load. Please rejoin in a moment.")
		end
		return
	end
	profile:AddUserId(player.UserId) -- RTBF
	profile:Reconcile()
	local ok, err = pcall(migrate, profile.Data)
	if not ok then
		warn(`[PlayerData] migration failed for {player.UserId}: {err}`)
		profile:EndSession()
		player:Kick("Your data couldn't load. Please rejoin in a moment.")
		return
	end
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your session ended. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	local now = os.time()
	if profile.Data.createdAt == 0 then
		profile.Data.createdAt = now
	end
	profile.Data.lastSeenAt = now
	profiles[player] = profile
	PlayerData.Loaded:Fire(player, profile.Data)
end

function PlayerData.get(player: Player): any?
	local p = profiles[player]
	return p and p.Data
end

function PlayerData.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

-- Wipes this player's save for good and lets them begin again as a new player. Only their settings stay.
-- Callers decide who may do this (Progression: test places only).
function PlayerData.startOver(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	PlayerData.Reset:Fire(player)
	local data = profile.Data -- emptied in place: ProfileStore and running code keep hold of this table
	local settings = data.settings
	table.clear(data)
	for k, v in copy(TEMPLATE) do
		data[k] = v
	end
	data.settings = settings
	data.createdAt = os.time()
	data.lastSeenAt = data.createdAt
	profile:Save()
	PlayerData.Loaded:Fire(player, data)
end

function PlayerData.init()
	store = ProfileStore.New(STORE_NAME, TEMPLATE)
end

function PlayerData.start()
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile.Data.lastSeenAt = os.time()
			profile:EndSession() -- final save + releases the session lock
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	-- ProfileStore saves remaining sessions on BindToClose itself.
end

return PlayerData
