"""Mutated Squirrel animation. Rest = sitting up, hands at the chest. It bounds along under a heavy wooden tail that lags behind."""
from quad import *
import squirrel

FX, FY, HX, HY, HZ = .42, .62, .84, .02, .15
TZ = HZ
HAND = A(.46, .74, 1.02)
PZ = .12                                        # hand joint over the ground when it is planted
TB = [f'Tail{i}' for i in range(1, 7)]


def rig(sk):
    legs = {k + s: tuple(b + s for b in n) for k, n in (('F', ('FArm', 'FLeg', 'FFoot', 'FToe')), ('H', ('HThigh', 'HShin', 'HFoot', 'HToe'))) for s in 'RL'}
    return Rig(sk, legs, [(TB, 900, 46), (['BranchA'], 420, 17), (['BranchB'], 420, 17)] + [([f'Ear{s}'], 420, 24) for s in 'RL'])


def P(**k):
    """rest pose with parts replaced. hands = (ahead, up, tilt, wider) from the chest, riding with the body unless `front` plants them:
    front = (y, z, palm angle, x) in the world; hind = (ahead, up, foot pitch, wider)"""
    p = dict(root=A(0, 0, 0), feet={HR: ((HX, HY, HZ), 0, 0, 0), HL: ((-HX, HY, HZ), 0, 0, 0)}, move={}, aim={})
    k.setdefault('hands', (0, 0, 0))
    for n, v in k.items():
        if n in ('move', 'aim'):
            p[n] = {**p[n], **v}
        elif n == 'root':
            p[n] = A(*v)
        elif n == 'rootrot':
            p['Root'] = rot(*v)
        elif n == 'ears':
            for d, e in (('L', -1), ('R', 1)):
                a = v[d] if isinstance(v, dict) else v
                p['Ear' + d] = rot(a[0], 0, a[1] * e)
        elif n == 'jaw':
            p['Jaw'] = rot(-v)
        elif n == 'tail':                          # bend shared by the lower, middle and upper trunk: (pitch, yaw, roll) each
            for b, a in zip(TB, [v[0], v[0], v[1], v[1], v[2], v[2]]):
                p[b] = rot(*(x / 2 for x in a))
        elif n == 'hind':
            for d, e in (('L', -1), ('R', 1)):
                a = v[d] if isinstance(v, dict) else v
                p['feet']['H' + d] = ((e * (HX + (a[3] if len(a) > 3 else 0)), HY + a[0], HZ + a[1]), a[2], a[2] * (.8 if a[2] < 0 else 1), 0)
        elif n not in ('front', 'hands', 'plant', 'feet'):
            p[n] = rot(*v)
    # hands follow the chest
    R, O = np.eye(3), p['root'].copy()
    at = {'Root': A(0, -.35, 1.25), 'Spine': A(0, -.35, 1.3), 'Chest': A(0, -.05, 1.8)}
    W, last = at['Root'] + O, 'Root'
    R = p.get('Root', np.eye(3))
    for b in ('Spine', 'Chest'):
        W = W + R @ (at[b] - at[last])
        R = R @ p.get(b, np.eye(3))
        last = b
    pitch = math.degrees(math.asin(max(-1, min(1, R[2, 1]))))
    for d, e in (('L', -1), ('R', 1)):
        a = k['hands'][d] if isinstance(k['hands'], dict) else k['hands']
        h = HAND * A(e, 1, 1) + A(e * (a[3] if len(a) > 3 else 0), a[0], a[1])
        c = W + R @ (h - at['Chest'])
        c[2] = max(c[2], PZ)
        t = tuple(c), pitch * .8 + a[2], pitch * .8 + a[2], 0
        f = k.get('front')
        if f is not None:
            f = f[d] if isinstance(f, dict) else f
            m = f[4] if len(f) > 4 else 1.           # how far it is on its way to the ground
            c = A(*t[0]) * (1 - m) + A(e * (FX + f[3]), FY + f[0], PZ + f[1]) * m
            t = tuple(c), t[1] * (1 - m) + f[2] * .25 * m, t[2] * (1 - m) + f[2] * m, 0
        p['feet']['F' + d] = t
    if 'feet' in k:
        p['feet'].update(k['feet'])
    return p


def lids(p, k):
    if k > .02:
        p['move'] = {**p['move'], 'Lid': A(0, .25 * k, 0)}
    return p


