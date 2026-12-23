"""Ancient Guardian, the boss of the Enchanted Forest ("Rune Guardian" on the 2026-12-23 sheet): a golem of mossy blocks held
together by violet light, a crystal head under a wooden arch, two branches like antlers. Built at its size in the game."""
from parts import *
import parts

REACH = 7.
GLOWC = '#c07bff'
BONES = [
    ('Root', None, (0, 0, 14), (0, 1, 14)),
    ('Hips', 'Root', (0, 0, 14), (0, 0, 11)),
    ('Spine', 'Root', (0, 0, 15.2), (0, 0, 17)),
    ('Chest', 'Spine', (0, 0, 17.4), (0, 0, 24)),
    ('Head', 'Chest', (0, 1.6, 25.2), (0, 1.8, 29)),
    ('Halo', 'Chest', (0, -1.2, 25), (0, -1.2, 31)),
    ('Branch*', 'Chest', (6.0, -1.8, 24.2), (8.8, -1.8, 29.6)),
    ('Shoulder*', 'Chest', (6.6, 0, 23.0), (9.6, 0, 22.8)),
    ('Arm*', 'Chest', (8.6, 0, 22.0), (10.1, 0, 16.4)),
    ('Fore*', 'Arm*', (10.1, 0, 16.4), (11.3, .3, 9.6)),
    ('Hand*', 'Fore*', (11.3, .4, 9.6), (11.4, .5, 7.8)),
    ('Fing*', 'Hand*', (12.1, .4, 8.2), (12.0, .4, 6.6)),
    ('FingB*', 'Fing*', (12.0, .4, 6.6), (11.4, .4, 5.0)),
    ('Thumb*', 'Hand*', (9.9, 1.9, 8.6), (9.4, 2.4, 6.0)),
    ('HThigh*', 'Hips', (3.9, .1, 13.0), (5.6, 1.9, 8.2)),
    ('HShin*', 'HThigh*', (5.6, 1.9, 8.2), (6.7, -.4, 2.3)),
    ('HFoot*', 'HShin*', (6.7, -.4, 2.3), (6.8, 2.2, .8)),
    ('HToe*', 'HFoot*', (6.8, 2.2, .8), (6.8, 4.4, .6)),
    ('RockA', 'Root', (3.4, 4.4, 9.6), (3.4, 4.4, 10.6)),
    ('RockB', 'Root', (10.6, -5.4, 20.6), (10.6, -5.4, 21.6)),
    ('RockC', 'Root', (-10.8, -5.0, 25.4), (-10.8, -5.0, 26.4)),
    ('RockD', 'Root', (-5.2, -6.2, 11.2), (-5.2, -6.2, 12.2)),
    ('RockE', 'Root', (-15.4, 3.2, 21.4), (-15.4, 3.2, 22.4)),
    ('RockF', 'Root', (15.6, 2.6, 24.0), (15.6, 2.6, 25)),
]
skeleton = lambda: parts.skeleton(BONES)
B = Body()
STONE, JOINT, PLUM, MOSSY, SLATE, CRYST, HELM, SHIELD = 50, 51, 52, 53, 54, 55, 56, 57


def rock(c, h, seed=0, cut=.46, jit=.10, turn=(0, 0, 0), extra=(), taper=0.):
    """a rough block: box with its corners knocked off. taper > 0: narrower at the top"""
    from rig import rot
    r = np.random.default_rng(seed)
    P = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                k = 1 - taper * z
                for a in range(3):
                    q = A(x, y, z) * (1 + r.normal(0, jit, 3))
                    q[a] *= 1 - cut * r.uniform(.6, 1.3)
                    P.append(q * A(k, k, 1) * A(*h))
    P = np.array(P) @ rot(*turn).T + A(*c)
    return hull([*P, *[A(*e) for e in extra]])


