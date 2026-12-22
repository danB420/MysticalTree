"""Living veins: part of the tree, not lines on it. Each vein is a swollen ridge of the tree's own bark, like a small root
grown along the trunk (<tree>_R, uses the trunk's texture), split along its crest; a rounded teal core lies down in that
cut (<tree>_V01..V10, bands by the distance the light has travelled). Where the bark closes over it only the ridge is left.
Also bakes <tree>_Halo.png, the faint light in the bark round the core.   veins3d.py <tree>..."""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T
import bmesh
from mathutils.bvhtree import BVHTree
KIT='/tmp/bl/kit/'; TILE=45.; BANDS=10
#            mains, half width, fork rate, reach, hidden share, triangle budget
CFG={'AncientTree':(6,.26,.034,1.05,.30,9000),'WillowGrand':(5,.24,.030,1.0,.32,6000),'Oak':(5,.30,.034,1.2,.28,6000),'Cedar':(4,.26,.026,.80,.36,5200),'Yew':(4,.21,.030,1.0,.34,3800),'Stilt':(5,.23,.026,1.0,.34,5200),
 'BroadA':(2,.18,.022,.80,.40,1900),'BroadB':(2,.18,.022,.80,.40,1900),'WillowA':(3,.18,.026,.90,.36,2100),'WillowB':(2,.18,.028,.90,.36,1900),'Twin':(3,.20,.026,.95,.34,2600),'CrookedA':(2,.16,.024,.9,.38,1500),'CrookedB':(3,.18,.024,.9,.36,2300),
 'Ash':(2,.14,.014,.50,.44,1000),'Rowan':(1,.11,.010,.55,.44,420),'Hawthorn':(1,.12,.020,.70,.42,480),'Slim':(1,.12,.010,.55,.44,460),'Snag':(2,.15,.020,.75,.42,900),'Stump':(3,.15,.030,.9,.35,700),
 'RootArchA':(3,.19,.024,.95,.34,2100),'RootArchB':(3,.19,.024,.95,.34,2100),'ArchC':(2,.15,.022,.9,.38,1000),'Tangle':(3,.14,.016,.8,.34,1100),'LogA':(1,.14,.024,.7,.42,520)}