def idle(t):
    """6 s: quick looks left and right, wrings its hands, nibbles, the tail sways like a tree in the wind"""
    b = sin(TAU * t / 1.5)
    s, s2 = sin(TAU * t / 6), sin(TAU * t / 3 + 1)
    yaw = F1(t, (0, 0), (.7, 0), (.86, 34), (1.7, 31), (1.86, -20), (2.5, -22), (2.68, 0), (4.4, 0), (4.56, -38), (5.3, -36), (5.5, 0), (6, 0))
    nod = F1(t, (0, 0), (.8, 4), (1.7, 0), (2.7, -10), (4.2, -9), (4.5, 6), (5.3, 5), (5.6, 0), (6, 0))
    nb = ease((t - 2.75) / .25) * (1 - ease((t - 4.05) / .2))
    w = sin(TAU * 7 * t) * nb
    p = P(root=(0, 0, .015 * b), Spine=(1.2 * b, 0, 0), Chest=(1.4 * b, yaw * .08, 0), Head=(-b + nod + 1.5 * w, yaw, yaw * .14), hands=dict(R=(.10 * nb + .02 * b, .42 * nb + .05 * w, 24 * nb, -.24 * nb), L=(.10 * nb + .02 * b, .42 * nb - .05 * w, 24 * nb, -.24 * nb)),
          ears=dict(L=(16 * bump(t, 1.2, .22) + 14 * bump(t, 3.4, .2), 0), R=(16 * bump(t, 4.9, .22), 0)), jaw=1 + 3 * nb * (1 + sin(TAU * 7 * t)), tail=((1.5 * s2, 0, 3 * s), (1.5 * s2, 3 * s, 3 * s), (2 * s2, 4 * s, 3 * s)), BranchA=(2 * s2, 4 * s, 0), BranchB=(3 * s, 0, 4 * s2))
    return lids(p, wave_blink(t, .78, 1.78, 2.6, 4.48, 5.4))


STRIDE = dict(walk=4.6, run=11.0)
WD, WF_ = .44, .30
WH = cyc(stance(WD, STRIDE['walk'] * WD, 6, -44) + [(.57, -.95, .36, -58), (.72, .05, .42, -30), (.87, .95, .26, 6)])
WF = cyc([(WF_ * k, STRIDE['walk'] * WF_ * (.5 - k), h, f) for k, h, f in ((0, 0, 84), (.25, 0, 78), (.5, 0, 70), (.75, .02, 54), (1, .14, 26))] + [(.45, -.85, .32, 4), (.63, .05, .46, 20), (.84, .95, .30, 60)])


def feet(t, rows, touch, duty, y0, x):
    f = {}
    for n, at in touch.items():
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        u = (t - at) % 1
        y, z, a = rows[0 if fr else 1](u)
        if fr:
            f[n] = ((s * (FX + x[0]), y0[0] + y, PZ + max(z, 0)), a * .25 - 10, a, 0)
        else:
            air = ease((u - duty * .8) / .1) * (1 - ease((u - .88) / .12))
            f[n] = ((s * (HX + x[1]), y0[1] + y, HZ + max(z, 0)), a, a * .7 * air, 0)
    return f


def walk(t):
    """an easy hop on all fours"""
    c = lambda at, k=1: cos(TAU * k * (t - at))
    return P(root=(0, .06 * c(.6), .06 + .17 * c(.50)), rootrot=(-44 + 7 * c(.50), 0, 0), Hips=(4 * c(0), 0, 0), Spine=(-2 - 6 * c(.02), 0, 0), Chest=(4 - 4 * c(.05), 0, 0), Head=(38 - 6 * c(.62), 0, 0), feet=feet(t, (WF, WH), {HL: 0, HR: .03, FR: .52, FL: .60}, WD, (.80, -.20), (0, -.12)),
             ears=(10 + 6 * c(.5), 0), tail=((20 - 5 * c(.55), 0, 0), (6 - 4 * c(.62), 0, 0), (0 - 5 * c(.70), 0, 0)))


RD = .17
RH = cyc(stance(RD, STRIDE['run'] * RD, 8, -52) + [(.27, -2.05, .45, -78), (.39, -2.35, .74, -92), (.54, -1.25, .58, -68), (.69, .45, .36, -28), (.83, 1.40, .34, 4), (.93, 1.30, .18, 12)])
RF = cyc([(.12 * k, STRIDE['run'] * .12 * (.5 - k), h, f) for k, h, f in ((0, 0, 84), (.25, 0, 78), (.5, 0, 70), (.75, .03, 50), (1, .16, 20))] + [(.24, -1.25, .55, -20), (.38, -.85, .95, -14), (.54, .15, 1.25, 20), (.68, 1.20, 1.35, 60), (.81, 1.75, 1.10, 88), (.92, 1.35, .42, 90)])


