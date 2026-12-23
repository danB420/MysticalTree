"""The 64 icons of the game (8x8 atlas, 128 px cells). Order = atlas order; Config/UiArt mirrors it.
Run: python3 icons.py <output folder>"""
import math
import os
import sys
from paint import *

GOLD, GOLD_D, BARK, BARK_D = "#e0b05c", "#a87438", "#7b4c34", "#54322a"
STEEL, STEEL_D, LEAF, LEAF_D = "#a9b2c4", "#6f7790", "#7ea656", "#4c7440"
VIOLET, VIOLET_D, PARCH, RED = "#9a72dc", "#5d418f", "#ead9b6", "#cf5148"
CYAN, BONE, STONE, PINK = "#7cd4ea", "#e2d6bd", "#8a8296", "#e58ab4"

ICONS = {}
ORDER = []


def icon(name):
    def reg(fn):
        ICONS[name] = fn
        ORDER.append(name)
        return fn
    return reg


def gem(c, pts, color, table=None, **k):
    c.shape(pts, color=color, ridge=True, bevel=30, facet=k.pop("facet", 13), contrast=1.15, **k)


def crystal(c, cx, cy, w, h, color, deg=0, glow=True):
    p = rot_([(cx, cy - h / 2), (cx + w / 2, cy - h * .04), (cx + w * .36, cy + h * .22), (cx, cy + h / 2), (cx - w * .36, cy + h * .22), (cx - w / 2, cy - h * .04)], deg, cx, cy)
    if glow:
        c.glow(p, color, 5, .7)
    c.shape(p, color=color, ridge=True, bevel=30, facet=w * .55, contrast=1.3, jitter=.09)


def twig_leaves(c, spots, col=LEAF):
    for x, y, L, W, d in spots:
        c.shape(leaf(x, y, L, W, d), color=col, ridge=True, facet=7, ink=1.1)


# currency and dock ------------------------------------------------------------------------------------------
@icon("gold")
def _(c):
    c.shape(ell(61, 61, 29, 30), color=GOLD_D, bevel=5, facet=9)
    c.shape(ell(43, 44, 32, 33), color=GOLD, bevel=6, facet=10)
    c.shape(ell(43, 44, 23, 24), color="#c98f3f", bevel=3, facet=9, ink=.7)
    c.shape(leaf(43, 62, 36, 22, -90), color="#f6d98c", ridge=True, facet=8, ink=1)
    c.sparkle(26, 22, 11)


@icon("ruby")
def _(c):
    p = [(50, 90), (12, 42), (27, 16), (73, 16), (88, 42)]
    c.glow(p, "#e0445e", 5, .5)
    c.shape(p, color="#c8304e", bevel=16, facet=16, contrast=1.3, jitter=.1)
    c.flat([(30, 22), (70, 22), (63, 40), (37, 40)], "#f27d8c", .75)
    c.flat([(37, 40), (63, 40), (50, 76)], "#e25670", .6)
    c.flat([(30, 22), (37, 40), (18, 41)], "#ffb3b5", .6)
    c.sparkle(70, 24, 10)


@icon("seed")
def _(c):
    p = smooth([(50, 12), (68, 32), (74, 58), (62, 84), (50, 92), (38, 84), (26, 58), (32, 32)], 6)
    c.glow(p, "#cf6bf0", 6, .8)
    c.shape(p, color="#a44fd0", bevel=24, facet=13, contrast=1.25)
    c.shape(smooth([(50, 34), (61, 56), (50, 80), (39, 56)], 6), color="#ffc6f4", bevel=12, facet=9, ink=0)
    twig_leaves(c, [(50, 22, 30, 15, -30), (50, 22, 30, 15, 210), (50, 24, 20, 12, -92)])


@icon("bag")
def _(c):
    c.shape(stroke([(34, 34), (36, 12), (64, 12), (66, 34)], 7), color=BARK_D, bevel=4, facet=8)
    c.shape(smooth([(26, 32), (74, 32), (85, 62), (76, 88), (24, 88), (15, 62)], 5), color="#8e5a3a", bevel=18, facet=14)
    c.shape(smooth([(20, 30), (80, 30), (82, 48), (50, 66), (18, 48)], 5), color="#a86f45", bevel=9, facet=12)
    c.shape(ell(50, 62, 9), color=GOLD, bevel=6, facet=7)
    twig_leaves(c, [(74, 33, 22, 12, -40)])


@icon("team")
def _(c):  # a fox head: your companions
    c.shape([(16, 8), (44, 34), (22, 54)], color="#c2693a", bevel=9, facet=11)
    c.shape([(84, 8), (56, 34), (78, 54)], color="#c2693a", bevel=9, facet=11)
    c.shape([(22, 20), (37, 35), (25, 44)], color="#6e3a40", bevel=5, facet=9, ink=0)
    c.shape([(78, 20), (63, 35), (75, 44)], color="#6e3a40", bevel=5, facet=9, ink=0)
    c.shape(smooth([(32, 30), (68, 30), (86, 54), (70, 74), (50, 92), (30, 74), (14, 54)], 5), color="#cf7440", bevel=22, facet=13)
    c.shape([(16, 56), (38, 58), (48, 78), (50, 90), (32, 75)], color="#f3e2c4", bevel=8, facet=10, ink=0)
    c.shape([(84, 56), (62, 58), (52, 78), (50, 90), (68, 75)], color="#ead3ae", bevel=8, facet=10, ink=0)
    for x in (35, 65):
        c.flat(ell(x, 53, 5, 5.5), INK)
        c.flat(ell(x - 1.5, 51, 1.8), "#fff3cf")
    c.shape(smooth([(44, 78), (56, 78), (50, 87)], 4), color="#3a2430", bevel=4, facet=6, ink=.6)


