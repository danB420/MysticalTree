"""Hub props, second half: Elder Rowan, the root bridge, arches, lanterns, plot pieces, cascade, golden apple tree."""
from hubprops_core import *
from hubprops import box, cyl, light, petal
def surf(y): return 2.6 * (1 - (np.asarray(y) / 33.) ** 2)

def ElderRowan():
    """an old treefolk druid: bark face, moss beard, a cloak of leaves, a living staff. Head, arms and body are separate"""
    b = B(51)
    def limb_(P, sides, mat, tone=0., **k): b.tube(pk.spline(P, 4), sides, mat, tone, **k)
    b.layer = 'Body'
    ring = lambda z, w, d, y=0., n=12: [A(math.cos(t) * w, y + math.sin(t) * d, z) for t in np.arange(n) * 2 * math.pi / n + .26]
    b.rings([np.array(q) for q in [ring(.05, 1.42, 1.30, -.05), ring(1.0, 1.22, 1.10), ring(2.3, .98, .86), ring(3.4, .92, .74), ring(4.15, .98, .66), ring(4.55, .62, .46), ring(4.75, .40, .36, .05)]], 'robeb', lambda i: [-.22, -.08, .0, .08, .14, .1, .1][i])
    for i, (z, w, d, sz, n) in enumerate(((.95, 1.40, 1.30, 1.25, 11), (1.65, 1.26, 1.14, 1.2, 10), (2.35, 1.12, 1.0, 1.15, 10), (3.05, 1.05, .90, 1.1, 9), (3.7, 1.08, .82, 1.05, 9), (4.3, .98, .68, 1.0, 9))):      # cloak: rows of leaves, open in front
        for j in range(n):
            t = math.radians(lerp(128, 412, j / (n - 1)) + (9 if i % 2 else 0)); o = A(math.cos(t), math.sin(t), 0); b.leaf(A(o[0] * w, o[1] * d, z + .32), -Z * 1. + o * .34, o + Z * .3, sz * b.rng.uniform(.95, 1.15), ('robe', 'sepal', 'robe')[(i + j) % 3], w=.40, tone=-.10 + .05 * i, fold=.18, droop=.1)
    limb_([(-.62, .74, 2.55, .09), (0, .92, 2.38, .10), (.62, .74, 2.55, .09)], 5, 'wood'); b.gem((0, 1.0, 2.38), Y, .16, .1, .12, 'gold', 6)           # belt of root
    b.leaf((.35, .95, 2.35), -Z + X * .15, Y, .8, 'sepal'); b.leaf((-.1, 1.0, 2.3), -Z - X * .1, Y, .65, 'leafy')
    for a in (60, 90, 122, 20, 160): p = pol(1.15, a); limb_([(p[0], p[1], .35, .22), (*pol(1.6, a, .16)[:2], .17, .19), (*pol(2.0, a + 8, 0)[:2], .02, .07)], 5, 'wood')
    for i in range(9): t = math.radians(100 + i * 40); o = A(math.cos(t) * 1.0, math.sin(t) * .72, 0); b.leaf(o + Z * 4.50, o * .8 - Z * .25, Z + o * .3, .72, 'moss', w=.45, tone=.05)
    # head, corner by corner
    b.layer = 'Head'; k = 1.12; at = A(0, .12, 4.72)
    L = [(-.05, [(0, .50), (.22, .46), (.36, .25), (.38, 0), (.30, -.30), (0, -.42)]), (.28, [(0, .66), (.28, .58), (.50, .34), (.54, 0), (.42, -.42), (0, -.58)]), (.58, [(0, .68), (.34, .66), (.62, .38), (.62, 0), (.48, -.48), (0, -.66)]),
         (.84, [(0, .60), (.28, .50), (.56, .34), (.62, -.02), (.50, -.50), (0, -.70)]), (1.04, [(0, .72), (.34, .67), (.60, .40), (.62, -.02), (.50, -.50), (0, -.70)]), (1.30, [(0, .62), (.30, .56), (.50, .34), (.54, -.02), (.42, -.44), (0, -.62)]), (1.50, [(0, .30), (.18, .26), (.28, .14), (.28, -.04), (.20, -.24), (0, -.32)])]
    R = []
    for z, q in L: q = [A(x, y, z) for x, y in q]; q = q + [v * A(-1, 1, 1) for v in q[-2:0:-1]]; R.append([v * k + at for v in q][::-1])
    b.rings([np.array(q) for q in R], 'skin', lambda i: [-.12, -.02, .10, -.06, .14, .10, .12][i], grain=(0, 0, 1))
    h = lambda *p: A(*p) * k + at
    b.hull([h(0, .72, 1.0), h(.09, .70, .92), h(-.09, .70, .92), h(.17, .80, .52), h(-.17, .80, .52), h(0, 1.02, .58), h(0, .84, .42), h(.09, .98, .62), h(-.09, .98, .62), h(0, .5, .7)], 'skin', .12, hl=.05)
    for s in (1, -1):
        n = unit(A(s * .34, 1, .02)); u = unit(np.cross(n, Z)) ; c = h(s * .285, .585, .815)
        el = lambda r, q, d, m=8, up=0.: [c + n * d + u * math.cos(t) * r + Z * (math.sin(t) * q + up) for t in np.arange(m) * 2 * math.pi / m]
        for poly_, m, t in ((el(.215, .165, .035), 'skin', -.30), (el(.185, .135, .050), 'white', .1), (el(.108, .125, .062), 'bronze', .12), (el(.060, .075, .072, 6), 'eye', -.1)):
            q = poly_; nn = np.cross(q[1] - q[0], q[2] - q[0]); b.face(q if nn.dot(n) > 0 else q[::-1], m, t, Z, 0)
        lid = [c + n * .078 + u * math.cos(t) * .205 + Z * math.sin(t) * .160 for t in np.linspace(.22, math.pi - .22, 6)] + [c + n * .082 - u * .08 + Z * .062, c + n * .082 + u * .08 + Z * .062]; nn = np.cross(lid[1] - lid[0], lid[2] - lid[0]); b.face(lid if nn.dot(n) > 0 else lid[::-1], 'skin', .02, Z, 0)
        g = [c + n * .080 + u * (.035 + x) + Z * (.02 + z) for x, z in ((0, .028), (.028, 0), (0, -.028), (-.028, 0))]; nn = np.cross(g[1] - g[0], g[2] - g[0]); b.face(g if nn.dot(n) > 0 else g[::-1], 'white', .4, Z, 0)
        b.hull([h(s * x, y, z) for x, y, z in ((.06, .70, .98), (.10, .60, .93), (.50, .52, .97), (.52, .42, .90), (.08, .60, 1.08), (.46, .48, 1.08), (.28, .72, 1.03), (.28, .62, .945))], 'skin', .08, hl=.05)      # heavy, kind brow
        for q in range(4): b.leaf(h(s * (.10 + .12 * q), .72 - .05 * q, 1.03 + .02 * (q == 1)), A(s * 1., .25, .10 - .22 * q * .5), Y + Z * .4, .42, 'beard', w=.30, tone=.05)
        b.hull([h(s * x, y, z) for x, y, z in ((.24, .62, .60), (.50, .50, .62), (.40, .64, .52), (.40, .60, .68), (.54, .34, .50), (.30, .56, .44))], 'skin', .16, hl=.05)                                       # cheek
        b.leaf(h(s * .60, -.02, .70), A(s * 1., -.35, .30), A(0, 1, .2), .70, 'sepal', w=.26); b.leaf(h(s * .60, -.02, .62), A(s * 1., -.3, -.15), A(0, 1, .2), .48, 'leafy', w=.26)                                 # leaf ears
        for q in range(3): b.leaf(h(s * (.04 + .05 * q), .86 - .06 * q, .43), A(s * (1.0 - .2 * q), .15, -.55 - .4 * q), Y + Z * .2, .66, 'beard', w=.26, tone=.10)                                                 # moustache
        limb_([h(s * .30, -.05, 1.34).tolist() + [.13], h(s * .52, -.12, 1.78).tolist() + [.10], h(s * .86, -.10, 2.05).tolist() + [.075], h(s * .98, .04, 2.42).tolist() + [.03]], 5, 'wood')                                 # young branches
        limb_([h(s * .54, -.12, 1.80).tolist() + [.08], h(s * .46, .10, 2.12).tolist() + [.055], h(s * .56, .20, 2.42).tolist() + [.02]], 4, 'wood'); limb_([h(s * .84, -.1, 2.03).tolist() + [.06], h(s * 1.18, -.2, 2.14).tolist() + [.02]], 4, 'wood')
        for p in ((.98, .04, 2.42), (.56, .20, 2.42), (1.18, -.2, 2.14), (.72, -.1, 1.98)): [b.leaf(h(s * p[0], p[1], p[2]), A(math.cos(t + p[0] * 5), math.sin(t + p[0] * 5), .55), Z, .36, ('leafy', 'sepal')[t % 2], w=.32, tone=.08) for t in (0, 2, 4)]
    for r_, (z, y, w, n, L_) in enumerate(((.02, .42, .40, 7, 1.25), (.16, .54, .46, 6, 1.2), (.28, .64, .36, 5, 1.05))):      # beard, three layers
        for j in range(n): x = lerp(-1, 1, j / (n - 1)); b.leaf(h(x * w, y - .34 * x * x, z), A(x * .30, .28, -1), Y + X * x * .7 + Z * .2, L_ * (1.12 - .35 * abs(x)), 'beard', w=.21, tone=-.12 + .10 * r_ + b.rng.uniform(-.05, .05))
    for i in range(22):                          # moss and leaves for hair
        t = math.radians(lerp(20, -200, (i % 11) / 10)) ; lo = i >= 11; o = A(math.cos(t), math.sin(t), 0); b.leaf(h(o[0] * (.50 if lo else .34), o[1] * (.58 if lo else .40), 1.02 if lo else 1.40), o * .45 - Z * (1. if lo else .5), o + Z * .4, 1.0 if lo else .82, ('moss', 'beard', 'moss')[i % 3], w=.32, tone=.0 if lo else .12)
    for i in range(6): t = i * 1.05; b.leaf(h(math.cos(t) * .12, math.sin(t) * .12, 1.50), A(math.cos(t), math.sin(t), .12), Z, .55, 'moss', w=.4, tone=.12)
    shroom(b, h(-.32, .16, 1.38), .28, .20, 'capr', n=6); shroom(b, h(-.18, .30, 1.38), .18, .13, 'capr', n=6)
    def arm(s, el, ha):
        sh = (s * .92, .05, 4.12); limb_([(*sh, .36), (*((A(*sh) + A(*el)) / 2), .34), (*el, .33), (*((A(*el) + A(*ha) * 2) / 3), .42)], 7, 'robe', lambda i: -.05); limb_([(*el, .15), (*ha, .15)], 6, 'skin')
        d = unit(A(*ha) - A(*el)); b.hull([A(*ha) + v for v in b.rng.normal(size=(14, 3)) * .11 + d * .10], 'skin', .08)
        for i in range(5): t = i * 1.2; b.leaf(A(*sh) + A(s * .05, 0, .28), A(s * .7 + math.cos(t) * .5, math.sin(t) * .7, -.35), Z + X * s * .5, .80, ('sepal', 'robe')[i % 2], w=.42, tone=.04)
        return d
    b.layer = 'ArmR'; H = (1.42, 1.02, 3.05); arm(1, (1.42, .18, 3.05), H)
    for i in range(4): a = -.5 + i * .33; b.tube([(H[0] - .16, H[1] + .10, H[2] + a * .4, .055), (H[0] + .02, H[1] + .28, H[2] + a * .4, .055), (H[0] + .2, H[1] + .14, H[2] + a * .4, .04)], 4, 'skin', .05)
    sx, sy = H[0] + .03, H[1] + .12
    limb_([(sx + .05, sy, .02, .10), (sx - .05, sy, 1.8, .115), (sx, sy, 3.1, .11), (sx + .06, sy, 4.7, .125), (sx - .05, sy, 6.0, .13), (sx - .42, sy, 6.8, .12), (sx - .10, sy, 7.5, .10), (sx + .42, sy, 7.35, .085), (sx + .50, sy, 6.85, .06), (sx + .22, sy, 6.62, .03)], 6, 'wood', jag=.10)
    limb_([(sx + .02, sy, 5.3, .07), (sx + .35, sy + .05, 5.75, .05), (sx + .42, sy, 6.15, .02)], 4, 'wood')
    for z, t in ((5.2, 0), (5.5, 2.3), (5.9, 4.2), (6.6, 1.2), (7.5, 3)): b.leaf((sx - .1, sy, z), A(math.cos(t), math.sin(t), .35), Z, .50, ('leafy', 'sepal')[int(t) % 2], w=.32)
    b.layer = 'glow'; b.gem((sx + .02, sy, 6.98), Z, .20, .26, .32, 'teal', 6)
    b.layer = 'ArmL'; G = (-1.30, 1.05, 3.12); arm(-1, (-1.42, .22, 2.95), G)
    for i in range(4): a = (i - 1.5) * .11; b.tube([(G[0] + a, G[1] + .10, G[2] - .05, .05), (G[0] + a * 1.3, G[1] + .32, G[2] - .02, .05), (G[0] + a * 1.4, G[1] + .48, G[2] + .10, .03)], 4, 'skin', .05)
    b.tube([(G[0], G[1] + .16, G[2], .035), (G[0] + .04, G[1] + .18, G[2] + .32, .025)], 4, 'leafy'); [b.leaf((G[0] + .04, G[1] + .18, G[2] + .30), A(math.cos(t), math.sin(t), .6), Z, .32, 'leafy', tone=.15) for t in (0, 2.1, 4.2)]      # a seedling in the open hand
    r = done(b, 'ElderRowan', floor=0, aod=.6, jit=.05, sky=.10)
    return r, dict(col=[cyl((0, 0, 3), 1.7, 6)], lights=[light((sx, sy, 7.0), '8fe6dc', 9, .7)], spots=dict(Interact=(0, 5, 3)), joints=dict(Head=(0, .12, 4.62), ArmR=(.92, .05, 4.12), ArmL=(-.92, .05, 4.12)), parent=dict(ElderRowan_Glow='ElderRowan_ArmR', ElderRowan_Head='ElderRowan_Body', ElderRowan_ArmR='ElderRowan_Body', ElderRowan_ArmL='ElderRowan_Body'))