def run(t):
    """long flat bounds, body folding and stretching"""
    c = lambda at, k=1: cos(TAU * k * (t - at))
    g = c(.92)
    return P(root=(0, .10 * c(.3), .26 + .26 * c(.36) + .08 * c(.36, 2)), rootrot=(-58 + 11 * c(.17), 0, 0), Hips=(16 * g + 2, 0, 0), Spine=(-12 * g, 0, 0), Chest=(-8 * g + 2, 0, 0), Head=(50 - 8 * c(.24), 0, 0), feet=feet(t, (RF, RH), {HL: 0, HR: .04, FR: .47, FL: .57}, RD, (.85, -.25), (-.05, -.22)),
             ears=(34 + 8 * c(.55), 0), jaw=3, tail=((34 - 5 * c(.45) - 6 * g, 0, 0), (12 - 5 * c(.55), 0, 0), (2 - 8 * c(.65), 0, 0)), BranchA=(14, 0, 0), BranchB=(18, 0, 0))


# ------------------------------------------------------------------ attacks
def spin_wind(t):
    """tail_cyclone .9: crouches, twists away and lowers the trunk behind it until it sweeps the grass"""
    K = track([0, .24, .62, .82, .90])(t)
    k = float(K(0, .45, 1, 1, 1))
    s = sin(TAU * 8 * t) * k
    return P(root=(.03 * s, 0, float(K(0, -.10, -.06, -.10, 0))), rootrot=(float(K(0, -8, -14, -16, -12)), float(K(0, -18, -56, -64, -20)), 0), Chest=(0, float(K(0, -6, -18, -20, -4)), 0), Head=(float(K(0, 4, 10, 12, 8)), float(K(0, 14, 52, 58, 20)), 0), hands=(-.05 * k, .10 * k, 0, .25 * k), hind=(0, 0, 0, .12 * k),
             tail=((float(K(0, 14, 48, 54, 56)), float(K(0, 0, -14, -20, 0)), 0), (float(K(0, 4, 16, 18, 18)), float(K(0, 0, -14, -20, 0)), 0), (float(K(0, 0, 14, 18, 20)), 0, 0)), ears=(-24 * k, 6 * k), jaw=1 + 9 * k)


def spin(t):
    """2.0: four and a half fast turns on its hind feet, the trunk stretched out flat"""
    yaw = -20 + 360 * 5 * (.12 * ease(t / .5) + .88 * t / 2) + 0
    yaw = -20 + (1800 + 20) * (t / 2)
    b = sin(TAU * 5 * t / 2)
    r = math.radians(yaw)
    f = {}
    for n, s in ((HR, 1), (HL, -1)):
        lift = max(0, sin(TAU * 5 * t / 2 + (0 if s > 0 else pi))) * .28
        x, y = s * (HX + .05), HY
        # the feet turn about the body's axis
        cx, cy = 0, -.35
        dx, dy = x - cx, y - cy
        f[n] = ((cx + dx * cos(r) - dy * sin(r), cy + dx * sin(r) + dy * cos(r), HZ + .10 + lift), 0, 0, yaw)
    p = P(root=(0, 0, .16 + .06 * b), rootrot=(-13, yaw, 5 * b), Head=(6, 16, 0), hands=(.10, .30, 30, .45), tail=((58, 14, 0), (20, 14, 0), (22, 10, 0)), ears=(-10, 26), jaw=12, BranchA=(10, -16, 0), BranchB=(10, -16, 0))
    for n in (FR, FL):
        a = p['feet'][n]
        p['feet'][n] = (a[0], a[1], a[2], yaw)
    p['feet'].update(f)
    return p


