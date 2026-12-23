"""Foxcat, built plane by plane from the 2026-12-23 creature sheet (measured in studs, 6 tall)."""
import sys
from ckit import *

HO = A(0, 2.04, 3.46)          # head frame origin: nose tip, chin height


def H(x, d, h):
    """head frame: x side, d back from the nose tip, h above the chin"""
    return A(x, HO[1] - d, HO[2] + h)


# ------------------------------------------------------------------ skeleton (right side; L is mirrored)
BONES = [  # name, parent, head, tail
    ('Root', None, (0, -.2, 2.3), (0, .2, 2.3)),
    ('Hips', 'Root', (0, -.35, 2.5), (0, -1.25, 2.5)),
    ('Spine', 'Root', (0, -.35, 2.5), (0, .35, 2.5)),
    ('Chest', 'Spine', (0, .35, 2.5), (0, .85, 2.75)),
    ('Neck', 'Chest', (0, .78, 2.85), (0, .86, 3.6)),
    ('Head', 'Neck', (0, .88, 3.65), (0, 1.35, 4.2)),
    ('Jaw', 'Head', H(0, .95, .22), H(0, .25, .10)),
    ('Lid', 'Head', H(0, .9, .72), H(0, .7, .72)),
    ('Ear*', 'Head', H(.72, 1.32, 1.22), H(1.12, 1.58, 2.4)),
    ('Tail1', 'Hips', (0, -1.25, 2.78), (0, -1.72, 2.62)),
    ('Tail2', 'Tail1', (0, -1.72, 2.62), (0, -2.05, 2.05)),
    ('Tail3', 'Tail2', (0, -2.05, 2.05), (0, -2.32, 1.38)),
    ('Tail4', 'Tail3', (0, -2.32, 1.38), (0, -2.80, .90)),
    ('Tail5', 'Tail4', (0, -2.80, .90), (0, -3.45, .92)),
    ('Tail6', 'Tail5', (0, -3.45, .92), (0, -3.95, 1.9)),
    ('FArm*', 'Chest', (.56, .50, 2.35), (.54, .42, 1.50)),
    ('FLeg*', 'FArm*', (.54, .42, 1.50), (.50, .58, .62)),
    ('FFoot*', 'FLeg*', (.50, .58, .62), (.50, .66, .20)),
    ('FToe*', 'FFoot*', (.50, .66, .20), (.50, 1.05, .12)),
    ('HThigh*', 'Hips', (.60, -.92, 2.30), (.70, -.55, 1.52)),
    ('HShin*', 'HThigh*', (.70, -.55, 1.52), (.60, -1.20, 1.02)),
    ('HFoot*', 'HShin*', (.60, -1.20, 1.02), (.58, -1.05, .20)),
    ('HToe*', 'HFoot*', (.58, -1.05, .20), (.58, -.66, .12)),
]


def skeleton():
    out = []
    for n, p, a, b in BONES:
        for s in ('R', 'L') if '*' in n else ('',):
            k = A(-1, 1, 1) if s == 'L' else A(1, 1, 1)
            out.append((n.replace('*', s), p and p.replace('*', s), A(*a) * k, A(*b) * k))
    order = {b[0]: i for i, b in enumerate(out)}
    done, res = set(), []
    while len(res) < len(out):
        for b in out:
            if b[0] not in done and (b[1] is None or b[1] in done):
                res.append(b)
                done.add(b[0])
    return res


FUR, CREAM, SOCK, EARIN, NOSE, EYE, LID, CREST, MOUTH, CHEEK, EARSH, TAIL, HEAD, EARTUFT, LASH, TONGUE = range(16)
B = Body()

# ------------------------------------------------------------------ head
NOSE_PTS = [(.13, .07, .47), (.16, .10, .41), (.07, .03, .30), (0, .09, .25), (.09, .0, .44), (.10, .22, .50), (.05, .2, .3)]
e_u = nz(A(.755, -.62, .26))                    # along the eye, inner -> outer corner (x, y, z)
e_n = nz(np.cross(np.cross(e_u, A(0, 0, 1)), e_u) * 0 + A(.62, .775, .10))
e_n = nz(e_n - e_u * e_n.dot(e_u))
e_v = np.cross(e_n, e_u)
e_v = e_v * np.sign(e_v[2])
EC = H(.475, .70, .715)                         # eye centre


