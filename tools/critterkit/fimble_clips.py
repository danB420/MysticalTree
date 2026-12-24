"""Fimble Feet animation: never quite still, on the tips of its hooves; fins and tails stream behind every move."""
from quad import *
import fimble

SPR = [([f'FinA{d}', f'FinB{d}', f'FinC{d}'], 300, 24) for d in 'LR'] + [([f'CrestA{d}', f'CrestB{d}'], 320, 25) for d in 'LR'] + [
    (['EarL'], 420, 24), (['EarR'], 420, 24), (['Mane'], 160, 10), (['Wither'], 150, 10), (['Tail1', 'Tail2', 'Tail3', 'Tail4', 'Tail5'], 95, 8.5), (['Wisp1', 'Wisp2', 'Wisp3', 'Wisp4'], 80, 7.5)]
Q = Quad((.30, .96, .17), (.31, -1.42, .19), SPR, lid=.2, floor={**{f'{b}{d}': .12 for b in ('FinA', 'FinB', 'FinC', 'CrestB') for d in 'LR'}, **{f'Tail{i}': .22 for i in range(1, 6)}, **{f'Wisp{i}': .12 for i in range(1, 5)}, 'Wither': .1, 'Mane': .1})
rig, TZ = Q.rig, Q.TZ
TAIL, WISP = ['Tail%d' % i for i in range(1, 6)], ['Wisp%d' % i for i in range(1, 5)]


def P(fins=(0, 0), crest=None, breeze=(0, 0, 0), stream=0., **k):
    """fins/crest = (laid back, spread); breeze = (loop time 0..1, waves per loop, degrees); stream = 1: tails straight out behind"""
    p = Q.P(**k)
    crest = crest or (fins[0] * .7, fins[1] * .5)
    t, n, a = breeze
    w = lambda ph: a * sin(TAU * (t * n - ph))
    for d, e in (('L', -1), ('R', 1)):
        p['FinA' + d] = rot(fins[0] * .6 + w(.05 + .1 * e), 0, fins[1] * e)
        p['FinB' + d] = rot(fins[0] * .3 + w(.22 + .1 * e), 0, fins[1] * .4 * e)
        p['FinC' + d] = rot(fins[0] * .1 + w(.40 + .1 * e) * 1.3, 0, 0)
        p['CrestA' + d] = rot(crest[0] * .7 + w(.15 - .1 * e) * .7, 0, crest[1] * e)
        p['CrestB' + d] = rot(crest[0] * .3 + w(.35 - .1 * e), 0, 0)
    p['Mane'] = rot(w(.1) * .8, w(.3), 0)
    p['Wither'] = rot(w(.2) * .8, w(.4), 0)
    for i, b in enumerate(TAIL):
        p[b] = rot((-6, 9, 6, -16, -30)[i] * stream + w(.1 + .16 * i) * .7, w(.3 + .16 * i) * (.5 + .2 * i), 0)
    for i, b in enumerate(WISP):
        p[b] = rot((16, 10, -10, -22)[i] * stream + w(.4 + .18 * i) * .8, w(.05 + .18 * i) * (.6 + .2 * i), 0)
    return p


def idle(t):
    """6 s: alert, looks round in quick starts, trips lightly from hoof to hoof"""
    b = sin(TAU * t / 3)
    yaw = F1(t, (0, 0), (.7, 0), (.95, 30), (1.9, 27), (2.15, -6), (2.9, -8), (3.12, -36), (4.2, -33), (4.5, 0), (6, 0))
    nod = F1(t, (0, 0), (.75, -5), (.95, 3), (1.9, 0), (2.0, -5), (2.9, 0), (3.12, 5), (4.2, 3), (4.5, -3), (4.9, 0), (6, 0))
    tap = lambda *a: sum(bump(t, x, .24) for x in a)
    r, l = tap(2.2, 2.68), tap(2.44, 5.1)
    h = tap(4.62), tap(4.84)
    tw = bump(t, 1.4, .22) + bump(t, 1.66, .2), bump(t, 3.6, .22) + bump(t, 5.4, .2)
    p = P(root=(.05 * sin(TAU * t / 6), 0, .02 * b + .02 * (r + l)), Chest=(.8 * b, yaw * .06, 0), Neck=(-1.4 * b + nod * .3, yaw * .25, 0), Neck2=(nod * .3, yaw * .3, 0), Head=(nod * .6 + b, yaw * .42, yaw * .1), fins=(4 * b, 0), breeze=(t / 6, 3, 5.),
          ears=dict(L=(-14 * tw[1], -14 * tw[1]), R=(-14 * tw[0], -14 * tw[0])), front=dict(R=(.03 * r, .30 * r, -30 * r), L=(.03 * l, .30 * l, -30 * l)), hind=dict(R=(0, .16 * h[0], -24 * h[0]), L=(0, .16 * h[1], -24 * h[1])), jaw=1)
    return Q.lids(p, wave_blink(t, .82, 2.05, 3.0, 4.4, 5.6))


