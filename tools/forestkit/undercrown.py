"""Leaves under the crowns (2026-12-23). From the ground the dark core of every leaf clump lay bare. This hangs a layer of
blades on the underside of those cores, tips outwards, in the same atlas cells. The trees themselves stay as they are.
Run: /tmp/bl/v/bin/python undercrown.py  ->  kit/<tree>_U.blend and one FBX for all"""
import sys; sys.path.insert(0,'/tmp/bl')
from kit import *
import species, os
from mathutils.bvhtree import BVHTree
KIT='/tmp/bl/kit/'; KINDS=['AncientTree','BroadA','BroadB','WillowA','WillowB','CrookedA','CrookedB','Slim','Twin','Stilt','WillowGrand','Oak','Ash','Hawthorn','Rowan','Yew','Cedar','Hazel']
WIDE={'broad','ancient','oak','hazel','under','moss','ivy'}
def cores(n):
    """the closed volumes: connected faces whose corners all share one UV"""
    T.fresh(); bpy.ops.import_scene.gltf(filepath=f'{KIT}{n}.glb'); o=[o for o in bpy.data.objects if o.type=='MESH' and 'Leaves' in o.name][0]; me=o.data; me.calc_loop_triangles()
    M=np.array(o.matrix_world); V=np.array([v.co for v in me.vertices])@M[:3,:3].T+M[:3,3]; uv=np.array([l.uv for l in me.uv_layers[0].data]); F=[];U=[]
    for t in me.loop_triangles:
        q=uv[list(t.loops)]
        if np.ptp(q,axis=0).max()<1e-5: F.append(tuple(t.vertices)); U.append(q[0])
    key={}; ids=[key.setdefault(tuple(np.round(v,3)),len(key)) for v in V]; par=list(range(len(key)))
    def find(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for f in F: a,b,c=(find(ids[i]) for i in f); par[b]=a; par[find(c)]=a
    g={}
    for f,u in zip(F,U): g.setdefault(find(ids[f[0]]),([],u))[0].append(f)
    out=[]
    for f,u in g.values():
        if len(f)<60: continue
        r=int((1-u[1])*ROWS); c=int(u[0]*COLS); cell=next((k for k,(a,b,m) in CELL.items() if a==r and b==c-c%4 and m==4),'broad'); out.append((np.array(f),cell))
    return V,out
def run(n):
    V,C=cores(n); allF=np.concatenate([f for f,_ in C]); bvh=BVHTree.FromPolygons([tuple(v) for v in V],[tuple(map(int,f)) for f in allF]); k=Kit(hash(n)%997); rng=np.random.default_rng(len(n)*31+7); T0=0
    for f,cell in C:
        P=V[f]; ctr=P.reshape(-1,3).mean(0); half=np.ptp(P.reshape(-1,3),axis=0)/2; R=half[:2].mean(); L=float(np.clip(R*.55,1.5,4.6)); m=int(np.clip(R*R*3.14/(L*L*.17),16,64))
        for i in range(m):
            a=i*2.39996+rng.normal(0,.2); r=math.sqrt((i+.5)/m)*1.0; o=np.array([math.cos(a),math.sin(a),0.]); q=ctr+np.array([o[0]*half[0]*r*.97,o[1]*half[1]*r*.97,-half[2]*3]); h=bvh.ray_cast(Vector(q),Vector((0,0,1)))
            if h[0] is None: continue
            p=np.array(h[0]); nm=np.array(h[1]); nm=nm if nm[2]<0 else -nm
            if p[2]>ctr[2]+half[2]*.3: continue
            t=o*(.55+.5*r)+rng.normal(0,.38,3)+np.array([0,0,-.30-.35*rng.random()]); sz=L*rng.uniform(.8,1.25); tone=int(np.clip(1.75+.7*r+rng.normal(0,.6),0,3)); nn=nm+rng.normal(0,.25,3)
            if np.dot(np.cross(np.cross(t,nn),t),nm)>0: nn=-nn        # front side down
            k.slim(p+nm*.25-t/np.linalg.norm(t)*sz*.45,t,nn,sz,cell,tone,nm*.6+o*.5,w=.40 if cell in WIDE else .27)
    o=k.build(n+'_U',bpy.data.images.load(KIT+'KitAtlas2.png')); o.name=n+'_U'; print(n,'cores',len(C),'tris',len(k.F),flush=True); bpy.data.libraries.write(f'{KIT}{n}_U.blend',{o})
if __name__=='__main__':
    for n in (sys.argv[1:] or KINDS): run(n)
    if not sys.argv[1:]:
        T.fresh(); obs=[]
        for n in KINDS:
            with bpy.data.libraries.load(f'{KIT}{n}_U.blend') as (a,b): b.objects=a.objects
            for o in b.objects: bpy.context.collection.objects.link(o); o.data.materials.clear(); o.select_set(True); obs.append((o.name,round(o.dimensions.z,3)))
        D='/mnt/project-files/MysticalTreeReworked/ForestKit/pass5/'; bpy.ops.export_scene.fbx(filepath=D+'KitUnder.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y'); print(obs,os.path.getsize(D+'KitUnder.fbx'))