def eye(u, v, out=0.):
    return EC + e_u * u + e_v * v + e_n * out


def hd(p):
    return (p[0], HO[1] - p[1], p[2] - HO[2])


P = dict(
    N0=(0, .05, .44), N1=(0, .03, .23), LC=(0, .10, .20),
    BR=(0, .34, .60), ST=(0, .47, .74), F1=(0, .47, 1.02), F2=(0, .70, 1.32), CR=(0, 1.14, 1.50), B1=(0, 1.62, 1.36), B2=(0, 1.94, .92), NP=(0, 1.86, .34),
    m1=(.13, .09, .46), m2=(.25, .11, .33), m3=(.17, .09, .20), m4=(.17, .36, .57), m5=(.36, .36, .40), m6=(.36, .50, .20),
    lb=(.18, 1.0, .16), LB=(0, 1.0, .16),
    ei=hd(eye(-.26, -.14)), eb=hd(eye(-.03, -.25)), eo=hd(eye(.27, .05)), et=hd(eye(.10, .24)), ej=hd(eye(-.20, .10)),
    bw=(.24, .53, 1.06), te=(.70, .88, 1.10), t1=(.40, .84, 1.36), t2=(.50, 1.26, 1.40), t3=(.42, 1.62, 1.24),
    sd=(.93, 1.16, .92), su=(.80, 1.24, 1.20), sb=(.76, 1.66, .92),
    ck=(.70, .80, .44), cl=(.58, .84, .14), cs=(.95, 1.22, .50), cb=(.80, 1.24, .12), jb=(.42, 1.30, .02), JB=(0, 1.30, .04),
    bb=(.62, 1.72, .40))
P = {k: H(*v) for k, v in P.items()}
HEADF = ('N0 m1 m2 N1|N1 m2 m3|N1 m3 LC|N0 BR m4 m1|m1 m4 m5 m2|m2 m5 m6 m3|LC m3 m6 lb LB|'
         'BR ST ei m4|ST F1 ej ei|m4 ei m5|ei eb m5|m5 eb ck|m5 ck m6|m6 ck cl|m6 cl lb|'
         'F1 bw ej|bw et ej|ej et eo eb ei|bw te et|et te eo|F1 F2 t1 bw|bw t1 te|F2 CR t2 t1|t1 t2 su te|te su sd|te sd eo|'
         'eo sd cs|eo cs ck|eo ck eb|ck cs cb cl|cl cb jb|cl jb lb|lb jb JB LB|CR B1 t3 t2|t2 t3 sb su|su sb sd|sd sb cs|'
         'sb bb cs|cs bb cb|cb bb jb|B1 B2 sb t3|B2 NP bb sb|NP JB jb bb')
V, F = cage(P, HEADF)
B.add('Head', (V, F), HEAD, ['Head'], boost=1.9)
# nose
n = [H(*p) for p in NOSE_PTS]
B.add('Nose', hull([H(p[0] * .88, p[1], .02 + p[2]) for p in NOSE_PTS for _ in (0,)] + [H(-p[0] * .88, p[1], .02 + p[2]) for p in NOSE_PTS]), NOSE, ['Head'], boost=1.6)
# lower jaw, its top is the dark mouth
JW = dict(a=(0, .15, .17), b=(0, .22, .02), c=(0, .55, -.03), d=(0, 1.1, .0), e=(0, 1.05, .19), f=(.15, .22, .17), g=(.29, .50, .19), h=(.40, .95, .20), i=(.13, .28, .03), j=(.25, .56, .02), k=(.36, .98, .03))
V, F = cage({k: H(*v) for k, v in JW.items()}, 'a f i b|b i j c|f g j i|g h k j|c j k d|d k h e|a e h g f')
B.add('Jaw', (V, F), CREAM, ['Jaw'], boost=1.3)
B.add('Tongue', hull([H(x, d, h) for x, d, h in ((.10, .27, .185), (-.10, .27, .185), (.14, .5, .195), (-.14, .5, .195), (.12, .9, .195), (-.12, .9, .195), (0, .4, .215), (0, .8, .215))]), TONGUE, ['Jaw'])

