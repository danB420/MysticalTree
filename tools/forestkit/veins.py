"""Life veins for the kit trees: thin channels that climb from the root tips along the bark.
Writes <tree>_Vein.png (emissive mask) and <tree>_Bark.png (bark with the channels faintly tinted). veins.py <tree>..."""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T
from mathutils.bvhtree import BVHTree
KIT='/tmp/bl/kit/'; OUT='/tmp/bl/veins/'; import os; os.makedirs(OUT,exist_ok=True)
def run(n):
    from PIL import Image, ImageFilter
    T.fresh()
    with bpy.data.libraries.load(KIT+n+'.blend') as (a,b): b.objects=[o for o in a.objects if not o.endswith('_Leaves')]
    o=[o for o in b.objects if o and o.type=='MESH'][0]; me=o.data; me.calc_loop_triangles()
    V=coords(me); Tr=np.array([t.vertices[:] for t in me.loop_triangles]); TL=np.array([t.loops[:] for t in me.loop_triangles])
    uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
    bvh=BVHTree.FromPolygons([tuple(v) for v in V],[tuple(int(i) for i in t) for t in Tr]); rng=np.random.default_rng(sum(map(ord,n))); H=V[:,2].max(); arch='Arch' in n
    R=np.percentile(np.hypot(V[:,0],V[:,1])[V[:,2]<H*.06],85) if not arch else 0; pts=[]
    grid={}; key=lambda q:tuple(np.floor(q/.9).astype(int)); ids=[0]
    def walk(p,d,steps,w,depth):
        """one channel; it ends where it runs into an older one, so the net stays open"""
        ids[0]+=1; me_=ids[0]; f=rng.uniform(.035,.075); ph=rng.random()*9; amp=rng.uniform(.10,.20); drift=rng.normal(0,.05)
        for i in range(steps):
            loc,nm,_,_=bvh.find_nearest(Vector(p)); q=np.array(loc); nm=np.array(nm)
            if i and np.linalg.norm(q-p)>1.2: break
            k=key(q); near=[r for x in (-1,0,1) for y in (-1,0,1) for z in (-1,0,1) for r in grid.get((k[0]+x,k[1]+y,k[2]+z),())]
            hit=i>70 and any(r[3]!=me_ and np.linalg.norm(q-r[:3])<.35 for r in near); t=1-i/steps; pts.append((*q,w*(.45+.55*t),.30+.70*t)); grid.setdefault(k,[]).append((*q,me_))
            if hit: break
            up=np.array([0,0,1.]) if not arch else np.array([1.,0,.0])
            side=np.cross(nm,up); side/=np.linalg.norm(side)+1e-6
            d=d*.90+up*.10+side*(amp*math.sin(i*f+ph)+.5*amp*math.sin(i*f*2.7+ph*2)+drift*.3)*.45; d-=nm*d.dot(nm); d/=np.linalg.norm(d)+1e-6; p=q+d*.14
            if depth<2 and i>20 and rng.random()<(.011 if depth==0 else .006): walk(p.copy(),d+side*rng.choice([-1,1])*.8,int(steps*rng.uniform(.18,.45)),w*.62,depth+1)
    if arch:
        L=V[:,0].max()-V[:,0].min()
        for i in range(5): a=i*1.257+rng.uniform(-.3,.3); walk(np.array([V[:,0].min()+5,math.cos(a)*6,3+math.sin(a)*5]),np.array([1.,0,.8]),int(L*1.3/.14*rng.uniform(.4,1.0)),.17,0)
    else:
        m={'AncientTree':12}.get(n,8)
        for i in range(m): a=2*math.pi*(i+rng.uniform(-.3,.3))/m; walk(np.array([math.cos(a)*R,math.sin(a)*R,.6]),np.array([-math.cos(a),-math.sin(a),.5]),int(H/.14*rng.uniform(.55,1.15)),.20 if n=='AncientTree' else .17,0)
    P=np.array(pts); kd=KDTree(len(P)); [kd.insert(Vector(p[:3]),i) for i,p in enumerate(P)]; kd.balance()
    S=1024; mask=np.zeros((S,S)); pos=np.full((S,S,3),np.nan)
    for t,l in zip(Tr,TL):           # position of every texel
        q=uv[l]*S-.5; lo=np.maximum(np.floor(q.min(0)).astype(int)-1,0); hi=np.minimum(np.ceil(q.max(0)).astype(int)+2,S); x,y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1]))
        A,Bb,C=q; de=(Bb[1]-C[1])*(A[0]-C[0])+(C[0]-Bb[0])*(A[1]-C[1])
        if abs(de)<1e-9: continue
        a=((Bb[1]-C[1])*(x-C[0])+(C[0]-Bb[0])*(y-C[1]))/de; b=((C[1]-A[1])*(x-C[0])+(A[0]-C[0])*(y-C[1]))/de; c=1-a-b; ins=(a>-.08)&(b>-.08)&(c>-.08)
        pos[y[ins],x[ins]]=(a[...,None]*V[t[0]]+b[...,None]*V[t[1]]+c[...,None]*V[t[2]])[ins]
    ys,xs=np.where(~np.isnan(pos[...,0]))
    for yy,xx in zip(ys,xs):
        co,i,d=kd.find(Vector(pos[yy,xx]))
        if d<1.3: w,s=P[i,3],P[i,4]; mask[yy,xx]=s*(math.exp(-(d/w)**2)+.24*math.exp(-(d/(w*3.2))**2))
    bark=np.asarray(Image.open(f'{KIT}{n}_Trunk_Color.png').convert('RGB')).astype(float)/255; mask=np.clip(mask[::-1],0,1)
    lum=bark.mean(2); mask*=np.clip(.75+.9*(lum-lum[mask>.05].mean()),.55,1.1); mask=np.clip(mask,0,1)
    core=np.clip((mask-.25)/.6,0,1)[...,None]; col=bark*(1-core*.75)+np.array(hexc('8fd6d2'))*core*.75          # channels read as pale sap by day
    Image.fromarray((np.clip(col,0,1)*255).astype('uint8')).save(f'{OUT}{n}_Bark.png'); Image.fromarray((mask*255).astype('uint8')).save(f'{OUT}{n}_Vein.png')
    print('VEIN',n,'points',len(P),'texel cover',round((mask>.3).mean()/max((~np.isnan(pos[...,0])).mean(),.01)*100,2),'%',flush=True)
