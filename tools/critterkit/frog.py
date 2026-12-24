"""Frog Warlock from the 2026-12-23 creature sheet: 4.6 studs to the bend of its hat."""
from parts import *
import parts

BONES = [
    ('Root', None, (0, -.35, .95), (0, -.35, 1.4)),
    ('Hips', 'Root', (0, -.45, .85), (0, -1.3, .7)),
    ('Chest', 'Root', (0, -.20, 1.05), (0, .45, 1.55)),
    ('Head', 'Chest', (0, .40, 1.85), (0, .45, 2.7)),
    ('Jaw', 'Head', (0, .10, 2.10), (0, 1.3, 1.95)),
    ('Throat', 'Jaw', (0, .70, 1.70), (0, .95, 1.60)),
    ('Tongue', 'Jaw', (0, .35, 2.08), (0, .6, 2.08)),
    ('TongueTip', 'Tongue', (0, 1.05, 2.08), (0, 1.3, 2.08)),
    ('Lid', 'Head', (0, .75, 2.70), (0, 1.0, 2.70)),
    ('Hat', 'Head', (0, .45, 3.0), (0, .48, 3.7)),
    ('HatMid', 'Hat', (-.10, .46, 3.85), (-.42, .18, 4.55)),
    ('HatTip', 'HatMid', (-.42, .18, 4.55), (-1.0, -.50, 3.98)),
    ('Cape', 'Chest', (0, -.45, 1.75), (0, -1.25, 1.25)),
    ('CapeEnd', 'Cape', (0, -1.25, 1.25), (0, -2.10, .40)),
    ('CapeS*', 'Chest', (.70, .30, 1.70), (1.25, .25, .70)),
    ('FArm*', 'Chest', (.62, .45, 1.28), (.86, .22, .76)),
    ('FLeg*', 'FArm*', (.86, .22, .76), (.68, .66, .25)),
    ('FFoot*', 'FLeg*', (.68, .66, .25), (.66, .82, .10)),
    ('FToe*', 'FFoot*', (.66, .82, .10), (.66, 1.15, .06)),
    ('HThigh*', 'Hips', (.68, -.95, .78), (1.16, -.28, 1.00)),
    ('HShin*', 'HThigh*', (1.16, -.28, 1.00), (1.08, -1.06, .28)),
    ('HFoot*', 'HShin*', (1.08, -1.06, .28), (1.20, -.62, .10)),
    ('HToe*', 'HFoot*', (1.20, -.62, .10), (1.28, -.22, .06)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()

# ------------------------------------------------------------------ head: two shells that meet at the mouth
HC = .55
B.add('Head', loft([(0, HC, 2.12, .99, 1.04), (0, HC, 2.33, .98, 1.02), (0, .47, 2.58, .84, .84), (0, .38, 2.84, .68, .68), (0, .36, 3.10, .52, .52)], 12, .015, 3, cap=(.0, .05), mirror_sym=True), HEAD, ['Head'], boost=1.8)
B.add('Jaw', loft([(0, .42, 1.34, .24, .24), (0, .46, 1.54, .52, .52), (0, .52, 1.82, .84, .83), (0, HC, 2.03, .96, 1.0), (0, HC, 2.145, .975, 1.02)], 12, .015, 5, cap=(.04, .0), mirror_sym=True), CREAM, ['Jaw'], boost=1.5)
B.add('Neck', loft([(0, .10, 1.35, .62, .52), (0, .22, 1.70, .60, .50), (0, .30, 2.05, .66, .52)], 9, .02, 2), SKIN, ['Chest', 'Head'], power=3)
E = Eye((.90, .97, 2.69), (.66, -.75, .0), (.74, .66, .10), .275, .285, .265, .0, 1.)
B.add('Brow', loft([(.62, .66, 2.34, .30, .30), (.67, .72, 2.52, .39, .39), (.68, .73, 2.70, .40, .40), (.66, .71, 2.88, .33, .33), (.64, .69, 3.02, .20, .20)], 9, .015, 6, cap=(.03, .04)), HEAD, ['Head'], True, boost=1.5)
E.add(B, lash=.0, slide=.30, dome=.09, boost=3.6)
B.add('Throat', hull([(x * .42, .64 + y * .34, 1.70 + z * .28) for x, y, z in ((-1, 0, .2), (1, 0, .2), (0, 1, .1), (0, -1, 0), (0, 0, 1), (0, .1, -1), (-.7, .7, -.2), (.7, .7, -.2), (-.6, .55, .6), (.6, .55, .6), (.6, -.4, -.6), (-.6, -.4, -.6), (.55, .45, -.75), (-.55, .45, -.75))]), CREAM, ['Throat'])
B.add('Tongue', hull([(x * .16, y, 2.08 + z * .05) for x in (-1, 1) for y in (.35, .50) for z in (-1, 1)]), TONGUE, ['Tongue'])
tv = [(x * .13, y, 2.08 + z * .045) for y in (.45, 1.0) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
B.add('TongueStrap', hull(tv), TONGUE, ['Tongue', 'TongueTip'], power=40)
B.add('TongueTip', hull([(x * .24, 1.05 + y * .24, 2.08 + z * .08) for x, y, z in ((-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, -1, 0), (-.7, .7, 0), (.7, .7, 0), (.7, -.7, 0), (-.7, -.7, 0), (-.5, .3, 1), (.5, .3, 1), (0, -.5, 1), (-.5, .3, -1), (.5, .3, -1), (0, -.5, -1))]), TONGUE, ['TongueTip'])

# ------------------------------------------------------------------ body and legs
B.add('Torso', loft([(0, -1.62, .60, .42, .30), (0, -1.25, .70, .86, .54), (0, -.65, .84, 1.00, .68), (0, -.05, 1.02, .95, .76), (0, .38, 1.28, .80, .68), (0, .50, 1.62, .62, .55)], 11, .02, 4, cap=(.08, .02), mirror_sym=True), SKIN, ['Hips', 'Chest'], power=4)
B.add('Arm', loft([(.54, .40, 1.38, .20, .25), (.70, .36, 1.14, .23, .26), (.84, .24, .78, .20, .21), (.80, .36, .56, .165, .175), (.70, .60, .32, .13, .14), (.665, .75, .15, .13, .12), (.66, .78, .07, .12, .11)], 7, .02, 7, cap=(.08, .03)), SKIN, ['FArm*', 'FLeg*', 'FFoot*'], True, power=6)
B.add('Thigh', loft([(.62, -1.05, .74, .30, .34), (.82, -.80, .82, .32, .38), (1.02, -.48, .93, .27, .33), (1.16, -.24, 1.00, .19, .21)], 8, .02, 9, cap=(.10, .08)), SKIN, ['HThigh*', 'Hips'], True, power=7)
B.add('Shin', loft([(1.17, -.26, .98, .19, .20), (1.15, -.55, .74, .20, .21), (1.10, -.92, .42, .14, .15), (1.08, -1.08, .24, .12, .13)], 7, .02, 11, cap=(.05, .05)), SKIN, ['HShin*'], True)
B.add('Foot', hull([(x, y, z) for x, y, z in ((.96, -1.14, .02), (1.18, -1.16, .02), (.98, -1.10, .26), (1.18, -1.12, .26), (1.02, -.55, .02), (1.40, -.60, .02), (1.08, -.60, .15), (1.32, -.63, .15))]), PAW, ['HFoot*'], True)


def toes(c, bone, dirs, w=.085, back=.06):
    for dx, dy in dirs:
        L = math.hypot(dx, dy)
        s = A(dy, -dx, 0) / L * w
        c0, t = A(*c, 0) - A(dx, dy, 0) / L * back, A(*c, 0) + A(dx, dy, 0)
        m = A(*c, 0) + A(dx, dy, 0) * .72
        B.add('Toe', hull([c0 + s * .8 + A(0, 0, .02), c0 - s * .8 + A(0, 0, .02), c0 + A(0, 0, .17), m + s * 1.25 + A(0, 0, .02), m - s * 1.25 + A(0, 0, .02), m + A(0, 0, .12), t + s * .5 + A(0, 0, .02), t - s * .5 + A(0, 0, .02), t + A(0, 0, .06), m + s * .8 + A(0, 0, .10), m - s * .8 + A(0, 0, .10)]), PAW, [bone], True)


toes((.66, .80), 'FToe*', ((-.22, .30), (.0, .42), (.24, .32)))
toes((1.20, -.62), 'HToe*', ((-.10, .44), (.14, .50), (.38, .36)), .095)
B.add('Hand', hull([(.66 + x, .76 + y, z) for x, y, z in ((-.14, -.14, .02), (.14, -.14, .02), (-.17, .10, .02), (.17, .10, .02), (-.10, -.12, .20), (.10, -.12, .20), (-.12, .08, .16), (.12, .08, .16))]), PAW, ['FFoot*'], True)

# ------------------------------------------------------------------ cape: columns from the clasp round to the middle of the back
COL = [((.16, .98, 1.54), (.50, 1.08, 1.24), (.70, 1.00, .88)),
       ((.58, .82, 1.72), (1.08, .80, 1.32), (1.30, .66, .64)),
       ((.80, .30, 1.88), (1.22, .14, 1.48), (1.34, .02, 1.02)),
       ((.66, -.14, 1.98), (1.12, -.46, 1.44), (1.46, -.62, 1.16)),
       ((.38, -.40, 2.02), (.80, -1.10, 1.40), (1.12, -1.50, .92)),
       ((0, -.48, 2.02), (0, -1.36, 1.34), (0, -2.12, .40))]
full = [[A(*p) * A(-1, 1, 1) for p in c] for c in COL[:-1]] + [[A(*p) for p in c] for c in COL[::-1]]
full = [[A(-c[0][0], *c[0][1:]) * A(-1, 1, 1) if False else c[0], c[1], c[2]] for c in full]


def cape():
    n = len(full)
    hem = []
    rows = []
    for c in full:
        a, b, h = c
        k = 1 - .15 / np.linalg.norm(h - b)
        rows.append([a, b, b + (h - b) * k, h])
    P = np.array(rows)                                    # column, row, xyz
    ctr = A(0, -.3, 1.0)
    N = np.zeros_like(P)
    for i in range(n):
        for j in range(4):
            u = P[min(i + 1, n - 1), j] - P[max(i - 1, 0), j]
            v = P[i, min(j + 1, 3)] - P[i, max(j - 1, 0)]
            q = nz(np.cross(u, v))
            N[i, j] = q * np.sign(q @ (P[i, j] - ctr) + 1e-9)
    V = np.concatenate([P.reshape(-1, 3), (P - N * .055).reshape(-1, 3)])
    m = n * 4
    top, trim = [], []
    ix = lambda i, j, s=0: i * 4 + j + s * m

    def quad(l, a, b, c, d, want):
        f = [(a, b, c), (a, c, d)]
        for t in f:
            g = np.cross(V[t[1]] - V[t[0]], V[t[2]] - V[t[0]])
            l.append(t if g @ want > 0 else t[::-1])
    for i in range(n - 1):
        for j in range(3):
            l = trim if j == 2 else top
            w = N[i, j] + N[i + 1, j + 1]
            quad(l, ix(i, j), ix(i + 1, j), ix(i + 1, j + 1), ix(i, j + 1), w)
            quad(l, ix(i, j, 1), ix(i + 1, j, 1), ix(i + 1, j + 1, 1), ix(i, j + 1, 1), -w)
        quad(trim, ix(i, 3), ix(i + 1, 3), ix(i + 1, 3, 1), ix(i, 3, 1), P[i, 3] - P[i, 1])
        quad(top, ix(i, 0), ix(i + 1, 0), ix(i + 1, 0, 1), ix(i, 0, 1), P[i, 0] - P[i, 1])
    for i, o in ((0, 1), (n - 1, n - 2)):
        for j in range(3):
            quad(top if j < 2 else trim, ix(i, j), ix(i, j + 1), ix(i, j + 1, 1), ix(i, j, 1), P[i, j] - P[o, j])
    return V, top, trim


V, top, trim = cape()
CB = ['Chest', 'Cape', 'CapeEnd', 'CapeSR', 'CapeSL']


def sub(V, F):
    F = np.array(F)
    u, i = np.unique(F, return_inverse=True)
    return V[u], i.reshape(F.shape)


B.add('Cape', sub(V, top), CLOTH, CB, power=4, boost=1.1)
B.add('Trim', sub(V, trim), TRIM, CB, power=4, boost=1.2)
# rolled hood round the neck: closed ring, each stop has centre, how far it sticks out, how tall it is
ST = [((.0, .96, 1.50), .10, .10), ((.36, .86, 1.60), .14, .13), ((.70, .50, 1.80), .18, .17), ((.78, .05, 1.98), .20, .20), ((.55, -.32, 2.08), .24, .22), ((0, -.50, 1.98), .30, .30)]
ring = [(A(*c), o, t) for c, o, t in ST] + [(A(*c) * A(-1, 1, 1), o, t) for c, o, t in ST[-2:0:-1]]
V, F = [], []
for c, o, t in ring:
    d = nz(A(c[0], c[1] - .2, 0))
    V += [c + d * o - A(0, 0, t * .55), c + d * o * .75 + A(0, 0, t * .55), c + A(0, 0, t), c - d * .12 + A(0, 0, t * .2), c - A(0, 0, t)]
for i in range(len(ring)):
    a, b = i * 5, (i + 1) % len(ring) * 5
    for k in range(5):
        q = (k + 1) % 5
        F += [(a + k, b + k, b + q), (a + k, b + q, a + q)]
V, F = np.array(V), np.array(F)
mid = V.reshape(-1, 5, 3).mean(1)
for i, f in enumerate(F):
    g = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])
    r = i // 10
    if g @ (V[f].mean(0) - (mid[r] + mid[(r + 1) % len(ring)]) / 2) < 0:
        F[i] = f[::-1]
B.add('Collar', (V, F), CLOTH, ['Chest'], boost=1.2)
B.add('Brooch', hull([(0, 1.06, 1.62), (0, 1.02, 1.06), (.17, 1.03, 1.38), (-.17, 1.03, 1.38), (0, 1.20, 1.38), (0, .94, 1.38), (.09, 1.12, 1.46), (-.09, 1.12, 1.46)]), GOLD, ['Chest'], boost=2)

# ------------------------------------------------------------------ hat
CR = [(x, y, 3.14 + (z - 3.02) * .955, a, b) for x, y, z, a, b in [(0, .50, 3.02, .74, .68), (-.01, .50, 3.24, .67, .62), (-.05, .49, 3.62, .52, .49), (-.12, .45, 3.98, .38, .37), (-.26, .35, 4.32, .26, .26), (-.44, .17, 4.52, .19, .19), (-.72, -.10, 4.36, .15, .15), (-.95, -.38, 4.08, .10, .10), (-1.04, -.55, 4.06, .04, .04)]]
B.add('Crown', loft(CR, 9, .03, 8, cap=(.0, .02)), HAT, ['Hat', 'HatMid', 'HatTip'], power=5, boost=1.3)
n = 14
V, F = [], []
wob = [0, .06, -.02, -.10, -.05, .04, .08, .0, -.08, -.03, .05, .02, -.06, -.02]
for i in range(n):
    a = 2 * math.pi * i / n
    c, s = math.cos(a), math.sin(a)
    R = 1 + .05 * math.cos(3 * a)
    z = 3.10 + .08 * c * c - (.02 if s > 0 else .16) * s * s + wob[i] * .5
    V += [(c * .55, .5 + s * .52, 3.29), (c * 1.02, .52 + s * .92, 3.21), (c * 1.64 * R, .55 + s * 1.36 * R, z), (c * 1.60 * R, .55 + s * 1.32 * R, z - .06), (c * .50, .5 + s * .48, 3.12)]
for i in range(n):
    a, b = i * 5, (i + 1) % n * 5
    for k in range(5):
        q = (k + 1) % 5
        F += [(a + k, b + k, b + q), (a + k, b + q, a + q)]
V, F = np.array(V, float), np.array(F)
mid = V.reshape(-1, 5, 3).mean(1)
for i, f in enumerate(F):
    g = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])
    r = i // 10
    if g @ (V[f].mean(0) - (mid[r] + mid[(r + 1) % n]) / 2) < 0:
        F[i] = f[::-1]