def tube(path, radii, sides=6, ref=(0, 1, 0), seed=0, tip=.6):
    """a knotty branch along a path"""
    C = np.array(path, float)
    T = nz(np.gradient(C, axis=0))
    r = np.random.default_rng(seed)
    V, F, n = [], [], len(C)
    for i in range(n):
        a = nz(A(*ref) - T[i] * T[i].dot(A(*ref)))
        b = np.cross(T[i], a)
        for k in range(sides):
            g = 2 * math.pi * (k + .5 * (i % 2)) / sides
            V.append(C[i] + (a * math.cos(g) + b * math.sin(g)) * radii[i] * (1 + r.normal(0, .10)))
    for i in range(n - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            c, d = a + sides, b + sides
            F += [(a, b, d), (a, d, c)] if np.linalg.norm(V[a] - V[d]) < np.linalg.norm(V[b] - V[c]) else [(a, b, c), (b, d, c)]
    m = len(V)
    V += [C[0] - T[0] * radii[0] * .3, C[-1] + T[-1] * radii[-1] * tip]
    for k in range(sides):
        q = (n - 1) * sides
        F += [(m, (k + 1) % sides, k), (m + 1, q + k, q + (k + 1) % sides)]
    V, F = np.array(V), np.array(F)
    c = V[F].mean(1)
    near = C[np.linalg.norm(c[:, None] - C[None], axis=2).argmin(1)]
    X = V[F]
    if ((np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]) * (c - near)).sum(1) < 0).mean() > .5:
        F = F[:, ::-1]
    return V, F


R = lambda name, tag, bone, *a, mirror=True, boost=1., **k: B.add(name, rock(*a, **k), tag, [bone], mirror, boost=boost)
# ------------------------------------------------------------------ hips and waist
B.add('Pelvis', hull([(x * s, y, z) for x, y, z in ((3.7, 1.6, 15.2), (3.9, -1.6, 15.2), (2.2, 2.7, 15.0), (2.4, -2.6, 15.0), (3.3, 1.5, 13.2), (3.4, -1.7, 13.2), (1.2, 2.9, 12.4), (1.3, -2.8, 12.6), (.8, 1.9, 10.0), (.8, -1.8, 10.2), (.0, 2.5, 9.7)) for s in (1, -1)]), PLUM, ['Hips'])
B.add('Belt', hull([(x * s, y, z) for x, y, z in ((4.2, 1.6, 16.0), (4.3, -1.6, 16.0), (2.0, 3.2, 15.3), (2.4, -3.0, 16.0), (4.3, 1.6, 14.7), (4.4, -1.8, 14.7), (1.5, 3.3, 13.7), (2.4, -3.1, 14.8), (0, 3.6, 14.7), (0, 3.4, 13.1)) for s in (1, -1)]), MOSSY, ['Hips'])
B.add('Waist', loft([(0, .1, 14.9, 2.7, 2.1), (0, .1, 16.2, 3.0, 2.4), (0, .1, 17.6, 3.5, 2.7), (0, 0, 18.6, 3.9, 3.0)], 9, .04, 3, mirror_sym=True), JOINT, ['Spine', 'Chest'], power=3)
for z, w in ((16.3, 2.3), (17.6, 2.7)):
    B.add('Rib', rock((0, 2.0, z), (w, 1.0, .62), int(z)), PLUM, ['Spine'])