def dizzy(t):
    """2.2: stumbles out of the turn, head circling, sits down and shakes it off"""
    k = 1 - ease((t - 1.5) / .5)
    e = 1 - ease(t / .3)
    w = TAU * 1.1 * t
    sh = 20 * sin(TAU * 6 * (t - 1.62)) * bump(t, 1.62, .42)
    lx, ly = max(0, sin(w)) * .22 * k, max(0, -sin(w)) * .22 * k
    p = P(root=(.24 * sin(w) * k, .10 * cos(w) * k, -.08 * k), rootrot=(-6 * k + 5 * cos(w) * k - 7 * e, 28 * e, 9 * sin(w) * k), Chest=(3 * cos(w + .6) * k, 0, 5 * sin(w + .6) * k), Head=(14 * cos(w + 1) * k + 4 * k, 12 * sin(w + 1) * k + sh, 16 * sin(w + 1) * k + sh * .3), hands=dict(R=(.1 * k, .25 * k * (1 + sin(w)) / 2, 0, .30 * k), L=(.1 * k, .25 * k * (1 - sin(w)) / 2, 0, .30 * k)),
          hind=dict(R=(0, lx, 0, .12 * k), L=(0, ly, 0, .12 * k)), tail=((58 * e + 14 * k * (1 - e), 0, 10 * sin(w - .8) * k), (20 * e + 6 * k, 0, 8 * sin(w - 1.2) * k), (20 * e, 0, 8 * sin(w - 1.6) * k)), ears=(20 * k, 20 * k), jaw=8 * k + 1)
    return lids(p, max(.42 * k, wave_blink(t, .9, 1.6)))


def slam_wind(t):
    """branch_swipe .85: leans back under the trunk, hops up and throws the whole tree over its head: it lands at .85"""
    K = track([0, .20, .42, .56, .70, .85])(t)
    a = float(K(0, 0, 0, .8, 1, 1))
    z = float(K(0, -.16, -.12, 1.35, 2.35, 2.0))
    pit = float(K(0, 8, 14, -20, -92, -132))
    k = float(K(0, .6, 1, 1, .8, .6))
    f = dict(R=(float(K(0, .1, .1, .2, -.2, -.5)), float(K(0, 0, 0, .75, 1.75, 2.45)), float(K(0, 0, 0, -40, -70, -92))), L=(float(K(0, .1, .1, .1, -.3, -.6)), float(K(0, 0, 0, .65, 1.65, 2.35)), float(K(0, 0, 0, -40, -70, -92))))
    return P(root=(0, float(K(0, -.10, -.14, .15, .20, .10)), z), rootrot=(pit, 0, 0), Spine=(float(K(0, 4, 8, -4, -14, -12)), 0, 0), Chest=(float(K(0, 4, 8, -4, -12, -8)), 0, 0), Head=(float(K(0, -8, -12, 8, 6, 0)), 0, 0), hands=(.12 * k, .40 * k, 30 * k, .20 * k), hind=f,
             tail=((float(K(0, 14, 26, 24, -4, -30)), 0, 0), (float(K(0, 6, 14, 16, -4, -16)), 0, 0), (float(K(0, 4, 10, 14, 6, 4)), 0, 0)), ears=(-26 * k, 4 * k), jaw=1 + 12 * k)


def slam_hit(t):
    """.9: the trunk hits, bounces, swings back up and the squirrel drops onto its feet"""
    K = track([0, .07, .18, .36, .52, .66, .90])(t)
    z = float(K(2.0, 1.85, 1.92, 1.25, -.08, -.14, 0))
    pit = float(K(-132, -142, -130, -48, 6, 3, 0))
    f = (float(K(-.55, -.6, -.55, -.1, 0, 0, 0)), float(K(2.4, 2.4, 2.35, 1.0, 0, 0, 0)), float(K(-92, -96, -90, -44, 0, 0, 0)))
    s = float(K(1, 1, .9, .4, .1, 0, 0))
    return P(root=(0, float(K(.10, .12, .10, .05, 0, 0, 0)), z), rootrot=(pit, 0, 0), Spine=(-12 * s, 0, 0), Chest=(-8 * s, 0, 0), Head=(float(K(0, 6, -4, 10, -8, -3, 0)), 0, 0), hands=(.10 * s, .3 * s, 20 * s, .22 * s), hind=f,
             tail=((float(K(-30, -18, -24, 6, 20, 8, 0)), 0, 0), (float(K(-16, 0, -6, 6, 12, 5, 0)), 0, 0), (float(K(4, 16, 4, 6, 6, 0, 0)), 0, 0)), ears=(float(K(-26, 30, 10, -20, 20, 0, 0)), 0), jaw=float(K(13, 14, 8, 4, 2, 1, 1)))