def graze(t):
    """6 s loop: nose in the flowers, one glance up"""
    ch, sw = sin(TAU * 2.5 * t), sin(TAU * t / 6)
    u = ease((t - 3.2) / .25) * (1 - ease((t - 4.6) / .4))
    d = 1 - u
    p = P(root=(0, 0, -.18 * d), rootrot=(-4 * d, 0, 0), Chest=(-10 * d, 0, 0), Neck=(-74 * d - 4 * u, 7 * sw, 0), Neck2=(-34 * d, 6 * sw + 12 * u, 0), Head=(46 * d + 2 * ch * d, 4 * sw + 14 * u, 0), jaw=2 + 3 * ch * d, front=dict(L=(.32 * d, 0, 0), R=(-.10 * d, 0, 0)),
             fins=(-12 * d, 6 * d), breeze=(t / 6, 3, 5.), ears=dict(L=(-10 * bump(t, 2, .25), 0), R=(-12 * bump(t, 1.2, .25), 0)))
    return Q.lids(p, max(.35 * d, wave_blink(t, 3.3)))


STRIDE = dict(walk=4.2, trot=7.2, run=15.0)


def walk(t):
    f = Q.steps(t, {HL: 0, FL: -.25, HR: -.5, FR: -.75}, .60, STRIDE['walk'] * .60, .55, -36, -60, narrow=.12)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(.05 * sin(a + .6), 0, -.09 + .05 * cos(b + .5)), rootrot=(.8 * sin(b), 0, 1.4 * sin(a + .6)), Hips=(0, 4 * sin(a + .3), 2.5 * sin(a)), Chest=(sin(b + 1), -4 * sin(a - .9), -2 * sin(a - 1.2)), Neck=(-5 + 3 * sin(b + 2.0), 2 * sin(a - .9), 0), Neck2=(-3 + 2 * sin(b + 2.4), 0, 0), Head=(8 - 4 * sin(b + 2.6), 2 * sin(a - .9), 0),
             feet=f, fins=(5 + 3 * sin(b), 0), breeze=(t, 1, 5), stream=.15, ears=(-4 - 3 * sin(b + 1), 0), jaw=1)


def trot(t):
    """a prance: knees high, a clear float between the steps"""
    f = Q.steps(t, {HL: 0, FR: -.02, HR: -.5, FL: -.52}, .36, STRIDE['trot'] * .36, 1.05, -48, -78, narrow=.12)
    a, b = TAU * t, 2 * TAU * t
    return P(root=(0, 0, -.04 + .20 * sin(b - 1.9)), rootrot=(1.2 * sin(b + .4), 0, sin(a)), Hips=(0, 4 * sin(a), 2.5 * sin(a)), Chest=(0, -4 * sin(a), -2 * sin(a)), Neck=(-3 + 3 * sin(b + .8), 0, 0), Neck2=(-2, 0, 0), Head=(6 - 3 * sin(b + 1.2), 0, 0), feet=f, fins=(10 + 4 * sin(b), 0), breeze=(t, 2, 5), stream=.4, ears=(-9 - 4 * sin(b), 0), jaw=1)