# ------------------------------------------------------------------ chest
B.add('Torso', loft([(0, .1, 17.2, 3.3, 2.5), (0, -.2, 19.2, 5.1, 3.7), (0, -.5, 21.6, 6.3, 4.7), (0, -.6, 23.7, 6.0, 4.6), (0, -.4, 25.2, 4.2, 3.2)], 10, .03, 5, cap=(.2, .4), mirror_sym=True), JOINT, ['Chest'])
B.add('Breast', hull([(2.3, 4.5, 24.7), (6.7, 3.0, 25.1), (7.3, 2.4, 21.9), (5.6, 3.4, 18.6), (3.0, 4.2, 18.9), (2.7, 5.3, 22.6), (3.9, 5.1, 21.2), (5.6, 4.6, 23.2), (2.4, 2.0, 25.7), (6.6, .4, 26.1), (7.4, .2, 21.8), (5.4, .6, 18.2), (3.0, 1.0, 18.4)]), MOSSY, ['Chest'], True)
B.add('PlateU', hull([(x * s, y, z) for x, y, z in ((2.9, 4.0, 25.2), (2.7, 4.3, 22.8), (0, 5.9, 21.3), (0, 5.3, 25.4), (1.5, 5.5, 24.2), (1.4, 5.6, 22.3), (2.6, 2.6, 25.6), (2.4, 2.8, 22.0)) for s in (1, -1)]), PLUM, ['Chest'])
B.add('PlateD', hull([(x * s, y, z) for x, y, z in ((2.9, 4.0, 21.7), (2.2, 3.5, 18.3), (0, 3.6, 17.0), (0, 5.5, 21.2), (1.6, 5.2, 20.8), (1.4, 4.7, 18.6), (2.7, 2.2, 21.8), (2.0, 2.0, 17.8)) for s in (1, -1)]), PLUM, ['Chest'])
B.add('Collar', hull([(x * s, y, z) for x, y, z in ((2.2, 3.7, 25.0), (1.9, 3.5, 26.2), (0, 4.4, 25.2), (3.0, .4, 26.6), (2.8, -1.8, 26.8), (3.2, 1.0, 25.0), (3.0, -2.2, 25.0), (0, -2.6, 26.8)) for s in (1, -1)]), STONE, ['Chest'])
B.add('Back', hull([(x * s, y, z) for x, y, z in ((3.1, -5.9, 23.6), (3.2, -5.8, 20.2), (1.6, -6.0, 24.8), (1.7, -5.9, 18.9), (5.6, -4.3, 24.8), (5.8, -4.2, 19.6), (2.6, -4.2, 26.3), (2.8, -4.0, 17.4), (6.4, -1.2, 25.0), (6.4, -1.2, 19.4)) for s in (1, -1)]), SLATE, ['Chest'])
B.add('BackMoss', hull([(2.6, -4.4, 26.6), (6.8, -3.4, 25.6), (7.1, -.6, 25.9), (3.0, -.8, 26.9), (6.0, -4.9, 24.0), (3.6, -5.3, 25.2), (6.9, -1.0, 23.8), (4.6, -2.6, 26.8)]), MOSSY, ['Chest'], True)


def gem(c, r, n, seed, bone, mirror=True):
    """a crystal set in the stone: flat hexagon with a raised middle"""
    n = nz(A(*n))
    s = nz(np.cross(n, A(.2, 1, .3)))
    t = np.cross(n, s)
    q = np.random.default_rng(seed)
    P = []
    for k in range(7):
        g = 2 * math.pi * k / 7
        d = s * math.cos(g) + t * math.sin(g)
        w = r * q.uniform(.82, 1.15)
        P += [A(*c) + d * w - n * r * .3, A(*c) + d * w * .62 + n * r * q.uniform(.34, .46)]
    B.add('Gem', hull(P), CRYST, [bone], mirror, boost=1.3)


