"""The Drowned Hollow, second build (2026-12-23): one great chamber under Lotus Lake after dan's rules for the forest (natural
colours, faceted low poly, board bark on the roots, conduits in turquoise to lavender). A dark lake with an island, light
that falls through a well in the roof, roots pouring out of that well, glowworm threads like another sky.
1 unit = 1 stud, Z up, +Y = Roblox -Z, floor at 0.   cave.py build -> $CAVE_OUT/Cave2.fbx, cave.json   cave.py shot <view>
Rock and roots carry their shade in the mesh corners (occlusion, moss, damp, the light of the well)."""
import bpy, math, os, sys, json, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
W=os.environ.get('CAVE_OUT','/tmp/cave'); A=lambda *v:np.array(v,float); R=np.random.default_rng(41)
unit=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-9)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
smax=lambda a,b,k:-smin(-a,-b,k)
def ell(P,c,r): q=(P-A(*c))/A(*r); return (np.linalg.norm(q,axis=1)-1)*min(r)
def cap(P,a,b,ra,rb): a,b=A(*a),A(*b); d=b-a; t=np.clip((P-a)@d/d.dot(d),0,1); return np.linalg.norm(P-a-t[:,None]*d,axis=1)-(ra+(rb-ra)*t)
_K=np.random.default_rng(5).normal(0,1,(4,20,3)); _F=np.random.default_rng(6).uniform(0,6.28,(4,20))
def noise(P,s,i=0): return np.cos(P@_K[i].T*6.283/s+_F[i]).sum(1)/math.sqrt(10)
# ---------------------------------------------------------------- the room (all distances: negative = air)
WELL=A(0,37,0); ISLE=(0,38); EXIT=(0,-56); WATER=-.8; LIT=A(0,37,56); COLS=[(-29,6,3.4),(31,-6,3.0)]
_s=np.random.default_rng(9); SEED=np.stack([_s.uniform(-64,64,900),_s.uniform(-84,82,900),_s.uniform(-10,72,900)],1); OFF=_s.uniform(-1.9,1.9,900); TILT=_s.normal(0,.17,(900,3)); TREE=cKDTree(SEED*A(1,1,.62))
def slabs(P): d,i=TREE.query((P+np.c_[noise(P,30,1),noise(P,30,2),noise(P,26,3)]*1.6)*A(1,1,.62)); return i,OFF[i]+np.einsum('ij,ij->i',P-SEED[i],TILT[i])
def room(P):
    d=ell(P,(0,16,4),(43,42,38)); d=smin(d,ell(P,(-24,-6,3),(25,24,23)),7); d=smin(d,ell(P,(26,30,3),(22,26,27)),6); d=smin(d,ell(P,(-31,38,2),(16,16,15)),5)
    d=smin(d,cap(P,(2,-24,5),(0,-46,4.5),11.5,9),5); d=smin(d,ell(P,(0,-55,4),(13.5,11.5,13)),4); d=smin(d,cap(P,(0,37,30),(1,37,66),8.6,6.2),7)
    return d
def ground(x,y):                                                      # height of the floor
    P=np.c_[x,y,0*x]; q=np.hypot((x-1)/36,(y-31)/25)+.07*noise(P,24,1); h=.22*noise(P,17,2)+.12*noise(P,7,3)-6.3*(1-smooth(.62,1.03,q))
    i=np.hypot(x-ISLE[0],(y-ISLE[1])*1.08)+.9*noise(P,13,2); h=np.maximum(h,1.5-7.5*smooth(8.2,16.5,i)); e=np.hypot(x-EXIT[0],(y-EXIT[1])*1.12)+.5*noise(P,9,1); return h-4.2*(1-smooth(4.2,8.0,e))
def field(P):
    i,o=slabs(P); hi=smooth(.5,7.,P[:,2]); a=room(P)+o*(.35+.65*hi)+.9*noise(P,19,0)*hi; a=smax(a,ground(P[:,0],P[:,1])-P[:,2],.9)
    for x,y,r in COLS: z=P[:,2]; a=smax(a,-(np.hypot(P[:,0]-x-1.6*np.sin(z*.1),P[:,1]-y-1.1*np.cos(z*.13))-(r+3.6*np.exp(-np.abs(z)/4.5)+10*np.exp(-np.maximum(0,33-z)/8)+.55*o)),1.6)
    return a
def ray(p,d,mx=90):
    p=A(*p); d=unit(A(*d)); t=0
    for _ in range(220):
        v=-field((p+d*t)[None])[0]
        if v<.12: return p+d*t
        t+=max(.2,min(2.5,v*.6))
        if t>mx: return None
def normal(p): e=.6; return unit(-A(*[field((p+np.eye(3)[i]*e)[None])[0]-field((p-np.eye(3)[i]*e)[None])[0] for i in range(3)]))
# ---------------------------------------------------------------- meshes
MESH={}                                                               # name -> V,F,UV(per corner),kind
def add(n,V,F,UV=None,tag=None):
    m=MESH.setdefault(n,[[],[],[],[]]); b=sum(len(v) for v in m[0]); V=np.array(V,float); F=np.array(F); m[0].append(V); m[1].append(F+b); m[2].append(UV if UV is not None else np.zeros((len(F),3,2))); m[3].append(np.full(len(F),0 if tag is None else tag) if np.isscalar(tag) or tag is None else tag)
