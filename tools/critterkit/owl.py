"""Golden Owl from the 2026-12-23 creature sheet, 5.5 studs to the ear tips. Rest pose = perched with folded wings, as drawn.
Every flight feather is its own plate on its own bone, so that the wing really unfolds: see WING (folded and spread frames)."""
from parts import *
import parts

GOLD_, TAN, BARK, FACE = LEAF, SKIN, WOOD, HEAD
S0 = A(.80, .38, 3.05)                          # shoulder
E0, W0 = A(1.06, -.28, 2.62), A(1.24, .34, 2.10)
_fr = lambda d, n: (nz(A(*d)), nz(A(*n) - nz(A(*d)) * (A(*n) @ nz(A(*d)))))


def frame(d, n):
    d, n = _fr(d, n)
    return np.stack([d, n, np.cross(d, n)], 1)


# bone: parent, base (folded), direction and outer side folded, direction and outer side spread, length, half width, colour
OUT, UP = (1, -.38, .34), (0, 0, 1)
WING = {
    'WingA': (None, S0, E0 - S0, OUT, (.97, .05, .20), UP),
    'WingB': ('WingA', E0, W0 - E0, OUT, (.96, .26, .06), UP),
    'WingC': ('WingB', W0, (.02, -.80, -.60), OUT, (.98, -.16, -.02), UP),
}
FEATHERS = {}
fold = lambda a: (-.13, -math.cos(math.radians(a)), -math.sin(math.radians(a)))
back = lambda a: (math.sin(math.radians(a)), -math.cos(math.radians(a)), -.03)
hand = nz(A(.02, -.80, -.60))
for i, (off, a, sp, L, w, c) in enumerate(((.00, 44, 28, 2.25, .30, BARK), (.14, 42, 40, 2.60, .30, GOLD_), (.28, 40, 53, 2.85, .29, BARK), (.42, 38, 66, 3.00, .28, GOLD_), (.56, 36, 80, 2.95, .25, BARK))):
    FEATHERS[f'Pri{i + 1}'] = ('WingC', W0 + hand * off + A(-.045 * i - .04, 0, 0), a, sp, L, w, c)
fore = W0 - E0
for i, (k, a, sp, L, w, c) in enumerate(((.05, 56, -6, 1.75, .34, BARK), (.35, 53, 3, 1.90, .34, TAN), (.65, 50, 11, 2.00, .33, BARK), (.95, 47, 19, 2.15, .32, GOLD_))):
    FEATHERS[f'Sec{i + 1}'] = ('WingB', E0 + fore * k + A(.02 - .02 * i, 0, 0), a, sp, L, w, c)

BONES = [
    ('Root', None, (0, 0, 2.2), (0, 0, 2.8)),
    ('Hips', 'Root', (0, 0, 2.0), (0, -.5, 1.4)),
    ('Chest', 'Root', (0, .05, 2.3), (0, .25, 3.1)),
    ('Head', 'Chest', (0, .28, 3.25), (0, .3, 4.2)),
    ('Lid', 'Head', (0, .8, 4.1), (0, 1.1, 4.1)),
    ('Tuft*', 'Head', (.40, .82, 4.55), (1.2, .55, 5.4)),
    ('Tail', 'Hips', (0, -.72, 1.42), (0, -2.0, .55)),
    ('TailFan*', 'Tail', (.16, -.76, 1.40), (.42, -2.0, .52)),
    ('HThigh*', 'Hips', (.38, .02, 1.45), (.40, .22, 1.00)),
    ('HShin*', 'HThigh*', (.40, .22, 1.00), (.36, -.12, .44)),
    ('HFoot*', 'HShin*', (.36, -.12, .44), (.36, -.02, .14)),
    ('HToe*', 'HFoot*', (.36, -.02, .14), (.36, .45, .08)),
]
for n, (p, b, d, *_r) in WING.items():
    BONES.append((n + '*', (p + '*') if p else 'Chest', tuple(b), tuple(b + nz(A(*d)) * .8)))
for n, (p, b, a, *_r) in FEATHERS.items():
    BONES.append((n + '*', p + '*', tuple(b), tuple(b + A(*fold(a)) * 1.5)))
skeleton = lambda: parts.skeleton(BONES)
B = Body()

