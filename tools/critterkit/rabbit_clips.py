"""Giant Rabbit animation. Rest = sitting up. Moving = bounding: hind feet push together, body stretches, front paws catch."""
from rig import *
import rabbit

sin, cos, pi, TAU = math.sin, math.cos, math.pi, 2 * math.pi
FL, FR, HL, HR = 'FL', 'FR', 'HL', 'HR'
FX, FY, HX, HY, TZ = .84, 1.05, 1.52, .10, .22


def rig(sk):
    legs = {k + s: (a + s, b + s, c + s, d + s) for k, a, b, c, d in (('F', 'FArm', 'FLeg', 'FFoot', 'FToe'), ('H', 'HThigh', 'HShin', 'HFoot', 'HToe')) for s in 'RL'}
    return Rig(sk, legs, [([f'Ear{s}', f'EarTip{s}'], 420, 27) for s in 'RL'] + [([f'Bow{s}'], 200, 11) for s in 'RL'] + [([f'BowTail{s}'], 150, 9) for s in 'RL'] + [(['Tail'], 320, 16)])


def P(**k):
    """rest pose with parts replaced. Angles (pitch, yaw, roll). front/hind = ((dy, z, foot pitch) both sides)"""
    p = dict(root=A(0, 0, 0), feet={FR: ((FX, FY, TZ), 0, 0, 0), FL: ((-FX, FY, TZ), 0, 0, 0), HR: ((HX, HY, TZ), 0, 0, 0), HL: ((-HX, HY, TZ), 0, 0, 0)}, move={}, aim={})
    for n, v in k.items():
        if n in ('feet', 'move', 'aim'):
            p[n] = {**p[n], **v}
        elif n == 'root':
            p[n] = A(*v)
        elif n == 'rootrot':
            p['Root'] = rot(*v)
        elif n == 'ears':                      # (back, spread, how much more the tips bend)
            for s, e in (('L', -1), ('R', 1)):
                a = v[s] if isinstance(v, dict) else v
                p['Ear' + s] = rot(a[0], 0, a[1] * e)
                p['EarTip' + s] = rot(a[2] if len(a) > 2 else a[0] * .5, 0, 0)
        elif n == 'jaw':
            p['Jaw'] = rot(-v)
        elif n in ('front', 'hind'):
            for s, e in (('L', -1), ('R', 1)):
                a = v[s] if isinstance(v, dict) else v
                x, y = (FX, FY) if n == 'front' else (HX, HY)
                dx = a[3] if len(a) > 3 else 0
                p['feet'][n[0].upper() + s] = ((e * (x + dx), y + a[0], TZ + a[1]), a[2], a[4] if len(a) > 4 else a[2] * (.8 if a[2] < 0 else 1), 0)
        else:
            p[n] = rot(*v)
    return p


def lids(p, k):
    if k > .02:
        p['move'] = {**p['move'], 'Lid': A(0, .40 * k, 0)}
    return p


blink = lambda t, *at: max(max(0., 1 - abs(t - a) / .085)**.5 if abs(t - a) < .085 else 0. for a in at)
F1 = lambda *a: float(key(*a))


def track(T):
    return lambda t: (lambda *v: key(t, *zip(T, v)))


def idle(t):
    """6 s: breathes, nose twitches, looks about, one ear turns, lifts its chest to listen"""
    b = sin(TAU * t / 2)
    tw = .5 * sin(TAU * 5 * t) * (1 if t % 3 < 1.2 else 0)
    yaw = F1(t, (0, 0), (.8, 0), (1.1, 28), (2.2, 25), (2.6, 0), (3.6, 0), (3.95, -30), (4.8, -28), (5.3, 0), (6, 0))
    up = F1(t, (0, 0), (2.5, 0), (2.9, 1), (3.5, 1), (3.9, 0), (6, 0))
    fl = lambda a: max(0, sin(pi * (t - a) / .26)) if 0 < t - a < .26 else 0
    p = P(root=(0, 0, .02 * b), Spine=(1. * b + 3 * up, 0, 0), Chest=(1.2 * b + 4 * up, yaw * .1, 0), Neck=(-1.5 * b + 2 * up, yaw * .3, 0), Head=(-1.2 * b - 7 * up + tw, yaw * .6, yaw * .10),
          ears=dict(L=(4 - 2 * b - 6 * up + 26 * fl(4.3), 3 + 14 * fl(4.3)), R=(4 - 2 * b - 6 * up + 26 * fl(1.5) + 20 * fl(1.8), 3 + 14 * fl(1.5))), Tail=(0, 14 * sin(TAU * 4 * t) if 3 < t < 3.75 else 0, 0), jaw=1.5 + tw)
    return lids(p, blink(t, .95, 2.65, 3.8, 5.2))


