"""Leaves after dan's material board (2026-12-23): forest green, sage and olive, varied from clump to clump, never leaf by
leaf at random; every leaf two flat planes with a quiet midrib. Only the texture, the UV cell and the corner colours
change, the leaves stay where they are.
 leafboard.py atlas            pass6/LeafAtlas2.png -> pass7/LeafAtlas3.png
 leafboard.py uv [names]       kit/<n>.blend, <n>_U.blend -> <n>_L3.blend (objects <n>_L and <n>_U)
 leafboard.py pack             -> pass7/KitLeaves.fbx"""
import sys; sys.path.insert(0,'/tmp/bl')
import numpy as np, os
KIT='/tmp/bl/kit/'; P='/mnt/project-files/MysticalTreeReworked/ForestKit/'; S=256
# (row, first column) of a family of four tones, shadow to light, sRGB
RAMP={(0,0):((29,45,37),(47,71,48),(70,98,58),(103,131,76)),   # broad: forest
 (0,4):((32,46,30),(53,73,42),(80,103,54),(116,138,74)),        # ancient: warm forest
 (1,0):((43,54,40),(70,86,58),(103,120,77),(147,160,108)),      # willow: sage-olive
 (1,4):((38,46,27),(62,74,37),(92,106,50),(130,142,72)),        # moss
 (2,0):((28,46,42),(46,70,58),(68,96,72),(100,127,91)),         # cool forest
 (2,4):((30,46,30),(49,71,41),(73,98,51),(106,130,68)),         # ivy
 (5,4):((40,48,28),(67,78,39),(100,112,53),(141,150,78)),       # oak: olive
 (6,0):((31,48,32),(52,76,43),(79,106,56),(115,140,76)),        # fresh forest
 (6,4):((25,41,40),(40,62,55),(60,86,71),(90,115,91)),          # yew, cedar: deep cool
 (7,0):((36,50,47),(57,78,67),(84,107,86),(121,141,112)),       # sage
 (7,4):((44,52,29),(74,84,40),(109,120,56),(150,158,84))}       # light olive
ALT={(0,0):((7,0),(0,4)),(0,4):((0,0),(5,4)),(1,0):((7,0),(7,4)),(1,4):((2,4),(5,4)),(2,0):((7,0),(0,0)),(2,4):((1,4),(0,0)),(5,4):((0,4),(7,0)),(6,0):((5,4),(7,0)),(6,4):((2,0),(7,0)),(7,0):((2,0),(0,0)),(7,4):((6,0),(1,0))}
def atlas():
    import cv2
    a=cv2.imread(P+'pass6/LeafAtlas2.png')[...,::-1].astype(float); y,x=np.mgrid[0:S,0:S]; u=((x+.5)/S-.5)/.8; v=((1-(y+.5)/S)-.08)/.84; au=np.abs(u); rng=np.random.default_rng(3)
    side=np.where(u<0,1.075,.90)                                         # the fold: one lit plane, one shaded
    sec=np.floor((v-au*.62)/.27).astype(int); fac=1+np.where(sec%2==0,.030,-.030)*np.where(u<0,1,-1)   # flat cuts along the side veins
    d=np.abs(((v-au*.62)/.27)%1-0); vein=np.exp(-(np.minimum(d,1-d)*.27*S*.8/2.0)**2)*.055*np.clip(1.2-au*2,0,1)
    mid=np.exp(-(u*.8*S/3.0)**2)*.15; grad=.90+.20*np.clip(v,0,1); im=side*fac*grad*(1+vein+mid)
    for (r,c),R in RAMP.items():
        # greener than the board: the game's day light is pink
        for k,col in enumerate(R): col=(np.mean(col)+(np.array(col)-np.mean(col))*1.0)*(.92,1.03,.88); a[r*S:(r+1)*S,(c+k)*S:(c+k+1)*S]=np.array(col)*im[...,None]
    pet=np.array((226,208,201.)); a[5*S:6*S,2*S:3*S]=pet*(side*.5+.5)[...,None]*(.86+.14*np.clip(v,0,1))[...,None]           # hawthorn blossom
    os.makedirs(P+'pass7',exist_ok=True); cv2.imwrite(P+'pass7/LeafAtlas3.png',np.clip(a,0,255).round().astype(np.uint8)[...,::-1])
