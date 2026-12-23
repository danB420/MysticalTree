"""python check.py foxcat: do planted feet stay planted (slide in studs) and does anything dip under the ground?"""
import importlib, sys
import numpy as np
from rig import *
n = sys.argv[1]
M, C = importlib.import_module(n), importlib.import_module(n + '_clips')
sk = M.skeleton()
r = C.rig(sk)
for g in getattr(C, "STRIDE", {}):
    miss = []
    for t in np.linspace(0, 1, 40, False):
        p = C.CLIPS[g][0](t)
        R, P = r.solve(p)
        for l, f in p['feet'].items():
            miss.append((np.linalg.norm(P[r.legs[l][3]] - A(*f[0])), l, round(t, 2), f[0][2] < C.TZ + .02))
    st = [m for m in miss if m[3]]
    print(g, 'worst planted miss', max(st)[:3], 'worst swing miss', max(miss)[:3])
V, F, T, W, B, U, I = M.B.join({b[0]: (b[2], b[3]) for b in sk})
import json, os
clips = json.load(open(os.environ.get('CRITTERWORK', '/tmp/critter') + f'/{n}.json'))['clips']
from scipy.spatial.transform import Rotation
nm = [b[0] for b in sk]
for c, d in clips.items():
    lo = []
    for i in range(0, d['n'], max(1, d['n'] // 24)):
        R, P = {}, {}
        for b, p, h, _ in sk:
            q = Rotation.from_quat(d['q'][b][i * 4:i * 4 + 4]).as_matrix() if b in d['q'] else np.eye(3)
            m = np.array(d['p'][b][i * 3:i * 3 + 3]) if b in d['p'] else 0
            if p is None:
                R[b], P[b] = q, h + m
            else:
                R[b], P[b] = R[p] @ q, P[p] + R[p] @ (h - dict((x[0], x[2]) for x in sk)[p] + m)
        H = np.array([b[2] for b in sk]); RR = np.array([R[k] for k in nm]); PP = np.array([P[k] for k in nm])
        X = sum(W[:, k:k + 1] * (np.einsum('nij,nj->ni', RR[B[:, k]], V - H[B[:, k]]) + PP[B[:, k]]) for k in range(4))
        lo.append((X[:, 2].min(), M.B.parts[I[(F == X[:, 2].argmin()).any(1).argmax()]]['name'], i))
    print(c, 'lowest point', min(lo))