# ------------------------------------------------------------------ body, leaning back like on the sheet
B.add('Torso', loft([(0, -.98, 1.18, .30, .26), (0, -.62, 1.36, .66, .52), (0, -.20, 1.66, .86, .78), (0, .06, 2.10, .93, .92), (0, .20, 2.60, .92, .90), (0, .26, 3.06, .84, .82), (0, .26, 3.45, .70, .72)], 10, .02, 3, cap=(.1, .05), mirror_sym=True), FUR, ['Hips', 'Chest'], power=4)
for a, b, w in (((.0, 1.02, 3.05), (0, 1.16, 2.02), .34), ((.42, .92, 3.0), (.44, 1.02, 2.15), .28), ((.20, 1.04, 2.45), (.22, .92, 1.62), .30), ((.56, .72, 2.35), (.52, .66, 1.52), .28)):
    B.add('Bib', lock(a, b, (a[0] * .8, 1, .1), w, .10, .06, .5), CREAM, ['Chest', 'Hips'], a[0] > 0)
for a, b, w, c in (((0, -.20, 3.75), (0, -1.02, 2.45), .50, GOLD_), ((.48, -.12, 3.62), (.66, -.90, 2.42), .42, TAN), ((0, -.60, 2.75), (0, -1.35, 1.55), .44, BARK), ((.34, -.52, 2.75), (.46, -1.28, 1.62), .34, GOLD_)):
    B.add('Mantle', lock(a, b, (a[0], -1, .8), w, .10, .07, .5), c, ['Chest', 'Hips'], a[0] > 0)
for a, b, w, c in (((0, -.38, 4.42), (0, -.72, 3.30), .40, TAN), ((.46, -.22, 4.30), (.58, -.52, 3.22), .38, TAN), ((.80, .10, 4.1), (.92, -.22, 3.05), .34, TAN)):
    B.add('Nape', lock(a, b, (a[0], -1, .5), w, .10, .08, .55), c, ['Head', 'Chest'], a[0] > 0)
# tail
for a, b, w, c, bn, m in (((0, -.62, 1.52), (0, -2.55, .16), .36, GOLD_, 'Tail', False), ((.14, -.66, 1.46), (.34, -2.38, .22), .32, BARK, 'TailFan*', True), ((.26, -.66, 1.38), (.62, -2.12, .32), .30, GOLD_, 'TailFan*', True)):
    B.add('Tail', lock(a, b, (0, -.5, 1), w, .07, .02, .62), c, [bn], m)

# ------------------------------------------------------------------ head
B.add('Skull', loft([(0, .16, 3.02, .86, .92), (0, .24, 3.42, .97, .92), (0, .34, 3.90, 1.0, .88), (0, .36, 4.35, .84, .74), (0, .34, 4.68, .48, .44)], 10, .02, 5, cap=(.05, .07), mirror_sym=True), TAN, ['Head'], boost=1.3)
E = Eye(A(.44, 1.245, 4.06), (.90, -.42, .16), (.42, .90, .02), .235, .16, .17, .10, .80)
D = dict(T=(0, 1.22, 4.42), M=(0, 1.42, 4.06), Bm=(0, 1.40, 3.62), Z=(0, 1.10, 3.24),
         r1=(.40, 1.10, 4.70), r2=(.78, .88, 4.56), r3=(.98, .68, 4.12), r4=(.86, .80, 3.62), r5=(.46, 1.02, 3.30),
         i=tuple(E.p(-.27, -.06, -.02)), t=tuple(E.p(.02, .23, -.02)), o=tuple(E.p(.29, .06, -.02)), b=tuple(E.p(.0, -.23, -.02)),
         c1=(.40, .3, 4.6), c2=(.7, .3, 4.45), c3=(.8, .3, 4.1), c4=(.7, .3, 3.6), c5=(.4, .3, 3.35), cT=(0, .3, 4.4), cZ=(0, .3, 3.3))
B.add('Face', cage(D, 'T M i|T i t|T t r1|r1 t r2|t o r2|o r3 r2|o r4 r3|o b r4|b r5 r4|b Bm r5|i Bm b|M Bm i|Bm Z r5|i b o t|'
                      'T r1 c1 cT|r1 r2 c2 c1|r2 r3 c3 c2|r3 r4 c4 c3|r4 r5 c5 c4|r5 Z cZ c5|cT c1 c2 c3 c4 c5 cZ'), FACE, ['Head'], boost=2.)