def nip(t):
    """nip .45 + .3: draws back, snaps forward with its front teeth, hands grab"""
    K = track([0, .20, .34, .45, .54, .75])(t)
    k = float(K(0, .6, 1, 1, .8, 0))
    return P(root=(0, float(K(0, -.16, -.22, .55, .45, 0)), float(K(0, -.08, -.10, .16, .06, 0))), rootrot=(float(K(0, 8, 10, -30, -24, 0)), 0, 0), Chest=(float(K(0, 5, 7, -10, -8, 0)), 0, 0), Head=(float(K(0, -8, -8, 26, 18, 0)), 0, float(K(0, 5, 8, -10, -6, 0))), hands=(float(K(0, -.05, 0, .45, .35, 0)), float(K(0, .2, .35, .50, .3, 0)), 30 * k, .10 * k), jaw=float(K(1, 14, 28, 0, 0, 1)),
             ears=(-28 * k, 0), tail=((float(K(0, -4, -6, 22, 18, 0)), 0, 0), (float(K(0, -4, -6, 8, 8, 0)), 0, 0), (0, 0, 0)))


def winded(t):
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.03 * c, 0, -.10 + .03 * b), rootrot=(-12 + b, 0, 1.5 * c), Spine=(-3 + 1.5 * b, 0, 0), Chest=(-4 + 2.5 * b, 0, 0), Head=(4 + 4 * b, 0, 3 * c), hands=(.05, -.22, 0, .10), ears=(26 + 3 * b, 22), jaw=11 + 5 * b, tail=((16 + b, 0, 3 * c), (6, 0, 3 * c), (-6, 0, 3 * c)))
    return lids(p, max(.34, wave_blink(t, .55)))


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    return lids(P(root=(.05 * k, -.24 * k, -.06 * k), rootrot=(10 * k, 8 * k, 6 * k), Chest=(6 * k, 0, 0), Head=(float(K(0, 16, -8, -3, 0)), 8 * k, -12 * k), hands=(.1 * k, .4 * k, 30 * k, .15 * k), ears=(40 * k, 14 * k), jaw=1 + 16 * k, tail=((-10 * k, 0, 0), (-6 * k, 0, 0), (-8 * k, 0, 0))), k)


def death(t):
    """1.4: the tree gets too heavy: it sways, falls on its side, the branches settle"""
    K = track([0, .16, .48, .82, .97, 1.4])(t)
    ro = float(K(0, -8, 20, 86, 81, 83))
    f = float(K(0, 0, .3, 1, 1, 1))
    x, z = float(K(0, 0, .25, .75, .80, .80)), float(K(0, -.06, -.05, -.24, -.30, -.32))
    ft = {}
    for n, s in ((HR, 1), (HL, -1)):
        low = s > 0
        ft[n] = (tuple(A(s * HX, HY, HZ) * (1 - f) + A(x - .95, .35 if low else .75, .42 if low else 1.65) * f), -20 * f, -25 * f, 0, ro)
    p = P(root=(x, 0, z), rootrot=(float(K(0, 6, -2, 0, 0, 0)), 0, ro), Head=(float(K(0, 14, -6, 8, 6, 5)), 0, float(K(0, 0, -8, -10, 16, 15))), hands=(.1 * f, .15 * f, 10 * f), ears=(float(K(0, 40, 20, 30, 40, 40)), 6), jaw=float(K(1, 16, 8, 10, 5, 4)), tail=((float(K(0, -6, 4, 8, 6, 6)), 0, float(K(0, 6, -10, -14, 6, 4))), (0, 0, float(K(0, 6, -8, -16, 6, 4))), (0, 0, float(K(0, 4, -6, -14, 8, 6)))))
    for n in (FR, FL):
        a = p['feet'][n]
        p['feet'][n] = (a[0], a[1] * (1 - f), a[2] * (1 - f), 0, ro)
    p['feet'].update(ft)
    return lids(p, float(K(0, .7, .2, .7, 1, 1)))


CLIPS = dict(idle=(idle, 6, True), walk=(walk, 1, True), run=(run, 1, True), spin_wind=(spin_wind, .9, False), spin=(spin, 2, False), dizzy=(dizzy, 2.2, False), slam_wind=(slam_wind, .85, False), slam_hit=(slam_hit, .9, False), nip=(nip, .75, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.4, False))
REAL = dict(walk=STRIDE['walk'] / 9, run=STRIDE['run'] / 18)


def bake(sk, _bake=bake):
    r, stiff = rig(sk), rig(sk)
    stiff.springs = [(TB, 5000, 120)] + stiff.springs[1:]      # in the slam the trunk goes with the body, or it arrives late
    slam = {n: CLIPS[n] for n in ('slam_wind', 'slam_hit')}
    out = _bake(r, {n: c for n, c in CLIPS.items() if n not in slam}, REAL, STRIDE, dict(run=6, walk=2.5), 60)
    return {**out, **_bake(stiff, slam, REAL, STRIDE, {}, 60)}
