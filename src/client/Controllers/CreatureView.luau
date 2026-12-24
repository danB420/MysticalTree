--!strict
-- 3D preview of a creature (ReplicatedStorage.CreatureDisplays.<modelName>) in a ViewportFrame, tinted by its
-- mutation. build = a turntable (detail panes, the hatch reveal); portrait = a still picture for small cards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UiKit = require(script.Parent.UiKit)

local CreatureView = {}

CreatureView.Mutations = { "Fire", "Ice", "Poison", "Electric" }
CreatureView.MutationTint = {
	Fire = Color3.fromRGB(255, 140, 90),
	Ice = Color3.fromRGB(150, 210, 255),
	Poison = Color3.fromRGB(150, 255, 120),
	Electric = Color3.fromRGB(255, 240, 120),
} :: { [string]: Color3 }

local function tintModel(model: Instance, tint: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			(d :: any).Color = tint
		elseif d:IsA("BasePart") and not d:FindFirstChildOfClass("SurfaceAppearance") then
			d.Color = d.Color:Lerp(tint, 0.5)
		end
	end
end

type View = { frame: ViewportFrame, camera: Camera, centre: Vector3, radius: number }

local function setup(parent: GuiObject, modelName: string?, mutation: string?): View?
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(176, 164, 178)
	vp.LightColor = Color3.fromRGB(255, 240, 214)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = parent
	local folder = ReplicatedStorage:FindFirstChild("CreatureDisplays")
	local src = folder and modelName and folder:FindFirstChild(modelName)
	if not (src and src:IsA("Model")) then
		vp:Destroy()
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromOffset(48, 48)
		UiKit.icon(holder, "creature", 48, UiKit.Color.dim)
		holder.Parent = parent
		return nil
	end
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local m = src:Clone()
	local tint = mutation and CreatureView.MutationTint[mutation]
	if tint then
		tintModel(m, tint)
	end
	m:PivotTo(CFrame.new())
	m.Parent = world
	local cf, size = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.Parent = vp
	vp.CurrentCamera = cam
	return { frame = vp, camera = cam, centre = cf.Position, radius = size.Magnitude / 2 }
end

local function place(v: View, angle: number, zoom: number)
	local cam, centre, radius = v.camera, v.centre, v.radius
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * zoom
	local eye = centre + Vector3.new(math.cos(angle) * dist, radius * 0.35, math.sin(angle) * dist)
	cam.CFrame = CFrame.lookAt(eye, centre)
end

function CreatureView.build(parent: GuiObject, modelName: string?, mutation: string?)
	local view = setup(parent, modelName, mutation)
	if not view then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not view.frame.Parent or not parent.Parent then
			conn:Disconnect()
			return
		end
		place(view, (os.clock() - start) * 0.6 + math.pi * 0.25, 1)
	end)
end

function CreatureView.portrait(parent: GuiObject, modelName: string?, mutation: string?)
	local view = setup(parent, modelName, mutation)
	if view then
		place(view, -math.pi * 0.3, 0.86)
	end
end

return CreatureView
