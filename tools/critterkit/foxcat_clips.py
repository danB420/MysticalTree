"""Foxcat animation, authored as body motion + planted feet; everything loose follows through springs."""
from rig import *
import foxcat

sin, cos, pi, TAU = math.sin, math.cos, math.pi, 2 * math.pi
FL, FR, HL, HR = 'FL', 'FR', 'HL', 'HR'
TAILS = [f'Tail{i}' for i in range(1, 7)]
TREST = {b[0]: np.array(b[3]) - np.array(b[2]) for b in foxcat.BONES if b[0].startswith('Tail')}
FY, HY, FX, HX, TZ = .66, -1.05, .50, .58, .20


def rig(sk):
    legs = {FR: ('FArmR', 'FLegR', 'FFootR', 'FToeR'), FL: ('FArmL', 'FLegL', 'FFootL', 'FToeL'),
            HR: ('HThighR', 'HShinR', 'HFootR', 'HToeR'), HL: ('HThighL', 'HShinL', 'HFootL', 'HToeL')}
    fl = {'Tail3': .62, 'Tail4': .74, 'Tail5': .74, 'Tail6': .30}
    return Rig(sk, legs, [(TAILS, 230, 19), (['EarL'], 420, 17), (['EarR'], 420, 17)], fl)


def P(**k):
    """a standing pose; keywords replace parts of it. Angles: (pitch, yaw, roll)"""
    p = dict(root=A(0, 0, 0), feet={FR: ((FX, FY, TZ), 0, 0, 0), FL: ((-FX, FY, TZ), 0, 0, 0), HR: ((HX, HY, TZ), 0, 0, 0), HL: ((-HX, HY, TZ), 0, 0, 0)}, move={}, aim={})
    for n, v in k.items():
        if n in ('root', 'feet', 'move', 'aim'):
            p[n] = {**p[n], **v} if isinstance(v, dict) else A(*v)
        elif n == 'rootrot':
            p['Root'] = rot(*v)
        elif n == 'ears':                      # (pitch back, spread) both, or per side
            for s, e in (('L', -1), ('R', 1)):
                a = v[s] if isinstance(v, dict) else v
                p['Ear' + s] = rot(-a[0], 0, a[1] * e)
        elif n == 'jaw':
            p['Jaw'] = rot(-v)
        elif n == 'tail':                      # list of (pitch, yaw)
            for t, a in zip(TAILS, v):
                p[t] = rot(*a)
        else:
            p[n] = rot(*v)
    return p


def lids(p, k):
    if k > .02:
        p['move'] = {**p['move'], 'Lid': A(0, .25 * k, 0)}
    return p


def blink(t, *at):
    return max(max(0., 1 - abs(t - a) / .085)**.5 if abs(t - a) < .085 else 0. for a in at)


def feet(phases, duty, L, lift, t, push=-38, curl=-70, dy=(0, 0), narrow=0.):
    out = {}
    for n, ph in phases.items():
        fr = n[0] == 'F'
        s = 1 if n[1] == 'R' else -1
        y, z, fp, tp = step(t + ph, duty, L, lift * (1 if fr else .8), push, curl * (1 if fr else .8))
        out[n] = ((s * ((FX if fr else HX) - narrow), (FY if fr else HY) + y + dy[0 if fr else 1], TZ + z), fp, tp, 0)
    return out


def wave(t, f, amp, lag=.7, lift=(0,) * 6, ph=0., side=1.):
    return [(lift[i] + amp * .35 * sin(TAU * f * 2 * t - i * lag + ph), side * amp * sin(TAU * f * t - i * lag + ph)) for i in range(6)]