RD = .15
RH = cyc(stance(RD, STRIDE['run'] * RD) + [(.24, -2.20, .75, -72), (.36, -2.40, 1.30, -88), (.52, -1.10, 1.45, -80), (.67, .65, 1.10, -44), (.81, 2.05, .85, -2), (.92, 1.95, .36, 10)])
RF = cyc(stance(RD, STRIDE['run'] * RD) + [(.24, -1.95, .62, -76), (.36, -1.60, 1.00, -100), (.51, -.20, 1.16, -88), (.65, 1.35, 1.30, -36), (.79, 2.50, 1.20, 16), (.91, 2.20, .58, 18)])


def run(t, low=.55, k=1.):
    """all four legs reach right out, body low and level, neck stretched into the wind"""
    f = Q.gallop(t, {HL: 0, HR: .06, FR: .45, FL: .52}, (RF, RH), RD, dy=(.10, .35), narrow=.3)
    c = lambda at, n=1: cos(TAU * n * (t - at))
    g = c(.90)
    return P(root=(0, .10 * c(.3), -.36 + .22 * c(.33, 1) + .10 * c(.34, 2)), rootrot=(6 * c(.12) - 2, 0, 1.2 * c(.2)), Hips=(15 * g + 2, 0, 0), Spine=(-10 * g, 0, 0), Chest=(-5 * g, 0, 0), Neck=(-16 - 6 * c(.14) - 26 * low, 0, 0), Neck2=(-5 - 3 * c(.18) - 10 * low, 0, 0), Head=(20 + 4 * c(.2) + 14 * low, 0, 0), feet=f,
             fins=(44 + 4 * c(.4) + 10 * low, -8), breeze=(t, 1, 6), stream=1., ears=(-26 - 6 * c(.6), -8), jaw=3)


# ------------------------------------------------------------------ attacks
def dash_wind(t):
    """slipstream .55: sinks onto its haunches, a front hoof rattles the ground"""
    k = ease(t / .22)
    s = max(0, sin(TAU * 5.5 * (t - .10))) * (t > .10) * (1 - ease((t - .44) / .08))
    return P(root=(0, -.48 * k, -.42 * k), rootrot=(-6 * k, 0, 0), Hips=(6 * k, 0, 0), Neck=(-34 * k, 0, 0), Neck2=(-14 * k, 0, 0), Head=(30 * k + 2 * sin(TAU * 7 * t) * k, 0, 0), front=dict(R=(.35 * k, .36 * s, -40 * s), L=(.20 * k, 0, 0)), hind=dict(R=(.18 * k, 0, 0), L=(-.12 * k, 0, 0)),
             fins=(40 * k, -8 * k), breeze=(t / .55, 3, 6 * k), stream=k, ears=(-30 * k, 0), jaw=1 + 3 * k)


def dash(t):
    """.5: one enormous stretched bound after another, low over the ground"""
    p, q = run(t * 3.0 + .30, low=1.), dash_wind(.5)
    k = ease(t / .07)
    p['root'] = p['root'] + A(0, 0, -.12)
    return blend(q, p, k)


def dash_turn(t):
    """.4: plants all four, whips round, crouches again"""
    K = track([0, .10, .22, .40])(t)
    a = float(K(1, 1, .4, 0))
    p = dash_wind(.30 + .2 * ease(t / .4))
    s = P(root=(0, float(K(-.35, -.55, -.5, -.48)), float(K(-.45, -.60, -.50, -.42))), rootrot=(float(K(6, 9, 0, -6)), 0, float(K(16, 22, 8, 0))), Hips=(10 * a, 0, 0), Chest=(0, float(K(-14, -22, -6, 0)), 0), Neck=(float(K(-10, -12, -28, -34)), float(K(-14, -20, -6, 0)), 0), Neck2=(-14, 0, 0), Head=(24, -10 * a, 0),
          front=(.55 * a, 0, 8 * a, .18 * a), hind=(.55 * a, 0, 0, .12 * a), fins=(26, 6 * a), stream=1 - a * .5, ears=(-30, 0), jaw=6)
    return blend(s, p, ease((t - .22) / .16))


