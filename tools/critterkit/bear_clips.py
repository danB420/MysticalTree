"""Rune Bear animation: weight first. Every step lands, every blow starts far away and ends in the ground."""
from quad import *
import bear

Q = Quad((2.1, 2.0, .42), (1.85, -3.35, .42), [(['EarL'], 380, 24), (['EarR'], 380, 24), (['Tail'], 180, 14)], lid=.42)
lids, rig, TZ = Q.lids, Q.rig, Q.TZ


def P(**k):
    """toes stay flat until the paw is high enough for its claws to clear the ground"""
    p = Q.P(**k)
    for l, f in p['feet'].items():
        if len(f) == 4 and f[2] < 0:
            p['feet'][l] = (f[0], f[1], max(f[2], -math.degrees(math.asin(min(1, max(0, f[0][2] - .02) / 1.75)))), f[3])
    return p


def idle(t):
    """6 s: slow heavy breath, shifts its weight, swings its head, one snort"""
    b, c = sin(TAU * t / 3), sin(TAU * t / 6)
    yaw = F1(t, (0, 0), (.8, 0), (1.9, 20), (2.7, 18), (3.9, -20), (4.8, -17), (5.8, 0), (6, 0))
    sn = bump(t, 2.9, .5)
    p = P(root=(.10 * c, 0, .05 * b - .06), rootrot=(0, 0, .9 * c), Chest=(1.2 * b, yaw * .1, 0), Spine=(.6 * b, 0, 0), Neck=(-6 - 1.6 * b, yaw * .45, 0), Head=(5 + 1.5 * b + 10 * sn, yaw * .55, yaw * .12), jaw=1 + 7 * sn, ears=dict(L=(-14 * bump(t, 1.2, .3), 0), R=(-14 * bump(t, 4.2, .3), 0)), Tail=(0, 8 * sin(TAU * t / 1.5), 0))
    return lids(p, wave_blink(t, 1.0, 3.2, 5.0))


def sniff(t):
    """6 s loop: nose along the ground, a paw turns something over"""
    b, w = sin(TAU * t / 3), sin(TAU * t / 6)
    q = sin(TAU * 3 * t) * .5 + .5
    s = bump(t, 3.6, 1.0)
    return P(root=(.08 * w, .05, -.34), rootrot=(-3, 0, 0), Chest=(-8, 3 * w, 0), Neck=(-34 + 1.5 * b, 14 * w, 0), Head=(4 + 2.5 * q, 12 * w, 0), jaw=2, front=dict(R=(.35 * s + .10, .38 * s, -26 * s), L=(.25, 0, 0)), ears=(-4, 0), Tail=(0, 7 * sin(TAU * t / 1.5), 0))


STRIDE = dict(walk=5.6, run=14.0)


def walk(t):
    """pads along, shoulders rolling, head low and swinging"""
    f = Q.steps(t, {HL: 0, FL: -.22, HR: -.5, FR: -.72}, .64, STRIDE['walk'] * .64, .62, -34, -56, narrow=.12)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(.16 * sin(a + .6), 0, -.20 + .07 * cos(b + .5)), rootrot=(1.0 * sin(b), 0, 2.6 * sin(a + .6)), Hips=(0, 5 * sin(a + .3), 3.5 * sin(a)), Chest=(1.4 * sin(b + 1), -6 * sin(a - .9), -4 * sin(a - 1.2)), Neck=(-10 + 2.5 * sin(b + 2.0), 5 * sin(a - .9), 0), Head=(8 - 3 * sin(b + 2.6), 4 * sin(a - .9), 2.5 * sin(a)),
             feet=f, ears=(-4 - 3 * sin(b + 1), 0), Tail=(0, 10 * sin(a), 0), jaw=2)


RD = .20
RH = cyc(stance(RD, STRIDE['run'] * RD) + [(.29, -2.35, .75, -68), (.41, -2.15, 1.35, -82), (.55, -.70, 1.50, -70), (.69, 1.05, 1.15, -36), (.82, 2.15, .80, 0), (.92, 1.85, .34, 8)])
RF = cyc(stance(RD, STRIDE['run'] * RD) + [(.29, -2.05, .70, -72), (.41, -1.55, 1.20, -90), (.54, -.10, 1.40, -72), (.67, 1.55, 1.55, -26), (.80, 2.60, 1.25, 14), (.91, 2.20, .55, 14)])