# ------------------------------------------------------------------ calm
def idle(t):
    """6 s: breathes, shifts its weight, looks left, then right; one ear flicks; blinks"""
    b = sin(TAU * t / 2)
    w = sin(TAU * t / 6)
    yaw = float(key(t, (0, 0), (.7, 0), (1.05, 34), (2.3, 30), (2.7, -6), (3.3, -10), (3.7, -38), (4.7, -34), (5.2, 0), (6, 0)))
    nod = float(key(t, (0, 0), (.9, -4), (1.2, 5), (2.3, 3), (2.6, -5), (3.4, 0), (3.9, 7), (4.7, 5), (5.1, -4), (5.6, 0), (6, 0)))
    tilt = float(key(t, (0, 0), (1.3, 0), (1.6, 9), (2.2, 9), (2.6, 0), (6, 0)))
    flick = lambda a: max(0, sin(pi * (t - a) / .22)) if 0 < t - a < .22 else 0
    er = 24 * flick(1.7) + 18 * flick(1.95) - 5 * max(0, yaw) / 34
    el = 24 * flick(4.2) + 5 * min(0, yaw) / 34
    p = P(root=(.07 * w, 0, .022 * b - .01), rootrot=(.5 * b, 0, 1.4 * w), Chest=(1.0 * b, yaw * .10, 0), Spine=(0, 0, -.7 * w), Neck=(-1.5 * b + nod * .3, yaw * .35, tilt * .4), Head=(nod * .7 + .6 * b, yaw * .55, tilt * .6),
          ears=dict(L=(-el - 2 * b, -el * .4), R=(-er - 2 * b, -er * .4)), tail=wave(t, 1 / 3, 9, .75, (0, 0, 2, 3, 4, 8)), jaw=1.)
    return lids(p, blink(t, .95, 2.62, 2.88, 5.0))


def sit(t):
    """4 s loop: the pose on the sheet, tail tip wrapped forward and tapping"""
    b = sin(TAU * t / 2)
    yaw = float(key(t, (0, 0), (.8, 0), (1.2, 22), (2.4, 20), (2.9, -4), (4, 0)))
    tilt = float(key(t, (0, 0), (1.5, 0), (1.8, 13), (2.4, 13), (2.8, 0), (4, 0)))
    f = dict(P()['feet'])
    f[FR] = ((.40, .30, TZ), 0, 0, -4)
    f[FL] = ((-.40, .30, TZ), 0, 0, 4)
    f[HR] = ((.80, -.42, TZ), 78, 0, -14)
    f[HL] = ((-.80, -.42, TZ), 78, 0, 14)
    tap = 6 * sin(TAU * t / 2)
    p = P(root=(0, -.40, -.62 + .012 * b), rootrot=(47, 0, 0), Hips=(6, 0, 0), Spine=(-4 + .5 * b, 0, 0), Chest=(-8 + b, yaw * .1, 0), Neck=(-20 - b, yaw * .3, tilt * .4), Head=(-14 + .5 * b, yaw * .6, tilt * .6), feet=f, HThighR=(0, -16, 0), HThighL=(0, 16, 0),
          aim=dict(zip(TAILS, [(-.05, -.8, -.75), (-.45, -.8, -.42), (-.9, -.45, -.12), (-1, .02, .0), (-.85, .12, .45), (-.12 - tap * .02, .15, 1)])), jaw=1., ears=(-2 * b, 0))
    return lids(p, blink(t, 1.05, 2.75, 3.0))


# ------------------------------------------------------------------ moving. The game advances these by distance: STRIDE studs per loop.
STRIDE = dict(walk=3.0, trot=4.6, run=12.2)


def walk(t):
    """lateral-sequence walk, one stride per loop (1 s)"""
    f = feet({HL: 0, FL: -.25, HR: -.5, FR: -.75}, .62, STRIDE['walk'] * .62, .30, t)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(.05 * sin(a + .6), 0, -.11 + .035 * cos(b + .5)), rootrot=(.8 * sin(b), 0, 1.5 * sin(a + .6)), Hips=(0, 5 * sin(a + .3), 3.5 * sin(a)), Chest=(1.2 * sin(b + 1), -5 * sin(a - .9), -3 * sin(a - 1.2)),
             Neck=(-7 + 2.2 * sin(b + 2.2), 2 * sin(a - .9), 0), Head=(5 - 2.4 * sin(b + 2.7), 2 * sin(a - .9), 0), feet=f, ears=(-4 - 3 * sin(b + 1), 0), tail=wave(t, 1, 9, .8, (-6, -5, -3, 0, 2, 4)), jaw=1.)


