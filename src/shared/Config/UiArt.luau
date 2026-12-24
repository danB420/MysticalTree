--!strict
-- Painted UI images, made by tools/uiart (PNG files: MysticalTreeReworked/UiArt). After uploading them, fill in
-- the numbers in UiArt.Upload: nothing else. 0 = not uploaded: UiKit draws strokes and glyphs instead.

export type IconArt = { id: number, glyph: string, rect: { offset: Vector2, size: Vector2 }? }
export type FrameArt = { id: number, slice: Rect, scale: number?, outset: number? }

local UiArt = {}

UiArt.Upload = {
	atlas = 102337733754333, -- atlas.png
	window = 76103679427039, -- window.png
	panel = 101534187125582, -- panel.png
	button = 128884065128908, -- button.png
	card = 124987579855066, -- card.png
	bar = 93462456372790, -- bar.png
	slot = 75122656124935, -- slot.png
	portrait = 79885340135641, -- portrait.png
	divider = 73390617389125, -- divider.png
	disc = 72632332953676, -- disc.png
}

-- 64 icons, 8 per row, 128 px each: the order they are painted in (tools/uiart/icons.py).
local CELL = 128
local ATLAS: { { string } } = {
	{ "gold", "●" },
	{ "ruby", "◆" },
	{ "seed", "❂" },
	{ "bag", "▣" },
	{ "team", "♞" },
	{ "stats", "✦" },
	{ "quest", "❧" },
	{ "map", "✥" },
	{ "party", "♟" },
	{ "settings", "⚙" },
	{ "sword", "⚔" },
	{ "axe", "⚒" },
	{ "mace", "✹" },
	{ "greatsword", "⚔" },
	{ "dagger", "†" },
	{ "wand", "✦" },
	{ "staff", "❦" },
	{ "warstaff", "❦" },
	{ "bow", "➶" },
	{ "greatbow", "➶" },
	{ "crossbow", "➶" },
	{ "skull", "☠" },
	{ "apple", "♥" },
	{ "chest", "▤" },
	{ "forge", "⚒" },
	{ "star", "★" },
	{ "lock", "✕" },
	{ "home", "♣" },
	{ "dash", "➤" },
	{ "HP", "♥" },
	{ "Attack", "⚔" },
	{ "AttackSpeed", "»" },
	{ "MovementSpeed", "➤" },
	{ "Defense", "▼" },
	{ "Income", "●" },
	{ "Agility", "»" },
	{ "Focus", "◉" },
	{ "Power", "✹" },
	{ "Warrior", "⚔" },
	{ "Mage", "✦" },
	{ "Ranger", "➶" },
	{ "Summoner", "☠" },
	{ "Fire", "▲" },
	{ "Ice", "❄" },
	{ "Poison", "☠" },
	{ "Electric", "ϟ" },
	{ "Stun", "✶" },
	{ "Slow", "▼" },
	{ "Knockback", "➤" },
	{ "Rally", "▲" },
	{ "chestGuardian", "▤" },
	{ "chestSecret", "▤" },
	{ "heart", "♥" },
	{ "heartEmpty", "♡" },
	{ "close", "✕" },
	{ "check", "✓" },
	{ "arrow", "➤" },
	{ "sun", "☀" },
	{ "moon", "☾" },
	{ "xp", "✦" },
	{ "creature", "♞" },
	{ "respec", "↻" },
	{ "rebirth", "❂" },
	{ "boss", "◈" },
}

UiArt.Icons = {} :: { [string]: IconArt }
for i, entry in ATLAS do
	local at = i - 1
	UiArt.Icons[entry[1]] = {
		id = UiArt.Upload.atlas,
		glyph = entry[2],
		rect = {
			offset = Vector2.new(at % 8 * CELL, at // 8 * CELL),
			size = Vector2.new(CELL, CELL),
		},
	}
end

UiArt.Icons.Haste = UiArt.Icons.Agility

-- 9-slice overlays with an open centre: the background colour of the element shows through. slice = the
-- stretchable centre, scale = SliceScale, outset = how far the frame reaches past its element.
UiArt.Frames = {
	window = { id = UiArt.Upload.window, slice = Rect.new(180, 180, 332, 332), scale = 0.62, outset = 25 },
	panel = { id = UiArt.Upload.panel, slice = Rect.new(48, 48, 80, 80), scale = 0.5, outset = 1 },
	button = { id = UiArt.Upload.button, slice = Rect.new(64, 45, 128, 55), scale = 0.36, outset = 1 },
	card = { id = UiArt.Upload.card, slice = Rect.new(50, 50, 78, 78), scale = 0.5, outset = 1 },
	bar = { id = UiArt.Upload.bar, slice = Rect.new(48, 20, 80, 28), scale = 0.42, outset = 2 },
} :: { [string]: FrameArt }

-- Whole pictures (not stretched).
UiArt.Ornaments = {
	slot = UiArt.Upload.slot, -- round ability slot ring, open centre
	portrait = UiArt.Upload.portrait, -- pale ring: tint it with the rarity colour
	divider = UiArt.Upload.divider, -- under window titles (512 x 48)
	disc = UiArt.Upload.disc, -- round dock medallion
} :: { [string]: number }

-- Which icon stands for a signature ability (Content/Weapons AbilityKind).
UiArt.Signatures = table.freeze({
	Lunge = "dash",
	Spin = "axe",
	Sweep = "AttackSpeed",
	Quake = "Knockback",
	Toll = "Stun",
	Orbit = "Attack",
	Bough = "greatsword",
	Burst = "Power",
	Bloom = "Income",
	Cloud = "Poison",
	Vortex = "respec",
	Beam = "sun",
	Rain = "star",
	Orb = "Fire",
	Blink = "Agility",
	Pierce = "greatbow",
	Volley = "bow",
	Repeater = "crossbow",
	Chain = "Electric",
	Plant = "home",
	Swarm = "xp",
	Echo = "moon",
	Skystrike = "Electric",
	Rally = "Rally",
}) :: { [string]: string }

UiArt.Chests = table.freeze({
	chest_standard = "chest",
	chest_guardian = "chestGuardian",
	chest_secret1 = "chestSecret",
}) :: { [string]: string }

-- One accent per class, used behind its icon.
UiArt.ClassColor = table.freeze({
	Warrior = Color3.fromRGB(178, 82, 62),
	Mage = Color3.fromRGB(122, 92, 178),
	Ranger = Color3.fromRGB(104, 146, 84),
	Summoner = Color3.fromRGB(70, 148, 130),
}) :: { [string]: Color3 }

return UiArt