def run(t, low=0., k=1.):
    """rocking gallop: the back bows and stretches, the ground takes the whole weight at every landing"""
    f = Q.gallop(t, {HL: 0, HR: .09, FR: .44, FL: .54}, (RF, RH), RD, dy=(.05, .45), narrow=.18)
    c = lambda at, n=1: cos(TAU * n * (t - at))
    g = c(.90)
    return P(root=(0, .14 * c(.3), -.46 - .14 * low + .26 * c(.32, 1) + .12 * c(.34, 2)), rootrot=(8 * c(.12) - 2 * low, 0, 1.6 * c(.2)), Hips=(15 * g + 2, 0, 0), Spine=(-9 * g, 0, 0), Chest=(-7 * g, 0, 0), Neck=(-12 - 8 * c(.14) - 12 * low, 0, 0), Head=(10 + 6 * c(.2) + 8 * low, 0, 0), feet=f,
             ears=(-24 - 8 * c(.6), -4), Tail=(-18 + 12 * c(.2), 0, 0), jaw=6 + 4 * c(.4) + 12 * low)


# ------------------------------------------------------------------ attacks
UP = dict(L=(1.5, 5.2, -52, -.15), R=(1.5, 5.2, -52, -.15))


def stand(t, K, reach=1., sway=0.):
    """up on the hind legs. K(…) gives 0 (on four) .. 1 (upright); reach lifts the paws over the head"""
    k = K
    f = lambda d, s: (.35 * k + 1.55 * k * reach, (3.9 + 3.1 * reach) * k + sway * s * k, (-60 + 58 * reach) * k, (.15 + .75 * reach) * k)
    return dict(root=(0, -1.75 * k, 1.55 * k), rootrot=(50 * k, 0, 0), Hips=(-14 * k, 0, 0), Spine=(5 * k, 0, 0), Chest=(8 * k, 0, 0), front=dict(L=f('L', -1), R=f('R', 1)), hind=(.55 * k, 0, 0, .10 * k), Tail=(-24 * k, 0, 0))


def rear_wind(t):
    """rear 1.2: gathers, heaves itself up on its hind legs, paws over its head, hangs there"""
    K = track([0, .20, .62, .92, 1.2])(t)
    k, r = float(K(0, 0, .82, 1, 1.02)), float(K(0, 0, .35, 1, 1.05))
    dip = float(K(0, 1, .2, 0, 0))
    s = sin(TAU * 7 * t) * ease((t - .8) / .2)
    d = stand(t, k, r, .04 * s)
    d['root'] = (0, d['root'][1] - .25 * dip, d['root'][2] - .55 * dip)
    return P(**d, Neck=(-16 * dip - 22 * k, 0, 0), Head=(-4 * dip - 4 * k + s, 0, 0), ears=(-22 * k, 6), jaw=1 + float(K(0, 0, 14, 34, 36)))


def rear_hit(t):
    """1.0: the whole bear comes down; the ground throws it up a little, it steadies"""
    K = track([0, .07, .18, .34, .62, 1.0])(t)
    k = float(K(1, .22, 0, 0, 0, 0))
    d = stand(t, k, float(K(1, .5, 0, 0, 0, 0)))
    d['front'] = {s: (float(K(1.9, 1.6, .75, .70, .35, 0)), float(K(7.0, 1.5, 0, 0, 0, 0)), float(K(-2, 10, 0, 0, 0, 0)), float(K(.9, .5, .30, .28, .1, 0))) for s in 'LR'}
    d['root'] = (0, float(K(-1.75, .15, .55, .42, .1, 0)), float(K(1.55, -.35, -1.15, -.85, -.12, 0)))
    d['rootrot'] = (float(K(50, 6, -9, -6, 1, 0)), 0, 0)
    d['hind'] = (float(K(.55, .2, 0, 0, 0, 0)), float(K(0, .25, .30, 0, 0, 0)), float(K(0, -14, -16, 0, 0, 0)))
    return P(**d, Neck=(float(K(-22, -24, -12, -4, 4, 0)), 0, 0), Head=(float(K(-4, -10, 14, 8, -4, 0)), 0, 0), ears=(float(K(-22, -30, 10, -6, 0, 0)), 0), jaw=float(K(36, 30, 14, 8, 2, 1)))