def trot(t):
    """diagonal pairs with a small float between steps"""
    f = feet({HL: 0, FR: -.02, HR: -.5, FL: -.52}, .42, STRIDE['trot'] * .42, .48, t, -46, -84)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(0, 0, -.12 + .10 * sin(b - 1.9)), rootrot=(1.2 * sin(b + .4), 0, 1.2 * sin(a)), Hips=(0, 5 * sin(a), 3 * sin(a)), Chest=(0, -5 * sin(a), -2.5 * sin(a)), Neck=(-10 + 2.5 * sin(b + .8), 2 * sin(a), 0),
             Head=(8 - 3 * sin(b + 1.2), 2 * sin(a), 0), feet=f, ears=(-9 - 5 * sin(b), 0), tail=wave(t, 1, 8, .8, (-14, -16, -10, 4, 10, 10)), jaw=2.)


RUN_DUTY = .17
RUN_H = gallop_foot(RUN_DUTY, STRIDE['run'] * RUN_DUTY, [(.26, -1.75, .52, -72), (.38, -1.72, 1.02, -92), (.52, -.85, 1.18, -88), (.66, .35, .98, -52), (.80, 1.45, .72, -10), (.91, 1.52, .34, 8)])
RUN_F = gallop_foot(RUN_DUTY, STRIDE['run'] * RUN_DUTY, [(.26, -1.50, .50, -78), (.38, -1.15, 1.10, -112), (.52, -.10, 1.42, -96), (.66, 1.05, 1.52, -38), (.79, 1.82, 1.22, 22), (.90, 1.72, .60, 24)])


def run(t):
    """rotary gallop with two moments in the air: stretched out after the hind legs push, gathered after the front legs"""
    f = {}
    for n, touch in ((HL, 0), (HR, .08), (FR, .43), (FL, .52)):
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        u = (t - touch) % 1
        y, z, fp = (RUN_F if fr else RUN_H)(u)
        air = ease((u - RUN_DUTY * .8) / .10) * (1 - ease((u - .88) / .12))
        tp = fp * .75 * air
        z = max(z, .46 * math.sin(math.radians(max(0, -tp))) - .17 * air, 0)
        f[n] = ((s * ((FX if fr else HX) - .10), (FY - .02 if fr else HY + .30) + y, TZ + z), fp, tp, 0)
    c = lambda at, k=1: cos(TAU * k * (t - at))
    fl = c(.88)                  # +1 gathered, -1 stretched
    return P(root=(0, .06 * c(.3), -.33 + .13 * c(.345, 2)), rootrot=(7 * c(.10), 0, 1.5 * c(.2)), Hips=(17 * fl + 3, 0, 0), Spine=(-12 * fl, 0, 0), Chest=(-6 * fl, 0, 0),
             Neck=(-21 - 5 * c(.12), 0, 0), Head=(17 - 3 * c(.18), 0, 0), feet=f, ears=(-36 - 6 * c(.6), 5),
             aim={n: (.05 * c(.2 + i * .07), -1, (.30, .10, -.04, .0, .10, .34)[i] + .20 * c(.30 + i * .085)) for i, n in enumerate(TAILS)}, jaw=7 + 3 * c(.4))


