"""Living veins: thin branching channels of light embedded in the bark, from the root tips up into some branches.
Low ridges that swell, thin out and dip under the bark for a stretch; turquoise mains (objects <tree>_V01..V10, bands by the
distance the light has travelled) and lavender side veins (<tree>_L1..L5). Also bakes <tree>_Halo.png: the light the veins
throw into the bark round them, and the glow of the stretches that run underneath.
veins3d.py <tree>...  |  veins3d.py seg"""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T
import bmesh
from mathutils.bvhtree import BVHTree
KIT='/tmp/bl/kit/'; TILE=45.; BANDS=10
#            mains, half width, fork rate, reach, hidden share, triangle budget
CFG={'AncientTree':(10,.31,.055,1.05,.26,6800),'WillowGrand':(9,.27,.050,1.0,.28,5200),'Oak':(7,.38,.060,1.25,.24,5000),'Cedar':(8,.31,.040,.80,.32,4600),'Yew':(7,.25,.045,1.0,.32,3400),'Stilt':(8,.27,.040,1.0,.30,4200),
 'BroadA':(3,.18,.034,.80,.42,1500),'BroadB':(3,.18,.034,.80,.42,1500),'WillowA':(4,.19,.040,.90,.36,1900),'WillowB':(4,.18,.040,.90,.36,1700),'Twin':(5,.22,.040,.95,.34,2300),'CrookedA':(3,.17,.036,.9,.38,1300),'CrookedB':(4,.19,.038,.9,.36,2100),
 'Ash':(3,.14,.022,.55,.50,900),'Rowan':(2,.10,.020,.50,.50,420),'Hawthorn':(2,.11,.030,.65,.46,480),'Slim':(2,.11,.018,.50,.50,460),'Snag':(3,.14,.030,.75,.45,700),'Stump':(4,.15,.040,.9,.35,560),
 'RootArchA':(4,.21,.040,.95,.34,1600),'RootArchB':(4,.21,.040,.95,.34,1600),'ArchC':(3,.15,.034,.9,.38,850),'Tangle':(5,.14,.030,.8,.34,1000),'LogA':(2,.13,.030,.6,.5,480)}