@icon("stats")
def _(c):  # a figure of growth: star over laurel
    for s in (1, -1):
        c.shape(stroke([(50, 90), (50 + s * 30, 78), (50 + s * 36, 44)], 4, 2.5), color=BARK, bevel=2, facet=8, ink=1)
        for x, y, d in ((22, 84, 10), (34, 70, -30), (38, 52, -60)):
            a = d if s > 0 else 180 - d
            twig_leaves(c, [(50 + s * x, y, 19, 12, a - s * 45)])
            twig_leaves(c, [(50 + s * (x - 3), y - 3, 17, 10, a - s * 100)], "#93b864")
    st = star(50, 42, 34, 14, 5)
    c.glow(st, GOLD, 4, .5)
    c.shape(st, color="#ecbc60", ridge=True, bevel=30, facet=16, contrast=1.1)


@icon("quest")
def _(c):
    c.shape([(24, 20), (80, 16), (76, 80), (26, 84)], color=PARCH, bevel=7, facet=17)
    c.shape(smooth([(14, 13), (82, 9), (88, 19), (82, 27), (16, 30), (9, 21)], 4), color="#d3b98a", bevel=8, facet=11)
    c.shape(smooth([(20, 74), (82, 70), (89, 79), (82, 89), (20, 92), (12, 83)], 4), color="#d3b98a", bevel=8, facet=11)
    for y, w in ((38, 36), (48, 40), (58, 24)):
        c.flat(stroke([(32, y), (32 + w, y - 1.5)], 3.4, curve=False), "#8b6a4a")
    c.shape(ell(68, 64, 11), color=RED, bevel=6, facet=7)
    c.flat(star(68, 64, 6.5, 2, 4), "#ffd9a8")


@icon("map")
def _(c):
    c.shape([(8, 24), (36, 14), (36, 78), (8, 88)], color=PARCH, bevel=5, facet=16)
    c.shape([(36, 14), (64, 24), (64, 88), (36, 78)], color="#c9b183", bevel=5, facet=16)
    c.shape([(64, 24), (92, 14), (92, 78), (64, 88)], color=PARCH, bevel=5, facet=16)
    c.flat(smooth([(12, 60), (30, 54), (36, 66), (36, 76), (10, 84)], 5), "#86a968", .9)
    for x, y in ((20, 70), (30, 60), (42, 58), (52, 48)):
        c.flat(ell(x, y, 2.8), "#7a4b33")
    c.shape(smooth([(72, 22), (86, 34), (82, 48), (72, 66), (62, 48), (58, 34)], 5), color=RED, bevel=12, facet=10)
    c.shape(ell(72, 38, 6.5), color="#fbe5c0", bevel=4, facet=6, ink=1)


@icon("party")
def _(c):
    def person(x, y, k, robe, skin="#e6b58c"):
        c.shape(move(smooth([(50, 46), (70, 56), (76, 90), (24, 90), (30, 56)], 5), x, y, k), color=robe, bevel=12 * k, facet=12 * k)
        c.shape(move(smooth([(50, 10), (68, 26), (66, 48), (50, 54), (34, 48), (32, 26)], 5), x, y, k), color=robe, bevel=12 * k, facet=10 * k)
        c.shape(move(ell(50, 36, 11, 13), x, y, k), color=skin, bevel=9 * k, facet=8 * k, ink=.8)
    person(-26, 4, .72, "#5d8a56")
    person(26, 4, .72, "#5b7fb0")
    person(0, 6, .9, "#a4553f")
    c.shape(ell(50, 58, 5), color=GOLD, bevel=4, facet=5, ink=1)


@icon("settings")
def _(c):
    teeth = []
    for i in range(8):
        for da, r in ((-13, 31), (-9, 43), (9, 43), (13, 31)):
            a = math.radians(i * 45 + da)
            teeth.append((50 + r * math.cos(a), 50 + r * math.sin(a)))
    c.shape(teeth, color="#b98a4c", holes=[ell(50, 50, 13)], bevel=9, facet=10)
    c.shape(ell(50, 50, 24), color=GOLD, holes=[ell(50, 50, 13)], bevel=5, facet=8, ink=1)
    twig_leaves(c, [(66, 74, 26, 15, -25)])


# weapons ----------------------------------------------------------------------------------------------------
def diag(p, deg=45):
    return rot_(p, deg)


def grip(c, y0, y1, w, col=BARK, deg=45):
    c.shape(diag([(50 - w / 2, y0), (50 + w / 2, y0), (50 + w / 2, y1), (50 - w / 2, y1)], deg), color=col, bevel=w / 2, facet=6)


def blade(c, w, top, base, col=STEEL, tip=14, flare=0, deg=45):
    p = [(50, top), (50 + w / 2, top + tip), (50 + w / 2 + flare, base), (50 - w / 2 - flare, base), (50 - w / 2, top + tip)]
    c.shape(diag(p, deg), color=col, ridge=True, bevel=20, facet=max(7, w * .7), contrast=1.35, jitter=.06)


@icon("sword")
def _(c):
    blade(c, 15, -8, 66)
    grip(c, 66, 88, 8)
    c.shape(diag(smooth([(28, 60), (50, 65), (72, 60), (74, 69), (50, 74), (26, 69)], 4)), color=GOLD, bevel=5, facet=7)
    c.shape(diag(ell(50, 93, 7.5)), color=GOLD, bevel=6, facet=7)
    c.shape(diag(ell(50, 68, 4)), color=VIOLET, bevel=4, facet=4, ink=.8)