FLAT=('RootArchA','RootArchB','ArchC','Tangle','LogA'); GREAT=('AncientTree','WillowGrand','Oak','Cedar','Yew','Stilt')
def run(n):
    T.fresh(); mains,R0,fork,LF,HID,budget=CFG[n]; flat=n in FLAT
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
            if depth<3 and s-last>1.8 and s>3 and w>.045 and rng.random()<fork*(1.2 if depth==0 else .9): last=s; kids.append((p.copy(),d+side*rng.choice([-1,1])*rng.uniform(.45,.95),(L-s)*rng.uniform(.22,.6)+2,w*rng.uniform(.5,.85),dist+s,depth+1))
        [walk(*k) for k in kids]
    if flat:
        x0,x1=V[:,0].min(),V[:,0].max(); L=x1-x0
        for i in range(mains): a=(i+.5)/mains*math.pi+rng.uniform(-.3,.3); h=8 if 'Arch' in n else 5; walk(np.array([x0+L*rng.uniform(.02,.25),math.cos(a)*h,1+math.sin(a)*h]),np.array([1.,0,.5]),L*1.25*LF*rng.uniform(.55,1.),R0*rng.uniform(.7,1.15),rng.uniform(0,12),0)
    else:                                # start out on the real root tips
        low=V[(V[:,2]>.05)&(V[:,2]<max(1.6,H*.035))]; ang=np.arctan2(low[:,1],low[:,0]); rr=np.hypot(low[:,0],low[:,1]); bins=48; prof=np.array([rr[np.abs((ang-(-math.pi+2*math.pi*(b+.5)/bins)+math.pi)%(2*math.pi)-math.pi)<math.pi/bins*1.5].max(initial=0) for b in range(bins)])
        tips=[b for b in range(bins) if prof[b]>=max(prof[(b-1)%bins],prof[(b+1)%bins]) and prof[b]>0]; rng.shuffle(tips); left=tips+[int(b) for b in rng.integers(0,bins,24)]; tips=[left.pop(0)]
        while len(tips)<mains: b=max(left,key=lambda b:min(min(abs(b-c),bins-abs(b-c)) for c in tips)*rng.uniform(.6,1.4)); left.remove(b); tips.append(b)       # spread round the trunk, unevenly
        for b in tips: a=-math.pi+2*math.pi*(b+.5)/bins+rng.uniform(-.05,.05); R=prof[b]*rng.uniform(.62,.92); walk(np.array([math.cos(a)*R,math.sin(a)*R,3.2+H*.012]),np.array([-math.cos(a),-math.sin(a),.4]),(H*.75+R)*LF*rng.uniform(.45,1.),R0*rng.uniform(.65,1.2),rng.uniform(0,16),0)
        for i in range(mains//3):      # more come out from under the bark half way up
            a=rng.uniform(0,6.283); z=H*rng.uniform(.10,.34); walk(np.array([math.cos(a)*foot*1.2,math.sin(a)*foot*1.2,z]),np.array([0,0,1.]),H*.6*LF*rng.uniform(.45,1.),R0*rng.uniform(.55,.95),z+foot+rng.uniform(0,9),0)
    lines=[(dp,l) for dp,l in lines if len(l)>8]; tot=sum(l[-1][3]-l[0][3] for _,l in lines); step=max(.55,tot*12/budget); vs=[]; fs=[]; info=[]
    rv=[]; rf=[]; ruv=[]; uvs=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uvs); uvs=uvs.reshape(-1,2); TL=[t.loops[:] for t in me.loop_triangles]; uv=[]
    def bark_uv(face):          # the bark right under the ridge, unfolded from one triangle so no seam runs through a face
        P=np.array([rv[i] for i in face]); _,_,k,_=bvh.find_nearest(Vector(P.mean(0))); A,B,C=(V[i] for i in Tr[k]); a,b,c=(uvs[i] for i in TL[k]); M=np.array([B-A,C-A]).T; x=np.linalg.lstsq(M,(P-A).T,rcond=None)[0]; return [a+(b-a)*x[0,i]+(c-a)*x[1,i] for i in range(len(face))]
    for dp,l in lines:
        m=max(4,int(round((l[-1][3]-l[0][3])/step))+1); sel=[l[int(round(j))] for j in np.linspace(0,len(l)-1,m)]; b0=len(vs); r0=len(rv); pa,pb=rng.random(2)*30
        for j,(q,nm,r,s,h) in enumerate(sel):
            d=sel[min(j+1,m-1)][0]-sel[max(j-1,0)][0]; d/=np.linalg.norm(d)+1e-6; sd=np.cross(d,nm); sd/=np.linalg.norm(sd)+1e-6; t=j/(m-1); end=min(1,min(t,1-t)*m/2.2); r=max(r,.07); o=1-h; L=1+.22*wob(s,pa,1.1); Rr=1+.22*wob(s,pb,1.1); H=(1.5+1.1*end)*r*(.8+.2*end)
            if end==0: H=-.6*r
            up=lambda c,hh: q+sd*c*r*(.35+.65*end)+nm*hh
            #   foot        crest                      inner wall of the cut (closed where the bark has grown over)
            rv+=[up(-4.1*L,-.7*r),up(-2.5*L,.60*H),up(-(.40+.75*o)*L,H*L),up(-(.02+.40*o),H*(.98-.62*o)),up(.02+.40*o,H*(.98-.62*o)),up((.40+.75*o)*Rr,H*Rr),up(2.5*Rr,.60*H),up(4.1*Rr,-.7*r)]
            z=H*(.42*o-.25*h); vs+=[up(-.62,z),up(0,z+.36*r*o),up(.62,z)]; uv+=[(.02,s/9),(.5,s/9),(.98,s/9)]
        for j in range(m-1):
            hid=sel[j][4]>.8 and sel[j+1][4]>.8
            for c in range(7):
                if c==3: 
                    if not hid: continue
                a=r0+j*8+c; f=(a,a+1,a+9,a+8); rf.append(f); ruv.append(bark_uv(f))
            if hid: continue
            for c in range(2): a=b0+j*3+c; fs.append((a,a+1,a+4,a+3)); info.append((sel[j][3]+sel[j+1][3])/2)
    def build(name,V_,F_):
        o=bpy.data.meshes.new(name); o.from_pydata([tuple(v) for v in V_],[],F_); bad=sum(1 for p in o.polygons if np.dot(p.normal,np.array(bvh.find_nearest(p.center)[1]))<0)
        if bad>len(o.polygons)/2: o.flip_normals()
        for p in o.polygons: p.use_smooth=True
        return o
    obs=set(); R=build(n+'_R',rv,rf); lay=R.uv_layers.new(name='UV')
    for p,u in zip(R.polygons,ruv):
        look={tuple(np.round(rv[i],5)):k for i,k in zip(rf[p.index],u)}
        for li in p.loop_indices: lay.data[li].uv=look[tuple(np.round(rv[R.loops[li].vertex_index],5))]
    o=bpy.data.objects.new(n+'_R',R); bpy.context.collection.objects.link(o); obs.add(o)
    out=build(n+'_Veins',vs,fs); lay=out.uv_layers.new(name='UV')
    for l in out.loops: lay.data[l.index].uv=uv[l.vertex_index]
    for k in range(BANDS):
        c=out.copy(); bm=bmesh.new(); bm.from_mesh(c); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if int(info[f.index]/TILE*BANDS)%BANDS!=k],context='FACES')
        if len(bm.faces): bm.to_mesh(c); c.name=f'{n}_V{k+1:02d}'; o=bpy.data.objects.new(c.name,c); bpy.context.collection.objects.link(o); obs.add(o)
        bm.free()
    bpy.data.libraries.write(KIT+n+'Veins.blend',obs)
    halo(n,me,V,Tr,lines); print('VEINS',n,'lines',len(lines),'studs',round(tot),'tris',len(fs)*2+len(rf)*2,'step',round(step,2),'parts',len(obs),flush=True)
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
        if d<2.4: w=P[i,3]; mask[yy,xx]=.42*math.exp(-(d/(w*1.5+.12))**2)+.09*math.exp(-(d/(w*3.2+.2))**2)
    bark=np.asarray(Image.open(f'{KIT}{n}_Trunk_Color.png').convert('L').resize((S,S))).astype(float)/255; m=mask[::-1]*np.clip(.55+1.5*(bark-bark.mean())+.45,.35,1.15)      # the light catches the ridges of the bark, the creases stay dark
    Image.fromarray((np.clip(m,0,1)*255).astype('uint8')).save(f'{KIT}{n}_Halo.png')
if __name__=='__main__': [run(n) for n in sys.argv[1:]]
