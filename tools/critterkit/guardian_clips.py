"""Ancient Guardian animation: enormous and unhurried. Blocks lag behind the ones that carry them, stones circle it, and every
blow is shown long before it lands. Times fit Content/Bosses; the server's windups are what the windup clips are stretched to."""
from quad import *

HRX, HLX = 'HR', 'HL'
FOOT = A(6.8, 2.2, .8)
TZ = .8
ROCKS = dict(RockA=(3.4, 4.4, 9.6), RockB=(10.6, -5.4, 20.6), RockC=(-10.8, -5.0, 25.4), RockD=(-5.2, -6.2, 11.2), RockE=(-15.4, 3.2, 21.4), RockF=(15.6, 2.6, 24.0))
ORBIT = dict(RockA=9, RockB=4, RockC=7, RockD=2, RockE=5, RockF=8)


def rig(sk):
    return Rig(sk, {'H' + d: tuple(n + d for n in ('HThigh', 'HShin', 'HFoot', 'HToe')) for d in 'RL'}, [(['ShoulderR'], 150, 15), (['ShoulderL'], 150, 15), (['BranchR'], 260, 16), (['BranchL'], 260, 16), (['Halo'], 300, 20)])


def arm(p, d, swing=0, out=0, yaw=0, elbow=0, twist=0, curl=0, wrist=0, reach=0.):
    """d = R/L. swing: forwards and up (90 = level, 180 = overhead); out: away from the body; yaw: + across the chest;
    elbow bends the forearm the same way; curl closes the fist; reach pulls the blocks apart"""
    s = 1 if d == 'R' else -1
    p['Arm' + d] = rot(swing, yaw * s, -out * s)
    p['Shoulder' + d] = rot(swing * .32, yaw * s * .3, -out * s * .55)
    p['Fore' + d] = rot(elbow, 0, twist * s)
    p['Hand' + d] = rot(wrist, 0, 0)
    p['Fing' + d] = rot(0, 0, curl * s)
    p['FingB' + d] = rot(0, 0, curl * 1.1 * s)
    p['Thumb' + d] = rot(-curl * .35, 0, -curl * .5 * s)
    if reach:
        p['move']['Fore' + d] = A(0, 0, -.9 * reach)
        p['move']['Hand' + d] = A(0, 0, -.9 * reach)


def P(root=(0, 0, 0), rr=(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), head=(0, 0, 0), R=None, L=None, fr=(0, 0, 0, 0), fl=(0, 0, 0, 0), t=0., orbit=0., fling=0., drop=0., wood=0.):
    """fr/fl = feet (ahead, up, pitch, wider). t = seconds, for the floating stones; orbit turns them round it, fling throws them out"""
    p = dict(root=A(*root), feet={}, move={}, aim={}, Root=rot(*rr), Hips=rot(*hips), Spine=rot(*spine), Chest=rot(*chest), Head=rot(*head))
    for l, a, s in (('HR', fr, 1), ('HL', fl, -1)):
        a = (*a, 0, 0, 0)[:4]
        p['feet'][l] = ((FOOT[0] * s + a[3] * s, FOOT[1] + a[0], TZ + a[1]), a[2], a[2] * (.6 if a[2] < 0 else 1), 0)
    arm(p, 'R', **(R or REST))
    arm(p, 'L', **(L or REST))
    p['BranchR'] = rot(wood, 0, 0)
    p['BranchL'] = rot(wood, 0, 0)
    for i, (n, c) in enumerate(ROCKS.items()):
        c = A(*c)
        ph = i * 1.7
        w = c.copy()
        g = math.radians(orbit * (1 + .15 * (i % 3)))
        q = rzz(math.degrees(g)) @ (c * A(1 + fling, 1 + fling, 1))
        q[2] = q[2] * (1 - drop) + .9 * drop + .55 * sin(TAU * t / 6 * (1 + i % 2) + ph) * (1 - drop)
        # the rock hangs from the root bone: undo the root's own motion
        Rr = p['Root']
        origin = A(0, 0, 14)
        local = Rr.T @ (q - origin - p['root'])
        p['move'][n] = local - (c - origin)
        p[n] = Rr.T @ rot(25 * sin(TAU * t / 6 + ph), (60 * i + orbit * 1.5) if orbit else 20 * sin(TAU * t / 6 + ph), 15 * cos(TAU * t / 6 + ph))
    return p


REST = dict(swing=4, out=7, elbow=14, curl=12)
A_ = lambda **k: {**REST, **k}


def tr(T):
    """tracks over the same times: numbers or dicts of numbers"""
    def f(t, *v):
        if isinstance(v[0], dict):
            keys = {k for d in v for k in d}
            return {k: float(key(t, *zip(T, [d.get(k, REST.get(k, 0)) for d in v]))) for k in keys}
        o = key(t, *zip(T, v))
        return tuple(float(x) for x in o) if np.ndim(o) else float(o)
    return f


def idle(t):
    """6 s: breathes like a hill, the blocks grind a little, the head turns"""
    b, c = sin(TAU * t / 3), sin(TAU * t / 6)
    yaw = F1(t, (0, 0), (1.0, 0), (2.0, 16), (2.9, 15), (4.0, -14), (5.0, -12), (6, 0))
    return P(root=(.25 * c, 0, .10 * b - .25), rr=(0, 0, .5 * c), chest=(1.2 * b - 2, yaw * .15, -.4 * c), head=(-1.5 * b, yaw, 0), t=t, wood=.8 * b,
             R=A_(swing=5 + 2.5 * b, out=8 + 1.5 * b, elbow=15 + 2 * c, curl=14 + 6 * b), L=A_(swing=5 + 2.5 * b, out=8 + 1.5 * b, elbow=15 - 2 * c, curl=14 + 6 * sin(TAU * t / 3 + 1)))


STRIDE = dict(walk=17.0, rush=30.0)


