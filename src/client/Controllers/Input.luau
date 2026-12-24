--!strict
-- Gameplay input: Attack (LMB / R2 / touch), Signature (E / Y / touch), Interact (F / X),
-- Inventory (B / D-pad up), Stats (C / D-pad down), Quests (J / D-pad right), Map (M / D-pad left), Party (P).
-- While a window is open the gamepad steers the window, and nothing swings the weapon.
-- Uses UserInputService, NOT the Input Action System: under server authority, InputActions are sent
-- to the server with the movement input, and a held client-only action froze the server's copy of
-- MoveAction, so the character kept walking (dan 2026-12-19). These verbs only trigger remotes.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)
local UiKit = require(script.Parent.UiKit)

export type Verb =
	"Attack"
	| "Signature"
	| "Inventory"
	| "Stats"
	| "Interact"
	| "AimLock"
	| "Dash"
	| "Sprint"
	| "Quests"
	| "Map"
	| "Party"

local BINDINGS: { [Verb]: { Enum.KeyCode } } = {
	Attack = { Enum.KeyCode.ButtonR2 },
	Signature = { Enum.KeyCode.E, Enum.KeyCode.ButtonY },
	Inventory = { Enum.KeyCode.B, Enum.KeyCode.DPadUp },
	Stats = { Enum.KeyCode.C, Enum.KeyCode.DPadDown },
	Quests = { Enum.KeyCode.J, Enum.KeyCode.DPadRight },
	Map = { Enum.KeyCode.M, Enum.KeyCode.DPadLeft },
	Party = { Enum.KeyCode.P },
	Interact = { Enum.KeyCode.F, Enum.KeyCode.ButtonX },
	AimLock = { Enum.KeyCode.Q, Enum.KeyCode.ButtonL3 }, -- shift lock toggle
	Dash = { Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB }, -- Controllers/Movement
	Sprint = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL2 }, -- held (Controllers/Movement)
}

local Input = {}
Input.Pressed = Signal.new() :: Signal.Signal<Verb>
Input.Released = Signal.new() :: Signal.Signal<Verb>
-- The finger on an attack button moved (screen pixels): Controllers/Aim turns the camera with it, because that
-- thumb is the one that would otherwise do the looking (dan 2026-12-24).
Input.Dragged = Signal.new() :: Signal.Signal<Vector2>
-- kept for older callers
Input.AttackPressed = Signal.new() :: Signal.Signal<>

local keyToVerb: { [Enum.KeyCode]: Verb } = {}
for verb, keys in BINDINGS do
	for _, key in keys do
		keyToVerb[key] = verb
	end
end

local held: { [Verb]: number } = {} -- verb -> how many sources hold it

local function press(verb: Verb)
	held[verb] = (held[verb] or 0) + 1
	if held[verb] == 1 then
		Input.Pressed:Fire(verb)
		if verb == "Attack" then
			Input.AttackPressed:Fire()
		end
	end
end

local function release(verb: Verb)
	local n = (held[verb] or 0) - 1
	if n < 0 then
		return
	end
	held[verb] = if n > 0 then n else nil
	if n == 0 then
		Input.Released:Fire(verb)
	end
end

local function verbOf(input: InputObject): Verb?
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Attack"
	end
	return keyToVerb[input.KeyCode]
end

-- What to press for a verb right now, for hints: "E", "Y", "LMB", or "" on touch (the button is on screen).
local LABELS: { [string]: { key: string, pad: string } } = {
	Attack = { key = "LMB", pad = "R2" },
	Signature = { key = "E", pad = "Y" },
	Inventory = { key = "B", pad = "▲" },
	Stats = { key = "C", pad = "▼" },
	Quests = { key = "J", pad = "▶" },
	Map = { key = "M", pad = "◀" },
	Party = { key = "P", pad = "" },
	Interact = { key = "F", pad = "X" },
	AimLock = { key = "Q", pad = "L3" },
	Dash = { key = "Ctrl", pad = "B" },
	Sprint = { key = "Shift", pad = "L2" },
}
function Input.label(verb: Verb): string
	local l = LABELS[verb]
	local kind = UserInputService.PreferredInput
	if not l or kind == Enum.PreferredInput.Touch then
		return ""
	end
	return if kind == Enum.PreferredInput.Gamepad then l.pad else l.key
end

local function blockedByWindow(input: InputObject, verb: Verb): boolean
	if not UiKit.anyOpen() then
		return false
	end
	return verb == "Attack" or verb == "Signature" or input.UserInputType.Name:find("^Gamepad") ~= nil
end

function Input.isHeld(verb: Verb): boolean
	return held[verb] ~= nil
end

-- A verb that is held on a keyboard (sprint) switches on and off with a tap on touch screens.
function Input.toggle(verb: Verb)
	if held[verb] then
		held[verb] = 1
		release(verb)
	else
		press(verb)
	end
end

-- Touch: the button itself is the control. A finger holds it until it leaves the screen, also when it slides off
-- the button while aiming.
function Input.bindTouchButton(button: GuiButton, verb: Verb?)
	local v: Verb = verb or "Attack"
	local finger: InputObject? = nil
	local last = Vector3.zero
	local function letGo()
		if finger then
			finger = nil
			release(v)
		end
	end
	button.InputBegan:Connect(function(input)
		if
			not finger
			and input.UserInputState == Enum.UserInputState.Begin -- not one that slid here from elsewhere
			and (
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			finger, last = input, input.Position
			press(v)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger and input.UserInputType == Enum.UserInputType.Touch then
			local moved = input.Position - last
			last = input.Position
			Input.Dragged:Fire(Vector2.new(moved.X, moved.Y))
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input == finger
			or (
				finger
				and finger.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == finger.UserInputType
			)
		then
			letGo()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		finger = nil -- Input.init lets go of every verb
	end)
end

local function silenceCclActions()
	local reserved: { [Enum.KeyCode]: boolean } = {}
	for _, keys in BINDINGS do
		for _, key in keys do
			reserved[key] = true
		end
	end
	for _, key in
		{ Enum.KeyCode.MouseLeftButton, Enum.KeyCode.Q, Enum.KeyCode.G, Enum.KeyCode.MouseRightButton }
	do
		reserved[key] = true
	end
	local function check(action: Instance)
		if not action:IsA("InputAction") then
			return
		end
		if action.Name:find("^ClickToMove") then
			-- click-to-move walked the player to the last clicked point while attacking
			action.Enabled = false
			return
		end
		if not (action.Name:find("^AbilityAction") or action.Name:find("^OverflowAction")) then
			return
		end
		for _, b in action:GetChildren() do
			if b:IsA("InputBinding") and reserved[b.KeyCode] then
				action.Enabled = false
				return
			end
		end
	end
	task.spawn(function()
		local contexts = (Players.LocalPlayer :: Player):WaitForChild("InputContexts", 30)
		local ctx = contexts and contexts:WaitForChild("CharacterContext", 30)
		if not ctx then
			return
		end
		for _, action in ctx:GetChildren() do
			check(action)
		end
		ctx.ChildAdded:Connect(function(action)
			task.defer(check, action)
		end)
	end)
end

function Input.init()
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() then
			return
		end
		local verb = verbOf(input)
		if verb and not blockedByWindow(input, verb) then
			press(verb)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local verb = verbOf(input)
		if verb and held[verb] then
			release(verb)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		for verb in held do
			held[verb] = 1
			release(verb)
		end
	end)
	silenceCclActions()
end

return Input