# cheek ruff: big hand-cut points (base sunk in the cheek, tip outside)
for base, tip, tag in (
        (((.62, .92, .50), (.62, .98, .02), (.86, 1.50, .60), (.70, 1.5, .10), (.98, 1.20, .40)), (1.40, 1.86, .30), CREAM),
        (((.50, .92, .22), (.42, 1.20, -.06), (.76, 1.44, .30), (.86, 1.12, .18)), (1.10, 1.52, -.05), CREAM),
        (((.80, 1.06, .96), (.86, 1.12, .52), (.66, 1.70, .90), (.66, 1.70, .44), (.99, 1.24, .80)), (1.30, 2.10, .50), HEAD),
        (((.84, 1.08, .98), (.92, 1.12, .72), (.70, 1.50, .98)), (1.22, 1.62, .74), HEAD),
        (((.60, 1.45, .85), (.62, 1.45, .40), (.25, 1.8, .9), (.3, 1.75, .3)), (.66, 2.22, .28), HEAD)):
    B.add('Ruff', spike([H(*p) for p in base], H(*tip)), tag, ['Head'], True, boost=1.2)
# crest
c = [(.22, .74, 1.22), (.25, 1.25, 1.34), (.10, 1.6, 1.34)]
B.add('Crest', hull([H(x * k, d, h) for x, d, h in c for k in (1, -1)] + [H(0, .70, 1.30), H(.04, 1.22, 1.78), H(-.09, 1.10, 1.70), H(0, .90, 1.56)]), CREST, ['Head'])
B.add('Crest', hull([H(x * k, d + .32, h) for x, d, h in c for k in (1, -1)] + [H(-.05, 1.62, 1.60), H(0, 1.25, 1.58)]), CREST, ['Head'])

# eyes: an almond cut from the eye plane, painted; upper lash is real geometry; lids wait inside the head
def almond(k=1., v0=0., n=16):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        u = .255 * c * k
        up, lo = .175 * k, .195 * k
        v = (up if s > 0 else lo) * np.sign(s) * abs(s)**.85 + .17 * u + (.04 * k * (1 - (c + .35)**2) if s > 0 else 0)
        pts.append((u, v + v0))
    return pts


def disc(pts, out, dome=.03, c=(0, 0)):
    n = len(pts)
    V = [eye(u, v, out) for u, v in pts] + [eye(u * .5, v * .5, out + dome) for u, v in pts] + [eye(*c, out + dome)]
    F = []
    for i in range(n):
        j = (i + 1) % n
        F += [(i, j, n + j), (i, n + j, n + i), (n + i, n + j, 2 * n)]
    return np.array(V), np.array(F)


V, F = disc(almond(), .015)
if np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]) @ e_n < 0:
    F = F[:, ::-1]
B.add('Eye', (V, F), EYE, ['Head'], True, boost=3.2)
V2 = V + e_n * .022 - A(0, .25, 0)
B.add('Lid', (V2, F), LID, ['Lid'], True, boost=1.)
arc = [(-.275, .0), (-.23, .085), (-.12, .155), (.03, .188), (.16, .182), (.27, .135), (.41, .170)]
thick = [.012, .048, .072, .084, .086, .070, .0]
L0, LF = [], []
for (u, v), t in zip(arc, thick):
    L0 += [eye(u, v - t * .75, .035), eye(u, v + t * .45, .035), eye(u, v, .075)]
for i in range(len(arc) - 1):
    a, b = i * 3, i * 3 + 3
    LF += [(a, b, b + 2), (a, b + 2, a + 2), (a + 2, b + 2, b + 1), (a + 2, b + 1, a + 1)]
LF = np.array(LF)
L0 = np.array(L0)
nn = np.cross(L0[LF[:, 1]] - L0[LF[:, 0]], L0[LF[:, 2]] - L0[LF[:, 0]])
LF[nn @ e_n < 0] = LF[nn @ e_n < 0][:, ::-1]
B.add('Lash', (L0, LF), LASH, ['Head'], True)