def dash_stop(t):
    """.8: skids on stiff legs, fins fly forward, tosses its head"""
    K = track([0, .12, .30, .52, .80])(t)
    a = float(K(.5, 1, .7, .1, 0))
    return P(root=(0, float(K(0, -.40, -.28, 0, 0)), float(K(-.3, -.46, -.32, .02, 0))), rootrot=(float(K(-4, 9, 6, 0, 0)), 0, 0), Hips=(10 * a, 0, 0), Neck=(float(K(-40, -6, -4, 6, 0)), 0, 0), Neck2=(float(K(-14, 0, 0, 4, 0)), 0, 0), Head=(float(K(28, 4, 0, 14, 0)), float(K(0, 0, 10, -14, 0)), 0), front=(.66 * a, 0, 9 * a, .08 * a), hind=(.46 * a, 0, 0, .06 * a),
             fins=(float(K(24, -14, -8, 4, 0)), 6 * a), stream=float(K(1, .1, 0, 0, 0)), ears=(-18 * a, 0), jaw=1 + 5 * a)


def gust_wind(t):
    """wind cutter .6: turns its head far back over one shoulder and rises, fins gathered"""
    K = track([0, .18, .46, .60])(t)
    return P(root=(float(K(0, .04, .10, .10)), float(K(0, -.12, -.30, -.34)), float(K(0, -.24, .02, .10))), rootrot=(float(K(0, -2, 9, 12)), float(K(0, 3, 8, 9)), float(K(0, 2, 5, 6))), Hips=(float(K(0, 2, -5, -6)), 0, 0), Chest=(0, float(K(0, 5, 14, 16)), 0), Neck=(float(K(0, -10, 4, 8)), float(K(0, 10, 26, 30)), 0), Neck2=(float(K(0, -4, 2, 4)), float(K(0, 8, 20, 22)), 0),
             Head=(float(K(0, -8, 6, 12)), float(K(0, 8, 18, 20)), float(K(0, -6, -18, -22))), front=dict(R=(float(K(0, 0, .2, .25)), float(K(0, .1, .75, .95)), float(K(0, -10, -56, -62))), L=(.10 * ease(t / .3), 0, 0)), fins=(float(K(0, 8, 26, 30)), float(K(0, -4, -12, -14))), stream=.4, ears=(float(K(0, -10, -26, -30)), 0), jaw=2)


def gust_throw(t):
    """.8: whips head and fins across; the blade of wind leaves on the first frame"""
    K = track([0, .08, .20, .42, .80])(t)
    return P(root=(float(K(.10, -.08, -.10, -.03, 0)), float(K(-.34, .30, .34, .10, 0)), float(K(.10, -.22, -.30, -.06, 0))), rootrot=(float(K(12, -6, -7, 0, 0)), float(K(9, -7, -9, -2, 0)), float(K(6, -6, -7, -1, 0))), Chest=(0, float(K(16, -12, -16, -5, 0)), 0), Neck=(float(K(8, -28, -32, -8, 0)), float(K(30, -18, -28, -8, 0)), 0), Neck2=(float(K(4, -12, -12, -2, 0)), float(K(22, -12, -20, -5, 0)), 0),
             Head=(float(K(12, 10, 14, 4, 0)), float(K(20, -14, -22, -5, 0)), float(K(-22, 14, 20, 3, 0))), front=dict(R=(float(K(.25, .55, .50, .1, 0)), float(K(.95, .10, 0, 0, 0)), float(K(-62, -6, 0, 0, 0))), L=(float(K(.10, .05, .05, 0, 0)), 0, 0)), fins=(float(K(30, -30, -22, 6, 0)), float(K(-14, 12, 8, 0, 0))), stream=float(K(.4, .2, .1, 0, 0)), ears=(float(K(-30, -24, -14, 0, 0)), 0), jaw=float(K(2, 14, 10, 2, 1)))


