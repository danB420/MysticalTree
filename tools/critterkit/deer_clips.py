"""Star Deer animation: long, light steps; the star bobs behind the antlers and flares when it calls."""
from quad import *
import deer

Q = Quad((.42, 1.20, .20), (.44, -1.72, .22), [(['EarL'], 420, 24), (['EarR'], 420, 24), (['Tail'], 300, 16), (['Star'], 150, 15)], tail=('Tail',))
P, lids = Q.P, Q.lids
rig = Q.rig
TZ = Q.TZ


def idle(t):
    """6 s: breathes, looks left and right with a listening ear, flicks its tail, paws once"""
    b = sin(TAU * t / 3)
    yaw = F1(t, (0, 0), (.8, 0), (1.3, 36), (2.5, 33), (3.0, 0), (3.6, -4), (4.1, -34), (5.0, -30), (5.6, 0), (6, 0))
    nod = F1(t, (0, 0), (.9, -5), (1.3, 2), (2.5, 0), (2.9, -6), (4.1, 5), (5.0, 4), (5.4, -4), (6, 0))
    paw = bump(t, 2.6, .8)
    fl = 16 * (bump(t, 1.5, .25) + bump(t, 1.8, .25)), 16 * (bump(t, 4.3, .25) + bump(t, 4.6, .22))
    p = P(root=(.04 * sin(TAU * t / 6), 0, .02 * b - .02), Chest=(.8 * b, yaw * .06, 0), Neck=(-1.2 * b + nod * .3, yaw * .25, 0), Neck2=(nod * .3, yaw * .3, 0), Head=(nod * .6 + b, yaw * .42, yaw * .08), move={'Star': A(0, 0, .07 * sin(TAU * t / 2))}, Star=(0, 30 * sin(TAU * t / 6), 0),
          ears=dict(L=(-fl[1], 6 * sin(TAU * t / 6) - fl[1]), R=(-fl[0], -fl[0])), front=dict(L=(.10 * paw, .42 * paw, -38 * paw), R=(0, 0, 0)), Tail=(-12 * bump(t, 3.4, .3) - 12 * bump(t, 3.7, .3), 14 * sin(TAU * 5 * t) * bump(t, 3.3, .8), 0), jaw=1)
    return lids(p, wave_blink(t, 1.0, 2.75, 3.0, 5.2))


def graze(t):
    """6 s loop: head down in the grass, chewing, ears turning"""
    b = sin(TAU * t / 3)
    ch = sin(TAU * 2.5 * t)
    sw = sin(TAU * t / 6)
    return P(root=(0, 0, -.16), rootrot=(-4, 0, 0), Chest=(-11, 0, 0), Neck=(-76, 7 * sw, 0), Neck2=(-32 + 2 * b, 6 * sw, 0), Head=(42 + 2 * ch, 4 * sw, 0), jaw=4 + 4 * ch, front=dict(L=(.34, 0, 0), R=(-.12, 0, 0)), ears=dict(L=(-10 * bump(t, 2, .3), 0), R=(-12 * bump(t, 4.4, .3), 0)), Tail=(-10 * bump(t, 3, .3), 12 * sin(TAU * 4 * t) * bump(t, 2.8, 1), 0))


STRIDE = dict(walk=4.4, trot=7.0, run=14.0)


def walk(t):
    f = Q.steps(t, {HL: 0, FL: -.25, HR: -.5, FR: -.75}, .62, STRIDE['walk'] * .62, .52, -34, -58)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(.05 * sin(a + .6), 0, -.10 + .05 * cos(b + .5)), rootrot=(.8 * sin(b), 0, 1.4 * sin(a + .6)), Hips=(0, 4 * sin(a + .3), 2.5 * sin(a)), Chest=(1 * sin(b + 1), -4 * sin(a - .9), -2 * sin(a - 1.2)), Neck=(-7 + 3 * sin(b + 2.0), 2 * sin(a - .9), 0), Neck2=(-3 + 2 * sin(b + 2.4), 0, 0), Head=(9 - 4 * sin(b + 2.6), 2 * sin(a - .9), 0),
             feet=f, ears=(-4 - 3 * sin(b + 1), 0), Tail=(0, 8 * sin(a), 0), jaw=1)


