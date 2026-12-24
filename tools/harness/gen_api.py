#!/usr/bin/env python3
"""Regenerates api.txt (every Roblox class, property, method, event and enum) from luau-lsp's globalTypes.d.luau.

usage: python3 tools/harness/gen_api.py /path/to/globalTypes.d.luau
Source: https://github.com/JohnnyMorganz/luau-lsp/releases (globalTypes.d.luau)

Line format  class: C|Name|Super|prop:Type,...|method,...|event,...      enum: E|Name|Item,...
"""
import os
import re
import sys

src = open(sys.argv[1], encoding="utf-8").read().split("\n")
classes, enums = {}, {}
i = 0
while i < len(src):
    m = re.match(r"declare extern type (\w+)(?: extends (\w+))? with", src[i])
    if not m:
        i += 1
        continue
    name, sup = m.group(1), m.group(2) or ""
    body = []
    if not re.search(r"\bend$", src[i]):
        i += 1
        while src[i] != "end":
            body.append(src[i])
            i += 1
    i += 1
    if name.startswith("Enum"):
        if name.endswith("_INTERNAL"):
            items = [x.group(1) for x in (re.match(r"\t(\w+): Enum\w+$", b) for b in body) if x]
            enums[name[4:-9]] = items
        continue
    props, methods, events = [], [], []
    for b in body:
        f = re.match(r"\s+function (\w+)\(", b)
        p = re.match(r"\s+(?:read )?(\w+): (.+)$", b)
        if f:
            if f.group(1) not in methods:
                methods.append(f.group(1))
        elif p:
            if p.group(2).startswith("RBXScriptSignal"):
                events.append(p.group(1))
            else:
                t = p.group(2).strip()
                if not re.match(r"^\w+\??$", t):
                    t = "any"
                props.append(f"{p.group(1)}:{t}")
    classes[name] = (sup, props, methods, events)


def is_instance(n):
    while n:
        if n == "Object":
            return True
        n = classes.get(n, ("",))[0]
    return False


out = [f"C|{n}|{s}|{','.join(p)}|{','.join(m)}|{','.join(e)}" for n, (s, p, m, e) in classes.items() if is_instance(n)]
out += [f"E|{n}|{','.join(v)}" for n, v in enums.items()]
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "api.txt")
open(path, "w", encoding="utf-8").write("\n".join(out) + "\n")
print(f"{path}: {len(classes)} types, {len(enums)} enums, {os.path.getsize(path) // 1024} KB")