def walk(t):
    """two steps per loop; the ground takes each one, the shoulders roll against the hips"""
    out = {}
    for d, ph in (('R', 0.), ('L', -.5)):
        y, z, fp, tp = step(t + ph, .62, STRIDE['walk'] * .62, 1.9, -20, -34)
        out['f' + d.lower()] = (y - .6, max(z, 0), fp, 0)
    a, b = TAU * t, 2 * TAU * t
    thud = cos(b - .5)
    sw = sin(a + .35)
    return P(root=(.85 * sin(a - .2), 0, -.95 - .38 * thud), rr=(-3 + 1.0 * sin(b), 0, 2.4 * sin(a - .2)), hips=(0, 6 * cos(a), -2 * sin(a)), chest=(-5 + 2 * sin(b + .8), -9 * cos(a - .25), -2.5 * sin(a)), head=(4 - 2.5 * sin(b + 1.2), 5 * cos(a - .3), 0), t=t * 6, wood=-1.6 * sin(b + 1.4),
             R=A_(swing=4 - 24 * cos(a - .3), out=10, elbow=22 - 9 * cos(a - .8), curl=24), L=A_(swing=4 + 24 * cos(a - .3), out=10, elbow=22 + 9 * cos(a - .8), curl=24), **out)


def turn(t):
    """steps on the spot while it swings round: one foot, then the other"""
    a, b = TAU * t, 2 * TAU * t
    up = lambda ph: 1.7 * max(0, sin(TAU * (t + ph)))**1.5
    return P(root=(-1.1 * sin(a), 0, -.8 - .25 * cos(b)), rr=(0, 0, -2.2 * sin(a)), chest=(-3, 5 * cos(a), 2 * sin(a)), head=(2, 0, 0), t=t * 6,
             R=A_(swing=6 + 8 * cos(a), out=12, elbow=22), L=A_(swing=6 - 8 * cos(a), out=12, elbow=22), fr=(0, up(0), -10 * max(0, sin(a)), 0), fl=(0, up(.5), -10 * max(0, -sin(a)), 0))


def rush(t):
    """head down, antlers first, great driving steps; knuckles almost on the ground"""
    out = {}
    for d, ph in (('R', 0.), ('L', -.5)):
        y, z, fp, tp = step(t + ph, .36, STRIDE['rush'] * .36, 3.4, -34, -58)
        out['f' + d.lower()] = (y - 2.2, max(z, 0), fp, -.8)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(.6 * sin(a - .2), .8, -2.7 + .75 * sin(b - 1.2)), rr=(-22 + 2 * sin(b), 0, 3 * sin(a)), hips=(12, 9 * cos(a), 0), spine=(-8, 0, 0), chest=(-16 + 3 * sin(b + .6), -12 * cos(a - .2), 0), head=(16, 6 * cos(a - .2), 0), t=0, wood=-4,
             R=A_(swing=42 - 42 * cos(a - .2), out=16, elbow=34, curl=48), L=A_(swing=42 + 42 * cos(a - .2), out=16, elbow=34, curl=48), **out)


# ------------------------------------------------------------------ attacks: <name>_wind ends the moment before the blow, <name>_hit starts with it
SW1 = dict(R=A_(swing=72, out=0, yaw=-86, elbow=30, twist=0, curl=60), L=A_(swing=26, out=16, elbow=52, curl=40))
SWHIT = dict(R=A_(swing=74, out=0, yaw=66, elbow=20, curl=72, reach=1.), L=A_(swing=-26, out=26, elbow=26, curl=30))


def sweep_wind(t):
    """1.05: the right arm goes back as far as it will, weight on the right foot"""
    K = tr([0, .30, .80, 1.05])
    return P(root=K(t, (0, 0, -.25), (.5, -.3, -.7), (1.6, -1.2, -1.2), (1.7, -1.4, -1.3)), rr=K(t, (0, 0, 0), (0, -6, 0), (3, -24, -2), (4, -27, -2)), hips=K(t, (0, 0, 0), (0, 0, 0), (-3, 10, 0), (-3, 11, 0)), chest=K(t, (0, 0, 0), (-2, -8, 0), (4, -30, -4), (5, -34, -4)), head=K(t, (0, 0, 0), (0, 12, 0), (-4, 42, 0), (-6, 46, 0)),
             R=K(t, REST, A_(swing=24, yaw=-22, out=16, elbow=30, curl=30), A_(swing=68, yaw=-76, elbow=32, curl=52), SW1['R']), L=K(t, REST, A_(swing=16, out=12, elbow=30), A_(swing=26, out=16, elbow=50, curl=38), SW1['L']), fl=(.5 * ease(t / .8), 0, 0, 0), fr=(-.6 * ease(t / .8), 0, 0, .3), t=t)


def sweep_hit(t):
    """.35: right across, low, the arm pulled long by its own weight"""
    K = tr([0, .10, .20, .35])
    return P(root=K(t, (1.7, -1.4, -1.3), (.2, .8, -1.9), (-1.4, 1.2, -1.9), (-1.7, 1.0, -1.7)), rr=K(t, (4, -27, -2), (-5, 4, 0), (-7, 18, 3), (-6, 21, 3)), hips=K(t, (-3, 11, 0), (3, 0, 0), (4, -10, 0), (4, -12, 0)), chest=K(t, (5, -34, -4), (-10, 6, 2), (-12, 24, 4), (-10, 27, 4)), head=K(t, (-6, 46, 0), (6, 0, 0), (10, -26, 0), (8, -28, 0)),
             R=K(t, SW1['R'], A_(swing=66, yaw=-6, elbow=12, curl=66, reach=1.4), A_(swing=70, yaw=58, elbow=14, curl=72, reach=1.3), SWHIT['R']), L=K(t, SW1['L'], A_(swing=0, out=22, elbow=36), A_(swing=-24, out=26, elbow=26), SWHIT['L']), fl=(.5, 0, 0, 0), fr=(-.6, 0, 0, .3), t=1.05 + t)