# ears: hand-cut outline, dark rim, sunken pink inside, a shell behind
EO = [(.27, .98, 1.38), (.46, 1.14, 1.92), (.80, 1.34, 2.36), (1.17, 1.60, 2.62), (1.33, 1.70, 2.10), (1.36, 1.72, 1.62), (1.22, 1.62, 1.18), (.90, 1.36, .92), (.56, 1.06, 1.06)]
EO = np.array([H(*p) for p in EO])
ec = EO.mean(0)
_c, _s = math.cos(math.radians(-12)), math.sin(math.radians(-12))
turned = lambda p: ec + ((A(*p) - ec) * A(1.10, 1.10, 1.02)) @ A((_c, _s, 0), (-_s, _c, 0), (0, 0, 1))
EO = np.array([turned(p) for p in EO])
ef = nz(np.cross(EO[3] - EO[0], EO[6] - EO[0]))
ef = ef * np.sign(ef[1])                        # the ear looks forward and a little out
IN = ec + (EO - ec) * A(.76, .76, .80) - ef * .03
IN[3] = EO[3] + (ec - EO[3]) * .26
DP = [ec - ef * .30 + A(-.05, 0, -.32), ec - ef * .24 + A(.05, 0, .22)]
BK = [ec - ef * .40 + A(-.02, 0, -.26), ec - ef * .33 + A(-.05, 0, .10), EO[3] * .45 + ec * .55 - ef * .20]
V = np.vstack([EO, IN, DP, BK])
F, K = [], []
m = len(EO)
for i in range(m):
    j = (i + 1) % m
    F += [(i, j, m + j), (i, m + j, m + i)]
    K += [EARSH + 20] * 2
for i, d in zip(range(m), (1, 1, 1, 1, 1, 0, 0, 0, 0)):
    j = (i + 1) % m
    F.append((m + i, m + j, 2 * m + d))
    K.append(EARIN)
F += [(m + 0, 2 * m + 1, 2 * m), (m + 5, 2 * m, 2 * m + 1)]
K += [EARIN] * 2
b0 = 2 * m + 2
for i, d in zip(range(m), (1, 1, 2, 2, 1, 0, 0, 0, 0)):
    F.append((i, b0 + d, (i + 1) % m))
    K.append(EARSH)
F += [(0, b0, b0 + 1), (2, b0 + 1, b0 + 2), (4, b0 + 2, b0 + 1), (5, b0 + 1, b0)]
K += [EARSH] * 4
F, K = np.array(F), np.array(K)
T = V[F]
s = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) @ ef
bad = np.where(K == EARSH, s > 0, s < 0)
F[bad] = F[bad][:, ::-1]
for tg in (EARSH, EARSH + 20, EARIN):
    B.add('Ear', (V, F[K == tg]), tg, ['Ear*'], True, boost=1.2)
for a, b, w in (((1.06, 1.56, 1.02), (1.44, 1.68, 1.36), .15),):
    B.add('EarFur', lock(turned(H(*a)), turned(H(*b)), ef, w, .05, .02, .35), EARTUFT, ['Ear*'], True)
# the fur leaf in front of the ear root
B.add('EarRoot', spike([H(.24, .88, 1.32), H(.50, 1.02, 1.12), H(.28, 1.22, 1.36), H(.50, 1.12, 1.14)], H(.50, 1.20, 1.98), H(.36, .98, 1.55)), HEAD, ['Ear*'], True)

# ------------------------------------------------------------------ torso and neck (one loft)
sp = ['Hips', 'Spine', 'Chest', 'Neck', 'Head']
TOR = [(0, -1.52, 2.42, .30, .34), (0, -1.32, 2.38, .60, .56), (0, -.88, 2.38, .76, .66), (0, -.35, 2.38, .70, .62), (0, .18, 2.40, .74, .69), (0, .66, 2.50, .78, .80),
       (0, .92, 2.92, .70, .66), (0, .92, 3.32, .56, .56), (0, .86, 3.78, .46, .50)]
B.add('Torso', loft(TOR, 10, .02, 4, phase=.5, cap=(.10, .1), mirror_sym=True), FUR, sp, power=4)

# bib: three overlapping rows of cut points, longest in front
def bib(a, b, w, tag=CREAM, n=(0, 1, .15), th=.13, bones=('Chest', 'Neck'), mirror=False, bow=.16):
    B.add('Bib', lock(a, b, n, w, th, bow), tag, list(bones), mirror, power=3)