gem((4.7, 1.0, 26.0), 1.9, (.1, .45, 1), 2, 'Chest')
gem((5.3, -3.2, 26.0), 1.3, (.25, -.6, 1), 7, 'Chest')
gem((2.75, 4.55, 23.3), .95, (.25, 1, .1), 5, 'Chest')
# ------------------------------------------------------------------ arms
B.add('Pauldron', hull([(6.9, 2.6, 24.9), (6.8, -2.8, 24.9), (8.4, 0, 26.6), (8.6, 3.5, 23.4), (8.6, -3.6, 23.4), (11.6, 2.6, 23.2), (11.6, -2.7, 23.2), (13.4, 0, 23.0), (12.6, 1.4, 21.2), (12.6, -1.6, 21.2), (7.4, 2.7, 20.8), (7.4, -2.8, 20.8), (10.6, 3.2, 21.0), (10.6, -3.2, 21.0), (10.2, 1.0, 25.4)]), MOSSY, ['Shoulder*'], True)
R('PauldronB', STONE, 'Shoulder*', (12.1, .6, 23.9), (1.1, 1.5, .8), 4, turn=(8, 0, 24))
R('PauldronC', STONE, 'Shoulder*', (9.4, -3.0, 22.0), (1.7, .9, 1.7), 9, turn=(0, 12, 0))
R('PauldronD', STONE, 'Shoulder*', (9.2, 3.1, 21.7), (1.6, .8, 1.3), 19, turn=(6, -14, 10))
R('ArmJ', JOINT, 'Arm*', (9.3, 0, 20.2), (1.6, 1.6, 1.6), 11)
R('ArmU', MOSSY, 'Arm*', (9.9, 0, 18.7), (2.0, 2.2, 2.0), 12, turn=(0, 0, -10), cut=.28)
gem((11.55, 1.75, 18.9), 1.75, (.8, .7, .1), 3, 'Arm*')
R('Elbow', JOINT, 'Fore*', (10.3, .1, 16.4), (1.35, 1.45, 1.35), 13)
B.add('Fore', hull([(10.9 + x, .3 + y, z) for x, y, z in ((-2.2, 1.3, 17.0), (-2.2, -1.5, 17.0), (-.6, 2.7, 17.2), (-.6, -2.8, 17.2), (1.7, 2.4, 17.9), (1.7, -2.6, 17.9), (2.7, 1.2, 17.2), (2.7, -1.3, 17.2), (-2.9, 1.9, 13.0), (-2.9, -2.0, 13.0), (-1.2, 3.7, 12.6), (-1.2, -3.7, 12.6), (3.4, 2.0, 13.2), (3.4, -2.1, 13.2), (1.6, 3.6, 13.0), (1.6, -3.7, 13.0), (-2.2, 1.6, 9.9), (-2.2, -1.7, 9.9), (-.7, 3.1, 9.5), (-.7, -3.1, 9.5), (2.0, 3.0, 9.3), (2.0, -3.1, 9.3), (3.4, 1.5, 9.6), (3.4, -1.6, 9.6))]), STONE, ['Fore*'], True)
R('ForeTop', MOSSY, 'Fore*', (10.9, .2, 17.0), (2.2, 2.5, .85), 21, turn=(0, 0, -14), cut=.3)
R('ForeIn', PLUM, 'Fore*', (8.1, .4, 13.2), (.7, 2.0, 2.2), 23, cut=.4)
B.add('Shield', hull([(14.0 + (.75 if k % 2 else .0) * 0 + o, .3 + r * math.cos(math.pi * (j + .5) / 4), 13.3 + r * 1.12 * math.sin(math.pi * (j + .5) / 4)) for k, (o, r) in enumerate(((.0, 2.9), (.75, 2.55))) for j in range(8)]), SHIELD, ['Fore*'], True, boost=1.2)
R('Palm', JOINT, 'Hand*', (11.3, .4, 8.6), (1.9, 2.4, 1.2), 14, cut=.3)
for i in range(4):
    y = -1.65 + i * 1.32
    R('Finger', PLUM, 'Fing*', (12.35 - .1 * abs(i - 1.5), y, 7.0), (.78, .60, 1.05), 30 + i, turn=(0, 0, 6), cut=.26)
    R('FingerB', STONE, 'FingB*', (11.95 - .1 * abs(i - 1.5), y, 5.4), (.70, .56, .98), 40 + i, turn=(0, 0, 26), cut=.28)
R('Thumb', PLUM, 'Thumb*', (9.75, 2.3, 7.9), (.75, .78, 1.05), 35, turn=(14, 0, -8), cut=.28)
R('Thumb', STONE, 'Thumb*', (9.85, 2.9, 6.3), (.66, .70, .92), 36, turn=(4, 0, 16), cut=.3)
# ------------------------------------------------------------------ legs
R('HipJ', JOINT, 'HThigh*', (3.9, .1, 12.7), (1.5, 1.7, 1.5), 15)
R('Thigh', STONE, 'HThigh*', (4.9, .6, 10.9), (2.35, 2.6, 2.35), 16, turn=(-6, 0, -20), cut=.30)
R('KneeJ', JOINT, 'HShin*', (5.7, .8, 8.1), (1.35, 1.4, 1.3), 17)
B.add('Shin', hull([(6.4 + x, -.3 + y, z) for x, y, z in ((-1.7, 1.5, 8.0), (1.5, 1.5, 8.3), (-1.7, -1.5, 7.6), (1.5, -1.5, 7.9), (-2.0, 1.9, 5.0), (2.1, 1.8, 5.2), (-2.0, -2.2, 5.0), (2.1, -2.1, 5.2), (-2.9, 1.4, 1.5), (3.1, 1.4, 1.5), (-1.8, 2.9, 1.6), (2.0, 2.9, 1.6), (-2.8, -2.4, 1.5), (3.0, -2.4, 1.5), (-1.4, -3.5, 1.6), (1.6, -3.5, 1.6))]), STONE, ['HShin*'], True)
R('Kneecap', PLUM, 'HShin*', (5.8, 2.0, 7.9), (1.35, .75, 1.75), 18, turn=(-10, 0, -4), cut=.4)
R('ShinMoss', MOSSY, 'HShin*', (6.7, .9, 3.0), (2.5, 2.3, 1.1), 24, turn=(8, 0, 4), cut=.35)
R('Heel', SLATE, 'HFoot*', (6.8, -.4, 1.12), (2.9, 3.0, 1.0), 25, cut=.30)
for i in range(4):
    R('Toe', PLUM if i % 2 else STONE, 'HToe*', (4.75 + i * 1.38, 3.3 + (.5 if i in (1, 2) else 0), .92), (.68, 1.45, .92), 50 + i, cut=.30)
