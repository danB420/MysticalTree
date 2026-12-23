"""Lays the tiled bark (barktile.py) along the grain of every trunk, limb and root (dan 2026-12-23: the old bark, one
picture stretched over a whole tree, looked "like a game from 2004"). Geometry stays exactly the same; each trunk gets
 - new UVs: v runs along the limb, u round it, a whole number of tiles, so the bark gets finer on thin limbs like real bark
 - corner colours: the tree's own bark colour, moss and shade, taken from its painted texture
barkuv.py [names]  kit/<n>.blend -> kit/<n>_T.blend;  barkuv.py pack -> pass6/KitTrunks.fbx"""
import sys; sys.path.insert(0,'/tmp/bl')
import kit, kit3, species, treelib as T0, trees as T, bpy, numpy as np, math, os
from PIL import Image
KIT='/tmp/bl/kit/'; D='/mnt/project-files/MysticalTreeReworked/ForestKit/pass6/'; TILE=0.543; WIDTH=12.   # mean of the tile, studs per tile on a thick trunk
class Got(Exception): pass
def strands(n):
    def catch(name,S,*a,**k): raise Got(S)
    for m in (kit,kit3,species): m.build_trunk=catch
    T.fresh()
    try: species.BUILD[n](None)
    except Got as g: return [np.asarray(s,float) for s in g.args[0]]
def run(n):
    S=strands(n); T.fresh()
    with bpy.data.libraries.load(f'{KIT}{n}.blend') as (a,b): b.objects=[o for o in a.objects if o.endswith('_Trunk')]
    o=b.objects[0]; bpy.context.collection.objects.link(o); me=o.data; V=T0.coords(me); nf=len(me.polygons); F=np.array([p.vertices[:] for p in me.polygons]); Lp=np.array([p.loop_start for p in me.polygons])
    uv0=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv0); uv0=uv0.reshape(-1,2)
    P=np.vstack(S); sid=np.concatenate([np.full(len(s),i) for i,s in enumerate(S)]); fr=[T0.frames(s) for s in S]; Tn,N,B=[np.vstack([f[k] for f in fr]) for k in range(3)]
    reps=[]; vv=[]
    for s in S:
        r=s[:,3]; k=max(1,round(2*math.pi*np.percentile(r,70)/WIDTH)); reps.append(k)
        dl=np.r_[0,np.linalg.norm(np.diff(s[:,:3],axis=0),axis=1)]; rr=np.maximum(r,.35); vv.append(np.cumsum(dl*k/(2*math.pi*rr))+.37*len(vv))
    vv=np.concatenate(vv); reps=np.array(reps)
    C=V[F].mean(1); fid=np.empty(nf,int); fit=np.empty(nf)
    for a in range(0,nf,2000):
        d=np.linalg.norm(C[a:a+2000,None]-P[None,:,:3],axis=2)-P[None,:,3]; k=d.argmin(1); fid[a:a+2000]=sid[k]; fit[a:a+2000]=d[np.arange(len(k)),k]
    uv=np.zeros((nf,3,2)); off=np.cumsum([0]+[len(s) for s in S])
    for i,s in enumerate(S):
        w=np.nonzero(fid==i)[0]
        if not len(w): continue
        q=V[F[w]].reshape(-1,3); A=s[:,:3]; j=np.concatenate([np.linalg.norm(q[a:a+3000,None]-A[None],axis=2).argmin(1) for a in range(0,len(q),3000)])
        g=off[i]+j; rel=q-A[j]; al=(rel*Tn[g]).sum(1); step=vv[off[i]:off[i+1]]; slope=np.gradient(step)/np.maximum(np.linalg.norm(np.gradient(A,axis=0),axis=1),1e-6)
        ang=np.arctan2((rel*B[g]).sum(1),(rel*N[g]).sum(1))/(2*math.pi); u=ang.reshape(-1,3); u=u-np.round(u-u[:,:1])
        uv[w]=np.dstack([u*reps[i],(step[j]+np.clip(al,-3,3)*slope[j]).reshape(-1,3)])
    im=Image.open(f'{KIT}bark2/{n}_Bark.png').convert('RGB'); soft=np.asarray(im.resize((256,256),Image.BOX)).astype(float)/255; h=256
    mean=[]                                                             # mean painted colour of each face, then of each corner
    for f in range(nf):
        q=uv0[Lp[f]:Lp[f]+3]; bc=np.array([[.6,.2,.2],[.2,.6,.2],[.2,.2,.6],[.34,.33,.33]])@q; px=np.clip((bc[:,0]*h).astype(int),0,h-1); py=np.clip(((1-bc[:,1])*h).astype(int),0,h-1); mean.append(soft[py,px].mean(0))
    mean=np.array(mean); acc=np.zeros((len(V),3)); cnt=np.zeros(len(V)); np.add.at(acc,F.ravel(),np.repeat(mean,3,0)); np.add.at(cnt,F.ravel(),1); vc=acc/cnt[:,None]
    col=np.clip(vc/TILE,0,1); lin=np.where(col<=.04045,col/12.92,((col+.055)/1.055)**2.4)
    lay=me.uv_layers[0]; out=np.empty((len(me.loops),2)); lc=np.ones((len(me.loops),4))
    for c in range(3): out[Lp+c]=uv[:,c]; lc[Lp+c,:3]=lin[F[:,c]]
    lay.data.foreach_set('uv',out.ravel()); at=me.color_attributes.new('Col','BYTE_COLOR','CORNER'); at.data.foreach_set('color',lc.ravel()); me.color_attributes.active_color=at
    o.name=n+'_T'; print(n,'strands',len(S),'fit',np.round(np.percentile(np.abs(fit),[50,95]),2),'col',np.round(vc.mean(0),2),'over',round(float((vc/TILE>1).mean()),3),flush=True); bpy.data.libraries.write(f'{KIT}{n}_T.blend',{o})
KINDS=[f[:-9] for f in sorted(os.listdir(KIT+'bark2'))]
if __name__=='__main__':
    if sys.argv[1:2]==['pack']:
        T.fresh(); obs=[]
        for n in sys.argv[2:] or KINDS:
            with bpy.data.libraries.load(f'{KIT}{n}_T.blend') as (a,b): b.objects=a.objects
            for o in b.objects: bpy.context.collection.objects.link(o); o.data.materials.clear(); o.select_set(True); obs.append((o.name,round(o.dimensions.z,3)))
        bpy.ops.export_scene.fbx(filepath=D+'KitTrunks.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',colors_type='SRGB',prioritize_active_color=True,add_leaf_bones=False,axis_forward='-Z',axis_up='Y'); print(obs,os.path.getsize(D+'KitTrunks.fbx'))
    else:
        for n in sys.argv[1:] or KINDS: run(n)