FLAT=('RootArchA','RootArchB','ArchC','Tangle','LogA'); GREAT=('AncientTree','WillowGrand','Oak','Cedar','Yew','Stilt')
def run(n):
    T.fresh(); mains,R0,fork,LF,HID,budget=CFG[n]; R0*=.72; flat=n in FLAT
    with bpy.data.libraries.load(KIT+n+'.blend') as (a,b): b.objects=[o for o in a.objects if not o.endswith('_Leaves')]
    me=[o for o in b.objects if o and o.type=='MESH'][0].data; me.calc_loop_triangles(); V=coords(me); Tr=[t.vertices[:] for t in me.loop_triangles]
    bvh=BVHTree.FromPolygons([tuple(v) for v in V],Tr); rng=np.random.default_rng(sum(map(ord,n))+11); H=V[:,2].max(); grid={}; lines=[]
    key=lambda q:tuple(np.floor(q/1.2).astype(int)); foot=np.percentile(np.hypot(V[:,0],V[:,1])[V[:,2]<H*.06],50)
    def wob(s,ph,f): return .55*math.sin(s*f+ph)+.30*math.sin(s*f*2.3+ph*3.1)+.15*math.sin(s*f*5.1+ph*7.7)
    def walk(p,d,L,r,dist,depth):
        i_=len(lines); ln=[]; lines.append((depth,ln)); f=rng.uniform(.13,.24); ph,ph2,ph3=rng.random(3)*40; amp=rng.uniform(.30,.62); s=0; ds=.25; kids=[]; last=0
        while s<L:
            loc,nm,_,_=bvh.find_nearest(Vector(p)); q=np.array(loc); nm=np.array(nm)
            if ln and np.linalg.norm(q-p)>1.1: break
            k=key(q); near=[c for x in (-1,0,1) for y in (-1,0,1) for z in (-1,0,1) for c in grid.get((k[0]+x,k[1]+y,k[2]+z),())]; hit=s>6 and any(c[3]!=i_ and np.linalg.norm(q-c[:3])<.55 for c in near)
            t=s/L; w=r*(1-t)**.55*(1+.42*wob(s,ph2,.55))*min(1,.35+s/3.) if depth==0 else r*(1-t)**.6*(1+.42*wob(s,ph2,.55))
            sink=np.clip((wob(s,ph3,.30)+1-2*(1-HID)+.12)/.24,0,1)        # stretches that dip under the bark
            ln.append((q,nm,max(w,.03),dist+s,sink)); grid.setdefault(k,[]).append((*q,i_))
            if hit: break
            if flat: up=np.array([1.,0,0])
            else:
                rad=np.hypot(q[0],q[1]); inw=np.array([-q[0],-q[1],0])/(rad+1e-6); g=np.clip((rad-foot*.55)/(foot*.5),0,1)*np.clip(1.4-q[2]/(H*.10),0,1); up=np.array([0,0,1.])*(1-.15*g)+inw*g*.9      # along the crest of the root, then up the trunk
            side=np.cross(nm,up); side/=np.linalg.norm(side)+1e-6
            d=d*.86+up*.13+side*amp*.34*wob(s,ph,f*2); d-=nm*d.dot(nm); d/=np.linalg.norm(d)+1e-6; p=q+d*ds; s+=ds
            if depth<3 and s-last>1.8 and s>3 and w>.05*.72 and rng.random()<fork*(1.2 if depth==0 else .9): last=s; kids.append((p.copy(),d+side*rng.choice([-1,1])*rng.uniform(.45,.95),(L-s)*rng.uniform(.18,.62)+2,w*rng.uniform(.5,.85),dist+s,depth+1))
        [walk(*k) for k in kids]
    if flat:
        x0,x1=V[:,0].min(),V[:,0].max(); L=x1-x0
        for i in range(mains): a=(i+.5)/mains*math.pi+rng.uniform(-.3,.3); h=8 if 'Arch' in n else 5; walk(np.array([x0+L*rng.uniform(.02,.25),math.cos(a)*h,1+math.sin(a)*h]),np.array([1.,0,.5]),L*1.25*LF*rng.uniform(.55,1.),R0*rng.uniform(.7,1.15),rng.uniform(0,12),0)
    else:                                # start out on the real root tips
        low=V[(V[:,2]>.05)&(V[:,2]<max(1.6,H*.035))]; ang=np.arctan2(low[:,1],low[:,0]); rr=np.hypot(low[:,0],low[:,1]); bins=48; prof=np.array([rr[np.abs((ang-(-math.pi+2*math.pi*(b+.5)/bins)+math.pi)%(2*math.pi)-math.pi)<math.pi/bins*1.5].max(initial=0) for b in range(bins)])
        tips=[b for b in range(bins) if prof[b]>=max(prof[(b-1)%bins],prof[(b+1)%bins]) and prof[b]>0]; rng.shuffle(tips); left=tips+[int(b) for b in rng.integers(0,bins,24)]; tips=[left.pop(0)]
        while len(tips)<mains: b=max(left,key=lambda b:min(min(abs(b-c),bins-abs(b-c)) for c in tips)*rng.uniform(.6,1.4)); left.remove(b); tips.append(b)       # spread round the trunk, unevenly
        for b in tips: a=-math.pi+2*math.pi*(b+.5)/bins+rng.uniform(-.05,.05); R=prof[b]*rng.uniform(.62,.92); walk(np.array([math.cos(a)*R,math.sin(a)*R,3.2+H*.012]),np.array([-math.cos(a),-math.sin(a),.4]),(H*.75+R)*LF*rng.uniform(.45,1.),R0*rng.uniform(.65,1.2),rng.uniform(0,16),0)
        for i in range(mains//2+(n in GREAT)):      # more come out from under the bark half way up
            a=rng.uniform(0,6.283); z=H*rng.uniform(.10,.34); walk(np.array([math.cos(a)*foot*1.2,math.sin(a)*foot*1.2,z]),np.array([0,0,1.]),H*.6*LF*rng.uniform(.45,1.),R0*rng.uniform(.55,.95),z+foot+rng.uniform(0,9),0)
    lines=[(dp,l) for dp,l in lines if len(l)>8]; tot=sum(l[-1][3]-l[0][3] for _,l in lines); step=max(.55,tot*4/budget); vs=[]; fs=[]; info=[]
    for dp,l in lines:
        m=max(3,int(round((l[-1][3]-l[0][3])/step))+1); sel=[l[int(round(j))] for j in np.linspace(0,len(l)-1,m)]; b0=len(vs); lav=dp>1 or (dp==1 and rng.random()<.35)
        for j,(q,nm,r,s,h) in enumerate(sel):
            d=sel[min(j+1,m-1)][0]-sel[max(j-1,0)][0]; d/=np.linalg.norm(d)+1e-6; sd=np.cross(d,nm); sd/=np.linalg.norm(sd)+1e-6; e=.2 if j in (0,m-1) else 1.; o=-h*.42*max(r,.18)-(.05 if e<1 else 0)
            for c,hh in ((-1.15,-.34),(rng.uniform(-.18,.18),.36),(1.15,-.34)): vs.append(q+sd*c*r*e+nm*(hh*r*e+.035+o))      # a low, uneven ridge, its edges in the bark
        for j in range(m-1):
            if sel[j][4]>.97 and sel[j+1][4]>.97: continue
            for c in range(2): a=b0+j*3+c; fs.append((a,a+1,a+4,a+3)); info.append((lav,(sel[j][3]+sel[j+1][3])/2))
    out=bpy.data.meshes.new(n+'_Veins'); out.from_pydata([tuple(v) for v in vs],[],fs)
    bad=sum(1 for p in out.polygons if np.dot(p.normal,np.array(bvh.find_nearest(p.center)[1]))<0)
    if bad>len(out.polygons)/2: out.flip_normals()
    for p in out.polygons: p.use_smooth=True
    obs=set()
    def piece(name,keep):
        c=out.copy(); bm=bmesh.new(); bm.from_mesh(c); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if not keep(*info[f.index])],context='FACES')
        if len(bm.faces): bm.to_mesh(c); c.name=name; o=bpy.data.objects.new(name,c); bpy.context.collection.objects.link(o); obs.add(o)
        bm.free()
    for k in range(BANDS): piece(f'{n}_V{k+1:02d}',lambda lav,s,k=k: not lav and int(s/TILE*BANDS)%BANDS==k)
    for k in range(BANDS//2): piece(f'{n}_L{k+1}',lambda lav,s,k=k: lav and int(s/TILE*BANDS/2)%(BANDS//2)==k)
    bpy.data.libraries.write(KIT+n+'Veins.blend',obs)
    halo(n,me,V,Tr,lines); print('VEINS',n,'lines',len(lines),'studs',round(tot),'tris',len(fs)*2,'step',round(step,2),'parts',len(obs),flush=True)
def halo(n,me,V,Tr,lines):
    from PIL import Image
    P=np.array([(*q,max(r,.09),h) for _,l in lines for q,nm,r,s,h in l]); kd=KDTree(len(P)); [kd.insert(Vector(p[:3]),i) for i,p in enumerate(P)]; kd.balance()
    TL=[t.loops[:] for t in me.loop_triangles]; uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2); S=512; mask=np.zeros((S,S)); pos=np.full((S,S,3),np.nan)
    for t,l in zip(Tr,TL):
        q=uv[list(l)]*S-.5; lo=np.maximum(np.floor(q.min(0)).astype(int)-1,0); hi=np.minimum(np.ceil(q.max(0)).astype(int)+2,S); x,y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); A,B,C=q; de=(B[1]-C[1])*(A[0]-C[0])+(C[0]-B[0])*(A[1]-C[1])
        if abs(de)<1e-9: continue
        a=((B[1]-C[1])*(x-C[0])+(C[0]-B[0])*(y-C[1]))/de; b=((C[1]-A[1])*(x-C[0])+(A[0]-C[0])*(y-C[1]))/de; c=1-a-b; ins=(a>-.15)&(b>-.15)&(c>-.15); pos[y[ins],x[ins]]=(a[...,None]*V[t[0]]+b[...,None]*V[t[1]]+c[...,None]*V[t[2]])[ins]
    for yy,xx in zip(*np.where(~np.isnan(pos[...,0]))):
        co,i,d=kd.find(Vector(pos[yy,xx]))
        if d<2.4: w=P[i,3]; mask[yy,xx]=.55*math.exp(-(d/(w*1.25+.10))**2)+.17*math.exp(-(d/(w*2.8+.2))**2)
    bark=np.asarray(Image.open(f'{KIT}{n}_Trunk_Color.png').convert('L').resize((S,S))).astype(float)/255; m=mask[::-1]*np.clip(.55+1.5*(bark-bark.mean())+.45,.35,1.15)      # the light catches the ridges of the bark, the creases stay dark
    Image.fromarray((np.clip(m,0,1)*255).astype('uint8')).save(f'{KIT}{n}_Halo.png')