def awaken_wind(t):
    """1.6: stands up slowly, spreads its arms, breathes in"""
    K = track([0, .30, .85, 1.25, 1.6])(t)
    k = float(K(0, 0, .85, 1, 1))
    s = sin(TAU * 9 * t) * ease((t - .9) / .4)
    d = stand(t, k, float(K(0, 0, .25, .55, .30)))
    w = float(K(0, 0, .6, 1.5, .7))
    d['front'] = {q: (v[0], v[1], v[2], v[3] + w) for q, v in d['front'].items()}
    d['root'] = (0, d['root'][1], d['root'][2] - .5 * float(K(0, 1, .1, 0, 0)))
    return P(**d, Neck=(float(K(0, -22, -20, 6, -22)), 0, 0), Head=(float(K(0, -8, 0, 8, 2)) + .8 * s, 0, .6 * s), ears=(-26 * k, 8), jaw=float(K(1, 2, 10, 16, 30)))


def awaken_hit(t):
    """1.3: ROAR, arms thrown wide, then down on all fours again"""
    K = track([0, .10, .55, .78, .92, 1.3])(t)
    s = sin(TAU * 13 * t) * float(K(0, 1, .8, 0, 0, 0))
    k = float(K(1, 1.05, 1, .30, 0, 0))
    d = stand(t, k, float(K(.3, .45, .45, .3, 0, 0)))
    w = float(K(.7, 2.0, 1.8, .4, .2, 0))
    d['front'] = {q: (v[0] - .4 * w * k + float(K(0, 0, 0, .6, .5, 0)), v[1], v[2], v[3] + w) for q, v in d['front'].items()}
    d['root'] = (0, d['root'][1] + float(K(0, 0, 0, .2, .3, 0)), d['root'][2] - float(K(0, 0, 0, .3, .9, 0)))
    return P(**d, Neck=(float(K(-22, -12, -14, -16, -8, 0)), 0, 1.2 * s), Head=(float(K(2, 16, 14, 0, 8, 0)) + 1.2 * s, 0, 1.2 * s), ears=(-30 * k, 10 * k), jaw=float(K(30, 50, 46, 14, 6, 1)) + 1.5 * s)


def bellow(t):
    """on all fours, .4 to draw breath, then a roar at the sky (companions: Runic Ward)"""
    K = track([0, .22, .40, .52, .95, 1.3])(t)
    s = sin(TAU * 12 * t) * float(K(0, 0, 0, 1, .5, 0))
    return P(root=(0, float(K(0, -.3, -.2, .25, .15, 0)), float(K(0, -.45, -.3, .05, 0, 0))), rootrot=(float(K(0, -3, 0, 5, 4, 0)), 0, 0), Chest=(float(K(0, -4, 0, 7, 5, 0)), 0, 0), Neck=(float(K(0, -28, -10, 24, 18, 0)), 0, s), Head=(float(K(0, -8, -4, 22, 16, 0)) + s, 0, s), front=(float(K(0, .1, .2, .35, .3, 0)), 0, 0, .12 * float(K(0, 0, 1, 1, 1, 0))),
             ears=(float(K(0, -10, -20, -30, -22, 0)), 6), jaw=float(K(1, 3, 12, 46, 38, 1)) + 1.5 * s)


def charge_wind(t):
    """1.1: head down, digs a paw through the ground twice, a breath of a growl"""
    k = ease(t / .35)
    s = (t - .28) / .36
    u = s % 1 if 0 < s < 2 else 0
    up = sin(pi * min(1, u * 1.8)) if u and u < .56 else 0
    y = (1.0 * ease(u / .5) - 2.0 * ease((u - .5) / .4) + 1.0 * ease((u - .9) / .1)) if u else 0
    c = ease((t - .95) / .13)
    g = sin(TAU * 10 * t) * k
    return P(root=(0, -.45 * k - .35 * c, -.62 * k - .22 * c), rootrot=(-5 * k, 0, 2 * up), Hips=(5 * k + 4 * c, 0, 0), Chest=(-4 * k, 0, 0), Neck=(-22 * k, 0, 0), Head=(8 * k + .6 * g, 0, 0), ears=(-34 * k, 4 * k), Tail=(-20 * k, 0, 0), jaw=2 + 15 * k + g,
             front=dict(R=(y, .75 * up, -40 * up), L=(.35 * k, 0, 0, .1 * k)), hind=dict(R=(-.25 * k, 0, 0), L=(.30 * k, 0, 0)))