# lower bib: one cut shell down to the long point between the legs
B.add('Bib', cage(dict(T0=(0, 1.36, 3.2), T1=(.62, 1.06, 3.2), M0=(0, 1.62, 2.60), M1=(.40, 1.50, 2.62), M2=(.80, 1.04, 2.60), L0=(0, 1.54, 2.12), L1=(.34, 1.36, 2.08), L2=(.70, 1.00, 2.16), S=(.60, 1.06, 1.74), Z=(0, 1.18, 1.44),
                       BT=(0, .6, 3.2), BT1=(.5, .6, 3.2), BM=(.6, .6, 2.5), BL=(.4, .7, 2.1), BZ=(0, .8, 1.95)),
                  'T0 T1 M1 M0|T1 M2 M1|M0 M1 L1 L0|M1 M2 L2 L1|L1 L2 S|L0 L1 Z|L1 S BL|L1 BL BZ Z|L2 M2 BM|L2 BM BL S|M2 T1 BT1 BM|T1 T0 BT BT1|BT1 BT BZ BL BM'), CREAM, ['Chest'], power=3)
# collar over it: zigzag lower edge
B.add('Collar', cage(dict(a0=(0, 1.28, 3.66), a1=(.46, 1.06, 3.66), a2=(.56, .62, 3.60), b0=(0, 1.80, 2.72), n1=(.20, 1.60, 3.02), b1=(.44, 1.68, 2.52), n2=(.62, 1.32, 2.95), b2=(.96, 1.20, 2.64), n3=(.74, .84, 3.04),
                          c0=(0, 1.2, 3.02), c1=(.35, 1.2, 3.0), c2=(.5, .8, 3.02), aB=(0, .6, 3.55)),
                     'a0 n1 b0|a0 a1 n1|a1 b1 n1|a1 n2 b1|a1 b2 n2|a1 a2 n3|a1 n3 b2|b0 n1 c0|n1 b1 c1|b1 n2 c1|n1 c1 c0|n2 b2 c2|b2 n3 c2|n2 c2 c1|n3 a2 c2|a2 a1 a0 aB|aB c0 c1 c2 a2'), CREAM, ['Neck', 'Chest'], power=3)
# russet collar points beside it
bib((.48, .72, 3.50), (1.12, .74, 2.78), .30, FUR, (.8, .5, .3), mirror=True, bones=('Neck', 'Chest'))
bib((.44, .50, 3.36), (.92, .20, 2.62), .32, FUR, (1, 0, .3), mirror=True, bones=('Neck', 'Chest'))
bib((.16, .42, 3.35), (.22, -.22, 2.93), .36, FUR, (.2, -.3, 1), mirror=True, bones=('Neck', 'Chest'), bow=.06)

# ------------------------------------------------------------------ legs
FB = ['FArm*', 'FLeg*', 'FFoot*', 'Chest']
B.add('Shoulder', loft([(.46, .46, 2.98, .20, .30), (.62, .44, 2.62, .34, .48), (.66, .44, 2.18, .36, .47), (.60, .46, 1.74, .30, .36), (.55, .46, 1.40, .235, .27),
                        (.52, .52, 1.02, .20, .225), (.50, .58, .62, .19, .20), (.50, .63, .34, .22, .24), (.50, .66, .20, .23, .26)], 7, .03, 7, cap=(.12, .05)), FUR, FB, True, power=6)
HB = ['HThigh*', 'HShin*', 'HFoot*', 'Hips']
B.add('Thigh', loft([(.50, -.98, 2.88, .22, .34), (.64, -.98, 2.52, .30, .58), (.71, -.86, 2.10, .31, .62), (.69, -.71, 1.66, .28, .48), (.68, -.86, 1.34, .25, .32),
                     (.61, -1.12, 1.08, .19, .21), (.59, -1.18, .84, .165, .18), (.58, -1.10, .48, .17, .18), (.58, -1.04, .24, .21, .23)], 7, .03, 9, cap=(.12, .05)), FUR, HB, True, power=6)