# ------------------------------------------------------------------ attacks. Times match Content/Species: the hit lands at the end of the windup.
def swipe(t):
    """windup .45: sinks back and cocks the right paw; hit at .45; settles by 1.05"""
    k = lambda *a: key(t, *a)
    w = [0, .16, .40, .47, .56, .72, 1.05]
    K = lambda *v: key(t, *zip(w, v))
    ry_ = K((0, 0, 0), (0, -.10, -.14), (0, -.34, -.22), (0, .42, -.20), (0, .50, -.24), (0, .30, -.14), (0, 0, 0))
    rr = K((0, 0, 0), (3, -5, 2), (9, -15, 5), (-6, 13, -5), (-8, 17, -6), (-3, 8, -2), (0, 0, 0))
    paw = K((FX, FY, TZ), (FX + .1, FY + .1, .75), (1.12, .62, 2.05), (.30, 2.15, 1.55), (-.42, 1.75, .85), (.05, 1.2, .40), (FX, FY, TZ))
    fp = float(K(0, -40, -20, 62, 30, -10, 0))
    f = {FR: (tuple(paw), fp, fp * .8, float(K(0, 0, -25, 10, 35, 15, 0))), FL: ((-FX - .06, FY + .12, TZ), 0, 0, 0)}
    e = float(K(0, -20, -46, -52, -48, -20, 0))
    p = P(root=ry_, rootrot=rr, Chest=K((0, 0, 0), (2, -4, 0), (5, -12, 5), (-4, 12, -6), (-5, 15, -6), (-2, 6, 0), (0, 0, 0)), Neck=K((0, 0, 0), (-6, 4, 0), (-10, 12, 0), (6, -9, 0), (2, -14, 0), (0, -6, 0), (0, 0, 0)),
          Head=K((0, 0, 0), (-2, 5, 0), (-3, 14, -7), (6, -10, 6), (0, -14, 5), (0, -6, 0), (0, 0, 0)), jaw=float(K(1, 5, 16, 32, 26, 8, 1)), feet=f, ears=(e, 8), tail=[(float(K(0, 6, 16, -4, -8, 0, 0)), float(K(0, 6, 16, -18, -20, -6, 0)))] * 2 + [(0, float(K(0, 5, 12, -14, -16, -4, 0)))] * 4)
    return p


def jump_wind(t):
    """.55: coils, haunches wiggle, eyes on the target"""
    k = ease(t / .30)
    wig = sin(TAU * 5.2 * t) * ease((t - .16) / .1) * (1 - ease((t - .46) / .09))
    return P(root=(.05 * wig, -.36 * k, -.74 * k), rootrot=(-5 * k, 3 * wig, 0), Hips=(5 * k, 6 * wig, 5 * wig), Chest=(3 * k, 0, 0), Neck=(-16 * k, 0, 0), Head=(19 * k, 0, 0), ears=(-12 * k, 4 * k), tail=[(20 * k, 10 * wig), (12 * k, 12 * wig), (0, 14 * wig), (0, 16 * wig), (0, 10 * wig), (0, 10 * wig)], jaw=1 + 3 * k,
             feet={FR: ((FX + .04, FY + .16 * k, TZ), 0, 0, 0), FL: ((-FX - .04, FY + .10 * k, TZ), 0, 0, 0)})


