--!nolint
-- Behaviour of the Roblox classes and services the game uses. Add a method here when the harness reports
-- "is real Roblox API without a mock". `methods` are callable, `get` compute a property, `set` intercept a write.
-- Special methods: __created(inst) runs on creation, __on<Event>(inst, signal) when an event is first touched.


local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Api = require("./Api")
local Types = require("./Types")
local TYPE = Api.TYPE
local E = Api.Enum
local V3, CF, V2 = roblox.Vector3, roblox.CFrame, roblox.Vector2

local Methods = {}

local function noop() end

function Methods.install(rt)
	local I, sched = rt.I, rt.sched
	local impl, data, fire = I.impl, I.data, I.fire
	local task = sched.task

	local function class(name)
		local c = impl[name]
		if not c then
			c = {}
			impl[name] = c
		end
		c.methods = c.methods or {}
		c.get = c.get or {}
		c.set = c.set or {}
		return c
	end
	local function serverOnly(what)
		if sched.ctx and sched.ctx.kind == "client" then
			error(`{what} can only be called from the server`, 3)
		end
	end
	local function clientOnly(what)
		if sched.ctx and sched.ctx.kind ~= "client" then
			error(`{what} can only be called from the client`, 3)
		end
	end

	-- Parts -------------------------------------------------------------------------------------------------

	local moving = { humanoids = {}, aligns = {}, orients = {}, pushes = {}, falling = {} }
	rt.moving = moving

	local part = class("BasePart")
	local function setCFrame(self, cf, d)
		if d.props.CFrame ~= cf then
			d.props.CFrame = cf
			I.changed(self, "CFrame")
			I.changed(self, "Position")
		end
	end
	function part.get.Position(_, d)
		return (d.props.CFrame or CF.identity).Position
	end
	function part.set.Position(self, v, d)
		setCFrame(self, (d.props.CFrame or CF.identity).Rotation + v, d)
	end
	part.set.CFrame = setCFrame
	local function degrees(cf)
		local x, y, z = cf:ToEulerAnglesYXZ()
		return V3.new(math.deg(x), math.deg(y), math.deg(z))
	end
	local function setDegrees(self, v, d)
		local rot = CF.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
		setCFrame(self, rot + (d.props.CFrame or CF.identity).Position, d)
	end
	for _, k in { "Orientation", "Rotation" } do
		part.get[k] = function(_, d)
			return degrees(d.props.CFrame or CF.identity)
		end
		part.set[k] = setDegrees
	end
	function part.get.BrickColor(_, d)
		return d.props.BrickColor or roblox.BrickColor.new("Medium stone grey")
	end
	function part.set.BrickColor(self, v, d)
		d.props.BrickColor = v
		d.props.Color = v.Color
		I.changed(self, "Color")
	end
	function part.get.Mass(_, d)
		local s = d.props.Size or V3.new(4, 1.2, 2)
		return s.X * s.Y * s.Z * 0.7
	end
	part.get.AssemblyMass = part.get.Mass
	function part.get.AssemblyRootPart(self)
		return self
	end
	function part.get.AssemblyCenterOfMass(self)
		return self.Position
	end
	function part.set.AssemblyLinearVelocity(self, v, d)
		d.props.AssemblyLinearVelocity = v
		if v.Magnitude > 0.01 and d.props.Anchored ~= true then
			moving.falling[self] = moving.falling[self] or self.Position.Y
		else
			moving.falling[self] = nil
		end
	end
	function part.methods.GetMass(self)
		return self.Mass
	end
	function part.methods.ApplyImpulse(self, v)
		self.AssemblyLinearVelocity += v / math.max(0.1, self.Mass)
	end
	part.methods.ApplyAngularImpulse = noop
	function part.methods.SetNetworkOwner(self, player)
		serverOnly("Network Ownership API")
		if self.Anchored then
			error("Can't call SetNetworkOwner() on Anchored parts or parts welded to Anchored parts.", 2)
		end
		if not I.inGame(self) then
			error("Can only call Network Ownership API on a part that is descendent of Workspace", 2)
		end
		data(self).netOwner = player
	end
	function part.methods.GetNetworkOwner(self)
		return data(self).netOwner
	end
	part.methods.SetNetworkOwnershipAuto = noop
	function part.methods.CanSetNetworkOwnership()
		return true
	end
	function part.methods.GetTouchingParts()
		return {}
	end
	function part.methods.GetConnectedParts(self)
		return { self }
	end
	function part.methods.GetJoints()
		return {}
	end
	function part.methods.GetVelocityAtPosition(self)
		return self.AssemblyLinearVelocity
	end
	function part.methods.GetPivot(self)
		return self.CFrame * self.PivotOffset
	end
	function part.methods.PivotTo(self, cf)
		self.CFrame = cf * self.PivotOffset:Inverse()
	end
	class("MeshPart").methods.ApplyMesh = noop

	local attachment = class("Attachment")
	function attachment.get.WorldCFrame(self, d)
		local p = d.parent
		local base = if p and data(p).class.isA.BasePart then p.CFrame else CF.identity
		return base * (d.props.CFrame or CF.identity)
	end
	function attachment.set.WorldCFrame(self, v, d)
		local p = d.parent
		local base = if p and data(p).class.isA.BasePart then p.CFrame else CF.identity
		d.props.CFrame = base:Inverse() * v
	end
	function attachment.get.WorldPosition(self)
		return self.WorldCFrame.Position
	end
	function attachment.set.WorldPosition(self, v, d)
		self.WorldCFrame = self.WorldCFrame.Rotation + v
	end
	function attachment.get.Position(_, d)
		return (d.props.CFrame or CF.identity).Position
	end
	function attachment.set.Position(self, v, d)
		d.props.CFrame = (d.props.CFrame or CF.identity).Rotation + v
	end
	function attachment.set.Orientation(self, v, d)
		d.props.CFrame = CF.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
			+ (d.props.CFrame or CF.identity).Position
	end
	class("Bone").get.TransformedWorldCFrame = function(self)
		return self.WorldCFrame
	end

	local function partsOf(model)
		local out = {}
		if data(model).class.isA.BasePart then
			table.insert(out, model)
		end
		for _, x in model:GetDescendants() do
			if data(x).class.isA.BasePart then
				table.insert(out, x)
			end
		end
		return out
	end
	rt.partsOf = partsOf

	local function bounds(model)
		local list = partsOf(model)
		if #list == 0 then
			return CF.identity, V3.zero
		end
		local lo, hi
		for _, p in list do
			local cf, h = p.CFrame, p.Size / 2
			local r, u, b = cf.RightVector * h.X, cf.UpVector * h.Y, cf.LookVector * h.Z
			local ext = V3.new(
				math.abs(r.X) + math.abs(u.X) + math.abs(b.X),
				math.abs(r.Y) + math.abs(u.Y) + math.abs(b.Y),
				math.abs(r.Z) + math.abs(u.Z) + math.abs(b.Z)
			)
			local a, z = cf.Position - ext, cf.Position + ext
			lo = if lo then lo:Min(a) else a
			hi = if hi then hi:Max(z) else z
		end
		return CF.new((lo + hi) / 2), hi - lo
	end

	local model = class("Model")
	function model.methods.GetPivot(self)
		local d = data(self)
		local pp = d.props.PrimaryPart
		if pp and I.inGame(self) == I.inGame(pp) then
			return pp:GetPivot()
		end
		return d.props.WorldPivot or (bounds(self))
	end
	local function pivotTo(self, cf)
		if typeof(cf) ~= "CFrame" then
			error(`invalid argument #1 to 'PivotTo' (CFrame expected, got {rt.typeof(cf)})`, 2)
		end
		local old = self:GetPivot()
		local inv = old:Inverse()
		for _, p in partsOf(self) do
			p.CFrame = cf * (inv * p.CFrame)
			if moving.falling[p] then
				moving.falling[p] = nil
			end
		end
		data(self).props.WorldPivot = cf
	end
	model.methods.PivotTo = pivotTo
	function model.methods.MoveTo(self, pos)
		self:PivotTo(self:GetPivot().Rotation + pos)
	end
	function model.methods.TranslateBy(self, delta)
		self:PivotTo(self:GetPivot() + delta)
	end
	function model.methods.SetPrimaryPartCFrame(self, cf)
		self:PivotTo(cf)
	end
	function model.methods.GetBoundingBox(self)
		return bounds(self)
	end
	function model.methods.GetExtentsSize(self)
		local _, size = bounds(self)
		return size
	end
	function model.methods.GetScale(self)
		return data(self).scale or 1
	end
	function model.methods.ScaleTo(self, s)
		if type(s) ~= "number" or not (s > 0) then
			error("Model:ScaleTo expects a positive number", 2)
		end
		local k = s / self:GetScale()
		local pivot = self:GetPivot()
		for _, p in partsOf(self) do
			local rel = pivot:ToObjectSpace(p.CFrame)
			p.Size *= k
			p.CFrame = pivot * (rel.Rotation + rel.Position * k)
		end
		data(self).scale = s
	end
	model.methods.AddPersistentPlayer = noop
	model.methods.RemovePersistentPlayer = noop
	model.set.PrimaryPart = function(self, v, d)
		if v and not v:IsDescendantOf(self) then
			error("Model.PrimaryPart must be a descendant of the model", 0)
		end
		d.props.PrimaryPart = v
		I.changed(self, "PrimaryPart")
	end

	-- World queries: flat ground at y = 0 unless a test sets rt.raycast -----------------------------------------

	local world = class("WorldRoot")
	function world.methods.Raycast(self, origin, dir, params)
		if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
			error(`Raycast expects two Vector3, got {rt.typeof(origin)}, {rt.typeof(dir)}`, 2)
		end
		if params ~= nil and rt.typeof(params) ~= "RaycastParams" then
			error(`Raycast: RaycastParams expected, got {rt.typeof(params)}`, 2)
		end
		if rt.raycast then
			return rt.raycast(origin, dir, params)
		end
		if origin.Y >= 0 and dir.Y < 0 and origin.Y + dir.Y <= 0 then
			local t = origin.Y / -dir.Y
			return Types.newRaycastResult({
				Instance = rt.terrain,
				Position = V3.new(origin.X + dir.X * t, 0, origin.Z + dir.Z * t),
				Normal = V3.yAxis,
				Material = E.Material.Grass,
				Distance = dir.Magnitude * t,
			})
		end
		return nil
	end
	function world.methods.Spherecast(self, origin, _radius, dir, params)
		return world.methods.Raycast(self, origin, dir, params)
	end
	function world.methods.Blockcast(self, cf, _size, dir, params)
		return world.methods.Raycast(self, cf.Position, dir, params)
	end
	local function filtered(p, params)
		if not params then
			return true
		end
		local inside = false
		for _, f in params.FilterDescendantsInstances do
			if f == p or p:IsDescendantOf(f) then
				inside = true
				break
			end
		end
		return inside == (params.FilterType == E.RaycastFilterType.Include)
	end
	local function query(self, params, test)
		local out = {}
		for _, p in partsOf(self) do
			if data(p).class.name ~= "Terrain" and p.CanQuery and test(p) and filtered(p, params) then
				table.insert(out, p)
			end
		end
		return out
	end
	function world.methods.GetPartBoundsInRadius(self, pos, radius, params)
		return query(self, params, function(p)
			return (p.Position - pos).Magnitude <= radius + p.Size.Magnitude / 2
		end)
	end
	function world.methods.GetPartBoundsInBox(self, cf, size, params)
		return query(self, params, function(p)
			local rel = cf:PointToObjectSpace(p.Position)
			local h = size / 2 + p.Size / 2
			return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
		end)
	end
	function world.methods.GetPartsInPart(self, p, params)
		return world.methods.GetPartBoundsInBox(self, p.CFrame, p.Size, params)
	end
	function world.methods.BulkMoveTo(_, parts, cframes)
		assert(#parts == #cframes, "BulkMoveTo: lists differ in length")
		for i, p in parts do
			p.CFrame = cframes[i]
		end
	end

	local workspace = class("Workspace")
	function workspace.methods.GetServerTimeNow()
		return sched.time()
	end
	function workspace.get.DistributedGameTime()
		return sched.clock - 1000
	end
	function workspace.get.Terrain()
		return rt.terrain
	end
	workspace.methods.JoinToOutsiders = noop
	local terrain = class("Terrain")
	for _, m in { "FillBlock", "FillBall", "FillCylinder", "FillRegion", "FillWedge", "Clear", "SetMaterialColor" } do
		terrain.methods[m] = noop
	end
	function terrain.methods.GetMaterialColor()
		return roblox.Color3.new(0.3, 0.5, 0.3)
	end

	-- Camera
	local camera = class("Camera")
	function camera.methods.WorldToViewportPoint(self, pos)
		local rel = self.CFrame:PointToObjectSpace(pos)
		local vp = self.ViewportSize
		local depth = -rel.Z
		if depth <= 0.01 then
			return V3.new(vp.X / 2, vp.Y / 2, depth), false
		end
		local h = math.tan(math.rad(self.FieldOfView) / 2) * depth
		local w = h * vp.X / vp.Y
		local x, y = (rel.X / w * 0.5 + 0.5) * vp.X, (0.5 - rel.Y / h * 0.5) * vp.Y
		return V3.new(x, y, depth), x >= 0 and y >= 0 and x <= vp.X and y <= vp.Y
	end
	camera.methods.WorldToScreenPoint = camera.methods.WorldToViewportPoint
	function camera.methods.ViewportPointToRay(self, x, y, depth)
		local vp = self.ViewportSize
		local t = math.tan(math.rad(self.FieldOfView) / 2)
		local dir = self.CFrame:VectorToWorldSpace(
			V3.new((x / vp.X * 2 - 1) * t * vp.X / vp.Y, (1 - y / vp.Y * 2) * t, -1).Unit
		)
		return roblox.Ray.new(self.CFrame.Position + dir * (depth or 0), dir)
	end
	camera.methods.ScreenPointToRay = camera.methods.ViewportPointToRay
	function camera.methods.GetPartsObscuringTarget()
		return {}
	end

	-- Humanoids ---------------------------------------------------------------------------------------------

	local hum = class("Humanoid")
	local function rootOf(self)
		local m = data(self).parent
		if not m then
			return nil
		end
		return I.findFirstChild(m, "HumanoidRootPart") or (data(m).class.isA.Model and data(m).props.PrimaryPart) or nil
	end
	function hum.get.RootPart(self)
		return rootOf(self)
	end
	function hum.get.Health(_, d)
		return d.props.Health or 100
	end
	function hum.get.MaxHealth(_, d)
		return d.props.MaxHealth or 100
	end
	function hum.set.MaxHealth(self, v, d)
		d.props.MaxHealth = v
		I.changed(self, "MaxHealth")
		if self.Health > v then
			self.Health = v
		end
	end
	function hum.set.Health(self, v, d)
		if v ~= v then
			rt.harnessWarn("Humanoid.Health set to NaN")
		end
		v = math.clamp(v, 0, self.MaxHealth)
		if v == self.Health then
			return
		end
		d.props.Health = v
		I.changed(self, "Health")
		fire(self, "HealthChanged", v)
		if v <= 0 and not d.dead and not (d.stateOff and d.stateOff[E.HumanoidStateType.Dead]) and I.inGame(self) then
			d.dead = true
			d.state = E.HumanoidStateType.Dead
			fire(self, "Died")
		end
	end
	function hum.methods.TakeDamage(self, n)
		if not data(self).parent or not data(self).parent:FindFirstChildOfClass("ForceField") then
			self.Health -= n
		end
	end
	function hum.methods.MoveTo(self, pos, target)
		if typeof(pos) ~= "Vector3" then
			error(`Humanoid:MoveTo expects a Vector3, got {rt.typeof(pos)}`, 2)
		end
		if pos ~= pos then
			rt.harnessWarn("Humanoid:MoveTo got NaN")
		end
		data(self).goal = { pos = pos, t = sched.clock }
		moving.humanoids[self] = true
	end
	function hum.methods.Move(self, dir)
		data(self).props.MoveDirection = dir
	end
	function hum.methods.SetStateEnabled(self, state, on)
		local d = data(self)
		d.stateOff = d.stateOff or {}
		d.stateOff[state] = if on then nil else true
	end
	function hum.methods.GetStateEnabled(self, state)
		local d = data(self)
		return not (d.stateOff and d.stateOff[state])
	end
	function hum.methods.ChangeState(self, state)
		local d = data(self)
		local old = d.state or E.HumanoidStateType.Running
		d.state = state
		if old ~= state then
			fire(self, "StateChanged", old, state)
		end
	end
	function hum.methods.GetState(self)
		return data(self).state or E.HumanoidStateType.Running
	end
	hum.methods.UnequipTools = noop
	function hum.methods.GetAccessories(self)
		return {}
	end
	function hum.methods.GetAppliedDescription()
		return I.create("HumanoidDescription")
	end
	hum.methods.ApplyDescription = noop
	hum.methods.ApplyDescriptionAsync = noop
	hum.methods.BuildRigFromAttachments = noop

	local function loadAnimation(self, anim)
		if rt.typeof(anim) ~= "Instance" or not anim:IsA("Animation") then
			error("LoadAnimation expects an Animation", 2)
		end
		local t = I.create("AnimationTrack")
		data(t).props.Animation = anim
		data(t).props.Length = 1
		data(t).props.Speed = 1
		data(self).tracks = data(self).tracks or {}
		table.insert(data(self).tracks, t)
		return t
	end
	for _, name in { "Animator", "Humanoid", "AnimationController" } do
		local c = class(name)
		c.methods.LoadAnimation = loadAnimation
		function c.methods.GetPlayingAnimationTracks(self)
			local out = {}
			for _, t in data(self).tracks or {} do
				if t.IsPlaying then
					table.insert(out, t)
				end
			end
			return out
		end
	end
	local track = class("AnimationTrack")
	function track.methods.Play(self, _fade, weight, speed)
		local d = data(self)
		d.props.IsPlaying = true
		d.props.Speed = speed or 1
		d.run = (d.run or 0) + 1
		local run = d.run
		if not self.Looped then
			task.delay(self.Length / math.max(0.01, math.abs(d.props.Speed)), function()
				if d.run == run and d.props.IsPlaying then
					d.props.IsPlaying = false
					fire(self, "Stopped")
					fire(self, "Ended")
				end
			end)
		end
	end
	function track.methods.Stop(self)
		local d = data(self)
		if d.props.IsPlaying then
			d.props.IsPlaying = false
			fire(self, "Stopped")
			fire(self, "Ended")
		end
	end
	function track.methods.AdjustSpeed(self, s)
		data(self).props.Speed = s or 1
	end
	function track.methods.AdjustWeight(self, w)
		data(self).props.WeightTarget = w or 1
	end
	function track.methods.GetTimeOfKeyframe()
		return 0
	end
	function track.methods.GetMarkerReachedSignal(self, name)
		return I.signal(self, "KeyframeReached")
	end

	-- Constraints
	for _, spec in { { "AlignPosition", "aligns" }, { "AlignOrientation", "orients" }, { "LinearVelocity", "pushes" } } do
		class(spec[1]).methods.__created = function(self)
			moving[spec[2]][self] = true
		end
	end

	-- Moves a root together with its model (welds aren't simulated).
	local function carry(p, cf)
		local m = p:FindFirstAncestorOfClass("Model")
		if m and data(m).props.PrimaryPart == p then
			m:PivotTo(cf)
		else
			p.CFrame = cf
		end
	end

	-- One physics step. Crude on purpose: things arrive where scripts send them.
	function rt.physics(dt)
		for h in moving.humanoids do
			local d = data(h)
			local goal = d.goal
			local root = rootOf(h)
			if not goal or not root or not I.inGame(h) then
				moving.humanoids[h] = nil
				continue
			end
			if d.props.Health == 0 then
				continue
			end
			local delta = goal.pos - root.Position
			delta = V3.new(delta.X, 0, delta.Z)
			local dist = delta.Magnitude
			if dist <= 0.5 or sched.clock - goal.t > 8 then
				d.goal = nil
				d.props.MoveDirection = V3.zero
				moving.humanoids[h] = nil
				fire(h, "MoveToFinished", dist <= 0.5)
				continue
			end
			local stepLen = math.min(dist, h.WalkSpeed * dt)
			if stepLen > 0 and not root.Anchored then
				d.props.MoveDirection = delta.Unit
				local at = root.Position + delta.Unit * stepLen
				d.parent:PivotTo(CF.lookAt(at, at + delta))
			end
		end
		for a in moving.aligns do
			local att = data(a).props.Attachment0
			local p = att and data(att).parent
			if data(a).locked then
				moving.aligns[a] = nil
			elseif p and a.Enabled and not p.Anchored and I.inGame(a) then
				local delta = a.Position - p.Position
				local dist = delta.Magnitude
				if dist > 0.05 then
					local len = math.min(dist, math.min(a.MaxVelocity, 1e5) * dt)
					carry(p, p.CFrame + delta.Unit * len)
				end
			end
		end
		for a in moving.orients do
			local att = data(a).props.Attachment0
			local p = att and data(att).parent
			if data(a).locked then
				moving.orients[a] = nil
			elseif p and a.Enabled and not p.Anchored and I.inGame(a) then
				carry(p, a.CFrame.Rotation + p.Position)
			end
		end
		for a in moving.pushes do
			local att = data(a).props.Attachment0
			local p = att and data(att).parent
			if data(a).locked then
				moving.pushes[a] = nil
			elseif p and a.Enabled and not p.Anchored and I.inGame(a) then
				local v = a.VectorVelocity
				if a.VelocityConstraintMode == E.VelocityConstraintMode.Line then
					v = a.LineDirection * a.LineVelocity
				end
				if v.Magnitude > 0.01 then
					local pos = p.Position + v * dt
					carry(p, p.CFrame.Rotation + V3.new(pos.X, math.max(0.3, pos.Y), pos.Z))
				end
			end
		end
		for p, floor in moving.falling do
			local d = data(p)
			local v = d.props.AssemblyLinearVelocity
			if not I.inGame(p) or d.props.Anchored or not v then
				moving.falling[p] = nil
				continue
			end
			v -= V3.yAxis * 196.2 * dt
			local pos = p.Position + v * dt
			if pos.Y <= floor then
				pos = V3.new(pos.X, floor, pos.Z)
				d.props.AssemblyLinearVelocity = V3.zero
				moving.falling[p] = nil
			else
				d.props.AssemblyLinearVelocity = v
			end
			local keep = moving.falling[p]
			carry(p, p.CFrame.Rotation + pos)
			moving.falling[p] = keep
		end
	end

	-- Values, sounds, effects ---------------------------------------------------------------------------------

	local sound = class("Sound")
	function sound.get.IsLoaded()
		return true
	end
	function sound.get.IsPlaying(_, d)
		return d.playing == true
	end
	function sound.get.Playing(_, d)
		return d.playing == true
	end
	function sound.set.Playing(self, v)
		if v then
			self:Play()
		else
			self:Stop()
		end
	end
	function sound.get.TimeLength()
		return 1
	end
	local function play(self)
		local d = data(self)
		d.playing = true
		d.run = (d.run or 0) + 1
		local run = d.run
		fire(self, "Played", self.SoundId)
		if not self.Looped then
			task.delay(1 / math.max(0.05, self.PlaybackSpeed), function()
				if d.run == run and d.playing then
					d.playing = false
					fire(self, "Ended", self.SoundId)
				end
			end)
		end
	end
	sound.methods.Play = play
	sound.methods.Resume = play
	function sound.methods.Stop(self)
		data(self).playing = false
		fire(self, "Stopped", self.SoundId)
	end
	function sound.methods.Pause(self)
		data(self).playing = false
		fire(self, "Paused", self.SoundId)
	end
	class("ParticleEmitter").methods.Emit = function(_, n)
		assert(n == nil or type(n) == "number", "ParticleEmitter:Emit expects a number")
	end
	class("ParticleEmitter").methods.Clear = noop
	class("Trail").methods.Clear = noop
	local action = class("InputAction") -- only what a script fires; keys don't drive it
	function action.methods.Fire(self, state)
		rt.fired[self.Name] = state
	end

	local bindable = class("BindableEvent")
	function bindable.methods.Fire(self, ...)
		sched.fire(I.signal(self, "Event"), ...)
	end

	-- Remotes ---------------------------------------------------------------------------------------------------

	-- What Roblox would deliver on the other side. `report` gets data the engine silently drops or mangles.
	local function wire(v, path, report, seen)
		local t = rt.typeof(v)
		if t == "Instance" then
			if not I.inGame(v) then
				if report and not data(v).wasInGame then -- something removed a moment ago is normal
					report(`{path}: Instance {v.Name} isn't in the game, arrives as nil`)
				end
				return nil
			end
			return v
		elseif t == "table" then
			seen = seen or {}
			if seen[v] then
				error("tables cannot be cyclic", 0)
			end
			seen[v] = true
			local out = {}
			local n, strings, count = #v, false, 0
			for k, x in v do
				count += 1
				if type(k) == "string" then
					strings = true
				elseif type(k) ~= "number" then
					if report then
						report(`{path}: key of type {rt.typeof(k)} doesn't survive a remote`)
					end
					continue
				end
				out[k] = wire(x, `{path}.{tostring(k)}`, report, seen)
			end
			if report and not strings and count > n then
				report(`{path}: array with holes (or sparse numeric keys): values after the first gap are lost`)
			elseif report and strings and n > 0 then
				report(`{path}: mixed array and dictionary: the string keys are lost`)
			end
			seen[v] = nil
			return out
		elseif t == "function" or t == "thread" then
			if report then
				report(`{path}: a {t} can't be sent through a remote`)
			end
			return nil
		end
		return v
	end
	local function wireAll(remote, dir, args, report)
		local out = { n = args.n }
		for i = 1, args.n do
			out[i] = wire(args[i], `{remote.Name} {dir} arg{i}`, report)
		end
		return out
	end
	rt.wireAll = wireAll

	local function deliver(self, player, args)
		table.insert(rt.sent, {
			remote = self.Name,
			player = player,
			args = args,
			at = sched.clock,
		})
		local ctx = rt.clients[player]
		if ctx then
			local d = data(self)
			d.inbox = d.inbox or {}
			local sig = d.clientSignals and d.clientSignals[player]
			if sig and sched.count(sig) > 0 then
				sched.fire(sig, table.unpack(args, 1, args.n))
			else
				d.inbox[player] = d.inbox[player] or {}
				table.insert(d.inbox[player], args) -- Roblox queues events until the first connection
			end
		end
	end
	for _, name in { "RemoteEvent", "UnreliableRemoteEvent" } do
		local re = class(name)
		function re.methods.FireClient(self, player, ...)
			serverOnly("FireClient")
			if rt.typeof(player) ~= "Instance" or not player:IsA("Player") then
				error(`FireClient: player argument must be a Player object, got {rt.typeof(player)}`, 2)
			end
			if data(player).parent == nil then
				return
			end
			deliver(self, player, wireAll(self, "to client", table.pack(...), rt.harnessWarn))
		end
		function re.methods.FireAllClients(self, ...)
			serverOnly("FireAllClients")
			local args = wireAll(self, "to all clients", table.pack(...), rt.harnessWarn)
			for _, p in rt.players do
				deliver(self, p, args)
			end
		end
		function re.methods.FireServer(self, ...)
			clientOnly("FireServer")
			local args = wireAll(self, "to server", table.pack(...), rt.harnessWarn)
			table.insert(rt.clientSent, { remote = self.Name, player = sched.ctx.player, args = args, at = sched.clock })
			sched.fire(I.signal(self, "OnServerEvent"), sched.ctx.player, table.unpack(args, 1, args.n))
		end
		function re.get.OnClientEvent(self, d)
			clientOnly("OnClientEvent")
			local player = sched.ctx.player
			d.clientSignals = d.clientSignals or {}
			local s = d.clientSignals[player]
			if not s then
				s = sched.newSignal(`{d.name}.OnClientEvent`)
				rawget(s, "d").onConnect = function()
					local waiting = d.inbox and d.inbox[player]
					if waiting then
						d.inbox[player] = nil
						sched.enqueue(function()
							for _, args in waiting do
								sched.fire(s, table.unpack(args, 1, args.n))
							end
						end)
					end
				end
				d.clientSignals[player] = s
			end
			return s
		end
		function re.methods.__onOnServerEvent()
			serverOnly("OnServerEvent")
		end
	end

	-- GUI ---------------------------------------------------------------------------------------------------------

	local gui = class("GuiObject")
	local function viewport()
		local cam = rt.workspace.CurrentCamera
		return if cam then cam.ViewportSize else V2.new(1422, 800)
	end
	local function absSize(self)
		local d = data(self)
		if d.class.isA.LayerCollector then
			return viewport()
		end
		if not d.class.isA.GuiObject then
			return viewport()
		end
		local base = if d.parent then absSize(d.parent) else V2.zero
		local s = self.Size
		return V2.new(s.X.Scale * base.X + s.X.Offset, s.Y.Scale * base.Y + s.Y.Offset)
	end
	local function absPos(self)
		local d = data(self)
		if not d.class.isA.GuiObject or not d.parent then
			return V2.zero
		end
		local base, at, p, a = absSize(d.parent), absPos(d.parent), self.Position, self.AnchorPoint
		local s = absSize(self)
		return V2.new(
			at.X + p.X.Scale * base.X + p.X.Offset - a.X * s.X,
			at.Y + p.Y.Scale * base.Y + p.Y.Offset - a.Y * s.Y
		)
	end
	for _, name in { "GuiObject", "LayerCollector" } do
		class(name).get.AbsoluteSize = absSize
		class(name).get.AbsolutePosition = absPos
	end
	function gui.methods.TweenPosition(self, pos)
		self.Position = pos
		return true
	end
	gui.methods.CaptureFocus = noop
	local scrolling = class("ScrollingFrame")
	scrolling.get.AbsoluteWindowSize = absSize
	scrolling.get.AbsoluteCanvasSize = absSize
	for _, name in { "TextLabel", "TextButton", "TextBox" } do
		local c = class(name)
		function c.get.TextBounds(self)
			return V2.new(#self.Text * self.TextSize * 0.5, self.TextSize)
		end
		function c.get.TextFits()
			return true
		end
		function c.get.ContentText(self)
			return self.Text
		end
	end
	for _, name in { "UIListLayout", "UIGridLayout", "UIPageLayout", "UITableLayout" } do
		class(name).get.AbsoluteContentSize = function(self)
			local h, w = 0, 0
			for _, c in if data(self).parent then data(self).parent:GetChildren() else {} do
				if data(c).class.isA.GuiObject and c.Visible then
					local s = absSize(c)
					h += s.Y
					w = math.max(w, s.X)
				end
			end
			return V2.new(w, h)
		end
	end
	local box = class("TextBox")
	function box.methods.CaptureFocus(self)
		rt.focused = self
		fire(self, "Focused")
	end
	function box.methods.ReleaseFocus(self, submitted)
		if rt.focused == self then
			rt.focused = nil
			fire(self, "FocusLost", submitted == true, nil)
		end
	end
	function box.methods.IsFocused(self)
		return rt.focused == self
	end

	-- Services ------------------------------------------------------------------------------------------------------

	local dm = class("DataModel")
	function dm.methods.GetService(self, name)
		return rt.service(name)
	end
	function dm.methods.FindService(self, name)
		local ok, s = pcall(rt.service, name)
		return if ok then s else nil
	end
	function dm.methods.IsLoaded()
		return true
	end
	function dm.methods.BindToClose(self, fn)
		serverOnly("BindToClose")
		table.insert(rt.closing, fn)
	end
	function dm.get.PlaceId()
		return rt.options.placeId or 0
	end
	function dm.get.JobId()
		return "harness"
	end
	function dm.get.PrivateServerId()
		return ""
	end

	local settings = class("UserSettings")
	function settings.methods.GetService(_, name)
		assert(name == "UserGameSettings", `UserSettings():GetService("{name}") isn't mocked`)
		return rt.gameSettings
	end
	settings.get.GameSettings = function()
		return rt.gameSettings
	end
	function settings.methods.IsUserFeatureEnabled()
		return false
	end

	local run = class("RunService")
	function run.methods.IsServer()
		return sched.ctx == nil or sched.ctx.kind == "server"
	end
	function run.methods.IsClient()
		return sched.ctx ~= nil and sched.ctx.kind == "client"
	end
	function run.methods.IsStudio()
		return rt.options.studio == true
	end
	function run.methods.IsRunning()
		return true
	end
	function run.methods.IsRunMode()
		return false
	end
	function run.methods.IsEdit()
		return false
	end
	rt.renderSteps = {}
	rt.fired = {} -- InputAction name -> last state
	function run.methods.BindToRenderStep(self, name, priority, fn)
		clientOnly("BindToRenderStep")
		assert(type(name) == "string" and type(priority) == "number" and type(fn) == "function", "BindToRenderStep(name, priority, function)")
		table.insert(rt.renderSteps, { name = name, priority = priority, fn = fn, ctx = sched.ctx })
		table.sort(rt.renderSteps, function(a, b)
			return a.priority < b.priority
		end)
	end
	function run.methods.BindToSimulation(self, fn)
		assert(type(fn) == "function", "BindToSimulation(function)")
		return self.PreSimulation:Connect(fn)
	end
	function run.methods.UnbindFromRenderStep(self, name)
		for i = #rt.renderSteps, 1, -1 do
			if rt.renderSteps[i].name == name then
				table.remove(rt.renderSteps, i)
			end
		end
	end
	for _, ev in { "RenderStepped", "PreRender" } do
		run.methods["__on" .. ev] = function()
			clientOnly(ev)
		end
	end

	local players = class("Players")
	function players.get.LocalPlayer()
		return if sched.ctx then sched.ctx.player else nil
	end
	function players.methods.GetPlayers()
		return table.clone(rt.players)
	end
	function players.methods.GetPlayerByUserId(_, id)
		if type(id) ~= "number" then
			error(`Unable to cast {rt.typeof(id)} to int64`, 2)
		end
		for _, p in rt.players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	function players.methods.GetPlayerFromCharacter(_, char)
		if char ~= nil and rt.typeof(char) ~= "Instance" then
			error(`Unable to cast {rt.typeof(char)} to Instance`, 2)
		end
		for _, p in rt.players do
			if char and p.Character == char then
				return p
			end
		end
		return nil
	end
	function players.methods.GetNameFromUserIdAsync(_, id)
		task.wait(0.05)
		return `Player{id}`
	end
	function players.methods.GetUserThumbnailAsync()
		task.wait(0.05)
		return "rbxasset://textures/ui/GuiImagePlaceholder.png", true
	end

	local player = class("Player")
	function player.methods.LoadCharacterAsync(self)
		serverOnly("LoadCharacterAsync")
		rt.loadCharacter(self)
	end
	player.methods.LoadCharacter = player.methods.LoadCharacterAsync
	function player.methods.Kick(self, message)
		rt.kicks[self.UserId] = message or ""
		sched.enqueue(rt.removePlayer, self)
	end
	function player.methods.DistanceFromCharacter(self, pos)
		local root = self.Character and self.Character:FindFirstChild("HumanoidRootPart")
		return if root then (root.Position - pos).Magnitude else 0
	end
	function player.methods.IsFriendsWithAsync()
		return false
	end
	player.methods.IsFriendsWith = player.methods.IsFriendsWithAsync
	function player.methods.GetRankInGroupAsync()
		return 0
	end
	function player.methods.IsInGroupAsync()
		return false
	end
	function player.methods.GetNetworkPing()
		return 0.05
	end
	function player.methods.GetJoinData()
		return {}
	end
	function player.methods.HasAppearanceLoaded()
		return true
	end
	function player.methods.RequestStreamAroundAsync(_, at)
		assert(typeof(at) == "Vector3", "RequestStreamAroundAsync expects a Vector3")
		task.wait(0.1)
	end
	player.methods.Move = noop
	player.methods.AddReplicationFocus = noop
	player.methods.RemoveReplicationFocus = noop
	function player.methods.GetMouse(self)
		local d = data(self)
		if not d.mouse then
			d.mouse = I.create("PlayerMouse")
			data(d.mouse).props.Hit = CF.identity
		end
		return d.mouse
	end

	local cs = class("CollectionService")
	local function inst(v, what)
		if rt.typeof(v) ~= "Instance" then
			error(`{what}: Instance expected, got {rt.typeof(v)}`, 3)
		end
		return v
	end
	function cs.methods.AddTag(_, x, tag)
		inst(x, "AddTag"):AddTag(tag)
	end
	function cs.methods.RemoveTag(_, x, tag)
		inst(x, "RemoveTag"):RemoveTag(tag)
	end
	function cs.methods.HasTag(_, x, tag)
		return inst(x, "HasTag"):HasTag(tag)
	end
	function cs.methods.GetTags(_, x)
		return x:GetTags()
	end
	function cs.methods.GetTagged(_, tag)
		return table.clone(I.tagEntry(tag).list)
	end
	function cs.methods.GetInstanceAddedSignal(_, tag)
		return I.tagEntry(tag).added
	end
	function cs.methods.GetInstanceRemovedSignal(_, tag)
		return I.tagEntry(tag).removed
	end

	local http = class("HttpService")
	function http.methods.GenerateGUID(_, braces)
		local s = ("xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx"):gsub("x", function()
			return string.format("%x", rt.rng:NextInteger(0, 15))
		end)
		return if braces == false then s:upper() else "{" .. s:upper() .. "}"
	end
	function http.methods.JSONEncode(_, v)
		return serde.encode("json", v)
	end
	function http.methods.JSONDecode(_, s)
		return serde.decode("json", s)
	end
	function http.methods.UrlEncode(_, s)
		return (s:gsub("[^%w%-_%.~]", function(c)
			return string.format("%%%02X", c:byte())
		end))
	end

	local tween = class("TweenService")
	function tween.methods.Create(_, target, info, goal)
		if rt.typeof(target) ~= "Instance" then
			error(`TweenService:Create property target must be an Instance, got {rt.typeof(target)}`, 2)
		end
		if rt.typeof(info) ~= "TweenInfo" then
			error(`TweenService:Create expects a TweenInfo, got {rt.typeof(info)}`, 2)
		end
		if type(goal) ~= "table" then
			error("TweenService:Create expects a goal table", 2)
		end
		for k, v in goal do
			local current = target[k] -- unknown property names fail here
			if rt.typeof(current) ~= rt.typeof(v) and not (rt.typeof(current) == "EnumItem") then
				error(
					`TweenService:Create property named '{k}' cannot be tweened due to type mismatch (property is a '{rt.typeof(
						current
					)}', but given type is '{rt.typeof(v)}')`,
					2
				)
			end
		end
		local t = I.create("Tween")
		data(t).props.TweenInfo = info
		data(t).props.Instance = target
		data(t).goal = goal
		return t
	end
	function tween.methods.GetValue(_, alpha)
		return alpha
	end
	local tw = class("Tween")
	function tw.methods.Play(self)
		local d = data(self)
		d.run = (d.run or 0) + 1
		local run = d.run
		d.props.PlaybackState = E.PlaybackState.Playing
		local info = d.props.TweenInfo
		if info.RepeatCount < 0 then
			return
		end
		local total = info.DelayTime + info.Time * (1 + info.RepeatCount) * (if info.Reverses then 2 else 1)
		task.delay(total, function()
			if d.run ~= run then
				return
			end
			if not info.Reverses and data(d.props.Instance).locked == false then
				for k, v in d.goal do
					d.props.Instance[k] = v
				end
			end
			d.props.PlaybackState = E.PlaybackState.Completed
			fire(self, "Completed", E.PlaybackState.Completed)
		end)
	end
	local function stop(self)
		local d = data(self)
		if d.props.PlaybackState == E.PlaybackState.Playing then
			d.run += 1
			d.props.PlaybackState = E.PlaybackState.Cancelled
			fire(self, "Completed", E.PlaybackState.Cancelled)
		end
	end
	tw.methods.Cancel = stop
	tw.methods.Pause = stop

	class("Debris").methods.AddItem = function(_, x, seconds)
		inst(x, "Debris:AddItem")
		assert(seconds == nil or type(seconds) == "number", "Debris:AddItem expects a number of seconds")
		task.delay(seconds or 10, function()
			x:Destroy()
		end)
	end

	local text = class("TextService")
	function text.methods.GetTextSize(_, s, size)
		return V2.new(#s * size * 0.5, size)
	end
	function text.methods.GetTextBoundsAsync(_, params)
		return V2.new(#params.Text * params.Size * 0.5, params.Size)
	end
	-- rt.textFilterFails makes the call throw (as it does in outages); "badword" is what the filter censors.
	function text.methods.FilterStringAsync(_, s, userId)
		serverOnly("FilterStringAsync")
		assert(type(s) == "string", "FilterStringAsync expects a string")
		assert(type(userId) == "number", "FilterStringAsync expects a UserId")
		task.wait(0.1)
		if rt.textFilterFails then
			error("TextService: filtering is unavailable", 2)
		end
		local r = I.create("TextFilterResult")
		data(r).text = s:gsub("badword", "#######")
		return r
	end
	local filterResult = class("TextFilterResult")
	for _, m in {
		"GetNonChatStringForBroadcastAsync",
		"GetNonChatStringForUserAsync",
		"GetChatForUserAsync",
	} do
		filterResult.methods[m] = function(self)
			task.wait(0.05)
			return data(self).text
		end
	end

	class("PolicyService").methods.GetPolicyInfoForPlayerAsync = function(_, p)
		inst(p, "GetPolicyInfoForPlayerAsync")
		task.wait(0.1)
		if rt.policyFails then
			error("PolicyService is unavailable", 2)
		end
		return {
			ArePaidRandomItemsRestricted = rt.paidRandomRestricted == true,
			IsPaidItemTradingAllowed = true,
			IsSubjectToChinaPolicies = false,
			AllowedExternalLinkReferences = {},
			IsEligibleToPurchaseSubscription = true,
			AreAdsAllowed = true,
		}
	end

	local paths = class("PathfindingService")
	function paths.methods.CreatePath()
		return I.create("Path")
	end
	local path = class("Path")
	function path.methods.ComputeAsync(self, a, b)
		data(self).points = { a, b }
		task.wait(0.02)
		data(self).props.Status = E.PathStatus.Success
	end
	function path.methods.GetWaypoints(self)
		local out = {}
		for _, p in data(self).points or {} do
			table.insert(out, Types.PathWaypoint.new(p))
		end
		return out
	end
	path.methods.CheckOcclusionAsync = function()
		return -1
	end

	class("ContentProvider").methods.PreloadAsync = function() end
	class("Lighting").methods.GetMinutesAfterMidnight = function(self)
		return self.ClockTime * 60
	end
	class("Lighting").methods.SetMinutesAfterMidnight = function(self, m)
		self.ClockTime = m / 60 % 24
	end
	local starterGui = class("StarterGui")
	starterGui.methods.SetCoreGuiEnabled = noop
	starterGui.methods.SetCore = noop
	function starterGui.methods.GetCoreGuiEnabled()
		return true
	end

	-- Input
	local uis = class("UserInputService")
	rt.keysDown = {}
	rt.mouse = V2.new(711, 400)
	local flags = { KeyboardEnabled = true, MouseEnabled = true, TouchEnabled = false, GamepadEnabled = false }
	rt.inputFlags = flags
	for k in flags do
		uis.get[k] = function()
			return flags[k]
		end
	end
	function uis.get.PreferredInput()
		return if flags.TouchEnabled and not flags.KeyboardEnabled
			then E.PreferredInput.Touch
			else E.PreferredInput.KeyboardAndMouse
	end
	function uis.methods.GetMouseLocation()
		return rt.mouse
	end
	function uis.methods.GetMouseDelta()
		return V2.zero
	end
	function uis.methods.GetFocusedTextBox()
		return rt.focused
	end
	function uis.methods.IsKeyDown(_, key)
		assert(rt.typeof(key) == "EnumItem", "IsKeyDown expects an Enum.KeyCode")
		return rt.keysDown[key] == true
	end
	function uis.methods.IsMouseButtonPressed(_, b)
		return rt.keysDown[b] == true
	end
	function uis.methods.IsGamepadButtonDown()
		return false
	end
	function uis.methods.GetKeysPressed()
		return {}
	end
	function uis.methods.GetMouseButtonsPressed()
		return {}
	end
	function uis.methods.GetGamepadState()
		return {}
	end
	function uis.methods.GetConnectedGamepads()
		return {}
	end
	function uis.methods.GetLastInputType()
		return if flags.TouchEnabled then E.UserInputType.Touch else E.UserInputType.MouseMovement
	end
	function uis.methods.GetStringForKeyCode(_, key)
		return key.Name
	end
	function uis.methods.GetImageForKeyCode()
		return ""
	end
	local guiService = class("GuiService")
	function guiService.methods.GetGuiInset()
		return V2.new(0, 58), V2.zero
	end
	function guiService.methods.IsTenFootInterface()
		return false
	end
	guiService.methods.Select = noop
	local haptics = class("HapticService")
	haptics.methods.SetMotor = noop
	function haptics.methods.IsVibrationSupported()
		return false
	end
end

return Methods
