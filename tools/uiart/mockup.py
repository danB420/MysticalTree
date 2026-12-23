"""Mock-ups of the HUD, the bag and the class picker with the painted art, laid out with the same numbers as the
Luau controllers (800 px design height, shown at 1280x720). Needs Chrome.
Run: python3 mockup.py <art folder> <font folder>"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons

ART, FONTS = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
BACK = sys.argv[3] if len(sys.argv) > 3 else ""
INK, BARK, CARD, LINE, GOLD, PARCH, DIM = "#1c161a", "#2c2224", "#3a2e2e", "#745a44", "#e2ba6c", "#f0e4cc", "#baa894"
MOSS, VIOLET, DANGER, HEALTH, XP = "#689254", "#7a5cb2", "#b24646", "#c44a4a", "#96ce78"
RAR = dict(Common="#beb8ac", Uncommon="#7ec468", Rare="#5c9ee2", Epic="#b070e6", Legendary="#f2b84a", Mythic="#ec5c80")
SL = {"window": ((180, 180, 332, 332), 512, 512, .62, 25), "panel": ((48, 48, 80, 80), 128, 128, .5, 1), "button": ((64, 45, 128, 55), 192, 96, .36, 1),
      "card": ((50, 50, 78, 78), 128, 128, .5, 1), "bar": ((48, 20, 80, 28), 128, 48, .42, 2)}


def mix(a, b, t):
    A, B = icons.rgb(a), icons.rgb(b)
    return "#%02x%02x%02x" % tuple(int(x + (y - x) * t) for x, y in zip(A, B))


def box(x, y, w, h, style="", inner="", z=1):
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;height:{h}px;z-index:{z};{style}">{inner}</div>'


TINT = {}


def frame(name, w, h, tint=None):
    (a, b, c, d), W, H, k, out = SL[name]
    src = f"{ART}/{name}.png"
    if tint:
        key = f"/tmp/tint_{name}_{tint[1:]}.png"
        if key not in TINT:
            im = icons.Image.open(src)
            arr = icons.np.asarray(im).astype(float)
            arr[..., :3] *= icons.np.array(icons.rgb(tint)) / 255
            icons.Image.fromarray(arr.astype("uint8"), "RGBA").save(key)
            TINT[key] = 1
        src = key
    t, r, bo, l = b, W - c, H - d, a
    return box(-out, -out, w + 2 * out, h + 2 * out, f"box-sizing:border-box;border-style:solid;border-width:{t*k}px {r*k}px {bo*k}px {l*k}px;border-image:url(file://{src}) {t} {r} {bo} {l} fill stretch;pointer-events:none", z=2)


def icon(name, x, y, px):
    i = icons.ORDER.index(name)
    k = px / 128
    return box(x, y, px, px, f"background:url(file://{ART}/atlas.png) {-(i%8)*px}px {-(i//8)*px}px/{1024*k}px {1024*k}px", z=4)


def text(s, x, y, w, size, color=PARCH, title=False, bold=False, align="left", shadow=False):
    f = "Fond" if title else "Merri"
    sh = f"text-shadow:0 0 3px {INK},0 0 2px {INK};" if shadow else ""
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;z-index:5;font:{"700" if bold else "400"} {size*.86 if not title else size}px {f};line-height:1.25;color:{color};text-align:{align};{sh}">{s}</div>'


def panel(x, y, w, h, inner="", bg=BARK, tint=None, alpha=1):
    return box(x, y, w, h, "", box(0, 0, w, h, f"background:{bg};border-radius:8px;opacity:{alpha}") + frame("panel", w, h, mix(tint, "#ffffff", .25) if tint else None) + inner)


def button(x, y, w, h, s, col=VIOLET, size=18):
    return box(x, y, w, h, "", box(0, 0, w, h, f"background:{col};border-radius:6px") + frame("button", w, h) + text(s, 4, (h - size * 1.25) / 2, w - 8, size, title=True, align="center", shadow=True), z=3)


def bar(x, y, w, h, f, col, s=""):
    return box(x, y, w, h, "", box(0, 0, w, h, "background:#0e0b14;border-radius:5px") + box(0, 0, w * f, h, f"background:linear-gradient({col},{mix(col, '#000000', .3)});border-radius:5px") + frame("bar", w, h) + text(s, 0, (h - 15) / 2, w, 13, align="center", shadow=True), z=3)


def ring(name, x, y, px, tint=None):
    k = 1.115 if name != "disc" else 1
    p = px * k
    src = f"{ART}/{name}.png"
    if tint:
        im = icons.np.asarray(icons.Image.open(src)).astype(float)
        im[..., :3] *= icons.np.array(icons.rgb(tint)) / 255
        src = f"/tmp/ring_{name}_{tint[1:]}.png"
        icons.Image.fromarray(im.astype("uint8"), "RGBA").save(src)
    return box(x - (p - px) / 2, y - (p - px) / 2, p, p, f"background:url(file://{src}) 0 0/100% 100%", z=3)


def emblem(ic, x, y, px, tint):
    return box(x, y, px, px, "", box(0, 0, px, px, f"border-radius:50%;background:linear-gradient(150deg,{mix(tint, INK, .55)},{mix(mix(tint, INK, .55), '#000000', .5)})") + ring("portrait", 0, 0, px, mix(tint, "#ffffff", .2)) + icon(ic, px * .17, px * .17, px * .66))


def slot(ic, cx, cy, px, tint, key, cd=0, t=""):
    x, y = cx - px / 2, cy - px / 2
    o = box(0, 0, px, px, f"border-radius:50%;background:{tint}") + icon(ic, px * .19, px * .19, px * .62)
    if cd:
        o += box(px * .09, px * .09, px * .82, px * .82, f"border-radius:50%;background:conic-gradient(transparent {360*(1-cd)}deg,rgba(10,7,12,.72) 0)", z=4)
        o += text(t, 0, px * .3, px, px * .36, bold=True, align="center", shadow=True)
    o += ring("slot", 0, 0, px)
    w = max(24, 12 + 9 * len(key))
    o += box(px / 2 - w / 2, px - 10, w, 19, f"background:{INK};border:1px solid {LINE};border-radius:5px;box-sizing:border-box", text(key, 0, 1, w, 13, bold=True, align="center"), z=6)
    return box(x, y, px, px, "", o)


W, H = 1422, 800
TOPBAR = 58


def hud():
    o = ""
    # identity
    o += box(12, 8 + TOPBAR, 300, 112, "", panel(46, 6, 222, 62, text("Level 12", 46, 7, 160, 17, bold=True) + bar(46, 34, 164, 17, .46, XP, "764 / 1,663"), alpha=.88)
             + box(82, 74, 176, 32, f"background:{INK};opacity:.8;border-radius:8px") + icon("gold", 90, 79, 22) + text("1,284", 118, 80, 80, 16, bold=True) + icon("ruby", 176, 79, 22) + text("35", 204, 80, 60, 16, bold=True)
             + box(0, 0, 76, 76, f"border-radius:50%;background:{mix('#689254', INK, .45)}", z=3) + ring("slot", 0, 0, 76) + icon("Ranger", 13, 13, 50))
    # seeds
    sx = W / 2 - 112
    o += box(sx, 8 + TOPBAR, 224, 54, f"background:rgba(28,22,26,.75);border:1.5px solid {LINE};border-radius:10px;box-sizing:border-box",
             "".join(box(10 + i * 49, 5, 42, 42, f"border-radius:50%;background:{'#3a2442' if i < 2 else '#120d11'};border:1.5px solid {'#b07ad6' if i < 2 else LINE};box-sizing:border-box") + (icon("seed", 13 + i * 49, 8, 36) if i < 2 else "") for i in range(3)) + text("2 / 3", 160, 17, 60, 14, DIM, bold=True))
    # dock
    for i, (ic, k) in enumerate((("bag", "B"), ("stats", "C"), ("quest", "J"), ("map", "M"), ("party", "P"), ("settings", ""))):
        x = W - 12 - 52 - (5 - i) * 60
        dot = box(38, 0, 14, 14, f"border-radius:50%;background:#e25c4c;border:1.5px solid {PARCH};box-sizing:border-box", z=6) if i in (0, 1) else ""
        o += box(x, 8 + TOPBAR, 52, 74, "", ring("disc", 0, 0, 52) + icon(ic, 9, 9, 34) + dot + text(k, 0, 54, 52, 13, bold=True, align="center", shadow=True))
    # quest tracker (another controller), drawn plainly to check the room it has
    o += panel(12, 196 + TOPBAR, 262, 92, text("First Roots", 14, 8, 230, 18, GOLD, title=True) + text("Defeat a Star Deer   1/3", 14, 36, 230, 14) + text("Bring a Soul Seed home", 14, 58, 230, 14, DIM), alpha=.85)
    # abilities
    for a in (("bow", -82, 64, mix("#aaeb78", INK, .68), "LMB", 0, ""), ("greatbow", 0, 78, mix("#aaeb78", INK, .68), "E", .62, "6"), ("dash", 79, 58, "#263432", "Ctrl", 0, "")):
        o += slot(a[0], W / 2 + a[1], H - 100, a[2], a[3], a[4], a[5], a[6])
    o += bar(W / 2 - 170, H - 42, 340, 24, .72, HEALTH, "187 / 260")
    for i in range(3):  # companion portraits (another controller)
        o += box(W / 2 - 205 - 48 - i * 55, H - 62 - 63, 48, 63, "", box(0, 0, 48, 48, f"background:{BARK};border:1.5px solid {list(RAR.values())[i]};border-radius:8px;box-sizing:border-box") + icon("creature", 8, 8, 32) + box(0, 52, 48, 7, f"background:{HEALTH};border-radius:3px"))
    # hint
    o += box(W / 2 - 120, H - 204, 240, 44, f"background:rgba(28,22,26,.9);border:1.5px solid {GOLD};border-radius:10px;box-sizing:border-box", box(9, 5, 30, 30, f"background:{GOLD};border-radius:6px", text("F", 0, 4, 30, 17, INK, bold=True, align="center")) + text("Open the Seed Vault", 50, 9, 190, 17, bold=True))
    # reward card + trip toast
    lines = (("bow", "Willowsong", RAR["Rare"]), ("gold", "120 gold", PARCH), ("xp", "340 XP", XP))
    o += panel(W - 276, H - 70 - 140, 264, 140, text("Quest reward", 14, 8, 230, 18, GOLD, title=True) + "".join(icon(a, 12, 38 + i * 32, 28) + text(b, 48, 42 + i * 32, 200, 15, c, bold=True) for i, (a, b, c) in enumerate(lines)), tint=GOLD, alpha=.92)
    o += box(W / 2 - 170, H - 292, 340, 36, f"background:rgba(28,22,26,.88);border:1.5px solid {LINE};border-radius:8px;box-sizing:border-box", text("Seeds banked. They're safe now.", 0, 6, 340, 17, XP, bold=True, align="center"))
    return o


def window(w, h, title, inner):
    x, y = (W - w) / 2, (H + TOPBAR - h) / 2
    return box(x, y, w, h, "", box(0, 0, w, h, f"background:linear-gradient({INK},#17120f);border-radius:10px;opacity:.97") + frame("window", w, h)
               + text(title, 60, 6, w - 120, 30, GOLD, title=True, align="center") + box(w / 2 - 150, 35, 300, 24, f"background:url(file://{ART}/divider.png) center/contain no-repeat", z=4)
               + button(w - 16 - 38, 14, 38, 36, "✕", DANGER) + box(20, 60, w - 40, h - 76, "", inner, z=5), z=20)


def bag():
    o = ""
    for i, (n, ic) in enumerate((("Armory", "sword"), ("Creatures", "creature"), ("Seeds", "seed"))):
        on = i == 0
        o += box(0, i * 66, 142, 58, f"background:{mix(CARD, GOLD, .24) if on else BARK};border:{2.5 if on else 1.5}px solid {GOLD if on else LINE};border-radius:8px;box-sizing:border-box", icon(ic, 8, 8, 38) + text(n, 52, 14, 90, 19, GOLD, title=True))
    for i, (ic, t) in enumerate((("gold", "1,284"), ("ruby", "35"), ("apple", "12"))):
        o += icon(ic, 6, 456 + i * 28, 22) + text(t, 34, 457 + i * 28, 90, 16, bold=True)
    o += text("Weapons and unopened chests", 156, 6, 300, 15, DIM)
    gx, gw = 156, 1020 - 156 - 346
    o += panel(gx, 40, gw, 504, bg="#181215")
    ws = [("chestGuardian", "Guardian's Chest", "Legendary", "Open me", None), ("bow", "Willowsong", "Rare", "In your hand", 2), ("greatbow", "Skyroot", "Mythic", None, 1), ("crossbow", "Hornet", "Legendary", None, 1),
          ("greatbow", "Oakheart", "Epic", None, 3), ("crossbow", "Briar Crossbow", "Uncommon", None, 4), ("bow", "Hunter's Bow", "Common", None, 5)]
    for i, (ic, n, r, rib, st) in enumerate(ws):
        x, y = gx + 12 + (i % 3) * 165, 50 + (i // 3) * 167
        c = RAR[r]
        sel = i == 1
        cw, ch = 156, 158
        t = box(0, 0, cw, ch, f"background:linear-gradient({mix(CARD, c, .26 if sel else .06)},{mix(mix(CARD, c, .26 if sel else .06), '#000000', .2)});border-radius:8px;{'outline:3px solid ' + c if sel else ''}") + frame("card", cw, ch, c)
        t += emblem(ic, 39, 12, 78, c) + text(n, 7, 96, cw - 14, 14, bold=True, align="center")
        if st:
            t += text("★" * st + "☆" * (5 - st), 7, 114, cw - 14, 14, GOLD, align="center")
        if rib:
            t += box(8, ch - 26, cw - 16, 19, f"background:{MOSS};border-radius:5px", text(rib, 0, 2, cw - 16, 12, bold=True, align="center"), z=5)
        o += box(x, y, cw, ch, "", t)
    # detail
    dx = 1020 - 336
    c = RAR["Rare"]
    d = emblem("bow", 116, 12, 104, c) + text("Willowsong", 9, 122, 318, 24, GOLD, title=True, align="center") + text("Rare bow  ·  Ranger", 9, 156, 318, 14, c, bold=True, align="center") + text("It hums when the wind is right.", 9, 178, 318, 14, DIM, align="center")
    d += panel(12, 206, 312, 82, text("★★☆☆☆", 0, 6, 312, 22, GOLD, align="center") + bar(12, 36, 288, 18, .5, GOLD, "1 of 2 copies") + text("Find it again in chests to give it another star.", 0, 59, 312, 13, DIM, align="center"), bg=CARD)
    d += panel(12, 296, 312, 76, "".join(icon(a, 10, 8 + i * 30, 23) + text(b, 42, 11 + i * 30, 140, 14, DIM) + text(v, 150, 10 + i * 30, 150, 15, bold=True, align="right") for i, (a, b, v) in enumerate((("Attack", "Damage", "38.1"), ("AttackSpeed", "Attacks", "2.9 a second")))), bg=CARD)
    d += panel(12, 380, 312, 66, icon("bow", 10, 8, 28) + text("Quickdraw", 46, 11, 160, 16, GOLD, bold=True) + text("LMB", 200, 13, 100, 13, DIM, align="right") + text("Hold to draw. A full draw hits hardest.", 12, 40, 290, 13), bg=CARD)
    d += button(12, 456, 312, 44, "In your hand", mix(MOSS, INK, .4), 21)
    o += panel(dx, 0, 336, 544, d)
    return window(1060, 620, "Bag", o)


def picker():
    o = box(0, 0, W, H, "background:linear-gradient(rgba(16,12,18,.95),rgba(16,12,18,.62) 45%,rgba(16,12,18,.95))")
    sw = 268 * 4 + 60
    x0, y0 = (W - sw) / 2, 55
    o += text("Choose your path", x0, y0, sw, 46, GOLD, title=True, align="center") + box(W / 2 - 210, y0 + 54, 420, 34, f"background:url(file://{ART}/divider.png) center/contain no-repeat")
    o += text("The weapon you hold is the way you fight. From level 40 you may take another path.", x0, y0 + 92, sw, 16, align="center")
    data = [("Warrior", "Up close", "Fights up close. Quick combos, and heavy hits when you hold the swing.", "sword", "Slash", "Three quick cuts, the third one hardest; hold for a heavy blow.", "dash", "Rising Slash", "Dash forward and cut everything in front of you, knocking it back.", "#b2523e"),
            ("Mage", "Spells from afar", "Throws spells from a distance and shapes the ground creatures stand on.", "wand", "Arcane Bolt", "A bright bolt that flies where you aim.", "Power", "Arcane Burst", "A blast that blooms at your aim point and slows what survives.", "#7a5cb2"),
            ("Ranger", "Long range", "Draws and looses from far away. The quiver never runs dry.", "bow", "Arrow", "Hold to draw. A full draw hits hardest.", "greatbow", "Pinning Shot", "A line shot through every creature in its path, slowing them.", "#689254"),
            ("Summoner", "Leads the team", "Never strikes. Marks a creature, and the whole team hunts it.", "skull", "Skull Mark", "Marks a creature for your companions.", "Rally", "Rally", "Your companions attack faster for a while.", "#469482")]
    for i, (n, ps, bl, i1, a1, b1, i2, a2, b2, col) in enumerate(data):
        on = i == 2
        bg = mix(CARD, col, .32) if on else BARK
        t = box(0, 0, 268, 446, f"background:linear-gradient({bg},{mix(bg, '#000000', .3)});border:{4 if on else 1.5}px solid {GOLD if on else LINE};border-radius:12px;box-sizing:border-box")
        t += box(78, 18, 112, 112, f"border-radius:50%;background:{mix(col, INK, .35)}", z=2) + ring("slot", 78, 18, 112) + icon(n, 97, 37, 74)
        t += text(n, 18, 134, 232, 30, GOLD, title=True, align="center") + text(ps, 18, 174, 232, 14, DIM, bold=True, align="center") + text(bl, 18, 196, 232, 14, align="center")
        t += icon(i1, 18, 256, 21) + text(a1, 44, 257, 200, 15, GOLD, bold=True) + text(b1, 18, 282, 232, 13) + icon(i2, 18, 326, 21) + text(a2, 44, 327, 200, 15, GOLD, bold=True) + text(b2, 18, 352, 232, 13)
        o += box(x0 + i * 288, y0 + 134, 268, 446, "", t)
    o += button(W / 2 - 150, y0 + 636, 300, 54, "Begin as a Ranger", MOSS, 24)
    return o


def shot(name, inner):
    back = f"background:#2b2438 url(file://{BACK}) center/cover;" if BACK else "background:linear-gradient(#5a4a7c,#2f3a30);"
    html = f'''<html><style>@font-face{{font-family:Fond;src:url(file://{FONTS}/Fondamento-Regular.ttf)}}@font-face{{font-family:Merri;font-weight:100 900;src:url("file://{FONTS}/Merriweather[opsz,wdth,wght].ttf")}}
    body{{margin:0;overflow:hidden;{back}width:1280px;height:720px}}</style><body><div style="position:absolute;width:{W}px;height:{H}px;transform:scale(.9);transform-origin:0 0">{inner}</div></body></html>'''
    open(f"/tmp/{name}.html", "w").write(html)
    subprocess.run(["google-chrome", "--headless", "--no-sandbox", "--disable-gpu", "--allow-file-access-from-files", "--hide-scrollbars", "--window-size=1280,720", f"--screenshot={ART}/{name}.png", f"file:///tmp/{name}.html"], capture_output=True, timeout=120)


shot("mockup_hud", hud())
shot("mockup_bag", hud() + bag())
shot("mockup_classes", picker())