@icon("axe")
def _(c):
    c.shape(diag(stroke([(50, 4), (48, 50), (52, 94)], 9, 10)), color=BARK, bevel=5, facet=9)
    edge = smooth([(22, -10), (4, 8), (-3, 28), (4, 48), (22, 66)], 5, closed=False)
    c.shape(diag(edge + smooth([(22, 66), (27, 46), (47, 38)], 4, closed=False) + smooth([(47, 18), (27, 10), (22, -10)], 4, closed=False)), color=STEEL, bevel=20, facet=13, contrast=1.4)
    c.shape(diag(edge + smooth([(20, 58), (11, 44), (7, 28), (11, 12), (20, -2)], 5, closed=False)), color="#dfe6f0", bevel=5, facet=9, ink=0)
    c.shape(diag([(54, 18), (74, 20), (68, 28), (74, 36), (54, 38)]), color=STEEL_D, bevel=7, facet=9)
    c.shape(diag([(42, 14), (58, 14), (58, 42), (42, 42)]), color=GOLD, bevel=5, facet=8)
    twig_leaves(c, [tuple([*diag([(53, 62)])[0], 20, 12, 20])])


@icon("mace")
def _(c):
    grip(c, 38, 104, 8.5)
    c.shape(diag(ell(50, 106, 6)), color=GOLD, bevel=5, facet=6)
    for a in range(0, 360, 60):
        c.shape(diag(rot_([(44, 0), (50, -12), (56, 0)], a, 50, 22)), color="#d9c08a", bevel=5, facet=6)
    c.shape(diag(ngon(50, 22, 24, 9)), color="#8d8396", bevel=20, facet=12, contrast=1.4)
    c.shape(diag([(41, 44), (59, 44), (56, 54), (44, 54)]), color=GOLD, bevel=5, facet=7)


@icon("greatsword")
def _(c):
    p = [(50, -14), (64, 4), (61, 20), (66, 54), (34, 54), (39, 20), (36, 4)]
    c.shape(diag(p), color="#98a9b6", ridge=True, bevel=24, facet=13, contrast=1.4)
    c.shape(diag([(50, 4), (53.5, 20), (52.5, 50), (47.5, 50), (46.5, 20)]), color="#8fd070", bevel=3, facet=8, ink=.8)
    grip(c, 60, 96, 9)
    c.shape(diag(smooth([(22, 48), (36, 58), (50, 54), (64, 58), (78, 48), (74, 66), (50, 68), (26, 66)], 4)), color=BARK, bevel=7, facet=9)
    c.shape(diag(ngon(50, 101, 8, 6)), color=GOLD, bevel=7, facet=8)
    twig_leaves(c, [tuple([*diag([(64, 58)])[0], 18, 11, 100])])


@icon("dagger")
def _(c):
    p = smooth([(48, 4), (62, 26), (60, 58), (42, 58), (38, 30)], 5)
    c.shape(diag(p), color=STEEL, ridge=True, bevel=20, facet=11, contrast=1.4)
    grip(c, 62, 86, 10, "#4e6a44")
    c.shape(diag(smooth([(30, 52), (50, 58), (70, 62), (68, 70), (50, 68), (32, 62)], 4)), color=GOLD, bevel=5, facet=7)
    c.shape(diag([(44, 85), (56, 85), (50, 100)]), color=GOLD, bevel=5, facet=7)


@icon("wand")
def _(c):
    c.shape(diag(stroke([(47, 30), (53, 50), (47, 72), (51, 98)], 7, 10)), color=BARK, bevel=5, facet=8)
    c.shape(diag(stroke([(48, 36), (32, 22), (38, 0)], 7, 3)), color=BARK, bevel=3, facet=7)
    c.shape(diag(stroke([(50, 36), (66, 22), (62, 0)], 7, 3)), color=BARK, bevel=3, facet=7)
    x, y = diag([(50, 8)])[0]
    crystal(c, x, y, 26, 50, "#7fc4f4", 45)
    c.sparkle(x - 32, y - 2, 11, "#d8f1ff")
    c.sparkle(x + 6, y + 34, 8, "#d8f1ff")


@icon("staff")
def _(c):
    c.shape(diag(stroke([(50, 40), (48, 70), (51, 106)], 8, 8)), color=BARK, bevel=4, facet=9)
    c.shape(diag(stroke([(50, 46), (24, 34), (20, 2), (46, -18), (74, -4), (72, 16)], 10, 3)), color=BARK, bevel=5, facet=9)
    x, y = diag([(48, 10)])[0]
    c.glow(ell(x, y, 18), CYAN, 5, .8)
    c.shape(ell(x, y, 17.5), color=CYAN, bevel=17, facet=10, gloss=.3)
    twig_leaves(c, [tuple([*diag([(53, 50)])[0], 24, 13, 50]), tuple([*diag([(24, 30)])[0], 20, 12, 200])])


@icon("warstaff")
def _(c):
    grip(c, 34, 106, 9, "#5a3a34")
    c.shape(diag(smooth([(12, -14), (26, 20), (50, 34), (74, 20), (88, -14), (86, 28), (58, 52), (42, 52), (14, 28)], 4)), color=GOLD, bevel=7, facet=10)
    x, y = diag([(50, 2)])[0]
    crystal(c, x, y, 27, 58, "#ff9a4e", 45)
    c.shape(diag([(43, 66), (57, 66), (57, 76), (43, 76)]), color=GOLD, bevel=4, facet=6)


def bow_shape(c, col, k=1.0, tipc=GOLD):
    limb = stroke([(22, 6), (44, 14), (60, 34), (60, 66), (44, 86), (22, 94)], 4, 4, 11 * k)
    c.flat(stroke([(23, 7), (23, 93)], 1.8, curve=False), "#f3e6c8")
    c.shape(limb, color=col, bevel=6, facet=9)
    for y in (7, 93):
        c.shape(ell(22, y, 4.5), color=tipc, bevel=4, facet=5, ink=1.1)


@icon("bow")
def _(c):
    # arrow first, then the bow in front
    a = [(18, 48.4), (88, 48.4), (88, 51.6), (18, 51.6)]
    c.shape(a, color="#c99a62", bevel=2, facet=12, ink=1.2)
    c.shape([(96, 50), (82, 42), (85, 50), (82, 58)], color=STEEL, ridge=True, facet=8)
    c.shape([(8, 42), (22, 42), (28, 50), (22, 58), (8, 58), (15, 50)], color=RED, bevel=5, facet=8)
    bow_shape(c, "#a8683c", 1.5)
    c.shape([(56, 42), (66, 42), (66, 58), (56, 58)], color="#4e6a44", bevel=4, facet=7)