BK1 = dict(R=A_(swing=84, yaw=84, elbow=48, curl=70), L=A_(swing=-28, out=28, elbow=24, curl=30))
BKHIT = dict(R=A_(swing=70, yaw=-92, elbow=8, curl=40, reach=1.), L=A_(swing=28, out=22, elbow=44, curl=40))


def back_wind(t):
    """.79: winds up a little further across and hangs there"""
    K = tr([0, .34, .79])
    return P(root=K(t, (-1.7, 1.0, -1.7), (-1.9, .2, -1.5), (-2.0, -.4, -1.6)), rr=K(t, (-6, 21, 3), (0, 24, 2), (2, 26, 2)), hips=(4, -12, 0), chest=K(t, (-10, 27, 4), (-2, 29, 4), (0, 31, 5)), head=K(t, (8, -28, 0), (0, -38, 0), (-4, -42, 0)), R=K(t, SWHIT['R'], A_(swing=82, yaw=78, elbow=42, curl=70), BK1['R']), L=K(t, SWHIT['L'], BK1['L'], BK1['L']), fl=(.5, 0, 0, 0), fr=(-.6, 0, 0, .3), t=1.4 + t)


def back_hit(t):
    K = tr([0, .10, .20, .35])
    return P(root=K(t, (-2.0, -.4, -1.6), (-.2, .8, -1.9), (1.3, .8, -1.7), (1.6, .5, -1.5)), rr=K(t, (2, 26, 2), (-5, 4, 0), (-4, -22, -2), (-3, -26, -2)), hips=K(t, (4, -12, 0), (2, 0, 0), (0, 9, 0), (0, 10, 0)), chest=K(t, (0, 31, 5), (-9, 0, 0), (-8, -34, -3), (-6, -38, -3)), head=K(t, (-4, -42, 0), (6, 0, 0), (6, 34, 0), (4, 36, 0)),
             R=K(t, BK1['R'], A_(swing=68, yaw=10, elbow=18, curl=60, reach=1.3), A_(swing=70, yaw=-78, elbow=8, curl=44, reach=1.3), BKHIT['R']), L=K(t, BK1['L'], A_(swing=0, out=26), A_(swing=26, out=24, elbow=40), BKHIT['L']), fl=(.5, 0, 0, 0), fr=(-.6, 0, 0, .3), t=2.2 + t)


def sweep_end(t):
    """.9 back to standing (out of either swing, the game fades it in)"""
    K = tr([0, .35, .90])
    return P(root=K(t, (-1.7, 1.0, -1.7), (-.9, .4, -1.1), (0, 0, -.25)), rr=K(t, (-6, 21, 3), (-3, 12, 1), (0, 0, 0)), hips=K(t, (4, -12, 0), (2, -6, 0), (0, 0, 0)), chest=K(t, (-10, 27, 4), (-6, 13, 2), (0, 0, 0)), head=K(t, (8, -28, 0), (4, -10, 0), (0, 0, 0)), R=K(t, SWHIT['R'], A_(swing=40, yaw=30, elbow=26, curl=40), REST), L=K(t, SWHIT['L'], A_(swing=-8, out=16), REST), fl=(.5 * (1 - ease(t / .8)), 0, 0, 0), fr=(-.6 * (1 - ease(t / .8)), 0, 0, .3 * (1 - ease(t / .8))), t=2.5 + t)


UP = A_(swing=166, out=2, elbow=34, curl=74)
DOWN = A_(swing=66, out=4, yaw=16, elbow=2, curl=74, wrist=-6)


def slam_wind(t):
    """1.4: bends deep, then both fists right over its head, up on its toes"""
    K = tr([0, .36, .95, 1.25, 1.40])
    up = K(t, 0, 0, .8, 1, 1)
    s = .35 * sin(TAU * 8 * t) * ease((t - 1.0) / .2)
    return P(root=(0, K(t, 0, -.4, -.6, -1.0, -1.1), K(t, -.25, -2.6, -.5, .15, .10)), rr=K(t, (0, 0, 0), (-12, 0, 0), (8, 0, 0), (13, 0, 0), (14, 0, 0)), hips=K(t, (0, 0, 0), (6, 0, 0), (-4, 0, 0), (-6, 0, 0), (-6, 0, 0)), chest=K(t, (0, 0, 0), (-16, 0, 0), (12, 0, 0), (17, 0, 0), (18, 0, 0)), head=K(t, (0, 0, 0), (12, 0, 0), (-14, 0, 0), (-20, 0, 0), (-22, 0, 0)),
             R=K(t, REST, A_(swing=18, out=14, elbow=36, curl=50), A_(swing=136, out=16, elbow=46, curl=74), UP, UP), L=K(t, REST, A_(swing=18, out=14, elbow=36, curl=50), A_(swing=136, out=16, elbow=46, curl=74), UP, UP), fr=(0, 0, 0, .4), fl=(0, 0, 0, .4), fling=.18 * up, orbit=0, t=t + s * 0)


def slam_hit(t):
    """.9: the ground breaks under both fists; everything on it jumps"""
    K = tr([0, .09, .17, .32, .9])
    j = .5 * bump(t, .10, .22)
    q = .10 * sin(TAU * 9 * t) * (1 - ease(t / .8))
    return P(root=(q, K(t, -1.1, 1.0, 1.6, 1.4, 1.4), K(t, .1, -3.0, -4.7, -4.3, -4.4)), rr=K(t, (14, 0, 0), (-20, 0, 0), (-33, 0, 0), (-31, 0, 0), (-31, 0, 0)), hips=K(t, (-6, 0, 0), (12, 0, 0), (20, 0, 0), (19, 0, 0), (19, 0, 0)), spine=K(t, (0, 0, 0), (-6, 0, 0), (-10, 0, 0), (-10, 0, 0), (-10, 0, 0)), chest=K(t, (18, 0, 0), (-14, 0, 0), (-22, 0, 0), (-20, 0, 0), (-20, 0, 0)), head=K(t, (-22, 0, 0), (10, 0, 0), (20, 0, 0), (24, 0, 0), (26, 0, 0)),
             R=K(t, UP, A_(swing=112, out=4, yaw=10, elbow=8, curl=74, reach=1.2), DOWN, DOWN, DOWN), L=K(t, UP, A_(swing=112, out=4, yaw=10, elbow=8, curl=74, reach=1.2), DOWN, DOWN, DOWN), fr=(0, j * .4, 0, .6), fl=(0, j * .4, 0, .6), fling=K(t, .18, .3, .45, .3, .1), t=1.4 + t, wood=K(t, 0, 8, -14, 4, 0))