def seg():
    """a short piece of ground vein, 6.6 studs along X, overlapping at both ends"""
    T.fresh(); m=10; vs=[]; fs=[]; rng=np.random.default_rng(5)
    for j in range(m):
        x=-3.3+6.6*j/(m-1); r=.30+.07*math.sin(j*1.9)+.04*math.sin(j*4.3); y=.34*math.sin(j*math.pi/(m-1)*2)+.10*math.sin(j*math.pi/(m-1)*4)
        for c,h in ((-1.15,-.5),(rng.uniform(-.2,.2),.40),(1.15,-.5)): vs.append((x,y+c*r,h*r))
    for j in range(m-1):
        for c in range(2): a=j*3+c; fs.append((a+3,a+4,a+1,a))
    o=bpy.data.meshes.new('GroundVein'); o.from_pydata(vs,[],fs)
    for p in o.polygons: p.use_smooth=True
    if o.polygons[1].normal.z<0: o.flip_normals()
    ob=bpy.data.objects.new('GroundVein_V01',o); bpy.context.collection.objects.link(ob); bpy.data.libraries.write(KIT+'GroundVeinVeins.blend',{ob}); print('SEG',len(fs)*2)
if __name__=='__main__': [seg() if n=='seg' else run(n) for n in sys.argv[1:]]