B.add('Brim', (V, F), HAT, ['Hat'], boost=1.1)
# the moon on its front, turned a little to its left
q = nz(A(-.42, .86, .30))
r_ = nz(np.cross(A(0, 0, 1), q))                         # to the creature's left as seen from the front
u_ = np.cross(q, r_)
mc = A(-.05, .49, 3.66) + q * .50
arc = [(math.cos(a) * .31, math.sin(a) * .31) for a in np.linspace(math.radians(72), math.radians(318), 9)]
inn = [(.15 + math.cos(a) * .185, .055 + math.sin(a) * .185) for a in np.linspace(math.radians(92), math.radians(298), 9)]
V, F = [], []
for (a, b), (c, d) in zip(arc, inn):
    m = ((a + c) / 2, (b + d) / 2)
    V += [mc + r_ * a + u_ * b, mc + r_ * c + u_ * d, mc + r_ * m[0] + u_ * m[1] + q * .075, mc + r_ * m[0] + u_ * m[1] - q * .10]
for i in range(8):
    a, b = i * 4, i * 4 + 4
    F += [(a, b, b + 2), (a, b + 2, a + 2), (a + 2, b + 2, b + 1), (a + 2, b + 1, a + 1), (a + 1, b + 1, b + 3), (a + 1, b + 3, a + 3), (a + 3, b + 3, b), (a + 3, b, a)]