def charge(t):
    """.9: two and a half gallop strides, head down like a ram"""
    return blend(charge_wind(1.09), run(t * 2.7 + .06, low=1.), ease(t / .12))


def charge_turn(t):
    """.75: ploughs to a halt, swings round, digs in again"""
    K = track([0, .14, .34, .75])(t)
    a = float(K(1, 1, .35, 0))
    p = P(root=(0, float(K(-.1, -.65, -.55, -.75)), float(K(-.5, -.95, -.8, -.8))), rootrot=(float(K(2, 9, 0, -5)), 0, float(K(6, 13, 5, 0))), Hips=(9 * a, 0, 0), Chest=(0, float(K(-8, -18, -6, 0)), 0), Neck=(float(K(-16, -6, -20, -22)), float(K(-8, -16, -5, 0)), 0), Head=(8, -8 * a, 0), front=(.85 * a, 0, 6 * a, .25 * a), hind=(.8 * a, 0, 0, .2 * a), ears=(-30, 0), jaw=14 + 14 * a)
    return blend(p, charge_wind(.80 + .3 * ease(t / .75)), ease((t - .30) / .28))


def charge_stop(t):
    """1.0: skids on all four with its rump down, shakes it off"""
    K = track([0, .16, .42, .68, 1.0])(t)
    a = float(K(.4, 1, .7, .1, 0))
    sh = 13 * sin(TAU * 3.6 * (t - .44)) * bump(t, .44, .5)
    return P(root=(0, float(K(0, -.62, -.45, 0, 0)), float(K(-.5, -.95, -.65, -.05, 0))), rootrot=(float(K(-3, 9, 6, 0, 0)), 0, sh * .15), Hips=(10 * a, 0, 0), Chest=(0, 0, sh * .3), Neck=(float(K(-24, -2, -6, -8, 0)), sh * .4, 0), Head=(float(K(16, 2, 4, 3, 0)), sh, sh * .6), front=(.95 * a, 0, 7 * a, .22 * a), hind=(.75 * a, 0, 0, .15 * a), ears=(-20 * a + sh, 0), jaw=2 + 12 * a)


def swipe(t):
    """claw swipe .7 + .6: weight back, the paw far out to the side, then right through"""
    K = track([0, .26, .58, .70, .80, .98, 1.3])(t)
    R = (float(K(0, .2, -.1, 2.3, 2.5, 1.3, 0)), float(K(0, 1.0, 3.3, 2.5, 1.3, .3, 0)), float(K(0, -40, -30, 40, 14, -10, 0)), float(K(0, .4, 2.1, .1, -2.7, -1.6, 0)))
    return P(root=(float(K(0, -.25, -.45, .10, .20, .1, 0)), float(K(0, -.25, -.60, .55, .70, .35, 0)), float(K(0, -.10, .05, -.30, -.45, -.2, 0))), rootrot=(float(K(0, 3, 11, 2, -4, -2, 0)), float(K(0, -4, -12, 8, 13, 5, 0)), float(K(0, 2, 5, -5, -7, -2, 0))), Chest=(0, float(K(0, -6, -18, 12, 20, 8, 0)), float(K(0, 2, 6, -4, -6, 0, 0))),
             Neck=(float(K(0, -4, 0, -14, -14, -6, 0)), float(K(0, 6, 16, -8, -16, -6, 0)), 0), Head=(float(K(0, 0, 6, 6, 2, 0, 0)), float(K(0, 5, 14, -8, -14, -4, 0)), float(K(0, -3, -8, 5, 8, 2, 0))), front=dict(R=R, L=(float(K(0, .2, .35, .3, .3, .2, 0)), 0, 0, .1)), ears=(float(K(0, -14, -28, -32, -24, -8, 0)), 0), jaw=float(K(1, 6, 20, 34, 26, 8, 1)))