def tube(P,sides,ridge=0.,twist=0.,seed=0,reps=None,capend=True):
    """P n x 4; angular root: ridge makes every other edge stand out, uneven along the way. returns V,F,UV (v along, u round)"""
    r=np.random.default_rng(seed); P=np.array(P,float); T=unit(np.gradient(P[:,:3],axis=0)); n=A(0,0,1) if abs(T[0][2])<.8 else A(1,0,0); V=[]; w=r.uniform(.84,1.18,sides); n0=[]
    for i,(p,t) in enumerate(zip(P,T)):
        n=n-t*n.dot(t); n=n/(np.linalg.norm(n)+1e-9); b=np.cross(t,n); a=np.arange(sides)*2*math.pi/sides+twist*i; w=.72*w+.28*r.uniform(.8,1.22,sides); q=p[3]*w*(1+ridge*np.where(np.arange(sides)%2,1,-1)); V.append(p[:3]+(np.cos(a)*q)[:,None]*n+(np.sin(a)*q)[:,None]*b)
    V=np.vstack(V); F=[];U=[]; k=reps or max(1,round(2*math.pi*np.percentile(P[:,3],70)/9)); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P[:,:3],axis=0),axis=1)*k/(2*math.pi*np.maximum(P[1:,3],.35)))]
    for i in range(len(P)-1):
        for j in range(sides):
            h=(j+1)%sides; q=[i*sides+j,i*sides+h,(i+1)*sides+h,(i+1)*sides+j]; u=[(j*k/sides,L[i]),((j+1)*k/sides,L[i]),((j+1)*k/sides,L[i+1]),(j*k/sides,L[i+1])]; c=(0,1,2),(0,2,3)
            if (i+j)%2: c=(0,1,3),(1,2,3)
            for f in c: F.append([q[x] for x in f]); U.append([u[x] for x in f])
    if capend:
        m=len(V); V=np.vstack([V,P[-1,:3]+T[-1]*P[-1,3]*1.2]); s=(len(P)-1)*sides
        for j in range(sides): F.append([s+j,s+(j+1)%sides,m]); U.append([(j*k/sides,L[-1]),((j+1)*k/sides,L[-1]),((j+.5)*k/sides,L[-1]+.2)])
    return V,np.array(F),np.array(U)
def spline(p,n=5):
    p=np.array(p,float); p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(p)-2):
        a,b,c,d=p[i-1:i+3]
        for t in np.linspace(0,1,n,endpoint=False): o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    o.append(p[-2]); o=np.array(o); o[:,3]=np.maximum(o[:,3],.05); return o
VPOS=[]; ROOTS=['Roots1']
def root(P,seed,strands=3,vein=True,big=True):
    """a rope of grown-together strands, a conduit sunk between two of them"""
    r=np.random.default_rng(seed); S=spline(P,5)
    if big:                                                           # wood bends, it has no corners
        for _ in range(9 if ROOTS[0][0]=='E' else 30): S[1:-1]=.5*S[1:-1]+.25*(S[:-2]+S[2:])
    m=ROOTS[0] if big else 'Twigs'; T=unit(np.gradient(S[:,:3],axis=0)); n=A(0,0,1) if abs(T[0][2])<.8 else A(1,0,0); fr=[]
    for t in T: n=n-t*n.dot(t); n=n/(np.linalg.norm(n)+1e-9); fr.append((n,np.cross(t,n)))
    S[1:-1,:3]+=r.normal(0,.10,(len(S)-2,3))*S[1:-1,3:4]
    add(m,*tube(S*A(1,1,1,.86),9 if big else 7,.10,.05,seed))
    if not big: return S
    ph=r.uniform(0,6.28); tw=r.uniform(.10,.17)*r.choice([-1,1])
    for k in range(strands):
        q=[]; a0=ph+k*2*math.pi/strands; e=len(S)-int(r.integers(0,5)); 
        for i in range(int(r.integers(0,3)),e): c,s=math.cos(a0+tw*i),math.sin(a0+tw*i); x=S[i]; q.append((*(x[:3]+(fr[i][0]*c+fr[i][1]*s)*x[3]*.66),x[3]*(.52+.10*math.sin(i*.7+k))*(1-.55*smooth(e-7,e-1,i))))
        add(m,*tube(q,6,.13,.04,seed*7+k,1))
    if vein:                                                          # the core lies in the furrow that faces the room
        C=A(0,22,10); a=ph+math.pi/strands; L=len(S); Q=[]; best=min(range(strands),key=lambda k:-sum(unit(C-S[i,:3]).dot(fr[i][0]*math.cos(a+k*2*math.pi/strands+tw*i)+fr[i][1]*math.sin(a+k*2*math.pi/strands+tw*i)) for i in range(L)))
        for i in range(1,L-2): g=a+best*2*math.pi/strands+tw*i; o=fr[i][0]*math.cos(g)+fr[i][1]*math.sin(g); Q.append((*(S[i,:3]+o*S[i,3]*.99),max(.10,S[i,3]*(.115+.02*math.sin(i*1.3)))))
        Q=np.array(Q)
        for sg in (1,-1):                                             # lips of swollen bark on both sides
            add(m,*tube([(*(Q[i,:3]+(np.cross(unit(Q[min(i+1,len(Q)-1),:3]-Q[max(i-1,0),:3]),unit(Q[i,:3]-S[i+1,:3])))*sg*Q[i,3]*1.75),Q[i,3]*1.25) for i in range(len(Q))],5,.1,.1,seed+sg+90,1))
        for i in range(0,len(Q)-1,3): b=int(np.clip(1+9*(1-(Q[i,2]+6)/58),1,10)); add(('E_' if m[0]=='E' else '')+'Vein%02d'%(11-b),*tube(Q[i:i+4],5,0,0,seed+i,1,False)); VPOS.append(Q[i,:3])
    return S
