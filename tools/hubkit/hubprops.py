"""The hub's props, all grown by nature (docs/HUB_DESIGN.md).   hubprops.py atlas | build [names] | pack | shot [names] | sheet
Each prop -> $HUBART/out/<Name>.blend + .json (collision, lights, spots; Blender axes, turned to Roblox axes by `pack`)."""
from hubprops_core import *
import json, pickle
D = {}
def prop(f): D[f.__name__] = f; return f
def box(c, s, yaw=0, pitch=0): return dict(k='box', c=list(map(float, c)), s=list(map(float, s)), yaw=yaw, pitch=pitch)
def cyl(c, r, h): return dict(k='cyl', c=list(map(float, c)), r=float(r), h=float(h))
def light(p, col, r, b): return dict(p=list(map(float, p)), col=col, range=r, bright=b)

@prop
def Market():
    """a giant hollow stump, open in front, a root for a counter, leaves for a roof"""
    rng = np.random.default_rng(4); S = []; GAP = 47
    for i in range(17):                          # the wall: strands from root tip to broken rim
        a = lerp(90 + GAP, 450 - GAP, i / 16); big = i % 3 == 0; r = 2.5 if i in (0, 16) else rng.uniform(1.7, 2.25); top = 14.5 + 3.4 * math.sin(i * 1.9) * (.6 if i in (0, 16) else 1) + (2.5 if big else 0); reach = rng.uniform(15.5, 18) if big or i in (0, 16) else rng.uniform(12.5, 14); w = rng.normal(0, 4)
        S.append([pol(reach, a + w, -1.0, .5), pol(reach * .86, a + w * .6, .9, r * .72), pol(12.0, a, 3.0, r * 1.05), pol(10.6, a + 2, 7.5, r), pol(10.2, a + 5, 11.5, r * .92), pol(10.4, a + 7, top, r * .55)])
    for j, (z, r) in enumerate(((11.6, 1.7), (13.6, 1.5))): S.append([pol(10.3, 90 + GAP + 4, 9.2 + j * 2, r * .9), pol(10.9, 90 + 24, z + .9, r), pol(11.1, 92, z + 1.5 + .5 * j, r), pol(10.9, 90 - 24, z + .7, r), pol(10.3, 90 - GAP - 4, 9.0 + j * 2, r * .9)])     # brow over the opening
    S.append([[-10.6, 7.2, -.6, 1.1], [-9.0, 9.6, 1.6, 1.35], [-6.2, 10.9, 2.55, 1.25], [-2, 11.4, 2.6, 1.2], [2.5, 11.4, 2.65, 1.25], [6.4, 10.8, 2.5, 1.3], [9.2, 9.4, 1.5, 1.3], [10.9, 7.0, -.6, 1.0]])            # counter root
    S.append([[-7.5, 9.6, 2.4, 1.0], [-3, 10.1, 2.7, 1.0], [2.5, 10.1, 2.7, 1.0], [7.4, 9.5, 2.4, 1.0]]); S.append([[-4.5, 11.0, -.8, .8], [-3.2, 11.3, 1.5, .8], [-2.4, 11.2, 2.7, .7]]); S.append([[4.9, 11.2, -.8, .8], [3.8, 11.5, 1.3, .85], [3.2, 11.2, 2.7, .7]])
    for a, z, r, L in ((140, 12, 1.5, 9), (35, 12.5, 1.45, 9), (260, 14, 1.7, 7), (205, 13, 1.2, 8), (330, 13, 1.2, 8)): p, e = pol(10.2, a, z), pol(5.5, a + 30, z + L); S.append([[*p, r], [*pol(9.0, a + 8, z + L * .5), r * .75], [*e, r * .5], [*pol(1.5, a + 60, z + L * 1.15), .35]])         # young boughs that carry the roof
    def counter(co, no):                         # a flat top to lay things on
        m = (np.abs(co[:, 0]) < 7.6) & (co[:, 1] > 8.6) & (co[:, 2] > 2.9) & (co[:, 2] < 5); co[m, 2] = 3.5 + (co[m, 2] - 3.5) * .12; return co
    w = wood('Market_Wood', S, 3950, voxel=.34, moss=.95, H=14, post=counter, ao=6); bv = bvh_of(w); k = Kit(11)
    for p, r, h, c, l in (((-6.5, 3.5, 21), 6.2, 3.6, 'oak', .02), ((5.8, 4.6, 21.6), 6.6, 3.8, 'broad', .0), ((.2, -5, 23.4), 7.0, 4.0, 'oak', .06), ((-.5, 6.8, 19.8), 4.8, 2.6, 'hazel', .05), ((9.6, -2.5, 19.4), 4.6, 2.8, 'oak', -.03), ((-9.2, -3, 19.0), 4.8, 2.8, 'broad', -.04), ((0, 1, 25.4), 4.6, 3.0, 'hazel', .1)): lump(k, p, r, h, c, l, int(5 + r * 4.4), 3.5)
    for x, y, z, L in ((-8.6, 7.4, 17.4, 6.5), (-7.2, 9.0, 17.0, 3.8), (7.9, 8.6, 17.6, 5.6), (9.0, 6.8, 17.4, 3.6), (4.2, 10.6, 17.2, 2.2), (-11.2, -1, 17, 6)): hang(k, (x, y, z), L, 'ivy', 1.5)
    ivy(k, bv, pol(12, 20, 2), (0, 0, 1), 10, 1.5, seed=1); ivy(k, bv, pol(12, 160, 2), (0, 0, 1), 9, 1.5, seed=2); ivy(k, bv, pol(12, 250, 2), (0, 0, 1), 11, 1.6, 'moss', seed=3)
    for a, r in ((52, 15), (128, 15.5), (10, 17), (200, 16)): fern(k, pol(r, a, 0), 7, 2.8)
    for p in ((-6.8, 11.2, 3.5), (6.9, 11.1, 3.5), (-9.4, 9.8, 2.6)): tuft(k, p, 5, 1.0)
    b = B(5); b.lathe([(10.2, -.3), (10.0, .12), (.01, .16)], 14, 'soil', cap0=False)
    basket(b, (-4.6, 10.6, 3.45), 1.15, .95, n=6); basket(b, (4.9, 10.5, 3.45), 1.25, 1.0, n=6); basket(b, (-7.9, 13.6, 0), 1.5, 1.3, n=7)
    for x, y in ((-1.0, 10.9), (.0, 10.4), (.9, 11.0)): apple(b, (x, y, 3.92), .42)
    b.push(rot(Z, 14), (2.3, 10.6, 3.45)); pod(b, (0, 0, 0), .62, 1.5, 'petal', open_=.0); b.pop(); pod(b, (-2.6, 10.5, 3.45), .55, 1.35, 'sepal', open_=.0, glow='teal')
    for sx, z, y in ((-1, 5.0, 0), (1, 6.4, -2), (0, 5.4, -9)):       # bracket fungus shelves inside
        a = 180 if sx < 0 else 0 if sx > 0 else 270; c = A(*pol(8.6, a, z)); b.push(rot(Z, a), c + A(0, y * (sx != 0), 0)); b.hull([(-3.4 + 0 * q, 0, -.1) for q in (0,)] + [(-3.0 * math.cos(math.radians(t)), 3.3 * math.sin(math.radians(t)), h) for t in range(-90, 91, 30) for h in (.0, .28)] + [(.8, -2.9, .1), (.8, 2.9, .1), (.3, 0, -.9)], 'stem', .0, top=('cream', .8))
        for q in (-1.5, 0, 1.4): (apple(b, (-1.4, q, .72), .42) if sx else pod(b, (-1.5, q * 1.2, .28), .5, 1.2, ('petal', 'sepal')[int(q > 0)], open_=0, glow='lav'))
        b.pop()
    for p, h, r, c in ((pol(14.2, 118), 1.9, 1.1, 'capr'), (pol(15.2, 122), 1.2, .75, 'capr'), (pol(13.6, 58), 1.5, .9, 'cap'), (pol(14.8, 54), .9, .6, 'cap'), (pol(15.6, 233), 2.2, 1.3, 'cap')): shroom(b, p, h, r, c)
    for a, r, s in ((112, 16.8, 2.4), (63, 16.8, 2.0), (70, 15.6, 1.2), (178, 18, 3), (300, 17.6, 2.8)): rock(b, pol(r, a, s * .22), (s * 1.3, s, s * .9))
    b.layer = 'glow'
    for x, y, z in ((-5.6, 8.6, 10.2), (0, 9.9, 11.0), (5.4, 8.9, 10.3)): b.gem((x, y, z), Z, .42, .55, .75, 'cream'); 
    b.layer = 'main'
    for x, y, z in ((-5.6, 8.6, 10.2), (0, 9.9, 11.0), (5.4, 8.9, 10.3)):
        b.tube([(x, y, z + .55, .07), (x + .1, y, z + 1.6, .05), (x, y, z + 2.9, .06)], 3, 'wood')
        for q in range(4): a = q * 1.57 + .785; o = A(math.cos(a), math.sin(a), 0); b.leaf(A(x, y, z + .95), o * .8 - Z * .7, o + Z, .95, 'sepal', w=.42)
    col = [box(pol(10.9, a, 7), (4.0, 5.6, 14), a) for a in np.linspace(90 + GAP, 450 - GAP, 11)] + [box((0, 10.8, 1.75), (18, 3, 3.5))] + [box((0, 0, 14.3), (17, 17, 1))]
    return [w] + done(b, 'Market', floor=0) + leaves(k, 'Market'), dict(col=col, lights=[light((0, 6, 9), 'ffd694', 20, 1.0)], spots=dict(Interact=(0, 14.5, 3)))

