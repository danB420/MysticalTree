# Headless test harness

`tools/harness/run.sh` runs the real `src/` tree without Roblox Studio, on [lune](https://github.com/lune-org/lune)
(pinned in `rokit.toml`) with a mock DataModel. Nothing sleeps: time is virtual.

    tools/harness/run.sh              # everything (exit code 1 on failure)
    tools/harness/run.sh seeds forge  # files or cases whose name contains a word
    HARNESS_VERBOSE=1 tools/harness/run.sh

| Specs | What they are |
| --- | --- |
| `tests/*.spec.luau` | shared logic, `return { [name] = function(expect) }`; also run in Studio (`tests/TestRunner`) |
| `tests/server/*.spec.luau` | whole server, `return function(Harness) return { ... } end` |
| `tests/client/*.spec.luau` | the same with a client attached (keys, clicks, windows) |

    local rt, p = Harness.solo({ "Seeds" })     -- booted server + a Warrior; pending if the system doesn't exist
    Harness.goStation(p, "vault")
    p:fire("HomeAction", "bank")                -- one remote call; p:act() also lets 0.25 s pass
    rt:advance(5)                               -- simulate 5 s; rt:skip(3600) jumps the clocks an hour
    p:data(), p:snapshot(), p:events("GameEvent", "reward"), p:leave(), rt:join("dan", p.userId)

A case also fails when any game thread throws, when a remote or save would lose data (NaN, holes in arrays, mixed
tables), or when code touches something Roblox doesn't have. `rt:allow(pattern)` permits an expected error.

- "is real Roblox API without a mock": add it to `runtime/Methods.luau`.
- `api.txt` is the class/property/event/enum list; regenerate with `gen_api.py`.
- World art is absent on purpose: systems must work with their own stand-ins. Raycasts hit flat ground at y = 0
  (override with `rt.raycast`); physics only moves things where scripts send them.
- Not covered: real physics and collisions, streaming, rendering, animation timing, replication order, DataStore
  throttling.