def paw(cx, cy, foot, toe):
    s = 1.
    B.add('Paw', hull([(cx + x, cy + y, z) for x, y, z in ((-.22, -.26, .02), (.22, -.26, .02), (-.27, .2, .02), (.27, .2, .02), (-.2, -.24, .30), (.2, -.24, .30), (-.21, .12, .34), (.21, .12, .34), (0, -.32, .16))]),
          SOCK, [foot, toe], True, power=3)
    for dx, l in ((-.185, .40), (0, .48), (.185, .40)):
        B.add('Toe', hull([(cx + dx * (1 + .25 * y) + x, cy + y, z) for x, y, z in ((-.095, .0, .02), (.095, .0, .02), (-.105, l - .16, .02), (.105, l - .16, .02), (-.05, l - .02, .02), (.05, l - .02, .02), (0, l + .02, .10), (-.105, l - .15, .14), (.105, l - .15, .14), (-.06, l - .10, .23), (.06, l - .10, .23), (-.07, .10, .32), (.07, .10, .32))]),
              SOCK, [toe], True)


paw(.50, .68, 'FFoot*', 'FToe*')
paw(.58, -1.00, 'HFoot*', 'HToe*')

# ------------------------------------------------------------------ tail: slim root, S curve, full brush, ragged pale flame
TB = [f'Tail{i}' for i in range(1, 7)] + ['Hips']
TL = [(0, -1.16, 2.74, .24, .22), (0, -1.45, 2.74, .32, .30), (0, -1.80, 2.52, .38, .36), (0, -2.02, 2.08, .42, .40), (0, -2.18, 1.62, .46, .44), (0, -2.46, 1.18, .54, .52), (0, -2.88, .88, .62, .61),
      (0, -3.36, .86, .62, .64), (0, -3.74, 1.18, .52, .54), (0, -3.96, 1.66, .36, .38), (0, -4.02, 2.12, .19, .20)]
B.add('Tail', loft(TL, 8, .035, 12, cap=(.1, .52)), TAIL, TB, power=5, boost=1.1)
for a, b, w, n, t in (((0, -3.62, 1.25), (0, -3.50, 1.98), .30, (0, 1, .3), CREAM),
                      ((0, -1.55, 2.98), (0, -2.14, 2.78), .24, (0, 0, 1), FUR), ((.26, -2.3, 1.9), (.40, -2.62, 1.5), .2, (1, 0, .4), FUR), ((-.26, -2.3, 1.9), (-.40, -2.62, 1.5), .2, (-1, 0, .4), FUR)):
    B.add('TailFur', lock(a, b, n, w, .09), t, TB[:6])