def jump_air(t):
    """0..1 over the flight (the game stretches it to the real flight time): springs, sails, reaches down with both paws"""
    K = lambda *v: key(t, *zip([0, .14, .45, .78, 1], v))
    fy, fz, ffp = K(.95, 1.25, 1.35, 1.25, 1.10), K(.9, 1.55, 1.65, .75, .20), K(-60, -75, 10, 30, 10)
    hy, hz, hfp = K(-1.5, -2.45, -2.35, -1.3, -.9), K(.20, .75, 1.25, 1.15, .7), K(-55, -95, -100, -70, -30)
    tk = float(K(1, 1, .95, .8, .65))
    return P(root=(0, float(K(.35, .30, .1, .05, .0)), float(K(-.05, .16, .22, .05, -.12))), rootrot=(float(K(16, 24, 5, -17, -14)), 0, 0), Hips=(float(K(-6, -12, -6, 10, 14)), 0, 0), Spine=(float(K(3, 6, 0, -7, -8)), 0, 0), Neck=(float(K(-14, -20, -10, 6, 4)), 0, 0),
             Head=(float(K(5, 0, 4, 10, 8)), 0, 0), jaw=float(K(4, 8, 14, 26, 24)), ears=(float(K(-30, -46, -38, -24, -10)), 6),
             feet={FR: ((FX - .04, float(fy), TZ + float(fz)), float(ffp), float(ffp) * .7, 0), FL: ((-FX + .04, float(fy) - .16, TZ + float(fz) - .06), float(ffp), float(ffp) * .7, 0),
                   HR: ((HX - .06, float(hy), TZ + float(hz)), float(hfp), float(hfp) * .8, 0), HL: ((-HX + .06, float(hy) + .14, TZ + float(hz) + .06), float(hfp), float(hfp) * .8, 0)},
             tail=[(a * tk, 0) for a in (-15, -36, -8, 22, 38, 30)])


def jump_land(t):
    """.7: front paws first, folds, hind feet drop in, shakes it off"""
    K = lambda *v: key(t, *zip([0, .09, .22, .42, .7], v))
    hy, hz = float(K(-.9, -.70, -.82, HY, HY)), float(K(.7, .28, 0, 0, 0))
    return P(root=K((0, 0, -.12), (0, .16, -.62), (0, .02, -.58), (0, -.02, .03), (0, 0, 0)), rootrot=(float(K(-14, -11, 3, 1.5, 0)), 0, 0), Hips=(float(K(14, 12, 3, 0, 0)), 0, 0), Spine=(float(K(-8, -5, 0, 0, 0)), 0, 0), Neck=(float(K(4, 12, -8, 3, 0)), 0, 0), Head=(float(K(8, -10, 4, -3, 0)), 0, 0),
             jaw=float(K(24, 12, 3, 1, 1)), ears=(float(K(-10, 14, -16, 4, 0)), 0), tail=[(float(K(8, 26, 14, -3, 0)), 0)] * 2 + [(float(K(0, 10, 6, -3, 0)), 0)] * 4,
             feet={FR: ((FX, 1.10 + (FY - 1.10) * ease((t - .30) / .2), TZ + .22 * sin(pi * ease((t - .30) / .2))), 0, 0, 0), FL: ((-FX, .94 + (FY - .94) * ease((t - .42) / .2), TZ + .18 * sin(pi * ease((t - .42) / .2))), 0, 0, 0),
                   HR: ((HX, hy, TZ + hz), float(K(-30, -10, 0, 0, 0)), 0, 0), HL: ((-HX, hy + .1 * (1 - ease(t / .4)), TZ + hz), float(K(-30, -10, 0, 0, 0)), 0, 0)})


def flurry_wind(t):
    """.75: low, tail up like a flame, ears flat, trembling"""
    k = ease(t / .28)
    s = sin(TAU * 8 * t) * k
    return P(root=(.015 * s, -.42 * k, -.80 * k), rootrot=(-3 * k, 0, .8 * s), Hips=(4 * k, 0, 0), Chest=(4 * k, 0, 0), Neck=(-22 * k, 0, 0), Head=(21 * k + .6 * s, 0, 0), ears=(-52 * k, 12 * k), jaw=1 + 17 * k,
             tail=[(-34 * k, 6 * s), (-40 * k, 5 * s), (-20 * k, 5 * s), (14 * k, 6 * s), (40 * k, 6 * s), (34 * k, 6 * s)], feet={FR: ((FX + .14 * k, FY + .22 * k, TZ), 0, 0, 0), FL: ((-FX - .14 * k, FY + .10 * k, TZ), 0, 0, 0), HR: ((HX + .08 * k, HY, TZ), 0, 0, 0), HL: ((-HX - .08 * k, HY + .15 * k, TZ), 0, 0, 0)})


