--!strict
-- Forest kit pass 4 (2026-12-22): life veins that are part of the tree (tools/forestkit/veins3d.py). Each veined model
-- gets a Ridge, swollen bark like small roots grown along the trunk, and Vein01..Vein10, a rounded core that lies in the
-- cut along its crest, in bands so that light can travel through it (client Controllers/VeinPulse). Run in Studio Edit
-- mode after KitPass3; publishing the surfaces goes on for minutes.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local VEINS = 139789514451459
local BARK = { 115733432831513, 78090357257484 } -- final bark textures (tools/forestkit/barkfinal.py)
local CORE, CORE_GLOW = "rbxassetid://111383912311414", "rbxassetid://78419824551973"
-- plain white roughness for the ridges and the core
local MATT = "rbxassetid://125745837162124"
local CEDAR_RIDGE = 55.1209 -- height in studs: gives the scale of the file
local GREEN = Color3.fromRGB(52, 220, 158)
local RIDGE, RIDGE_GLOW = "rbxassetid://125965509753588", "rbxassetid://102622356006589"
-- trunk colour of each tree over the mean of the ridge bark (tools/forestkit/ridgetex.py)
local RIDGE_TINT: { [string]: Vector3 } = {
	AncientTree = Vector3.new(0.9, 0.81, 0.82),
	ArchC = Vector3.new(0.95, 0.89, 0.88),
	Ash = Vector3.new(0.98, 1.04, 1.25),
	BroadA = Vector3.new(0.92, 0.83, 0.84),
	BroadB = Vector3.new(0.93, 0.83, 0.84),
	Cedar = Vector3.new(0.84, 0.76, 0.87),
	CrookedA = Vector3.new(0.9, 0.83, 0.83),
	CrookedB = Vector3.new(0.91, 0.84, 0.84),
	Hawthorn = Vector3.new(0.76, 0.74, 0.78),
	LogA = Vector3.new(0.82, 0.81, 0.78),
	Oak = Vector3.new(0.83, 0.83, 0.82),
	RootArchA = Vector3.new(0.88, 0.82, 0.82),
	RootArchB = Vector3.new(0.87, 0.81, 0.81),
	Rowan = Vector3.new(0.84, 0.88, 1.11),
	Slim = Vector3.new(0.88, 0.75, 0.78),
	Snag = Vector3.new(0.88, 0.81, 0.81),
	Stilt = Vector3.new(0.99, 0.89, 0.9),
	Stump = Vector3.new(0.82, 0.8, 0.78),
	Tangle = Vector3.new(0.82, 0.8, 0.78),
	Twin = Vector3.new(0.9, 0.8, 0.82),
	WillowA = Vector3.new(0.89, 0.82, 0.82),
	WillowB = Vector3.new(0.9, 0.83, 0.83),
	WillowGrand = Vector3.new(0.89, 0.87, 0.91),
	Yew = Vector3.new(0.96, 0.76, 0.78),
}