def RootBridge():
    """great roots that grew across the river side by side; runs along Y, walkable in the middle"""
    rng = np.random.default_rng(8); S = []; Ys = (-37, -31, -22, -11, 0, 11, 22, 31, 37)
    for i in range(10):
        x = -11.7 + i * 2.6; ph = i * 1.7; r = 1.95 + .25 * math.sin(i * 2.3); S.append([[x * (1 + .10 * abs(y / 37) ** 3) + .8 * math.sin(y * .09 + ph), y, float(surf(y)) - 1.75 - (1.6 if abs(y) > 36 else 0), r * (.6 if abs(y) > 36 else 1)] for y in Ys])
    for s in (-1, 1):                            # the outer roots stand higher and wind: a natural edge
        S.append([[s * (13.6 + .5 * math.sin(y * .16 + s) + 3.2 * (abs(y) / 38) ** 4), y, float(surf(y)) + .1 + .5 * math.sin(y * .13 + s * 2) - (4.0 if abs(y) > 36 else 0), 1.75 if abs(y) < 36 else .8] for y in (-38, -33, -25, -16, -8, 0, 8, 16, 25, 33, 38)])
        S.append([[s * (14.0 + 1.0 * math.cos(y * .20)), y, float(surf(y)) + 2.0 + 1.0 * math.sin(y * .20 + s) - (6 if abs(y) > 34 else 0), .85 if abs(y) < 34 else .4] for y in (-36, -29, -22, -15, -8, -1, 6, 13, 20, 28, 36)])
        S.append([[s * 13.8, -20, 1.2, 1.1], [s * 14.6, -14, 5.6, .95], [s * 14.2, -6, 7.2, .8], [s * 14.4, 2, 5.6, .9], [s * 13.8, 8, 2.4, 1.0]] if s > 0 else [[s * 13.8, 22, .8, 1.1], [s * 14.6, 16, 5.2, .95], [s * 14.2, 9, 7.0, .8], [s * 14.4, 2, 5.6, .9], [s * 13.8, -5, 2.6, 1.0]])
        for y, l in ((-13, 1), (4, -1), (17, 1)): S.append([[s * 9, y - 4 * l, -.2, 1.3], [s * 11.5, y, -3.2, 1.25], [s * 13.8, y + 3 * l, -7.5, 1.0], [s * 15, y + 4 * l, -11, .6]])       # feet into the river bed
        for y in (-29, 28): S.append([[s * 13, y, 1.2, 1.3], [s * 17, y * 1.05, .6, 1.0], [s * 21, y * 1.03, -1.4, .5]])
    deck = np.array([[x, y, float(surf(y)) - z] for y in np.linspace(-33, 33, 23) for x in (-12.4, 12.4) for z in (1.15, 2.6)]); F = [(0, 2, 3, 1), (88, 89, 91, 90)] + [q for i in range(22) for a in [i * 4] for q in ((a, a + 4, a + 6, a + 2), (a + 1, a + 3, a + 7, a + 5), (a, a + 1, a + 5, a + 4), (a + 2, a + 6, a + 7, a + 3))]
    def flat(co, no):
        s_ = surf(co[:, 1]); w = smooth(12.6, 11.2, np.abs(co[:, 0])) * smooth(-1.6, -1.0, co[:, 2] - s_) * (np.abs(co[:, 1]) < 35.5); co[:, 2] = lerp(co[:, 2], s_ + (co[:, 2] - s_) * .55, w); return co
    w = wood('RootBridge_Wood', S, 6600, voxel=.38, moss=.52, H=3, extra=[(deck, F)], post=flat, floor=-9, ao=5, lump=.08); bv = bvh_of(w); k = Kit(62); b = B(61)
    ivy(k, bv, (14, -16, 4), (0, 1, .2), 18, 1.5, seed=1); ivy(k, bv, (-14, 16, 4), (0, -1, .2), 18, 1.5, 'moss', seed=2)
    for i in range(16): s = (-1) ** i; y = -30 + i * 4; tuft(k, (s * 12.3, y, float(surf(y)) + .4), 5, 1.4)
    for s, y, L in ((1, -9, 4), (1, 1, 5), (-1, 12, 5), (-1, 3, 3.6), (1, 14, 3), (-1, -12, 4)): hang(k, (s * 15.3, y, 2.6), L, 'ivy', 1.4)
    for s, y in ((1, -32), (-1, -30), (1, 31), (-1, 33)): fern(k, (s * 17.5, y, 0), 7, 2.8)
    for p, h, r in (((12.4, -24, 1.4), 1.7, 1.0), ((12.9, -22.4, 1.6), 1.0, .6), ((-12.6, 25, 1.4), 1.8, 1.05), ((-12.3, 11, 2.6), 1.0, .6)): shroom(b, p, h, r, 'cap')
    for s, y, q in ((1, -34, 3.2), (-1, -34.5, 2.6), (1, 35, 2.4), (-1, 34, 3.4), (1, -30, 1.6)): rock(b, (s * 18.6, y, q * .3), (q * 1.3, q * 1.1, q))
    for s, y in ((1, -6), (-1, 9)): pod(b, (s * 13.6, y, 4.4), .7, 1.5, 'sepal', open_=-.1, glow='cream', n=4); b.tube([(s * 13.6, y, 5.8, .06), (s * 14.05, y, 7.0, .06)], 3, 'wood')
    col = []; E = np.linspace(-33, 33, 12)
    for y0, y1 in zip(E[:-1], E[1:]): z0, z1 = float(surf(y0)), float(surf(y1)); L = math.hypot(y1 - y0, z1 - z0); p = math.degrees(math.atan2(z1 - z0, y1 - y0)); q = math.radians(p); m = A(0, (y0 + y1) / 2, (z0 + z1) / 2) - A(0, -math.sin(q), math.cos(q)) * 1.0; col.append(box(m, (26, L + .15, 2), 0, p))
    for s in (-1, 1): col += [box((s * 13.9, y, float(surf(y)) + 1.4), (2.4, 11.2, 4.4)) for y in np.linspace(-27, 27, 6)]
    return [w] + done(b, 'RootBridge') + leaves(k, 'RootBridge'), dict(col=col, lights=[light((14, -6, 4), 'ffe2a8', 12, .7), light((-14, 9, 4), 'ffe2a8', 12, .7)], spots=dict())