# ------------------------------------------------------------------ bounding: studs per loop
STRIDE = dict(walk=4.6, run=13.0)


def cyc(rows):
    tr = Track(rows)
    return lambda u: [float(v) for v in tr(u)]


# phase 0 = hind feet land. walk: an easy lollop. rows: phase, ahead of the hips/shoulders, height, foot pitch
D_ = .46
L_ = STRIDE['walk']
WH = cyc([(D_ * k, L_ * D_ * (.5 - k) + .15, h, f) for k, h, f in ((0, 0, 4), (.25, 0, 0), (.5, 0, 0), (.75, .03, -14), (1, .16, -42))] + [(.60, -.55, .62, -56), (.74, .35, .80, -26), (.88, 1.10, .42, 6)])
WF = cyc([(D_ * k, L_ * D_ * (.5 - k), h, f) for k, h, f in ((0, 0, 6), (.25, 0, 0), (.5, 0, 0), (.75, .02, -10), (1, .10, -34))] + [(.60, -.75, .50, -62), (.74, .25, .78, -50), (.88, 1.05, .42, 10)])


def walk(t):
    c = lambda at, k=1: cos(TAU * k * (t - at))
    f = {}
    for n, touch in ((HL, 0), (HR, .03), (FR, .50), (FL, .58)):
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        y, z, fp = (WF if fr else WH)(t - touch)
        air = ease(((t - touch) % 1 - D_ * .9) / .08) * (1 - ease(((t - touch) % 1 - .9) / .1))
        f[n] = ((s * ((FX if fr else HX) - (.06 if fr else .20)), (.95 if fr else -.35) + y, TZ + max(z, 0)), fp, fp * .7 * air, 0)
    return P(root=(0, .10 * c(.6), .34 + .20 * c(.52)), rootrot=(-34 + 7 * c(.52), 0, 0), Hips=(4 * c(.0), 0, 0), Spine=(-3 - 6 * c(.02), 0, 0), Chest=(5 - 4 * c(.05), 0, 0), Neck=(12 - 3 * c(.60), 0, 0), Head=(18 - 4 * c(.68), 0, 0),
             ears=(16 + 7 * c(.45), 2, 10), feet=f, jaw=1.)


RD = .17
RL_ = STRIDE['run'] * RD
RH = cyc([(RD * k, RL_ * (.5 - k), h, f) for k, h, f in ((0, 0, 10), (.25, 0, 0), (.5, 0, -6), (.75, .06, -24), (1, .24, -52))] + [(.27, -3.3, 1.05, -104), (.38, -3.9, 1.75, -138), (.53, -2.3, 1.15, -112), (.68, .15, .50, -48), (.83, 1.75, .55, 2), (.93, 1.65, .28, 14)])
RF_ = cyc([(RD * k, RL_ * (.5 - k), h, f) for k, h, f in ((0, 0, 8), (.25, 0, 0), (.5, 0, 0), (.75, .03, -18), (1, .20, -48))] + [(.27, -1.9, .85, -84), (.40, -1.45, 1.45, -112), (.54, -.2, 1.85, -90), (.68, 1.5, 2.05, -34), (.80, 2.55, 1.75, 18), (.92, 1.65, .55, 22)])


def run(t):
    """full bound: hind feet land outside and ahead of the front ones, one long stretched flight"""
    f = {}
    for n, touch in ((HL, 0), (HR, .03), (FR, .50), (FL, .60)):
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        u = (t - touch) % 1
        y, z, fp = (RF_ if fr else RH)(u)
        air = ease((u - RD * .8) / .10) * (1 - ease((u - .88) / .12))
        f[n] = ((s * ((FX if fr else HX) - (.18 if fr else .34 - .22 * max(0, y / 1.7))), (1.35 if fr else -.35) + y, TZ + max(z, 0)), fp, fp * .72 * air, 0)
    c = lambda at, k=1: cos(TAU * k * (t - at))
    fl = c(.92)                                  # +1 gathered (hind feet under the chest), -1 stretched
    return P(root=(0, .12 * c(.3), .50 + .30 * c(.36) + .10 * c(.36, 2)), rootrot=(-48 + 13 * c(.17), 0, 0), Hips=(20 * fl + 2, 0, 0), Spine=(-13 * fl - 2, 0, 0), Chest=(-9 * fl + 2, 0, 0), Neck=(16 - 6 * c(.20), 0, 0), Head=(27 - 6 * c(.26), 0, 0),
             ears=(48 + 9 * c(.55), 3, 14), feet=f, jaw=2.)


