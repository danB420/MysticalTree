"""Star Deer from the 2026-12-23 creature sheet, 9.5 studs to the antler tips."""
from parts import *
import parts

HO = A(0, 3.45, 5.18)


def H(x, d, h):
    return A(x, HO[1] - d, HO[2] + h)


hd = lambda p: (p[0], HO[1] - p[1], p[2] - HO[2])
SC = A(0, 1.95, 8.30)                           # the star
BONES = [
    ('Root', None, (0, 0, 3.4), (0, .4, 3.4)),
    ('Hips', 'Root', (0, -.2, 3.5), (0, -1.3, 3.5)),
    ('Spine', 'Root', (0, -.2, 3.5), (0, .6, 3.5)),
    ('Chest', 'Spine', (0, .6, 3.5), (0, 1.5, 3.6)),
    ('Neck', 'Chest', (0, 1.65, 3.85), (0, 1.95, 4.75)),
    ('Neck2', 'Neck', (0, 1.95, 4.75), (0, 2.1, 5.5)),
    ('Head', 'Neck2', (0, 2.05, 5.65), (0, 2.6, 6.1)),
    ('Jaw', 'Head', H(0, 1.0, .20), H(0, .2, .10)),
    ('Lid', 'Head', H(0, 1.3, .8), H(0, .9, .8)),
    ('Ear*', 'Head', H(.42, 1.55, 1.15), H(1.35, 1.75, 1.6)),
    ('Star', 'Head', SC, SC + A(0, 0, .5)),
    ('Tail', 'Hips', (0, -1.55, 4.0), (0, -1.95, 4.75)),
    ('FArm*', 'Chest', (.50, 1.20, 3.05), (.46, 1.22, 1.62)),
    ('FLeg*', 'FArm*', (.46, 1.22, 1.62), (.42, 1.12, .50)),
    ('FFoot*', 'FLeg*', (.42, 1.12, .50), (.42, 1.20, .20)),
    ('FToe*', 'FFoot*', (.42, 1.20, .20), (.42, 1.35, .05)),
    ('HThigh*', 'Hips', (.48, -1.15, 3.55), (.56, -.72, 2.60)),
    ('HShin*', 'HThigh*', (.56, -.72, 2.60), (.48, -1.92, 1.80)),
    ('HFoot*', 'HShin*', (.48, -1.92, 1.80), (.44, -1.72, .22)),
    ('HToe*', 'HFoot*', (.44, -1.72, .22), (.44, -1.55, .05)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()

# ------------------------------------------------------------------ head
E = Eye(H(.485, 1.02, .82), (.40, -.90, .10), (.90, .42, .10), .235, .135, .125, .10, .80)
e = lambda u, v: hd(E.p(u, v))
P = dict(
    N0=(0, .04, .50), N1=(0, .0, .30), LC=(0, .08, .20),
    BR=(0, .45, .70), ST=(0, .80, .95), F1=(0, 1.0, 1.20), F2=(0, 1.25, 1.42), CR=(0, 1.55, 1.50), B1=(0, 1.88, 1.30), B2=(0, 2.02, .9), NP=(0, 1.92, .25),
    m1=(.15, .07, .50), m2=(.23, .10, .34), m3=(.17, .09, .16), m4=(.19, .50, .62), m5=(.33, .62, .40), m6=(.28, .55, .08),
    lb=(.19, .85, .0), LB=(0, .85, -.03),
    ei=e(-.29, -.06), eb=e(-.02, -.21), eo=e(.28, .04), et=e(.08, .22), ej=e(-.20, .14),
    bw=(.29, .85, 1.14), te=(.57, 1.25, 1.16), t1=(.30, 1.15, 1.38), t2=(.38, 1.5, 1.44), t3=(.34, 1.82, 1.22),
    sd=(.66, 1.45, .86), su=(.56, 1.48, 1.18), sb=(.54, 1.84, .86),
    ck=(.52, .95, .42), cl=(.40, .95, .06), cs=(.64, 1.45, .42), cb=(.50, 1.45, .02), jb=(.28, 1.45, -.10), JB=(0, 1.45, -.10), bb=(.46, 1.88, .4))
P = {k: H(*v) for k, v in P.items()}
from rabbit import HEADF
B.add('Head', cage(P, HEADF), HEAD, ['Head'], boost=2.4)
B.add('Nose', hull([H(x, d, h) for x, d, h in ((-.11, .08, .54), (.11, .08, .54), (0, .16, .57), (-.125, .02, .44), (.125, .02, .44), (-.07, -.05, .48), (.07, -.05, .48), (0, -.03, .30), (-.08, .2, .34), (.08, .2, .34))]), NOSE, ['Head'], boost=2.2)
JW = dict(a=(0, .14, .15), b=(0, .20, .02), c=(0, .5, -.04), d=(0, 1.0, -.05), e=(0, .95, .15), f=(.12, .18, .15), g=(.20, .48, .15), h=(.26, .88, .15), i=(.10, .24, .03), j=(.16, .52, -.02), k=(.24, .9, -.02))
B.add('Jaw', cage({k: H(*v) for k, v in JW.items()}, 'a f i b|b i j c|f g j i|g h k j|c j k d|d k h e|a e h g f'), CREAM, ['Jaw'], boost=1.6)
E.add(B, lash=.07, tail=.08, slide=.25, dome=.035, boost=4.)
ear(B, H(.40, 1.52, 1.12), H(1.62, 1.86, 1.72), (.0, 1, -.25), [(0, .17, .17), (.16, .24, .26), (.42, .30, .36), (.70, .22, .28), (.88, .10, .14)], .26, ['Ear*'], rim=.24, bow=-.06, boost=1.6)
B.add('Tuft', lock(H(0, 1.02, 1.30), H(0, 1.62, 1.66), (0, .2, 1), .24, .10, .08), HEAD, ['Head'])

# antlers: a beam that opens like a lyre, three tines
def horn(rows, jit=.05, seed=1):
    B.add('Antler', loft(rows, 6, jit, seed, cap=(.03, .16)), HORN, ['Head'], True, boost=1.3)


horn([H(.20, 1.30, 1.36).tolist() + [.15, .16], H(.40, 1.42, 1.78).tolist() + [.13, .14], H(.82, 1.62, 2.22).tolist() + [.125, .13], H(1.42, 1.76, 2.56).tolist() + [.12, .125],
      H(1.95, 1.72, 3.00).tolist() + [.10, .11], H(2.18, 1.58, 3.46).tolist() + [.075, .08], H(2.10, 1.44, 3.86).tolist() + [.035, .035]])
horn([H(1.16, 1.68, 2.40).tolist() + [.09, .10], H(1.38, 1.52, 2.92).tolist() + [.10, .10], H(1.58, 1.42, 3.36).tolist() + [.085, .09], H(1.34, 1.32, 3.84).tolist() + [.065, .065], H(1.30, 1.26, 4.20).tolist() + [.03, .03]], seed=2)
horn([H(1.52, 1.40, 3.28).tolist() + [.07, .07], H(1.80, 1.30, 3.52).tolist() + [.05, .05], H(1.88, 1.24, 3.72).tolist() + [.02, .02]], seed=3)
horn([H(.62, 1.52, 2.02).tolist() + [.08, .08], H(.72, 1.18, 2.24).tolist() + [.07, .07], H(.66, .96, 2.56).tolist() + [.025, .025]], seed=4)

# the star and its sparks
pts = []
for i in range(10):
    a = math.pi / 2 + i * math.pi / 5
    r = .74 if i % 2 == 0 else .34
    pts.append(SC + A(math.cos(a) * r, 0, math.sin(a) * r))
V = np.array(pts + [SC + A(0, .30, 0), SC - A(0, .30, 0)])
F = []
for i in range(10):
    F += [(i, (i + 1) % 10, 10), ((i + 1) % 10, i, 11)]
B.add('Star', (V, orient(V, np.array(F), SC)), STAR, ['Star'], boost=1.5)
for x, y, z, s in ((.92, .15, -.22, .13), (-.94, .1, -.20, .13), (.86, -.1, .55, .09), (-.70, .0, .62, .07), (.02, .1, -.98, .09)):
    c = SC + A(x, y, z)
    q = [c + A(math.cos(i * math.pi / 4) * s * (1 if i % 2 == 0 else .3) * (1 if i % 4 else .8), 0, math.sin(i * math.pi / 4) * s * (1.25 if i % 2 == 0 else .3)) for i in range(8)]
    V = np.array(q + [c + A(0, .04, 0), c - A(0, .04, 0)])
    F = np.array([f for i in range(8) for f in ((i, (i + 1) % 8, 8), ((i + 1) % 8, i, 9))])
    B.add('Spark', (V, orient(V, F, c)), STAR, ['Star'], boost=1.5)

# ------------------------------------------------------------------ body
sp = ['Hips', 'Spine', 'Chest', 'Neck', 'Neck2', 'Head']
B.add('Torso', loft([(0, -1.74, 3.58, .28, .34), (0, -1.58, 3.55, .60, .64), (0, -1.12, 3.54, .74, .80), (0, -.45, 3.56, .72, .74), (0, .25, 3.54, .74, .76), (0, .95, 3.52, .80, .86), (0, 1.60, 3.52, .76, .92), (0, 2.10, 3.52, .56, .74), (0, 2.42, 3.50, .30, .42)],
                    10, .02, 4, cap=(.08, .10), mirror_sym=True), FUR, sp[:4], power=4)
B.add('Neck', loft([(0, 1.45, 3.35, .72, .86), (0, 1.72, 3.95, .64, .76), (0, 1.94, 4.52, .52, .60), (0, 2.06, 5.02, .45, .50), (0, 2.12, 5.50, .43, .46), (0, 2.14, 5.95, .40, .42)], 10, .02, 5, cap=(.05, .05), mirror_sym=True), SKIN, ['Chest', 'Neck', 'Neck2', 'Head'], power=4)
B.add('Tail', loft([(0, -1.48, 3.92, .20, .16), (0, -1.68, 4.18, .27, .20), (0, -1.88, 4.52, .24, .17), (0, -2.02, 4.84, .11, .09)], 6, .02, 2, cap=(.08, .20)), TAIL, ['Tail'], boost=1.3)
# leaves on the shoulders
for a, b, n, w in (((.40, 1.18, 4.38), (.98, .70, 4.52), (.4, .1, 1), .26), ((.50, 1.45, 4.22), (1.05, 1.22, 3.92), (.9, .3, .5), .22), ((.42, 1.00, 4.36), (.72, .30, 4.40), (.5, 0, 1), .20)):
    B.add('Leaf', leaf(a, b, n, w, .06, .14), LEAF, ['Chest'], True, boost=1.5)
B.add('Ruff', lock((.50, 1.55, 4.35), (.92, 1.62, 3.45), (1, .4, .2), .30, .10, .10), FUR, ['Chest', 'Neck'], True)

# legs: shoulder and thigh masses, slim shins, dark cloven hooves
FB = ['FArm*', 'FLeg*', 'FFoot*', 'Chest']
B.add('Fore', loft([(.52, 1.28, 3.95, .20, .36), (.66, 1.26, 3.55, .27, .52), (.62, 1.22, 3.02, .28, .46), (.54, 1.20, 2.50, .22, .32), (.48, 1.20, 1.98, .16, .21), (.46, 1.24, 1.62, .155, .18), (.44, 1.18, 1.30, .115, .13), (.42, 1.13, .80, .105, .12), (.42, 1.13, .50, .135, .15), (.42, 1.18, .32, .13, .15)],
                    7, .03, 7, cap=(.12, .03)), FUR, FB, True, power=6)
HB = ['HThigh*', 'HShin*', 'HFoot*', 'Hips']
B.add('Hind', loft([(.44, -1.15, 4.15, .22, .40), (.60, -1.15, 3.70, .30, .64), (.66, -1.02, 3.15, .30, .66), (.62, -1.05, 2.66, .25, .50), (.56, -1.38, 2.22, .18, .28), (.49, -1.80, 1.90, .145, .19), (.47, -1.93, 1.66, .125, .16), (.45, -1.86, 1.10, .11, .125), (.44, -1.78, .52, .135, .15), (.44, -1.73, .32, .13, .15)],
                    7, .03, 9, cap=(.12, .03)), FUR, HB, True, power=6)
for cx, cy, bn in ((.42, 1.20, ['FToe*']), (.44, -1.70, ['HToe*'])):
    for s in (-1, 1):
        B.add('Hoof', hull([(cx + s * (.085 + x), cy + y, z) for x, y, z in ((-.075, -.17, .0), (.085, -.17, .0), (-.075, .22, .0), (.06, .24, .0), (-.07, -.13, .34), (.05, -.13, .34), (-.07, .06, .36), (.05, .06, .36), (.11, .05, .0))]), HOOF, bn, True)

# ------------------------------------------------------------------ paint
RF = ramp('84503a b27047 d29a68')
RBACK = ramp('5e3a34 80503f 9e6a50')
RLIGHT = ramp('a26a46 cc9362 e4ba8a')
RCREAM = ramp('b48c78 e3c3ab f4e0cd')
RPINK = ramp('8a5650 b87a6e d39a88')
RHORN = ramp('57383a 7e5448 a67a62')
RNOSE = ramp('2e1f22 4a3230 6c4c46')
RLEAF = ramp('4a5c3a 6f8250 98a86c')
RSTAR = ramp('eaa036 ffcf5c fff0b0')
SPOTS = [(1.0, 58, 1.), (.45, 42, 1.15), (.30, 72, .8), (-.12, 55, 1.), (-.30, 30, .85), (-.62, 70, .85), (-.80, 46, 1.2), (-1.18, 62, .9), (-1.25, 30, 1.), (-1.45, 48, .7), (-1.02, 14, .8), (1.15, 8, 1.05), (.12, 20, .6)]


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RF[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    fur = tag == FUR
    lay(fur & (N[:, 2] < -.35) & (z > 2.4), RCREAM)
    ang = np.degrees(np.arctan2(z - 3.5, x))
    body = fur & (z > 2.7) & (y < 1.7)
    lay(body & (ang > 46 + 12 * saw(y * 1.1)), RBACK)
    lay(fur & (N[:, 1] > .05) & (y > 1.75) & (x < .20 + .30 * np.clip((z - 2.7) / 1.2, 0, 1) + .08 * saw(z * 1.6)), RCREAM)
    lay(fur & (y < -1.35) & (z > 2.5) & (z < 3.9) & (x < .30), RCREAM)
    for sy, sa, k in SPOTS:
        lay(body & (np.abs(y - sy) / (.165 * k) + np.abs(ang - sa) / (9.5 * k) < 1), RCREAM)
    # legs: light backs, pale fetlocks
    leg = fur & (z < 2.4)
    lay(leg & (N[:, 1] < -.3) & (z < 2.6), RLIGHT)
    lay(leg & (y < -.9) & (y > -1.5) & (z > 1.9) & (N[:, 1] > .1), RCREAM)
    lay(leg & (z < .62 + .12 * saw(x * 3 + y * 2)), RLIGHT)
    nk = tag == SKIN
    lay(nk & (N[:, 1] < -.45), RBACK * .6 + RF * .4)
    lay(nk & (N[:, 1] > .10) & (x < .44 - .10 * saw(z * 1.6)), RCREAM)
    t = tag == TAIL
    lay(t & (N[:, 1] < .0), RF)
    lay(t & (N[:, 1] >= .0), RCREAM)
    lay(t & (z > 4.62 + .12 * saw(x * 5)), RCREAM)
    # face
    h = tag == HEAD
    d, hh = HO[1] - y, z - HO[2]
    lay(h & (x < np.interp(hh, [.5, .9, 1.5], [.10, .13, .2])) & (hh > .5), RF * .6 + RLIGHT * .4)
    lay(h & (d > 1.7), RBACK * .5 + RF * .5)
    line = np.interp(x, [0, .15, .25, .40, .55, .7], [.62, .56, .42, .33, .22, .15])
    lay(h & (hh < line) & (d < 1.55), RCREAM)
    lay(h & (N[:, 2] < -.5), RCREAM)
    dm = np.abs(x) / .12 + np.abs(hh - 1.24) / .17 < 1
    lay(h & dm & (d < 1.25), RCREAM)
    u, v, w = E.uv(P)
    near = h & (np.abs(w) < .22)
    lay(near & (((u + .02) / .33)**2 + ((v - .02) / .245)**2 < 1), RLIGHT * .4 + RCREAM * .6)
    lay(near & (((u - .01) / .265)**2 + ((v - .07 * u / .2) / .160)**2 < 1), RNOSE)
    sm = .185 + .05 * np.clip((x - .1) / .15, 0, 1)
    ms = h & (d < .55) & (np.abs(hh - sm) < .010) & (x < .29) | h & (x < .009) & (d < .2) & (hh < .32) & (hh > .18)
    lay(ms, flat3('4a2c28'))
    fl[ms] = 1
    E.paint(P, tag, out, fl, iris=('5a3a2c', '1f1513'), pupil=.55, hl=.15)
    lay(tag == LID, RLIGHT)
    lay(tag == EARSH, RF)
    lay(tag == EARRIM, RF)
    lay(tag == EARIN, RPINK)
    lay((tag == EARIN) & (x < .68 + .1 * saw(hh * 4)), RCREAM)
    lay(tag == HORN, RHORN)
    lay((tag == HORN) & (z > 8.5), RHORN * .6 + RLIGHT * .4)
    s = tag == STAR
    lay(s, RSTAR)
    for tg, q in ((CREAM, RCREAM), (NOSE, RNOSE), (LASH, flat3('241615')), (HOOF, RNOSE), (LEAF, RLEAF)):
        lay(tag == tg, q)
    fl[tag == LASH] = 1
    return out, fl