def slam_again(t):
    """.7: heaves both fists up again and brings them straight back down; ends as they land"""
    K = tr([0, .30, .50, .70])
    HI = A_(swing=150, out=6, elbow=40, curl=74)
    return P(root=(0, K(t, 1.4, .2, -.2, 1.6), K(t, -4.4, -2.2, -1.6, -4.7)), rr=K(t, (-31, 0, 0), (-6, 0, 0), (2, 0, 0), (-33, 0, 0)), hips=K(t, (19, 0, 0), (6, 0, 0), (2, 0, 0), (20, 0, 0)), spine=K(t, (-10, 0, 0), (-3, 0, 0), (0, 0, 0), (-10, 0, 0)), chest=K(t, (-20, 0, 0), (2, 0, 0), (8, 0, 0), (-22, 0, 0)), head=K(t, (26, 0, 0), (0, 0, 0), (-8, 0, 0), (20, 0, 0)),
             R=K(t, DOWN, A_(swing=120, out=8, elbow=40, curl=74), HI, DOWN), L=K(t, DOWN, A_(swing=120, out=8, elbow=40, curl=74), HI, DOWN), fr=(0, 0, 0, .6), fl=(0, 0, 0, .6), fling=K(t, .1, .2, .2, .45), t=1.4 + t)


def slam_end(t):
    """1.9: breathes on its fists, pulls them out one after the other, straightens"""
    K = tr([0, .75, 1.25, 1.9])
    b = sin(TAU * t / .9) * (1 - ease((t - .7) / .3))
    return P(root=(K(t, 0, 0, .5, 0), K(t, 1.4, 1.4, .5, 0), K(t, -4.4, -4.4, -2.2, -.25) + .12 * b), rr=K(t, (-31, 0, 0), (-31, 0, 0), (-13, 0, 2), (0, 0, 0)), hips=K(t, (19, 0, 0), (19, 0, 0), (8, 0, 0), (0, 0, 0)), spine=K(t, (-10, 0, 0), (-10, 0, 0), (-4, 0, 0), (0, 0, 0)), chest=(K(t, -20, -20, -10, 0) + 1.5 * b, K(t, 0, 0, 8, 0), 0), head=(K(t, 26, 26, 12, 0) - 2 * b, 0, 0),
             R=K(t, DOWN, DOWN, A_(swing=38, out=12, elbow=34, curl=50), REST), L=K(t, DOWN, DOWN, A_(swing=58, out=8, elbow=20, curl=60), REST), fr=(0, 0, 0, K(t, .6, .6, .4, 0)), fl=(0, 0, 0, K(t, .6, .6, .4, 0)), t=2.3 + t)


PLUNGE = A_(swing=52, out=-2, yaw=14, elbow=2, curl=4, wrist=0)


def roots_wind(t):
    """1.15: the right hand opens to the sky, fills with light"""
    K = tr([0, .30, .80, 1.15])
    return P(root=K(t, (0, 0, -.25), (.2, -.2, -1.0), (.4, -.6, -.5), (.4, -.7, -.5)), rr=K(t, (0, 0, 0), (-4, 0, 0), (7, -10, 0), (9, -12, 0)), chest=K(t, (0, 0, 0), (-8, 0, 0), (9, -16, -5), (11, -19, -6)), head=K(t, (0, 0, 0), (8, 0, 0), (-8, 16, 0), (-10, 20, 0)),
             R=K(t, REST, A_(swing=20, out=20, elbow=40, curl=-6), A_(swing=140, out=20, elbow=52, curl=-14), A_(swing=152, out=18, elbow=56, curl=-18)), L=K(t, REST, A_(swing=14, out=14, elbow=30), A_(swing=34, out=24, elbow=44, curl=30), A_(swing=38, out=24, elbow=46, curl=34)), fl=(1.6 * ease((t - .3) / .5), .9 * bump(t, .3, .5), 0, 0), fling=.1 * ease(t), t=t)


def roots_hit(t):
    """.45: on one knee, arm in the earth to the wrist"""
    K = tr([0, .09, .18, .45])
    return P(root=K(t, (.4, -.7, -.5), (0, .8, -3.4), (-.2, 1.4, -4.9), (-.2, 1.3, -4.7)), rr=K(t, (9, -12, 0), (-16, 4, 0), (-27, 10, 6), (-26, 10, 6)), hips=K(t, (0, 0, 0), (8, 0, 0), (15, -6, 0), (15, -6, 0)), spine=K(t, (0, 0, 0), (-4, 0, 0), (-9, 0, 0), (-9, 0, 0)), chest=K(t, (11, -19, -6), (-12, 6, 4), (-19, 14, 8), (-18, 14, 8)), head=K(t, (-10, 20, 0), (10, 0, 0), (24, -10, 0), (26, -8, 0)),
             R=K(t, A_(swing=152, out=18, elbow=56, curl=-18), A_(swing=96, out=4, yaw=8, elbow=10, curl=0, reach=1.), PLUNGE, PLUNGE), L=K(t, A_(swing=38, out=24, elbow=46, curl=34), A_(swing=0, out=30, elbow=34), A_(swing=-22, out=34, elbow=38), A_(swing=-20, out=34, elbow=38)), fl=(1.6, 0, 0, 0), fr=(-1.6 * ease(t / .15), 0, -16 * ease(t / .15), 0), fling=.15, t=1.15 + t)