# ------------------------------------------------------------------ attacks (Content/Species: windup, then the blow)
def stomp_wind(t):
    """burrow_stomp .65: rears a little, hind feet drum the ground twice, then it is gone (burrow)"""
    k = ease(t / .22)
    d = sin(TAU * 5.5 * t)
    s = max(0, d) * k
    s2 = max(0, -d) * k
    return P(root=(.05 * d * k, -.05 * k, -.10 * k + .05 * abs(d)), rootrot=(-6 * k, 0, 2.5 * d * k), Chest=(-6 * k, 0, 0), Neck=(4 * k, 0, 0), Head=(7 * k, 0, -2 * d * k), ears=(34 * k, 6 * k, 16 * k), hind=dict(R=(0, .55 * s, 16 * s), L=(0, .55 * s2, 16 * s2)), jaw=1 + 6 * k)


def burrow(t):
    """.35: dives nose first into the ground"""
    K = track([0, .10, .20, .35])(t)
    z, p_ = float(K(0, 1.3, .9, -9)), float(K(-6, 0, -84, -100))
    k = ease(t / .12)
    return P(root=(0, float(K(0, .3, 1.3, 1.6)), z), rootrot=(p_, 0, 0), Neck=(-8 * k, 0, 0), Head=(-6 * k, 0, 0), ears=(56 * k, 0, 20), front=(.9 * k, 1.0 * k + z * k, 60 * k), hind=(-.6 * k, max(0, z) + (z * .8 + 1.4) * k * (z < 0), -70 * k), jaw=2)


def erupt(t):
    """.8: bursts out of the earth, hangs, lands on all fours: the blow of the burrow"""
    K = track([0, .12, .26, .44, .54, .80])(t)
    z = float(K(-8.5, .6, 2.6, .1, -.45, 0))
    p_ = float(K(40, 36, 14, -26, -16, 0))
    a = float(K(1, 1, 1, .1, 0, 0))
    return P(root=(0, float(K(0, 0, .1, .35, .1, 0)), z), rootrot=(p_, 0, 0), Spine=(6 * a, 0, 0), Neck=(4 * a, 0, 0), Head=(float(K(10, 8, 0, 10, -4, 0)), 0, 0), ears=(float(K(70, 60, -10, -34, 20, 0)), 4), front=(.5 * a, (z + 2.2) * a, -30 * a), hind=(-.6 * a, (z - .55) * a, -62 * a), jaw=float(K(2, 14, 14, 6, 3, 1)))


def rear_wind(t):
    """rear_stomp 1.1: rises to its full height on its hind legs, front paws folded high, ears up"""
    K = track([0, .18, .62, .95, 1.1])(t)
    z = float(K(0, -.35, 1.75, 2.0, 1.75))
    a = float(K(0, 0, 1, 1.05, 1))
    return P(root=(0, float(K(0, -.1, -.35, -.45, -.10)), z), rootrot=(float(K(0, -8, 12, 17, 4)), 0, 0), Hips=(float(K(0, 4, -14, -18, -8)), 0, 0), Chest=(float(K(0, -4, 6, 10, 4)), 0, 0), Neck=(float(K(0, 2, -4, -8, -8)), 0, 0), Head=(float(K(0, 6, -10, -16, -18)), 0, 0),
             ears=(float(K(0, 20, -4, 6, 26)), 5 * a), front=(.25 * a, 3.6 * a + z * .3 * a, -46 * a, -.10 * a), hind=(-.25 * a, .0, 0), jaw=float(K(1, 4, 12, 16, 18)))