@prop
def Forge():
    """a hearth of old boulders held by roots; the fire is the forest's own ember"""
    b = B(21); rng = np.random.default_rng(3)
    for i, (a, r, s, z) in enumerate(((168, 6.8, (5.4, 5.6, 5.2), 2), (12, 6.8, (5.2, 5.6, 5.4), 2), (205, 7.2, (6, 5.6, 5.6), 2.2), (335, 7.0, (6, 5.4, 5.4), 2.2), (246, 7.2, (6.4, 5.4, 6.2), 2.4), (295, 7.2, (6.6, 5.2, 6), 2.4), (172, 6.0, (4.8, 5, 4.4), 5.9), (8, 6.0, (4.8, 5, 4.4), 6), (222, 6.0, (5.6, 4.8, 5.2), 6.4), (318, 6.0, (5.6, 4.8, 5.2), 6.4), (270, 6.4, (6.2, 4.6, 5.6), 6.8), (205, 4.0, (5, 5, 4.4), 10), (335, 4.0, (5, 5, 4.4), 10), (270, 4.4, (5.4, 4.6, 5), 11), (225, 2.9, (3.8, 3.8, 3.8), 13.6), (320, 2.9, (3.8, 3.6, 3.8), 13.8), (268, 3.4, (3.6, 3.2, 3.6), 14.4))): rock(b, pol(r, a, z), s, ('rock', 'rockw', 'rockd')[i % 3 if i > 1 else 0], .80)
    b.hull(np.c_[rng.uniform(-1, 1, 16) * 5.6, rng.uniform(-.5, .5, 16) * 3.2 + 3.6, np.where(np.arange(16) % 2, 8.6, 10.4) + rng.uniform(-.2, .3, 16)], 'rockw', .03, top=('moss', .8))        # lintel
    b.lathe([(5.2, 0), (5.4, 1.4), (4.7, 2.2), (4.2, 1.7)], 10, 'rockd', lambda i: [-.1, 0, .16, -.1][i], c=(0, 1.2, 0), jit=.05, cap1=False)
    b.lathe([(4.6, 1.5), (.01, 1.7)], 10, 'emberd', -.2, c=(0, 1.2, 0), cap0=False)
    for i in range(13): a = i * 2.4; r = 3.3 * math.sqrt((i + .5) / 13); (setattr(b, 'layer', 'glow') if i % 2 else setattr(b, 'layer', 'main')); rock(b, (r * math.cos(a), 1.2 + r * math.sin(a), 1.95), (1.5, 1.3, 1.1), 'ember' if i % 2 else 'dark', 0, n=9)
    b.layer = 'glow'
    for i, (x, y, h, r) in enumerate(((0, .6, 5.2, 1.5), (-1.7, .2, 3.6, 1.1), (1.6, 0, 4.0, 1.15), (.7, 2.0, 2.7, .85), (-.9, 2.0, 2.3, .8), (2.7, 1.3, 1.9, .6), (-2.8, 1.4, 1.8, .6))):     # flames: leaning, faceted tongues
        q = .35 * math.sin(i * 2.1); b.rings([A(x, y, 1.8) + np.array([[math.cos(t) * r * w + q * h * f * f * .5, math.sin(t) * r * w * .8, h * f] for t in np.arange(5) * 1.2566 + f * 1.1]) for f, w in ((0, .7), (.22, 1.0), (.55, .62), (1., .0))], 'ember', lambda j: [.35, .25, -.02, -.30][j], cap0=False)
    b.layer = 'main'
    ax, ay = 7.6, 9.2                            # anvil: a black river stone on a root
    b.push(rot(Z, -24), (ax, ay, 0)); b.hull([(-2.3, -1.1, 3.5), (-2.3, 1.1, 3.5), (1.6, -1.15, 3.55), (1.6, 1.15, 3.55), (3.9, 0, 3.35), (-2.0, -.9, 2.5), (-2.0, .9, 2.5), (1.2, -.9, 2.4), (1.2, .9, 2.4), (3.0, 0, 2.9), (-2.6, 0, 3.4)], 'iron', .06, hl=.2); b.hull([(x, y, z) for x in (-1.1, 1.0) for y in (-.8, .8) for z in (2.0, 2.7)], 'iron', -.1)
    b.tube([(-.3, .1, 3.72, .11), (.6, .9, 3.8, .10), (1.6, 1.9, 3.75, .13)], 5, 'wood'); b.push(rot(Z, 40), (-.6, -.2, 3.98)); b.hull([(x, y, z) for x in (-.36, .36) for y in (-.75, .7) for z in (-.32, .34)] + [(0, .95, 0), (0, -.95, 0)], 'rockw', .1); b.pop(); b.pop()
    b.lathe([(1.5, 0), (2.3, 1.5), (2.4, 2.3), (1.95, 2.3), (1.7, 1.7)], 9, 'rockw', lambda i: [-.1, 0, .14, .05, -.2][i], c=(-8.0, 7.6, 0), jit=.07, cap1=False); b.lathe([(1.85, 1.9), (.01, 1.92)], 9, 'water', .1, c=(-8.0, 7.6, 0), cap0=False)
    for a, r, s in ((60, 12.6, 1.8), (118, 11.6, 1.5), (128, 13, 2.4), (185, 12, 2.6), (352, 12, 2.6), (75, 12, 1)): rock(b, pol(r, a, s * .2), (s * 1.3, s, s * .85))
    S = [[pol(15, 150, -1, .5), pol(12, 154, 1.0, 1.1), pol(9.4, 160, 4.4, 1.5), [-7.6, 3.8, 8.4, 1.45], [-4.6, 4.4, 11.6, 1.2], [-.6, 2.8, 13.2, 1.05], [2.6, 0.6, 15.8, .8], [3.4, -2.4, 18.4, .45]],
         [pol(15.4, 28, -1, .5), pol(12, 24, 1.2, 1.15), pol(9.3, 19, 4.6, 1.6), [7.7, 3.2, 8.2, 1.5], [5.2, 3.6, 11.4, 1.2], [1.4, 1.8, 14.0, 1.0], [-2.4, -.6, 16.4, .8], [-4.4, -2.6, 19.0, .4]],
         [pol(16, 232, -1, .5), pol(12.4, 236, 1.6, 1.3), pol(9.6, 238, 6.4, 1.6), pol(7.0, 236, 11.5, 1.3), pol(4.4, 240, 16.4, 1.0), pol(4.8, 250, 20.5, .5)], [pol(16, 305, -1, .5), pol(12.2, 306, 1.5, 1.3), pol(9.6, 306, 6.6, 1.6), pol(6.8, 306, 11.8, 1.2), pol(4.6, 300, 16.4, .9), pol(5.6, 318, 21, .45)],
         [pol(14, 272, -1, .5), pol(11.4, 271, 2, 1.1), pol(10, 270, 7, 1.2), pol(7.4, 270, 12.4, 1.0), pol(4.2, 274, 17.2, .7)], [[-7.8, 4.0, 5.4, .8], [-5.6, 5.8, 8.6, .75], [-1.5, 6.0, 10.4, .7], [3.0, 5.8, 9.8, .7], [6.8, 4.6, 7.0, .8]],
         [[ax - 3.4, ay + .4, -.8, .5], [ax - 1.8, ay + .3, .6, .9], [ax - .3, ay, 1.6, 1.05], [ax, ay, 2.3, .95]], [[ax + 2.9, ay - 1.6, -.8, .5], [ax + 1.5, ay - .7, .5, .85], [ax + .2, ay, 1.6, 1.0]], [[ax + .9, ay + 3.1, -.8, .5], [ax + .6, ay + 1.6, .5, .8], [ax, ay + .1, 1.6, 1.0]]]
    w = wood('Forge_Wood', S, 2500, voxel=.26, moss=.7, H=13, pal=('2b1e17', '51392a', '745540', '9c7a58')); bv = bvh_of(w); k = Kit(22)
    for p, r, h, c in (((3.8, -3.6, 21), 3.8, 2.2, 'oak'), ((-4.6, -3.8, 21.6), 4.0, 2.4, 'oak'), ((-.4, -6.4, 22.6), 3.4, 2.2, 'broad')): lump(k, p, r, h, c, .02, 24, 2.6)
    for x, y, z, L in ((-5.2, 5.2, 10.4, 2.8), (5.4, 4.7, 10.0, 3.2), (-5.4, -2.6, 20.4, 5)): hang(k, (x, y, z), L, 'ivy', 1.2)
    ivy(k, bv, pol(11, 24, 2), (0, 0, 1), 7, 1.2, seed=1); ivy(k, bv, pol(12, 235, 2), (0, 0, 1), 9, 1.3, 'moss', seed=3)
    for a, r in ((140, 14), (40, 14.6), (200, 14), (330, 14)): fern(k, pol(r, a, 0), 6, 2.4)
    for p in ((-3, 4.2, 10.5), (3.6, 4.0, 10.4)): tuft(k, p, 5, 1.1)
    col = [box(pol(7, a, 5.5), (6, 6.5, 11), a) for a in (172, 210, 250, 290, 330, 8)] + [cyl((0, 1.2, 1), 5.2, 2), box((ax + .5, ay, 1.8), (5.6, 2.4, 3.6), -24), cyl((-8, 7.6, 1.15), 2.3, 2.3)]
    return [w] + done(b, 'Forge', floor=0, aod=2.4) + leaves(k, 'Forge'), dict(col=col, lights=[light((0, 3.2, 4.2), 'ff9a4a', 26, 1.6)], spots=dict(Interact=(0, 10, 3), Fire=(0, 1.2, 3.2), Anvil=(ax, ay, 3.6)))

