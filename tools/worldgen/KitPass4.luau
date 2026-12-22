--!strict
-- Forest kit pass 4 (2026-12-22): life veins that are part of the tree (tools/forestkit/veins3d.py). Each veined model
-- gets a Ridge, swollen bark like small roots grown along the trunk, and Vein01..Vein10, a rounded core that lies in the
-- cut along its crest, in bands so that light can travel through it (client Controllers/VeinPulse). Run in Studio Edit
-- mode after KitPass3; publishing the surfaces goes on for minutes.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local VEINS, TEXTURES = 126824485237944, 76016075948491
local CORE, CORE_GLOW = "rbxassetid://111383912311414", "rbxassetid://78419824551973"
-- plain white: without a roughness map Studio invents one, which shone as pale triangles in the bark
local MATT = "rbxassetid://125745837162124"
local CEDAR_RIDGE = 55.2902 -- height in studs: gives the scale of the file
local GREEN = Color3.fromRGB(52, 220, 158)

-- Studio uploads a texture pack for every new SurfaceAppearance and refuses when too many come at once; a surface
-- whose pack failed renders plain grey, in all its clones too. So publish them one by one, and again where it failed.
local function publish(kit: Instance)
	local failed, done = 0, 0
	kit:SetAttribute("PublishDone", false)
	local log = game:GetService("LogService").MessageOut:Connect(function(text)
		if string.find(text, "Failed to upload TexturePack", 1, true) then
			failed += 1
		end
	end)
	local seen: { [string]: SurfaceAppearance } = {}
	for _, old in kit:GetDescendants() do
		if old:IsA("SurfaceAppearance") then
			local mask = (old :: any).EmissiveMaskContent
			local key = old.ColorMap .. "|" .. tostring(mask and mask.Uri)
			local parent = old.Parent
			if not seen[key] then
				for try = 1, 6 do
					local before = failed
					local new: any = Instance.new("SurfaceAppearance")
					new.ColorMap = old.ColorMap
					new.EmissiveMaskContent = mask
					new.EmissiveTint = (old :: any).EmissiveTint
					new.EmissiveStrength = (old :: any).EmissiveStrength
					new.Color = old.Color
					new.RoughnessMap = if parent
							and parent.Parent
							and parent.Parent.Name == "WaterSheet"
						then ""
						else MATT
					new.Parent = parent
					old.Parent = nil
					old = new
					task.wait(4) -- a refusal is reported a few seconds late
					if failed == before then
						break
					end
					new.Parent = nil
					task.wait(15)
				end
				old.Parent = parent
				seen[key] = old
				done += 1
				kit:SetAttribute("Published", done)
			else
				local copy = seen[key]:Clone()
				old:Destroy()
				copy.Parent = parent
			end
		end
	end
	log:Disconnect()
	kit:SetAttribute("PublishDone", true)
	print("texture pack refusals, each retried:", failed)
end

return function(): string
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	local tex: { [string]: string } = {}
	local sheet = AssetService:LoadAssetAsync(TEXTURES)
	for _, d in sheet:GetDescendants() do
		if d:IsA("MeshPart") then
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			tex[d.Name] = if sa and sa.ColorMap ~= "" then sa.ColorMap else d.TextureID
		end
	end
	sheet:Destroy()
	local old = kit:FindFirstChild("GroundVein")
	if old then
		old:Destroy()
	end
	for _, m in kit:GetChildren() do
		for _, c in m:GetChildren() do
			if c.Name == "Ridge" or string.match(c.Name, "^Vein%d+$") or string.match(c.Name, "^Lav%d$") then
				c:Destroy()
			end
		end
		local halo = tex[m.Name .. "_Halo"]
		local trunk = m:FindFirstChild("Trunk")
		local sa: any = trunk and trunk:FindFirstChildOfClass("SurfaceAppearance")
		if halo and sa then
			sa.EmissiveMaskContent = Content.fromUri(halo)
			sa.EmissiveTint = GREEN
			sa.EmissiveStrength = 0
		end
	end
	local pack = AssetService:LoadAssetAsync(VEINS)
	local scale = (pack:FindFirstChild("Cedar_R", true) :: MeshPart).Size.Y / CEDAR_RIDGE
	local n = 0
	for _, src in pack:GetDescendants() do
		local name, sort = string.match(src.Name, "^(%a+)_([RV]%d*)$")
		local m = if name then kit:FindFirstChild(name) :: Model? else nil
		if name and sort and m and src:IsA("MeshPart") then
			local p = src:Clone()
			for _, c in p:GetChildren() do
				c:Destroy()
			end
			p.Size = src.Size / scale
			p.PivotOffset = CFrame.identity
			p.CFrame = m.WorldPivot * CFrame.new(src.Position / scale)
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			if sort == "R" then
				local trunk = m:FindFirstChild("Trunk") :: MeshPart
				p.Name = "Ridge"
				p.TextureID = trunk.TextureID;
				(trunk:FindFirstChildOfClass("SurfaceAppearance") :: SurfaceAppearance):Clone().Parent = p
			else
				p.Name = "Vein" .. string.sub(sort, 2)
				p.TextureID = CORE
				local sa: any = Instance.new("SurfaceAppearance")
				sa.ColorMap = CORE
				sa.EmissiveMaskContent = Content.fromUri(CORE_GLOW)
				sa.EmissiveTint = GREEN
				sa.EmissiveStrength = 0
				sa.Parent = p
			end
			p.Parent = m
			n += 1
		end
	end
	pack:Destroy()
	task.spawn(publish, kit) -- several minutes: wait for the kit's PublishDone before building
	return `vein parts={n}`
end
