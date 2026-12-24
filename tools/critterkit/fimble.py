"""Fimble Feet (the Wind Creature of the 2026-12-23 sheet): slim, quick, long fins that stream in the wind."""
from parts import *
import parts

HO, HK = A(0, 2.72, 4.86), .80


def H(x, d, h):
    return A(x * HK, HO[1] - d * HK, HO[2] + h * HK)


hd = lambda p: (p[0] / HK, (HO[1] - p[1]) / HK, (p[2] - HO[2]) / HK)
R = lambda p: A(*p)
FIN = [H(.40, 1.62, .98), H(.40, 1.62, .98) + A(.42, -.62, .28), H(.40, 1.62, .98) + A(.84, -1.38, .72), H(.40, 1.62, .98) + A(1.02, -1.98, 1.42)]
CR = [H(.17, 1.42, 1.16), H(.17, 1.42, 1.16) + A(.10, -.62, .55), H(.17, 1.42, 1.16) + A(.26, -1.38, .92), H(.17, 1.42, 1.16) + A(.34, -1.98, 1.42)]
TA = [A(0, -1.20, 3.42), A(0, -1.75, 3.78), A(.06, -2.45, 3.86), A(.10, -3.15, 3.62), A(.02, -3.82, 3.34), A(-.10, -4.38, 3.52), A(-.16, -4.56, 4.12)]
TB = [A(0, -1.28, 3.12), A(-.04, -1.72, 2.92), A(-.12, -2.30, 2.56), A(-.14, -2.92, 2.24), A(-.04, -3.46, 2.30), A(.08, -3.70, 2.72)]
BONES = [
    ('Root', None, (0, 0, 2.95), (0, .4, 2.95)),
    ('Hips', 'Root', (0, -.15, 3.05), (0, -1.05, 3.05)),
    ('Spine', 'Root', (0, -.15, 3.05), (0, .5, 3.05)),
    ('Chest', 'Spine', (0, .5, 3.05), (0, 1.25, 3.1)),
    ('Neck', 'Chest', (0, 1.25, 3.3), (0, 1.45, 4.05)),
    ('Neck2', 'Neck', (0, 1.45, 4.05), (0, 1.55, 4.75)),
    ('Head', 'Neck2', (0, 1.52, 4.95), (0, 2.1, 5.3)),
    ('Jaw', 'Head', H(0, 1.2, .18), H(0, .2, .08)),
    ('Lid', 'Head', H(0, 1.5, .8), H(0, 1.1, .8)),
    ('Ear*', 'Head', H(.42, 1.80, .72), H(.85, 2.4, .66)),
    ('FinA*', 'Head', FIN[0], FIN[1]), ('FinB*', 'FinA*', FIN[1], FIN[2]), ('FinC*', 'FinB*', FIN[2], FIN[3]),
    ('CrestA*', 'Head', CR[0], CR[1]), ('CrestB*', 'CrestA*', CR[1], CR[3]),
    ('Mane', 'Neck', (0, 1.12, 4.25), (0, .62, 3.95)),
    ('Wither', 'Chest', (0, .52, 3.60), (0, -.30, 4.10)),
    ('Tail1', 'Hips', TA[0], TA[1]), ('Tail2', 'Tail1', TA[1], TA[2]), ('Tail3', 'Tail2', TA[2], TA[3]), ('Tail4', 'Tail3', TA[3], TA[4]), ('Tail5', 'Tail4', TA[4], TA[6]),
    ('Wisp1', 'Hips', TB[0], TB[1]), ('Wisp2', 'Wisp1', TB[1], TB[2]), ('Wisp3', 'Wisp2', TB[2], TB[3]), ('Wisp4', 'Wisp3', TB[3], TB[5]),
    ('FArm*', 'Chest', (.36, .98, 2.62), (.33, .98, 1.42)),
    ('FLeg*', 'FArm*', (.33, .98, 1.42), (.30, .90, .42)),
    ('FFoot*', 'FLeg*', (.30, .90, .42), (.30, .96, .17)),
    ('FToe*', 'FFoot*', (.30, .96, .17), (.30, 1.08, .04)),
    ('HThigh*', 'Hips', (.34, -.92, 3.02), (.40, -.58, 2.20)),
    ('HShin*', 'HThigh*', (.40, -.58, 2.20), (.34, -1.56, 1.50)),
    ('HFoot*', 'HShin*', (.34, -1.56, 1.50), (.31, -1.42, .19)),
    ('HToe*', 'HFoot*', (.31, -1.42, .19), (.31, -1.28, .04)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()
FINT, CRT, TAILT, WISP, MANE = 30, 31, 32, 33, 34

# ------------------------------------------------------------------ head: long, narrow, calm
E = Eye(H(.375, 1.16, .74), (.36, -.90, .24), (.93, .36, .12), .185, .085, .070, .10, .80)
e = lambda u, v: hd(E.p(u, v))
P = dict(
    N0=(0, .04, .46), N1=(0, .0, .28), LC=(0, .08, .18),
    BR=(0, .55, .62), ST=(0, .95, .84), F1=(0, 1.16, 1.04), F2=(0, 1.42, 1.24), CR=(0, 1.75, 1.30), B1=(0, 2.08, 1.12), B2=(0, 2.22, .78), NP=(0, 2.10, .20),
    m1=(.13, .07, .46), m2=(.19, .10, .32), m3=(.14, .09, .15), m4=(.16, .62, .55), m5=(.26, .74, .38), m6=(.22, .64, .06),
    lb=(.15, .95, .0), LB=(0, .95, -.04),
    ei=e(-.23, -.05), eb=e(-.02, -.16), eo=e(.23, .03), et=e(.06, .16), ej=e(-.15, .10),
    bw=(.25, .98, .99), te=(.47, 1.40, 1.04), t1=(.26, 1.30, 1.21), t2=(.33, 1.68, 1.26), t3=(.30, 2.00, 1.05),
    sd=(.54, 1.62, .78), su=(.46, 1.64, 1.04), sb=(.45, 2.02, .78),
    ck=(.42, 1.06, .38), cl=(.32, 1.08, .04), cs=(.52, 1.58, .40), cb=(.40, 1.58, .02), jb=(.22, 1.58, -.12), JB=(0, 1.58, -.12), bb=(.39, 2.06, .36))
from rabbit import HEADF
B.add('Head', cage({k: H(*v) for k, v in P.items()}, HEADF), HEAD, ['Head'], boost=2.6)
B.add('Nose', hull([H(x, d, h) for x, d, h in ((-.10, .08, .50), (.10, .08, .50), (0, .16, .53), (-.115, .02, .41), (.115, .02, .41), (-.06, -.05, .45), (.06, -.05, .45), (0, -.03, .28), (-.07, .2, .31), (.07, .2, .31))]), NOSE, ['Head'], boost=2.2)
JW = dict(a=(0, .14, .13), b=(0, .20, .01), c=(0, .6, -.05), d=(0, 1.15, -.06), e=(0, 1.1, .13), f=(.10, .18, .13), g=(.16, .55, .13), h=(.22, 1.0, .13), i=(.08, .24, .02), j=(.13, .6, -.03), k=(.20, 1.05, -.03))
B.add('Jaw', cage({k: H(*v) for k, v in JW.items()}, 'a f i b|b i j c|f g j i|g h k j|c j k d|d k h e|a e h g f'), CREAM, ['Jaw'], boost=1.6)
E.add(B, lash=.055, tail=.10, slide=.22, dome=.025, boost=5.)
ear(B, H(.40, 1.74, .74), H(1.06, 2.52, .70), (.35, 1, -.1), [(0, .10, .10), (.25, .17, .17), (.55, .19, .18), (.82, .09, .09)], .12, ['Ear*'], rim=.24, bow=-.03, boost=2.)


def fin(rows, face, bones, tag, n, name, mirror=False, **k):
    B.add(name, ribbon(rows, face, n, **k), tag, bones, mirror, power=4, boost=1.5)


r = lambda P, ws: [(*p, *w) for p, w in zip(P, ws)]
fin(r(FIN, ((.12, .07), (.36, .10), (.44, .07), (.0, .01))), (.35, 1., .75), ['FinA*', 'FinB*', 'FinC*'], FINT, 10, 'Fin', True, cup=.10)
fin(r(CR, ((.08, .08), (.20, .09), (.21, .06), (.0, .01))), (.85, .25, .5), ['CrestA*', 'CrestB*'], CRT, 9, 'Crest', True)

# ------------------------------------------------------------------ body
sp = ['Hips', 'Spine', 'Chest', 'Neck', 'Neck2', 'Head']
B.add('Torso', loft([(0, -1.38, 3.12, .20, .26), (0, -1.24, 3.08, .42, .50), (0, -.86, 3.06, .54, .64), (0, -.32, 3.14, .45, .50), (0, .22, 3.10, .46, .55), (0, .76, 3.00, .57, .70), (0, 1.24, 3.00, .54, .77), (0, 1.62, 3.06, .38, .58), (0, 1.84, 3.08, .18, .30)],
                    10, .02, 4, cap=(.06, .08), mirror_sym=True), FUR, sp[:4], power=4)
B.add('Neck', loft([(0, 1.06, 2.98, .50, .66), (0, 1.28, 3.52, .41, .55), (0, 1.40, 4.02, .315, .42), (0, 1.45, 4.46, .265, .34), (0, 1.48, 4.86, .255, .31), (0, 1.52, 5.18, .25, .30)], 10, .02, 5, cap=(.05, .05), mirror_sym=True), SKIN, ['Chest', 'Neck', 'Neck2', 'Head'], power=4)
# fins on the nape and the withers
fin([(0, 1.18, 4.42, .06, .06), (0, .95, 4.14, .17, .07), (0, .70, 3.98, .15, .05), (0, .44, 4.02, .0, .01)], (1, 0, 0), ['Mane'], MANE, 7, 'Mane')
fin([(0, 1.10, 4.02, .05, .05), (0, .90, 3.78, .14, .06), (0, .68, 3.68, .10, .04), (0, .50, 3.72, .0, .01)], (1, 0, 0), ['Mane'], MANE, 6, 'Mane')
fin([(0, .66, 3.50, .08, .08), (0, .28, 3.72, .22, .10), (0, -.10, 3.92, .20, .06), (0, -.40, 4.32, .0, .01)], (1, 0, 0), ['Wither'], MANE, 8, 'Wither')
# tails
fin(r(TA, ((.13, .13), (.28, .13), (.44, .12), (.54, .10), (.47, .08), (.26, .05), (.0, .01))), (1, 0, .12), ['Tail1', 'Tail2', 'Tail3', 'Tail4', 'Tail5'], TAILT, 15, 'Tail')
fin(r(TB, ((.09, .08), (.13, .08), (.17, .07), (.19, .06), (.12, .04), (.0, .01))), (1, 0, -.15), ['Wisp1', 'Wisp2', 'Wisp3', 'Wisp4'], WISP, 13, 'Wisp')

FB = ['FArm*', 'FLeg*', 'FFoot*', 'Chest']
B.add('Fore', loft([(.36, 1.06, 3.36, .16, .30), (.46, 1.04, 3.02, .20, .43), (.44, 1.00, 2.58, .205, .37), (.38, .97, 2.12, .16, .25), (.345, .97, 1.72, .115, .16), (.33, 1.00, 1.42, .115, .14), (.32, .95, 1.12, .083, .10), (.305, .905, .70, .076, .09), (.30, .905, .43, .10, .115), (.30, .95, .28, .095, .115)],
                    7, .02, 7, cap=(.10, .03)), FUR, FB, True, power=6)
HB = ['HThigh*', 'HShin*', 'HFoot*', 'Hips']
B.add('Hind', loft([(.32, -.92, 3.54, .16, .32), (.43, -.92, 3.18, .22, .53), (.47, -.84, 2.70, .22, .54), (.44, -.86, 2.26, .185, .40), (.40, -1.12, 1.88, .135, .22), (.35, -1.45, 1.60, .105, .145), (.33, -1.57, 1.38, .092, .125), (.32, -1.52, .92, .08, .095), (.31, -1.46, .45, .10, .115), (.31, -1.42, .28, .095, .115)],
                    7, .02, 9, cap=(.10, .03)), FUR, HB, True, power=6)
for cx, cy, bn in ((.30, .97, ['FToe*']), (.31, -1.40, ['HToe*'])):
    for s in (-1, 1):
        B.add('Hoof', hull([(cx + s * (.062 + x), cy + y, z) for x, y, z in ((-.056, -.13, .0), (.066, -.13, .0), (-.056, .19, .0), (.046, .21, .0), (-.052, -.10, .28), (.040, -.10, .28), (-.052, .05, .30), (.040, .05, .30), (.085, .04, .0))]), HOOF, bn, True)

# ------------------------------------------------------------------ paint
RB = ramp('5079a2 84aed3 b6d7ea')
RBACK = ramp('426a94 6c9ac4 98c1de')
RW = ramp('a3aebf dfe5ea fbfaf6')
RM = ramp('a9cfdf dff3f7 ffffff')
RT = ramp('55a6cf 8edcf3 d2f8fc')
RD = ramp('232d42 38465f 56678a')
RP = ramp('8c94b4 c3c4d6 e6e0e6')
mix = lambda a, b, k: a[None] * (1 - k[:, None, None]) + b[None] * k[:, None, None]
# the marks: a drop with a ring on the shoulder, dots, a hook on the haunch (y, z)
rnd = lambda cy, cz, ry, rz, a0, a1, n=18: [(cy + ry * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + rz * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
RING = rnd(.98, 2.98, .20, .27, 60, 420) + [(1.02, 3.36), (.90, 3.52)]
HOOK = [tuple(q) for q in curve([(-.34, 3.02, 0), (-.42, 3.34, 0), (-.70, 3.46, 0), (-1.00, 3.34, 0), (-1.12, 3.04, 0), (-1.02, 2.76, 0), (-.82, 2.70, 0), (-.72, 2.88, 0), (-.82, 3.04, 0)], 26)[:, :2]]
HOOK2 = [tuple(q) for q in curve([(-.40, 2.98, 0), (-.54, 2.86, 0), (-.56, 2.66, 0), (-.72, 2.44, 0)], 12)[:, :2]]


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RB[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    fur = tag == FUR
    ang = np.degrees(np.arctan2(z - 3.08, x))
    body = fur & (z > 2.25) & (y < 1.6)
    lay(body & (ang > 52 + 10 * saw(y * 1.2)), RBACK)
    lay(fur & (z > 2.3) & (ang < -28 + 16 * np.clip((y + .3) / 1.2, -1, 1) * 0 + 8 * saw(y * 1.6)) & (x < .43) & (y < .75) & (y > -.95), RW)   # belly
    front = np.interp(z, [2.2, 2.7, 3.4, 3.9], [.10, .24, .36, .34])
    lay(fur & (N[:, 1] > .02) & (y > 1.12) & (x < front + .05 * saw(z * 1.7)), RW)
    k = fur & (z < 2.1)
    if k.any():
        out[k] = mix(RB, RW, np.clip((1.75 - z[k]) / 1.25, 0, 1) ** .8)
    for L, w in ((RING, .050), (HOOK, .050), (HOOK2, .042)):
        lay(body & (N[:, 0] * P[:, 0] > 0) & (x > .22) & near_line(y, z, L, w), RM)
    for cy, cz, q in ((.52, 3.34, .075), (.30, 3.42, .045), (.98, 2.98, .06)):
        lay(body & (x > .2) & (np.hypot(y - cy, z - cz) < q), RM)
    nk = tag == SKIN
    lay(nk & (N[:, 1] < -.55), RBACK)
    lay(nk & (N[:, 1] > .0) & (x < .36 - .05 * saw(z * 1.7)), RW)
    # fins: pale at the root on the inside, bright towards the tip, hard edged like brush strokes
    for t, o, tip, inner in ((FINT, FIN[0], FIN[3], True), (CRT, CR[0], CR[3], False)):
        m = tag == t
        if m.any():
            o1, t1 = A(*o), A(*tip)
            s = np.clip((np.c_[x, y, z][m] - o1) @ (t1 - o1) / ((t1 - o1) @ (t1 - o1)), 0, 1)
            out[m] = mix(RBACK if not inner else RB, RT, ease_(s * 1.15 - .1))
            if inner:
                f = (N[m] * A(0, 1, .75)).sum(1) > 0
                q = np.where(m)[0][f & (s < .74 + .10 * saw(z[m] * 2.4))]
                lay(q, RW)
    for t, y0, y1 in ((TAILT, -1.3, -3.9), (WISP, -1.3, -3.2)):
        m = tag == t
        s = np.clip((y[m] - y0) / (y1 - y0), 0, 1)
        out[m] = mix(RB, RT, ease_(s * 1.3))
        c = np.interp(y[m][:], *zip(*sorted((p[1], p[2]) for p in ((TA[:6]) if t == TAILT else TB[:5]))))
        q = np.where(m)[0][(z[m] < c - .02 + .03 * saw(y[m] * 1.3)) & (s > .25)]
        out[q] = mix(RT, RP, np.full(len(q), .45))
    m = tag == MANE
    lay(m, RT)
    # face: white with a blue blaze, dark streaks round the eye
    h = tag == HEAD
    d, hh = (HO[1] - y) / HK, (z - HO[2]) / HK
    xx = x / HK
    lay(h, RW)
    top = np.interp(d, [0, .5, .95, 1.4, 1.8], [.50, .52, .74, .98, .92])
    lay(h & (hh > top + .03 * saw(d * 3)), RB)
    lay(h & (d > 1.75) & (hh > .5), RB)
    lay(h & (d > 1.95), RBACK)
    u, v, w = E.uv(P)
    near = h & (np.abs(w) < .20)
    lay(near & (((u - .015) / .232)**2 + ((v - .24 * np.clip(u, 0, 1) - .008) / .118)**2 < 1), RD)
    lay(near & (u > .1) & (u < .36) & (np.abs(v - .05 - .42 * (u - .1)) < .030 * (1 - (u - .1) / .26)), RD)
    lay(near & (u < -.12) & (u > -.32) & (np.abs(v + .035 + .30 * (u + .12)) < .020), RD)
    sm = .165 + .05 * np.clip((xx - .1) / .15, 0, 1)
    ms = h & (d < .55) & (np.abs(hh - sm) < .010) & (xx < .25)
    lay(ms, flat3('3a4662'))
    fl[ms] = 1
    E.paint(P, tag, out, fl, iris=('7fd4ea', '2c5f8c'), pupil=.50, white='26324a', hl=.16)
    lay(tag == LID, RW)
    lay(tag == EARSH, RB)
    lay(tag == EARRIM, RW)
    lay(tag == EARIN, RP)
    for tg, q in ((CREAM, RW), (NOSE, RD), (LASH, flat3('1c2436')), (HOOF, RD * .8 + RB * .2)):
        lay(tag == tg, q)
    fl[tag == LASH] = 1
    return out, fl


ease_ = lambda s: (lambda q: q * q * (3 - 2 * q))(np.clip(s, 0, 1))
