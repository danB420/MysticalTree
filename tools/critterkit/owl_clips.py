"""Golden Owl animation. Wings: `open` unfolds every feather from the perched pose, then the arm beats in three parts that
follow each other (shoulder, forearm, hand), so that the tips lag behind."""
from quad import *
from scipy.spatial.transform import Rotation as Ro, Slerp
import owl

HIP = A(0, 0, 2.2)
TOE = A(.36, -.02, .14)
M = np.diag([-1., 1, 1])
SP = {}
for n, (p, b, d, o, ds, os_) in owl.WING.items():
    SP[n] = Ro.from_matrix(owl.frame(ds, os_) @ owl.frame(d, o).T).as_rotvec()
for n, (p, b, a, sp, *_r) in owl.FEATHERS.items():
    SP[n] = Ro.from_matrix(owl.frame(owl.back(sp), owl.UP) @ owl.frame(owl.fold(a), owl.OUT).T).as_rotvec()


def wings(s, a=0., b=0., c=0., sweep=0., twist=0., fan=0., R=None):
    """s 0 folded .. 1 open; a, b, c = degrees up at the shoulder, more at the elbow, more at the hand; sweep back; twist = leading edge up.
    fan spreads the hand feathers further. -> bone: rotation seen from the root"""
    out = {}
    for n, v in SP.items():
        k = s
        W = Ro.from_rotvec(v * k).as_matrix()
        hand = n.startswith('Pri') or n == 'WingC'
        up = a + (0 if n == 'WingA' else b) + (c if hand else 0)
        f = 0
        if n.startswith('Pri'):
            i = int(n[3]) - 1
            f = fan * (i - 1.5) * -5
            up += (i - 2) * c * .10
        sw = sweep * (.4 if n == 'WingA' else 1 if hand else .7)
        W = ry(-up * s) @ rzz(-sw * s + f * s) @ rx(twist * s * (1 if hand else .5)) @ W
        out[n + 'R'] = W
        out[n + 'L'] = M @ W @ M
    return out


def rig(sk):
    legs = {'H' + d: tuple(n + d for n in ('HThigh', 'HShin', 'HFoot', 'HToe')) for d in 'RL'}
    return Rig(sk, legs, [(['TuftR'], 420, 24), (['TuftL'], 420, 24)])


def P(root=(0, 0, 0), rootrot=(0, 0, 0), wing=None, wingL=None, legs=None, tail=(0, 0), tuft=0., lid=0., **k):
    """legs: None = standing where it is, else (x, y, z, pitch) of the toe joint in the space of the body"""
    B_ = rot(*rootrot)
    p = dict(root=A(*root), Root=B_, feet={}, move={}, aim={}, rel={})
    w = wing or wings(0)
    p['rel'] = {n: v for n, v in w.items() if n[-1] == 'R'}
    p['rel'].update({n: v for n, v in (wingL or w).items() if n[-1] == 'L'})
    for d, e in (('R', 1), ('L', -1)):
        if legs is None:
            p['feet']['H' + d] = (tuple(TOE * A(e, 1, 1)), 0, 0, 0)
        else:
            L = legs[d] if isinstance(legs, dict) else legs
            q = HIP + A(*root) + B_ @ (A(L[0] * e, L[1], L[2]) - HIP)
            p['feet']['H' + d] = (tuple(q), L[3] + rootrot[0], L[3] + rootrot[0] + (L[4] if len(L) > 4 else 0), 0)
        p['Tuft' + d] = rot(-tuft, 0, 0)
        p['TailFan' + d] = rot(0, -e * tail[1], 0)
    p['Tail'] = rot(-tail[0])
    for n, v in k.items():
        p[n] = rot(*v)
    if lid > .02:
        p['move'] = {'Lid': A(0, .25 * lid, 0)}
    return p


TUCK = (.30, -.55, 1.15, -70, -30)


