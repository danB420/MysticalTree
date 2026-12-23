"""9-slice frames and ornaments. All of them are overlays with an open centre: the UI's own colours show through,
so one image serves every colour. The stretched middle of each side is the same along its length.
Run: python3 frames.py <output folder>"""
import os
import sys
from paint import *

GOLD, GOLD_D, BARK, BARK_D = "#d8a955", "#8f6432", "#6a4434", "#45302c"


def rect(x0, y0, x1, y1, cut=0):
    if not cut:
        return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    return [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)]


def flips(c, fn, W, H):
    """Draws fn four times, mirrored into each corner."""
    for sx in (0, 1):
        for sy in (0, 1):
            fn(lambda p, sx=sx, sy=sy: [((W - x) if sx else x, (H - y) if sy else y) for x, y in p], sx, sy)


def straighten(c, x0, x1, y0, y1):
    """Makes the stretch zones constant along the stretch: every column between x0..x1 becomes column x0-ish mean."""
    s = c.ss
    X0, X1, Y0, Y1 = int(x0 * s), int(x1 * s), int(y0 * s), int(y1 * s)
    for arr in (c.rgb, c.a):
        # middle strip average keeps the painted tone, then blend it in from the corners
        col = arr[:, (X0 + X1) // 2 - s:(X0 + X1) // 2 + s].mean(1, keepdims=True)
        arr[:, X0:X1] = col
        row = arr[(Y0 + Y1) // 2 - s:(Y0 + Y1) // 2 + s].mean(0, keepdims=True)
        arr[Y0:Y1] = row
        arr[Y0:Y1, X0:X1] = 0


def side_beams(c, W, H, t, inset, base, light, dark):
    """Bark running along the sides: bands of grain parallel to the edge, lit from the upper left."""
    rng = np.random.default_rng(3)
    n = 7
    edges = [0] + sorted(rng.uniform(.08, .92, n - 1).tolist()) + [1]
    for i in range(n):
        a, b = inset + edges[i] * t, inset + edges[i + 1] * t
        mid = (edges[i] + edges[i + 1]) / 2
        k = 1 - abs(mid * 2 - 1)  # rounded beam: bright in the middle
        for side in range(4):
            lit = {0: 0.22, 3: 0.12, 1: -0.12, 2: -0.2}[side]  # top, right, bottom, left(3)
            s = (0.5 - mid) * (0.9 if side in (0, 3) else -0.9) * .55 + lit * .5 + k * .12 + rng.uniform(-.08, .08)
            col = c.tone(np.array(rgb(base), float), s)
            if side == 0:
                p = [(a, a), (W - a, a), (W - b, b), (b, b)]
            elif side == 1:
                p = [(W - a, a), (W - a, H - a), (W - b, H - b), (W - b, b)]
            elif side == 2:
                p = [(a, H - a), (W - a, H - a), (W - b, H - b), (b, H - b)]
            else:
                p = [(a, a), (a, H - a), (b, H - b), (b, b)]
            c.flat(p, col)


def window():
    N = 512
    c = Canvas(N, ss=2, unit=1)
    # soft inner shade under the frame
    c.flat(rect(20, 20, N - 20, N - 20), "#0c0810", .75, holes=[rect(56, 56, N - 56, N - 56, 10)], blur=9)
    c.a[:int(14 * 2)] = 0
    c.flat(rect(10, 10, N - 10, N - 10, 16), INK, 1, holes=[rect(47, 47, N - 47, N - 47, 10)])
    side_beams(c, N, N, 30, 14, BARK, None, None)
    # gold line on the inner edge of the bark
    for w, col in ((5.2, INK), (3.4, GOLD_D), (1.6, "#f2cf86")):
        o = 46 - w / 2
        c.flat(rect(o, o, N - o, N - o, 8), col, 1, holes=[rect(o + w, o + w, N - o - w, N - o - w, 8)])
    straighten(c, 170, 342, 170, 342)

    def corner(f, sx, sy):
        # a carved root knot
        c.shape(f(smooth([(4, 22), (22, 4), (64, 9), (108, 17), (100, 40), (72, 44), (52, 52), (44, 72), (40, 100), (17, 108), (9, 64)], 5)),
                color="#7c4f38", bevel=15, facet=17, ink=2.4, contrast=1.15)
        # filigree: a curl along each arm
        c.shape(f(stroke([(40, 40), (62, 26), (92, 25), (122, 31), (134, 38), (128, 46), (119, 42)], 5, 3, 7)), color=GOLD, bevel=3, facet=9, ink=1.5)
        c.shape(f(stroke([(40, 40), (26, 62), (25, 92), (31, 122), (38, 134), (46, 128), (42, 119)], 5, 3, 7)), color=GOLD, bevel=3, facet=9, ink=1.5)
        g = f([(34, 18), (50, 34), (34, 50), (18, 34)])
        c.shape(g, color=GOLD, bevel=5, facet=9, ink=1.8)
        c.shape(f([(34, 25), (43, 34), (34, 43), (25, 34)]), color="#8bbf5e" if (sx + sy) % 2 == 0 else "#9a72dc", ridge=True, facet=8, ink=1.2)
        # leaves only at the top corners and a pair below: the wood is alive
        if sy == 0:
            for x, y, L, W, d in ((60, 26, 36, 17, -24), (56, 30, 30, 15, 16), (26, 60, 36, 17, 114), (30, 56, 30, 15, 74)):
                c.shape(f(leaf(x, y, L, W, d)), color="#7ea656" if L > 30 else "#5f8a4a", ridge=True, facet=9, ink=1.5)
    flips(c, corner, N, N)
    return c.image()


def panel():
    N = 128
    c = Canvas(N, ss=4, unit=1)
    for w, o, col in ((5.4, 1, INK), (3.4, 2, "#6b4d3a"), (1.2, 2.6, "#a98458")):
        c.flat(rect(o, o, N - o, N - o, 11), col, 1, holes=[rect(o + w, o + w, N - o - w, N - o - w, 10)])
    straighten(c, 44, 84, 44, 84)

    def corner(f, sx, sy):
        c.shape(f([(2, 13), (13, 2), (31, 2.5), (24, 8), (15, 9.5), (9.5, 15), (8, 24), (2.5, 31)]), color="#b98a4c", bevel=4, facet=7, ink=1)
    flips(c, corner, N, N)
    return c.image()


def button():
    W, H = 192, 96
    c = Canvas(W, H, ss=4, unit=1)
    body = rect(5, 5, W - 5, H - 5, 13)
    # sheen and shade of a cut stone: white on the upper half, dark below
    c.flat([(18, 5), (W - 18, 5), (W - 5, 18), (W - 16, H * .46), (16, H * .46), (5, 18)], "#ffffff", .15)
    c.flat([(14, 13), (W - 14, 13), (W - 20, 24), (20, 24)], "#fff3d8", .16)
    c.flat([(16, H * .6), (W - 16, H * .6), (W - 5, H - 18), (W - 18, H - 5), (18, H - 5), (5, H - 18)], "#160c20", .2)
    c.flat([(12, H - 20), (W - 12, H - 20), (W - 18, H - 5), (18, H - 5)], "#160c20", .22)
    for w, o, col in ((8, 1, INK), (5.4, 2.2, "#7d5a34"), (3.6, 2.6, "#c9994f"), (1.3, 3, "#f3d796")):
        c.flat(rect(o, o, W - o, H - o, 14), col, 1, holes=[rect(o + w, o + w, W - o - w, H - o - w, 13)])
    # stretch zones
    s = c.ss
    for arr in (c.rgb, c.a):
        arr[:, 60 * s:132 * s] = arr[:, 95 * s:97 * s].mean(1, keepdims=True)

    def corner(f, sx, sy):
        c.shape(f([(2, 17), (17, 2), (40, 3), (31, 10), (20, 12), (12, 20), (10, 31), (3, 40)]), color=GOLD, bevel=5, facet=9, ink=1.3)
        c.shape(f(rect(9, 9, 18, 18, 3)), color="#f0cd84", bevel=4, facet=5, ink=1)
    flips(c, corner, W, H)
    return c.image()


def card():
    # light grey: tinted with the rarity colour
    N = 128
    c = Canvas(N, ss=4, unit=1)
    for w, o, col in ((7, 1, INK), (4.6, 2.2, "#a8a8a8"), (1.8, 2.6, "#ffffff")):
        c.flat(rect(o, o, N - o, N - o, 12), col, 1, holes=[rect(o + w, o + w, N - o - w, N - o - w, 11)])
    c.flat(rect(7, 7, N - 7, N - 7, 9), "#ffffff", .28, holes=[rect(12, 12, N - 12, N - 12, 7)], blur=1.6)
    straighten(c, 46, 82, 46, 82)

    def corner(f, sx, sy):
        c.shape(f([(2, 15), (15, 2), (38, 2.6), (30, 8), (22, 9), (16, 16), (9, 22), (8, 30), (2.6, 38)]), color="#e4e4e4", bevel=5, facet=8, ink=1.2, jitter=.09)
    flips(c, corner, N, N)
    return c.image()


def bar():
    W, H = 128, 48
    c = Canvas(W, H, ss=4, unit=1)
    c.flat([(14, 9), (W - 14, 9), (W - 14, 18), (14, 18)], "#ffffff", .18)
    c.flat([(10, H - 17), (W - 10, H - 17), (W - 10, H - 9), (10, H - 9)], "#120a18", .25)
    for w, o, col in ((8.6, 1, INK), (6, 2.2, "#6b4a35"), (3.4, 2.8, "#b98a4c"), (1.2, 3.2, "#efcf8c")):
        c.flat(rect(o, o, W - o, H - o, 11), col, 1, holes=[rect(o + w, o + w, W - o - w, H - o - w, 9)])
    s = c.ss
    for arr in (c.rgb, c.a):
        arr[:, 44 * s:84 * s] = arr[:, 63 * s:65 * s].mean(1, keepdims=True)
    for f in (lambda p: p, lambda p: [(W - x, y) for x, y in p]):
        c.shape(f([(1, 24), (12, 11), (23, 24), (12, 37)]), color=GOLD, bevel=6, facet=8, ink=1.4)
        c.shape(f([(7, 24), (12, 18), (17, 24), (12, 30)]), color="#8bbf5e", ridge=True, facet=5, ink=.8)
    return c.image()


def ring(kind):
    N = 256
    c = Canvas(N, ss=3, unit=N / 106, origin=3)
    if kind == "slot":
        c.flat(ell(50, 50, 43, n=80), "#0c0810", .55, holes=[ell(50, 51.5, 35, n=80)], blur=1.6)
        c.shape(ell(50, 50, 47, n=26), color="#6f4836", holes=[ell(50, 50, 38, n=80)], bevel=4.6, facet=9, ink=1.2, contrast=1.15)
        c.shape(ell(50, 50, 40.5, n=80), color=GOLD, holes=[ell(50, 50, 37.6, n=80)], bevel=1.5, facet=7, ink=.6)
        for a in (0, 90, 180, 270):
            c.shape(rot_([(50, -1), (56.5, 5.5), (50, 13.5), (43.5, 5.5)], a), color=GOLD, bevel=4, facet=5, ink=.9)
        for a in (0, 90, 180, 270):
            c.shape(rot_([(50, 2.5), (53.2, 5.7), (50, 9.6), (46.8, 5.7)], a), color="#8bbf5e" if a % 180 else "#9a72dc", ridge=True, facet=4, ink=.5)
    else:  # portrait: light metal, tinted by rarity; leaves kept pale so the tint stays gentle
        c.shape(ell(50, 50, 47, n=22), color="#d8d8d8", holes=[ell(50, 50, 40, n=80)], bevel=3.6, facet=8, ink=1.2, jitter=.09)
        c.flat(ell(50, 50, 41, n=80), "#ffffff", .9, holes=[ell(50, 50, 39.6, n=80)])
        for a in (-24, 24):
            c.shape(rot_([(50, 1), (55, 5), (50, 12), (45, 5)], 180 + a), color="#f0f0f0", bevel=4, facet=5, ink=.9)
        c.shape([(50, -1), (58, 6), (50, 15), (42, 6)], color="#ffffff", ridge=True, facet=6, ink=1)
    return c.image()


def divider():
    W, H = 512, 48
    c = Canvas(W, H, ss=4, unit=1)
    m = W / 2
    for s in (1, -1):
        f = lambda p: [(m + s * (x - m), y) for x, y in p]
        c.shape(f([(m + 26, 22), (m + 150, 22.6), (W - 14, 24), (m + 150, 25.4), (m + 26, 26)]), color=GOLD, bevel=2, facet=26, ink=1.1)
        c.shape(f(stroke([(m + 20, 24), (m + 42, 13), (m + 66, 14), (m + 74, 22), (m + 66, 27), (m + 60, 22)], 4, 2.4, 5)), color=GOLD, bevel=2.5, facet=8, ink=1.2)
        c.shape(f(stroke([(m + 20, 24), (m + 38, 35), (m + 56, 35), (m + 62, 30)], 4, 2, 4)), color=GOLD_D, bevel=2.5, facet=8, ink=1.2)
        for x, y, L, wd, d in ((m + 44, 14, 20, 11, -20), (m + 40, 34, 20, 11, 22), (m + 78, 23, 18, 9, -12)):
            p = leaf(x, y, L, wd, d)
            c.shape(f(p), color="#7ea656", ridge=True, facet=7, ink=1.1)
    c.shape([(m, 3), (m + 21, 24), (m, 45), (m - 21, 24)], color=GOLD, bevel=6, facet=10, ink=1.6)
    c.shape([(m, 11), (m + 13, 24), (m, 37), (m - 13, 24)], color="#9a72dc", ridge=True, facet=10, ink=1.1, contrast=1.2)
    return c.image()


def disc():
    """Dock button: a small wooden medallion the icon sits on."""
    N = 192
    c = Canvas(N, ss=3, unit=N / 100)
    c.shape(ell(50, 50, 46, n=18), color="#7a5038", bevel=6, facet=12, ink=1.6)
    c.shape(ell(50, 50, 40.5, n=60), color=GOLD_D, bevel=2, facet=9, ink=.8)
    c.shape(ell(50, 50, 37.5, n=60), color="#3a2c3c", bevel=12, facet=15, ink=.8, contrast=.9)
    return c.image()


ALL = {"window": window, "panel": panel, "button": button, "card": card, "bar": bar,
       "slot": lambda: ring("slot"), "portrait": lambda: ring("portrait"), "divider": divider, "disc": disc}

if __name__ == "__main__":
    out = sys.argv[1]
    names = sys.argv[2:] or list(ALL)
    for n in names:
        im = ALL[n]()
        im.save(os.path.join(out, n + ".png"))
        print(n, im.size)