def trot(t):
    f = Q.steps(t, {HL: 0, FR: -.02, HR: -.5, FL: -.52}, .40, STRIDE['trot'] * .40, .85, -46, -74)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(0, 0, -.08 + .16 * sin(b - 1.9)), rootrot=(1.2 * sin(b + .4), 0, 1 * sin(a)), Hips=(0, 4 * sin(a), 2.5 * sin(a)), Chest=(0, -4 * sin(a), -2 * sin(a)), Neck=(-8 + 3 * sin(b + .8), 0, 0), Neck2=(-3, 0, 0), Head=(10 - 3 * sin(b + 1.2), 0, 0), feet=f, ears=(-9 - 4 * sin(b), 0), Tail=(-10 - 8 * sin(b), 0, 0), jaw=1)


RD = .17
RH = cyc(stance(RD, STRIDE['run'] * RD) + [(.26, -2.15, .70, -70), (.38, -2.25, 1.35, -86), (.53, -1.05, 1.45, -78), (.67, .55, 1.10, -44), (.81, 1.85, .80, -4), (.92, 1.75, .34, 8)])
RF = cyc(stance(RD, STRIDE['run'] * RD) + [(.26, -1.85, .72, -78), (.38, -1.40, 1.35, -112), (.52, -.10, 1.75, -98), (.66, 1.35, 1.90, -42), (.79, 2.30, 1.55, 14), (.91, 2.0, .65, 16)])


def run(t, low=0., k=1.):
    """leaping gallop, high and stretched; low = antlers down"""
    f = Q.gallop(t, {HL: 0, HR: .07, FR: .45, FL: .53}, (RF, RH), RD, dy=(.05, .45), narrow=.2)
    c = lambda at, n=1: cos(TAU * n * (t - at))
    g = c(.90)
    return P(root=(0, .08 * c(.3), -.30 - .10 * low + .26 * c(.33, 1) + .10 * c(.34, 2)), rootrot=(7 * c(.12) - 4 * low, 0, 1.2 * c(.2)), Hips=(12 * g + 2, 0, 0), Spine=(-8 * g, 0, 0), Chest=(-4 * g, 0, 0), Neck=(-20 - 7 * c(.14) - 34 * low, 0, 0), Neck2=(-6 - 3 * c(.18) - 14 * low, 0, 0), Head=(20 + 5 * c(.2) - 2 * low, 0, 0), feet=f, ears=(-26 - 6 * c(.6), -8), Tail=(-22 + 10 * c(.2), 0, 0), jaw=2 + 6 * low)


# ------------------------------------------------------------------ attacks
def star_wind(t):
    """starfall .8: gathers, then rears and throws its head up; the star flares over the antlers"""
    K = track([0, .20, .55, .80])(t)
    a = float(K(0, 0, 1, 1))
    z = float(K(0, -.30, .62, .78))
    s = sin(TAU * 7 * t) * a
    return P(root=(0, float(K(0, -.05, -.42, -.50)), z), rootrot=(float(K(0, -5, 27, 31)), 0, 0), Hips=(float(K(0, 3, -10, -12)), 0, 0), Chest=(float(K(0, -2, 5, 6)), 0, 0), Neck=(float(K(0, -22, 0, 4)), 0, 0), Neck2=(float(K(0, -8, 2, 6)), 0, 0), Head=(float(K(0, -14, -2, 14)), 0, 0),
             front=dict(L=(.30 * a, 1.95 * a + .35 * s * 0, -78 * a), R=(.55 * a, 2.35 * a, -62 * a)), hind=(.10 * a, 0, 0), ears=(-30 * a, 0), move={'Star': A(0, 0, float(K(0, -.1, .30, .55)))}, Star=(0, float(K(0, -20, 200, 360)), 0), Tail=(-24 * a, 0, 0), jaw=1 + 14 * a)