def uv(n):
    import undercrown as U, trees as T, bpy
    V,C=U.cores(n); ctr=np.array([V[f].reshape(-1,3).mean(0) for f,_ in C]); half=np.array([np.ptp(V[f].reshape(-1,3),axis=0)/2 for f,_ in C]); r=np.random.default_rng(sum(map(ord,n))); T.fresh(); out=set()
    pick=r.permutation(np.resize([0,0,1,0,2],len(ctr))); lum=r.uniform(.88,1.0,len(ctr)); willow=n.startswith('Willow')
    for f,tag in ((n,'_L'),(n+'_U','_U')):
        with bpy.data.libraries.load(f'{KIT}{f}.blend') as (a,b): b.objects=[o for o in a.objects if o.endswith('_Leaves') or o.endswith('_U')]
        o=b.objects[0]; bpy.context.collection.objects.link(o); me=o.data; nl=len(me.loops); q=np.empty(nl*2); me.uv_layers[0].data.foreach_get('uv',q); q=q.reshape(-1,2)
        co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); M=np.array(o.matrix_world); co=co.reshape(-1,3)@M[:3,:3].T+M[:3,3]; lv=np.empty(nl,int); me.loops.foreach_get('vertex_index',lv); lp=np.repeat(np.arange(len(me.polygons)),[len(p.loop_indices) for p in me.polygons])
        cen=np.stack([np.bincount(lp,co[lv][:,k])/np.bincount(lp) for k in range(3)],1); w=np.array([1,1,.12 if willow else 1.]); near=np.concatenate([np.linalg.norm((cen[i:i+2000,None]-ctr[None])/half[None]*w,axis=2).argmin(1) for i in range(0,len(cen),2000)])
        m=np.stack([np.bincount(lp,q[:,k])/np.bincount(lp) for k in (0,1)],1); col=np.floor(m[:,0]*8).astype(int); row=7-np.floor(m[:,1]*8).astype(int); dx=np.zeros(len(m)); dy=np.zeros(len(m)); leaf=np.zeros(len(m),bool)
        for i in range(len(m)):
            k=(int(row[i]),int(col[i]-col[i]%4))
            if k in ALT: leaf[i]=True; t=(k,*ALT[k])[pick[near[i]]]; dx[i],dy[i]=(t[1]-k[1])/8,-(t[0]-k[0])/8
        q[:,0]+=dx[lp]; q[:,1]+=dy[lp]; me.uv_layers[0].data.foreach_set('uv',q.ravel())
        h=np.clip((cen[:,2]-ctr[near][:,2])/half[near][:,2],-1,1) if not willow else np.zeros(len(cen)); g=lum[near]*np.where(leaf,.88+.12*h,1.); g=np.where(leaf,g*(.90 if tag=='_U' else 1),1.); g=np.clip(g,0,1)**2.2
        lc=np.ones((nl,4)); lc[:,:3]=g[lp][:,None]
        for c in list(me.color_attributes): me.color_attributes.remove(c)
        at=me.color_attributes.new('Col','BYTE_COLOR','CORNER'); at.data.foreach_set('color',lc.ravel()); me.color_attributes.active_color=at; o.name=n+tag; out.add(o)
    bpy.data.libraries.write(f'{KIT}{n}_L3.blend',out); print(n,'clumps',len(ctr),np.bincount(pick),'leaf faces',int(leaf.sum()),flush=True)
def pack():
    import undercrown as U, trees as T, bpy
    T.fresh()
    for n in U.KINDS:
        with bpy.data.libraries.load(f'{KIT}{n}_L3.blend') as (a,b): b.objects=a.objects
        for o in b.objects: bpy.context.collection.objects.link(o); o.data.materials.clear(); o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=P+'pass7/KitLeaves.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',colors_type='SRGB',prioritize_active_color=True,add_leaf_bones=False,axis_forward='-Z',axis_up='Y'); print(len(bpy.data.objects),os.path.getsize(P+'pass7/KitLeaves.fbx'))
if __name__=='__main__':
    if sys.argv[1]=='atlas': atlas()
    elif sys.argv[1]=='pack': pack()
    else:
        import undercrown as U
        for n in sys.argv[2:] or U.KINDS: uv(n)