def ArchRoot():
    S = []; path = [(-13.5, .6, -1.5, 2.4), (-12.4, .2, 3, 2.5), (-11, -.4, 8, 2.2), (-7.6, .2, 13.4, 1.9), (-1.6, .7, 16.4, 1.7), (4.4, .3, 15.4, 1.75), (8.6, -.5, 11.2, 1.9), (10.6, -.2, 5.4, 2.2), (12.6, .8, -1.5, 2.2)]
    for j in range(3): S.append([[x + r * .55 * math.cos(j * 2.094 + i * .8), y + r * .60 * math.sin(j * 2.094 + i * .8), z + (r * .4 * math.cos(j * 2.094 + i * .8 + 1) if z > 0 else 0), r * .68] for i, (x, y, z, r) in enumerate(path)])
    for x, y, a in ((-13, 0, 180), (-12.6, .5, 120), (-12, -.6, 250), (12, 0, 0), (11.6, .6, 65), (11.4, -.6, 300)): S.append([[x * .96, y, 3.8, 1.2], [x + 1.6 * math.cos(rad(a)), y + 1.6 * math.sin(rad(a)), 1.4, 1.1], [x + 4.4 * math.cos(rad(a + 8)), y + 4.4 * math.sin(rad(a + 8)), .2, .7], [x + 7 * math.cos(rad(a + 14)), y + 7 * math.sin(rad(a + 14)), -1.2, .3]])
    S.append([[4.4, .3, 16, 1.0], [6.6, .9, 19, .7], [6.0, 1.6, 21.6, .3]]); w = wood('ArchRoot_Wood', S, 2900, voxel=.28, moss=.95, H=14); bv = bvh_of(w); k = Kit(72); b = B(71)
    for x, z, L in ((-6.4, 13.2, 4.4), (-2.4, 14.8, 6), (1.6, 14.6, 3.4), (5.6, 13.4, 5)): hang(k, (x, .3, z), L, 'ivy', 1.4)
    ivy(k, bv, (-12, 2, 3), (0, 0, 1), 12, 1.3, 'moss', seed=1); lump(k, (6.4, 1.8, 21.2), 2.9, 1.5, 'hazel', .05, 16, 2.2); lump(k, (3.6, .6, 18.6), 2.0, 1.1, 'oak', .0, 11, 2.0); S and None
    for x in (-6, -2, 2.4, 5): h_ = bv.ray_cast(Vector((x, .3, 30)), Vector((0, 0, -1))); h_[0] and tuft(k, h_[0], 6, 1.5)
    for p in ((-15.5, 3, 0), (14.8, -2.6, 0)): fern(k, p, 7, 2.6)
    for p, h, r in (((-14.6, 2.6, 0), 2.0, 1.2), ((-15.6, 1.4, 0), 1.2, .7), ((13.4, 2.4, 0), 1.5, .9)): shroom(b, p, h, r, 'cap')
    rock(b, (15.8, 1.6, .6), (3.4, 2.6, 2.4)); rock(b, (-16.6, -2.4, .4), (2.6, 2.4, 1.8))
    return [w] + done(b, 'ArchRoot', floor=0) + leaves(k, 'ArchRoot'), dict(col=[box((-12.2, 0, 4), (5, 5, 9.6)), box((11.4, 0, 4), (4.6, 4.8, 9.6)), box((-8.6, 0, 12), (5, 4, 6), 0, 0), box((0, .5, 16.4), (15, 4, 3.4)), box((9, -.2, 11.6), (4.4, 4, 6))], lights=[], spots={})