def idle(t):
    """7 s on the perch: turns only its head, very far; tilts it; settles its feathers; slow blinks"""
    b = sin(TAU * t / 3.5)
    yaw = F1(t, (0, 0), (.9, 0), (1.25, 72), (2.6, 68), (3.0, 0), (4.0, -4), (4.4, -88), (5.6, -84), (6.2, 0), (7, 0))
    tilt = F1(t, (0, 0), (1.5, 0), (1.8, 24), (2.4, 24), (2.8, 0), (4.8, 0), (5.0, -16), (5.5, -16), (5.9, 0), (7, 0))
    puff = bump(t, 3.0, 1.1)
    sh = sin(TAU * 9 * t) * puff
    return P(root=(.02 * sin(TAU * t / 7), 0, .015 * b), rootrot=(.6 * b - 2 * puff, 0, .8 * sin(TAU * t / 7) + 1.6 * sh), wing=wings(.02 + .02 * b + .10 * puff, 3 * sh), Head=(-2 * abs(yaw) / 80, yaw, tilt), Chest=(.8 * b, 0, 0), tail=(2 * b + 4 * sh, 3 * puff), tuft=6 * puff + 14 * bump(t, 4.3, .3), lid=wave_blink(t, 1.1, 2.8, 4.2, 5.9) or 0)


def beat(u, deep=1.):
    """one stroke, 0 = top. The way down is quicker. -> (shoulder, elbow, hand, open, twist, lift of the body)"""
    u %= 1
    s = u / .44 * .5 if u < .44 else .5 + (u - .44) / .56 * .5
    ph = TAU * s
    up = cos(ph)
    el = cos(ph - .75)
    ha = cos(ph - 1.35)
    rise = max(0, -sin(ph))                    # the way up: the hand folds in
    down = max(0, sin(ph))
    return (6 + 46 * up) * deep, (13 * el - 8 * rise) * deep, (20 * ha - 24 * rise) * deep, 1 - .20 * rise, -14 * down + 16 * rise, -cos(ph - .5)


def fly(t):
    """.5 s, one beat, level flight"""
    a, b, c, s, tw, y = beat(t / .5, .92)
    return P(root=(0, 0, .13 * y), rootrot=(-54 + 2.5 * y, 0, 0), wing=wings(s, a + 4, b, c, sweep=8 * (1 - s) * 5, twist=tw, fan=.35), Chest=(2 * y, 0, 0), Head=(48 - 3 * y, 0, 0), legs=TUCK, tail=(-8 + 5 * y, 4), tuft=26)


def hover(t):
    """.5 s, one beat, almost upright, the tail spread as a brake"""
    a, b, c, s, tw, y = beat(t / .5, 1.05)
    return P(root=(0, .06 * y, .16 * y), rootrot=(-18 + 3 * y, 0, 0), wing=wings(s, a - 2, b, c, sweep=-12, twist=tw * 1.6 + 14, fan=.8), Chest=(2 * y, 0, 0), Head=(14 - 3 * y, 0, 0), legs=(.36, .02, .62, -34, -20), tail=(-20 + 6 * y, 13), tuft=10)


def glide(t):
    """4 s: hangs on still wings, the tips feel for the wind"""
    a, b = sin(TAU * t / 4), sin(TAU * t / 2 + 1)
    return P(root=(0, 0, .05 * a), rootrot=(-62 + a, 0, 2.5 * b), wing=wings(1, 8 + 1.5 * a, 3 + 1 * b, -5 + 2 * a, fan=.7, twist=2 * b), wingL=wings(1, 8 - 1.5 * b, 3 + 1 * a, -5 - 2 * b, fan=.7, twist=-2 * b), Head=(54, 0, -2 * b), legs=TUCK, tail=(-14 + 2 * a, 8), tuft=30)


