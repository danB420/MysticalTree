--!strict
-- The Heart of the Home Tree on screen: it beats, F touches it, and light runs from it through the roots of the whole
-- tree (HomeTreePulse.wave). The rule and the blessings are the server's (Systems/Heart).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Heart)
local Net = require(Shared.Net.Net)
local ForestSky = require(script.Parent.ForestSky)
local Fx = require(script.Parent.Fx)
local HomeTreePulse = require(script.Parent.HomeTreePulse)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)

local CORE = Config.At + Vector3.new(0, 5, 0)
local BEAT = 2.6 -- seconds between two beats
local RATE = 1 / 20
local SEEN = 220
local PALE = Color3.new(1, 1, 1)

local Heart = {}

local askedAt = 0
local touchedAt = -100

-- What the server last said, counted on: is it awake, and in how many seconds is it.
function Heart.state(): (boolean, number)
	local h = State.current.heart
	if type(h) ~= "table" then
		return false, 0
	end
	local wakes = (tonumber(h.wakes) or 0) - State.age()
	return h.ready == true or wakes <= 0, math.max(0, wakes)
end

local function interact(at: Vector3): (string?, (() -> ())?, number?, string?)
	local d = at - Config.At
	local flat = Vector3.new(d.X, 0, d.Z).Magnitude
	if flat > Config.Reach or math.abs(d.Y) > Config.Height then
		return nil, nil, nil, nil
	end
	local ready, wakes = Heart.state()
	if ready then
		return "Touch the Heart",
			function()
				if os.clock() - askedAt > 0.8 then
					askedAt = os.clock()
					Net.fire("WorldAction", "touchHeart")
				end
			end,
			flat,
			"F"
	end
	return "Listen to the Heart",
		function()
			local minutes = math.ceil(wakes / 60)
			local rest = if minutes >= 60 then `{minutes // 60} h {minutes % 60} min` else `{minutes} min`
			Menus.toast(`The Heart is resting. It gives its next blessing in {rest}.`)
			Fx.sound("hatch_tick", CORE, 0.8, nil, 0.5)
		end,
		flat,
		"F"
end

local function answer()
	touchedAt = os.clock()
	HomeTreePulse.wave()
	Fx.sound("hatch_attach", CORE, 1, nil, 0.7)
	if (Workspace.CurrentCamera.CFrame.Position - CORE).Magnitude > SEEN then
		return
	end
	Fx.motes(CORE, Color3.fromRGB(150, 236, 226), 40)
	for i = 0, 2 do -- rings run out over the ground
		task.delay(i * 0.35, function()
			Fx.groundRing(Config.At - Vector3.new(0, 5.6, 0), 16 + i * 7, Color3.fromRGB(110, 224, 214), 1.4)
		end)
	end
end

-- 0..1: two soft strokes, then rest
local function beat(t: number): number
	local a = t % BEAT / BEAT
	return math.exp(-((a - 0.12) / 0.06) ^ 2) + 0.6 * math.exp(-((a - 0.3) / 0.07) ^ 2)
end

function Heart.start()
	Menus.addInteractSource(interact)
	Net.listen("GameEvent", function(ev: any)
		if type(ev) ~= "table" then
			return
		elseif ev.t == "heartpulse" then
			answer()
		elseif ev.t == "blessing" and Config.Blessings[ev.kind] then
			local b = Config.Blessings[ev.kind]
			Fx.sound("level_up", nil, 0.7)
			Menus.toast(`{b.title}: {b.text}`, b.color, 6)
		end
	end)
	local acc = 0
	RunService.PreSimulation:Connect(function(dt)
		acc += dt
		if acc < RATE then
			return
		end
		acc = 0
		if (Workspace.CurrentCamera.CFrame.Position - CORE).Magnitude > SEEN then
			return
		end
		local ready = Heart.state()
		local lit = math.max(0, 1 - (os.clock() - touchedAt) / 3)
		local stroke = beat(os.clock())
		-- dimmer while it rests, never dark; restrained by day
		local level = (if ready then 0.48 else 0.36) + 0.08 * math.clamp(ForestSky.Glow, 0, 1)
		level += (if ready then 0.16 else 0.06) * stroke + 0.5 * lit
		for _, heart in CollectionService:GetTagged("TreeHeart") do
			for _, p in heart:GetChildren() do
				local c = p:GetAttribute("CoreColor")
				if typeof(c) == "Color3" and p:IsA("BasePart") then
					local k = math.floor(level * 40 + 0.5) / 40
					local dark = Color3.new(c.R * math.min(k, 1), c.G * math.min(k, 1), c.B * math.min(k, 1))
					p.Color = dark:Lerp(PALE, math.clamp(k - 1, 0, 0.5))
				end
			end
		end
	end)
end

return Heart
