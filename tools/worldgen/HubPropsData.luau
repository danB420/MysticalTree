--!strict
-- The hub's natural props (tools/hubkit/hubprops*.py): what each one is made of, where it can be bumped into, its lights
-- and useful spots. The table between the marks is written by `hubprops.py pack`; do not edit it by hand.
-- Every prop stands on y = 0 with its front towards -Z (LookVector). Run in Studio Edit mode:
--   local lib = HubProps.kit({ fbx = <HubProps.fbx asset id>, atlas = "rbxassetid://<HubProps_Atlas.png>" })
-- leaves one Model per prop in ServerStorage.HubKit, pivot on the ground: clone it and PivotTo.
-- Spots become Attachments of the invisible part "Spots" (Interact = where a player stands to use it).

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

export type MeshDef = {
	mesh: string,
	name: string,
	texture: string, -- bark | leaf | atlas
	glow: boolean?,
	water: boolean?,
	at: Vector3, -- middle of the mesh
	size: Vector3,
	joint: Vector3?, -- moving part: turns round this point
	weldTo: string?, -- moving part: hangs on this one
}
export type Solid = {
	shape: string,
	size: Vector3?,
	cframe: CFrame?,
	radius: number?,
	height: number?,
	at: Vector3?,
}
export type Light = { at: Vector3, color: Color3, range: number, brightness: number }
export type Prop = {
	parts: { MeshDef },
	collision: { Solid },
	lights: { Light },
	spots: { [string]: Vector3 },
	sign: Vector2?, -- size of the writing surface at spots.Sign
}

local HubProps = {}

local TEXTURE = {
	bark = "rbxassetid://135150275185745", -- the forest's tiled bark; colour, moss and shade are in the mesh corners
	leaf = "rbxassetid://111555468863760", -- the forest's leaf atlas
}
local GLOW_TINT = Color3.fromRGB(190, 190, 190) -- textured Neon is only unlit; the grey keeps it calm at night