@icon("greatbow")
def _(c):
    c.shape([(4, 47.8), (92, 47.8), (92, 52.2), (4, 52.2)], color="#c99a62", bevel=2, facet=12, ink=1.2)
    c.shape([(106, 50), (82, 35), (88, 50), (82, 65)], color="#e6c26d", ridge=True, facet=10)
    c.shape([(-6, 40), (10, 40), (17, 50), (10, 60), (-6, 60), (3, 50)], color="#5d8a56", bevel=5, facet=8)
    c.flat(stroke([(24, -4), (24, 104)], 2, curve=False), "#f3e6c8")
    for s in (1, -1):
        f = lambda p: [(x, 50 + s * (y - 50)) for x, y in p]
        c.shape(f(stroke([(16, -10), (36, 0), (52, 14), (66, 34), (64, 52)], 5, 15, 17)), color="#8a6a3c", bevel=8, facet=11)
        c.shape(f([(38, -6), (52, -14), (50, 6)]), color="#d9c08a", bevel=5, facet=8)
        c.shape(f(stroke([(30, 1), (42, 8)], 14, 14, curve=False)), color=GOLD, bevel=4, facet=8, ink=1)
    c.shape([(56, 38), (74, 40), (76, 60), (56, 62)], color=GOLD, bevel=6, facet=8)
    c.shape(ngon(66, 50, 6.5, 6), color="#8fd070", bevel=5, facet=5, ink=1)


@icon("crossbow")
def _(c):
    def d(p):
        return rot_(p, 45)
    c.flat(d([(8, 34), (50, 58), (92, 34), (92, 36.5), (50, 61), (8, 36.5)]), "#f3e6c8")
    c.shape(d([(44, 18), (56, 18), (57, 70), (62, 98), (46, 104), (43, 70)]), color=BARK, bevel=6, facet=10)
    c.shape(d(stroke([(6, 38), (24, 22), (50, 16), (76, 22), (94, 38)], 4, 4, 12)), color=STEEL_D, bevel=6, facet=10, contrast=1.3)
    c.shape(d([(48, 0), (52, 0), (52, 58), (48, 58)]), color="#d8b070", bevel=2, facet=9, ink=1)
    c.shape(d([(50, -12), (57, 4), (50, 1), (43, 4)]), color="#e6c26d", ridge=True, facet=8)
    c.shape(d(ell(50, 22, 7)), color=GOLD, bevel=5, facet=6)


@icon("skull")
def _(c):
    c.glow(ell(50, 48, 34), "#7cf0b8", 5, .45)
    c.shape([(32, 62), (68, 62), (65, 90), (35, 90)], color="#cbbd9f", bevel=9, facet=9)
    c.shape(smooth([(50, 8), (76, 18), (86, 44), (76, 66), (62, 74), (38, 74), (24, 66), (14, 44), (24, 18)], 5), color=BONE, bevel=28, facet=14)
    for s in (-1, 1):
        e = smooth([(50 + s * 10, 42), (50 + s * 24, 36), (50 + s * 31, 48), (50 + s * 22, 60), (50 + s * 11, 56)], 5)
        c.flat(e, "#2a1a2c")
        c.glow(ell(50 + s * 20, 49, 5), "#7cf0b8", 2.2, 1)
        c.flat(ell(50 + s * 20, 49, 4), "#d8ffec")
    c.flat([(50, 58), (56, 69), (44, 69)], "#2a1a2c")
    for x in (43, 50, 57):
        c.flat([(x - .9, 78), (x + .9, 78), (x + .9, 90), (x - .9, 90)], "#6b5a50")
    c.flat(stroke([(62, 12), (56, 24), (63, 32)], 2, 1), "#7a6a5c")


# objects ----------------------------------------------------------------------------------------------------
@icon("apple")
def _(c):
    p = smooth([(50, 32), (66, 24), (84, 36), (84, 62), (66, 88), (50, 85), (34, 88), (16, 62), (16, 36), (34, 24)], 5)
    c.glow(p, "#ffcf5e", 4, .5)
    c.shape(p, color="#eeb040", bevel=26, facet=14, contrast=1.15)
    c.shape(stroke([(50, 34), (49, 22), (56, 8)], 5, 4), color=BARK, bevel=3, facet=6)
    twig_leaves(c, [(54, 22, 28, 16, -15)])
    c.sparkle(32, 42, 9)


def chest_icon(c, wood, metal, gemc, leafy=False):
    c.shape([(10, 46), (90, 46), (86, 88), (14, 88)], color=wood, bevel=9, facet=14)
    c.shape(smooth([(8, 48), (10, 26), (26, 12), (74, 12), (90, 26), (92, 48)], 3), color=wood, bevel=16, facet=14)
    for x in (22, 78):
        s = -1 if x < 50 else 1
        c.shape([(x - 5, 14), (x + 5, 14), (x + 6 + s, 48), (x + 4, 88), (x - 4, 88), (x - 6 + s, 48)], color=metal, bevel=4, facet=9)
    c.shape([(7, 43), (93, 43), (92, 52), (8, 52)], color=metal, bevel=4, facet=9)
    c.shape([(40, 38), (60, 38), (62, 56), (50, 66), (38, 56)], color=metal, bevel=6, facet=8)
    c.glow(ell(50, 50, 5), gemc, 2, .7)
    c.shape(ngon(50, 50, 6.5, 6), color=gemc, bevel=6, facet=6, ink=1)
    if leafy:
        twig_leaves(c, [(20, 16, 24, 14, -150), (22, 14, 22, 13, -80), (24, 16, 24, 13, -15)])


@icon("chest")
def _(c):
    chest_icon(c, "#96603c", GOLD, "#8fd070", True)


