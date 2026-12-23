"""python smooth.py foxcat [clip]: fastest turn of each joint per baked frame, and the worst change of that turn (a skip shows as a spike)"""
import json, os, sys
import numpy as np
from scipy.spatial.transform import Rotation as Ro
d = json.load(open(os.environ.get('CRITTERWORK', '/tmp/critter') + f'/{sys.argv[1]}.json'))['clips']
for c in sys.argv[2:] or [k for k in d if d[k]['loop']]:
    out = []
    for b, q in d[c]['q'].items():
        R = Ro.from_quat(np.array(q).reshape(-1, 4))
        w = (R[1:] * R[:-1].inv()).as_rotvec(degrees=True) * d[c]['fps']
        a = np.linalg.norm(np.diff(np.vstack([w, w[:1]]), axis=0), axis=1)
        out.append((round(float(a.max())), b, int(a.argmax()), round(float(np.linalg.norm(w, axis=1).max()))))
    print(c, 'jump deg/s, bone, frame, top speed:', sorted(out, reverse=True)[:6])