def ArchStone():
    """weathered rock the river left standing"""
    b = B(81); rng = np.random.default_rng(12); k = Kit(82)
    Q = pk.spline([(-10.4, .4, -2, 3.4), (-9.4, 0, 3, 2.9), (-8.7, -.3, 7, 2.3), (-6.6, 0, 11, 2.0), (-2.4, .3, 13.6, 1.75), (2.4, .1, 13.8, 1.7), (6.4, -.3, 11.2, 2.1), (8.3, 0, 7, 2.4), (8.8, .3, 3, 3.0), (9.6, .3, -2, 3.6)], 2)
    def f(p):
        d = np.full(len(p), 1e3)
        for u, v in zip(Q[:-1], Q[1:]): d = pk.smin(d, pk.cap(p, u[:3], v[:3], u[3], v[3]), .5)
        c_ = np.round(p / 2.6); return d + .55 * noise(p * [.42, .42, .55]) + .22 * noise(p * 1.1) + .16 * np.sin(p[:, 2] * 1.9 + noise(p * .3) * 3)      # weathered layers
    b.sdf(f, (-16, -6, -1.6), (16, 6, 18), .5, 1150, lambda C, N: ['moss' if n[2] > .50 + .3 * q else 'rockw' if q > .18 else 'rock' for n, q in zip(N, noise(C * .35))], lambda C, N: .05 * noise(C * .5) - .10 * smooth(3, 0, C[:, 2]))
    for x, y, q in ((-13, 1.5, 3.0), (-11.4, 3.8, 1.8), (12.6, -1.4, 3.2), (11, 3.6, 1.6), (5.8, 3.2, 1.2)): rock(b, (x, y, q * .25), (q * 1.3, q, q * .85))
    for x, z in ((-7.6, 12.2), (-4, 14.9), (0, 16.1), (4.2, 15.1), (7.4, 12.0), (-9.4, 8.2)): tuft(k, (x, .4, z), 7, 1.6)
    for x, z, L in ((-3.2, 14.6, 4.6), (1.4, 15.4, 5.8), (4.8, 14.2, 3.4)): hang(k, (x, 2.3, z), L, 'ivy', 1.3)
    for p in ((-12.6, -3, 0), (12.4, 2.8, 0), (-7.4, 4.2, 0)): fern(k, p, 7, 2.4)
    for p, h, r in (((-6.4, 3.4, 0), 1.5, .9), ((11.4, 1.8, 1.6), 1.2, .7)): shroom(b, p, h, r, 'cap')
    return done(b, 'ArchStone', floor=0, aod=2.4) + leaves(k, 'ArchStone'), dict(col=[box((-8.8, 0, 4.6), (5.4, 5, 9.6)), box((8.3, 0, 4.6), (5.4, 5, 9.6)), box((-5.8, 0, 11.4), (5, 4.4, 5)), box((5.6, 0, 11.6), (5, 4.4, 5)), box((0, 0, 13.8), (8, 4.4, 4.6))], lights=[], spots={})