def roots_end(t):
    K = tr([0, .30, .9])
    k = 1 - ease((t - .1) / .6)
    return P(root=K(t, (-.2, 1.3, -4.7), (-.1, .8, -3.4), (0, 0, -.25)), rr=K(t, (-26, 10, 6), (-16, 6, 3), (0, 0, 0)), hips=K(t, (15, -6, 0), (9, -3, 0), (0, 0, 0)), spine=K(t, (-9, 0, 0), (-5, 0, 0), (0, 0, 0)), chest=K(t, (-18, 14, 8), (-10, 8, 4), (0, 0, 0)), head=K(t, (26, -8, 0), (14, -4, 0), (0, 0, 0)), R=K(t, PLUNGE, A_(swing=46, out=10, elbow=26, curl=24), REST), L=K(t, A_(swing=-20, out=34, elbow=38), A_(swing=-6, out=20, elbow=24), REST), fl=(1.6 * k, .5 * sin(pi * (1 - k)), 0, 0), fr=(-1.6 * k, 0, -16 * k, 0), t=1.6 + t)


HUG = A_(swing=58, out=-4, yaw=44, elbow=62, curl=46)
WIDE = A_(swing=34, out=76, yaw=-26, elbow=14, curl=-14)


def spores_wind(t):
    """.8: folds its arms over its chest and hunches; something swells on its back"""
    K = tr([0, .45, .80])
    return P(root=K(t, (0, 0, -.25), (0, -.3, -2.2), (0, -.5, -2.6)), rr=K(t, (0, 0, 0), (-14, 0, 0), (-17, 0, 0)), hips=K(t, (0, 0, 0), (8, 0, 0), (10, 0, 0)), chest=K(t, (0, 0, 0), (-18, 0, 0), (-22, 0, 0)), head=K(t, (0, 0, 0), (-6, 0, 0), (-10, 0, 0)), R=K(t, REST, HUG, HUG), L=K(t, REST, HUG, HUG), fling=-.18 * ease(t / .6), t=t)


def spores_hit(t):
    """1.0: throws itself open, everything flies; settles"""
    K = tr([0, .12, .30, .55, 1.0])
    return P(root=K(t, (0, -.5, -2.6), (0, .3, .1), (0, .2, .2), (0, .1, -.1), (0, 0, -.25)), rr=K(t, (-17, 0, 0), (10, 0, 0), (12, 0, 0), (6, 0, 0), (0, 0, 0)), hips=K(t, (10, 0, 0), (-5, 0, 0), (-6, 0, 0), (-3, 0, 0), (0, 0, 0)), chest=K(t, (-22, 0, 0), (15, 0, 0), (18, 0, 0), (10, 0, 0), (0, 0, 0)), head=K(t, (-10, 0, 0), (8, 0, 0), (10, 0, 0), (4, 0, 0), (0, 0, 0)), R=K(t, HUG, WIDE, {**WIDE, 'out': 82}, A_(swing=24, out=46, elbow=16), REST), L=K(t, HUG, WIDE, {**WIDE, 'out': 82}, A_(swing=24, out=46, elbow=16), REST), fling=K(t, -.18, .3, .55, .35, 0), t=.8 + t)


def rush_wind(t):
    """1.5: lowers its antlers, digs a foot through the earth twice, both fists on the ground"""
    k = ease(t / .45)
    s = (t - .40) / .42
    u = s % 1 if 0 < s < 2 else 0
    up = sin(pi * min(1, u * 1.8)) if u and u < .56 else 0
    y = (2.2 * ease(u / .5) - 5.0 * ease((u - .5) / .4) + 2.8 * ease((u - .9) / .1)) if u else 0
    c = ease((t - 1.28) / .18)
    g = sin(TAU * 9 * t) * k
    return P(root=(-.7 * k * (1 - c), -.6 * k - 1.2 * c, -.25 - 3.4 * k - .7 * c), rr=(-24 * k - 3 * c, 0, 0), hips=(13 * k, 0, 0), spine=(-8 * k, 0, 0), chest=(-19 * k + .5 * g, 0, 0), head=(18 * k, 0, 1.0 * g), R=tr([0, .45, 1.5])(t, REST, A_(swing=58, out=12, elbow=8, curl=60), A_(swing=54, out=12, elbow=10, curl=60)), L=tr([0, .45, 1.5])(t, REST, A_(swing=58, out=12, elbow=8, curl=60), A_(swing=54, out=12, elbow=10, curl=60)),
             fr=(y - 1.4 * k, 1.3 * up, -26 * up, 0), fl=(1.2 * k, 0, 0, .3 * k), fling=-.1 * k, t=t, wood=-3 * k)


def rush_end(t):
    """1.6: ploughs to a stop on its heels, arms wide, straightens"""
    K = tr([0, .22, .60, 1.05, 1.6])
    a = K(t, .6, 1, .8, .2, 0)
    return P(root=K(t, (0, .4, -2.8), (0, -1.5, -3.0), (0, -1.1, -2.2), (0, -.2, -.9), (0, 0, -.25)), rr=K(t, (-20, 0, 0), (13, 0, 0), (9, 0, 0), (-3, 0, 0), (0, 0, 0)), hips=K(t, (12, 0, 0), (-4, 0, 0), (-2, 0, 0), (0, 0, 0), (0, 0, 0)), chest=K(t, (-16, 0, 0), (4, 0, 0), (6, 0, 0), (-8, 0, 0), (0, 0, 0)), head=K(t, (16, 0, 0), (-10, 0, 0), (-6, 0, 0), (6, 0, 0), (0, 0, 0)), R=K(t, A_(swing=30, out=20, elbow=30, curl=40), A_(swing=28, out=58, elbow=24, curl=6), A_(swing=20, out=46, elbow=22), A_(swing=10, out=16), REST), L=K(t, A_(swing=30, out=20, elbow=30, curl=40), A_(swing=28, out=58, elbow=24, curl=6), A_(swing=20, out=46, elbow=22), A_(swing=10, out=16), REST),
             fr=(2.6 * a, 0, 10 * a, .5 * a), fl=(1.6 * a, 0, 10 * a, .5 * a), t=t, wood=8 * a)


