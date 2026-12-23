--!strict
-- Owned and equipped weapons. Weapons are class-restricted; switching is blocked during combat (GDD §11).
-- Models: ReplicatedStorage.Assets.Weapons.<weaponId>, else .<weaponType>, else a low-poly one built from parts
-- here. Every model has its grip at the pivot, blade/shaft up +Y and its front/edge at -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.Combat)
local WeaponDefs = require(ReplicatedStorage.Shared.Content.Weapons)
local Forge = require(ReplicatedStorage.Shared.Logic.Forge)
local PlayerData = require(script.Parent.PlayerData)
local Wallet = require(script.Parent.Wallet)

local DEFAULT_WEAPON = "w_sword_starter"
local MODEL_NAME = "Weapon"

type WeaponDef = WeaponDefs.WeaponDef

local Weapons = {}

function Weapons.getEquipped(player: Player): WeaponDef
	local data = PlayerData.get(player)
	local id = data and data.equippedWeaponId
	return WeaponDefs[id or DEFAULT_WEAPON] or WeaponDefs[DEFAULT_WEAPON]
end

-- Stars 1..5 of an owned weapon (1 when it isn't owned).
function Weapons.stars(player: Player, weaponId: string): number
	local data = PlayerData.get(player)
	local rec = data and data.weapons[weaponId]
	return if rec then rec.stars or 1 else 1
end

-- Copies this weapon can still use on its way to five stars.
local function copiesWanted(stars: number): number
	local n = 0
	for s = stars, Forge.MaxStars - 1 do
		n += Forge.duplicatesFor(s) or 0
	end
	return n
end

-- Adds a weapon record, or a copy toward its next star. A copy no star needs any more turns into gold.
-- Returns whether the weapon is new, and the gold paid instead of a copy (0 = none).
function Weapons.grant(player: Player, weaponId: string): (boolean, number)
	local data = PlayerData.get(player)
	local def = WeaponDefs[weaponId]
	if not data or not def then
		return false, 0
	end
	local rec = data.weapons[weaponId]
	if not rec then
		data.weapons[weaponId] = { w = weaponId, stars = 1, dupes = 0, t = os.time() }
		return true, 0
	end
	local dupes = rec.dupes or 0
	if dupes >= copiesWanted(rec.stars or 1) then
		return false, Wallet.add(player, "gold", CombatConfig.SpareCopyGold[def.rarity] or 0)
	end
	rec.dupes = dupes + 1
	return false, 0
end

-- Models -------------------------------------------------------------------------------------------------

local WOOD = Color3.fromRGB(92, 64, 46)
local DARK = Color3.fromRGB(52, 40, 44)
local STEEL = Color3.fromRGB(176, 182, 202)
local BONE = Color3.fromRGB(222, 214, 192)
local LEAF = Color3.fromRGB(96, 130, 78)

type Look = "wood" | "dark" | "steel" | "bone" | "leaf" | "tint" | "glow"
type Piece = {
	size: Vector3,
	at: CFrame,
	look: Look,
	shape: ("Block" | "Ball" | "Wedge")?,
}

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local v3 = Vector3.new

-- Low-poly shapes per type. "tint" takes the weapon's colour softened, "glow" its full colour with a dim light.
local SHAPES: { [string]: { Piece } } = {
	sword = {
		{ size = v3(0.28, 1.1, 0.28), at = at(0, 0, 0), look = "wood" },
		{ size = v3(0.4, 0.3, 0.4), at = at(0, -0.65, 0, 45), look = "tint" },
		{ size = v3(0.28, 0.24, 1.3), at = at(0, 0.65, 0), look = "dark" },
		{ size = v3(0.14, 2.9, 0.5), at = at(0, 2.15, 0), look = "steel" },
		{ size = v3(0.14, 0.6, 0.5), at = at(0, 3.9, 0), look = "steel", shape = "Wedge" },
		{ size = v3(0.17, 2.2, 0.12), at = at(0, 1.9, 0), look = "tint" },
	},
	greatsword = {
		{ size = v3(0.34, 1.8, 0.34), at = at(0, 0, 0), look = "wood" },
		{ size = v3(0.55, 0.45, 0.55), at = at(0, -1.05, 0, 45), look = "tint" },
		{ size = v3(0.4, 0.35, 1.9), at = at(0, 1.05, 0), look = "dark" },
		{ size = v3(0.22, 4.2, 0.95), at = at(0, 3.3, 0), look = "steel" },
		{ size = v3(0.22, 0.95, 0.95), at = at(0, 5.85, 0), look = "steel", shape = "Wedge" },
		{ size = v3(0.26, 3.4, 0.2), at = at(0, 3, 0), look = "tint" },
	},
	axe = {
		{ size = v3(0.3, 3.6, 0.3), at = at(0, 1, 0), look = "wood" },
		{ size = v3(0.36, 0.7, 0.4), at = at(0, 2.4, 0), look = "dark" },
		{ size = v3(0.2, 1, 0.7), at = at(0, 2.4, -0.5), look = "steel" },
		{ size = v3(0.16, 1.8, 0.35), at = at(0, 2.4, -0.95), look = "steel" },
		{ size = v3(0.12, 1.9, 0.1), at = at(0, 2.4, -1.15), look = "tint" },
		{ size = v3(0.2, 0.5, 0.5), at = at(0, 2.4, 0.4, 45), look = "tint" },
	},
	mace = {
		{ size = v3(0.3, 2.8, 0.3), at = at(0, 0.8, 0), look = "wood" },
		{ size = v3(0.95, 0.95, 0.95), at = at(0, 2.6, 0, 0, 45), look = "steel" },
		{ size = v3(1.3, 0.4, 0.4), at = at(0, 2.6, 0), look = "tint" },
		{ size = v3(0.4, 0.4, 1.3), at = at(0, 2.6, 0), look = "tint" },
		{ size = v3(0.18, 0.9, 0.18), at = at(0.35, 3.35, 0, 0, 0, -25), look = "bone" },
		{ size = v3(0.18, 0.9, 0.18), at = at(-0.35, 3.35, 0, 0, 0, 25), look = "bone" },
	},
	dagger = {
		{ size = v3(0.24, 0.75, 0.24), at = at(0, 0, 0), look = "dark" },
		{ size = v3(0.24, 0.18, 0.75), at = at(0, 0.45, 0), look = "tint" },
		{ size = v3(0.12, 1.1, 0.36), at = at(0, 1.05, 0), look = "steel" },
		{ size = v3(0.12, 0.5, 0.36), at = at(0, 1.85, 0), look = "steel", shape = "Wedge" },
	},
	wand = {
		{ size = v3(0.22, 1.3, 0.22), at = at(0, 0.2, 0), look = "wood" },
		{ size = v3(0.18, 0.9, 0.18), at = at(0, 1.2, -0.08, 12), look = "wood" },
		{ size = v3(0.12, 0.45, 0.12), at = at(0.12, 1.65, -0.1, 0, 0, -30), look = "wood" },
		{ size = v3(0.42, 0.42, 0.42), at = at(0, 1.85, -0.18, 45, 45), look = "glow" },
	},
	staff = {
		{ size = v3(0.28, 4.8, 0.28), at = at(0, 0.6, 0), look = "wood" },
		{ size = v3(0.2, 1.1, 0.2), at = at(0, 3.3, 0.35, -28), look = "wood" },
		{ size = v3(0.2, 1.1, 0.2), at = at(0, 3.3, -0.35, 28), look = "wood" },
		{ size = v3(0.34, 0.5, 0.34), at = at(0, 1.2, 0), look = "leaf" },
		{ size = v3(0.75, 0.75, 0.75), at = at(0, 3.65, 0, 45, 45), look = "glow" },
	},
	warstaff = {
		{ size = v3(0.32, 5, 0.32), at = at(0, 0.4, 0), look = "dark" },
		{ size = v3(0.4, 0.5, 0.4), at = at(0, 1.7, 0), look = "tint" },
		{ size = v3(0.18, 1.5, 0.55), at = at(0, 3.4, -0.2, 14), look = "steel" },
		{ size = v3(0.18, 0.6, 0.55), at = at(0, 4.4, -0.45, 14), look = "steel", shape = "Wedge" },
		{ size = v3(0.4, 0.4, 0.4), at = at(0, 2.75, 0.2, 45, 45), look = "glow" },
		{ size = v3(0.24, 0.8, 0.24), at = at(0, -2.4, 0), look = "steel" },
	},
	bow = {
		{ size = v3(0.28, 0.9, 0.34), at = at(0, 0, 0), look = "dark" },
		{ size = v3(0.2, 1.3, 0.24), at = at(0, 1, 0.12, 14), look = "wood" },
		{ size = v3(0.2, 1.3, 0.24), at = at(0, -1, 0.12, -14), look = "wood" },
		{ size = v3(0.16, 0.8, 0.2), at = at(0, 1.95, 0.5, 34), look = "tint" },
		{ size = v3(0.16, 0.8, 0.2), at = at(0, -1.95, 0.5, -34), look = "tint" },
		{ size = v3(0.05, 4.4, 0.05), at = at(0, 0, 0.72), look = "bone" },
	},
	greatbow = {
		{ size = v3(0.36, 1.2, 0.42), at = at(0, 0, 0), look = "dark" },
		{ size = v3(0.28, 1.9, 0.32), at = at(0, 1.45, 0.16, 12), look = "wood" },
		{ size = v3(0.28, 1.9, 0.32), at = at(0, -1.45, 0.16, -12), look = "wood" },
		{ size = v3(0.24, 1.2, 0.28), at = at(0, 2.8, 0.65, 32), look = "tint" },
		{ size = v3(0.24, 1.2, 0.28), at = at(0, -2.8, 0.65, -32), look = "tint" },
		{ size = v3(0.06, 6.5, 0.06), at = at(0, 0, 0.95), look = "bone" },
	},
	-- the stock lies along +Y (forward when the arm hangs or aims), limbs across X
	crossbow = {
		{ size = v3(0.34, 2.6, 0.4), at = at(0, 0.6, 0), look = "wood" },
		{ size = v3(0.3, 0.7, 0.3), at = at(0, -0.1, 0.4, 20), look = "dark" },
		{ size = v3(1.2, 0.22, 0.2), at = at(0.55, 1.65, 0, 0, 0, -16), look = "tint" },
		{ size = v3(1.2, 0.22, 0.2), at = at(-0.55, 1.65, 0, 0, 0, 16), look = "tint" },
		{ size = v3(2.1, 0.05, 0.05), at = at(0, 1.2, 0), look = "bone" },
		{ size = v3(0.12, 1.5, 0.12), at = at(0, 1.4, -0.25), look = "steel" },
	},
	-- floats above the open palm
	skull = {
		{ size = v3(0.95, 0.85, 1), at = at(0, 1.25, 0), look = "bone" },
		{ size = v3(0.6, 0.35, 0.6), at = at(0, 0.75, -0.18), look = "bone" },
		{ size = v3(0.24, 0.24, 0.12), at = at(0.22, 1.2, -0.48), look = "glow" },
		{ size = v3(0.24, 0.24, 0.12), at = at(-0.22, 1.2, -0.48), look = "glow" },
		{ size = v3(0.14, 0.7, 0.14), at = at(0.38, 1.85, 0.05, 0, 0, -28), look = "tint" },
		{ size = v3(0.14, 0.7, 0.14), at = at(-0.38, 1.85, 0.05, 0, 0, 28), look = "tint" },
	},
}

local function prepare(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function buildModel(def: WeaponDef): Model
	local model = Instance.new("Model")
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.1, 0.1, 0.1)
	grip.Transparency = 1
	grip.Parent = model
	model.PrimaryPart = grip
	local lit = false
	for i, piece in SHAPES[def.weaponType] or SHAPES.sword do
		local p: BasePart
		if piece.shape == "Wedge" then
			p = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			if piece.shape == "Ball" then
				block.Shape = Enum.PartType.Ball
			end
			block.TopSurface = Enum.SurfaceType.Smooth
			block.BottomSurface = Enum.SurfaceType.Smooth
			p = block
		end
		p.Name = `{piece.look}{i}`
		p.Size = piece.size
		p.CFrame = piece.at
		p.Material = Enum.Material.SmoothPlastic
		if piece.look == "wood" then
			p.Color = WOOD
		elseif piece.look == "dark" then
			p.Color = DARK
		elseif piece.look == "steel" then
			p.Color = STEEL:Lerp(def.fxColor, 0.18)
		elseif piece.look == "bone" then
			p.Color = BONE
		elseif piece.look == "leaf" then
			p.Color = LEAF
		elseif piece.look == "tint" then
			p.Color = def.fxColor:Lerp(DARK, 0.35)
		else
			p.Color = def.fxColor
			if not lit then -- one dim light per weapon, no Neon (it blooms white at night)
				lit = true
				local light = Instance.new("PointLight")
				light.Color = def.fxColor
				light.Range = 7
				light.Brightness = 0.6
				light.Parent = p
			end
		end
		p.Parent = model
	end
	return model
end

-- The library model for this weapon as a Model, or nil when there is none.
local function assetModel(def: WeaponDef): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Weapons")
	if not lib then
		return nil
	end
	for _, name in { def.id, def.weaponType } do
		local source = lib:FindFirstChild(name)
		if source and source:IsA("Model") and source:FindFirstChildWhichIsA("BasePart", true) then
			return source:Clone()
		elseif source and source:IsA("BasePart") then
			local model = Instance.new("Model")
			local part = source:Clone()
			part.Parent = model
			model.PrimaryPart = part
			return model
		end
	end
	return nil
end

-- Bows are held in the left hand (the right one draws); everything else in the right.
local LEFT_HAND = { bow = true, greatbow = true }

local equipToken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function Weapons.equip(player: Player, char: Model)
	local token = (equipToken[char] or 0) + 1
	equipToken[char] = token
	local def = Weapons.getEquipped(player)
	local handName = if LEFT_HAND[def.weaponType] then "LeftHand" else "RightHand"
	local hand = char:WaitForChild(handName, 5) :: BasePart?
	if not hand or equipToken[char] ~= token then
		return -- another switch happened while waiting
	end
	local old = char:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	local model = assetModel(def) or buildModel(def)
	model.Name = MODEL_NAME
	model:SetAttribute("WeaponId", def.id)
	local handle = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	-- +Y runs forward out of a hanging hand, so it points up when the forearm is raised
	local held = CFrame.new(0, -0.2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	model:PivotTo(hand.CFrame * held)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			prepare(d)
			if d ~= handle then
				weld(handle, d)
			end
		end
	end
	-- a plain Weld, because each client turns the weapon a little in the fist (Controllers/WeaponAnim)
	local grip = Instance.new("Weld")
	grip.Name = "HandGrip"
	grip.C0 = held
	grip.C1 = handle.CFrame:ToObjectSpace(model:GetPivot())
	grip.Part0 = hand
	grip.Part1 = handle
	grip.Parent = handle
	model.Parent = char
	char:SetAttribute("WeaponId", def.id)
end

return Weapons
