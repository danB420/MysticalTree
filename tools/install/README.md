# Putting the repo into Studio
1. `rojo build tools/install/install.project.json -o Install.rbxm`, upload it as a Model (Open Cloud assets API from Studio).
2. In Studio Edit mode run `tools/install/Install.luau` with the asset id. It replaces Shared, Server and Client whole, after
   copying the old ones to `ServerStorage._CodeBackup`, and refreshes the listed DevTools. Never during a playtest.