# ---------------------------------------------------------------- build
def shell():
    from skimage.measure import marching_cubes
    lo,hi,h=A(-62,-78,-12),A(62,76,70),1.05; ax=[np.arange(l,u+h,h) for l,u in zip(lo,hi)]; G=np.stack(np.meshgrid(*ax,indexing='ij'),-1); sh=G.shape[:3]; G=G.reshape(-1,3); D=np.concatenate([field(G[i:i+150000]) for i in range(0,len(G),150000)]).reshape(sh)
    V,F,_,_=marching_cubes(D,0.,spacing=(h,)*3); V=V+lo
    # only the room itself, not bubbles in the rock
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    e=np.vstack([F[:,:2],F[:,1:]]); _,l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(len(V),)*2)); F=F[l[F[:,0]]==np.bincount(l).argmax()]
    me=bpy.data.meshes.new('t'); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new('t',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o
    m=o.modifiers.new('s','SMOOTH'); m.iterations=3; m.factor=.5; d=o.modifiers.new('c','DECIMATE'); d.ratio=.12; d=o.modifiers.new('p','DECIMATE'); d.decimate_type='DISSOLVE'; d.angle_limit=math.radians(13); o.modifiers.new('t','TRIANGULATE')
    e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V=np.array([v.co for v in e.vertices]); F=np.array([p.vertices[:3] for p in e.polygons if len(p.vertices)>=3]); bpy.data.objects.remove(o)
    C=V[F].mean(1); N=unit(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]))
    if np.median(field(C+N*.5)-field(C-N*.5))>0: F=F[:,::-1]; N=-N
    low=(N[:,2]>.45)&(C[:,2]<3.2); sec=(np.degrees(np.arctan2(C[:,1]-12,C[:,0]))//45).astype(int)%8
    for i in range(8):
        for nm,s in (('Floor%d'%(i//2+1),low&(sec==i)),('Wall%d'%(i+1),~low&(C[:,2]<20)&(sec==i)),('Roof%d'%(i//2+1),~low&(C[:,2]>=20)&(sec==i))):
            if s.any(): T=split(V[F[s]],4.6 if nm[0]=='F' else 11.); add(nm,T.reshape(-1,3),np.arange(len(T)*3).reshape(-1,3),planar(T,7.))
def split(T,L):                                                       # flat faces stay flat; more corners for colour
    done=[]
    while len(T):
        e=np.linalg.norm(T-np.roll(T,-1,1),axis=2); k=e.argmax(1); big=e.max(1)>L; done.append(T[~big]); T=T[big]; k=k[big]
        if not len(T): break
        i=np.arange(len(T)); a,b,c=T[i,k],T[i,(k+1)%3],T[i,(k+2)%3]; m=(a+b)/2; T=np.concatenate([np.stack([a,m,c],1),np.stack([m,b,c],1)])
    return np.concatenate(done)
def planar(T,s):                                                      # box mapping, tile of s studs
    N=np.abs(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); k=N.argmax(1); o=np.empty((len(T),3,2)); 
    for a,(u,v) in enumerate(((1,2),(0,2),(0,1))): o[k==a]=T[k==a][:,:,(u,v)]/s
    return o
def spike(p,L,r,down,n):
    k=int(R.integers(5,8)); d=-1 if down else 1; w=R.uniform(.78,1.22,k); lean=R.normal(0,.06,2); ph=R.uniform(0,6); V=[]; pr=((-.14,1.35),(.0,1.0),(.30,.70),(.62,.40),(1.,.05)) if L>3 else ((-.14,1.3),(.35,.7),(1.,.05))
    for t,q in pr: a=ph+np.arange(k)*6.283/k+t*.5; V.append(np.c_[p[0]+lean[0]*L*t+np.cos(a)*r*q*w,p[1]+lean[1]*L*t+np.sin(a)*r*q*w,np.full(k,p[2]+d*L*t)+R.normal(0,.05*L*(0<t<1),k)])
    V=np.vstack(V); F=[]
    for i in range(len(pr)-1):
        for j in range(k): h=(j+1)%k; a,b,c,e=i*k+j,i*k+h,(i+1)*k+h,(i+1)*k+j; F+=[(a,b,c),(a,c,e)] if not down else [(a,c,b),(a,e,c)]
    s=(len(pr)-1)*k; F+=[(s,s+j,s+j+1) if not down else (s,s+j+1,s+j) for j in range(1,k-1)]; F=np.array(F); add(n,V,F,planar(V[F],7.))
def stones():
    info=dict(stal=[],drips=[],steps=[])
    c=0
    for _ in range(900):                                              # teeth of the roof, in families
        if c>=17: break
        x,y=R.uniform(-38,38),R.uniform(-44,58)
        if math.hypot(x,y-37)<14: continue
        p=ray((x,y,6),(0,0,1)) if field(A(x,y,6)[None])[0]<-3 else None
        if p is None or p[2]<15: continue
        c+=1; L0=R.uniform(4,11) if c%3 else R.uniform(10,15)
        for j in range(int(R.integers(2,6))):
            q=(x+R.normal(0,2.6)*(j>0),y+R.normal(0,2.6)*(j>0),7.); q=ray(q,(0,0,1)) if field(A(*q)[None])[0]<-2 else None
            if q is None: continue
            L=min(L0*(1 if j==0 else R.uniform(.25,.7)),q[2]-10); 
            if L<1.2: continue
            spike(q,L,L*R.uniform(.13,.2)+.25,True,'Teeth'); 
            if j==0: info['drips'].append([x,y,q[2]-L])
    c=0
    for _ in range(2500):
        if c>=11: break
        x,y=R.uniform(-42,44),R.uniform(-44,58); e=-field(A(x,y,4.)[None])[0]; g=ground(A(x),A(y))[0]
        if not .6<e<4. or abs(g)>.8 or abs(x)<7 or any(math.hypot(x-s[0],y-s[1])<7 for s in info['stal']): continue
        c+=1; L0=R.uniform(3.5,8.5)
        for j in range(int(R.integers(2,5))):
            u,v=x+R.normal(0,1.9)*(j>0),y+R.normal(0,1.9)*(j>0); L=L0*(1 if j==0 else R.uniform(.25,.6)); r=L*R.uniform(.17,.24)+.3; h=ground(A(u),A(v))[0]; spike((u,v,h),L,r,False,'Teeth'); info['stal'].append([u,v,r,L])
    x,y,a=1.5,4.,0                                                    # stepping stones to the island, never in one line
    for k,(x,y,r) in enumerate(((2.6,8.,2.5),(-1.4,12.6,2.1),(2.2,17.2,2.4),(-.6,22.,2.0),(1.9,26.4,2.2))):
        n=8; a=np.arange(n)*6.283/n+R.uniform(0,1); w=R.uniform(.86,1.15,n); V=[]
        for z,q in ((-7.,1.35),(-1.2,1.06),(-.25,1.0),(.02,.86)): V.append(np.c_[x+np.cos(a)*r*q*w,y+np.sin(a)*r*q*w,np.full(n,z)+(R.normal(0,.05,n) if z>-1 else 0)])
        V=np.vstack([*V,[x,y,.05]]); F=[]
        for i in range(3):
            for j in range(n): h=(j+1)%n; F+=[(i*n+j,i*n+h,(i+1)*n+h),(i*n+j,(i+1)*n+h,(i+1)*n+j)]
        F+=[(3*n+j,3*n+(j+1)%n,4*n) for j in range(n)]; F=np.array(F); add('Floor2',V,F,planar(V[F],7.)); info['steps'].append([x,y,r*.95])
    return info
def roots():
    C=WELL
    for i,(a,far,r0,kind) in enumerate(((198,30,2.5,'wall'),(158,33,2.9,'wall'),(338,34,2.7,'wall'),(20,27,2.3,'wall'),(248,40,2.2,'wall'),(292,37,2.4,'wall'),(118,14,2.0,'hang'),(62,13,1.8,'hang'),(222,17,1.7,'hang'),(312,18,1.9,'hang'))):
        t=math.radians(a); o=A(math.cos(t),math.sin(t),0); s=A(-o[1],o[0],0)*(1 if i%2 else -1); P=[]
        for z,f in ((62,1.0),(52,.9)): h=ray(C+A(0,0,z),o); h=h if h is not None else C+o*6+A(0,0,z); P.append((*(h-o*r0*f*.45),r0*f))
        if kind=='wall':
            for f in (.42,.72):                                       # along the roof
                q=C+o*far*f+s*R.uniform(-3,3); h=ray((q[0],q[1],9),(0,0,1)); 
                if h is not None: P.append((*(h-A(0,0,r0*.75)),r0*(1.02-.12*f)))
            for z,f in ((21,.86),(11,.8),(3.6,.72)):                   # down the wall
                c=A(0,16,z); aim=unit(C+o*far*1.25+s*(21-z)*.42-c); aim[2]=0; h=ray(c,aim)
                if h is not None: P.append((*(h-unit(aim)*r0*.55),r0*f))
            l=A(*P[-1][:3]); inn=unit(A(C[0]-l[0],C[1]-8-l[1],0)); g=lambda q:ground(A(q[0]),A(q[1]))[0]
            for d,b,f in ((3.6,2.6,.55),(7.5,6.0,.36),(12,8.4,.14)): q=l+inn*d+s*b*.8; P.append((q[0],q[1],g(q)+(.35 if f>.2 else -.5),r0*f))
        else:                                                         # free hanging, twisting down into the water round the island
            for z,k,f in ((40,.62,.86),(29,.80,.74),(18,.98,.6),(8,.94,.5),(0,1.10,.42),(-6,1.32,.3)): q=C+o*far*k+s*(2.6*math.sin(z*.13+i)); P.append((q[0],q[1],z,r0*f))
        ROOTS[0]='Roots%d'%(i%4+1); S=root(P,100+i*13,3,True,True)
        for j in range(5 if kind=='wall' else 3):                      # side roots, some with a fork
            q=S[int(len(S)*R.uniform(.2,.86))]; d=unit(unit(A(-q[0],16-q[1],0))*R.uniform(.2,1)+s*R.uniform(-1.6,1.6)); L=R.uniform(4,9); e=q[:3]+d*L*.7-A(0,0,R.uniform(.5,1.)*L); 
            if e[2]<1 or field(e[None])[0]>-.4: continue
            root([(*q[:3],q[3]*.5),(*(q[:3]+d*L*.4-A(0,0,L*.12)),q[3]*.36),(*e,q[3]*.2),(*(e+d*.8-A(0,0,L*.45)),q[3]*.05)],500+i*20+j,big=False)
    for i in range(26):                                               # hair roots
        x,y=R.uniform(-32,32),R.uniform(-40,56); 
        if field(A(x,y,8)[None])[0]>-3: continue
        p=ray((x,y,8),(0,0,1)); 
        if p is None or p[2]<17: continue
        L=min(p[2]-11,R.uniform(4,15)); root([(x,y,p[2]+1,.42),(x+R.normal(0,1),y+R.normal(0,1),p[2]-L*.45,.27),(x+R.normal(0,1.6),y+R.normal(0,1.6),p[2]-L,.05)],900+i,big=False)
def worms():
    """glowworm threads: denser towards the well, in swarms with dark gaps between, like stars"""
    n=0
    for _ in range(6000):
        if n>=330: break
        x,y=R.uniform(-42,42),R.uniform(-30,60); P=A(x,y,0)[None]
        if noise(P,20,1)[0]+.5*noise(P,8,2)[0]<R.uniform(-.1,.9) or math.hypot(x,y-37)<9 or field(A(x,y,7)[None])[0]>-1.5: continue
        p=ray((x,y,7),(0,0,1)); 
        if p is None or p[2]<15: continue
        n+=1; L=R.uniform(.5,1.6)*(3 if R.random()<.16 else 1); w=.045; a=np.arange(3)*2.094; V=[np.c_[x+np.cos(a)*w,y+np.sin(a)*w,np.full(3,z)] for z in (p[2]+.4,p[2]-L)]; b=R.uniform(.075,.145)
        V=np.vstack(V+[A(x,y,p[2]-L-b*1.7)[None],A(x,y,p[2]-L+b*1.5)[None],np.c_[x+np.cos(a)*b,y+np.sin(a)*b,np.full(3,p[2]-L)]]); F=[]
        for j in range(3): h=(j+1)%3; F+=[(j,3+j,3+h),(j,3+h,h),(6,8+h,8+j),(7,8+j,8+h)]
        add('Worms%d'%(1+(y>16)),V,np.array(F))
def bake():
    """corner colours"""
    AV,AF=[],[]; b=0
    for n,(v,f,_,_) in MESH.items():
        if ('Vein' in n or n[:4]=='Worm'): continue
        for x,y in zip(v,[None]*len(v)): pass
        V=np.vstack(v); F=np.vstack(f); AV.append(V); AF.append(F+b); b+=len(V)
    bv=BVHTree.FromPolygons(np.vstack(AV).tolist(),np.vstack(AF).tolist()); D=unit(R.normal(size=(22,3))); vp=np.array(VPOS); tv=cKDTree(vp); out={}
    for n,(v,f,uv,_) in MESH.items():
        V=np.vstack(v); F=np.vstack(f)
        if ('Vein' in n or n[:4]=='Worm'): out[n]=np.ones((len(F),3,3)); continue
        T=V[F]; C=T.mean(1); N=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); rock='Roots' not in n and n[:5]!='Twigs'
        if not rock:                                                  # occlusion per root facet, per corner on rock
            pts=C[:,None]; k=1
        else: pts=T*.86+C[:,None]*.14; k=3
        ao=np.zeros((len(F),k)); sun=np.zeros((len(F),k)); reach=11 if rock else 6
        for i in range(len(F)):
            nn=Vector(N[i]); w=np.where((D@N[i])[:,None]<0,-D,D)*.8+N[i]*.45
            for j in range(k):
                o=Vector(pts[i,j]+N[i]*.09); h=0
                for d in w:
                    q=bv.ray_cast(o,Vector(d),reach)[3]
                    if q is not None: h+=1-q/reach
                ao[i,j]=h/len(w); l=LIT-pts[i,j]; dd=np.linalg.norm(l); c=max(0,N[i]@(l/dd)*.85+.15)
                if c>0:
                    see=sum(bv.ray_cast(o,Vector(unit(LIT+A(3.4*math.cos(m*2.1),3.4*math.sin(m*2.1),-m*4)-pts[i,j])),dd-6-m*4)[0] is None for m in range(4))/4; sun[i,j]=c*see*(34/max(dd,20))**1.15
        ao=np.repeat(ao,3,1) if k==1 else ao; sun=np.repeat(sun,3,1) if k==1 else sun; P=C; wet=noise(P,16,0)*.6+noise(P,6,1)*.35
        if rock:
            i,_=slabs(P); t=np.random.default_rng(3).uniform(-1,1,900)[i]; warm=np.clip(.5+.42*noise(P,34,2)+.3*np.random.default_rng(4).uniform(-1,1,900)[i],0,1)[:,None]
            c=(A(88,94,99)*(1-warm)+A(112,102,92)*warm)/255*(1+.22*t[:,None])*(1+R.normal(0,.03,len(F)))[:,None]
            dark=smooth(12,40,P[:,2])[:,None]; c=c*(1-.24*dark)*(1-dark*A(.12,.05,0)); near=smooth(3.2,.2,P[:,2])[:,None]*smooth(1.35,1.0,np.hypot((P[:,0]-1)/36,(P[:,1]-31)/25))[:,None]; c=c*(1-near*A(.38,.24,.18))
            up=N[:,2]; k_=smooth(.35,.85,up)*smooth(.05,.75,wet+.45*sun.mean(1)+.25*(P[:,2]<4))*(P[:,2]>(WATER+.2 if LIT[2]>0 else -3)); k_=np.maximum(k_,.85*smooth(-.2,.5,up)*smooth(.55,1.1,wet)*(P[:,2]<24)*(P[:,2]>.5)); g=A(58,78,48)*(1-.0)+(A(104,122,64)-A(58,78,48))*np.clip(.5+.5*noise(P,5,3)+.2*t,0,1)[:,None]; c=c*(1-.92*k_[:,None])+g/255*.92*k_[:,None]
            tile=.80
        else:
            c=np.tile(A(104,69,58)/255,(len(F),1))*(1+.10*np.clip(noise(P,22,1),-1.5,1.5)[:,None]*A(1,.6,.4))*(1+R.normal(0,.045,len(F)))[:,None]; c*=(1+.20*smooth(-.1,.7,N[:,2]))[:,None]; k_=smooth(.25,.8,N[:,2])*smooth(.1,.7,wet)*(P[:,2]<34); c=c*(1-.9*k_[:,None])+(A(70,90,52)/255)*.9*k_[:,None]; tile=.543
        d=tv.query(pts.reshape(-1,3))[0].reshape(len(F),k); d=np.repeat(d,3,1) if k==1 else d; glow=np.exp(-d/2.6)[...,None]*A(.05,.20,.21)
        c=c[:,None]*(1-(.80 if rock else .58)*smooth(.10,.78,ao))[...,None]*(.80+1.25*sun[...,None]*A(.88,1.05,1.02))+glow*(1 if rock else .5); c=np.clip(c/tile,0,1); out[n]=c
    return out
def objects(col):
    obs=[]
    for n,(v,f,uv,_) in MESH.items():
        V=np.vstack(v); F=np.vstack(f); U=np.vstack(uv); me=bpy.data.meshes.new(n); me.from_pydata(V.tolist(),[],F.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv',U.ravel()); c=col[n]; lin=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); a=me.color_attributes.new('Col','BYTE_COLOR','CORNER'); a.data.foreach_set('color',np.concatenate([lin,np.ones((*lin.shape[:2],1))],2).ravel()); me.color_attributes.active_color=a; o=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(o); obs.append(o); print(n,len(F),flush=True)
    return obs
# ---------------------------------------------------------------- what Studio needs besides the meshes (Roblox axes)
rb=lambda p:[round(float(p[0]),2),round(float(p[2]),2),round(float(-p[1]),2)]
def measure(info):
    from skimage.measure import find_contours,approximate_polygon
    o={}; c=5.; pl=[]                                                 # floor plates: a tilted plane per cell
    for x in np.arange(-55,55,c):
        for y in np.arange(-75,70,c):
            m=A(x+c/2,y+c/2,0); 
            if field((m+A(0,0,max(1.5,ground(m[:1],m[1:2])[0]+2)))[None])[0]>5.5: continue
            q=np.array([(i,j) for i in np.linspace(0,c,5) for j in np.linspace(0,c,5)]); h=ground(x+q[:,0],y+q[:,1]); s=np.linalg.lstsq(np.c_[q-c/2,np.ones(25)],h,rcond=None)[0]; pl.append([round(float(v),3) for v in (m[0],s[2],-m[1],s[0],-s[1])])   # x, height, z, slope x, slope z
    o['plates']=pl; hh=.5; gx,gy=np.arange(-60,60,hh),np.arange(-78,74,hh); G=np.stack(np.meshgrid(gx,gy,indexing='ij'),-1).reshape(-1,2); D=np.min([-field(np.c_[G,np.full(len(G),z)]) for z in (2.5,5.)],0).reshape(len(gx),len(gy)); w=[]
    for q in find_contours(D,-.3):
        q=approximate_polygon(q,1.1)*hh+A(gx[0],gy[0])
        if len(q)<4: continue
        w+=[[round(float(v),1) for v in (a[0],-a[1],b[0],-b[1])] for a,b in zip(q[:-1],q[1:]) if np.linalg.norm(b-a)>.2]
    o['walls']=w; o['stalagmites']=[[round(float(v),1) for v in (s[0],-s[1],s[2],s[3])] for s in info['stal']]; o['steps']=[[round(float(v),1) for v in (s[0],-s[1],s[2])] for s in info['steps']]; o['drips']=[rb(d) for d in info['drips']]
    V=np.array(CAVEV); k=[]
    for p in V[np.argsort(V[:,2])]:                                   # a few lights along the conduits, low where people walk
        if 3<p[2]<22 and all(np.linalg.norm(p-q)>19 for q in k) and len(k)<8: k.append(p+unit(A(0,18,8)-p)*2.5)
    o['veinLights']=[rb(p) for p in k]; o['dress']=dress(info); return o
def dress(info):
    """plants of the forest kit, for a reason: damp shores, the light of the well, the feet of walls and roots"""
    r=np.random.default_rng(77); out=[]; took=[(s[0],s[1],s[2]+.6) for s in info['stal']]+[(s[0],s[1],s[2]+.8) for s in info['steps']]+[(*ISLE,4.6),(0,-45,3.5),(0,-56,5.5)]
    rf=np.vstack([p for n in MESH if n[:5]=='Roots' for p in MESH[n][0]]); rf=rf[rf[:,2]<4]; rt=cKDTree(rf[:,:2])
    def ok(x,y,rad,sink,path=True):
        if path and abs(x-1.2)<3.2+rad*.5 and -42<y<8: return False
        if field(A(x,y,ground(A(x),A(y))[0]+2)[None])[0]>-(.7+rad*.45): return False
        return all(math.hypot(x-t[0],y-t[1])>t[2]+rad for t in took) and rt.query((x,y))[0]>.5+rad*.35
    def put(kind,x,y,s,rad,dz=0,water=False):
        h=ground(A(x),A(y))[0]
        if (water and h>WATER-1.2) or (not water and h<WATER-.1) or not ok(x,y,rad,0,not water): return False
        took.append((x,y,rad)); out.append([kind,round(x,1),round(WATER+.02 if water else h+dz,2),round(-y,1),int(r.integers(0,360)),round(s,2)]); return True
    q=lambda x,y:np.hypot((x-1)/36,(y-31)/25)
    def spot(w):
        while True:
            x,y=r.uniform(-46,48),r.uniform(-50,62); h=ground(A(x),A(y))[0]; e=-field(A(x,y,h+2.5)[None])[0]
            if e<.6: continue
            if w=='shore' and WATER<h<.0+.25 and q(x,y)<1.25: return x,y
            if w=='wall' and e<5 and h>-.5: return x,y
            if w=='isle' and 4.6<math.hypot(x,y-38)<10 and h>WATER: return x,y
            if w=='any' and h>-.4: return x,y
            if w=='lake' and h<WATER-2 and math.hypot(x,y-38)<27: return x,y
    def many(n,kinds,s0,s1,w,rad,spread,lo,hi,dz=0,water=False):
        c=0
        for _ in range(n*25):
            if c>=n: return
            x,y=spot(w); main=kinds[int(r.integers(len(kinds)))]; m=int(r.integers(lo,hi+1))
            for j in range(m):
                k=1-j/m; s=s0+(s1-s0)*k*r.uniform(.75,1); a=r.uniform(0,6.28); d=spread*math.sqrt(j)*r.uniform(.7,1.2); c+=put(main if r.random()>.14 else kinds[int(r.integers(len(kinds)))],x+d*math.cos(a),y+d*math.sin(a),s,rad*s,dz*s,water)
    many(5,['MossRockA','RockSlabs','BoulderBig'],.35,.62,'wall',5.0,6,1,2,-.9); many(9,['MossRockB','RockBareA','RockBareB'],.4,.9,'shore',2.8,4.5,1,3,-.7); many(4,['MossMound'],.3,.5,'isle',7,6,1,1,-.9)
    for hue,n,w in (('Teal',8,'shore'),('Cyan',8,'wall'),('Teal',7,'wall'),('Cyan',5,'isle'),('Violet',5,'wall'),('Amber',3,'shore'),('Cyan',6,'any')):
        sh=['MushParasol','MushBell','MushTrumpet','MushPuff'][int(r.integers(4))]; many(n,[sh+hue],.45,1.35,w,1.5,2.3,3,6,-.05); many(max(2,n//2),['MushSprout'+hue],.5,.9,w,1.2,1.8,2,4)
    many(2,['MushGiantBellCyan'],.5,.62,'wall',5,8,1,1,-.3); many(1,['MushGiantTeal'],.42,.5,'shore',6,8,1,1,-.3)
    many(13,['Fern','FernBig'],.55,1.05,'isle',2.4,2.6,2,4); many(24,['Fern','FernBig'],.5,1.1,'wall',2.6,3.2,2,5); many(12,['Fern','Clover'],.5,.9,'shore',2.4,2.8,2,3)
    many(9,['FlowersBells','FlowersWhite'],.5,.9,'isle',2.2,2.4,2,4); many(11,['MossPatch'],.4,.8,'any',4.2,4,1,2,.02); many(8,['Pebbles'],.4,.8,'any',2.6,3,1,2); many(6,['Reeds'],.5,.8,'shore',2.2,2.4,2,3)
    many(12,['LilyPads'],.5,1.,'lake',3.6,4,2,4,0,True); many(6,['Lotus'],.7,1.05,'lake',2.8,4,1,3,0,True); return out
CAVEV=[]
def hollow():
    """the way in: a well in the lake bed (bed at 0), roots pour over its rim into the light below"""
    global LIT; LIT=A(0,0,-24); r=np.random.default_rng(3); k=13; V=[]; F=[]; w=r.uniform(.9,1.1,k)
    for z,q in ((.3,11.6),(1.2,9.6),(.9,7.7),(-1.6,6.6),(-6,6.1),(-11,6.5),(-16,5.6)): a=np.arange(k)*6.283/k; q=q*(.55*w+.45*r.uniform(.9,1.12,k)); V.append(np.c_[np.cos(a)*q,np.sin(a)*q,z+r.normal(0,.28,k)-(1.6 if q[0]>10.4 else 0)])
    V=np.vstack(V); n=len(V)//k
    for i in range(n-1):
        for j in range(k): h=(j+1)%k; a,b,c,d=i*k+j,i*k+h,(i+1)*k+h,(i+1)*k+j; F+=[(a,b,c),(a,c,d)] if (i+j)%2 else [(a,b,d),(b,c,d)]
    T=split(V[np.array(F)],3.2); add('E_Rock',T.reshape(-1,3),np.arange(len(T)*3).reshape(-1,3),planar(T,7.)); ROOTS[0]='E_Roots'
    for i,(a,r0) in enumerate(((10,1.25),(66,.8),(118,1.35),(170,.75),(214,1.15),(262,.9),(318,1.3))):
        t=math.radians(a); o=A(math.cos(t),math.sin(t),0); s=A(-o[1],o[0],0)*(1 if i%2 else -1); P=[]
        for d,b,z,f in ((21,5.5,-1.8,.16),(16.5,3.2,.2,.5),(12.6,1.2,1.5+r0*.9,.85),(8.6,-.2,1.9+r0*.8,1.),(5.7,-1.6,-2.2,.95),(4.9,-3.4,-7.5,.8),(4.4,-5.2,-14,.6)): q=o*d+s*b; P.append((q[0],q[1],z,r0*f))
        root(P,3000+i*17,3,i%2==0 or i==5,True)
def build():
    bpy.ops.wm.read_factory_settings(use_empty=True); shell(); print('shell',flush=True); info=stones(); roots(); worms(); print('bake',flush=True); obs=objects(bake()); CAVEV[:]=VPOS; o=measure(info); json.dump(o,open(W+'/cave.json','w')); MESH.clear(); VPOS.clear(); hollow(); obs+=objects(bake())
    q=.2
    for n,o in (('RefO',(0,0,0)),('RefX',(40,0,0)),('RefY',(0,40,0))): me=bpy.data.meshes.new(n); me.from_pydata([(A(*o)+A(*v)*q).tolist() for v in ((1,1,1),(1,-1,-1),(-1,1,-1),(-1,-1,1))],[],[(0,1,2),(0,3,1),(0,2,3),(1,3,2)]); me.uv_layers.new(name='UVMap'); m=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(m); obs.append(m)
    bpy.ops.wm.save_as_mainfile(filepath=W+'/cave.blend'); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.export_scene.fbx(filepath=W+'/Cave2.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',colors_type='SRGB',prioritize_active_color=True,add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
VIEW={'in':((0,-44,5.5),(0,20,9)),'mid':((6,-14,5.5),(-1,38,12)),'isle':((-2,24,5),(1,40,8)),'back':((4,44,7),(0,-20,8)),'left':((20,2,5.5),(-34,22,8)),'up':((0,2,3),(0,34,40)),'top':((0,8,150),(0,8.1,0)),'hole':((900,-22,12),(900,0,-2))}
def tile():
    """stone tile: broken planes in two sizes, hairline cracks; grey, mean .80"""
    from PIL import Image
    S=1024; g=np.stack(np.meshgrid(np.arange(S)/S,np.arange(S)/S,indexing='ij'),-1).reshape(-1,2); r=np.random.default_rng(8); v=np.zeros(S*S)
    for n,am,cr in ((26,.075,.07),(130,.045,.03)):
        s=r.random((n,2)); al=np.concatenate([s+A(i,j) for i in (-1,0,1) for j in (-1,0,1)]); d,i=cKDTree(al).query(g+.012*np.sin(g[:,::-1]*6.283*3+1),k=2); c=i[:,0]%n; sl=r.normal(0,1,(n,2)); v+=am*(r.uniform(-1,1,n)[c]+np.einsum('ij,ij->i',g-al[i[:,0]],sl[c])*math.sqrt(n)*.9)-cr*np.exp(-(d[:,1]-d[:,0])*math.sqrt(n)*22)
    v=v.reshape(S,S)+.012*r.normal(size=(S,S)); v=v-v.mean()+.80; Image.fromarray((np.clip(np.stack([v,v*1.0,v*1.005],-1),0,1)*255).astype('uint8')).save(W+'/StoneTile.png')
def shot(v):
    bpy.ops.wm.open_mainfile(filepath=W+'/cave.blend'); sc=bpy.context.scene; VC=((52,208,188),(54,206,200),(58,204,214),(66,202,228),(78,200,240),(92,192,250),(112,180,255),(134,168,255),(154,160,255),(174,156,255))
    for o in bpy.data.objects:
        n=o.name; o.location.x=900*(n[:2]=='E_'); m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); u=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],u.inputs[0]); o.data.materials.append(m); m.use_backface_culling=True
        if 'Vein' in n: e.inputs[0].default_value=(*[(x/255)**2.2 for x in VC[int(n[-2:])-1]],1); continue
        if n[:4]=='Worm': e.inputs[0].default_value=(.4,.95,.9,1); continue
        c=t.nodes.new('ShaderNodeVertexColor'); c.layer_name='Col'; x=t.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; g=.62 if 'Roots' not in n and n!='Twigs' else .27; x.inputs[7].default_value=(g,g,g*1.03,1); t.links.new(c.outputs[0],x.inputs[6]); t.links.new(x.outputs[2],e.inputs[0])
    me=bpy.data.meshes.new('w'); me.from_pydata([(-50,-70,WATER),(50,-70,WATER),(50,66,WATER),(-50,66,WATER)],[],[(0,1,2,3)]); o=bpy.data.objects.new('w',me); sc.collection.objects.link(o); m=bpy.data.materials.new('w'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.01,.06,.09,1); b.inputs['Roughness'].default_value=.08; b.inputs['Alpha'].default_value=.72; me.materials.append(m)
    for d in json.load(open(W+'/cave.json'))['dress']:
        if v=='top' or d[0] in('LilyPads',): continue
        col={'Teal':(.05,.75,.6),'Cyan':(.1,.6,.9),'olet':(.45,.3,.9),'mber':(.95,.55,.15)}.get(d[0][-4:],(.06,.12,.04)); bpy.ops.mesh.primitive_cone_add(vertices=6,radius1=1.3*d[5],depth=(4 if 'Giant' not in d[0] else 18)*d[5],location=(d[1],-d[3],d[2]+(2 if 'Giant' not in d[0] else 9)*d[5])); o=bpy.context.object; m=bpy.data.materials.new('d'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(*col,1); m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=.7; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0,0,0,1); o.data.materials.append(m)
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); p,l=VIEW[v]; co.location=p; co.rotation_euler=(Vector(l)-Vector(p)).to_track_quat('-Z','Y').to_euler(); c.lens=20 if v!='top' else 32; c.clip_end=500; sc.camera=co
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.01,.02,.03,1); sc.render.engine='CYCLES'; sc.cycles.samples=10; sc.cycles.max_bounces=3; sc.cycles.use_denoising=False; sc.view_settings.view_transform='Standard'; sc.render.resolution_x,sc.render.resolution_y=1200,700; sc.render.filepath=f'{W}/{v}.png'; bpy.ops.render.render(write_still=True)
if __name__=='__main__': tile() if sys.argv[1]=='tile' else build() if sys.argv[1]=='build' else [shot(v) for v in sys.argv[2:]]