# ------------------------------------------------------------------ head: a crystal in a stone hood
HC = A(0, 1.9, 27.6)
hp = lambda x, y, z: HC + A(x, y, z)
B.add('Face', hull([hp(x * s, y, z) for x, y, z in ((1.15, .9, 1.6), (1.25, 1.0, .3), (.95, 1.35, -.9), (.45, 1.35, -2.1), (.0, 1.75, .6), (0, 1.8, -.7), (.6, 1.4, 1.9), (1.3, -.8, 1.6), (1.2, -.9, -1.0), (.5, -.6, -2.2)) for s in (1, -1)]), CRYST, ['Head'], boost=2.)
B.add('Hood', hull([hp(x * s, y, z) for x, y, z in ((.7, 2.0, 1.55), (1.45, 1.3, 1.35), (1.75, -.2, 1.2), (1.5, -1.6, 1.0), (.6, 1.4, 2.7), (1.1, -.2, 3.1), (.8, -1.5, 2.6), (1.25, -1.7, -1.9), (0, 2.25, 1.75), (0, .4, 3.35)) for s in (1, -1)]), HELM, ['Head'], boost=1.6)
B.add('Cheek', hull([hp(*p) for p in ((1.2, .9, 1.4), (1.85, -.2, 1.3), (1.2, 1.15, -.3), (1.75, .0, -.7), (1.1, .9, -1.3), (1.5, -1.0, -.9), (1.65, -1.2, 1.2), (1.0, .2, 1.4), (1.0, .2, -1.2))]), HELM, ['Head'], True, boost=1.6)
B.add('Chin', hull([hp(x * s, y, z) for x, y, z in ((.8, 1.5, -1.7), (.9, .4, -1.8), (.5, 1.75, -2.4), (.6, .4, -2.8), (0, 1.9, -1.9)) for s in (1, -1)]), HELM, ['Head'], boost=1.4)
face = merged(B, 'Face', 'Hood', 'Cheek', 'Chin')
FU, FV = (-1, 0, 0), (0, 0, 1)
for s in (1, -1):
    B.add('Visor', decal(face, [([(.18 * s, .62), (.98 * s, 1.0)], .19)], HC, FU, FV, out=.10, step=.2), GLOW, ['Head'])
B.add('Visor', decal(face, [([(0, .45), (0, -1.45)], .13)], HC, FU, FV, out=.08, step=.3), GLOW, ['Head'])
# ------------------------------------------------------------------ wood
ARCH = [(3.1, -1.4, 24.6), (3.6, -1.6, 26.8), (3.4, -1.7, 29.0), (1.3, -1.7, 31.3)]
B.add('Arch', tube(ARCH, (.75, .62, .60, .62), 6, seed=2), WOOD, ['Halo'], True)
B.add('Arch', tube([(3.3, -1.7, 28.4), (4.5, -1.5, 29.3), (4.7, -1.4, 30.6)], (.42, .32, .20), 5, seed=6), WOOD, ['Halo'], True)
R('ArchTop', STONE, 'Halo', (0, -1.7, 31.9), (1.7, 1.05, .95), 26, mirror=False, cut=.3)
for path, rad, sd in (([(5.4, -2.0, 23.6), (7.3, -2.4, 25.8), (9.2, -2.3, 28.0), (9.3, -1.9, 30.4), (7.9, -1.5, 32.6), (6.9, -1.2, 35.0)], (1.05, 1.0, .86, .74, .60, .36), 3),
                      ([(9.1, -2.2, 28.6), (11.0, -1.9, 29.4), (12.0, -1.5, 31.2), (11.7, -1.3, 32.8)], (.62, .54, .42, .24), 4), ([(8.1, -1.6, 32.2), (9.4, -.8, 33.7), (9.6, -.4, 35.4)], (.46, .36, .20), 5), ([(7.6, -2.4, 26.2), (7.2, -3.6, 28.0), (7.7, -4.2, 29.8)], (.50, .38, .20), 8)):
    B.add('Branch', tube(path, rad, 6, ref=(.1, 1, .1), seed=sd), WOOD, ['Branch*'], True)