def rear_hit(t):
    """1.0: comes down with everything; the ground answers"""
    K = track([0, .08, .20, .45, 1.0])(t)
    a = float(K(1, 0, 0, 0, 0))
    z = float(K(1.75, -.1, -.28, .06, 0))
    return P(root=(0, float(K(-.1, .55, .40, .05, 0)), z), rootrot=(float(K(4, -24, -20, 2, 0)), 0, 0), Hips=(float(K(-8, 12, 8, 0, 0)), 0, 0), Chest=(float(K(4, -8, -6, 1, 0)), 0, 0), Neck=(float(K(-8, 4, 8, -1, 0)), 0, 0), Head=(float(K(-18, 14, -4, -2, 0)), 0, 0),
             ears=(float(K(26, -40, 30, -8, 0)), 0), front=(.25 * a + float(K(0, .35, .35, .05, 0)), 4.1 * a, -46 * a, float(K(-.1, .15, .15, 0, 0))), hind=(-.25 * a, float(K(0, .25, 0, 0, 0)), 0), jaw=float(K(18, 14, 4, 1, 1)))


def jump_wind(t):
    """pounce .7: flattens, haunches load"""
    k = ease(t / .34)
    w = sin(TAU * 4.5 * t) * ease((t - .2) / .1) * (1 - ease((t - .58) / .12))
    return P(root=(.07 * w, -.45 * k, -.14 * k), rootrot=(-20 * k, 2 * w, 2 * w), Hips=(6 * k, 5 * w, 0), Chest=(-3 * k, 0, 0), Neck=(5 * k, 0, 0), Head=(14 * k, 0, 0), ears=(40 * k, 3, 14 * k), front=(.45 * k, 0, 0), jaw=1 + 3 * k)


def jump_air(t):
    """0..1 over the flight"""
    K = track([0, .14, .48, .80, 1])(t)
    return P(root=(0, 0, float(K(.4, .9, 1.0, .6, .1))), rootrot=(float(K(-22, -14, -42, -62, -50)), 0, 0), Hips=(float(K(-10, -16, -8, 16, 20)), 0, 0), Spine=(float(K(4, 8, 2, -8, -8)), 0, 0), Neck=(float(K(6, 2, 10, 16, 14)), 0, 0), Head=(float(K(10, 8, 18, 26, 24)), 0, 0), ears=(float(K(40, 60, 44, 24, 6)), 4),
             front=(float(K(.6, 1.3, 2.1, 2.1, 1.3)), float(K(1.0, 2.2, 2.1, .9, .15)), float(K(-40, -60, 0, 24, 8))), hind=(float(K(-1.7, -3.9, -3.6, -.9, .1)), float(K(.15, 1.0, 1.9, 1.6, .9)), float(K(-60, -128, -136, -56, -10)), -.25), jaw=float(K(2, 6, 9, 14, 12)))


def jump_land(t):
    """.8: front paws catch, hind feet swing through, sits back"""
    K = track([0, .10, .24, .46, .80])(t)
    return P(root=(0, float(K(0, .35, .2, 0, 0)), float(K(.1, -.12, -.2, .06, 0))), rootrot=(float(K(-50, -40, -22, 2, 0)), 0, 0), Hips=(float(K(20, 18, 8, 0, 0)), 0, 0), Spine=(float(K(-8, -6, 0, 0, 0)), 0, 0), Neck=(float(K(14, 16, 4, 1, 0)), 0, 0), Head=(float(K(24, 10, 6, -3, 0)), 0, 0), ears=(float(K(6, -26, 26, -8, 0)), 0),
             front=(float(K(1.2, 1.0, .7, .1, 0)), float(K(.15, 0, 0, .0, 0)), 0), hind=(float(K(.1, .3, .1, 0, 0)), float(K(.9, .45, 0, 0, 0)), float(K(-10, 0, 0, 0, 0))), jaw=float(K(12, 8, 2, 1, 1)))


def kick(t):
    """kick .6 + .35: tips forward on its front paws, both hind feet fire at .6 past its shoulder height... towards the target it faces"""
    K = track([0, .20, .46, .60, .70, .95])(t)
    h = float(K(0, .2, .9, 2.3, 1.8, 0))
    y = float(K(0, -.3, -.5, 3.1, 2.4, 0))
    return P(root=(0, float(K(0, -.25, -.75, -.35, -.35, 0)), float(K(0, -.1, .35, .75, .55, 0))), rootrot=(float(K(0, 2, 16, 34, 28, 0)), 0, 0), Hips=(float(K(0, 0, 8, 14, 10, 0)), 0, 0), Chest=(float(K(0, 0, -6, -12, -8, 0)), 0, 0), Neck=(float(K(0, 0, -8, -14, -10, 0)), 0, 0), Head=(float(K(0, 4, -4, -10, -6, 0)), 0, 0),
             ears=(float(K(0, 16, 10, 40, 28, 0)), 4), front=(float(K(0, 0, .2, .4, .3, 0)), float(K(0, .3, 2.4, 3.2, 2.6, 0)), float(K(0, -20, -50, -60, -50, 0))), hind=(y, h, float(K(0, 4, 26, 62, 50, 0)), -.25 * min(1, abs(y))), jaw=float(K(1, 3, 8, 16, 10, 1)))


