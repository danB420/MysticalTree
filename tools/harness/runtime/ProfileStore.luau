--!nolint
-- In-memory replacement for src/server/Vendor/ProfileStore.luau. Same calls the game uses; saved data lives in
-- rt.storage (pass the same table to a second Runtime to simulate a rejoin on another server). What gets saved is
-- checked the way a DataStore would: only JSON-safe values survive.

local ProfileStore = {}

local function deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = deepCopy(v)
	end
	return out
end

local function reconcile(target, template)
	for k, v in template do
		if type(k) == "string" then
			if target[k] == nil then
				target[k] = deepCopy(v)
			elseif type(target[k]) == "table" and type(v) == "table" then
				reconcile(target[k], v)
			end
		end
	end
end

-- Returns a list of problems; empty = safe to save.
function ProfileStore.check(v, path, out)
	out = out or {}
	path = path or "Data"
	local t = typeof(v)
	if t == "table" then
		if getmetatable(v) ~= nil then
			table.insert(out, `{path}: {tostring(v)} (an object) can't be saved`)
			return out
		end
		local n, strings, count = #v, 0, 0
		for k, x in v do
			count += 1
			if type(k) == "string" then
				strings += 1
			elseif type(k) ~= "number" then
				table.insert(out, `{path}: key of type {typeof(k)}`)
			end
			ProfileStore.check(x, `{path}.{tostring(k)}`, out)
		end
		if strings > 0 and strings < count then
			table.insert(out, `{path}: mixed string and number keys`)
		elseif strings == 0 and count > n then
			table.insert(out, `{path}: array with holes`)
		end
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			table.insert(out, `{path}: {v}`)
		end
	elseif t ~= "string" and t ~= "boolean" and t ~= "nil" then
		table.insert(out, `{path}: {t} can't be saved`)
	end
	return out
end

function ProfileStore.new(rt)
	local sched = rt.sched
	local lib = { IsClosing = false, IsCriticalState = false, DataStoreState = "Access" }
	lib.OnError = sched.newSignal("OnError")
	lib.OnOverwrite = sched.newSignal("OnOverwrite")
	lib.OnCriticalToggle = sched.newSignal("OnCriticalToggle")
	function lib.SetConstant() end

	function lib.New(storeName, template)
		assert(type(storeName) == "string", "ProfileStore.New: store name must be a string")
		local problems = ProfileStore.check(template, "TEMPLATE")
		if #problems > 0 then
			error("ProfileStore template can't be saved: " .. table.concat(problems, "; "))
		end
		local store = { Name = storeName }
		rt.storage[storeName] = rt.storage[storeName] or {}
		local saved = rt.storage[storeName]

		function store:StartSessionAsync(key, params)
			sched.task.wait(0.2)
			while rt.sessions[key] do
				if params and params.Cancel and params.Cancel() then
					return nil
				end
				sched.task.wait(0.2)
			end
			if params and params.Cancel and params.Cancel() then
				return nil
			end
			if rt.dataFails then
				return nil
			end
			local profile = {
				Data = deepCopy(if saved[key] then saved[key] else template),
				UserIds = {},
				Key = key,
				ProfileStore = store,
				FirstSessionTime = sched.time(),
				SessionLoadCount = 1,
				RobloxMetaData = {},
				OnSave = sched.newSignal("OnSave"),
				OnLastSave = sched.newSignal("OnLastSave"),
				OnSessionEnd = sched.newSignal("OnSessionEnd"),
				OnAfterSave = sched.newSignal("OnAfterSave"),
			}
			local active = true
			rt.sessions[key] = profile
			local function save()
				local bad = ProfileStore.check(profile.Data)
				if #bad > 0 then
					rt.onError("[DataStore] unsaveable profile data: " .. table.concat(bad, "; "), nil, sched.ctx)
				end
				saved[key] = deepCopy(profile.Data)
			end
			function profile:IsActive()
				return active
			end
			function profile:Reconcile()
				reconcile(self.Data, template)
			end
			function profile:AddUserId(id)
				table.insert(self.UserIds, id)
			end
			function profile:RemoveUserId() end
			function profile:Save()
				if active then
					sched.fire(profile.OnSave)
					save()
				end
			end
			function profile:EndSession()
				if not active then
					return
				end
				sched.fire(profile.OnSave)
				sched.fire(profile.OnLastSave, "Manual")
				save()
				active = false
				rt.sessions[key] = nil
				sched.fire(profile.OnSessionEnd)
			end
			return profile
		end
		store.Mock = store
		return store
	end
	return lib
end

return ProfileStore
