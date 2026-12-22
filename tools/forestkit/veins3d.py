"""Raised life veins: real tube geometry that climbs from the root tips along the bark and branches.
Split into bands by distance along the channel, so light can travel outwards from the roots.
veins3d.py <tree>...  -> /tmp/bl/kit/<tree>Veins.blend (objects <tree>_V1..V8, same origin as the tree)"""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T
import bmesh
from mathutils.bvhtree import BVHTree
KIT='/tmp/bl/kit/'; TILE=28.; BANDS=8        # the light travels in 8 bands of 3.5 studs, each its own mesh (Studio animates their colour)
#        mains, radius, triangle budget, length factor
CFG={'AncientTree':(9,.40,5200,1.05),'BroadA':(6,.27,2400,1.),'BroadB':(6,.27,2400,1.),'WillowA':(6,.27,2400,1.),'WillowB':(5,.25,2000,1.),'CrookedA':(4,.22,1500,1.),'CrookedB':(6,.28,2400,1.),
 'Slim':(2,.13,600,.8),'Twin':(6,.26,2400,1.),'Stilt':(9,.34,4200,1.1),'Snag':(3,.17,700,.7),'Stump':(4,.17,500,.9),'RootArchA':(4,.27,1700,1.),'RootArchB':(4,.27,1700,1.),'ArchC':(3,.18,900,1.),'Tangle':(5,.16,1000,.8),'LogA':(2,.16,600,.7)}