E.add(B, lash=.055, tail=.10, slide=.25, dome=.045, boost=4.)
B.add('Beak', hull([(x, y, z) for x, y, z in ((0, 1.36, 4.02), (-.11, 1.36, 3.86), (.11, 1.36, 3.86), (0, 1.62, 3.80), (-.08, 1.40, 3.58), (.08, 1.40, 3.58), (0, 1.60, 3.42), (0, 1.3, 3.55))]), BEAK, ['Head'], boost=2.)
for a, b, w, n, c, bn in (((.02, 1.16, 4.50), (.92, .84, 4.98), .20, (.1, .8, .6), GOLD_, 'Head'), ((.36, .80, 4.52), (1.26, .52, 5.52), .26, (.2, 1, -.2), GOLD_, 'Tuft*'), ((.50, .62, 4.52), (1.16, .22, 5.10), .20, (.4, 1, -.2), GOLD_, 'Tuft*'), ((.66, .70, 4.52), (1.34, .40, 4.72), .17, (.3, .8, .4), GOLD_, 'Tuft*'),
                          ((.92, .66, 4.42), (1.10, .34, 3.30), .24, (1, .4, 0), GOLD_, 'Head'), ((.80, .78, 3.74), (.82, .52, 2.92), .24, (.8, .8, 0), GOLD_, 'Head'), ((.46, .96, 3.40), (.42, .92, 2.86), .24, (.3, 1, 0), CREAM, 'Head')):
    B.add('Plume', lock(a, b, n, w, .10, .10, .42), c, [bn], True, boost=1.3)


# ------------------------------------------------------------------ wings
def feather(base, d, n, L, w, th=.05, drop=.05):
    """a rounded plate with a ridge; d along it, n its outer side"""
    d, n = _fr(d, n)
    s = np.cross(d, n)
    prof = [(0, .45, .0), (.22, .85, .0), (.55, 1.0, -.01), (.80, .84, -.03), (.93, .46, -.05), (1, 0, -.06)]
    V, F = [], []
    for t, k, z in prof[:-1]:
        c = base + d * L * t + n * z * L * .5
        V += [c + s * w * k, c + n * th, c - s * w * k, c - n * th * .5]
    tip = len(V)
    V.append(base + d * L + n * prof[-1][2] * L * .5)
    m = len(prof) - 1
    for i in range(m):
        for k in range(4):
            a, b = i * 4 + k, i * 4 + (k + 1) % 4
            if i < m - 1:
                F += [(a, b, b + 4), (a, b + 4, a + 4)]
            else:
                F.append((a, b, tip))
    F += [(0, 2, 1), (0, 3, 2)]
    V, F = np.array(V), np.array(F)
    T = V[F]
    q = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    c = T.mean(1) - (base + d * np.clip((T.mean(1) - base) @ d, 0, L)[:, None])
    bad = (q * c).sum(1) < 0
    F[bad] = F[bad][:, ::-1]
    return V, F


for n, (p, b, a, sp, L, w, c) in FEATHERS.items():
    B.add(n, feather(b, fold(a), OUT, L, w), c, [n + '*'], True)
# coverts: three rows of scales over the arm
o = A(.10, 0, .02)
for bn, k, a, L, w, c, lift in (('WingB', .02, 62, 1.10, .32, TAN, .05), ('WingB', .34, 58, 1.22, .32, GOLD_, .05), ('WingB', .66, 54, 1.32, .31, TAN, .05), ('WingB', 1.0, 48, 1.42, .30, GOLD_, .04)):
    B.add('Covert', feather(E0 + fore * k + o * 1.0 + A(lift, .04, .10), fold(a), OUT, L, w, .07), c, [bn + '*'], True)
arm = E0 - S0
for k, a, L, w, c in ((.92, 60, .95, .34, GOLD_), (.55, 60, 1.0, .36, TAN), (.15, 62, 1.02, .38, GOLD_)):
    B.add('Covert', feather(S0 + arm * k + A(.20 - .02 * k, .10, .20), fold(a), OUT, L, w, .09), c, ['WingA*'], True)