def winded(t):
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.06 * c, 0, -.55 + .10 * b), rootrot=(-3 + 1.2 * b, 0, 1.4 * c), Spine=(1.5 * b, 0, 0), Chest=(-4 + 3 * b, 0, 0), Neck=(-28 + 4 * b, 2 * c, 0), Head=(10 + 4 * b, 0, 2 * c), front=(.25, 0, 0, .28), hind=(0, 0, 0, .12), ears=(-12 - 4 * b, 14), jaw=22 + 7 * b)
    return lids(p, max(.3, wave_blink(t, .55)))


def hurt(t):
    K = track([0, .06, .18, .32, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    p = P(root=(.06 * k, -.30 * k, -.22 * k), rootrot=(3 * k, 3 * k, 4 * k), Chest=(3 * k, 0, 0), Neck=(10 * k, 10 * k, -4 * k), Head=(float(K(0, 10, -6, -2, 0)), 9 * k, -10 * k), ears=(-32 * k, 8 * k), jaw=1 + 26 * k)
    return lids(p, k)


def death(t):
    """1.6: reels, the front gives way, rolls over like a felled tree"""
    K = track([0, .22, .60, .98, 1.12, 1.6])(t)
    ro, f = float(K(0, -5, 12, 82, 78, 80)), float(K(0, 0, .30, 1, 1, 1))
    x, z = float(K(0, -.2, .3, 1.6, 1.65, 1.65)), float(K(0, .1, -1.6, -2.0, -2.12, -2.14))
    rows = {FR: (x - 4.4, 2.6, 1.0), FL: (x - 3.5, 1.5, 2.6), HR: (x - 4.3, -3.6, 1.0), HL: (x - 3.4, -2.7, 2.5)}
    p = P(root=(x, 0, z), rootrot=(float(K(0, 7, -10, -2, 0, 0)), 0, ro), Neck=(float(K(0, 14, -14, -8, -14, -16)), 0, float(K(0, 0, -4, -14, 6, 4))), Head=(float(K(0, 14, -6, 0, 2, 2)), 0, float(K(0, 0, 0, -10, 8, 6))), ears=(-14 * f, 10 * f), feet=Q.lying(0, f, ro, rows), jaw=float(K(1, 34, 16, 14, 10, 8)))
    return lids(p, float(K(0, .4, .2, .7, 1, 1)))


def blend(p, q, k):
    """mix two poses made by P (small differences only)"""
    from scipy.spatial.transform import Rotation as Ro, Slerp
    o = dict(root=p['root'] * (1 - k) + q['root'] * k, feet={}, move={}, aim={})
    for l in p['feet']:
        a, b = p['feet'][l], q['feet'][l]
        o['feet'][l] = (tuple(A(*a[0]) * (1 - k) + A(*b[0]) * k), *[x * (1 - k) + y * k for x, y in zip(a[1:4], b[1:4])])
    for n in {*p, *q} - {'root', 'feet', 'move', 'aim'}:
        o[n] = Slerp([0, 1], Ro.from_matrix([p.get(n, np.eye(3)), q.get(n, np.eye(3))]))(k).as_matrix()
    return o


CLIPS = dict(idle=(idle, 6, True), sniff=(sniff, 6, True), walk=(walk, 1, True), run=(run, 1, True), rear_wind=(rear_wind, 1.2, False), rear_hit=(rear_hit, 1.0, False), awaken_wind=(awaken_wind, 1.6, False), awaken_hit=(awaken_hit, 1.3, False), bellow=(bellow, 1.3, False),
             charge_wind=(charge_wind, 1.1, False), charge=(charge, .9, False), charge_turn=(charge_turn, .75, False), charge_stop=(charge_stop, 1.0, False), swipe=(swipe, 1.3, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.6, False))
REAL = dict(walk=5.6 / 6, run=14.0 / 15)


def bake(sk, _bake=bake):
    return _bake(rig(sk), CLIPS, REAL, STRIDE, dict(run=7, charge=14), 44)