def petal(b, c, a, prof, mat, sides=1, tone=0., thick=.12, curl=0.):
    """a broad curved petal: rows of (r out, z, half width); a = degrees round the middle"""
    d = A(*pol(1, a)); s = A(-d[1], d[0], 0); c = A(*c); rows = []
    for r, z, w in prof:
        if w < .01: p = c + d * r + Z * z; rows.append([p] * 5); continue
        rows.append([c + d * (r * math.cos(t * w / max(r, .8)) if r > .8 else r) + s * (r * math.sin(t * w / max(r, .8)) if r > .8 else t * w) + Z * (z - abs(t) * w * .10) + d * (abs(t) == .5) * thick for t in (-1, -.5, 0, .5, 1)])
    n = len(rows)
    for i in range(n - 1):
        for j in range(4):
            q = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]; q = q[:3] if np.linalg.norm(q[2] - q[3]) < 1e-6 else q; t0, t1 = lerp(-.24, .26, i / (n - 1)), lerp(-.24, .26, (i + 1) / (n - 1)); e = .07 if j in (0, 3) else 0
            t = [t0, t0, t1, t1][:len(q)]; b.face(q, mat, np.array(t) + tone + e, Z); b.face(q[::-1], mat, np.array(t[::-1]) + tone - .22, Z, .5)
