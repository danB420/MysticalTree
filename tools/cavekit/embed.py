"""cave.json (cave.py build) -> tools/worldgen/CaveData.luau"""
import json, os, sys
d = json.load(open(os.environ.get("CAVE_OUT", "/tmp/cave") + "/cave.json"))
# nothing tall between the last stepping stone and the chest
d["dress"] = [q for q in d["dress"] if not (q[0].startswith("Mush") and -5 < q[1] < 5.6 and -37 < q[3] < -26)]
def v(x):
    if isinstance(x, list): return "{" + ",".join(v(i) for i in x) + "}"
    return json.dumps(x) if isinstance(x, str) else f"{x:g}"
out = "--!strict\n-- Written by tools/cavekit/embed.py: what CaveKit needs besides the meshes (Roblox axes, floor at 0).\n-- stylua: ignore\nreturn {\n"
out += "".join(f"\t{k} = {{\n" + "".join("\t\t" + ", ".join(v(i) for i in l[a:a + 6]) + ",\n" for a in range(0, len(l), 6)) + "\t},\n" for k, l in d.items()) + "} :: { [string]: { any } }\n"
open(os.path.dirname(os.path.abspath(__file__)) + "/../worldgen/CaveData.luau", "w").write(out)