def lantern(name, seed, S, tip, drop, leafs, r=.85):
    b = B(seed); w = wood(f'{name}_Wood', S, 900, voxel=.11, moss=.55, H=8, lump=.03, ao=2, step=.3); k = Kit(seed + 1); t = A(*tip); e = t - Z * drop
    b.tube([[*(t + Z * .25), .08], [*(t - Z * drop * .5 + X * .06), .05], [*e, .07]], 4, 'wood'); h = 2.0 * r; b.layer = 'glow'; b.lathe([(.12 * r, -h), (.62 * r, -h * .80), (.80 * r, -h * .52), (.58 * r, -h * .22), (.2 * r, -.02)], 7, 'cream', lambda i: [.15, .22, .12, -.05, -.2][i], c=e); b.layer = 'main'
    for i in range(5): petal(b, e, i * 72 + 20, [(.16 * r, .10, .12 * r), (.70 * r, -h * .20, .34 * r), (.93 * r, -h * .46, .30 * r), (1.0 * r, -h * .74, 0)], 'sepal', tone=.10, thick=.02)
    for p, sz, n in leafs: lump(k, A(*p) + Z * .25, sz * .80, sz * .5, ('hazel', 'oak')[n % 2], .05, n + 4, sz * .95)
    x, y = S[0][-1][0], S[0][-1][1]; fern(k, (S[0][0][0] + .9, S[0][0][1] + .9, 0), 6, 1.6); rock(b, (S[0][0][0] - 1.4, .5, .2), (1.6, 1.3, 1.1)); shroom(b, (S[0][0][0] + .2, 1.5, 0), .9, .55, 'cap')
    return [w] + done(b, name, floor=0, aod=1.) + leaves(k, name), dict(col=[cyl((S[0][0][0], S[0][0][1], 4), .7, 8)], lights=[light(tuple(e - Z * h * .55), 'ffe0a0', 22, 1.1)], spots=dict(Glow=tuple(e - Z * h * .55)))