@prop
def Vault():
    """the Seed Vault: a closed bud, cradled by roots, with a warm light between its petals"""
    b = B(31); b.lathe([(8.8, -.4), (8.2, .6), (6.6, 1.5), (4.4, 2.0), (.01, 2.1)], 14, 'soil', lambda i: [-.1, .0, .1, .1, .1][i], jit=.05, cap0=False)
    c = (0, 0, 1.8); b.layer = 'glow'; b.lathe([(1.6, .6), (3.5, 2.6), (3.75, 5.0), (2.7, 7.6), (1.2, 9.6), (.01, 10.8)], 9, 'cream', lambda i: [-.28, -.15, .0, .12, .25, .3][i], c=c); b.layer = 'main'
    inner = [(1.6, .3, 1.4), (3.9, 2.0, 2.2), (4.6, 4.4, 2.35), (4.0, 7.0, 1.75), (2.4, 9.6, .95), (1.3, 11.4, 0)]; outer = [(1.9, .1, 1.7), (4.6, 1.5, 2.3), (5.5, 3.6, 2.2), (5.4, 5.6, 1.6), (5.9, 7.3, .8), (6.9, 8.4, 0)]
    for i in range(5): petal(b, c, 90 + 36 + i * 72, inner, 'petal', tone=.02)
    for i in range(5): petal(b, c, 90 + i * 72, [(r * (1.42 if i == 0 and j > 2 else 1), z * (.80 if i == 0 and j > 2 else 1), w) for j, (r, z, w) in enumerate(outer)], 'sepal', tone=.0)
    for i in range(9): a = i * 40 + 10; b.leaf(A(*pol(2.0, a, 2.2)), A(*pol(1, a, .18)), Z, 4.6, 'sepal', w=.26, droop=.25)
    b.layer = 'glow'                             # seeds that wait in the moss round the bud
    for i in range(5): a = 90 + (i - 2) * 26; b.gem(pol(7.4 - .3 * abs(i - 2), a, 2.0), Z, .40, .45, .7, ('teal', 'lav', 'cream', 'lav', 'teal')[i])
    b.layer = 'main'
    for i in range(5): a = 90 + (i - 2) * 26; b.lathe([(.35, 0), (.75, .5), (.62, .62), (.4, .35)], 6, 'moss', lambda j: [-.1, .1, .2, -.1][j], c=pol(7.4 - .3 * abs(i - 2), a, 1.0), cap1=False)
    for a, r, s in ((35, 10.4, 2.4), (150, 10.8, 2.0), (165, 9.8, 1.2), (262, 11, 2.8), (300, 10.6, 1.8), (48, 11.6, 1.1)): rock(b, pol(r, a, s * .22), (s * 1.3, s, s * .85))
    for p, h, r in ((pol(10, 118), 1.5, .85), (pol(10.8, 122), .9, .55), (pol(9.6, 200), 1.7, 1.0), (pol(10.2, 332), 1.3, .8)): shroom(b, p, h, r, 'cap')
    S = []
    for i, a in enumerate((52, 128, 180, 232, 296, 352)):   # roots that hold it like fingers
        t = [1, -1][i % 2] * 14; h = (11.5, 11.0, 8.4, 13, 12.4, 8.8)[i]; S.append([pol(14.5, a - t * .6, -1, .45), pol(11.4, a - t * .3, .9, 1.0), pol(8.0, a, 2.6, 1.35), pol(7.1, a + t * .4, h * .5, 1.05), pol(6.7, a + t * .9, h * .76, .75), pol(5.0, a + t * 1.5, h, .42), pol(3.6, a + t * 2.2, h * 1.06, .22)])
        S.append([pol(11.8, a + 17, -.9, .35), pol(9.4, a + 11, .9, .7), pol(7.8, a + 2, 2.4, .9)])
    w = wood('Vault_Wood', S, 2600, voxel=.2, moss=.85, H=10, lump=.06); bv = bvh_of(w); k = Kit(33)
    for a, r in ((20, 11.5), (110, 12), (215, 11.5), (280, 12)): fern(k, pol(r, a, 0), 6, 2.2)
    for i in range(16): a = i * 22.5; a not in (90,) and tuft(k, pol(8.0, a, .8), 4, 1.1)
    ivy(k, bv, pol(10, 52, 1), (0, 0, 1), 7, .9, seed=1); ivy(k, bv, pol(10, 232, 1), (0, 0, 1), 8, .9, seed=2)
    return [w] + done(b, 'Vault', floor=0, aod=2.) + leaves(k, 'Vault'), dict(col=[cyl((0, 0, .8), 8.0, 1.6), cyl((0, 0, 5.5), 6.2, 11)] + [box(pol(9.2, a, 1.4), (5, 2.2, 2.8), a) for a in (52, 128, 180, 232, 296, 352)], lights=[light((0, 0, 7), 'ffe2a8', 24, 1.1)], spots=dict(Interact=(0, 10, 3)))

