--!strict
-- How far away the small things of the forest are drawn (client Controllers/ForestDetail, VeinPulse). Trees, rocks and
-- giant mushrooms are never hidden. PROVISIONAL numbers: tune by eye on a hill and across the lake, day and night.

local ForestDetail = {}

-- small plants: visible range = PerStud x plant size, within Min .. Max, x Glow for things that shine at night.
-- Every plant adds its own random share up to Ragged, so a field thins out bit by bit and never ends in a line.
ForestDetail.Folders = table.freeze({ Greens = 1, Flowers = 1.2, Mushrooms = 1.2 }) :: { [string]: number }
ForestDetail.PerStud = 110
ForestDetail.Min, ForestDetail.Max = 260, 360
ForestDetail.Ragged = 0.2
ForestDetail.Hysteresis = 1.06 -- hidden again only this much further out
ForestDetail.Tallest = 9 -- studs; anything taller always stays

ForestDetail.Cell = 48 -- studs
ForestDetail.Sweep = 0.5 -- seconds to look at every cell once
ForestDetail.Budget = 100 -- plants shown or hidden per frame
ForestDetail.Jump = 60 -- studs in one frame: a teleport, everything near is shown at once

-- glowing cores of the life veins: range of ordinary trees and of the old strong ones
ForestDetail.VeinCore, ForestDetail.VeinCoreOld = 360, 520

-- Weak devices: ranges x Scale[tier]. The tier follows the measured frame rate; phones start in the middle.
ForestDetail.Scale = table.freeze({ 1, 0.72, 0.5 }) :: { number }
ForestDetail.TouchTier = 2
ForestDetail.Settle = 20 -- seconds after joining before frames count (loading stutters)
ForestDetail.Window = 4 -- seconds per measurement
ForestDetail.SlowFps, ForestDetail.GoodFps = 38, 52
ForestDetail.SlowWindows = 2 -- windows in a row that must be slow to go down
ForestDetail.GoodWindows = 15 -- and good to come back up, once per session

-- Phones and tablets only: trees further away than Range[tier] are drawn as one light stand-in (tools/worldgen/FarTrees),
-- and near crowns throw the shadow of the few leaves under them instead of all their leaves.
ForestDetail.FarTree = table.freeze({
	Range = table.freeze({ 320, 240, 160 }) :: { number }, -- studs from the camera
	Sweep = 0.4, -- seconds to look at every tree once
	Budget = 12, -- trees changed per frame
})

-- size of a plant (studs) -> range at full detail; roll is the plant's own 0..1
function ForestDetail.range(size: Vector3, share: number, roll: number): number
	local s = size.Y * 0.7 + math.max(size.X, size.Z) * 0.3
	local r = math.clamp(ForestDetail.PerStud * s, ForestDetail.Min, ForestDetail.Max)
	return r * share * (1 + ForestDetail.Ragged * roll)
end

return ForestDetail