--#DATA
HubProps.Props = {
	Market = {
		parts = {
			{
				mesh = "Market_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.912, 10.811, 2.206),
				size = Vector3.new(31.954, 24.621, 29.884),
			},
			{
				mesh = "Market_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-4.488, 6.658, 0.032),
				size = Vector3.new(30.12, 14.491, 33.131),
			},
			{
				mesh = "Market_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.986, 13.623, -1.491),
				size = Vector3.new(37.419, 29.748, 26.65),
			},
			{
				mesh = "Market_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(-0.1, 7.654, -1.788),
				size = Vector3.new(11.794, 8.192, 18.577),
			},
		},
		collision = {
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(-7.972, 7, -7.434) * CFrame.Angles(0, 2.391, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(-10.457, 7, -3.078) * CFrame.Angles(0, 2.855, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(-10.728, 7, 1.93) * CFrame.Angles(0, 3.32, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(-8.728, 7, 6.529) * CFrame.Angles(0, 3.784, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(-4.881, 7, 9.746) * CFrame.Angles(0, 4.248, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(0, 7, 10.9) * CFrame.Angles(0, 4.712, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(4.881, 7, 9.746) * CFrame.Angles(0, 5.177, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(8.728, 7, 6.529) * CFrame.Angles(0, 5.641, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(10.728, 7, 1.93) * CFrame.Angles(0, 6.105, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(10.457, 7, -3.078) * CFrame.Angles(0, 6.569, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(4, 14, 5.6),
				cframe = CFrame.new(7.972, 7, -7.434) * CFrame.Angles(0, 7.034, 0),
			},
			{ shape = "Box", size = Vector3.new(18, 3.5, 3), cframe = CFrame.new(0, 1.75, -10.8) },
			{ shape = "Box", size = Vector3.new(17, 1, 17), cframe = CFrame.new(0, 14.3, 0) },
		},
		lights = {
			{ at = Vector3.new(0, 9, -6), color = Color3.fromRGB(255, 214, 148), range = 20, brightness = 1 },
		},
		spots = {
			Interact = Vector3.new(0, 3, -14.5),
		},
	},
	Forge = {
		parts = {
			{
				mesh = "Forge_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(0.286, 9.869, 0.874),
				size = Vector3.new(27.009, 22.561, 26.794),
			},
			{
				mesh = "Forge_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.05, 7.681, -1.452),
				size = Vector3.new(26.991, 16.896, 21.115),
			},
			{
				mesh = "Forge_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-0.666, 12.411, 0.167),
				size = Vector3.new(29.072, 24.822, 22.492),
			},
			{
				mesh = "Forge_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(-0.043, 4.211, -1.655),
				size = Vector3.new(6.624, 5.577, 6.112),
			},
		},
		collision = {
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(-6.932, 5.5, -0.974) * CFrame.Angles(0, 3.002, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(-6.062, 5.5, 3.5) * CFrame.Angles(0, 3.665, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(-2.394, 5.5, 6.578) * CFrame.Angles(0, 4.363, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(2.394, 5.5, 6.578) * CFrame.Angles(0, 5.061, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(6.062, 5.5, 3.5) * CFrame.Angles(0, 5.76, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(6, 11, 6.5),
				cframe = CFrame.new(6.932, 5.5, -0.974) * CFrame.Angles(0, 0.14, 0),
			},
			{ shape = "Cylinder", radius = 5.2, height = 2, at = Vector3.new(0, 1, -1.2) },
			{
				shape = "Box",
				size = Vector3.new(5.6, 3.6, 2.4),
				cframe = CFrame.new(8.1, 1.8, -9.2) * CFrame.Angles(0, -0.419, 0),
			},
			{ shape = "Cylinder", radius = 2.3, height = 2.3, at = Vector3.new(-8, 1.15, -7.6) },
		},
		lights = {
			{
				at = Vector3.new(0, 4.2, -3.2),
				color = Color3.fromRGB(255, 154, 74),
				range = 26,
				brightness = 1.6,
			},
		},
		spots = {
			Interact = Vector3.new(0, 3, -10),
			Fire = Vector3.new(0, 3.2, -1.2),
			Anvil = Vector3.new(7.6, 3.6, -9.2),
		},
	},
	Vault = {
		parts = {
			{
				mesh = "Vault_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(0.144, 6.294, 1.438),
				size = Vector3.new(29.151, 15.222, 25.082),
			},
			{
				mesh = "Vault_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.177, 6.361, 1.124),
				size = Vector3.new(20.677, 13.677, 21.845),
			},
			{
				mesh = "Vault_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.596, 4.089, 0.159),
				size = Vector3.new(24.634, 8.213, 26.969),
			},
			{
				mesh = "Vault_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(0, 7.075, -2.05),
				size = Vector3.new(11.473, 11.05, 11.486),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 8, height = 1.6, at = Vector3.new(0, 0.8, 0) },
			{ shape = "Cylinder", radius = 6.2, height = 11, at = Vector3.new(0, 5.5, 0) },
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(5.664, 1.4, -7.25) * CFrame.Angles(0, 0.908, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(-5.664, 1.4, -7.25) * CFrame.Angles(0, 2.234, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(-9.2, 1.4, 0) * CFrame.Angles(0, 3.142, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(-5.664, 1.4, 7.25) * CFrame.Angles(0, 4.049, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(4.033, 1.4, 8.269) * CFrame.Angles(0, 5.166, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(5, 2.8, 2.2),
				cframe = CFrame.new(9.11, 1.4, 1.28) * CFrame.Angles(0, 6.144, 0),
			},
		},
		lights = {
			{
				at = Vector3.new(0, 7, 0),
				color = Color3.fromRGB(255, 226, 168),
				range = 24,
				brightness = 1.1,
			},
		},
		spots = {
			Interact = Vector3.new(0, 3, -10),
		},
	},
	Wayfinder = {
		parts = {
			{
				mesh = "Wayfinder_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.224, 6.588, 0.32),
				size = Vector3.new(18.585, 15.774, 18.846),
			},
			{
				mesh = "Wayfinder_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(0.366, 6.296, -0.282),
				size = Vector3.new(16.997, 14.609, 16.222),
			},
			{
				mesh = "Wayfinder_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-2.117, 6.897, -0.446),
				size = Vector3.new(16.059, 13.794, 20.31),
			},
			{
				mesh = "Wayfinder_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(0.373, 7.355, -2.066),
				size = Vector3.new(4.627, 8.225, 0.082),
			},
		},
		collision = {
			{ shape = "Box", size = Vector3.new(7.4, 13, 4.6), cframe = CFrame.new(0.4, 6.4, 0) },
		},
		lights = {
			{
				at = Vector3.new(0.4, 7.4, -3.8),
				color = Color3.fromRGB(143, 230, 220),
				range = 16,
				brightness = 0.9,
			},
		},
		spots = {
			Interact = Vector3.new(0, 3, -7),
			Swirl = Vector3.new(0.45, 7.4, -2.076),
		},
	},
	ElderRowan = {
		parts = {
			{
				mesh = "ElderRowan_Head",
				name = "Head",
				texture = "atlas",
				at = Vector3.new(0.007, 5.447, -0.23),
				size = Vector3.new(3.264, 4.219, 2.066),
				joint = Vector3.new(0, 4.62, -0.12),
				weldTo = "Body",
			},
			{
				mesh = "ElderRowan_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(1.47, 7.01, -1.14),
				size = Vector3.new(0.378, 0.58, 0.393),
				weldTo = "ArmR",
			},
			{
				mesh = "ElderRowan_Body",
				name = "Body",
				texture = "atlas",
				at = Vector3.new(-0.078, 2.306, -0.224),
				size = Vector3.new(3.81, 4.887, 3.592),
			},
			{
				mesh = "ElderRowan_ArmR",
				name = "ArmR",
				texture = "atlas",
				at = Vector3.new(1.318, 3.818, -0.565),
				size = Vector3.new(1.424, 7.608, 2.075),
				joint = Vector3.new(0.92, 4.12, -0.05),
				weldTo = "Body",
			},
			{
				mesh = "ElderRowan_ArmL",
				name = "ArmL",
				texture = "atlas",
				at = Vector3.new(-1.184, 3.494, -0.526),
				size = Vector3.new(1.165, 1.813, 2.044),
				joint = Vector3.new(-0.92, 4.12, -0.05),
				weldTo = "Body",
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 1.7, height = 6, at = Vector3.new(0, 3, 0) },
		},
		lights = {
			{
				at = Vector3.new(1.45, 7, -1.14),
				color = Color3.fromRGB(143, 230, 220),
				range = 9,
				brightness = 0.7,
			},
		},
		spots = {
			Interact = Vector3.new(0, 3, -5),
		},
	},
	RootBridge = {
		parts = {
			{
				mesh = "RootBridge_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.042, -1.554, -0.021),
				size = Vector3.new(42.137, 19.045, 76.949),
			},
			{
				mesh = "RootBridge_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.105, 3.226, -0.212),
				size = Vector3.new(41.306, 7.584, 72.121),
			},
			{
				mesh = "RootBridge_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.12, 2.217, -0.196),
				size = Vector3.new(41.06, 8.483, 70.584),
			},
			{
				mesh = "RootBridge_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(0, 5.15, -1.5),
				size = Vector3.new(28.32, 1.26, 15.97),
			},
		},
		collision = {
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.211),
				cframe = CFrame.new(0, -0.56, 29.858) * CFrame.Angles(0.142, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.189),
				cframe = CFrame.new(0, 0.21, 23.886) * CFrame.Angles(0.114, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.172),
				cframe = CFrame.new(0, 0.809, 17.914) * CFrame.Angles(0.086, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.16),
				cframe = CFrame.new(0, 1.236, 11.943) * CFrame.Angles(0.057, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.152),
				cframe = CFrame.new(0, 1.493, 5.971) * CFrame.Angles(0.029, 0, 0),
			},
			{ shape = "Box", size = Vector3.new(26, 2, 6.15), cframe = CFrame.new(0, 1.579, 0) },
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.152),
				cframe = CFrame.new(0, 1.493, -5.971) * CFrame.Angles(-0.029, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.16),
				cframe = CFrame.new(0, 1.236, -11.943) * CFrame.Angles(-0.057, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.172),
				cframe = CFrame.new(0, 0.809, -17.914) * CFrame.Angles(-0.086, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.189),
				cframe = CFrame.new(0, 0.21, -23.886) * CFrame.Angles(-0.114, 0, 0),
			},
			{
				shape = "Box",
				size = Vector3.new(26, 2, 6.211),
				cframe = CFrame.new(0, -0.56, -29.858) * CFrame.Angles(-0.142, 0, 0),
			},
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 2.26, 27) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 3.373, 16.2) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 3.93, 5.4) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 3.93, -5.4) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 3.373, -16.2) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(-13.9, 2.26, -27) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 2.26, 27) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 3.373, 16.2) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 3.93, 5.4) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 3.93, -5.4) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 3.373, -16.2) },
			{ shape = "Box", size = Vector3.new(2.4, 4.4, 11.2), cframe = CFrame.new(13.9, 2.26, -27) },
		},
		lights = {
			{
				at = Vector3.new(14, 4, 6),
				color = Color3.fromRGB(255, 226, 168),
				range = 12,
				brightness = 0.7,
			},
			{
				at = Vector3.new(-14, 4, -9),
				color = Color3.fromRGB(255, 226, 168),
				range = 12,
				brightness = 0.7,
			},
		},
		spots = {},
	},
	ArchRoot = {
		parts = {
			{
				mesh = "ArchRoot_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.473, 9.768, 0.07),
				size = Vector3.new(38.449, 23.564, 14.851),
			},
			{
				mesh = "ArchRoot_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.154, 1.128, -0.016),
				size = Vector3.new(35.449, 3.184, 7.348),
			},
			{
				mesh = "ArchRoot_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-0.311, 11.378, -0.436),
				size = Vector3.new(35.468, 22.757, 9.759),
			},
		},
		collision = {
			{ shape = "Box", size = Vector3.new(5, 9.6, 5), cframe = CFrame.new(-12.2, 4, 0) },
			{ shape = "Box", size = Vector3.new(4.6, 9.6, 4.8), cframe = CFrame.new(11.4, 4, 0) },
			{ shape = "Box", size = Vector3.new(5, 6, 4), cframe = CFrame.new(-8.6, 12, 0) },
			{ shape = "Box", size = Vector3.new(15, 3.4, 4), cframe = CFrame.new(0, 16.4, -0.5) },
			{ shape = "Box", size = Vector3.new(4.4, 6, 4), cframe = CFrame.new(9, 11.6, 0.2) },
		},
		lights = {},
		spots = {},
	},
	ArchStone = {
		parts = {
			{
				mesh = "ArchStone_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.011, 7.258, -0.423),
				size = Vector3.new(29.29, 17.719, 8.084),
			},
			{
				mesh = "ArchStone_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-0.159, 8.387, -0.631),
				size = Vector3.new(29.086, 16.775, 12.224),
			},
		},
		collision = {
			{ shape = "Box", size = Vector3.new(5.4, 9.6, 5), cframe = CFrame.new(-8.8, 4.6, 0) },
			{ shape = "Box", size = Vector3.new(5.4, 9.6, 5), cframe = CFrame.new(8.3, 4.6, 0) },
			{ shape = "Box", size = Vector3.new(5, 5, 4.4), cframe = CFrame.new(-5.8, 11.4, 0) },
			{ shape = "Box", size = Vector3.new(5, 5, 4.4), cframe = CFrame.new(5.6, 11.6, 0) },
			{ shape = "Box", size = Vector3.new(8, 4.6, 4.4), cframe = CFrame.new(0, 13.8, 0) },
		},
		lights = {},
		spots = {},
	},
	LanternA = {
		parts = {
			{
				mesh = "LanternA_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.489, 4.778, -0.005),
				size = Vector3.new(7.158, 11.2, 3.999),
			},
			{
				mesh = "LanternA_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.178, 4.299, -0.672),
				size = Vector3.new(8.016, 9.114, 2.74),
			},
			{
				mesh = "LanternA_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-1.205, 5.705, -0.437),
				size = Vector3.new(7.3, 11.409, 3.894),
			},
			{
				mesh = "LanternA_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(3.034, 6.64, -0.1),
				size = Vector3.new(1.293, 1.68, 1.326),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 0.7, height = 8, at = Vector3.new(-2.2, 4, 0) },
		},
		lights = {
			{
				at = Vector3.new(3, 6.565, -0.1),
				color = Color3.fromRGB(255, 224, 160),
				range = 22,
				brightness = 1.1,
			},
		},
		spots = {
			Glow = Vector3.new(3, 6.565, -0.1),
		},
	},
	LanternB = {
		parts = {
			{
				mesh = "LanternB_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-1.343, 4.237, 0.066),
				size = Vector3.new(5.159, 10.256, 3.191),
			},
			{
				mesh = "LanternB_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-2.683, 3.748, -0.703),
				size = Vector3.new(3.958, 8.217, 2.67),
			},
			{
				mesh = "LanternB_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-0.19, 5.381, -0.222),
				size = Vector3.new(5.708, 10.761, 3.577),
			},
			{
				mesh = "LanternB_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(-3.869, 5.91, -0.1),
				size = Vector3.new(1.186, 1.54, 1.217),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 0.7, height = 8, at = Vector3.new(-1.4, 4, 0) },
		},
		lights = {
			{
				at = Vector3.new(-3.9, 5.842, -0.1),
				color = Color3.fromRGB(255, 224, 160),
				range = 22,
				brightness = 1.1,
			},
		},
		spots = {
			Glow = Vector3.new(-3.9, 5.842, -0.1),
		},
	},
	ClaimPost = {
		parts = {
			{
				mesh = "ClaimPost_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(0.062, 3.373, 0.291),
				size = Vector3.new(4.688, 8.397, 4.704),
			},
			{
				mesh = "ClaimPost_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(0, 2.948, -0.508),
				size = Vector3.new(4.5, 6.304, 0.979),
			},
			{
				mesh = "ClaimPost_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(-0.042, 3.842, -0.128),
				size = Vector3.new(3.842, 7.484, 2.675),
			},
			{
				mesh = "ClaimPost_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(-0.42, 7.23, -0.52),
				size = Vector3.new(0.454, 0.7, 0.471),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 0.9, height = 6, at = Vector3.new(0, 3, 0.4) },
		},
		lights = {
			{
				at = Vector3.new(-0.45, 7.2, -0.55),
				color = Color3.fromRGB(143, 230, 220),
				range = 8,
				brightness = 0.5,
			},
		},
		spots = {
			Sign = Vector3.new(0, 4.2, -0.62),
		},
		sign = Vector2.new(3, 1.9),
	},
	IncomeBowl = {
		parts = {
			{
				mesh = "IncomeBowl_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(-0.183, 1.259, -0.006),
				size = Vector3.new(4.433, 4.195, 4.583),
			},
			{
				mesh = "IncomeBowl_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(-0.15, 3.05, 0),
				size = Vector3.new(4.6, 1.9, 4.66),
			},
			{
				mesh = "IncomeBowl_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.259, 0.312, -0.186),
				size = Vector3.new(4.255, 0.453, 4.37),
			},
			{
				mesh = "IncomeBowl_Glow",
				name = "Glow",
				texture = "atlas",
				glow = true,
				at = Vector3.new(0.043, 2.975, 0.086),
				size = Vector3.new(1.061, 0.35, 1.03),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 1.5, height = 3, at = Vector3.new(0, 1.5, 0) },
		},
		lights = {
			{
				at = Vector3.new(0, 3.6, 0),
				color = Color3.fromRGB(255, 226, 168),
				range = 8,
				brightness = 0.5,
			},
		},
		spots = {
			Gold = Vector3.new(0, 2.8, 0),
		},
	},
	Cascade = {
		parts = {
			{
				mesh = "Cascade_Water",
				name = "Water",
				texture = "atlas",
				water = true,
				at = Vector3.new(0, 2.554, -0.25),
				size = Vector3.new(10, 5.066, 20.5),
			},
			{
				mesh = "Cascade_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(0.129, 1.87, -1.094),
				size = Vector3.new(24.942, 8.371, 19.896),
			},
			{
				mesh = "Cascade_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.405, 4.843, 0.37),
				size = Vector3.new(20.697, 4.487, 11.059),
			},
		},
		collision = {
			{ shape = "Box", size = Vector3.new(6, 7.4, 6.6), cframe = CFrame.new(-7.6, 2, 5) },
			{ shape = "Box", size = Vector3.new(6, 7, 7), cframe = CFrame.new(7.8, 2, 5.4) },
			{ shape = "Box", size = Vector3.new(4.6, 4.6, 5), cframe = CFrame.new(-6.8, 0.8, -1.6) },
			{ shape = "Box", size = Vector3.new(4.6, 4.4, 5), cframe = CFrame.new(6.6, 0.8, -1.4) },
			{ shape = "Box", size = Vector3.new(10, 5.6, 6), cframe = CFrame.new(0, 1.6, 5.6) },
			{ shape = "Box", size = Vector3.new(10, 4, 5.6), cframe = CFrame.new(0, 0, -0.4) },
		},
		lights = {},
		spots = {
			Mist = Vector3.new(0, 0.6, -3.8),
		},
	},
	GoldenAppleTree = {
		parts = {
			{
				mesh = "GoldenAppleTree_Wood",
				name = "Wood",
				texture = "bark",
				at = Vector3.new(0.302, 7.844, -0.199),
				size = Vector3.new(16.197, 17.589, 15.676),
			},
			{
				mesh = "GoldenAppleTree_Rock",
				name = "Rock",
				texture = "atlas",
				at = Vector3.new(0.328, 0.466, 0.477),
				size = Vector3.new(11.188, 1.925, 9.402),
			},
			{
				mesh = "GoldenAppleTree_Leaf",
				name = "Leaf",
				texture = "leaf",
				at = Vector3.new(0.188, 10.054, -0.247),
				size = Vector3.new(24.688, 20.107, 24.227),
			},
			{
				mesh = "GoldenAppleTree_Apples",
				name = "Apples",
				texture = "atlas",
				at = Vector3.new(0.377, 13.412, -0.123),
				size = Vector3.new(24.942, 6.248, 24.383),
			},
		},
		collision = {
			{ shape = "Cylinder", radius = 2, height = 10, at = Vector3.new(0.3, 5, 0) },
		},
		lights = {
			{
				at = Vector3.new(0, 11.5, 0),
				color = Color3.fromRGB(255, 212, 106),
				range = 18,
				brightness = 0.6,
			},
		},
		spots = {
			Interact = Vector3.new(0, 3, -5),
		},
	},
} :: { [string]: Prop }
--#END

local function ghost(parent: Instance, name: string, size: Vector3, cf: CFrame, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide, p.CanQuery, p.CanTouch = collide, collide, false
	p.Parent = parent
	return p
end

local function build(
	name: string,
	prop: Prop,
	find: { [string]: MeshPart },
	turn: CFrame,
	atlas: string
): Model
	local m = Instance.new("Model")
	m.Name = name
	local made: { [string]: MeshPart } = {}
	for _, d in prop.parts do
		local src = find[d.mesh]
		assert(src, `mesh {d.mesh} is missing in the upload`)
		local p = src:Clone()
		p:ClearAllChildren()
		-- size and turn come from the file, the place from the table
		local rotation = turn:ToObjectSpace(src.CFrame).Rotation
		local right, up = rotation.RightVector, rotation.UpVector
		p.Size = Vector3.new( -- the mesh's own axes may be turned by quarters
			math.abs(right:Dot(d.size)),
			math.abs(up:Dot(d.size)),
			math.abs(rotation.LookVector:Dot(d.size))
		)
		p.CFrame = CFrame.new(d.at) * rotation
		p.Name = d.name
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = not (d.glow or d.water)
		p.TextureID = if d.texture == "atlas" then atlas else (TEXTURE :: any)[d.texture]
		p.Material = if d.glow
			then Enum.Material.Neon
			elseif d.water then Enum.Material.SmoothPlastic
			else Enum.Material.Fabric
		p.Color = if d.glow then GLOW_TINT else Color3.new(1, 1, 1)
		p.Transparency = if d.water then 0.25 else 0
		p.Reflectance = 0
		p.DoubleSided = d.texture == "leaf" or d.water == true
		if d.joint then
			p.PivotOffset = p.CFrame:ToObjectSpace(CFrame.new(d.joint))
		end
		p.Parent = m
		made[d.name] = p
	end
	for _, d in prop.parts do
		if d.weldTo then
			local host = made[d.weldTo]
			local joint = Instance.new("Motor6D") -- stays still while everything is anchored; a script may turn it
			joint.Name = d.name
			joint.Part0, joint.Part1 = host, made[d.name]
			local at = CFrame.new(d.joint or d.at)
			joint.C0 = host.CFrame:ToObjectSpace(at)
			joint.C1 = made[d.name].CFrame:ToObjectSpace(at)
			joint.Parent = host
			made[d.name].Anchored = false
			made[d.name].Massless = true
		end
	end
	for _, c in prop.collision do
		if c.shape == "Cylinder" then
			local r, h, at = c.radius :: number, c.height :: number, c.at :: Vector3
			local p = ghost(
				m,
				"Solid",
				Vector3.new(h, r * 2, r * 2),
				CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
				true
			)
			p.Shape = Enum.PartType.Cylinder
		else
			ghost(m, "Solid", c.size :: Vector3, c.cframe :: CFrame, true)
		end
	end
	for _, l in prop.lights do
		local p = ghost(m, "GlowLight", Vector3.one * 0.2, CFrame.new(l.at), false)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = l.color, l.range, l.brightness
		light.Shadows = false
		light.Parent = p :: any
	end
	local root: any = ghost(m, "Spots", Vector3.one * 0.2, CFrame.identity, false)
	for spot, at in prop.spots do
		local a = Instance.new("Attachment")
		a.Name = spot
		a.Position = at
		a.Parent = root
	end
	if prop.sign then
		m:SetAttribute("SignSize", prop.sign)
	end
	m.PrimaryPart = root -- on the ground, front -Z
	return m
end

function HubProps.kit(ids: { fbx: number, atlas: string }): Folder
	local pack = AssetService:LoadAssetAsync(ids.fbx)
	local find: { [string]: MeshPart } = {}
	for _, d in pack:GetDescendants() do
		if d:IsA("MeshPart") then
			find[d.Name] = d
		end
	end
	local o, x, y = find.RefO, find.RefX, find.RefY
	assert(o and x and y, "RefO/RefX/RefY are missing: is this HubProps.fbx?")
	local ex = (x.Position - o.Position).Unit
	local ez = -(y.Position - o.Position).Unit -- Blender's +Y is Roblox's -Z
	local turn = CFrame.fromMatrix(Vector3.zero, ex, ez:Cross(ex), ez)
	local lib = ServerStorage:FindFirstChild("HubKit") or Instance.new("Folder")
	lib.Name = "HubKit"
	lib.Parent = ServerStorage
	for name, prop in HubProps.Props do
		local old = lib:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		build(name, prop, find, turn, ids.atlas).Parent = lib
	end
	pack:Destroy()
	return lib :: Folder
end

return HubProps