-- A SurfaceAppearance shows its maps in game only once Studio has uploaded a texture pack for it, which Roblox allows a few
-- times a minute; without one it renders plain grey, in all its clones too. Scripts cannot read the pack's id, but the
-- saved form of the instance holds it.
local function unpackLz4(b: buffer, from: number, packed: number, size: number): string
	local out = buffer.create(size)
	local i, o, stop = from, 0, from + packed
	local function length(n: number): number
		if n == 15 then
			repeat
				local x = buffer.readu8(b, i)
				i += 1
				n += x
			until x ~= 255
		end
		return n
	end
	while i < stop do
		local token = buffer.readu8(b, i)
		i += 1
		local literals = length(token // 16)
		buffer.copy(out, o, b, i, literals)
		o += literals
		i += literals
		if i >= stop then
			break
		end
		local back = buffer.readu16(b, i)
		i += 2
		for _ = 1, length(token % 16) + 4 do
			buffer.writeu8(out, o, buffer.readu8(out, o - back))
			o += 1
		end
	end
	return buffer.tostring(out)
end

local function hasPack(sa: SurfaceAppearance): boolean
	local b = game:GetService("SerializationService"):SerializeInstancesAsync({ sa :: Instance })
	local i = 32 -- file header
	while i < buffer.len(b) do
		local kind = buffer.readstring(b, i, 4)
		local packed, size = buffer.readu32(b, i + 4), buffer.readu32(b, i + 8)
		i += 16
		if kind == "PROP" then
			local text = if packed == 0 then buffer.readstring(b, i, size) else unpackLz4(b, i, packed, size)
			if string.find(text, "TexturePackContent", 1, true) then
				return string.find(text, "rbxassetid://%d+") ~= nil
			end
		end
		i += if packed == 0 then size else packed
	end
	return false
end

local function keyOf(sa: SurfaceAppearance): string
	local mask = (sa :: any).EmissiveMaskContent
	return sa.ColorMap .. "|" .. tostring(mask and mask.Uri) .. "|" .. sa.RoughnessMap
end

local function publish(kit: Instance)
	kit:SetAttribute("PublishDone", false)
	local done: { [string]: SurfaceAppearance } = {}
	local todo: { SurfaceAppearance } = {}
	for _, d in kit:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			if d:GetAttribute("Packed") then
				done[keyOf(d)] = d
			else
				table.insert(todo, d)
			end
		end
	end
	local failed: { string } = {}
	for n, old in todo do
		local parent = old.Parent :: Instance
		local key = keyOf(old)
		for try = 1, 10 do
			if done[key] then
				break
			elseif try > 1 then
				task.wait(20) -- refused: too many this minute
			end
			local new: any = Instance.new("SurfaceAppearance")
			new.ColorMap = old.ColorMap
			new.EmissiveMaskContent = (old :: any).EmissiveMaskContent
			new.RoughnessMap = old.RoughnessMap
			new.Parent = parent
			for _ = 1, 8 do
				task.wait(1)
				if hasPack(new) then
					new:SetAttribute("Packed", true)
					done[key] = new:Clone()
					break
				end
			end
			new:Destroy()
		end
		if done[key] then
			local copy: any = done[key]:Clone()
			copy.Color = old.Color
			copy.EmissiveTint = (old :: any).EmissiveTint
			copy.EmissiveStrength = (old :: any).EmissiveStrength
			old:Destroy()
			copy.Parent = parent
		else
			table.insert(failed, (parent.Parent :: Instance).Name .. "." .. parent.Name)
		end
		kit:SetAttribute("PublishLeft", #todo - n)
	end
	kit:SetAttribute("PublishFailed", table.concat(failed, " "))
	kit:SetAttribute("PublishDone", true)
end

local function surface(p: MeshPart, colour: string, glow: string)
	local sa: any = Instance.new("SurfaceAppearance")
	sa.ColorMap = colour
	sa.EmissiveMaskContent = Content.fromUri(glow)
	sa.EmissiveTint = GREEN
	sa.EmissiveStrength = 0
	sa.RoughnessMap = MATT
	sa.Parent = p
end

return function(): string
	local kit = ServerStorage:FindFirstChild("ForestKit") :: Folder
	-- The bark uses a plain texture: Roblox failed to process about half of the texture packs, and those trunks turned
	-- grey for everybody. The textures have the bark tint baked in and no transparent holes.
	local bark: { [string]: string } = {}
	for _, id in BARK do
		local sheet = AssetService:LoadAssetAsync(id)
		for _, d in sheet:GetDescendants() do
			if d:IsA("MeshPart") then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				local name = string.match(d.Name, "^(%a+)_Bark$")
				if name then
					bark[name] = if sa and sa.ColorMap ~= "" then sa.ColorMap else d.TextureID
				end
			end
		end
		sheet:Destroy()
	end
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
		local trunk = m:FindFirstChild("Trunk") :: MeshPart?
		if trunk and bark[m.Name] then
			trunk.TextureID = bark[m.Name]
			for _, c in trunk:GetChildren() do
				if c:IsA("SurfaceAppearance") then
					c:Destroy()
				end
			end
		elseif trunk then
			warn("no bark texture for", m.Name)
		end
		if string.match(m.Name, "^Mush") then -- the same for the mushrooms, their light is painted in the texture
			for _, p in m:GetDescendants() do
				local sa = if p:IsA("MeshPart") then p:FindFirstChildOfClass("SurfaceAppearance") else nil
				if sa then
					(p :: MeshPart).TextureID = sa.ColorMap
					sa:Destroy()
				end
			end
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
				p.Name = "Ridge"
				p.TextureID = RIDGE
				p:SetAttribute("Tint", RIDGE_TINT[name])
				surface(p, RIDGE, RIDGE_GLOW)
			else
				p.Name = "Vein" .. string.sub(sort, 2)
				p.TextureID = CORE
				surface(p, CORE, CORE_GLOW)
			end
			p.Parent = m
			n += 1
		end
	end
	pack:Destroy()
	task.spawn(publish, kit) -- several minutes: wait for the kit's PublishDone before building
	return `vein parts={n}`
end
