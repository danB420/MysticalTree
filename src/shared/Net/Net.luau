--!strict
-- Typed remote access for both sides. Server: Net.on() wraps every handler in validation and a
-- per-player token-bucket rate limit (Config/Net). Client: Net.fire() / Net.listen().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemoteNames = require(script.Parent.RemoteNames)
local NetConfig = require(script.Parent.Parent.Config.Net)

type RemoteName = RemoteNames.RemoteName
export type Validator = (...any) -> boolean

local Net = {}

local FOLDER_NAME = "Remotes"
local folder: Folder

if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in RemoteNames do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local function remote(name: RemoteName): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Token buckets: buckets[player][name] = { tokens, last }
local buckets: { [Player]: { [string]: { tokens: number, last: number } } } = {}
local violations: { [Player]: { count: number, last: number } } = {}

local function allow(player: Player, name: string): boolean
	local rate = NetConfig.Rates[name] or NetConfig.DefaultRate
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local b = perPlayer[name]
	if not b then
		b = { tokens = rate.Burst, last = now }
		perPlayer[name] = b
	end
	b.tokens = math.min(rate.Burst, b.tokens + (now - b.last) * rate.PerSecond)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

function Net.violation(player: Player, reason: string)
	local now = os.clock()
	local v = violations[player] or { count = 0, last = now }
	violations[player] = v
	-- old ones fade, so a long evening of fast clicking never adds up to a kick
	v.count = math.max(0, v.count - (now - v.last) * NetConfig.ViolationsForgivenPerSecond) + 1
	v.last = now
	local n = math.floor(v.count)
	if n == 1 or n % 10 == 0 then
		warn(`[Net] violation {n} by {player.UserId}: {reason}`)
	end
	if n >= NetConfig.ViolationsBeforeKick then
		player:Kick("Connection error. Please rejoin.")
	end
end

-- Server: register a handler. validate receives the raw client args and must return true.
function Net.on(name: RemoteName, validate: Validator, handler: (Player, ...any) -> ())
	assert(RunService:IsServer(), "Net.on is server-only")
	remote(name).OnServerEvent:Connect(function(player: Player, ...)
		if not allow(player, name) then
			Net.violation(player, `rate limit {name}`)
			return
		end
		local ok, valid = pcall(validate, ...)
		if not ok or valid ~= true then
			Net.violation(player, `bad args {name}`)
			return
		end
		handler(player, ...)
	end)
end

function Net.fireClient(name: RemoteName, player: Player, ...: any)
	remote(name):FireClient(player, ...)
end

function Net.fireAll(name: RemoteName, ...: any)
	remote(name):FireAllClients(...)
end

-- Client side.
function Net.fire(name: RemoteName, ...: any)
	remote(name):FireServer(...)
end

function Net.listen(name: RemoteName, handler: (...any) -> ())
	remote(name).OnClientEvent:Connect(handler)
end

-- Validation helpers.
function Net.isFiniteVector3(v: any): boolean
	return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

if RunService:IsServer() then
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		violations[player] = nil
	end)
end

return Net