B.add('Lead', loft([S0.tolist() + [.24, .22], (S0 + arm * .5 + A(.05, 0, .05)).tolist() + [.20, .18], E0.tolist() + [.15, .14]], 6, .02, 2, cap=(.15, .08)), GOLD_, ['WingA*'], True)
B.add('Lead', loft([E0.tolist() + [.13, .14], (E0 + fore * .5).tolist() + [.12, .13], W0.tolist() + [.10, .11]], 6, .02, 2, cap=(.08, .12)), GOLD_, ['WingB*'], True)

# ------------------------------------------------------------------ legs
B.add('Thigh', loft([(.36, .00, 1.72, .30, .34), (.40, .12, 1.36, .34, .38), (.40, .18, 1.02, .24, .27), (.38, .06, .74, .15, .16), (.36, -.08, .48, .12, .12), (.36, -.05, .20, .14, .14)], 7, .02, 4, cap=(.1, .05)), FUR, ['HThigh*', 'HShin*', 'HFoot*'], True, power=6)
for dx, dy, L in ((-.26, .95, .60), (.0, 1., .68), (.26, .95, .60)):
    d = nz(A(dx * 1.1, dy, 0))
    s = A(d[1], -d[0], 0)
    c = A(.36, .0, 0)
    B.add('Toe', hull([c + d * t * L + s * k + A(0, 0, z) for t, k, z in ((0, -.10, .02), (0, .10, .02), (0, -.09, .24), (0, .09, .24), (.62, -.085, .02), (.62, .085, .02), (.5, -.06, .19), (.5, .06, .19), (.86, 0, .02), (.80, 0, .13))]), PAW, ['HToe*'], True)
    B.add('Claw', hull([c + d * t * L + s * k + A(0, 0, z) for t, k, z in ((.78, -.04, .04), (.78, .04, .04), (.80, 0, .14), (1.16, 0, .01), (.98, 0, .10))]), BEAK, ['HToe*'], True)
B.add('Toe', hull([A(.36, 0, 0) + A(*p) for p in ((-.09, .0, .02), (.09, .0, .02), (-.08, 0, .2), (.08, 0, .2), (-.05, -.34, .02), (.05, -.34, .02), (0, -.46, .01), (0, -.30, .13))]), PAW, ['HFoot*'], True)

# ------------------------------------------------------------------ paint
RGOLD = ramp('a86a30 dfa048 f6cc7c')
RTAN = ramp('80543c b27e54 d6a678')
RBARK = ramp('4a3030 71493f 966a56')
RCREAM = ramp('a88672 dabaa4 f2dccb')
RFACE = ramp('bc9a88 ead2c0 fbeee2')
RBEAK = ramp('54302a 86523c b47a58')
RFOOT = ramp('8a6448 c0966c e2bd94')


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RCREAM[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    f = tag == FUR
    lay(f & (y < .1 - .2 * saw(z * 1.5)) & (z > 1.2), RTAN)
    lay(f & (z < 1.2 + .12 * saw(x * 5)), RCREAM * .55 + RFOOT * .45)
    s = tag == TAN
    lay(s, RTAN)
    lay(s & (z > 3.1) & (y > .25) & (x > .55), RGOLD)
    lay(tag == GOLD_, RGOLD)
    lay(tag == BARK, RBARK)
    # wing feathers darken to their roots, which lie under the coverts
    h = tag == FACE
    lay(h, RFACE)
    lay(h & (x < .085 * np.clip((z - 3.9) / .3, 0, 1)), RTAN)
    u, v, w = E.uv(P)
    near = h & (np.abs(w) < .20)
    lay(near & (((u) / .33)**2 + ((v - .1 * u) / .25)**2 < 1), RCREAM)
    lay(near & (((u - .01) / .262)**2 + ((v - .1 * u) / .188)**2 < 1), RBARK)
    lay(near & (np.abs(u + .22) < .10) & (v > .02) & (v < .26), RCREAM)
    E.paint(P, tag, out, fl, iris=('553429', '241514'), pupil=.50, hl=.12)
    lay(tag == LID, RCREAM)
    for tg, q in ((CREAM, RCREAM), (LASH, flat3('2a1a18')), (BEAK, RBEAK), (PAW, RFOOT)):
        lay(tag == tg, q)
    fl[tag == LASH] = 1
    return out, fl