@icon("forge")
def _(c):
    c.shape([(10, 40), (30, 34), (88, 34), (88, 48), (68, 58), (64, 70), (78, 84), (78, 92), (24, 92), (24, 84), (38, 70), (36, 58), (22, 54)], color="#6d6880", bevel=12, facet=13, contrast=1.3)
    h = lambda p: move(rot_(p, -38), 8, -20, .85)
    c.shape(h([(46, 30), (54, 30), (54, 96), (46, 96)]), color=BARK, bevel=4, facet=9)
    c.shape(h([(24, 16), (72, 16), (78, 26), (72, 38), (24, 38)]), color=STEEL, bevel=9, facet=11, contrast=1.3)
    for x, y, r in ((22, 26, 7), (14, 16, 5), (34, 18, 5)):
        c.sparkle(x, y, r, "#ffc06a")


@icon("star")
def _(c):
    st = star(50, 53, 46, 20, 5)
    c.shape(st, color="#f0c062", ridge=True, bevel=40, facet=20, contrast=1.2)


@icon("lock")
def _(c):
    c.shape(stroke([(30, 52), (30, 26), (50, 10), (70, 26), (70, 52)], 9), color=STEEL, bevel=5, facet=9)
    c.shape(smooth([(18, 46), (82, 46), (84, 72), (70, 90), (30, 90), (16, 72)], 4), color="#c08f4c", bevel=14, facet=13)
    c.flat(ell(50, 63, 6.5), "#2c1c24")
    c.flat([(47, 65), (53, 65), (56, 80), (44, 80)], "#2c1c24")


@icon("home")
def _(c):  # the Mother Tree
    c.shape(smooth([(42, 50), (58, 50), (60, 74), (76, 92), (58, 86), (50, 92), (42, 86), (24, 92), (40, 74)], 4), color=BARK, bevel=9, facet=9)
    c.glow(stroke([(50, 60), (52, 72), (49, 84)], 2.5), VIOLET, 1.5, .8)
    c.flat(stroke([(50, 58), (52, 70), (49, 84)], 3, 1), "#cfa4ff")
    for x, y, r, col in ((28, 48, 19, LEAF_D), (72, 48, 19, LEAF_D), (36, 28, 21, LEAF), (64, 28, 21, "#6f9a50"), (50, 42, 21, "#8db35e")):
        c.shape(ell(x, y, r, r * .88, 14), color=col, bevel=18, facet=10, ink=1.1)
    for x, y in ((34, 24), (62, 34), (46, 46), (76, 50)):
        c.flat(ell(x, y, 2.4), "#ffe3a0")


@icon("dash")
def _(c):
    for x, col in ((0, "#6fa7a0"), (24, "#9fd8c4")):
        c.shape([(12 + x, 16), (34 + x, 16), (62 + x, 50), (34 + x, 84), (12 + x, 84), (38 + x, 50)], color=col, bevel=9, facet=13, contrast=1.2)
    twig_leaves(c, [(10, 50, 26, 13, 0)])


# stats ------------------------------------------------------------------------------------------------------
HEART = smooth([(50, 30), (62, 14), (82, 14), (92, 32), (86, 54), (50, 90), (14, 54), (8, 32), (18, 14), (38, 14)], 6)


@icon("HP")
def _(c):
    c.shape(HEART, color="#cc4a4a", bevel=22, facet=14, contrast=1.1)
    c.flat([(44, 34), (56, 34), (56, 44), (66, 44), (66, 56), (56, 56), (56, 66), (44, 66), (44, 56), (34, 56), (34, 44), (44, 44)], "#ffe6cc", .95)


@icon("Attack")
def _(c):
    for s in (1, -1):
        def f(p):
            q = rot_(p, 45)
            return q if s > 0 else [(100 - x, y) for x, y in q]
        c.shape(f([(50, -10), (57, 4), (57, 66), (43, 66), (43, 4)]), color=STEEL, ridge=True, bevel=20, facet=10, contrast=1.35)
        c.shape(f([(45, 70), (55, 70), (55, 92), (45, 92)]), color=BARK, bevel=4, facet=7)
        c.shape(f([(32, 64), (68, 64), (68, 72), (32, 72)]), color=GOLD, bevel=4, facet=7)
        c.shape(f(ell(50, 95, 6)), color=GOLD, bevel=5, facet=6)


@icon("AttackSpeed")
def _(c):
    for i, (dx, dy, col) in enumerate(((-18, 12, "#74659c"), (-6, 4, "#a796d2"))):
        c.shape(move([(18, 82), (30, 46), (54, 18), (60, 26), (42, 52), (32, 86)], dx, dy), color=col, bevel=7, facet=11)
    f = lambda p: move(rot_(p, 32), 10, -2)
    c.shape(f([(50, -10), (58, 6), (57, 62), (43, 62), (42, 6)]), color=STEEL, ridge=True, bevel=20, facet=11, contrast=1.35)
    c.shape(f([(45, 68), (55, 68), (55, 88), (45, 88)]), color=BARK, bevel=4, facet=7)
    c.shape(f([(30, 60), (70, 60), (70, 69), (30, 69)]), color=GOLD, bevel=4, facet=7)
    c.shape(f(ell(50, 91, 6.5)), color=GOLD, bevel=5, facet=6)


@icon("MovementSpeed")
def _(c):
    c.shape(smooth([(30, 14), (56, 14), (58, 50), (84, 62), (90, 78), (28, 78)], 4), color="#9a6440", bevel=14, facet=12)
    c.shape([(26, 76), (92, 76), (92, 87), (26, 87)], color=BARK_D, bevel=5, facet=10)
    c.shape([(27, 10), (59, 10), (59, 24), (27, 24)], color=GOLD, bevel=5, facet=9)
    for i, (y, L) in enumerate(((36, 30), (47, 27), (58, 21))):
        c.shape(leaf(34, y, L, 13, 188 - i * 8), color=["#fbf0d8", "#ecdcba", "#d6c39c"][i], ridge=True, facet=8, ink=1)


