"""Rune Bear (2026-12-23 sheet): a mountain of layered fur plates, pale crystals on its back, runes that burn on its shoulders."""
from parts import *
import parts

HO = A(0, 7.05, 3.85)


def H(x, d, h):
    return A(x, HO[1] - d, HO[2] + h)


hd = lambda p: (p[0], HO[1] - p[1], p[2] - HO[2])
BONES = [
    ('Root', None, (0, -.6, 5.0), (0, .6, 5.0)),
    ('Hips', 'Root', (0, -1.2, 5.1), (0, -3.6, 5.0)),
    ('Spine', 'Root', (0, -1.2, 5.1), (0, .4, 5.3)),
    ('Chest', 'Spine', (0, .4, 5.3), (0, 2.4, 5.5)),
    ('Neck', 'Chest', (0, 2.6, 5.7), (0, 4.0, 5.5)),
    ('Head', 'Neck', (0, 4.1, 5.4), (0, 5.8, 5.2)),
    ('Jaw', 'Head', H(0, 1.95, .55), H(0, .5, .2)),
    ('Lid', 'Head', H(0, 1.6, 1.4), H(0, 1.2, 1.4)),
    ('Ear*', 'Head', H(1.02, 2.45, 2.25), H(1.35, 2.6, 3.0)),
    ('Tail', 'Hips', (0, -4.9, 5.6), (0, -5.5, 4.3)),
    ('FArm*', 'Chest', (1.95, 1.65, 5.9), (2.15, 1.25, 3.2)),
    ('FLeg*', 'FArm*', (2.15, 1.25, 3.2), (2.1, 1.65, 1.15)),
    ('FFoot*', 'FLeg*', (2.1, 1.65, 1.15), (2.1, 2.0, .42)),
    ('FToe*', 'FFoot*', (2.1, 2.0, .42), (2.1, 2.9, .25)),
    ('HThigh*', 'Hips', (1.65, -3.05, 5.3), (1.95, -2.45, 3.3)),
    ('HShin*', 'HThigh*', (1.95, -2.45, 3.3), (1.85, -3.75, 1.55)),
    ('HFoot*', 'HShin*', (1.85, -3.75, 1.55), (1.85, -3.35, .42)),
    ('HToe*', 'HFoot*', (1.85, -3.35, .42), (1.85, -2.5, .25)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()
PLATE, RUFF, CLAW, TOOTH, GUM, CORE = 40, 41, 42, 43, 44, 45

# ------------------------------------------------------------------ head
E = Eye(H(.72, 1.42, 1.52), (.70, -.66, .24), (.60, .78, .16), .27, .115, .105, .22, .8)
e = lambda u, v: hd(E.p(u, v))
P = dict(
    N0=(0, .08, .98), N1=(0, .03, .62), LC=(0, .14, .50),
    BR=(0, .92, 1.18), ST=(0, 1.16, 1.42), F1=(0, 1.28, 1.92), F2=(0, 1.70, 2.36), CR=(0, 2.35, 2.62), B1=(0, 3.0, 2.45), B2=(0, 3.45, 1.7), NP=(0, 3.3, .5),
    m1=(.28, .14, 1.0), m2=(.44, .20, .74), m3=(.36, .17, .46), m4=(.36, .92, 1.12), m5=(.62, .92, .80), m6=(.60, .98, .42),
    lb=(.50, 1.95, .40), LB=(0, 1.95, .40),
    ei=e(-.33, -.10), eb=e(-.04, -.25), eo=e(.34, .10), et=e(.08, .27), ej=e(-.24, .16),
    bw=(.46, 1.24, 1.98), te=(1.0, 1.72, 2.02), t1=(.66, 1.72, 2.38), t2=(.82, 2.35, 2.52), t3=(.74, 2.9, 2.32),
    sd=(1.42, 2.15, 1.55), su=(1.24, 2.25, 2.12), sb=(1.28, 2.95, 1.6),
    ck=(1.06, 1.50, .98), cl=(.88, 1.6, .42), cs=(1.46, 2.25, .88), cb=(1.2, 2.3, .22), jb=(.66, 2.4, .02), JB=(0, 2.4, .02), bb=(1.05, 3.1, .7))
from rabbit import HEADF
B.add('Head', cage({k: H(*v) for k, v in P.items()}, HEADF), HEAD, ['Head'], boost=2.2)
B.add('Nose', hull([H(x, d, h) for x, d, h in ((-.27, .10, 1.06), (.27, .10, 1.06), (-.20, .34, 1.12), (.20, .34, 1.12), (-.30, .02, .88), (.30, .02, .88), (-.14, -.08, .98), (.14, -.08, .98), (0, -.06, .66), (-.16, .10, .64), (.16, .10, .64), (-.26, .3, .9), (.26, .3, .9))]), NOSE, ['Head'], boost=2)
JW = dict(a=(0, .24, .40), b=(0, .32, .10), c=(0, 1.0, -.06), d=(0, 2.0, -.08), e=(0, 1.95, .42), f=(.26, .30, .40), g=(.48, .95, .42), h=(.84, 1.9, .44), i=(.22, .38, .12), j=(.42, 1.0, .0), k=(.74, 2.0, .06))
B.add('Jaw', cage({k: H(*v) for k, v in JW.items()}, 'a f i b|b i j c|f g j i|g h k j|c j k d|d k h e|a e h g f'), CREAM, ['Jaw'], boost=1.6)
B.add('Tongue', hull([H(x, d, h) for x, d, h in ((-.18, .55, .44), (.18, .55, .44), (-.26, 1.0, .45), (.26, 1.0, .45), (-.24, 1.8, .44), (.24, 1.8, .44), (0, .42, .46), (0, 1.0, .52), (0, 1.0, .36))]), TONGUE, ['Jaw'], boost=1.2)
tooth = lambda x, d, h, l, w: hull([H(x + a * w, d + b * w, h) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [H(x * .97, d + .02, h + l)])
for x, d, l, w in ((.27, .30, -.32, .085), (.12, .24, -.12, .05), (.44, .62, -.14, .06), (.50, .86, -.12, .06), (.52, 1.1, -.11, .06)):
    B.add('Fang', tooth(x, d, .50, l, w), TOOTH, ['Head'], True)
for x, d, l, w in ((.20, .40, .34, .075), (.33, .66, .17, .06), (.40, .90, .16, .06), (.44, 1.14, .15, .06)):
    B.add('Fang', tooth(x, d, .38, l, w), TOOTH, ['Jaw'], True)
# glowing eyes under heavy brows: a violet almond with a white heart
B.add('EyeGlow', E.disc(.035, .03), GLOW, ['Head'], True)
Ec = Eye(E.p(-.02, .0), E.u, E.n, .11, .066, .062, .22, .9)
B.add('Eye', Ec.disc(.075, .02), CORE, ['Head'], True, boost=2)
V, F = E.disc(dome=.05, k=1.12)
B.add('Lid', (V + E.n * .05 - A(0, .42, 0), F), LID, ['Lid'], True)
B.add('Brow', hull([E.p(u, v, o) for u, v, o in ((-.40, .02, .02), (-.36, .24, .0), (.02, .34, .0), (.40, .40, .0), (.46, .24, .02), (.06, .18, .14), (-.28, .08, .14), (-.05, .42, -.1), (.1, .15, -.05))]), HEAD, ['Head'], True, boost=1.8)
ear(B, H(.98, 2.42, 2.12), H(1.42, 2.62, 3.12), (.25, 1, .1), [(0, .34, .34), (.35, .50, .46), (.75, .40, .36)], .30, ['Ear*'], rim=.24, bow=-.05, boost=1.4)

# ------------------------------------------------------------------ body
TOR = [(0, -5.05, 5.1, .9, 1.0), (0, -4.55, 5.0, 1.7, 1.85), (0, -3.2, 4.95, 2.15, 2.2), (0, -1.6, 5.05, 2.15, 2.15), (0, .2, 5.3, 2.3, 2.4), (0, 1.6, 5.45, 2.35, 2.55), (0, 2.7, 5.35, 2.0, 2.25), (0, 3.5, 5.15, 1.35, 1.7)]
sp = ['Hips', 'Spine', 'Chest', 'Neck', 'Head']
B.add('Torso', loft(TOR, 12, .03, 4, cap=(.2, .3), mirror_sym=True), FUR, sp[:4], power=4)
NK = [(0, 1.9, 5.85, 1.9, 2.0), (0, 3.1, 5.72, 1.65, 1.75), (0, 4.1, 5.45, 1.42, 1.5), (0, 4.8, 5.3, 1.1, 1.2)]
B.add('Neck', loft(NK, 11, .03, 5, cap=(.05, .05), mirror_sym=True), FUR, ['Chest', 'Neck', 'Head'], power=4)
FB = ['FArm*', 'FLeg*', 'FFoot*', 'Chest']
B.add('Fore', loft([(1.0, 1.55, 7.75, .42, .70), (1.72, 1.62, 7.02, .80, 1.32), (2.22, 1.62, 5.8, 1.08, 1.75), (2.30, 1.42, 4.5, 1.0, 1.42), (2.20, 1.26, 3.25, .80, 1.02), (2.12, 1.42, 2.3, .88, 1.06), (2.1, 1.65, 1.3, .86, 1.0), (2.1, 1.75, .62, 1.0, 1.18)],
                    8, .03, 7, cap=(.2, .05)), SKIN, FB, True, power=5)
HB = ['HThigh*', 'HShin*', 'HFoot*', 'Hips']
B.add('Hind', loft([(.95, -3.2, 7.05, .42, .8), (1.62, -3.2, 6.35, .80, 1.55), (2.05, -3.0, 5.0, 1.0, 1.92), (2.04, -2.9, 3.7, .90, 1.45), (1.92, -3.35, 2.45, .72, .94), (1.86, -3.65, 1.45, .74, .88), (1.85, -3.55, .62, .88, 1.05)],
                    8, .03, 9, cap=(.2, .05)), SKIN, HB, True, power=5)
for (cx, cy), w, l, bn in (((2.1, 2.0), 1.12, 1.15, ('FFoot*', 'FToe*')), ((1.85, -3.35), 1.0, 1.1, ('HFoot*', 'HToe*'))):
    paw(B, (cx, cy), w, l, .92, bn, toes=3)
    for dx in (-.60, 0, .60):
        q = l * (1.0 if dx == 0 else .86)
        x, y = cx + dx * w * 1.1, cy + q * .92
        B.add('Claw', hull([(x - .13, y - .12, .22), (x + .13, y - .12, .22), (x - .10, y - .10, .52), (x + .10, y - .10, .52), (x, y + .05, .58), (x + dx * .08, y + .58, .04)]), CLAW, [bn[1]], True, boost=1.3)


def surf(y, a, out=0.):
    """a point on the outline of trunk and neck: a = degrees from the top, + to the right"""
    rows = np.array(TOR if y < 2.6 else NK, float)
    c = np.array([np.interp(y, rows[:, 1], rows[:, k]) for k in range(5)])
    t = math.radians(a)
    return A((c[3] + out) * math.sin(t), y, c[2] + (c[4] + out) * math.cos(t)), A(math.sin(t), 0, math.cos(t))


rng = np.random.default_rng(12)
# overlapping plates of fur from the brow to the rump, longest over the shoulders
for y, angs, L, w, th in ((4.35, (0, 48, 92), 1.5, .72, .24), (3.45, (24, 70, 112), 1.9, .85, .28), (2.45, (0, 40, 78), 2.2, 1.0, .34), (1.2, (20, 58), 2.3, 1.05, .34), (-.1, (0, 36, 70), 2.1, 1.0, .30), (-1.5, (18, 54), 2.0, .95, .28), (-2.9, (0, 36, 66), 1.9, .9, .26)):
    for a in angs:
        j = rng.normal(0, .06, 3)
        p, n = surf(y, a * (1 + j[0]), .04)
        q, _ = surf(max(-4.9, y - L), a * 1.10, .30 + .05 * j[1])
        if a:
            B.add('Plate', lock(p, q, n, w, th, .06, .42), PLATE, sp if y > 3 else sp[:4], True)
        else:
            B.add('Plate', lock(p, q, n, w, th, .06, .42), PLATE, sp if y > 3 else sp[:4])
for a, b, n, w, bn in (((1.35, 2.9, 7.1), (2.15, .9, 7.0), (.6, .2, .8), .85, ['Chest', 'FArm*']), ((1.15, 1.5, 7.9), (1.95, -.6, 6.9), (.6, 0, .8), .85, ['Chest', 'FArm*']), ((2.05, 2.9, 6.2), (2.75, 1.7, 6.55), (.9, .3, .4), .6, ['Chest', 'FArm*']),
                       ((1.05, -1.9, 7.25), (1.9, -3.9, 6.75), (.6, 0, .8), .85, ['Hips', 'HThigh*']), ((.95, -3.4, 7.15), (1.55, -5.1, 5.9), (.6, -.3, .8), .8, ['Hips', 'HThigh*'])):
    B.add('Plate', lock(a, b, n, w, .3, .08, .42), PLATE, bn, True)
# ruff: jagged tufts round the cheeks and under the throat
for x, d, h, dx, dd, dh, w in ((1.2, 2.2, 1.35, .75, 1.0, -.10, .42), (1.25, 2.15, .85, .72, .85, -.62, .42), (1.0, 2.1, .38, .50, .75, -.95, .40), (.55, 2.2, .10, .25, .80, -1.05, .40), (1.05, 2.45, 1.95, .55, 1.15, .25, .40), (1.15, 2.9, 1.2, .8, 1.2, -.35, .46), (.95, 3.0, .45, .6, 1.1, -.95, .46)):
    B.add('Ruff', lock(H(x, d, h), H(x + dx, d + dd, h + dh), (.9, .45, -.1 if h < .3 else .2), w, .18, .08, .4), RUFF, ['Head'], True)
B.add('Throat', lock(H(0, 2.2, .1), H(0, 3.1, -1.1), (0, .6, -.8), .5, .2), RUFF, ['Head'])
for x, y, z, l in ((.55, 2.6, 3.3, 1.0), (1.2, 2.3, 3.6, .9)):
    B.add('Bib', lock((x, y + .25, z + .7), (x * .9, y - .1, z - l * .5), (.2, 1, -.1), .5, .2), PLATE, ['Chest'], True)
B.add('Bib', lock((0, 3.1, 4.2), (0, 2.5, 2.55), (0, 1, -.3), .6, .24), PLATE, ['Chest'])
# elbows, haunches, tail
for a, b, n, w, bn in (((2.3, .5, 4.4), (2.35, -.55, 3.2), (1, -.3, 0), .55, ['FArm*']), ((2.0, -4.1, 4.6), (2.05, -5.0, 3.1), (.8, -.6, .1), .6, ['HThigh*']), ((2.0, -3.9, 3.0), (1.95, -4.8, 1.9), (.6, -.8, 0), .42, ['HShin*']), ((2.25, .45, 2.9), (2.25, -.25, 1.9), (.9, -.5, 0), .42, ['FLeg*'])):
    B.add('Tuft', lock(a, b, n, w, .2, .08), RUFF, bn, True)
B.add('Tail', lock((0, -4.75, 5.9), (0, -5.75, 3.7), (0, -1, .35), .55, .42, .10, .45), RUFF, ['Tail'])
B.add('Tail', lock((.25, -4.75, 5.6), (.42, -5.45, 3.95), (.5, -1, .2), .38, .28, .08, .45), RUFF, ['Tail'], True)


def crystal(y, a, h, r, lean=(0, 0), turn=0.):
    p, n = surf(y, a, -.35)
    d = nz(n + A(lean[0], lean[1], .25))
    s = nz(np.cross(d, A(0, 1, 0)))
    t = np.cross(s, d)
    pts = []
    for k in range(6):
        g = math.radians(60 * k + turn)
        rr = r * 1.25 * (1 + .12 * math.cos(2.3 * k + turn))
        o = s * math.cos(g) * rr + t * math.sin(g) * rr
        pts += [p + o * .72, p + o + d * h * (.62 + .07 * math.sin(k * 2.1 + turn))]
    pts.append(p + d * h + s * r * .15)
    B.add('Crystal', hull(pts), GEM, ['Chest', 'Spine', 'Hips'], power=6)


for c in ((1.05, 14, 1.75, .52, (.10, -.25), 10), (.0, -13, 2.35, .66, (-.10, -.2), 40), (-1.25, 11, 2.05, .60, (.12, -.3), 5), (-2.35, -10, 1.85, .55, (-.1, -.35), 25), (-3.4, 8, 1.35, .44, (.05, -.45), 0),
          (-.55, 46, 1.35, .46, (.2, -.1), 15), (-1.9, -44, 1.40, .48, (-.2, -.2), 50), (.75, -40, 1.25, .42, (-.2, -.1), 5), (-2.9, 40, 1.05, .38, (.2, -.3), 35)):
    crystal(*c)

# ------------------------------------------------------------------ runes (y, z), seen from its right side
di = lambda y, z, a, b: [(y, z + b), (y + a, z), (y, z - b), (y - a, z), (y, z + b)]
SH = [([(2.55, 6.15), (2.72, 5.35), (1.95, 4.55), (1.15, 5.25), (1.30, 5.85), (1.62, 5.72)], .125), (di(1.95, 5.42, .21, .24), .10), (di(2.02, 6.42, .14, .26), .09), ([(.62, 6.62), (.98, 6.05), (.55, 5.55), (.42, 5.85)], .11), ([(.98, 6.05), (1.42, 6.55)], .09)]
HA = [([(-2.45, 5.95), (-2.25, 5.10), (-2.95, 4.25), (-3.75, 4.95), (-3.55, 5.75), (-3.10, 5.35)], .115), (di(-2.98, 6.18, .13, .22), .08), ([(-4.05, 5.9), (-4.25, 5.2), (-4.0, 4.8)], .09)]
FO = [(di(1.45, 2.35, .42, .58), .085), ([(1.45, 1.77), (1.42, 1.38)], .07), ([(.92, 2.62), (.72, 2.35)], .06)]
SN = [(di(-3.35, 2.25, .34, .48), .075), ([(-3.35, 2.73), (-3.05, 3.05)], .06)]
RUNES = SH + HA + FO + SN
for nm, st, bn in (('Fore', SH, FB), ('Hind', HA, HB), ('Fore', FO, FB), ('Hind', SN, HB)):
    B.add('Rune', decal(merged(B, nm), st, (0, 0, 0), (0, 1, 0), (0, 0, 1), out=.045, step=.22), GLOW, bn, True, power=5)

# ------------------------------------------------------------------ paint
RF = ramp('3b2730 5e424a 846068')          # flanks
RP = ramp('493133 74524e a47f74')          # plates: warmer, sunlit
RL = ramp('2a1d28 473340 6a4f5c')          # legs
RT = ramp('84605a b48d80 dfbfb0')          # mask
RD = ramp('1d141c 33242e 4d3a46')
RV = ramp('4b2f63 7a4f9c a77bc9')          # the light of the runes on the fur
RG = ramp('827fa0 bcbad2 f3f1fb')
mix = lambda a, b, k: a[None] * (1 - k[:, None, None]) + b[None] * k[:, None, None]


def dist(a, b, pts):
    Q = np.array(pts, float)
    d = np.full(len(a), 1e9)
    for p, q in zip(Q[:-1], Q[1:]):
        f = q - p
        t = np.clip(((a - p[0]) * f[0] + (b - p[1]) * f[1]) / (f @ f + 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(a - p[0] - t * f[0], b - p[1] - t * f[1]))
    return d


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RF[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    lg = tag == SKIN
    k = np.clip((5.0 - z) / 3.2, 0, 1)
    out[lg] = mix(RF, RL, k[lg])
    m = lg & (N[:, 0] * P[:, 0] > 0)
    if m.any():
        d = np.min([dist(y[m], z[m], s[0]) for s in RUNES], 0)
        g = np.clip(1 - d / .85, 0, 1) ** 1.2 * .72
        out[m] = out[m] * (1 - g[:, None, None]) + RV[None] * g[:, None, None]
    lay(tag == PLATE, RP)
    pl = tag == PLATE
    lay(pl & (vnoise(P, .9, 5) < .36), RF)
    ru = tag == RUFF
    lay(ru, RF)
    lay(ru & (y > 3.4) & (z > 5.0) & (vnoise(P, .6, 2) > .5), RP)
    # face: tan mask, dark round the eyes
    h = tag == HEAD
    d, hh = HO[1] - y, z - HO[2]
    lay(h, RF)
    mask = h & (x < np.interp(d, [0, .9, 1.5, 2.1, 2.5], [.75, .74, .66, .34, .0]) + .08 * saw(hh * 1.5)) & (hh > np.interp(d, [0, .9, 1.3], [0, .1, .55]))
    lay(mask, RT)
    lay(h & (d < 1.05) & (hh < 1.25), RT)
    lay(h & (hh > 1.05) & (x < .16) & (d < 1.3) & (d > .3), ramp('7a5a50 a88372 cfae9b'))
    u, v, w = E.uv(P)
    near = h & (np.abs(w) < .42)
    lay(near & ((u / .46)**2 + ((v + .03) / .26)**2 < 1), RD)
    mu = h & (d < 1.95) & (hh < .47) & (N[:, 2] < -.35)
    lay(mu & (x < .7), ramp('4a1f2c 7a3543 9c4c58'))
    lay(h & (d < 1.0) & (np.abs(hh - .50) < .035), RD)
    lay(tag == CREAM, RT)
    lay((tag == CREAM) & (N[:, 2] > .6), ramp('4a1f2c 7a3543 9c4c58'))
    lay(tag == LID, RD)
    for tg, q in ((NOSE, ramp('17131a 2c262f 5a525f')), (TONGUE, ramp('8a3f4c b8606a d98a90')), (TOOTH, ramp('b8a890 e6dcc6 fffaf0')), (EARSH, RF), (EARRIM, RP), (EARIN, ramp('6e4c48 9b7468 bf9a8a')), (GEM, RG), (CLAW, ramp('3a323c 7a707c b8b0b8')), (PAW, RL)):
        lay(tag == tg, q)
    g = tag == GEM
    lay(g & (vnoise(P, .8, 9) > .62), ramp('8d86b4 c9c4ea ffffff'))
    lay(tag == GLOW, flat3('c58bff'))
    lay(tag == CORE, flat3('ffffff'))
    fl[(tag == CORE) | (tag == GLOW)] = 1
    return out, fl