def star_fall(t):
    """1.0: comes down, holds its head high while the stars fall, relaxes"""
    K = track([0, .16, .28, .70, 1.0])(t)
    a = float(K(1, .1, 0, 0, 0))
    return P(root=(0, float(K(-.5, .05, .04, 0, 0)), float(K(.78, -.12, -.24, -.02, 0))), rootrot=(float(K(31, -3, -3, 0, 0)), 0, 0), Hips=(float(K(-12, 2, 2, 0, 0)), 0, 0), Neck=(float(K(4, 8, 10, 6, 0)), 0, 0), Neck2=(float(K(6, 6, 8, 5, 0)), 0, 0), Head=(float(K(14, 8, 10, 8, 0)), 0, 0),
             front=dict(L=(.30 * a, 1.95 * a, -78 * a), R=(.55 * a, 2.35 * a, -62 * a)), hind=(.10 * a, 0, 0), ears=(-22 * (1 - ease(t / .9)), 0), move={'Star': A(0, 0, float(K(.55, .5, .45, .3, 0)))}, Star=(0, 360 * ease(t), 0), jaw=float(K(15, 8, 3, 1, 1)))


def charge_wind(t):
    """antler_charge .9: antlers down, one hoof scrapes the ground twice"""
    k = ease(t / .28)
    s = (t - .22) / .30
    u = s % 1 if 0 < s < 2 else 0
    up = sin(pi * min(1, u * 1.8)) if u and u < .56 else 0
    y = (.55 * ease(u / .5) - 1.15 * ease((u - .5) / .4) + .6 * ease((u - .9) / .1)) if u else 0
    return P(root=(0, -.36 * k, -.32 * k), rootrot=(-7 * k, 0, 0), Hips=(4 * k, 0, 0), Neck=(-48 * k, 0, 0), Neck2=(-20 * k, 0, 0), Head=(4 * k + 2 * sin(TAU * 6 * t) * k, 0, 0), ears=(-34 * k, -6 * k), Tail=(-20 * k, 0, 0), jaw=1 + 7 * k,
             front=dict(R=(y, .55 * up, -44 * up), L=(.22 * k, 0, 0)))


def charge(t):
    """.72: two bounds with the antlers level"""
    g = ease(t / .10)
    p, q = run(t * 2.6 + .05, low=1.), charge_wind(.9)
    return blend(q, p, g)


def blend(p, q, k):
    """mix two poses made by P (small differences only)"""
    from scipy.spatial.transform import Rotation as Ro, Slerp
    o = dict(root=p['root'] * (1 - k) + q['root'] * k, feet={}, move={}, aim={})
    for l in p['feet']:
        a, b = p['feet'][l], q['feet'][l]
        o['feet'][l] = (tuple(A(*a[0]) * (1 - k) + A(*b[0]) * k), *[x * (1 - k) + y * k for x, y in zip(a[1:4], b[1:4])])
    for m in {*p['move'], *q['move']}:
        z = A(0, 0, 0)
        o['move'][m] = p['move'].get(m, z) * (1 - k) + q['move'].get(m, z) * k
    for n in {*p, *q} - {'root', 'feet', 'move', 'aim'}:
        o[n] = Slerp([0, 1], Ro.from_matrix([p.get(n, np.eye(3)), q.get(n, np.eye(3))]))(k).as_matrix()
    return o


def charge_stop(t):
    """.9: braces on stiff front legs, skids, shakes its head"""
    K = track([0, .12, .34, .60, .90])(t)
    a = float(K(.4, 1, .7, .1, 0))
    sh = 12 * sin(TAU * 4 * (t - .36)) * bump(t, .36, .42)
    return P(root=(0, float(K(0, -.34, -.26, 0, 0)), float(K(-.3, -.40, -.30, -.03, 0))), rootrot=(float(K(-6, 7, 5, 0, 0)), 0, 0), Hips=(8 * a, 0, 0), Neck=(float(K(-52, -16, -14, -4, 0)), 0, 0), Neck2=(float(K(-20, -4, -4, 0, 0)), sh * .4, 0), Head=(float(K(12, 8, 4, 2, 0)), sh, sh * .5), front=(.62 * a, 0, 8 * a), hind=(.40 * a, 0, 0), ears=(-20 * a + sh, 0), jaw=6 * a)