def grip_wind(t):
    """vine cage 1.3: reaches out with an open hand and lifts, slowly closing it"""
    K = tr([0, .35, .85, 1.3])
    s = .8 * sin(TAU * 8 * t) * ease((t - .6) / .3)
    return P(root=K(t, (0, 0, -.25), (0, .3, -1.1), (0, .6, -1.0), (0, .4, -.6)), rr=K(t, (0, 0, 0), (-6, 8, 0), (-4, 13, 0), (0, 14, 0)), chest=K(t, (0, 0, 0), (-10, 10, 0), (-6, 16, 0), (2, 17, 0)), head=K(t, (0, 0, 0), (6, -14, 0), (4, -26, 0), (0, -28, 0)), R=(lambda q: {**q, 'curl': q['curl'] + s})(K(t, REST, A_(swing=44, out=6, elbow=16, curl=-20), A_(swing=78, out=4, elbow=6, curl=-16), A_(swing=100, out=2, elbow=14, curl=58))), L=K(t, REST, A_(swing=-10, out=22, elbow=30), A_(swing=-16, out=26, elbow=44, curl=30), A_(swing=-18, out=26, elbow=48, curl=40)), fl=(1.2 * ease((t - .1) / .4), .5 * bump(t, .1, .4), 0, 0), t=t, fling=.1 * ease(t))


def grip_hit(t):
    """1.35: the fist shuts, shakes, then wrenches down: that is when the thorns burst"""
    K = tr([0, .10, 1.05, 1.28, 1.35])
    s = 1.6 * sin(TAU * 9 * t) * K(t, 0, .4, 1, 0, 0)
    F, D = A_(swing=100, out=2, elbow=20, curl=82), A_(swing=52, out=2, elbow=52, curl=86)
    return P(root=K(t, (0, .4, -.6), (0, .3, -.8), (0, 0, -.5), (0, -.2, -2.0), (0, -.2, -2.1)), rr=K(t, (0, 14, 0), (1, 14, 0), (4, 12, 0), (-9, 4, 0), (-10, 3, 0)), chest=K(t, (2, 17, 0), (4, 17, 0), (8, 14, 0), (-14, 2, 0), (-16, 0, 0)), head=K(t, (0, -28, 0), (0, -28, 0), (-4, -24, 0), (8, -6, 0), (10, -4, 0)), R=(lambda q: {**q, 'swing': q['swing'] + s, 'elbow': q['elbow'] - s * .6})(K(t, A_(swing=100, out=2, elbow=14, curl=58), F, {**F, 'swing': 108, 'elbow': 34}, D, D)), L=K(t, A_(swing=-18, out=26, elbow=48, curl=40), A_(swing=-18, out=26, elbow=48, curl=60), A_(swing=-18, out=26, elbow=50, curl=60), A_(swing=6, out=16, elbow=40, curl=50), A_(swing=8, out=14, elbow=36, curl=50)), fl=(1.2, 0, 0, 0), t=1.3 + t, fling=.1)


def grip_end(t):
    K = tr([0, .6])
    k = 1 - ease(t / .5)
    return P(root=K(t, (0, -.2, -2.1), (0, 0, -.25)), rr=K(t, (-10, 3, 0), (0, 0, 0)), chest=K(t, (-16, 0, 0), (0, 0, 0)), head=K(t, (10, -4, 0), (0, 0, 0)), R=K(t, A_(swing=52, out=2, elbow=52, curl=86), REST), L=K(t, A_(swing=8, out=14, elbow=36, curl=50), REST), fl=(1.2 * k, 0, 0, 0), t=2.65 + t)


SKY = A_(swing=150, out=34, elbow=18, curl=-18)


def pods_wind(t):
    """1.2: lifts both open hands to the canopy and shakes it"""
    K = tr([0, .25, .75, 1.2])
    s = 3 * sin(TAU * 6 * t) * ease((t - .65) / .15)
    sh = lambda q, e: {**q, 'swing': q['swing'] + s * e, 'elbow': q['elbow'] + s * .5}
    return P(root=K(t, (0, 0, -.25), (0, 0, -1.4), (0, -.4, .1), (0, -.5, .1)), rr=K(t, (0, 0, 0), (-5, 0, 0), (7, 0, 0), (9, 0, 0)), chest=K(t, (0, 0, 0), (-8, 0, 0), (11, 0, 0), (13, 0, 0)), head=K(t, (0, 0, 0), (6, 0, 0), (12, 0, 0), (16, 0, 0)), R=sh(K(t, REST, A_(swing=16, out=16, elbow=32), SKY, SKY), 1), L=sh(K(t, REST, A_(swing=16, out=16, elbow=32), SKY, SKY), -1), t=t, fling=.12 * ease(t / .8), wood=s * .6)


def pods_hit(t):
    """1.0: pulls the seeds down with both arms"""
    K = tr([0, .14, .34, 1.0])
    D = A_(swing=36, out=24, elbow=26, curl=62)
    return P(root=K(t, (0, -.5, .1), (0, .2, -2.0), (0, .2, -2.2), (0, 0, -.25)), rr=K(t, (9, 0, 0), (-9, 0, 0), (-10, 0, 0), (0, 0, 0)), chest=K(t, (13, 0, 0), (-13, 0, 0), (-15, 0, 0), (0, 0, 0)), head=K(t, (16, 0, 0), (4, 0, 0), (8, 0, 0), (0, 0, 0)), R=K(t, SKY, {**D, 'swing': 60}, D, REST), L=K(t, SKY, {**D, 'swing': 60}, D, REST), t=1.2 + t)


KNEEL = dict(root=(0, -.4, -5.4), rr=(-6, 0, 0), hips=(4, 0, 0), fl=(3.0, 0, 0, .5), fr=(-4.6, 1.2, -38, .2))
OPEN = A_(swing=22, out=50, elbow=36, twist=-30, curl=-8)