def flash_wind(t):
    """golden_flash 1.15: beats, folds its wings round itself like a cloak, trembling with light, then throws them open"""
    K = track([0, .24, .50, .98, 1.15])(t)
    a = float(K(30, -30, -50, -58, 26))
    s = float(K(1, 1, .92, .88, 1))
    g = float(K(0, .2, 1, 1, 0))
    tr = sin(TAU * 11 * t) * g
    return P(root=(0, 0, float(K(0, .30, .20, .10, .75))), rootrot=(float(K(-18, -12, -20, -30, 12)), 0, .8 * tr), wing=wings(s, a + tr, float(K(8, -10, -26, -30, 10)), float(K(4, -10, -30, -36, 14)), sweep=float(K(-6, -20, -58, -66, -12)), twist=float(K(0, 10, 10, 6, 24)), fan=float(K(.4, .4, 0, 0, 1.4))),
             Head=(float(K(14, 8, -10, -24, 22)), 0, 0), Chest=(float(K(0, 0, -6, -10, 8)), 0, 0), legs=(.34, .02, .80, -40, -20), tail=(float(K(-10, -10, 10, 18, -26)), float(K(8, 8, 0, 0, 20))), tuft=float(K(10, 0, 40, 46, -14)), lid=float(K(0, 0, .8, 1, 0)))


def flash_hit(t):
    """.8: hangs in the light with everything spread, then has to beat again"""
    K = track([0, .16, .40, .8])(t)
    h = hover((t + .02) % .5)
    k = ease((t - .30) / .35)
    p = P(root=(0, 0, float(K(.75, .95, .70, .1))), rootrot=(float(K(12, 14, 4, -12)), 0, 0), wing=wings(1, float(K(26, 30, 36, 40)), float(K(10, 14, 12, 8)), float(K(14, 18, 12, 6)), sweep=-12, twist=24, fan=1.4), Head=(float(K(22, 20, 10, 12)), 0, 0), Chest=(float(K(8, 8, 4, 0)), 0, 0), legs=(.36, .02, .62, -34, -20), tail=(-26, 20), tuft=float(K(-14, -10, 4, 10)))
    return blend(p, h, k)


def blend(p, q, k):
    o = dict(root=p['root'] * (1 - k) + q['root'] * k, feet={}, move={}, aim={}, rel={})
    for l in p['feet']:
        a, b = p['feet'][l], q['feet'][l]
        o['feet'][l] = (tuple(A(*a[0]) * (1 - k) + A(*b[0]) * k), *[x * (1 - k) + y * k for x, y in zip(a[1:4], b[1:4])])
    sl = lambda x, y: Slerp([0, 1], Ro.from_matrix([x, y]))(k).as_matrix()
    for n in p['rel']:
        o['rel'][n] = sl(p['rel'][n], q['rel'][n])
    for n in {*p, *q} - {'root', 'feet', 'move', 'aim', 'rel'}:
        o[n] = sl(p.get(n, np.eye(3)), q.get(n, np.eye(3)))
    return o


def dive_wind(t):
    """talon_dive .9: climbs on two hard beats, tips over the top, wings drawn back"""
    k = ease((t - .56) / .30)
    a, b, c, s, tw, y = beat(t / .30, 1.2)
    p = P(root=(0, 0, .5 * ease(t / .5) + .12 * y), rootrot=(4 * ease(t / .3) - 18, 0, 0), wing=wings(s, a, b, c, sweep=-10, twist=tw + 12, fan=.8), Head=(-4, 0, 0), legs=(.36, .02, .62, -34, -20), tail=(-22, 14), tuft=14)
    q = P(root=(0, -.10, .62), rootrot=(-58, 0, 0), wing=wings(.80, 34, -14, -30, sweep=52, twist=0, fan=0), Head=(34, 0, 0), legs=(.30, .10, .85, -10, -20), tail=(-14, 0), tuft=40)
    return blend(p, q, k)


def dive(t):
    """0..1 over the dive: a falling wedge, then feet first with the wings thrown back"""
    k = ease((t - .55) / .30)
    v = sin(TAU * 6 * t)
    p = P(root=(0, 0, .3 * (1 - t)), rootrot=(-74, 0, 1.2 * v), wing=wings(.74, 26 + v, -20, -34, sweep=62, fan=-.2), Head=(56, 0, 0), legs=(.28, .10, .95, -30, -20), tail=(-26, 0), tuft=48)
    q = P(root=(0, .1, .1), rootrot=(14, 0, 0), wing=wings(1, 44 + v, 12, 10, sweep=16, twist=22, fan=1), Head=(-20, 0, 0), legs=(.40, 1.25, .75, 34, 24), tail=(-30, 18), tuft=30)
    return blend(p, q, k)


