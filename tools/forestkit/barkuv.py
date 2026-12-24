"""Lays the tiled bark (barktile.py) along the grain of every trunk, limb and root (dan 2026-12-23: the old bark, one
picture stretched over a whole tree, looked "like a game from 2004"). Geometry stays exactly the same; each trunk gets
 - new UVs: v runs along the limb, u round it, a whole number of tiles, so the bark gets finer on thin limbs like real bark
 - corner colours, flat per facet, after dan's material board (2026-12-23): the bark colour of the species (BOARD), lighter
   exposed roots, dark crevices, irregular moss on damp tops near the ground. Moss never covers a tree evenly.
barkuv.py [names]  kit/<n>.blend -> kit/<n>_T.blend;  barkuv.py pack -> pass6/KitTrunks.fbx"""
import sys; sys.path.insert(0,'/tmp/bl')
import kit, kit3, species, treelib as T0, trees as T, bpy, numpy as np, math, os
KIT='/tmp/bl/kit/'; D='/mnt/project-files/MysticalTreeReworked/ForestKit/pass6/'; TILE=0.543; WIDTH=12.   # mean of the tile, studs per tile on a thick trunk
# mean colour of each bark swatch on the board (sRGB); the kinds without a swatch take a neighbour's. Last: how mossy
BOARD=dict(WillowGrand=(108,75,71,.8),Oak=(96,62,52,.7),Ash=(110,80,72,.45),Hawthorn=(113,77,66,.5),Rowan=(110,70,57,.35),Yew=(82,55,51,.6),Cedar=(103,66,57,.45),
 Hazel=(135,91,70,.4),CrookedA=(106,72,65,.6),CrookedB=(104,68,58,.55),Twin=(127,84,66,.45),Stilt=(107,74,59,.9),Slim=(149,100,74,.2),AncientTree=(99,66,56,.9),
 BroadA=(100,66,55,.6),BroadB=(112,76,62,.5),WillowA=(112,79,71,.7),WillowB=(102,70,64,.7),ArchC=(100,69,59,1.),RootArchA=(98,66,56,1.),RootArchB=(106,73,62,1.),
 LogA=(98,70,58,1.1),LogB=(106,74,62,1.1),Snag=(116,88,76,.6),Stump=(104,72,60,1.),Tangle=(100,66,58,.9))
MOSS=np.array([(58,71,44),(74,91,52),(93,109,60)])/255
DAY=np.array([.965,1.035,1.0])                                               # the game's day light is pink: less red, so that bark looks brown there
def noise(P,s,seed):
    r=np.random.default_rng(seed); K=r.normal(0,1/s,(24,3)); return np.cos(P@K.T*2*math.pi+r.uniform(0,6.28,24)).sum(1)/math.sqrt(12)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def paint(n,V,F):
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    r=np.random.default_rng(sum(map(ord,n))); bv=BVHTree.FromPolygons([tuple(v) for v in V],[tuple(int(i) for i in f) for f in F]); C=V[F].mean(1)
    N=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N/=np.linalg.norm(N,axis=1)[:,None]+1e-9; H=np.ptp(V[:,2]); z=C[:,2]-V[:,2].min(); D=r.normal(size=(14,3)); D/=np.linalg.norm(D,axis=1)[:,None]
    R=.06*H; hit=np.zeros(len(F))
    for k in range(len(F)):
        o=Vector(C[k]+N[k]*.02*H/10)
        for d in D:
            e=d+N[k]*1.05; h=bv.ray_cast(o,Vector(e/np.linalg.norm(e)),R)
            if h[3] is not None: hit[k]+=1-h[3]/R
    ao=hit/len(D); low=1-smooth(.05*H,.20*H,z); lying=n.startswith('Log') or n in('Stump','Tangle','RootArchA','RootArchB','ArchC')
    axis=np.median(C[z>.15*H][:,:2],0) if (z>.15*H).any() else C[:,:2].mean(0); far=np.linalg.norm(C[:,:2]-axis,axis=1); rad=np.percentile(far[(z>.15*H)&(z<.3*H)],60) if ((z>.15*H)&(z<.3*H)).any() else np.median(far)
    root=low*smooth(rad*.9,rad*1.7,far) if not lying else np.zeros(len(F))
    *b,m=BOARD[n]; b=np.array(b)*.86+np.mean(b)*.14; c=np.tile(b*DAY/255,(len(F),1))
    warm=noise(C,.30*H,1+len(n)); c*=1+.07*np.clip(warm,-1.5,1.5)[:,None]*np.array([1.,.55,.35])                       # auburn against brown, in broad patches
    c*=(1+r.normal(0,.028,len(F)))[:,None]                                                                             # each facet a touch its own
    c*=(1+.17*root*smooth(-.1,.6,N[:,2]))[:,None]                                                                      # exposed roots are lighter on top
    c*=(1-.62*smooth(.10,.55,ao))[:,None]*np.where(N[:,2]<-.3,.86,1.)[:,None]; c[:,2]*=1+.10*smooth(.10,.55,ao)          # crevices
    wet=.75*smooth(-.05,.7,N[:,2])+.50*smooth(.05,.35,ao)+.85*(low if not lying else .75)+.62*noise(C,.10*H,7)+.30*noise(C,.035*H,9)-.35*(1-smooth(.0,1.,low))*(0 if lying else 1)
    for _ in range(3): a=np.zeros(len(V)); m_=np.zeros(len(V)); np.add.at(a,F.ravel(),np.repeat(wet,3)); np.add.at(m_,F.ravel(),1); wet=.35*wet+.65*(a/np.maximum(m_,1))[F].mean(1)
    cut=np.quantile(wet,1-.24*m); k=smooth(cut-.18,cut+.22,wet)*np.where(N[:,2]<-.35,0,1)
    t=np.clip(.5+.45*noise(C,.05*H,11)+r.normal(0,.06,len(F)),0,1)*2; g=np.where(t[:,None]<1,MOSS[0]+(MOSS[1]-MOSS[0])*t[:,None],MOSS[1]+(MOSS[2]-MOSS[1])*(t[:,None]-1)); g=g*(1-.45*smooth(.15,.6,ao))[:,None]
    print('  moss',round(float((k>.5).mean()),3),'root',round(float((root>.5).mean()),3),'ao',np.round(np.percentile(ao,[50,95]),2)); return c*(1-.9*k[:,None])+g*.9*k[:,None]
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
    vc=paint(n,V,F); col=np.clip(vc/TILE,0,1); lin=np.where(col<=.04045,col/12.92,((col+.055)/1.055)**2.4)
    lay=me.uv_layers[0]; out=np.empty((len(me.loops),2)); lc=np.ones((len(me.loops),4))
    for c in range(3): out[Lp+c]=uv[:,c]; lc[Lp+c,:3]=lin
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