FLAT=('RootArchA','RootArchB','ArchC','Tangle','LogA')
def run(n):
    T.fresh(); mains,R0,budget,LF=CFG[n]; R0*=1.45
    with bpy.data.libraries.load(KIT+n+'.blend') as (a,b): b.objects=[o for o in a.objects if not o.endswith('_Leaves')]
    me=[o for o in b.objects if o and o.type=='MESH'][0].data; me.calc_loop_triangles(); V=coords(me); Tr=[t.vertices[:] for t in me.loop_triangles]
    bvh=BVHTree.FromPolygons([tuple(v) for v in V],Tr); rng=np.random.default_rng(sum(map(ord,n))+7); H=V[:,2].max(); flat=n in FLAT; grid={}; lines=[]
    key=lambda q:tuple(np.floor(q/1.2).astype(int))
    def walk(p,d,L,r,dist,depth):
        i_=len(lines); ln=[]; lines.append(ln); f=rng.uniform(.16,.34); ph=rng.random()*9; amp=rng.uniform(.25,.5); s=0; ds=.3; kids=[]
        while s<L:
            loc,nm,_,_=bvh.find_nearest(Vector(p)); q=np.array(loc); nm=np.array(nm)
            if ln and np.linalg.norm(q-p)>1.4: break
            k=key(q); near=[c for x in (-1,0,1) for y in (-1,0,1) for z in (-1,0,1) for c in grid.get((k[0]+x,k[1]+y,k[2]+z),())]; hit=s>9 and any(c[3]!=i_ and np.linalg.norm(q-c[:3])<.75 for c in near)
            t=s/L; ln.append((q,nm,r*(1-.72*t)*(1+.16*math.sin(s*1.1+ph)),dist+s)); grid.setdefault(k,[]).append((*q,i_))
            if hit: break
            up=np.array([1.,0,0]) if flat else np.array([0,0,1.]); side=np.cross(nm,up); side/=np.linalg.norm(side)+1e-6
            d=d*.80+up*.20+side*amp*.42*(math.sin(s*f+ph)+.6*math.sin(s*f*2.7+ph*2)); d-=nm*d.dot(nm); d/=np.linalg.norm(d)+1e-6; p=q+d*ds; s+=ds
            if depth<2 and s>5 and rng.random()<(.030 if depth==0 else .018): kids.append((p.copy(),d+side*rng.choice([-1,1])*1.1,L*rng.uniform(.16,.42),r*(1-.72*t)*.66,dist+s,depth+1))
        [walk(*k) for k in kids]
    if flat:
        x0,x1=V[:,0].min(),V[:,0].max(); L=x1-x0
        for i in range(mains): a=(i+.5)/mains*math.pi+rng.uniform(-.3,.3); h=8 if 'Arch' in n else 5; walk(np.array([x0+L*rng.uniform(.03,.2),math.cos(a)*h,1+math.sin(a)*h]),np.array([1.,0,.5]),L*1.25*LF*rng.uniform(.6,1.),R0*rng.uniform(.8,1.1),rng.uniform(0,6),0)
    else:
        R=np.percentile(np.hypot(V[:,0],V[:,1])[V[:,2]<H*.06],80)
        for i in range(mains): a=2*math.pi*(i+rng.uniform(-.3,.3))/mains; walk(np.array([math.cos(a)*R,math.sin(a)*R,.7]),np.array([-math.cos(a),-math.sin(a),.5]),(H*.75+R)*LF*rng.uniform(.6,1.),R0*rng.uniform(.8,1.12),rng.uniform(0,9),0)
    lines[:]=[l for l in lines if len(l)>7]; tot=sum(l[-1][3]-l[0][3] for l in lines); step=max(.8,tot*6/budget); vs=[]; fs=[]; uv=[]
    for l in lines:
        m=max(3,int(round((l[-1][3]-l[0][3])/step))+1); sel=[l[int(round(j))] for j in np.linspace(0,len(l)-1,m)]; b0=len(vs)
        for j,(q,nm,r,s) in enumerate(sel):
            d=sel[min(j+1,m-1)][0]-sel[max(j-1,0)][0]; d/=np.linalg.norm(d)+1e-6; sd=np.cross(d,nm); sd/=np.linalg.norm(sd)+1e-6; e=.25 if j in (0,m-1) else 1.
            for c,h,u in ((-1.2,-.5,0),(-.58,.80,.33),(.58,.80,.67),(1.2,-.5,1)): vs.append(q+sd*c*r*e+nm*h*r*e); uv.append((u,s/TILE))
        for j in range(m-1):
            for c in range(3): a=b0+j*4+c; fs.append((a,a+1,a+5,a+4))
    out=bpy.data.meshes.new(n+'_Veins'); out.from_pydata([tuple(v) for v in vs],[],fs); out.validate(); lay=out.uv_layers.new(name='UV')
    for l in out.loops: lay.data[l.index].uv=uv[l.vertex_index]
    for p in out.polygons: p.use_smooth=True
    # faces must look away from the bark
    bad=sum(1 for p in out.polygons if np.dot(p.normal,np.array(bvh.find_nearest(p.center)[1]))<0)
    if bad>len(out.polygons)/2: out.flip_normals()
    band=[int(np.mean([uv[i][1] for i in p.vertices])*BANDS)%BANDS for p in out.polygons]; obs=set()
    for k in range(BANDS):
        c=out.copy(); bm=bmesh.new(); bm.from_mesh(c); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if band[f.index]!=k],context='FACES')
        if len(bm.faces): bm.to_mesh(c); c.name=f'{n}_V{k+1}'; o=bpy.data.objects.new(f'{n}_V{k+1}',c); bpy.context.collection.objects.link(o); obs.add(o)
        bm.free()
    bpy.data.libraries.write(KIT+n+'Veins.blend',obs)
    print('VEINS',n,'lines',len(lines),'studs',round(tot),'tris',len(fs)*2,'step',round(step,2),'flipped',bad,flush=True)
def seg():
    """a short piece of ground vein, 6 studs along X with pointed overlap at both ends"""
    T.fresh(); m=9; vs=[]; uv=[]; fs=[]
    for j in range(m):
        x=-3.3+6.6*j/(m-1); r=(.42+.06*math.sin(j*1.9)); y=.32*math.sin(j*math.pi/(m-1)*2)
        for c,h,u in ((-1.25,-.7,0),(-.62,.62,.33),(.62,.62,.67),(1.25,-.7,1)): vs.append((x,y+c*r,h*r)); uv.append((u,(x+3)/TILE))
    for j in range(m-1):
        for c in range(3): a=j*4+c; fs.append((a+4,a+5,a+1,a))
    o=bpy.data.meshes.new('GroundVein'); o.from_pydata(vs,[],fs); lay=o.uv_layers.new(name='UV')
    for l in o.loops: lay.data[l.index].uv=uv[l.vertex_index]
    for p in o.polygons: p.use_smooth=True
    if o.polygons[1].normal.z<0: o.flip_normals()
    ob=bpy.data.objects.new('GroundVein_V1',o); bpy.context.collection.objects.link(ob); bpy.data.libraries.write(KIT+'GroundVeinVeins.blend',{ob}); print('SEG',len(fs)*2)
if __name__=='__main__': [seg() if n=='seg' else run(n) for n in sys.argv[1:]]
