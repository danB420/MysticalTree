--!strict
-- Death and the way home (dan 2026-12-23): the roots take the body (RootGrip), dark roots creep in from the edges of
-- the screen until it is black, and draw back when the player stands at the Home Tree. About three seconds.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Player)
local RootGrip = require(script.Parent.RootGrip)
local UiKit = require(script.Parent.UiKit)

local CLOSE_TIME = 0.8
-- black a moment before the server brings the player back
local CLOSE_AT = PlayerConfig.RespawnDelaySeconds - CLOSE_TIME - 0.2
local OPEN_AFTER = 0.35 -- with the new body: the world around the tree settles behind the dark
local OPEN_TIME = 0.6
local HOLD = 0.6 -- starting over: long enough to read the line
local LONGEST = 10 -- a respawn that never comes must not leave the screen dark

local ROOTS, LINKS = 26, 12
local NIGHT = Color3.fromRGB(8, 6, 8)
local BARKS = { Color3.fromRGB(27, 18, 18), Color3.fromRGB(36, 24, 22), Color3.fromRGB(20, 14, 16) }

local DeathScreen = {}

local player = Players.LocalPlayer :: Player
local rng = Random.new()

type Link = { frame: Frame, from: Vector2, to: Vector2, reach: number, wide: number }
local gui: ScreenGui
local web: Frame
local cover: Frame
local line: TextLabel
local links: { Link } = {}
local shut, goal, speed = 0, 0, 1 -- 0 = open, 1 = black
local deaths = 0
local HOME = "The roots carry you home"

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "DeathScreen"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- also beside a phone's camera notch
	gui.DisplayOrder = 95
	gui.Enabled = false
	web = Instance.new("Frame")
	web.Name = "Roots"
	web.BackgroundTransparency = 1
	web.Size = UDim2.fromScale(1, 1)
	web.Parent = gui
	cover = Instance.new("Frame")
	cover.Name = "Night"
	cover.BackgroundColor3 = NIGHT
	cover.BackgroundTransparency = 1
	cover.BorderSizePixel = 0
	cover.Size = UDim2.fromScale(1, 1)
	cover.ZIndex = 5
	cover.Parent = gui
	line = UiKit.text(gui, HOME, {
		size = 30,
		title = true,
		color = UiKit.Color.gold,
		align = Enum.TextXAlignment.Center,
		wrap = false,
	})
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.TextTransparency = 1
	line.ZIndex = 6
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Roots from all around the edge to the middle, bent differently every time.
local function weave()
	UiKit.clear(web)
	table.clear(links)
	local size = gui.AbsoluteSize -- the camera's ViewportSize leaves out the strip beside a notch
	if size.X < 1 then
		size = Workspace.CurrentCamera.ViewportSize
	end
	local mid = size / 2
	local far = mid.Magnitude * 1.08
	local step = math.pi * 2 / ROOTS
	for i = 1, ROOTS do
		local a = i * step + rng:NextNumber(-0.3, 0.3) * step
		local bend = rng:NextNumber(0.6, 1.3) * (if i % 2 == 0 then 1 else -1)
		local ends = rng:NextNumber(0, 0.12)
		local color = BARKS[rng:NextInteger(1, #BARKS)]
		local function at(s: number): Vector2 -- 0 = outside the screen, 1 = the root's tip
			local r = far * (1 - s * (1 - ends))
			local turn = a + math.sin(s * 5 + i) * 0.11 * bend
			return mid + Vector2.new(math.cos(turn), math.sin(turn)) * r
		end
		for n = 1, LINKS do
			local from, to = (n - 1) / LINKS, n / LINKS
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			f.Visible = false
			f.ZIndex = 1 + i % 3
			f.Parent = web
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = f
			table.insert(links, {
				frame = f,
				from = at(from),
				to = at(to),
				reach = from,
				-- wide enough at full size to touch its neighbours
				wide = far * (1 - from) * step * 1.45 + 7,
			})
		end
	end
end

local function draw()
	local creep = math.clamp(shut / 0.85, 0, 1) -- how far the tips have come
	for _, l in links do
		local own = math.clamp((creep * 1.12 - l.reach) * LINKS, 0, 1)
		l.frame.Visible = own > 0
		if own > 0 then
			local tip = l.from:Lerp(l.to, own)
			local way = tip - l.from
			-- thin feelers first, thick roots after
			local wide = l.wide * (0.16 + 0.84 * math.clamp((creep * 1.3 - l.reach * 0.9 - 0.1) * 1.6, 0, 1))
			local at = (l.from + tip) / 2
			l.frame.Position = UDim2.fromOffset(at.X, at.Y)
			l.frame.Size = UDim2.fromOffset(way.Magnitude + wide * 0.9, wide)
			l.frame.Rotation = math.deg(math.atan2(way.Y, way.X))
		end
	end
	cover.BackgroundTransparency = 1 - math.clamp((shut - 0.72) / 0.28, 0, 1)
	line.TextTransparency = 1 - math.clamp((shut - 0.85) / 0.15, 0, 1)
end

local function step(dt: number)
	if shut == goal then
		return
	end
	shut = if goal > shut then math.min(goal, shut + dt * speed) else math.max(goal, shut - dt * speed)
	draw()
	gui.Enabled = shut > 0
end

local function close(text: string)
	line.Text = text
	weave()
	goal, speed = 1, 1 / CLOSE_TIME
	draw()
end

local function open()
	goal, speed = 0, 1 / OPEN_TIME
end

local function onFallen(char: Model)
	local rest = RootGrip.take(char)
	if char ~= player.Character then
		return
	end
	deaths += 1
	local mine = deaths
	if rest then
		-- never anchor the real body: an anchored humanoid does not reach its Dead state, and nobody comes back
		-- the camera keeps looking at the spot where it happened
		local eye = Instance.new("Part")
		eye.Name = "LastSight"
		eye.Anchored = true
		eye.CanCollide, eye.CanQuery, eye.CanTouch = false, false, false
		eye.Transparency = 1
		eye.Size = Vector3.one * 0.2
		eye.Position = rest
		eye.Parent = Workspace
		Workspace.CurrentCamera.CameraSubject = eye
		task.delay(LONGEST, eye.Destroy, eye)
	end
	task.delay(CLOSE_AT, function()
		if deaths == mine and player.Character == char then
			close(HOME)
		end
	end)
	task.delay(LONGEST, function()
		if deaths == mine then
			open()
		end
	end)
end

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid", 20)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	-- Died doesn't always fire for other players' bodies; their health always arrives
	local fallen = hum.Health <= 0
	hum.HealthChanged:Connect(function(health)
		if health <= 0 and not fallen then
			fallen = true
			onFallen(char)
		end
	end)
end

local function wake(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	local cam = Workspace.CurrentCamera
	if hum and hum:IsA("Humanoid") and player.Character == char then
		local subject = cam.CameraSubject
		if not subject or subject.Name == "LastSight" then
			cam.CameraSubject = hum
		end
	end
	if root and goal > 0 then
		task.wait(OPEN_AFTER)
	end
	if player.Character == char then
		open()
	end
end

-- The same dark roots without a death: closes the screen, runs `whenBlack`, and opens with the player's next
-- character, which `whenBlack` has to ask the server for.
function DeathScreen.pass(text: string, whenBlack: () -> ())
	if goal > 0 then
		return -- already on the way
	end
	deaths += 1
	local mine = deaths
	close(text)
	task.delay(CLOSE_TIME + HOLD, whenBlack)
	task.delay(LONGEST, function()
		if deaths == mine then
			open()
		end
	end)
end

function DeathScreen.start()
	build()
	RunService.RenderStepped:Connect(step)
	local function follow(p: Player)
		p.CharacterAdded:Connect(function(char)
			if p == player then
				task.spawn(wake, char)
			end
			watch(char)
		end)
		if p.Character then
			task.spawn(watch, p.Character)
		end
	end
	Players.PlayerAdded:Connect(follow)
	for _, p in Players:GetPlayers() do
		follow(p)
	end
end

return DeathScreen