# moss that hangs over the edges
for a, b, n, w, bn in (((8.8, 3.4, 23.6), (9.2, 3.9, 20.0), (0, 1, 0), .8, 'Shoulder*'), ((11.4, 2.6, 23.2), (12.2, 2.9, 19.9), (.4, 1, 0), .7, 'Shoulder*'), ((12.9, -.8, 22.6), (13.6, -1.0, 19.6), (1, 0, 0), .8, 'Shoulder*'), ((9.4, -3.8, 23.0), (9.6, -4.3, 19.6), (0, -1, 0), .9, 'Shoulder*'),                        ((11.4, 3.2, 16.8), (11.7, 4.2, 14.0), (0, 1, .1), .8, 'Fore*'), ((10.2, -3.0, 16.9), (10.4, -4.1, 13.6), (0, -1, .1), .9, 'Fore*'), ((8.0, 2.9, 3.6), (8.6, 3.4, 1.1), (.5, 1, 0), .7, 'HShin*')):
    B.add('Hang', lock(a, b, n, w, .22, .05, .3), LEAF, [bn], True)
# stones that float round it
for n, c, h, s in (('RockA', (3.4, 4.4, 9.6), (.75, .7, 1.25), 60), ('RockB', (10.6, -5.4, 20.6), (.9, .85, 1.15), 61), ('RockC', (-10.8, -5.0, 25.4), (1.0, .9, 1.2), 62), ('RockD', (-5.2, -6.2, 11.2), (.75, .8, 1.3), 63), ('RockE', (-15.4, 3.2, 21.4), (.7, .75, .9), 64), ('RockF', (15.6, 2.6, 24.0), (.65, .6, .95), 65)):
    B.add('Rock', rock(c, h, s, cut=.5), STONE, [n])
# ------------------------------------------------------------------ runes
oval = lambda r, k, a0, a1, c=(0, 0), sq=1.: [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / k)), c[1] + sq * r * math.sin(math.radians(a0 + (a1 - a0) * i / k))) for i in range(k + 1)]
FR = [([(0, 25.0), (1.75, 23.9), (0, 22.0), (-1.75, 23.9), (0, 25.0)], .19), ([(0, 24.45), (.62, 23.55), (0, 22.85), (-.62, 23.55), (0, 24.45)], .17),
      ([(0, 20.35), (.75, 21.05), (1.75, 20.7), (1.85, 19.5), (1.0, 18.3), (0, 17.75)], .20), ([(0, 20.35), (-.75, 21.05), (-1.75, 20.7), (-1.85, 19.5), (-1.0, 18.3), (0, 17.75)], .20), ([(-.95, 19.95), (-.75, 19.1), (0, 18.65), (.75, 19.1), (.95, 19.95)], .17), ([(0, 19.75), (0, 19.2)], .22)]
