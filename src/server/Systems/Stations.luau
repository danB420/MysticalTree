--!strict
-- Hub facilities. A station is a BasePart tagged "Station" with attributes Panel (id), Prompt and Label; the hub
-- builder (tools/worldgen/Hub) places them. If the world has none for a panel, a plain marker is made at the
-- default spot so every system keeps working. Every hub action is reach-checked here.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hub = require(ReplicatedStorage.Shared.Config.Hub)
local Character = require(script.Parent.Character)

local TAG = "Station"
local SLACK = 6 -- latency allowance over the client's own reach

local Stations = {}

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -100, 0), params)
	return if hit then hit.Position else pos
end

-- True when the player stands within reach of any station with this panel id.
function Stations.near(player: Player, panel: string): boolean
	local _, _, root = Character.getAlive(player)
	if not root then
		return false
	end
	for _, s in CollectionService:GetTagged(TAG) do
		if s:IsA("BasePart") and s:GetAttribute("Panel") == panel and s:IsDescendantOf(Workspace) then
			local reach = (tonumber(s:GetAttribute("Reach")) or Hub.StationReach) + SLACK
			local d = root.Position - s.Position
			if Vector3.new(d.X, 0, d.Z).Magnitude <= reach and math.abs(d.Y) <= Hub.StationHeight + SLACK then
				return true
			end
		end
	end
	return false
end

function Stations.inHub(player: Player): boolean
	local _, _, root = Character.getAlive(player)
	return root ~= nil and Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude <= Hub.SafeRadius
end

function Stations.start()
	local have: { [string]: boolean } = {}
	for _, s in CollectionService:GetTagged(TAG) do
		local panel = s:GetAttribute("Panel")
		if type(panel) == "string" then
			have[panel] = true
		end
	end
	for panel, def in Hub.Stations do
		if not have[panel] then
			local p = Instance.new("Part")
			p.Name = "Station_" .. panel
			p.Anchored = true
			p.Size = Vector3.new(3, 5, 3)
			p.Position = groundAt(def.at) + Vector3.new(0, 2.5, 0)
			p.Material = Enum.Material.Rock
			p.Color = Color3.fromRGB(110, 104, 120)
			p:SetAttribute("PLACEHOLDER", true)
			p:SetAttribute("Panel", panel)
			p:SetAttribute("Prompt", def.prompt)
			p:SetAttribute("Label", def.label)
			CollectionService:AddTag(p, TAG)
			p.Parent = Workspace:FindFirstChild("World") or Workspace
		end
	end
end

return Stations
