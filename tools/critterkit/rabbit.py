"""Giant Rabbit from the 2026-12-23 creature sheet, 10 studs to the ear tips. Rest pose = sitting up, as drawn."""
from parts import *
import parts

HO = A(0, 2.30, 4.62)


def H(x, d, h):
    """head frame: x side, d back from the nose tip, h above the chin"""
    return A(x, HO[1] - d, HO[2] + h)


hd = lambda p: (p[0], HO[1] - p[1], p[2] - HO[2])
BONES = [
    ('Root', None, (0, -.5, 1.7), (0, -.4, 2.3)),
    ('Hips', 'Root', (0, -.5, 1.7), (0, -1.0, .8)),
    ('Spine', 'Root', (0, -.5, 1.8), (0, -.1, 2.8)),
    ('Chest', 'Spine', (0, -.1, 2.8), (0, .4, 3.8)),
    ('Neck', 'Chest', (0, .45, 3.95), (0, .65, 4.7)),
    ('Head', 'Neck', (0, .7, 4.8), (0, 1.1, 6.0)),
    ('Jaw', 'Head', H(0, 1.0, .30), H(0, .25, .2)),
    ('Lid', 'Head', H(0, 1.3, 1.2), H(0, .9, 1.2)),
    ('Ear*', 'Head', H(.55, 1.85, 1.95), H(1.08, 1.98, 3.6)),
    ('EarTip*', 'Ear*', H(1.08, 1.98, 3.6), H(1.80, 2.05, 5.4)),
    ('Tail', 'Hips', (0, -1.75, .95), (0, -2.45, 1.15)),
    ('Bow*', 'Chest', (.55, .75, 4.35), (2.0, .45, 3.8)),
    ('BowTail*', 'Chest', (.15, 1.55, 3.75), (.55, 1.75, 2.5)),
    ('FArm*', 'Chest', (.92, .75, 3.10), (.98, .55, 1.85)),
    ('FLeg*', 'FArm*', (.98, .55, 1.85), (.84, .95, .60)),
    ('FFoot*', 'FLeg*', (.84, .95, .60), (.84, 1.05, .22)),
    ('FToe*', 'FFoot*', (.84, 1.05, .22), (.84, 1.6, .15)),
    ('HThigh*', 'Hips', (1.05, -1.05, 1.55), (1.60, .20, 1.25)),
    ('HShin*', 'HThigh*', (1.60, .20, 1.25), (1.50, -1.45, .42)),
    ('HFoot*', 'HShin*', (1.50, -1.45, .42), (1.52, .10, .22)),
    ('HToe*', 'HFoot*', (1.52, .10, .22), (1.55, .80, .15)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()

# ------------------------------------------------------------------ head
E = Eye(H(.80, 1.02, 1.22), (.64, -.77, .06), (.74, .66, .10), .33, .34, .33, .04, .88)
e = lambda u, v: hd(E.p(u, v))
P = dict(
    N0=(0, .05, .70), N1=(0, .02, .46), LC=(0, .13, .36),
    BR=(0, .32, 1.04), ST=(0, .52, 1.42), F1=(0, .76, 1.86), F2=(0, 1.12, 2.22), CR=(0, 1.6, 2.38), B1=(0, 2.2, 2.12), B2=(0, 2.55, 1.35), NP=(0, 2.35, .30),
    m1=(.19, .10, .74), m2=(.40, .15, .50), m3=(.26, .13, .30), m4=(.34, .40, .98), m5=(.70, .52, .66), m6=(.62, .52, .22),
    lb=(.34, .85, .02), LB=(0, .85, -.02),
    ei=e(-.37, -.16), eb=e(-.04, -.44), eo=e(.38, .02), et=e(.10, .45), ej=e(-.31, .22),
    bw=(.46, .80, 1.84), te=(.96, 1.25, 1.90), t1=(.50, 1.18, 2.18), t2=(.70, 1.75, 2.22), t3=(.56, 2.2, 1.92),
    sd=(1.22, 1.62, 1.38), su=(1.05, 1.75, 1.88), sb=(1.0, 2.22, 1.36),
    ck=(1.08, 1.06, .66), cl=(.88, 1.0, .16), cs=(1.52, 1.72, .66), cb=(1.08, 1.72, .08), jb=(.58, 1.75, -.10), JB=(0, 1.75, -.12), bb=(.80, 2.32, .50))
P = {k: H(*v) for k, v in P.items()}
HEADF = ('N0 m1 m2 N1|N1 m2 m3|N1 m3 LC|N0 BR m4 m1|m1 m4 m5 m2|m2 m5 m6 m3|LC m3 m6 lb LB|'
         'BR ST ei m4|ST F1 ej ei|m4 ei m5|ei eb m5|m5 eb ck|m5 ck m6|m6 ck cl|m6 cl lb|'
         'F1 bw ej|bw et ej|ej et eo eb ei|bw te et|et te eo|F1 F2 t1 bw|bw t1 te|F2 CR t2 t1|t1 t2 su te|te su sd|te sd eo|'
         'eo sd cs|eo cs ck|eo ck eb|ck cs cb cl|cl cb jb|cl jb lb|lb jb JB LB|CR B1 t3 t2|t2 t3 sb su|su sb sd|sd sb cs|'
         'sb bb cs|cs bb cb|cb bb jb|B1 B2 sb t3|B2 NP bb sb|NP JB jb bb')
B.add('Head', cage(P, HEADF), HEAD, ['Head'], boost=1.7)
B.add('Nose', hull([H(x, d, h) for x, d, h in ((-.17, .10, .74), (.17, .10, .74), (0, .12, .80), (-.10, -.03, .69), (.10, -.03, .69), (0, .0, .49), (-.06, .2, .5), (.06, .2, .5), (0, .3, .75))]), NOSE, ['Head'], boost=1.6)
JW = dict(a=(0, .20, .27), b=(0, .28, .10), c=(0, .55, .0), d=(0, 1.0, .0), e=(0, .95, .27), f=(.20, .26, .27), g=(.42, .50, .27), h=(.52, .88, .27), i=(.17, .32, .10), j=(.33, .55, .04), k=(.45, .9, .02))
B.add('Jaw', cage({k: H(*v) for k, v in JW.items()}, 'a f i b|b i j c|f g j i|g h k j|c j k d|d k h e|a e h g f'), CREAM, ['Jaw'], boost=1.3)
E.add(B, lash=.06, tail=.03, slide=.40, dome=.07)
# cheek points
for base, tip, tag in (((( .95, 1.2, .70), (.92, 1.2, .16), (1.10, 1.95, .72), (.95, 1.9, .16), (1.42, 1.6, .55)), (1.70, 2.04, .52), CREAM),
                       (((.70, 1.1, .20), (.62, 1.5, -.05), (1.05, 1.8, .30), (1.12, 1.4, .22)), (1.24, 1.85, .0), CREAM),
                       (((1.0, 1.45, 1.35), (1.08, 1.5, .72), (.88, 2.15, 1.25), (.9, 2.15, .7), (1.32, 1.68, 1.0)), (1.60, 2.32, .92), HEAD)):
    B.add('Ruff', spike([H(*p) for p in base], H(*tip)), tag, ['Head'], True, boost=1.2)
B.add('Crest', hull([H(x, d, h) for x, d, h in ((-.22, 1.0, 2.05), (.22, 1.0, 2.05), (0, .95, 2.15), (-.2, 1.7, 2.3), (.2, 1.7, 2.3), (0, 1.62, 2.50))]), HEAD, ['Head'])
# ears
ear(B, H(.52, 1.80, 1.75), H(1.86, 2.10, 5.55), (.30, 1, .05), [(0, .36, .32), (.14, .48, .40), (.36, .68, .52), (.58, .70, .54), (.76, .50, .44), (.90, .22, .24)], .46, ['Ear*', 'EarTip*', 'Head'][:2], rim=.26, bow=-.10, curl=.08)

# ------------------------------------------------------------------ body
B.add('Torso', loft([(0, -.80, .12, 1.10, 1.0), (0, -.80, .60, 1.48, 1.30), (0, -.62, 1.30, 1.62, 1.45), (0, -.32, 2.05, 1.55, 1.42), (0, .02, 2.78, 1.42, 1.28), (0, .30, 3.48, 1.24, 1.06), (0, .50, 4.10, .98, .84), (0, .64, 4.70, .74, .70), (0, .78, 5.2, .6, .6)],
                    10, .02, 4, phase=.5, cap=(.05, .1), mirror_sym=True), FUR, ['Hips', 'Spine', 'Chest', 'Neck'], power=4)
# cream chest: one cut shell to a point, ragged sides
C_ = dict(T0=(0, 1.42, 4.35), T1=(.70, 1.15, 4.30), M0=(0, 1.72, 3.45), M1=(.52, 1.60, 3.40), M2=(1.02, 1.12, 3.45), S2=(1.18, .95, 2.90), N2=(.88, 1.22, 2.95), L0=(0, 1.62, 2.55), L1=(.46, 1.42, 2.50), L2=(.80, 1.10, 2.35), Z=(0, 1.12, 1.35),
          BT=(0, .5, 4.3), BT1=(.55, .5, 4.3), BM=(.8, .5, 3.3), BL=(.5, .55, 2.4), BZ=(0, .45, 1.7))
B.add('Chest', cage(C_, 'T0 T1 M1 M0|T1 M2 M1|M0 M1 L1 L0|M1 M2 N2|M2 S2 N2|M1 N2 L1|N2 L2 L1|L0 L1 Z|L1 L2 BL|L1 BL BZ Z|S2 M2 BM|N2 S2 BM|L2 N2 BM BL|M2 T1 BT1 BM|T1 T0 BT BT1|BT1 BT BZ BL BM'), CREAM, ['Chest', 'Spine'], power=3)
for a, b, w in (((1.02, .82, 3.85), (1.42, .80, 2.95), .34), ((.95, .45, 3.8), (1.34, .10, 2.9), .38)):
    B.add('Fur', lock(a, b, (1, .2, .3), w, .14, .10), FUR, ['Chest'], True)
B.add('Fur', lock((0, -.55, 3.75), (0, -1.55, 2.60), (0, -.7, .7), .55, .14, .10), FUR, ['Chest', 'Spine'])
B.add('Fur', lock((0, -1.35, 2.55), (0, -2.05, 1.30), (0, -.8, .5), .60, .14, .10), DARK, ['Spine', 'Hips'])
B.add('Tail', hull([(x, y, z) for x, y, z in ((-.42, -1.8, .75), (.42, -1.8, .75), (-.46, -1.8, 1.25), (.46, -1.8, 1.25), (-.34, -2.3, .72), (.34, -2.3, .72), (-.36, -2.35, 1.25), (.36, -2.35, 1.25), (0, -2.62, 1.10), (0, -2.2, 1.55), (0, -2.2, .52))]), TAIL, ['Tail'])

# haunch: the big egg, with its cream patch behind; the shin hides inside
TH = [(.95, -1.25, 2.38, .50, .60), (1.32, -1.02, 2.12, .62, 1.02), (1.55, -.80, 1.55, .66, 1.30), (1.62, -.72, .98, .62, 1.24), (1.55, -.80, .50, .48, .95), (1.45, -.9, .22, .30, .6)]
B.add('Haunch', loft(TH, 9, .025, 9, cap=(.12, .05)), FUR, ['HThigh*', 'Hips'], True, power=9, boost=1.1)
B.add('Shin', loft([(1.55, -.05, 1.20, .34, .42), (1.55, -.65, .90, .32, .38), (1.50, -1.25, .55, .26, .30), (1.50, -1.48, .38, .25, .27)], 7, .02, 3, cap=(.1, .1)), FUR, ['HShin*'], True)
B.add('Foot', hull([(1.50 + x, y, z) for x, y, z in ((-.24, -1.75, .03), (.24, -1.75, .03), (-.30, .2, .03), (.30, .2, .03), (-.2, -1.72, .42), (.2, -1.72, .42), (-.24, .15, .46), (.24, .15, .46), (0, -1.86, .25))]), PAW, ['HFoot*'], True)
paw(B, (1.52, .12), .40, .66, .46, ('HFoot*', 'HToe*'), heel=.3)
B.add('Arm', loft([(.74, .62, 3.55, .30, .42), (.98, .66, 3.12, .44, .62), (1.05, .64, 2.55, .47, .62), (1.02, .60, 1.92, .40, .47), (.94, .72, 1.40, .32, .36), (.86, .88, .90, .28, .31), (.84, .96, .55, .29, .31), (.84, 1.02, .28, .32, .34)], 7, .03, 7, cap=(.12, .05)), FUR, ['FArm*', 'FLeg*', 'FFoot*', 'Chest'], True, power=6)
paw(B, (.84, 1.05), .42, .52, .44, ('FFoot*', 'FToe*'), heel=.65)

# ------------------------------------------------------------------ scarf: band, two wings, two tails, knot behind, brooch
n = 12
ring = []
for i in range(n):
    a = 2 * math.pi * i / n
    c, s = math.cos(a), math.sin(a)
    ring.append((c, s))
V, F = [], []
for c, s in ring:
    y0, z0 = .62 + .98 * s, 4.42 - .32 * max(s, 0)
    for r, dz in ((.92, .30), (1.10, .05), (1.02, -.22), (.72, 0)):
        V.append((c * r, .62 + (y0 - .62) * r, z0 + dz))
for i in range(n):
    j = (i + 1) % n
    for k in range(4):
        q = (k + 1) % 4
        F += [(i * 4 + k, j * 4 + k, j * 4 + q), (i * 4 + k, j * 4 + q, i * 4 + q)]
V, F = np.array(V), np.array(F)
T = V[F]
m = T.mean(1)
g = np.stack([m[:, 0], m[:, 1] - .62, m[:, 2] * 0], 1)
cc = np.stack([g[:, 0], g[:, 1] + .62, np.zeros(len(g))], 1)
cen = nz(g) * .93 + A(0, .62, 0)
cen[:, 2] = 4.42 - .32 * np.clip(nz(g)[:, 1], 0, 1)
bad = (np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * (m - cen)).sum(1) < 0
F[bad] = F[bad][:, ::-1]
B.add('Scarf', (V, F), CLOTH, ['Chest', 'Neck'])
B.add('Wing', lock((.42, 1.05, 4.32), (2.18, .42, 3.72), (.25, .75, .75), .50, .18, .16, .42), CLOTH, ['Bow*'], True)
B.add('Wing', lock((.50, .55, 4.45), (2.02, -.30, 3.95), (.2, -.3, 1), .44, .16, .14, .42), CLOTH, ['Bow*'], True)
B.add('ScarfTail', lock((.10, 1.72, 3.82), (.72, 2.05, 2.42), (.1, 1, .25), .30, .13, .10, .55), CLOTH, ['BowTail*'], True)
B.add('ScarfKnot', hull([(x, y, z) for x, y, z in ((-.2, -.42, 4.72), (.2, -.42, 4.72), (-.24, -.55, 4.35), (.24, -.55, 4.35), (0, -.70, 4.5), (-.14, -.42, 4.1), (.14, -.42, 4.1))]), CLOTH, ['Chest'])
B.add('ScarfKnot', lock((.05, -.45, 4.40), (.95, -.95, 3.55), (.2, -1, .3), .26, .12, .10, .5), CLOTH, ['Chest'], True)
B.add('ScarfKnot', lock((.08, -.42, 4.48), (.85, -.55, 4.75), (.1, -.8, .5), .24, .14, .14, .55), CLOTH, ['Chest'], True)
dia = lambda c, w, h, d: hull([c + A(*p) for p in ((-w, 0, 0), (w, 0, 0), (0, 0, h), (0, 0, -h), (0, d, 0), (0, -d, 0))])
B.add('Brooch', dia(A(0, 1.80, 3.86), .36, .42, .20), GOLD, ['Chest'], boost=1.4)
B.add('Gem', dia(A(0, 1.92, 3.86), .20, .24, .18), GEM, ['Chest'], boost=1.4)

# ------------------------------------------------------------------ paint
RF = ramp('7f4e3e ae704e d0946a')
RBACK = ramp('71493f 995f47 b5795a')
RLIGHT = ramp('a06c4a cb9164 e4b487')
RCREAM = ramp('b98c7a e6c4ac f6e2d0')
RPINK = ramp('9a5a56 c97e78 dfa294')
RNOSE = ramp('a85a50 d68474 eaa694')
RCLOTH = ramp('3c5a50 5d8070 7ea08a')
ROLIVE = ramp('6c7440 98a05c bcc27e')
RGOLD = ramp('9a6630 d29a4e f0c47e')
RGEM = ramp('6a949e a4ccd2 d6f0ee')
RTIP = ramp('4a2c2a 6a4238 86574a')


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RF[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    fur = tag == FUR
    d, hh = HO[1] - y, z - HO[2]
    lay(fur & (N[:, 1] < -.25) & (x < 1.0), RBACK)
    lay(fur & (N[:, 2] < -.45), RBACK)
    body = fur & (x < 1.0) & (y > .15) & (z < 2.2)
    lay(body & (z < 1.75 + .3 * saw(x * 1.3)), RBACK)
    # cream patch at the back of the haunch, ragged upper end; warm light on its front
    ha = fur & (x > .85) & (z < 2.5) & (y < .5)
    edge = -.98 + .50 * saw(z * .95 + .1)
    lay(ha & (y < edge) & (z < 1.95 + .55 * saw(x * 1.1 + .35)), RCREAM)
    lay(ha & (y > -.62) & (z < 1.05 + .28 * saw(y * 1.2)) & (N[:, 0] * np.sign(P[:, 0]) > .2), RLIGHT)
    arm = fur & (y > .35) & (x > .5) & (z < 1.8)
    lay(arm & (z < .72 + .25 * saw(x * 1.6 + y * 1.4)), RCREAM)
    lay(tag == TAIL, RBACK)
    lay((tag == TAIL) & (z < 1.02 + .1 * saw(x * 3)), RCREAM)
    lay(tag == DARK, RBACK)
    # face
    h = tag == HEAD
    lay(h, RLIGHT * .55 + RF * .45)
    lay(h & (d > 1.55 + .12 * saw(hh * 2)), RF)
    lay(h & (d > 2.0), RBACK)
    blaze = np.interp(hh, [.9, 1.3, 1.9, 2.35], [.40, .24, .20, .30])
    lay(h & (x < blaze) & (d < 1.45) & (hh > .8), RCREAM)
    line = np.interp(x, [0, .35, .55, .80, 1.1, 1.4, 1.8], [1.05, 1.02, .86, .74, .74, .92, .62])
    lay(h & (hh < line) & (d < 2.05), RCREAM)
    u, v, w = E.uv(P)
    near = h & (np.abs(w) < .30)
    lay(near & ((u / .47)**2 + ((v + .05) / .49)**2 < 1), RLIGHT)
    lay(near & ((u / .365)**2 + (v / .375)**2 < 1), RF)
    smile = .36 - .10 * np.clip(x / .34, 0, 1)**1.3
    ms = h & (d < .55) & (np.abs(hh - smile) < .017) & (x < .34) | h & (x < .015) & (d < .22) & (hh < .50) & (hh > .35)
    lay(ms, flat3('5a322c'))
    fl[ms] = 1
    E.paint(P, tag, out, fl)
    lay(tag == LID, RLIGHT)
    # ears
    lay(tag == EARSH, RF)
    lay((tag == EARSH) & (hh > 4.35 + .35 * saw(x * 1.6)), RTIP)
    lay(tag == EARRIM, RCREAM * .6 + RLIGHT * .4)
    lay((tag == EARRIM) & (hh > 4.4), RTIP)
    lay(tag == EARIN, RPINK)
    lay((tag == EARIN) & (hh < 2.5 + .25 * saw(x * 3)), RLIGHT)
    c = tag == CLOTH
    lay(c, RCLOTH)
    lay(c & (x > 1.28 + .22 * saw((y + z) * 1.7)) , ROLIVE)
    lay(c & (y > 1.3) & (z < 3.02 + .18 * saw(x * 3)), ROLIVE)
    lay(c & (y < -.45) & (z < 3.95 + .15 * saw(x * 3)), ROLIVE)
    for tg, q in ((CREAM, RCREAM), (PAW, RCREAM), (NOSE, RNOSE), (GOLD, RGOLD), (GEM, RGEM), (LASH, flat3('2a1a18'))):
        lay(tag == tg, q)
    lay((tag == PAW) & (N[:, 2] < -.5), RBACK)
    fl[tag == LASH] = 1
    lay((tag == CREAM) & (N[:, 2] > .8) & (np.abs(hh - .27) < .03) & (x < .55), ramp('4a2226 6e3638 8a4a48'))
    return out, fl