def dive_end(t):
    """.7: snatches, rocks back, finds its beat again"""
    K = track([0, .10, .30, .7])(t)
    k = ease((t - .22) / .30)
    p = P(root=(0, float(K(.1, .3, .1, 0)), float(K(.1, -.35, -.2, 0))), rootrot=(float(K(14, 26, 6, -16)), 0, 0), wing=wings(1, float(K(44, 20, 40, 40)), float(K(12, -8, 10, 8)), float(K(10, -16, 10, 6)), sweep=float(K(16, -20, -10, -12)), twist=22, fan=1), Head=(float(K(-20, -30, -8, 12)), 0, 0), legs=(.36, float(K(1.25, 1.05, .4, .02)), float(K(.75, .60, .55, .62)), float(K(34, -10, -20, -34)), -20), tail=(-30, 18), tuft=24)
    return blend(p, hover(t % .5), k)


def winded(t):
    """1.0 loop: two slow heavy beats, hanging low, dizzy"""
    a, b, c, s, tw, y = beat(t * 2, .74)
    w = sin(TAU * t)
    return P(root=(.12 * w, 0, -.10 + .22 * y), rootrot=(-10 + 4 * y, 0, 7 * w), wing=wings(s, a - 10, b, c, sweep=-6, twist=tw + 10, fan=.5), Head=(-6 - 5 * y, 10 * sin(TAU * t + 1), 14 * w), legs=(.40, .06, .30, -20, -30), tail=(-14, 10), tuft=34, lid=.4)


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    p = P(root=(.06 * k, -.24 * k, .10 * k), rootrot=(12 * k, 6 * k, 9 * k), Chest=(4 * k, 0, 0), Head=(float(K(0, 14, -10, -3, 0)), 14 * k, -16 * k), wing=wings(0), tail=(-14 * k, 8 * k), tuft=30 * k, lid=k)
    p['rel'] = {}                               # added on top of whatever the wings do
    return p


def death(t):
    """1.2: the wings give, it turns over and falls loose"""
    K = track([0, .14, .40, .80, 1.2])(t)
    f = sin(TAU * 3.2 * t)
    return P(root=(0, float(K(0, -.2, -.3, -.2, 0)), float(K(0, .2, -.2, -1.0, -1.7))), rootrot=(float(K(-14, 24, 70, 102, 96)), 0, float(K(0, 10, 30, 24, 14))), wing=wings(1, float(K(20, 50, 44 + 6 * f, 34 + 5 * f, 20)), 10 + 6 * f, 16 + 8 * f, fan=.4), wingL=wings(1, float(K(20, 56, 38 - 6 * f, 40 - 5 * f, 24)), 12 - 6 * f, 12 - 8 * f, fan=.4),
             Head=(float(K(0, 20, 26, 16, 6)), 0, float(K(0, -10, -18, -26, -20))), legs=(.38, float(K(0, .2, .4, .3, .2)), float(K(.4, .3, .35, .5, .6)), -30, -20), tail=(-10, 12), tuft=30, lid=float(K(0, 1, .6, 1, 1)))


CLIPS = dict(idle=(idle, 7, True), hover=(hover, .5, True), fly=(fly, .5, True), glide=(glide, 4, True), flash_wind=(flash_wind, 1.15, False), flash_hit=(flash_hit, .8, False), dive_wind=(dive_wind, .9, False), dive=(dive, 1, False), dive_end=(dive_end, .7, False),
             winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.2, False))
STRIDE = {}


def bake(sk):
    r = rig(sk)
    return {n: r.bake(f, d, 48 if d <= .5 else 20 if d > 3 else 30, loop) for n, (f, d, loop) in CLIPS.items()}