def flick(t):
    """hoof flick .4 + .2: a quick high knee, then the hoof snaps out"""
    K = track([0, .16, .32, .40, .48, .60])(t)
    return P(root=(0, float(K(0, -.22, -.26, .34, .28, 0)), float(K(0, -.06, .08, .02, 0, 0))), rootrot=(float(K(0, 4, 11, 7, 4, 0)), 0, float(K(0, -2, -3, 2, 1, 0))), Hips=(float(K(0, -2, -5, -3, 0, 0)), 0, 0), Neck=(float(K(0, 4, 8, -14, -8, 0)), 0, 0), Neck2=(float(K(0, 2, 4, -6, -3, 0)), 0, 0), Head=(float(K(0, -6, -12, 10, 6, 0)), 0, 0),
             front=dict(R=(float(K(0, .10, .28, 2.20, 1.45, 0)), float(K(0, .85, 1.45, 1.95, .95, 0)), float(K(0, -60, -84, 48, 10, 0))), L=(0, 0, 0)), fins=(float(K(0, 4, 12, -12, -6, 0)), 0), stream=.2, ears=(float(K(0, -16, -26, -28, -14, 0)), 0), jaw=float(K(1, 2, 4, 9, 4, 1)))


def winded(t):
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.03 * c, 0, -.22 + .04 * b), rootrot=(-2 + b, 0, c), Chest=(-3 + 2.4 * b, 0, 0), Neck=(-36 + 3 * b, 2 * c, 0), Neck2=(-12 + 2 * b, 0, 0), Head=(28 + 4 * b, 0, 2 * c), front=(.20, 0, 0, .16), hind=(0, 0, 0, .06), fins=(-14 + 3 * b, 10), breeze=(t, 1, 3), ears=(-14 - 3 * b, 12), jaw=9 + 4 * b)
    return Q.lids(p, max(.35, wave_blink(t, .55)))


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    p = P(root=(.05 * k, -.28 * k, -.18 * k), rootrot=(6 * k, 5 * k, 5 * k), Chest=(4 * k, 0, 0), Neck=(14 * k, 9 * k, -6 * k), Head=(float(K(0, 14, -8, -3, 0)), 8 * k, -12 * k), fins=(-18 * k, 8 * k), ears=(-34 * k, 8 * k), jaw=1 + 14 * k, front=dict(R=(.05 * k, .30 * k, -20 * k), L=(0, 0, 0)))
    return Q.lids(p, k)


def death(t):
    """1.4: a leg folds, it sinks down on its side, the fins settle last"""
    K = track([0, .16, .46, .80, .95, 1.4])(t)
    ro, f = float(K(0, -5, 14, 84, 80, 82)), float(K(0, 0, .30, 1, 1, 1))
    x, z = float(K(0, 0, .2, .7, .72, .72)), float(K(0, -.2, -1.0, -2.38, -2.46, -2.50))
    rows = {FR: (x - 2.2, 1.7, .40), FL: (x - 1.9, 1.1, .92), HR: (x - 2.1, -2.0, .40), HL: (x - 1.8, -1.4, .92)}
    p = P(root=(x, 0, z), rootrot=(float(K(0, 5, -14, -2, 0, 0)), 0, ro), Neck=(float(K(0, 12, -14, -10, -20, -22)), 0, float(K(0, 0, -6, -16, 6, 4))), Neck2=(float(K(0, 6, -6, -4, -6, -8)), 0, float(K(0, 0, 0, -10, 2, 2))), Head=(float(K(0, 6, -4, 0, 4, 4)), 0, float(K(0, 0, 0, -10, 6, 4))), fins=(16 * f, -6 * f), stream=.6 * f, ears=(-18 * f, 10 * f), feet=Q.lying(0, f, ro, rows), jaw=float(K(1, 14, 8, 8, 5, 4)))
    return Q.lids(p, float(K(0, .7, .2, .7, 1, 1)))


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


CLIPS = dict(idle=(idle, 6, True), graze=(graze, 6, True), walk=(walk, 1, True), trot=(trot, 1, True), run=(run, 1, True), dash_wind=(dash_wind, .55, False), dash=(dash, .5, False), dash_turn=(dash_turn, .4, False), dash_stop=(dash_stop, .8, False), gust_wind=(gust_wind, .6, False), gust_throw=(gust_throw, .8, False),
             flick=(flick, .6, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.4, False))
REAL = dict(walk=4.2 / 7, trot=7.2 / 12, run=15.0 / 23)


def bake(sk, _bake=bake):
    return _bake(rig(sk), CLIPS, REAL, STRIDE, dict(run=8, trot=3, dash=16), 48)