def winded(t):
    """1.0 loop for the long recovery: slumped, ears hanging, ribs pumping"""
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.04 * c, 0, -.12 + .04 * b), rootrot=(-7 + b, 0, 1.2 * c), Spine=(1.5 * b, 0, 0), Chest=(-5 + 2.5 * b, 0, 0), Neck=(-10 + 2 * b, 2 * c, 0), Head=(4 + 3 * b, 0, 2 * c), ears=(52 + 3 * b, 16, 34), front=(.28, 0, 0, .18), jaw=12 + 4 * b)
    return lids(p, max(.35, blink(t, .55)))


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    p = P(root=(.06 * k, -.34 * k, -.12 * k), rootrot=(8 * k, 7 * k, 6 * k), Chest=(6 * k, 0, 0), Neck=(8 * k, 8 * k, -6 * k), Head=(float(K(0, 14, -8, -3, 0)), 6 * k, -10 * k), ears=(54 * k, 12 * k), jaw=1 + 16 * k, front=dict(R=(0, .35 * k, -10 * k), L=(0, 0, 0)))
    return lids(p, k)


def death(t):
    """1.4: staggers, tips over, comes to rest on its side"""
    K = track([0, .16, .46, .80, .95, 1.4])(t)
    ro = float(K(0, -6, 22, 88, 82, 84))
    f = float(K(0, 0, .35, 1, 1, 1))
    x, z = float(K(0, 0, .3, .85, .9, .9)), float(K(0, -.1, -.0, .75, .60, .55))
    ft = {}
    for n in (FR, FL, HR, HL):
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        b = A(s * (FX if fr else HX), FY if fr else HY, TZ)
        low = s > 0
        e_ = A(x - (2.0 if fr else 1.9), (1.7 if fr else .1) + (0 if low else .25), .50 if low else (1.7 if fr else 2.2))
        ft[n] = (tuple(b * (1 - f) + e_ * f), -25 * f, -30 * f, 0, ro)
    p = P(root=(x, 0, z), rootrot=(float(K(0, 5, -4, 0, 0, 0)), 0, ro), Neck=(float(K(0, 8, -8, 6, 6, 5)), 0, float(K(0, 0, -4, -8, 14, 13))), Head=(float(K(0, 8, -4, 4, 4, 3)), 0, float(K(0, 0, -6, -12, 14, 12))), ears=dict(L=(float(K(0, 40, 30, 40, 60, 60)), 4), R=(float(K(0, 40, 30, 44, 40, 40)), float(K(0, 6, 0, -14, -14, -14)))), feet=ft, jaw=float(K(1, 16, 8, 10, 5, 4)))
    return lids(p, float(K(0, .7, .2, .7, 1, 1)))


CLIPS = dict(idle=(idle, 6, True), walk=(walk, 1, True), run=(run, 1, True), stomp_wind=(stomp_wind, .65, False), burrow=(burrow, .35, False), erupt=(erupt, .8, False), rear_wind=(rear_wind, 1.1, False), rear_hit=(rear_hit, 1.0, False),
             jump_wind=(jump_wind, .7, False), jump_air=(jump_air, 1, False), jump_land=(jump_land, .8, False), kick=(kick, .95, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.4, False))
REAL = dict(walk=STRIDE['walk'] / 10, run=STRIDE['run'] / 20)


def bake(sk):
    r = rig(sk)
    out = {}
    for n, (f, d, loop) in CLIPS.items():
        real = REAL.get(n, d)
        c = r.bake(lambda t: f(t * d / real), real, 60 if n in STRIDE else 24 if real > .6 else 40, loop, speed={'run': 20, 'walk': 10}.get(n, 0) * .4)
        if n in STRIDE:
            c['stride'] = STRIDE[n]
        out[n] = c
    return out