@icon("Defense")
def _(c):
    p = [(50, 6), (86, 18), (84, 52), (70, 78), (50, 95), (30, 78), (16, 52), (14, 18)]
    c.shape(p, color=GOLD, bevel=8, facet=12)
    q = move(p, 0, 0, .76)
    c.shape(q, color="#4f7a5c", bevel=16, facet=13, ink=1)
    c.shape(leaf(50, 74, 48, 26, -90), color="#a6cf78", ridge=True, facet=10, ink=1)


@icon("Income")
def _(c):
    for x, y in ((30, 80), (30, 69), (30, 58), (68, 80), (68, 69)):
        c.shape(ell(x, y, 24, 11), color="#c08a3e", bevel=5, facet=9)
    c.shape(ell(30, 48, 24, 11), color="#f0c468", bevel=7, facet=9)
    c.shape(ell(68, 59, 24, 11), color="#f0c468", bevel=7, facet=9)
    c.shape(stroke([(66, 56), (66, 40), (68, 26)], 4, 3), color=LEAF_D, bevel=2, facet=6, ink=1.1)
    twig_leaves(c, [(67, 36, 28, 17, -28), (67, 32, 28, 17, 205)], "#8dc060")


@icon("Agility")
def _(c):
    for i, (a, L, col) in enumerate(((-8, 84, "#8fc9b4"), (-32, 80, "#b5dfcb"), (-58, 70, "#dff4e4"))):
        c.shape(leaf(14, 82, L, 24, a), color=col, ridge=True, facet=11)
    c.shape(ell(17, 81, 8), color=GOLD, bevel=6, facet=7)


@icon("Focus")
def _(c):
    c.shape(smooth([(4, 50), (26, 26), (50, 18), (74, 26), (96, 50), (74, 74), (50, 82), (26, 74)], 5), color=PARCH, bevel=12, facet=14)
    c.shape(ell(50, 50, 23), color="#6b8fd0", bevel=10, facet=9, ink=1.2)
    c.shape(ell(50, 50, 11), color="#30244c", bevel=7, facet=7, ink=0)
    c.sparkle(42, 41, 9)


@icon("Power")
def _(c):
    p = smooth([(46, 4), (58, 24), (78, 40), (84, 66), (68, 90), (32, 90), (16, 66), (24, 44), (34, 48), (36, 26)], 5)
    c.glow(p, VIOLET, 4, .5)
    c.shape(p, color="#8d5fd4", bevel=22, facet=13, contrast=1.2)
    c.shape(smooth([(52, 40), (66, 60), (62, 84), (38, 84), (34, 66), (44, 62)], 5), color="#e6c0ff", bevel=14, facet=10, ink=0)


# classes ----------------------------------------------------------------------------------------------------
@icon("Warrior")
def _(c):  # helm
    c.shape(smooth([(50, 2), (74, 10), (82, 34), (70, 26), (50, 20), (30, 26), (18, 34), (26, 10)], 4), color="#b8473f", bevel=9, facet=11)
    c.shape(smooth([(50, 14), (76, 24), (84, 52), (78, 86), (60, 94), (40, 94), (22, 86), (16, 52), (24, 24)], 4), color=STEEL, bevel=24, facet=14, contrast=1.3)
    c.flat([(26, 46), (45, 50), (45, 58), (28, 57)], "#241826")
    c.flat([(74, 46), (55, 50), (55, 58), (72, 57)], "#241826")
    c.flat([(46, 62), (54, 62), (53, 88), (47, 88)], "#241826")
    c.shape([(45, 12), (55, 12), (54, 48), (57, 62), (43, 62), (46, 48)], color=GOLD, bevel=4, facet=8, ink=1.1)


@icon("Mage")
def _(c):  # hat, like the warlock frog's
    c.shape(smooth([(4, 76), (30, 64), (70, 64), (96, 76), (72, 90), (28, 90)], 5), color="#5b3b94", bevel=10, facet=13)
    c.shape(smooth([(28, 72), (38, 38), (56, 14), (80, 6), (72, 20), (66, 36), (72, 72), (50, 78)], 5), color="#7450b4", bevel=18, facet=13)
    c.shape(smooth([(28, 62), (50, 69), (71, 62), (73, 72), (50, 80), (26, 73)], 4), color=GOLD, bevel=5, facet=8)
    crystal(c, 50, 70, 13, 19, "#d9a4ff")
    c.sparkle(20, 34, 10)
    c.sparkle(86, 44, 7)


@icon("Ranger")
def _(c):  # hood and arrow
    c.shape(smooth([(48, 4), (72, 18), (84, 50), (86, 90), (14, 90), (16, 50), (26, 20)], 4), color="#557c48", bevel=20, facet=14)
    c.shape(smooth([(50, 28), (66, 42), (66, 66), (50, 80), (34, 66), (34, 42)], 5), color="#2b2030", bevel=10, facet=12, ink=1)
    for x in (43, 57):
        c.flat(ell(x, 54, 3.2, 2.6), "#ffe3a0")
    c.shape([(18, 78), (50, 86), (82, 78), (86, 92), (50, 97), (14, 92)], color=BARK, bevel=6, facet=9)
    c.shape(ell(50, 88, 6), color=GOLD, bevel=5, facet=6)
    twig_leaves(c, [(30, 22, 26, 14, -125), (34, 18, 24, 13, -75)], "#a5c86a")