def LanternA():
    S = [[[-2.2, 0, -.8, .62], [-2.3, .1, 1.6, .48], [-2.7, .1, 4.4, .40], [-2.3, 0, 7.4, .34], [-.8, -.1, 9.6, .27], [1.2, 0, 10.2, .20], [2.6, .1, 9.4, .13], [3.0, .1, 8.6, .08]]] + [[[-2.2, 0, 1.2, .34], [-2.2 + .8 * math.cos(a), .8 * math.sin(a), .35, .26], [-2.2 + 2.1 * math.cos(a), 2.1 * math.sin(a), -.5, .12]] for a in (.3, 1.9, 3.6, 5.0)] + [[[-2.3, 0, 7.3, .2], [-3.2, .5, 8.8, .13], [-3.5, .9, 9.9, .07]]]
    return lantern('LanternA', 91, S, (3.0, .1, 8.6), 1.1, (((-3.5, .9, 9.9), 1.7, 8), ((-.8, -.1, 10.0), 1.5, 6), ((1.4, 0, 10.4), 1.3, 5), ((-2.5, 0, 7.8), 1.2, 3)))
def LanternB():
    S = [[[-1.4, 0, -.8, .58], [-1.0, .2, 1.8, .46], [-.2, .3, 4.0, .40], [-.7, .1, 6.6, .33], [-2.0, -.1, 8.3, .24], [-3.4, 0, 8.4, .15], [-3.9, .1, 7.6, .08]], [[-.8, -.3, -.8, .42], [-1.6, -.4, 2.2, .34], [-1.3, .4, 4.4, .28], [.0, .5, 6.4, .22], [1.0, .2, 8.2, .14], [1.2, .1, 9.4, .07]]] + [[[-1.2, 0, 1.0, .3], [-1.2 + .8 * math.cos(a), .8 * math.sin(a), .3, .24], [-1.2 + 1.9 * math.cos(a), 1.9 * math.sin(a), -.5, .1]] for a in (.9, 2.6, 4.2, 5.7)]
    return lantern('LanternB', 95, S, (-3.9, .1, 7.6), .9, (((1.2, .1, 9.5), 1.8, 9), ((-1.9, -.1, 8.7), 1.5, 7), ((.2, .5, 6.8), 1.1, 3)), .78)