def call_wind(t):
    """6.5: goes down on one knee, opens its arms and bares its heart; the stones race round it; at the end it all draws in"""
    K = tr([0, .9, 1.5, 5.7, 6.5])
    k = K(t, 0, 1, 1, 1, 1)
    b, s = sin(TAU * t / 1.3), sin(TAU * 7 * t) * ease((t - 3.5) / 2.5)
    e = K(t, 0, 0, 0, 0, 1)
    g = K(t, REST, A_(swing=26, out=24, elbow=30, curl=30), OPEN, {**OPEN, 'out': 60, 'swing': 30}, HUG)
    return P(root=(.05 * s, -.4 * k, -.25 - 5.15 * k + .12 * b * k - .5 * e), rr=((-6 - 8 * e) * k, 0, 0), hips=(4 * k, 0, 0), chest=((6 + 1.6 * b) * k - 26 * e + .4 * s, 0, 0), head=(K(t, 0, 8, -2, 10, -14), 0, .8 * s), R=g, L=g, fl=(3.0 * k, 0, 0, .5 * k), fr=(-4.6 * k, 1.2 * k, -38 * k, .2 * k), t=t, orbit=1080 * (max(0, t - .9) / 5.6)**1.8, fling=K(t, 0, .05, .1, .25, -.25), wood=2 * b)


def call_hit(t):
    """1.3: bursts up with its arms thrown out, light pouring from its chest; comes to rest"""
    K = tr([0, .12, .45, .80, 1.3])
    W = A_(swing=40, out=86, yaw=-14, elbow=6, curl=-18, reach=.9)
    s = sin(TAU * 11 * t) * K(t, 0, 1, .8, 0, 0)
    k = K(t, 1, .3, 0, 0, 0)
    return P(root=(.12 * s, K(t, -.4, 0, 0, 0, 0), K(t, -5.9, -.8, .3, -.2, -.25)), rr=K(t, (-14, 0, 0), (8, 0, 0), (9, 0, 0), (3, 0, 0), (0, 0, 0)), hips=(4 * k, 0, 0), chest=K(t, (-20, 0, 0), (17, 0, 0), (20, 0, 0), (6, 0, 0), (0, 0, 0)), head=K(t, (-14, 0, 0), (14, 0, 0), (20, 0, 0), (4, 0, 0), (0, 0, 0)), R=K(t, HUG, W, W, A_(swing=22, out=40), REST), L=K(t, HUG, W, W, A_(swing=22, out=40), REST), fl=(3.0 * k, 0, 0, .5 * k + .3 * (1 - k) * K(t, 0, 1, 1, .5, 0)), fr=(-4.6 * k, .15 * k, -38 * k, .2 * k + .3 * (1 - k) * K(t, 0, 1, 1, .5, 0)), t=6.5 + t, fling=K(t, -.25, .5, .9, .5, 0))


KN = A_(swing=40, out=10, elbow=26, curl=30, wrist=20)


def kneel(t):
    """.8: something gives; it drops to one knee and catches itself on a hand"""
    K = tr([0, .14, .42, .55, .8])
    k = K(t, 0, .1, 1, 1, 1)
    return P(root=(K(t, 0, .4, .3, .3, .3), K(t, 0, -.8, .2, .2, .1), K(t, -.25, -.3, -5.9, -5.5, -5.6)), rr=K(t, (0, 0, 0), (9, 0, 3), (-22, 0, 3), (-19, 0, 3), (-20, 0, 3)), hips=(8 * k, 0, 0), chest=K(t, (0, 0, 0), (10, 4, 0), (-20, -6, 4), (-15, -6, 4), (-16, -6, 4)), head=K(t, (0, 0, 0), (14, 0, 0), (-20, 0, 0), (-14, 0, 0), (-15, 0, 0)), R=K(t, REST, A_(swing=-10, out=30, elbow=20, curl=-10), {**KN, 'swing': 44}, KN, KN), L=K(t, REST, A_(swing=-14, out=36, elbow=20, curl=-10), A_(swing=24, out=10, elbow=52, curl=20), A_(swing=22, out=10, elbow=52, curl=20), A_(swing=22, out=10, elbow=52, curl=20)),
             fl=(3.0 * k, .8 * bump(t, .1, .32), 0, .5 * k), fr=(-4.6 * k, 1.2 * k, -38 * k, .2 * k), drop=.75 * ease((t - .15) / .5), t=t)


def winded(t):
    """2 s loop: on its knee, heaving; its stones lie low"""
    b, c = sin(TAU * t * 1), sin(TAU * t)
    return P(root=(.3, .1, -5.6 + .22 * b), rr=(-20 + 1.2 * b, 0, 3), hips=(8, 0, 0), chest=(-16 + 3 * b, -6, 4), head=(-15 - 3 * b, 3 * c, 0), R={**KN, 'elbow': 26 + 2 * b}, L=A_(swing=22 + 2 * b, out=10, elbow=52, curl=20), fl=(3.0, 0, 0, .5), fr=(-4.6, 1.2, -38, .2), drop=.75, t=.8 + 6 * t)


def roar(t):
    """2.6: gets up, spreads its arms and shakes the forest"""
    K = tr([0, .55, .95, 1.15, 2.1, 2.6])
    k = K(t, 1, .1, 0, 0, 0, 0)
    s = sin(TAU * 10 * t) * K(t, 0, 0, .1, 1, .8, 0)
    W = A_(swing=26, out=70, yaw=-22, elbow=30, curl=36, reach=.5)
    q = {'L': K(t, A_(swing=22, out=10, elbow=52, curl=20), A_(swing=34, out=10, elbow=60, curl=60), HUG, W, {**W, 'out': 78}, REST), 'R': K(t, KN, A_(swing=34, out=10, elbow=60, curl=60), HUG, W, {**W, 'out': 78}, REST)}
    return P(root=(.14 * s, K(t, .1, 0, -.2, .2, .2, 0), K(t, -5.6, -2.2, -2.6, .1, .1, -.25)), rr=K(t, (-20, 0, 3), (-10, 0, 0), (-12, 0, 0), (8, 0, 0), (9, 0, 0), (0, 0, 0)), hips=(8 * k, 0, 0), chest=K(t, (-16, -6, 4), (-10, 0, 0), (-18, 0, 0), (15, 0, 0), (17, 0, 0), (0, 0, 0)), head=(K(t, -15, 0, -14, 20, 18, 0) + 1.4 * s, 0, 1.6 * s), R=q['R'], L=q['L'], fl=(3.0 * k, 0, 0, .5 * k + .5 * (1 - k)), fr=(-4.6 * k, .15 * k, -38 * k, .2 * k + .5 * (1 - k)), drop=.75 * K(t, 1, .4, 0, 0, 0, 0), fling=K(t, 0, 0, -.2, .5, .6, 0), orbit=K(t, 0, 0, 0, 40, 260, 360), wood=3 * s, t=t)


