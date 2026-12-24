--!strict
-- Replaces the game code in this place by an uploaded install package (tools/install/README.md). Edit mode only.
local ServerStorage = game:GetService("ServerStorage")

return function(id: number): string
	local InsertService = game:GetService("InsertService")
	local got = InsertService:LoadAssetVersion(InsertService:GetLatestAssetVersionAsync(id))
	local pack = got:FindFirstChild("Shared", true)
		and (got:FindFirstChild("Shared", true) :: Instance).Parent :: Instance
	local old = ServerStorage:FindFirstChild("_CodeBackup")
	if old then
		old:Destroy()
	end
	local backup = Instance.new("Folder")
	backup.Name = "_CodeBackup"
	backup.Parent = ServerStorage
	local places: { [string]: Instance } = {
		Shared = game:GetService("ReplicatedStorage"),
		Server = game:GetService("ServerScriptService"),
		Client = game:GetService("StarterPlayer").StarterPlayerScripts,
		Tests = ServerStorage,
	}
	local n = 0
	for name, home in places do
		local new = pack:FindFirstChild(name) :: Instance
		local was = home:FindFirstChild(name)
		if was then
			if was:IsA("BaseScript") then
				was.Enabled = false
			end
			was.Parent = backup
		end
		new.Parent = home
		n += #new:GetDescendants()
	end
	local tools = ServerStorage:FindFirstChild("DevTools") :: Instance
	for _, t in (pack:FindFirstChild("DevTools") :: Instance):GetChildren() do
		local was = tools:FindFirstChild(t.Name)
		if was then
			was:Destroy()
		end
		t.Parent = tools
	end
	got:Destroy()
	return `installed {n} scripts and folders`
end