def dash(side):
    def f(t):
        """.33 stretched dash with a corkscrew lean, claws leading"""
        K = lambda *v: key(t, *zip([0, .07, .22, .33], v))
        g = float(K(0, 1, 1, .35))
        z = float(K(0, .36, .32, .06))
        return P(root=(0, .3 * g, float(K(-.5, -.08, -.10, -.34))), rootrot=(float(K(-2, 5, -3, -5)), 0, 22 * side * g), Hips=(-10 * g, 0, 0), Spine=(5 * g, 0, 0), Chest=(0, -8 * side * g, 0), Neck=(-14 * g, 6 * side * g, -8 * side * g), Head=(9 * g, 0, -9 * side * g), jaw=8 + 18 * g, ears=(-54, 8),
                 tail=[(-24, 0), (-44, 0), (-8, 0), (30, 0), (48, 0), (38, 0)],
                 feet={FR: ((FX - .1, FY + (1.35 if side > 0 else .8) * g, TZ + z * (2.4 if side > 0 else 1.6)), 25 * g, 20 * g, 0), FL: ((-FX + .1, FY + (1.35 if side < 0 else .8) * g, TZ + z * (2.4 if side < 0 else 1.6)), 25 * g, 20 * g, 0),
                       HR: ((HX - .1, HY - 1.15 * g, TZ + z * 1.5), -95 * g, -76 * g, 0), HL: ((-HX + .1, HY - .95 * g, TZ + z * 1.8), -95 * g, -76 * g, 0)})
    return f


def flurry_rewind(t):
    """.42: skids, turns, coils again"""
    k = 1 - ease(t / .16)
    p = flurry_wind(.35 + t)
    p['root'] = p['root'] + A(0, .34 * k, .10 * k)
    p['Chest'] = rot(4 - 8 * k, 14 * k, 0)
    for n, a, b in zip(TAILS, (-24, -44, -8, 30, 48, 38), (-34, -40, -20, 14, 40, 34)):
        p[n] = rot(a * k + b * (1 - k))
    return p


def winded(t):
    """1.0 loop, played through the long recovery: legs wide, head down, tongue out, ribs pumping"""
    b = sin(TAU * 2 * t)
    c = sin(TAU * t)
    p = P(root=(.03 * c, -.08, -.36 + .045 * b), rootrot=(-2 + 1.4 * b, 0, 1.2 * c), Hips=(2 * b, 0, 0), Chest=(-3 + 3 * b, 0, 0), Neck=(-26 + 3 * b, 2 * c, 0), Head=(7 + 4 * b, 0, 2 * c), jaw=21 + 5 * b, ears=(-26 - 4 * b, 14), tail=wave(t, 1, 3, .5, (8, 4, 2, 0, 0, 0)),
          feet={FR: ((FX + .16, FY + .12, TZ), 0, 0, -8), FL: ((-FX - .16, FY + .02, TZ), 0, 0, 8), HR: ((HX + .1, HY, TZ), 0, 0, 0), HL: ((-HX - .1, HY + .12, TZ), 0, 0, 0)})
    return lids(p, blink(t, .55))


def hurt(t):
    """.45 flinch away from the blow"""
    K = lambda *v: key(t, *zip([0, .06, .16, .30, .45], v))
    p = P(root=K((0, 0, 0), (.05, -.26, -.10), (.04, -.24, -.24), (0, -.06, -.05), (0, 0, 0)), rootrot=K((0, 0, 0), (7, 6, 7), (4, 5, 5), (0, 1, 0), (0, 0, 0)), Chest=(float(K(0, 6, 3, 0, 0)), 0, 0), Neck=K((0, 0, 0), (16, 10, -6), (-6, 12, -8), (-3, 3, 0), (0, 0, 0)), Head=K((0, 0, 0), (12, 8, -14), (-8, 6, -10), (-2, 0, 0), (0, 0, 0)),
          jaw=float(K(1, 24, 16, 4, 1)), ears=(float(K(0, -44, -50, -14, 0)), float(K(0, 10, 12, 4, 0))), tail=[(float(K(0, 14, 10, 2, 0)), 0)] * 6)
    return lids(p, float(K(0, 1, 1, 0, 0)))


