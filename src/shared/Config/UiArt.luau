--!strict
-- Painted UI images. id 0 = not uploaded yet: UiKit draws the glyph / stroke instead.

export type IconArt = { id: number, glyph: string, rect: { offset: Vector2, size: Vector2 }? }

local UiArt = {}

UiArt.Icons = {
	gold = { id = 0, glyph = "●" },
	ruby = { id = 0, glyph = "◆" },
	seed = { id = 0, glyph = "❂" },
	bag = { id = 0, glyph = "▣" },
	team = { id = 0, glyph = "♞" },
	stats = { id = 0, glyph = "✦" },
	quest = { id = 0, glyph = "❧" },
	map = { id = 0, glyph = "✥" },
	party = { id = 0, glyph = "♟" },
	settings = { id = 0, glyph = "⚙" },
	sword = { id = 0, glyph = "⚔" },
	apple = { id = 0, glyph = "♥" },
	chest = { id = 0, glyph = "▤" },
	forge = { id = 0, glyph = "⚒" },
	star = { id = 0, glyph = "★" },
	lock = { id = 0, glyph = "✕" },
	home = { id = 0, glyph = "♣" },
	dash = { id = 0, glyph = "➤" },
} :: { [string]: IconArt }

-- 9-slice frames: window, panel, button, card, bar. slice = the stretchable centre.
UiArt.Frames = {} :: { [string]: { id: number, slice: Rect, scale: number? } }

return UiArt