def ClaimPost():
    """a sprouting root that holds up one great leaf: the plot's name goes on it"""
    b = B(101); k = Kit(102); S = [[[0, -.4, -.8, .75], [.1, -.35, 1.0, .58], [-.15, -.45, 2.6, .46], [.1, -.55, 4.4, .36], [.5, -.3, 6.3, .24], [.2, .3, 7.4, .14], [-.4, .5, 7.5, .07]], [[.4, -.2, -.6, .5], [.7, -.5, 1.4, .34], [.2, -.9, 3.0, .26], [-.5, -.6, 4.4, .2], [-1.2, -.3, 5.6, .10]]] + [[[0, -.4, 1.4, .42], [1.0 * math.cos(a), -.4 + 1.0 * math.sin(a), .5, .36], [2.5 * math.cos(a), -.4 + 2.5 * math.sin(a), -.4, .14]] for a in (.2, 1.4, 2.7, 3.9, 5.2)]
    w = wood('ClaimPost_Wood', S, 1000, voxel=.12, moss=.7, H=6, lump=.03, ao=2, step=.3)
    out = [(0, 1.75), (.75, 1.95), (1.65, 1.85), (2.15, 1.05), (2.25, .1), (1.85, -.85), (1.05, -1.5), (.35, -1.95), (0, -2.6)]; out = out + [(-x, z) for x, z in out[-2:0:-1]]; c = A(0, .15, 4.15); f = lambda x, z, y=0.: c + A(x, y + .30 * (1 - (x / 2.3) ** 2) + .0 * z, z)
    inn = [(x * .80, z * .80 + .03) for x, z in out]; n = len(out)
    for i in range(n):
        j = (i + 1) % n; q = [f(*out[i], -.03), f(*out[j], -.03), f(*inn[j], .06), f(*inn[i], .06)]; nn = np.cross(q[1] - q[0], q[2] - q[0]); b.face(q if nn[1] > 0 else q[::-1], 'leafy', .10 + .06 * (i % 2), Z, 0)
        for y0, x0, x1 in ((0, 0, 1),): p0, p1 = f(*inn[i], .06), f(*inn[j], .06); m = f(0, .05, .10); q = [p0, p1, m]; nn = np.cross(q[1] - q[0], q[2] - q[0]); b.face(q if nn[1] > 0 else q[::-1], 'sepal', .22 + .03 * (i % 2), Z, 0)
        q = [f(*out[i], -.05), f(*out[j], -.05), f(0, 0, -.05)]; nn = np.cross(q[1] - q[0], q[2] - q[0]); b.face(q if nn[1] < 0 else q[::-1], 'leafy', -.2, Z, 0)
    for p, d in (((.2, .3, 7.4), 0), ((-1.2, -.3, 5.6), 2), ((.5, -.3, 6.3), 4)): [k.leaf(A(*p), A(math.cos(d + i * 2.1), math.sin(d + i * 2.1), .4), Z, 1.1, 'hazel', 2 + i % 2, Z) for i in range(4)]
    b.layer = 'glow'; b.gem((-.42, .52, 7.28), Z, .24, .4, .30, 'teal'); b.layer = 'main'; shroom(b, (1.2, .5, 0), .8, .5, 'cap'); rock(b, (-1.5, .5, .2), (1.4, 1.2, .9)); tuft(k, (.8, .3, .1), 5, .9); tuft(k, (-.6, .6, .1), 5, .8)
    return [w] + done(b, 'ClaimPost', floor=0, aod=1.) + leaves(k, 'ClaimPost'), dict(col=[cyl((0, -.4, 3), .9, 6)], lights=[light((-.45, .55, 7.2), '8fe6dc', 8, .5)], spots=dict(Sign=(0, .62, 4.2)), sign=[3.0, 1.9])

def IncomeBowl():
    """a cupped flower on a root, where the plot's gold gathers"""
    b = B(111); k = Kit(112); S = [[[0, 0, -.8, .8], [.12, 0, .6, .60], [-.1, .1, 1.5, .52], [0, 0, 2.3, .72]]] + [[[0, 0, 1.0, .4], [1.0 * math.cos(a), 1.0 * math.sin(a), .42, .38], [2.4 * math.cos(a + .2), 2.4 * math.sin(a + .2), -.4, .15]] for a in (.5, 1.7, 3.0, 4.2, 5.5)] + [[[1.1 * math.cos(a), 1.1 * math.sin(a), .3, .3], [.8 * math.cos(a + .9), .8 * math.sin(a + .9), 1.5, .24], [1.35 * math.cos(a + 1.6), 1.35 * math.sin(a + 1.6), 2.7, .16], [1.7 * math.cos(a + 2), 1.7 * math.sin(a + 2), 3.3, .08]] for a in (0, 2.1, 4.2)]
    w = wood('IncomeBowl_Wood', S, 900, voxel=.12, moss=.7, H=4, lump=.03, ao=1.5, step=.25); b.lathe([(.5, 2.1), (1.25, 2.55), (1.75, 3.15), (1.6, 3.15), (1.0, 2.75), (.01, 2.7)], 10, 'sepal', lambda i: [-.15, 0, .15, .2, .0, -.05][i], cap0=False, cap1=False)
    for i in range(10): petal(b, (0, 0, 2.1), i * 36, [(.6, .1, .35), (1.5, .55, .62), (2.0, 1.15, .52), (2.45 if i % 2 else 2.15, 1.75 if i % 2 else 1.9, 0)], 'petal' if i % 2 else 'cream', tone=.22, thick=.03)
    b.layer = 'glow'; [b.gem(pol(.5, i * 120 + 20, 2.95), Z, .11, .15, .2, 'cream') for i in range(3)]; b.layer = 'main'
    for a in (100, 230, 340): tuft(k, pol(1.5, a, .1), 5, .8)
    return [w] + done(b, 'IncomeBowl', floor=0, aod=.8) + leaves(k, 'IncomeBowl'), dict(col=[cyl((0, 0, 1.5), 1.5, 3)], lights=[light((0, 0, 3.6), 'ffe2a8', 8, .5)], spots=dict(Gold=(0, 0, 2.8)))