@prop
def Wayfinder():
    """a standing stone the roots have grown round, with a slow swirl of light in its face"""
    b = B(41); rng = np.random.default_rng(6); lean = 1.2
    P = [(x * w + lean * z / 13 * .6, y * t, z) for z, w, t in ((-.6, 3.5, 2.0), (2, 3.7, 2.15), (6, 3.45, 1.95), (10, 2.7, 1.6), (12.6, 1.5, 1.0)) for x in (-1, 1) for y in (-1, 1)]; P = np.array(P) + rng.normal(0, .16, (20, 3)); P = np.vstack([P, [(.6, 0, 13.6)]])
    P[[2 * i + 1 for i in range(10)], 1] = [2.05 - .010 * z for z in P[[2 * i + 1 for i in range(10)], 2]]       # the face is one plane
    b.hull(P, 'rock', .03, hl=.14, angle=10, top=('moss', .55)); fy = lambda z: 2.05 - .010 * z
    def ribbon(pts, w, mat, tone=.1):
        pts = np.array(pts); t = np.gradient(pts, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; n = np.c_[-t[:, 1], t[:, 0]]; ww = np.array(w)[:, None] if np.ndim(w) else w; L, R = pts + n * ww / 2, pts - n * ww / 2
        for i in range(len(pts) - 1): q = [A(x, fy(z) + .09, z) for x, z in (L[i], L[i + 1], R[i + 1], R[i])]; nn = np.cross(q[1] - q[0], q[2] - q[0]); b.face(q if nn[1] > 0 else q[::-1], mat, tone, (0, 0, 1))
    b.layer = 'glow'; T = np.linspace(0, 1, 26); cx, cz = .45, 7.4
    ribbon([(cx + (.25 + 1.95 * t) * math.cos(t * 13.2), cz + (.25 + 1.95 * t) * math.sin(t * 13.2) * 1.08) for t in T], .16 + .26 * np.sin(T * math.pi) ** .5, 'teal')
    for i, (x, z, s) in enumerate(((.2, 3.9, .42), (.7, 10.9, .36), (-1.7, 4.4, .26), (2.3, 4.5, .26))): q = [(x + s * dx, z + s * 1.5 * dz) for dx, dz in ((0, 1), (.7, 0), (0, -1), (-.7, 0), (0, 1))]; ribbon([q[0], q[1]], .13, 'lav'); ribbon([q[1], q[2]], .13, 'lav'); ribbon([q[2], q[3]], .13, 'lav'); ribbon([q[3], q[4]], .13, 'lav')
    b.layer = 'main'
    for i in range(9): a = 90 + 40 * i + 20; s = b.rng.uniform(1.4, 2.6); rock(b, pol(7.6 + b.rng.normal(0, .4), a, s * .25), (s * 1.1, s * .9, s * (1.5 if i % 3 == 1 else .9)), ('rock', 'rockw')[i % 2])
    for p, h, r in ((pol(5.4, 40), 1.6, .9), (pol(6.0, 47), 1.0, .55), (pol(5.6, 215), 1.8, 1.0)): shroom(b, p, h, r, 'cap')
    S = [[pol(9.4, 20, -1, .4), pol(6.6, 24, .7, .9), [4.4, 1.6, 2.6, 1.0], [4.5, -1.0, 5.2, .85], [2.4, -2.9, 7.4, .75], [-1.6, -2.7, 9.2, .65], [-3.2, -.2, 10.8, .52], [-1.6, 2.1, 12.2, .42], [1.2, 1.6, 13.6, .28], [2.6, -.4, 14.4, .15]],
         [pol(9.6, 168, -1, .4), pol(6.8, 166, .7, 1.0), [-4.3, 1.4, 2.4, 1.05], [-4.3, -1.2, 5.0, .85], [-2.0, -2.9, 7.0, .7], [1.6, -2.7, 9.4, .6], [3.3, -.2, 11.0, .42], [2.6, 1.3, 12.2, .25]],
         [pol(9.6, 265, -1, .4), pol(6.4, 268, .6, .9), [-.4, -3.4, 2.6, .95], [.3, -2.9, 6.0, .7], [.8, -2.5, 9.2, .45]], [pol(8.8, 60, -1, .3), pol(6.4, 56, .5, .65), [3.4, 2.7, 1.4, .75], [4.3, 1.4, 2.6, .7]], [pol(9, 128, -1, .35), pol(6.4, 130, .5, .7), [-3.6, 2.5, 1.4, .8], [-4.3, 1.2, 2.6, .8]]]
    S += [[pol(9.2, 100, -1, .35), [-1.6, 5.4, .5, .7], [-2.6, 3.4, 1.3, .85], [-3.0, 2.5, 2.6, .7], [-1.2, 2.45, 3.0, .5], [1.0, 2.5, 2.4, .42], [3.0, 2.5, 2.7, .4], [4.1, 1.4, 4.0, .3]], [[4.0, .4, 5.0, .6], [3.9, 1.8, 6.6, .45], [3.0, 2.4, 9.2, .36], [1.2, 2.4, 11.6, .32], [-.6, 1.6, 13.2, .3], [-1.4, 0, 13.8, .2]]]
    w = wood('Wayfinder_Wood', S, 1900, voxel=.17, moss=.75, H=10, lump=.05); bv = bvh_of(w); k = Kit(44)
    ivy(k, bv, (4.4, 1.2, 2.6), (0, -.4, 1), 8, .9, seed=1); ivy(k, bv, (-3.2, 0, 10), (.5, .5, .5), 5, .8, seed=2)
    for p in ((.4, 0, 13.3), (-1.0, .4, 12.7), (1.7, -.5, 12.7)): tuft(k, p, 6, 1.2)
    hang(k, (-1.4, 2.4, 12.2), 2.2, 'ivy', .8); hang(k, (3.2, 1.6, 12.0), 2.6, 'ivy', .8)
    for p in ((-1.8, 2.2, 2.9), (1.6, 2.3, 2.6), (2.2, 2.2, 10.4)): tuft(k, p, 4, .8, up=Y * .7 + Z)
    for a, r in ((75, 9.2), (190, 8.4), (300, 9)): fern(k, pol(r, a, 0), 6, 1.9)
    return [w] + done(b, 'Wayfinder', floor=0, aod=1.8) + leaves(k, 'Wayfinder'), dict(col=[box((.4, 0, 6.4), (7.4, 4.6, 13))], lights=[light((.4, 3.8, 7.4), '8fe6dc', 16, .9)], spots=dict(Interact=(0, 7, 3), Swirl=(cx, fy(cz) + .1, cz)))

# ------------------------------------------------------------------ run
def hexrgb(c): return tuple(hexc(c) ** 2.2)
def build(names):
    for n in names:
        fresh(); r = D[n](); objs, meta = r; objs = [o for o in objs if o]
        [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o not in objs]
        meta['parts'] = {o.name: tris(o) for o in objs}; json.dump(meta, open(f'{OUT}/{n}.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{n}.blend'); print(n, sum(meta['parts'].values()), meta['parts'], flush=True)
def fixmats(o):
    if o.name.endswith('_Wood') or o.name.startswith('ElderRowan_Bark'): return
def shot(names, res=(900, 675), night=False, cams=((.55, 1, .32),)):
    from hubprops_core import pk
    for n in names:
        bpy.ops.wm.open_mainfile(filepath=f'{OUT}/{n}.blend'); obs = [o for o in bpy.data.objects if o.type == 'MESH']; P = np.vstack([coords(o.data) for o in obs]); lo, hi = P.min(0), P.max(0); lo[2] = 0; mid = (lo + hi) / 2; R = np.linalg.norm(hi - lo) / 2
        g = mesh_obj('g', [(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [(0, 1, 2, 3)]); m = bpy.data.materials.new('g'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (*hexrgb('4c6238'), 1); g.data.materials.append(m)
        x = lo[0] - 2.5
        for dz, s in ((1, (1, 2, 2)), (3, (1, 2, 2)), (4.6, (1.1, 1.1, 1.1))): bpy.ops.mesh.primitive_cube_add(size=1, location=(x, hi[1] * .6, dz)); o = bpy.context.object; o.scale = (s[1], s[0], s[2]); m2 = bpy.data.materials.get('d') or bpy.data.materials.new('d'); m2.use_nodes = True; m2.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.7, .6, .5, 1); o.data.materials.append(m2)
        for i, c in enumerate(cams):
            co = pk.stage(res, tuple(mid + unit(A(*c)) * R * 3.0), tuple(mid), lens=46, bg=(.03, .035, .08) if night else (.42, .52, .68), sun=.35 if night else 3.0, fill=.15 if night else .7, sunrot=(48, 8, 150), samples=16)
            for l in json.load(open(f'{OUT}/{n}.json')).get('lights', []): night and pk.point(l['p'], l['bright'] * 900, hexrgb(l['col']))
            bpy.context.scene.render.image_settings.file_format = 'JPEG'; pk.shoot(f'{W2}/{n}_{i}{"n" if night else ""}.jpg')
def tile(files, out, w=900, h=675, cols=2):
    from PIL import Image
    im = Image.new('RGB', (cols * w, -(-len(files) // cols) * h))
    for i, f in enumerate(files): im.paste(Image.open(f).convert('RGB').resize((w, h)), (i % cols * w, i // cols * h))
    im.save(out, quality=88)
if __name__ == '__main__':
    try: import hubprops2; hubprops2.register(D)
    except ImportError: pass
    c, a = sys.argv[1], sys.argv[2:]
    if c == 'atlas': AT.paint()
    if c == 'build': build(a or list(D))
    if c == 'shot': shot(a or list(D)); tile([f'{W2}/{n}_0.jpg' for n in a or list(D)], W2 + '/sheet.jpg')
    if c == 'pack': import hubprops_pack; hubprops_pack.pack(list(D))