def hurt(t):
    """.35: a shiver through the blocks, no more"""
    k = float(key(t, (0, 0), (.06, 1), (.16, .5), (.35, 0)))
    p = dict(root=A(0, -.12 * k, 0), feet={l: ((FOOT[0] * s, FOOT[1], TZ), 0, 0, 0) for l, s in (('HR', 1), ('HL', -1))}, move={}, aim={})
    p['Chest'], p['Head'] = rot(1.6 * k, 1.5 * k, 0), rot(3 * k, -3 * k, 0)
    p['ShoulderR'], p['ShoulderL'] = rot(-3 * k), rot(-3 * k)
    return p


def death(t):
    """5.0: sinks to its knees, looks up, the light goes out of it, and it comes apart into the hill it was made of"""
    K = tr([0, .5, 1.0, 2.0, 2.5, 5.0])
    k = K(t, 0, .4, 1, 1, 1, 1)
    f = ease((t - 2.2) / .75)**1.6                 # the fall of the blocks
    b = .6 * bump(t, 2.95, .35)
    s = sin(TAU * 8 * t) * K(t, 0, .5, .3, 1, 0, 0) * (1 - f)
    q = K(t, REST, A_(swing=-10, out=26, elbow=24), A_(swing=10, out=24, elbow=20, curl=10), A_(swing=8, out=34, elbow=16, curl=-14), A_(swing=6, out=20, elbow=8), A_(swing=6, out=20, elbow=8))
    p = P(root=(.1 * s, K(t, 0, -.4, 0, 0, 0, 0), K(t, -.25, -1.2, -5.4, -5.3, -5.4, -5.4) - 2.4 * f + b * .2), rr=(K(t, 0, 6, -8, 4, -6, -6) - 6 * f, 0, 4 * f), hips=(0, 0, 0), spine=(-10 * f, 0, 0), chest=(K(t, 0, 8, -14, 10, -6, -6) - 20 * f, 0, 6 * f), head=(K(t, 0, 10, -16, 24, -10, -10) - 26 * f, 0, 16 * f), R=q, L=q, fl=(2.2 * k, 0, 0, .8 * k), fr=(-4.2 * k, .15 * k, -34 * k, .8 * k), drop=ease((t - 2.0) / .5), t=t * 0, wood=-14 * f)
    m = p['move']
    m['Spine'] = A(0, 0, -1.6 * f)
    m['Chest'] = A(0, .6 * f, -3.0 * f)
    m['Head'] = A(.5 * f, 2.6 * f, -2.6 * f)
    m['Halo'] = A(0, -2.0 * f, -4.0 * f)
    m['ArmR'], m['ArmL'] = A(2.0 * f, 1.4 * f, -5.6 * f + b), A(-2.4 * f, 2.2 * f, -5.6 * f + b)
    m['ShoulderR'], m['ShoulderL'] = A(1.8 * f, 0, -3.6 * f), A(-1.8 * f, .4 * f, -3.6 * f)
    p['ArmR'] = p['ArmR'] @ rot(58 * f, 0, -34 * f)
    p['ArmL'] = p['ArmL'] @ rot(64 * f, 0, 30 * f)
    p['ForeR'] = p['ForeR'] @ rot(14 * f, 0, -10 * f)
    p['BranchR'], p['BranchL'] = rot(-18 * f, 0, 16 * f), rot(-10 * f, 0, -20 * f)
    p['Halo'] = rot(26 * f, 0, 8 * f)
    return p


CLIPS = dict(idle=(idle, 6, True), walk=(walk, 1, True), turn=(turn, 1, True), rush=(rush, 1, True), sweep_wind=(sweep_wind, 1.05, False), sweep_hit=(sweep_hit, .35, False), back_wind=(back_wind, .79, False), back_hit=(back_hit, .35, False), sweep_end=(sweep_end, .9, False), slam_wind=(slam_wind, 1.4, False), slam_hit=(slam_hit, .9, False), slam_again=(slam_again, .7, False), slam_end=(slam_end, 1.9, False),
             roots_wind=(roots_wind, 1.15, False), roots_hit=(roots_hit, .45, False), roots_end=(roots_end, .9, False), spores_wind=(spores_wind, .8, False), spores_hit=(spores_hit, 1.0, False), rush_wind=(rush_wind, 1.5, False), rush_end=(rush_end, 1.6, False), grip_wind=(grip_wind, 1.3, False), grip_hit=(grip_hit, 1.35, False), grip_end=(grip_end, .6, False),
             pods_wind=(pods_wind, 1.2, False), pods_hit=(pods_hit, 1.0, False), call_wind=(call_wind, 6.5, False), call_hit=(call_hit, 1.3, False), kneel=(kneel, .8, False), winded=(winded, 1, True), roar=(roar, 2.6, False), hurt=(hurt, .35, False), death=(death, 5.0, False))
REAL = dict(walk=17.0 / 11, rush=30.0 / 58, winded=2.2, turn=1.6)


def bake(sk, _bake=bake):
    return _bake(rig(sk), CLIPS, REAL, STRIDE, {}, 40)
