"""python build.py foxcat  ->  WORK/<name>.json (mesh, weights, skeleton, clips) + <name>.png (texture)"""
import importlib, json, os, sys, time
from ckit import *

name = sys.argv[1]
size = int(os.environ.get('TEX', 1024))
W = os.environ.get('CRITTERWORK', '/tmp/critter')
os.makedirs(W, exist_ok=True)
C = importlib.import_module(name)
sk = C.skeleton()
V, F, T, WT, BI, U, I = C.B.join({b[0]: (b[2], b[3]) for b in sk})
print(name, 'tris', len(F), 'verts', len(V), 'bones', len(sk), 'size', np.round(np.ptp(V, axis=0), 2), 'low', V[:, 2].min().round(3))
if '--geo' not in sys.argv:
    uv = unwrap(V, F, U, size)
    lid = T == C.LID
    occ = occlusion(V, F, reach=getattr(C, 'REACH', 1.6), skip=lid)
    occ[lid] = 1
    paint(V, F, T, uv, occ, C.colour, f'{W}/{name}.png', size)
    np.savez(f'{W}/{name}_uv.npz', uv=uv)
else:
    uv = np.load(f'{W}/{name}_uv.npz')['uv']
GLOW = getattr(C, 'GLOW', -1)
out = dict(name=name, glow=np.where(T == GLOW)[0].tolist(), glowColor=getattr(C, 'GLOWC', '#c58bff'), v=np.round(V, 4).tolist(), f=F.tolist(), uv=np.round(uv, 5).tolist(), w=np.round(WT, 4).tolist(), b=BI.tolist(),
           bones=[dict(n=b[0], p=b[1], h=np.round(b[2], 4).tolist()) for b in sk], clips={})
try:
    out['clips'] = importlib.import_module(name + '_clips').bake(sk)
except ModuleNotFoundError as e:
    print('no clips yet:', e)
json.dump(out, open(f'{W}/{name}.json', 'w'), separators=(',', ':'))
print('json', os.path.getsize(f'{W}/{name}.json') // 1024, 'KB')