def shot(names):
    T.fresh(); sc=bpy.context.scene
    for k,n in enumerate(names):
        with bpy.data.libraries.load(KIT+n+'.blend') as (a,b): b.objects=[o for o in a.objects if not o.endswith('_Leaves')]
        o=[o for o in b.objects if o][0]; sc.collection.objects.link(o); o.location=(k*62,0,0); o.data.materials.clear(); m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{OUT}{n}_Bark.png'); g=nt.nodes.new('ShaderNodeTexImage'); g.image=bpy.data.images.load(f'{OUT}{n}_Vein.png'); g.image.colorspace_settings.name='Non-Color'; mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[1].default_value=(.25,.75,1,1)
        nt.links.new(g.outputs[0],mx.inputs[2]); nt.links.new(t.outputs[0],bs.inputs['Base Color']); nt.links.new(mx.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=.9; o.data.materials.append(m)
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); co.location=((len(names)-1)*31,-210,30); co.rotation_euler=(math.radians(88),0,0); c.lens=36; sc.camera=co
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.12,.13,.25,1)
    sc.render.engine='CYCLES'; sc.cycles.samples=12; sc.cycles.max_bounces=2; sc.view_settings.view_transform='Standard'; sc.render.resolution_x,sc.render.resolution_y=1300,650; sc.render.filepath=OUT+'/sheet.png'; bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    if sys.argv[1]=='shot': shot(sys.argv[2:])
    else: [run(n) for n in sys.argv[1:]]