@icon("Summoner")
def _(c):  # paw in a ring of light
    c.glow(ell(50, 50, 40), "#69e0ac", 4, .35)
    c.shape(ell(50, 50, 45), color="#3f8f78", holes=[ell(50, 50, 36)], bevel=5, facet=9)
    c.shape(ell(50, 50, 36), color="#23424a", bevel=9, facet=13, ink=0)
    c.shape(smooth([(50, 46), (66, 60), (62, 76), (50, 73), (38, 76), (34, 60)], 5), color="#a9f0cc", bevel=11, facet=9, ink=1)
    for x, y, r in ((29, 47, 7), (42, 33, 7.5), (58, 33, 7.5), (71, 47, 7)):
        c.shape(ell(x, y, r * .85, r * 1.15, 12), color="#a9f0cc", bevel=6, facet=6, ink=1)


# elements and statuses ---------------------------------------------------------------------------------------
@icon("Fire")
def _(c):
    p = smooth([(54, 4), (62, 28), (82, 44), (84, 68), (68, 92), (32, 92), (16, 68), (24, 42), (36, 50), (38, 24)], 5)
    c.glow(p, "#ff7a3a", 4, .5)
    c.shape(p, color="#e2602e", bevel=22, facet=13, contrast=1.15)
    c.shape(smooth([(52, 38), (68, 60), (64, 86), (36, 86), (32, 66), (44, 60)], 5), color="#ffc655", bevel=14, facet=10, ink=0)


@icon("Ice")
def _(c):
    for a in range(0, 360, 60):
        c.shape(rot_([(50, 4), (57, 14), (54, 50), (46, 50), (43, 14)], a), color="#a8dcf6", ridge=True, bevel=9, facet=9)
        for s in (-1, 1):
            c.shape(rot_([(50, 30), (50 + s * 14, 15), (50 + s * 16, 21), (50, 38)], a), color="#8cc6ec", bevel=4, facet=8, ink=1)
    c.shape(ngon(50, 50, 13, 6), color="#e2f6ff", bevel=10, facet=9)


@icon("Poison")
def _(c):
    c.shape(smooth([(50, 6), (68, 34), (80, 60), (68, 86), (50, 93), (32, 86), (20, 60), (32, 34)], 5), color="#7cb944", bevel=22, facet=13, contrast=1.15)
    c.flat(smooth([(50, 44), (64, 52), (64, 66), (57, 72), (43, 72), (36, 66), (36, 52)], 5), "#2c4024")
    c.flat([(43, 70), (57, 70), (56, 80), (44, 80)], "#2c4024")
    for x in (43.5, 56.5):
        c.flat(ell(x, 60, 4), "#dff5a8")


@icon("Electric")
def _(c):
    p = [(60, 2), (20, 54), (45, 56), (34, 98), (82, 40), (56, 40)]
    c.glow(p, "#ffe45a", 4, .6)
    c.shape(p, color="#f5cf44", bevel=12, facet=16, contrast=1.2)


@icon("Stun")
def _(c):
    c.shape(ell(50, 60, 42, 20), color="#c08f4c", holes=[ell(50, 58, 32, 12)], bevel=5, facet=9)
    for x, y, r in ((22, 44, 17), (52, 28, 23), (80, 50, 15)):
        c.shape(star(x, y, r, r * .44, 5), color="#ffd968", ridge=True, facet=r * .6, contrast=1.15)


@icon("Slow")
def _(c):  # snail
    c.shape(smooth([(8, 88), (12, 78), (56, 76), (70, 60), (72, 44), (84, 42), (90, 56), (84, 80), (72, 90)], 5), color="#9cb8a0", bevel=10, facet=11)
    c.shape(stroke([(78, 46), (74, 30)], 3, curve=False), color="#9cb8a0", bevel=2, facet=6, ink=1)
    c.shape(stroke([(85, 46), (90, 30)], 3, curve=False), color="#9cb8a0", bevel=2, facet=6, ink=1)
    c.shape(ell(42, 50, 32, 31), color="#6f8fd0", bevel=24, facet=13, contrast=1.15)
    sp = [(42 + (26 - i * .52) * math.cos(i * .3), 51 + (26 - i * .52) * math.sin(i * .3)) for i in range(46)]
    c.flat(stroke(sp, 4.4, 2, n=3), "#3c4d86", .9)


@icon("Knockback")
def _(c):
    c.shape(star(24, 50, 24, 11, 8), color="#f0c062", bevel=9, facet=9)
    c.shape([(40, 40), (64, 40), (62, 20), (96, 50), (62, 80), (64, 60), (40, 60)], color="#d98a52", bevel=13, facet=13, contrast=1.15)


@icon("Rally")
def _(c):
    c.shape(stroke([(26, 60), (42, 88), (70, 80), (74, 58)], 3.5), color=RED, bevel=2, facet=6, ink=1)
    c.shape(stroke([(6, 34), (18, 56), (44, 66), (68, 54), (82, 26)], 7, 36, 16), color="#dcc596", bevel=16, facet=13, contrast=1.15)
    c.shape(ell(83, 25, 20, 9, 24, rot=22), color=GOLD, bevel=5, facet=8)
    c.flat(ell(83, 25, 14, 5.5, 24, rot=22), "#3a2430")
    c.shape(stroke([(37, 54), (33, 76)], 7, 9, curve=False), color=GOLD, bevel=3, facet=7)
    for p in ([(60, 8), (64, 0)], [(46, 16), (42, 8)], [(98, 48), (107, 52)]):
        c.shape(stroke(p, 4, 3, curve=False), color="#ffe3a0", bevel=2, facet=5, ink=1)


# extra ------------------------------------------------------------------------------------------------------
@icon("chestGuardian")
def _(c):
    chest_icon(c, "#6f6a86", "#b7a6d8", "#c58bff")
    c.sparkle(76, 18, 12, "#ead2ff")


@icon("chestSecret")
def _(c):
    chest_icon(c, "#2f6e74", "#f2d27c", "#a6fff0", True)
    c.sparkle(74, 20, 13, "#dcfffa")


@icon("heart")
def _(c):
    c.shape(HEART, color="#e2708e", bevel=22, facet=14, contrast=1.1)


@icon("heartEmpty")
def _(c):
    c.shape(HEART, color="#8d7a80", holes=[move(HEART, 0, 1, .62)], bevel=6, facet=11)