def death(t):
    """1.3: legs give way, sinks onto its side, one last breath"""
    K = lambda *v: key(t, *zip([0, .14, .42, .72, .86, 1.3], v))
    ro = float(K(0, -5, 24, 84, 80, 82))
    fold = float(K(0, .1, .5, 1, 1, 1))
    z = float(K(0, -.05, -.66, -1.14, -1.20, -1.26))
    x = float(K(0, 0, .16, .52, .55, .55))
    f = {}
    for n in (FR, FL, HR, HL):
        fr, s = n[0] == 'F', 1 if n[1] == 'R' else -1
        b = A(s * (FX if fr else HX), FY if fr else HY, TZ)
        low = s > 0
        e = A(x - (1.55 if low else 1.35), (1.15 if fr else -1.75) + (.0 if low else -.35), (.46 if low else 1.06))
        m = b * (1 - fold) + e * fold
        f[n] = (tuple(m), (-50 if fr else -60) * fold, (-60 if fr else -70) * fold, 0)
    for n in f:                                 # lying feet roll over with the body
        pass
    p = P(root=(x, 0, z), rootrot=(float(K(0, 6, -3, 0, 0, 0)), 0, ro), Hips=(0, float(K(0, 0, 4, 6, 6, 6)), 0), Chest=(0, float(K(0, 0, -4, -8, -8, -8)), 0), Neck=K((0, 0, 0), (12, 0, 0), (-10, 0, -8), (-14, 6, -20), (-14, 2, -14), (-16, 0, -14)), Head=K((0, 0, 0), (8, 0, 0), (-6, 0, 0), (-4, 0, -22), (-4, 0, -13), (-6, 0, -14)),
          jaw=float(K(1, 18, 10, 10, 6, 4)), ears=dict(L=(float(K(0, -40, -40, -20, -24, -24)), 6), R=(float(K(0, -40, -40, -46, -46, -46)), float(K(0, 6, -10, -50, -50, -50)))), feet=f, aim={n: A(*TREST[n]) * (1 - fold) + A(*d) * fold for n, d in zip(TAILS, [(-.05, -.75, -.15), (-.12, -.75, -.2), (-.2, -.72, -.1), (-.35, -.65, 0), (-.5, -.45, 0), (-.8, -.3, .06)])})
    return lids(p, float(K(0, .6, .2, .6, 1, 1)))


CLIPS = dict(idle=(idle, 6, True), sit=(sit, 4, True), walk=(walk, 1, True), trot=(trot, 1, True), run=(run, 1, True), swipe=(swipe, 1.05, False), jump_wind=(jump_wind, .55, False), jump_air=(jump_air, 1, False), jump_land=(jump_land, .7, False),
             flurry_wind=(flurry_wind, .75, False), dash_r=(dash(1), .33, False), dash_l=(dash(-1), .33, False), flurry_rewind=(flurry_rewind, .42, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.3, False))
REAL = dict(walk=3.0 / 5, trot=4.6 / 9, run=12.2 / 21)       # seconds one stride really takes: the springs need true time


def bake(sk):
    r = rig(sk)
    out = {}
    for n, (f, d, loop) in CLIPS.items():
        real = REAL.get(n, d)
        c = r.bake(lambda t: f(t * d / real), real, 60 if n == 'run' else 24 if real > .6 else 40, loop, speed={'run': 21, 'trot': 9}.get(n, 0) * .5)
        if n in STRIDE:
            c['stride'] = STRIDE[n]
        out[n] = c
    return out