B.add('Rune', decal(merged(B, 'PlateU', 'PlateD', 'Breast'), FR, (0, 0, 0), FU, FV, out=.12, step=.5), GLOW, ['Chest'])
c0 = (0, 21.9)
BK = [(oval(2.45, 6, 12, 78, c0), .20), (oval(2.45, 6, 102, 168, c0), .20), (oval(2.45, 6, 192, 258, c0), .20), (oval(2.45, 6, 282, 348, c0), .20), (oval(.95, 4, 90, 450, c0), .20), ([(0, 25.2), (0, 23.3)], .15), ([(0, 20.5), (0, 18.4)], .15), ([(1.5, 21.9), (2.9, 21.9)], .13), ([(-1.5, 21.9), (-2.9, 21.9)], .13)]
B.add('Rune', decal(merged(B, 'Back'), BK, (0, 0, 0), (1, 0, 0), FV, out=.12, step=.5), GLOW, ['Chest'])
SHR = [(oval(1.75, 8, 22.5, 292.5, (.3, 13.3), 1.12), .22), (oval(.72, 4, 90, 450, (.3, 13.3), 1.2), .22), ([(1.0, 11.9), (1.75, 12.4)], .16)]
B.add('Rune', decal(merged(B, 'Shield'), SHR, (12, 0, 0), (0, 1, 0), FV, out=.10, step=.5), GLOW, ['Fore*'], True)

for p in B.parts:
    p['V'][:, 2] = np.maximum(p['V'][:, 2], 0)

# ------------------------------------------------------------------ paint
RS = ramp('45423a 716a5a a0967f')          # sunlit stone
RP = ramp('3d3838 645c58 8f8478')          # chest and fingers: plum grey
RJ = ramp('241f28 3b343f 5a505b')          # joints, in the dark
RL = ramp('35373f 54565e 82838a')          # slate back
RM = ramp('2c3d1a 4a6327 749040')          # moss
RM2 = ramp('3d4a29 667441 98a35f')
RW = ramp('3a2622 654339 957062')          # wood
RC = ramp('7a3fc4 b67bf2 f3dcff')          # crystal
RH = ramp('3a3448 5d5670 8f88a6')          # hood
RV = ramp('4a3270 7d55ad b48fe0')          # light on the stone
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
    out = np.repeat(RS[None], n, 0)
    fl = np.zeros(n)

    def lay(m, c):
        out[m] = c
    for t, c in ((PLUM, RP), (JOINT, RJ), (SLATE, RL), (SHIELD, RP), (HELM, RH), (CRYST, RC), (WOOD, RW), (LEAF, RM), (MOSSY, RP)):
        lay(tag == t, c)
    big, mid, fine = vnoise(P, 3.1, 4), vnoise(P, 1.3, 8), vnoise(P, .45, 6)
    # moss grows on what looks up and spills over the edges in hard-edged patches
    stony = (tag == STONE) | (tag == PLUM) | (tag == SLATE) | (tag == MOSSY)
    want = np.where(tag == MOSSY, .60, np.where(tag == STONE, .30, .16)) + .34 * np.clip(N[:, 2], -.6, 1)
    grow = .55 * big + .33 * mid + .12 * fine
    ms = stony & (grow < want - .02)
    lay(ms, RM)
    lay(ms & (grow < want - .24), RM2)
    lay((tag == LEAF) & (fine > .52), RM2)
    # weathering: pale worn patches, dark cracks
    bare = (stony | (tag == SHIELD)) & ~ms
    w = bare & (vnoise(P, 1.9, 21) > .66)
    out[w] = out[w] * .82 + A(.80, .76, .72) * .18
    cr = bare & (np.abs(vnoise(P, 2.3, 31) - .5) < .012)
    out[cr] *= .62
    wd = tag == WOOD
    g = wd & (saw(vnoise(P * A(1, 1, .28), .55, 3) * 3) > .80)
    out[g] *= .74
    c = tag == CRYST
    lay(c & (mid > .60), ramp('9a5be0 d3a6ff ffffff'))
    # the light of the runes on the stone round them
    f = ((tag == PLUM) | (tag == MOSSY)) & (N[:, 1] > .2) & (P[:, 1] > 2.5) & (P[:, 2] > 16.5) & (np.abs(P[:, 0]) < 5)
    b = (tag == SLATE) & (N[:, 1] < -.3)
    s = tag == SHIELD
    for m, u, st in ((f, P[:, 0], FR), (b, P[:, 0], BK), (s, P[:, 1], SHR)):
        if m.any():
            d = np.min([dist(u[m], P[m, 2], q[0]) for q in st], 0)
            k = (np.clip(1 - d / 1.25, 0, 1) ** 1.2 * .8)[:, None, None]
            out[m] = out[m] * (1 - k) + RV[None] * k
    lay(tag == GLOW, flat3('c07bff'))
    fl[tag == GLOW] = 1
    return out, fl