def jab(t):
    """antler_jab .55 + .3: draws back, hooks upwards"""
    K = track([0, .22, .44, .55, .64, .85])(t)
    return P(root=(0, float(K(0, -.30, -.40, .50, .46, 0)), float(K(0, -.10, -.22, -.16, -.10, 0))), rootrot=(float(K(0, -3, -6, 3, 4, 0)), 0, 0), Chest=(0, float(K(0, -4, -6, 6, 5, 0)), 0), Neck=(float(K(0, -30, -52, -20, -8, 0)), 0, 0), Neck2=(float(K(0, -10, -20, -6, 0, 0)), 0, 0), Head=(float(K(0, -8, -16, 24, 22, 0)), 0, float(K(0, 6, 12, -14, -10, 0))),
             front=dict(R=(float(K(0, 0, .1, .62, .5, 0)), float(K(0, 0, .35, 0, 0, 0)), float(K(0, 0, -30, 0, 0, 0))), L=(0, 0, 0)), ears=(float(K(0, -20, -30, -34, -20, 0)), 0), jaw=float(K(1, 3, 6, 12, 6, 1)))


def winded(t):
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.03 * c, 0, -.24 + .04 * b), rootrot=(-2 + b, 0, c), Chest=(-3 + 2.4 * b, 0, 0), Neck=(-40 + 3 * b, 2 * c, 0), Neck2=(-12 + 2 * b, 0, 0), Head=(26 + 4 * b, 0, 2 * c), front=(.22, 0, 0, .18), ears=(-16 - 3 * b, 14), jaw=10 + 4 * b, move={'Star': A(0, 0, -.22)})
    return lids(p, max(.3, wave_blink(t, .55)))


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    p = P(root=(.05 * k, -.28 * k, -.18 * k), rootrot=(6 * k, 5 * k, 5 * k), Chest=(4 * k, 0, 0), Neck=(16 * k, 9 * k, -6 * k), Head=(float(K(0, 14, -8, -3, 0)), 8 * k, -12 * k), ears=(-34 * k, 8 * k), jaw=1 + 16 * k, front=dict(R=(.05 * k, .30 * k, -20 * k), L=(0, 0, 0)))
    return lids(p, k)


def death(t):
    """1.5: the front knees give, it lies down on its side, the star sinks"""
    K = track([0, .18, .50, .85, 1.0, 1.5])(t)
    ro = float(K(0, -5, 14, 84, 80, 82))
    f = float(K(0, 0, .30, 1, 1, 1))
    x, z = float(K(0, 0, .2, .7, .72, .72)), float(K(0, -.2, -1.1, -2.55, -2.64, -2.68))
    rows = {FR: (x - 2.4, 1.9, .42), FL: (x - 2.1, 1.3, 1.0), HR: (x - 2.3, -2.3, .42), HL: (x - 2.0, -1.7, 1.0)}
    p = P(root=(x, 0, z), rootrot=(float(K(0, 5, -14, -2, 0, 0)), 0, ro), Neck=(float(K(0, 12, -14, -10, -20, -22)), 0, float(K(0, 0, -6, -18, 8, 6))), Neck2=(float(K(0, 6, -6, -4, -6, -8)), 0, float(K(0, 0, 0, -10, 4, 4))), Head=(float(K(0, 6, -4, 0, 4, 4)), 0, float(K(0, 0, 0, -10, 8, 6))), ears=(-18 * f, 10 * f), feet=Q.lying(0, f, ro, rows), jaw=float(K(1, 14, 8, 8, 5, 4)), move={'Star': A(0, 0, float(K(0, .2, -.1, -.4, -.6, -.9)))})
    return lids(p, float(K(0, .7, .2, .7, 1, 1)))


CLIPS = dict(idle=(idle, 6, True), graze=(graze, 6, True), walk=(walk, 1, True), trot=(trot, 1, True), run=(run, 1, True), star_wind=(star_wind, .8, False), star_fall=(star_fall, 1.0, False), charge_wind=(charge_wind, .9, False), charge=(charge, .72, False), charge_stop=(charge_stop, .9, False),
             jab=(jab, .85, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.5, False))
REAL = dict(walk=4.4 / 6, trot=7.0 / 10, run=14.0 / 17)


def bake(sk, _bake=bake):
    return _bake(rig(sk), CLIPS, REAL, STRIDE, dict(run=7, trot=3, charge=14), 48)