@icon("close")
def _(c):
    x = [(50, 38), (74, 12), (88, 26), (63, 50), (88, 74), (74, 88), (50, 62), (26, 88), (12, 74), (37, 50), (12, 26), (26, 12)]
    c.shape(x, color="#d98a70", bevel=9, facet=12)


@icon("check")
def _(c):
    c.shape([(8, 54), (22, 40), (40, 58), (78, 14), (92, 28), (42, 86)], color="#8fc460", bevel=9, facet=13)


@icon("arrow")
def _(c):
    c.shape([(28, 8), (76, 50), (28, 92), (40, 50)], color=GOLD, ridge=True, bevel=26, facet=16)


@icon("sun")
def _(c):
    for a in range(0, 360, 45):
        c.shape(rot_([(50, 2), (59, 24), (41, 24)], a), color="#e8a040", bevel=6, facet=9)
    c.shape(ell(50, 50, 24), color="#f8d060", bevel=20, facet=11)


@icon("moon")
def _(c):
    p = ell(46, 50, 40, 40, 40, 38, 322) + ell(66, 50, 32, 32, 40, 308, 52)[::1]
    c.shape(p, color="#c9d2f0", bevel=16, facet=12)
    c.sparkle(74, 40, 12, "#f0f3ff")


@icon("xp")
def _(c):
    c.glow(star(50, 50, 40, 13, 4), "#96ce78", 4, .6)
    c.shape(star(50, 50, 48, 15, 4), color="#96ce78", ridge=True, bevel=30, facet=16, contrast=1.2)
    c.shape(star(50, 50, 22, 9, 4, -45), color="#d6f2b4", ridge=True, facet=9, ink=.8)


@icon("creature")
def _(c):
    c.shape(smooth([(50, 44), (74, 62), (70, 86), (50, 81), (30, 86), (26, 62)], 5), color="#c98a5c", bevel=15, facet=12)
    for x, y, r in ((17, 46, 11), (37, 25, 12), (63, 25, 12), (83, 46, 11)):
        c.shape(ell(x, y, r * .85, r * 1.2, 14), color="#c98a5c", bevel=9, facet=8)


@icon("respec")
def _(c):
    ring = ell(50, 52, 38, 38, 36, -40, 225) + ell(50, 52, 24, 24, 36, -40, 225)[::-1]
    c.shape(ring, color="#6fb0a4", bevel=7, facet=11)
    c.shape([(28, 4), (44, 28), (8, 36)], color="#6fb0a4", bevel=9, facet=11)
    c.shape(star(50, 52, 15, 6.5, 5), color=GOLD, ridge=True, facet=8)


@icon("rebirth")
def _(c):  # phoenix sprout: wings round a seedling
    for s in (1, -1):
        f = lambda p: [(50 + s * (x - 50), y) for x, y in p]
        for a, L, col in ((-68, 58, "#ffcf6a"), (-40, 54, "#f0a048"), (-12, 46, "#dc7440")):
            c.shape(f(leaf(52, 72, L, 18, a)), color=col, ridge=True, facet=9, ink=1.2)
    c.glow(ell(50, 62, 10), "#fff0b0", 4, .7)
    c.shape(smooth([(50, 34), (62, 60), (56, 88), (44, 88), (38, 60)], 5), color="#fff0b8", bevel=12, facet=9)


@icon("boss")
def _(c):  # the Ancient Guardian's rune stone
    c.shape([(50, 2), (80, 22), (88, 62), (74, 94), (26, 94), (12, 62), (20, 22)], color=STONE, bevel=16, facet=14, contrast=1.3)
    r = [(50, 20), (70, 48), (50, 80), (30, 48)]
    c.glow(r, "#a66cff", 4, .8)
    c.flat(r, "#d9b4ff", holes=[move(r, 0, 0, .66)])
    c.shape(move(r, 0, 0, .42), color="#b884ff", ridge=True, facet=8, ink=0)
    twig_leaves(c, [(20, 90, 26, 15, -70), (26, 92, 22, 13, -20)])


assert len(ORDER) == 64, len(ORDER)
CELL = 128


def render(name):
    # painted on a large sheet so nothing is cut off, then centred and scaled into the cell
    big = Canvas(CELL, ss=6, unit=CELL / 190, origin=45)
    ICONS[name](big)
    ys, xs = np.where(big.a > .55)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    big.outline(1.1, 1.6, 1.4)
    pm = np.dstack([big.rgb * big.a[..., None], big.a * 255])
    size = max(x1 - x0, y1 - y0)
    out = CELL * 4
    k = (out * .86) / size
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    half = out / 2 / k
    box = (cx - half, cy - half, cx + half, cy + half)
    chans = []
    for i in range(4):
        im = Image.fromarray(pm[..., i].astype("float32"), "F")
        chans.append(np.asarray(im.transform((CELL * 2, CELL * 2), Image.EXTENT, box, Image.BICUBIC).resize((CELL, CELL), Image.LANCZOS)))
    arr = np.stack(chans, -1)
    a = np.clip(arr[..., 3:], 0, 255)
    rgb_ = np.where(a > .5, arr[..., :3] / np.maximum(a, 1) * 255, np.array(INK, float))
    return Image.fromarray(np.concatenate([np.clip(rgb_, 0, 255), a], -1).round().astype("uint8"), "RGBA")


if __name__ == "__main__":
    out = sys.argv[1]
    from multiprocessing import Pool
    with Pool() as p:
        ims = p.map(render, ORDER)
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        atlas.paste(im, ((i % 8) * CELL, (i // 8) * CELL))
    atlas.save(os.path.join(out, "atlas.png"))
    bg = Image.new("RGBA", atlas.size, (50, 42, 48, 255))
    bg.alpha_composite(atlas)
    bg.convert("RGB").save("/tmp/atlas_preview.png")
    print(" ".join(ORDER))