def Cascade():
    """two low falls between mossy rocks; water runs towards +Y. Top water level 5, middle 2.6, foot 0"""
    b = B(121); k = Kit(122); rng = np.random.default_rng(9)
    for x, y, z, s in ((-7.6, -5, 2.4, (6.4, 7, 7.4)), (7.8, -5.4, 2.4, (6.6, 7.4, 7.0)), (-6.8, 1.6, 1.0, (5.2, 5.8, 5.0)), (6.6, 1.4, 1.0, (5, 6, 4.6)), (-6.2, 7, .2, (4, 4.4, 2.8)), (6.8, 6.6, .3, (4.6, 4.2, 3.2)), (0, -5.6, 1.2, (12, 6.2, 6.4)), (0, .4, -.1, (11, 6.6, 4.4)), (-10.6, -1, .6, (4, 5, 3.4)), (10.8, 0, .6, (4, 5, 3.6)), (-3.6, 9.4, -.2, (2.4, 2, 1.6)), (3.0, 10.2, -.2, (1.8, 1.8, 1.4))): rock(b, (x, y, z), s, ('rock', 'rockw')[int(abs(x)) % 2], .7 if abs(x) > 1 else .999, n=26)
    b.layer = 'Water'
    def sheet(P, w, tone):
        P = np.array(P, float); n = 6
        for i in range(len(P) - 1):
            for j in range(n):
                X_ = lambda q, t: A(lerp(-w[q], w[q], t / n), P[q][0], P[q][1] + .10 * math.sin(t * 2.1 + q * 1.7)); q = [X_(i, j), X_(i, j + 1), X_(i + 1, j + 1), X_(i + 1, j)]; b.face(q[::-1], 'water', tone + (.28 if abs(P[i][1] - P[i + 1][1]) > 1 else -.05) + .06 * (j % 2), Y, 0)
    sheet([(-10, 5.0), (-3.0, 4.9), (-2.3, 4.5), (-2.0, 2.7), (-1.6, 2.5), (2.6, 2.45), (3.2, 2.1), (3.6, .25), (4.0, .16), (10.5, .12)], [3.4, 3.0, 2.9, 2.8, 3.2, 3.4, 3.2, 3.2, 3.6, 5.0], .0); b.layer = 'main'
    for x, y, z in ((-7.4, -4, 6.2), (7.6, -4.6, 6.0), (-6.6, 2, 3.6), (6.4, 1.8, 3.4)): tuft(k, (x, y, z), 6, 1.6); fern(k, (x * 1.15, y + 1.5, z - .8), 6, 2.0)
    for p, h, r in (((-5.0, 5.4, .8), 1.4, .8), ((5.4, 4.2, 1.6), 1.2, .7)): shroom(b, p, h, r, 'cap')
    return done(b, 'Cascade', aod=2.2, floor=-1) + leaves(k, 'Cascade'), dict(col=[box((-7.6, -5, 2), (6, 6.6, 7.4)), box((7.8, -5.4, 2), (6, 7, 7)), box((-6.8, 1.6, .8), (4.6, 5, 4.6)), box((6.6, 1.4, .8), (4.6, 5, 4.4)), box((0, -5.6, 1.6), (10, 6, 5.6)), box((0, .4, 0), (10, 5.6, 4))], lights=[], spots=dict(Mist=(0, 3.8, .6)))

def GoldenAppleTree():
    """small, broad, twisted; the apples are their own mesh so they can be picked"""
    rng = np.random.default_rng(13); S = [[[pol(6.6, a, 0)[0], pol(6.6, a, 0)[1], -.8, .25], [*pol(4.0, a + 6, .6)[:2], .6, .7], [*pol(2.2, a + 14)[:2], 1.8, 1.0], [*pol(1.3, a + 60)[:2], 4.6, .95], [1.0 + .9 * math.cos(rad(a + 120)), .9 * math.sin(rad(a + 120)), 7.4, .85], [.2 + .6 * math.cos(rad(a + 190)), .6 * math.sin(rad(a + 190)), 9.6, .6]] for a in range(10, 360, 60)]
    ends = [((8.4, 1.6, 12.6), 4.2), ((-7.8, 3.0, 12.2), 4.2), ((1.5, 8.0, 12.8), 4.0), ((-1.8, -7.6, 13.2), 4.2), ((6.0, -5.8, 14.0), 3.6), ((-5.8, -4.2, 15.2), 3.6), ((.4, .8, 16.6), 4.6)]
    for (e, r) in ends: m = A(.4, 0, 8.6) * .45 + A(*e) * .55 - Z * .9; S.append([[.5, 0, 7.4, .95], [*(A(.4, 0, 8.8) * .8 + A(*e) * .2), .80], [*m, .52], [*e, .2]])
    w = wood('GoldenAppleTree_Wood', S, 2100, voxel=.2, moss=.6, H=12, lump=.06, ao=3, warm=.25); k = Kit(132); b = B(131)
    for i, (e, r) in enumerate(ends): lump(k, A(*e) + Z * .8, r, r * .58, ('oak', 'hazel', 'broad', 'oak', 'hazel', 'oak', 'hazel')[i], .06, 30, 2.7)
    b.layer = 'Apples'; q = []
    for i, (e, r) in enumerate(ends):
        for j in range(3 if i < 6 else 2): a = math.atan2(e[1], e[0]) + (j - 1) * 1.05 if i < 6 else j * 3.1; p = A(*e) + A(math.cos(a), math.sin(a), 0) * r * .92 + Z * (-.9 - .4 * (j % 2)); q.append(p); apple(b, p, .72)
    b.layer = 'main'; rock(b, (4.6, 3.0, .5), (3.0, 2.4, 2.2)); rock(b, (-4.2, -4.4, .3), (2.2, 2, 1.6))
    for a in (30, 150, 260): fern(k, pol(5.8, a, 0), 6, 1.9)
    r = done(b, 'GoldenAppleTree', floor=0, aod=1.4); return [w] + r + leaves(k, 'GoldenAppleTree'), dict(col=[cyl((.3, 0, 5), 2.0, 10)], lights=[light((0, 0, 11.5), 'ffd46a', 18, .6)], spots=dict(Interact=(0, 5, 3)))
def register(D):
    for f in (ElderRowan, RootBridge, ArchRoot, ArchStone, LanternA, LanternB, ClaimPost, IncomeBowl, Cascade, GoldenAppleTree): D[f.__name__] = f