# ------------------------------------------------------------------ paint
RF = ramp('76342a a24b35 bc6544')
RDEEP = ramp('622b28 8c3f32 a4523a')
RLIGHT = ramp('94482f ba6843 d08658')
RCREAM = ramp('b48a76 dfbca2 f0d8c2')
RSOCK = ramp('2a1e24 43323a 5c464c')
RPINK = ramp('8e5650 c08478 dca998')
RNOSE = ramp('221620 38262e 5a424a')
RAMB = ramp('a87440 d09a58 e4b878')
RMOUTH = ramp('3a1a20 56282c 6e3638')
RTONG = ramp('a04c4c c86c66 dc8c80')
flat3 = lambda h: np.repeat(hexc(h)[None], 3, 0)


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RF[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    fur = tag == FUR
    lay(fur & (N[:, 2] < -.1), RDEEP)
    lay(fur & (z < 1.98) & (N[:, 2] < -.35) & (x < .42) & (y < .9) & (y > -1.2), RCREAM)                       # belly
    lay(fur & (y > .86) & (x < .60) & (z > 1.8), RCREAM)                                                          # throat under the bib
    # dark stockings end in ragged points
    fr = fur & (y > .05) & (y < 1.2) & (z < 1.9) & (x > .2)
    lay(fr & (z < 1.18 + .40 * saw((x * 1.4 + y * 1.6) + .15)), RSOCK)
    hd_ = fur & (y < -.3) & (z < 1.8) & (x > .2)
    lay(hd_ & (z < .92 + .30 * saw((x * 1.2 + y * 1.5) + .3)), RSOCK)
    # tail
    t = tag == TAIL
    ang = np.arctan2(P[:, 0], (y + 3.4) * .5 + (z - 1.1))
    along = (-y - 2.9) * .62 + (z - .8) * .75
    lay(t & (y < -3.) & (along > .60 + .34 * saw(ang * 1.1 + .2)), RCREAM)
    lay(t & (N[:, 2] < -.35) & (along < .3), RDEEP)
    # face
    h = tag == HEAD
    d, hh = HO[1] - y, z - HO[2]
    lay(h & (hh < .10) & (d > 1.4), RDEEP)
    lay(h & (d > 1.72), RDEEP)
    wedge = .30 * np.clip((1.45 - hh) / .75, 0, 1) * 0 + np.interp(hh, [.95, 1.45], [.0, .22])
    lay(h & (x < wedge) & (d < 1.3) & (hh > .95), RLIGHT)
    lay(h & (hh < .66) & (x < .16) & (d < .45), RLIGHT)                                                          # bridge of the nose
    E = P - 0
    Q = np.stack([x, y, z], -1) - EC
    u, v, w = Q @ e_u, Q @ e_v, Q @ e_n
    near = h & (np.abs(w) < .22)
    lay(near & (((u + .02) / .40)**2 + ((v + .10) / .33)**2 < 1) & (v < .04), RLIGHT)                                # soft orange under the eye
    line = np.interp(x, [0, .13, .26, .42, .60, .80, 1.0, 1.4], [.42, .47, .555, .40, .37, .50, .44, .30])      # cream mask: up beside the nose, under the eye, along the cheek
    lay(h & (hh < line) & (d < 1.45), RCREAM)
    lay(near & (((u + .13 + (v - .30) * .35) / .055)**2 + ((v - .34) / .115)**2 < 1), RCREAM)                    # brow fleck
    smile = .222 + .085 * np.clip((x - .20) / .17, 0, 1)**1.5 + .02 * np.clip(1 - x / .10, 0, 1)
    ms = h & (d < .60) & (np.abs(hh - smile) < .013) & (x < .37) | h & (x < .011) & (d < .2) & (hh < .28)
    lay(ms, flat3('3a2024'))
    fl[ms] = 1
    # eye
    e = tag == EYE
    lay(e, RAMB)
    iu, iv = (u + .050) / .222, (v + .005) / .235
    r = iu**2 + iv**2
    ir = e & (r < 1)
    g = np.clip((v + .20) / .34, 0, 1)[:, None]
    ic = hexc('6e4d30') * (1 - g) + hexc('2a1d1a') * g
    out[ir] = np.repeat(ic[ir][:, None], 3, 1)
    pu = e & ((iu / .56)**2 + ((iv - .02) / .62)**2 < 1)
    lay(pu, flat3('17100f'))
    lay(e & (r > .86) & (r < 1.06), flat3('2a1a16'))
    hl = e & (((u + .105) / .040)**2 + ((v - .060) / .036)**2 < 1) 
    lay(hl, flat3('fff6ea'))
    fl[e] = 1
    fl[e & (r > 1.06)] = 0
    lid = tag == LID
    lay(lid & (v < -.13), RNOSE)
    # ears
    q = (z - HO[2] - 1.0) / 1.62
    rim = tag == EARSH + 20
    lay(rim, RSOCK)
    lay(rim & (hh < 1.45), RF)
    sh = tag == EARSH
    lay(sh & (hh > 1.62 + .22 * saw(x * 2.2 + d)), RSOCK)
    lay(tag == EARIN, RPINK)
    a_ = tag == EARIN
    top = np.interp(x, [.35, .62, .80, .93, 1.06, 1.18, 1.40], [1.15, 1.45, 1.72, 2.02, 1.72, 1.45, 1.62])
    lay(a_ & (hh < top), RCREAM)
    lay(a_ & (hh < top - .28) & (x < .93), RPINK * .5 + RCREAM * .5)
    for tg, c in ((CREAM, RCREAM), (SOCK, RSOCK), (NOSE, RNOSE), (CREST, RLIGHT), (EARTUFT, RCREAM), (LASH, flat3('1c1114')), (TONGUE, RTONG)):
        lay(tag == tg, c)
    fl[tag == LASH] = 1
    jaw = (tag == CREAM) & (N[:, 2] > .8) & (d < 1.1) & (x < .42) & (np.abs(hh - .18) < .05)
    lay(jaw, RMOUTH)
    lay(h & (N[:, 2] < -.8) & (hh < .22) & (d < 1.05) & (d > .1) & (x < .37), RMOUTH)
    return out, fl