F += [(0, 2, 1), (0, 1, 3), (32, 33, 34), (32, 35, 33)]
V, F = np.array(V), np.array(F)
for i, f in enumerate(F):
    g = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])
    k = min(i // 8, 7) * 4
    if g @ (V[f].mean(0) - V[k:k + 8].mean(0)) < 0:
        F[i] = f[::-1]
B.add('Moon', (V, F), GOLD, ['Hat'], boost=2)

# ------------------------------------------------------------------ paint
RS = ramp('566a30 829a46 a9bd6a')
RDARK = ramp('3c4a28 5c6f38 7d9150')
RLIGHT = ramp('74854a a0b064 c4d08e')
RBELLY = ramp('6e6358 9a8b7a c0b19c')
RCREAM = ramp('a28e7c d4c0a6 f0e2cb')
RMOUTH = ramp('5a2430 7e3644 a04c58')
RTONGUE = ramp('b0505c dc7a80 f0a0a0')
RHAT = ramp('3e2760 63409a 8a63bc')
RIN = ramp('2a1a44 402a66 583c84')
RBAND = ramp('38264c 54406e 6e5888')
RCLOTH = ramp('452b68 6c479e 926cc0')
RGOLD = ramp('b0743a e2a85c fbd694')
RTRIM = ramp('a46a3a d49a5c ecbf88')


def colour(P, N, tag):
    n = len(P)
    out = np.repeat(RS[None], n, 0)
    fl = np.zeros(n)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]

    def lay(m, c):
        out[m] = c
    s = tag == SKIN
    lay(s & (N[:, 2] > .55), RS)
    lay(s & (y < -.2) & (N[:, 2] > .2) & (x < .75) & (z > .7), RDARK)
    lay(s & (x < .60 - .10 * saw(z * 1.7)) & ((N[:, 2] < -.05) | (N[:, 1] > .55)) & (z < 1.75), RBELLY)
    lay(s & (N[:, 2] < -.45) & (x < .85), RBELLY)
    lay(s & (z < .62) & (x > .55) & (N[:, 2] > -.4), RLIGHT)
    h = tag == HEAD
    lay(h & (z > 2.42 + .10 * saw(x * 2.2)) & (x < .42) & (y > .4), RDARK)
    lay(h & (y < .15), RDARK)
    lay(h & (z < 2.30 - .06 * saw(x * 2.7 + y)) & (y > .1), RLIGHT)
    lay(h & (N[:, 2] < -.9) & (z < 2.2), RMOUTH)
    # lip line, a slight smile at the corners
    lip = h & (z < 2.158) & (N[:, 2] > -.9)
    lay(lip, flat3('3a2c22'))
    fl[lip] = 1
    ns = h & (np.hypot(x - .17, (z - 2.40) * 1.5) < .038) & (y > 1.2)
    lay(ns, flat3('35401f'))
    fl[ns] = 1
    c = tag == CREAM
    lay(c, RCREAM)
    lay(c & (z < 1.80), RBELLY * .45 + RCREAM * .55)
    lay(c & (N[:, 2] > .9) & (z > 2.0), RMOUTH)
    lay(c & (y < .22), RS)
    E.paint(P, tag, out, fl, iris=('ffc865', 'ea9a3a'), pupil=.56, white='6a3c1c', hl=.17)
    lay(tag == LID, RS)
    lay(tag == PAW, RLIGHT)
    lay(tag == TONGUE, RTONGUE)
    t = tag == HAT
    lay(t, RHAT)
    lay(t & (N[:, 2] < -.3) & (z < 3.32), RIN)
    lay(t & (z > 3.23) & (z < 3.43) & (np.hypot(x, y - .5) < .80) & (N[:, 2] < .75), RBAND)
    k = tag == CLOTH
    lay(k, RCLOTH)
    inside = k & (((P[:, 0] * N[:, 0] + (y + .3) * N[:, 1] + (z - 1.0) * N[:, 2])) < 0)
    lay(inside, RIN)
    lay(tag == TRIM, RTRIM)
    lay(tag == GOLD, RGOLD)
    return out, fl
