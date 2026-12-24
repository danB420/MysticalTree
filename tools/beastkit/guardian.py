"""Ancient Guardian: a forest colossus grown out of twisted roots, bark-stone and moss, one sweeping branch horn from the brow."""
from bk import *
b=Beast('AncientGuardian'); rng=np.random.default_rng(4)
B=b.part('Body',(0,0,14)); H=b.part('Head',(0,3.6,26.0),'Body'); J=b.part('Jaw',(0,5.6,24.6),'Head'); O=b.part('Horn',(0,6.6,29.4),'Head')
SH,EL,HP_,KN=(8.8,-.4,25.0),(12.3,-1.0,16.2),(3.5,-.3,13.4),None
for s,k in ((-1,'L'),(1,'R')):
    b.part('Arm'+k,(s*SH[0],SH[1],SH[2]),'Body','B'); b.part('Forearm'+k,(s*EL[0],EL[1],EL[2]),'Arm'+k,'B'); b.part('Leg'+k,(s*HP_[0],HP_[1],HP_[2]),'Body','B')
b.part('Moss',(0,0,14),'Body','C'); b.part('Vines',(0,0,14),'Body','C'); b.part('Core',(0,4.2,19.4),'Body','A'); b.part('GlowVeins',(0,0,14),'Body','Glow'); b.part('Eyes',(0,3.6,26.0),'Head','Glow')
BARK,STONE,PALE,HOLLOW,CLAW,MOSS,MOSS2,LEAF,VINE,FACE,HORN,MUSH=range(12)
def bundle(S,P,n,off,r,twist=1.,k=.35,seed=0,core=.8,ph=0.,mirror=False):
    """a limb: core plus n strands winding round it. P rows x,y,z,R"""
    q=spl(P,14); g=np.random.default_rng(seed); T=nz(np.gradient(q[:,:3],axis=0)); e=A(1,0,0) if abs(T[0,0])<.8 else A(0,1,0); E=[]
    for t in T: e=nz(e-t*e.dot(t)); E.append(e)
    E=np.array(E); N=np.cross(T,E); S.add(tube(np.c_[q[::2,:3],q[::2,3]*core]),k,mirror)
    for i in range(n):
        a0=ph+2*math.pi*i/n+g.normal(0,.15); a=a0+twist*np.linspace(0,1,14)+.18*np.sin(np.linspace(0,5,14)+i*2); o=off*g.uniform(.9,1.1); c=q[:,:3]+(E*np.cos(a)[:,None]+N*np.sin(a)[:,None])*(q[:,3]*o)[:,None]; S.add(tube(np.c_[c,q[:,3]*r*g.uniform(.78,1.2)]),k*.5,mirror)
def M(S,b0): return b0
# --- torso ---------------------------------------------------------------------------------------------------------------
S=Sdf(); S.add(ell((0,-.3,13.8),(4.3,3.1,2.7))).add(ell((0,-.2,17.2),(3.9,2.9,3.2)),1.).add(ell((0,.5,22.6),(6.6,4.2,4.6)),1.2).add(ell((0,-2.3,25.2),(6.4,3.9,3.8),.15),.8).add(ell((6.0,-.6,25.4),(3.3,3.3,2.9)),.6,True)
S.add(cone((0,2.0,25.4),(0,5.6,27.4),3.0,2.2),.6)
S.add(ell((2.9,3.4,23.3),(2.7,1.5,2.1),.2),.35,True)                         # chest slabs
for i,(P,r) in enumerate((([(5.6,2.4,25.6),(5.4,3.9,22.6),(3.9,4.0,19.2),(2.2,3.3,16.0),(1.6,2.9,13.2)],.95),([(6.9,.6,24.6),(6.2,2.2,20.8),(4.6,2.1,17.2),(3.6,1.6,13.6)],.85),([(6.2,-2.6,25),(5.8,-2.0,20.5),(4.1,-1.7,16.5),(3.4,-1.4,13)],1.0),([(3.2,-5.2,26.0),(3.4,-4.6,21.5),(2.2,-3.0,17),(1.8,-2.8,13.4)],1.05),([(.8,4.3,24.6),(1.9,4.7,22.2),(2.5,4.5,19.6),(1.5,4.0,17.0),(.4,3.4,14.4)],.62))):
    q=spl(P,9); S.add(tube(np.c_[q,r*np.linspace(1,.75,9)]),.3,True)
for P,r in (([(-3.6,3.6,17.6),(-1,3.9,16.4),(2,3.5,15.2),(4.3,1.2,14.0)],.6),([(-4.2,2.0,14.6),(-1.4,3.6,14.4),(1.6,3.6,13.2),(4.0,1.6,12.2)],.7),([(3.9,2.4,18.4),(1.2,3.8,17.6),(-1.8,3.6,15.6),(-4.0,1.2,12.6)],.5)): q=spl(P,8); S.add(tube(np.c_[q,np.full(8,r)]),.2)
S.add(ell((0,5.0,19.5),(1.75,2.2,2.2)),.3,cut=True)
bV,bF=S.mesh((-10.5,-8,9),(10.5,9,31),.22,2300); b.add(B,(bV,bF),BARK)
# loin roots hanging off the hips
for i,(x,y,L) in enumerate(((0,3.0,5.2),(1.3,2.8,4.4),(-1.3,2.8,6.0),(2.4,2.4,3.2),(-2.5,2.3,3.6),(0,-3.0,5.5),(1.5,-2.9,4.2),(-1.6,-2.8,4.9))):
    s=1 if y>0 else -1; b.add(B,loft([(x,y-.5*s,14.4,.62),(x*1.05,y+.35*s,12.8,.60),(x*1.1+.2,y+.3*s,14-L*.62,.42),(x*1.0-.25,y+.5*s,14-L,.16)],5,i,.1),BARK)
# ribs of root over the hollow
for i,P in enumerate(([(-3.0,3.9,21.9,.5),(-1.5,5.5,21.2,.42),(.4,6.0,20.6,.34),(1.9,5.3,20.9,.26),(2.9,4.1,21.6,.2)],[(3.0,3.9,19.0,.5),(1.6,5.5,18.9,.42),(-.2,6.0,18.3,.34),(-1.7,5.2,17.6,.26),(-2.7,3.9,16.9,.2)])): b.add(B,loft(spl(P,7),5,40+i,.08),PALE)
# --- stones ---------------------------------------------------------------------------------------------------------------
def stone(k,c,r,seed,rot,mirror=False,n=15): b.add(k,rock(c,r,seed,n,rot),STONE,mirror)
stone(B,(4.6,-3.6,27.6),(2.6,2.2,1.1),1,(.35,.35,.2),True); stone(B,(1.2,-5.1,26.6),(2.3,1.3,2.0),2,(.5,0,.1)); stone(B,(-1.8,-5.3,23.4),(1.9,1.0,1.8),3,(.2,0,-.2)); stone(B,(2.4,-4.7,21.6),(1.6,.9,1.7),5,(.1,0,.3))
stone(B,(4.1,4.1,24.4),(1.9,.75,1.5),6,(-.25,.1,-.35),True); stone(B,(4.7,3.1,20.5),(1.0,.7,1.5),7,(-.1,0,-.5),True); stone(B,(0,3.5,15.4),(1.5,.7,1.2),8,(0,0,0))
# --- legs --------------------------------------------------------------------------------------------------------------------
L=Sdf(); bundle(L,[(3.3,-.3,14.4,2.7),(4.1,1.3,10.8,2.75),(5.0,1.9,7.4,2.15),(5.0,.2,4.2,1.9),(4.9,-.5,1.7,2.4)],6,.80,.42,1.7,.22,11,.80)
L.add(ell((4.9,.2,1.0),(2.3,2.5,1.15)),.5)
toes=[(4.0,2.0,3.2,5.3),(5.0,2.4,5.1,5.9),(6.1,1.9,7.1,4.7),(6.6,.2,8.4,1.4),(3.2,.6,1.9,2.2),(5.2,-1.8,5.6,-4.6),(3.8,-1.6,2.9,-3.6)]
for i,(x,y,X,Y) in enumerate(toes): L.add(tube([(x,y,1.7,1.0),((x+X)/2,(y+Y)/2,1.15,.86),(X,Y,.35,.42)]),.25)
lV,lF=L.mesh((-.2,-6,-.8),(9.6,7,17.6),.17,1250); lV[:,2]=np.maximum(lV[:,2],0.)
# --- arms --------------------------------------------------------------------------------------------------------------------
Ar=Sdf(); bundle(Ar,[(7.4,-.4,25.4,2.4),(9.7,-.6,24.0,3.0),(11.6,-1.2,20.0,2.3),(12.3,-1.4,17.2,1.8),(12.4,-1.0,15.4,1.6)],6,.80,.42,1.6,.22,21,.80); aV,aF=Ar.mesh((3.5,-5,12.5),(16,4.5,29.5),.17,1050)
Fo=Sdf(); bundle(Fo,[(12.1,-1.4,17.5,1.6),(12.5,-1.2,15.6,2.2),(12.9,.2,12.0,2.95),(12.5,1.6,8.6,2.25),(12.1,2.1,6.6,1.8)],7,.80,.40,2.0,.22,31,.80); Fo.add(ell((12.0,2.4,5.6),(2.1,1.7,1.7)),.5)
fing=[[(11.0,3.4,5.3),(10.4,4.6,3.6),(10.3,4.3,1.9),(10.5,3.4,.7)],[(12.1,3.7,5.0),(12.0,5.1,3.1),(12.0,4.8,1.3),(12.0,3.8,.2)],[(13.1,3.4,5.1),(13.6,4.6,3.2),(13.7,4.3,1.5),(13.5,3.4,.4)],[(13.8,2.4,5.6),(14.9,3.0,3.9),(15.1,2.7,2.3),(14.9,2.0,1.2)],[(10.4,1.9,5.9),(9.2,2.4,4.6),(8.9,3.0,3.2),(9.3,3.4,2.1)]]
for f in fing: Fo.add(tube([(*p,r) for p,r in zip(f,(.88,.80,.66,.42))]),.18)
fV,fF=Fo.mesh((7,-5,-.6),(17,7,19.6),.16,1500)
# occlusion field
half=lambda f:(lambda p:np.minimum(f(p),f(p*A(-1,1,1)))); hs=ell((0,5.4,26.8),(3,3.6,3.4)); ho=lambda p:np.minimum.reduce([S(p),half(L)(p),half(Ar)(p),half(Fo)(p),hs(p)]); b.occ.append(Grid(ho,(-19,-11,-1.5),(19,12,34),.27))
def P2(k,vf,tag,s): b.add(k,vf if s>0 else mir(*vf),tag)
for s,k in ((1,'R'),(-1,'L')):
    P2('Leg'+k,(lV,lF),BARK,s); P2('Arm'+k,(aV,aF),BARK,s); P2('Forearm'+k,(fV,fF),BARK,s)
    P2('Leg'+k,rock((5.1,3.9,7.6),(1.6,.8,1.8),41,14,(-.1,0,-.15)),STONE,s); P2('Leg'+k,rock((5.9,.9,10.8),(.8,1.6,1.9),42,14,(0,.12,.1)),STONE,s)
    P2('Arm'+k,rock((10.7,-.6,26.0),(2.7,2.7,1.4),43,18,(.05,.55,.1)),STONE,s); P2('Arm'+k,rock((12.7,-.6,23.3),(1.0,2.2,1.9),44,15,(0,.35,0)),STONE,s); P2('Arm'+k,rock((13.1,-1.0,20.0),(.8,1.6,1.6),48,14,(0,.25,0)),STONE,s)
    P2('Forearm'+k,rock((14.6,-.3,13.0),(1.0,1.9,2.4),45,16,(.2,-.02,0)),STONE,s); P2('Forearm'+k,rock((14.1,1.6,8.6),(.9,1.5,1.6),46,14,(.3,-.2,0)),STONE,s); P2('Forearm'+k,rock((12.2,-2.6,16.6),(1.3,.9,1.5),47,14,(.2,0,0)),STONE,s)
    P2('Forearm'+k,rock((12.2,3.5,6.0),(1.7,.8,.9),49,14,(-.4,0,0)),STONE,s)
    for i,f in enumerate(fing): p,q=A(*f[-2]),A(*f[-1]); d=nz(q-p); P2('Forearm'+k,loft([(*(q-d*.3),.40),(*(q+d*.5),.30),(*(q+d*1.05+A(0,-.15,0)),.07)],5,i),CLAW,s)
    # broken branch stubs on the shoulders and elbow
    P2('Arm'+k,loft([(10.4,-2.2,25.6,.7),(11.6,-3.4,27.6,.5),(12.2,-4.0,29.3,.34),(13.4,-4.2,30.4,.12)],5,60,.08),HORN,s); P2('Arm'+k,loft([(11.8,-3.6,28.1,.36),(11.4,-4.6,29.4,.24),(11.6,-5.2,30.6,.08)],5,61,.08),HORN,s)
    P2('Forearm'+k,loft([(12.6,-2.2,15.4,.6),(13.4,-4.0,16.0,.42),(13.6,-5.6,17.2,.12)],5,62,.08),HORN,s)
# --- head: a weathered wooden face, planes placed by hand ----------------------------------------------------------------------
HO,HS=A(0,9.0,24.3),1.06; q=lambda *p:tuple(HO+A(*p)*HS)
HP=dict(FT=(0,-1.2,5.1),BR=(0,-.35,3.95),NB=(0,-.55,3.05),NT=(0,.15,1.55),NU=(0,-.35,1.0),UL=(0,-.35,.5),ML=(0,-.65,.06),CR=(0,-3.2,6.0),OC=(0,-5.4,4.6),NK=(0,-5.6,1.2),PB=(0,-3.4,.4),
 br1=(.95,-.30,3.55),br2=(2.45,-1.05,3.95),br3=(3.15,-2.2,3.75),bt1=(1.0,-.75,4.55),bt2=(2.35,-1.6,4.85),s1=(.62,-1.15,2.95),s2=(1.55,-1.65,3.15),s3=(2.55,-2.1,3.0),s4=(1.6,-1.55,2.15),
 ns=(.72,-.55,1.35),ch1=(1.35,-.75,1.95),ch2=(2.85,-1.55,2.15),ch3=(2.95,-2.5,.9),lc=(1.85,-1.10,-.42),tp=(3.2,-3.3,3.7),cs=(2.0,-3.4,5.5),bs=(2.7,-4.9,3.4),bb=(2.4,-5.0,1.0),jc=(2.4,-3.1,-.2))
HF='FT BR br1 bt1|bt1 br1 br2 bt2|BR NB s1 br1|br1 s1 s2 br2|br2 s2 s3 br3|bt2 br2 br3 tp|s1 s4 s3 s2|NB NT ns s1|s1 ns ch1 s4|NT NU ns|NU UL lc ns|ns lc ch1|ch1 lc ch3 ch2|s4 ch1 ch2 s3|s3 ch2 br3|br3 ch2 ch3 tp|UL ML lc|ML lc jc PB|lc ch3 jc|CR FT bt1 bt2 cs|bt2 tp cs|cs tp bs|CR cs bs OC|tp ch3 bb bs|OC bs bb NK|ch3 jc bb|jc PB NK bb'
names=HF.split('|'); hV,hF,hg=cage(HP,HF,HO,HS); tag=np.full(len(hF),FACE)
for i,n in enumerate(names):
    if n in ('s1 s4 s3 s2','br1 s1 s2 br2','br2 s2 s3 br3') or 'PB' in n: tag[hg==i]=HOLLOW
b.add(H,(hV,hF),tag)
def hit(d,cen=A(0,-2.6,2.7)):
    d=nz(A(*d)); o=HO+cen*HS; t=hV[hF]; e,g_=t[:,1]-t[:,0],t[:,2]-t[:,0]; h=np.cross(d,g_); det=(e*h).sum(1); det=np.where(abs(det)<1e-9,1e-9,det); s_=o-t[:,0]; u=(s_*h).sum(1)/det; q_=np.cross(s_,e); v=(q_@d)/det; w=(g_*q_).sum(1)/det; ok=(u>-.01)&(v>-.01)&(u+v<1.01)&(w>0); return o+d*(w[ok].max() if ok.any() else 3)
# directions from the middle of the skull: every root starts under the horn
for D,r0,r1 in (([(.10,1,1.05),(.55,1,.95),(1.0,.55,.72),(1.25,.1,.45),(1.2,-.1,-.15),(1.0,.0,-.8)],.62,.24),([(.15,.9,1.2),(.7,.4,1.3),(1.1,-.3,.9),(1.2,-.8,.3)],.55,.2),([(.05,.7,1.3),(.35,-.1,1.4),(.6,-1,1.0)],.55,.22),([(.12,1,.9),(.20,1,.35),(.32,1,-.1),(.62,1,-.35),(.95,.75,-.45)],.36,.13)):
    q_=spl([hit(d) for d in D],2*len(D)+1); b.add(H,loft(np.c_[q_,np.linspace(r0,r1,len(q_))*HS],5,int(r0*100),.08),HORN,True)
b.add(H,rock(q(1.95,-2.6,5.35),(1.05,1.2,.45),71,13,(.3,.5,0)),STONE,True); b.add(H,rock(q(3.0,-2.35,1.5),(.5,.9,.85),72,13,(0,.1,.2)),STONE,True)
# eyes: slanted slits deep in the sockets
def eye():
    a,c,d,e=[A(*HP[k]) for k in ('s1','s2','s3','s4')]; n=nz(np.cross(d-a,e-c)); n=n*np.sign(n[1]); m=(a+c+d+e)/4+n*.06-A(.0,0,.02); u=nz(d-a); v=np.cross(n,u); v=v*np.sign(v[2]); R_=[(-.62,-.12),(-.2,.12),(.35,.20),(.66,.12),(.35,-.14),(-.15,-.26)]
    V=[m+u*x+v*y for x,y in R_]+[m+n*.16+v*-.02,m-n*.1]; k=len(R_); F=[]
    for i in range(k): j=(i+1)%k; F+=[(i,j,k),(j,i,k+1)]
    V=np.array([HO+p*HS for p in V]); F=np.array(F); 
    if norms(V,F[:1])[0]@n<0: F=F[:,::-1]
    return V,F
b.add('Eyes',eye(),0,True)
# --- jaw with a beard of roots
JP=dict(JF=(0,-.75,.05),JC=(0,-.35,-1.45),JU=(0,-1.5,-2.0),JB=(0,-3.6,-1.2),JT=(0,-3.6,-.05),a1=(.9,-.95,.0),a2=(1.75,-1.35,-.44),a3=(2.35,-2.7,-.30),a4=(2.2,-3.6,-.05),b1=(.70,-.55,-1.35),b2=(1.45,-1.3,-1.45),b3=(2.15,-2.7,-1.2),b4=(2.0,-3.6,-1.0))
jV,jF,jg=cage(JP,'JF a1 b1 JC|JC b1 b2 JU|JU b2 b3 JB|a1 a2 b2 b1|a2 a3 b3 b2|a3 a4 b4 b3|b3 b4 JB|JF a1 a2 JT|a2 a3 JT|a3 a4 JT|JT a4 b4 JB',HO,HS); b.add(J,(jV,jF),np.where(np.isin(jg,(7,8,9)),HOLLOW,FACE))
for i,(x,y,l) in enumerate(((.15,-1.0,3.4),(1.05,-1.2,2.1),(-.95,-1.1,2.7),(1.85,-1.7,2.6),(-1.8,-1.7,1.7),(2.25,-2.7,1.6),(-2.2,-2.7,2.5),(.6,-1.9,2.3),(-.5,-2.0,2.9))):
    k=(-1)**i; b.add(J,loft([(*q(x,y-.1,-.5),.52),(*q(x*1.03,y+.12,-1.3),.46),(*q(x+.18*k,y+.02,-1.2-l*.45),.30),(*q(x-.05*k,y-.25,-1.2-l*.8),.18),(*q(x+.25*k,y-.2,-1.2-l),.05)],5,80+i,.10),HORN if i%2 else FACE)
for i,(x,y,z_,l,w) in enumerate(((.55,-.42,-1.2,1.9,.75),(-.5,-.42,-1.2,2.3,.75),(1.15,-.85,-1.0,3.2,.8),(-1.2,-.85,-1.0,3.6,.8),(1.75,-1.45,-.75,3.8,.85),(-1.75,-1.45,-.75,3.3,.85),(2.2,-2.3,-.5,3.0,.8),(-2.2,-2.3,-.5,3.5,.8),(0,-.5,-1.35,1.5,.8),(.9,-1.5,-1.5,2.6,.8),(-.9,-1.5,-1.5,2.9,.8))): b.add(J,shard(q(x,y,z_),q(x*1.08,y+.05,z_-l),(x*.5,1,.1),w,.26),(MOSS,MOSS2,HORN)[i%3] if i<8 else FACE)
# --- horn: one great branch out of the brow, forked, sweeping back and up --------------------------------------------------------
def limb(k,P,n,sides,seed,tag=HORN,jit=.07): b.add(k,loft(spl(P,n),sides,seed,jit),tag)
b0=q(0,-.75,4.55)
limb(O,[(b0[0],b0[1]-.9,b0[2]-1.0,1.75),(0,8.3,29.7,1.62),(.5,8.7,31.4,1.32),(2.2,7.9,33.0,1.16),(5.2,5.8,34.0,1.02),(8.2,3.9,35.6,.82),(10.0,3.1,38.0,.56),(10.2,3.7,40.6,.14)],14,7,1)
limb(O,[(.5,8.6,31.2,1.1),(-.9,7.8,33.0,.84),(-2.9,6.0,34.2,.64),(-4.3,4.4,35.8,.42),(-4.6,3.6,37.4,.10)],8,6,2)
for i,P in enumerate(([(2.4,7.5,33.3,.62),(2.9,8.0,35.2,.46),(2.5,7.8,37.0,.30),(3.1,7.4,38.6,.08)],[(5.3,5.8,34.0,.62),(7.4,6.8,34.2,.42),(9.2,7.0,35.4,.26),(10.0,6.8,36.9,.07)],[(7.4,4.4,35.1,.55),(6.7,2.6,37.0,.38),(6.5,1.6,39.2,.10)],[(9.4,3.4,37.0,.46),(11.4,3.4,37.8,.28),(12.6,3.8,39.3,.07)],[(-2.5,6.4,34.4,.44),(-3.6,7.2,35.6,.30),(-3.8,7.3,37.2,.08)],[(-3.9,4.7,35.7,.38),(-5.8,4.2,36.1,.24),(-7.0,4.3,37.2,.07)],[(2.7,7.95,35.6,.3),(1.5,8.2,36.6,.2),(1.2,8.2,37.8,.06)])): limb(O,P,5,5,10+i)
tips=[(10.2,3.7,40.4),(-4.6,3.6,37.3),(3.1,7.4,38.4),(10.0,6.8,36.8),(6.5,1.6,39.1),(12.5,3.8,39.2),(-3.8,7.3,37.0),(-6.9,4.3,37.1),(1.2,8.2,37.7),(9.0,7.0,35.4),(-5.6,4.2,36.0),(11.3,3.4,37.9),(10.2,3.2,38.6)]
for t in tips:
    for j in range(5):
        a=rng.uniform(0,6.28); d=A(math.cos(a),math.sin(a),rng.uniform(-.2,.9)); b.add(O,leaf(A(*t)-A(0,0,rng.uniform(0,.7)),d,A(0,0,1)+d*.2,rng.uniform(1.2,1.9),rng.uniform(.7,1.0)),LEAF)
# --- moss mantle, tufts, vines ------------------------------------------------------------------------------------------------------
def blades(k,c,n,sel,count,L,w,tag,seed):
    g=np.random.default_rng(seed); ix=np.where(sel)[0]
    for i in g.choice(ix,min(count,len(ix)),replace=False):
        d=nz(A(0,0,-1)+n[i]*(A(0,0,-1)@n[i])*-1.+g.normal(0,.18,3)); l=L*g.uniform(.7,1.3); b.add(k,shard(c[i]+n[i]*.25-d*l*.35,c[i]+n[i]*.18+d*l*.75,n[i],w*g.uniform(.8,1.2),.26),tag if g.random()<.6 else MOSS2)
c=bV[bF].mean(1); n=norms(bV,bF); wn=vnoise(c,3.,7); m=((n[:,2]>.30)&(c[:,2]>22.8)&(c[:,1]<4.2)&(wn+.45*n[:,2]>.52)); b.add('Moss',shell(bV,bF,m,.42,.5,3),MOSS)
E={}
rimsel=m&((n[:,2]<.75)); blades('Moss',c,n,rimsel,95,2.6,.85,MOSS,5); blades('Moss',c,n,(c[:,2]>21)&(n[:,2]>-.1)&(n[:,2]<.4)&(c[:,1]<1)&(c[:,2]>23.5),45,2.8,.9,MOSS2,6)
b.add('Moss',shell(bV,bF,(n[:,2]>.35)&(c[:,2]<17)&(c[:,2]>12),.25,.2,4),MOSS)
def mossy(k,V,F,zmin,cut,th,seed,count,L):
    c_=V[F].mean(1); n_=norms(V,F); m_=(n_[:,2]>cut)&(c_[:,2]>zmin)&(vnoise(c_,1.7,seed)>.38)
    if m_.sum()<2: return
    v,f=shell(V,F,m_,th,.25,seed); g=np.random.default_rng(seed); T=[(v,f,MOSS)]
    for i in g.choice(np.where(m_)[0],min(count,m_.sum()),replace=False): d=nz(A(0,0,-1)+n_[i]*n_[i][2]+g.normal(0,.2,3)); l=L*g.uniform(.7,1.3); T.append((*shard(c_[i]+n_[i]*.2-d*l*.3,c_[i]+n_[i]*.1+d*l*.7,n_[i],.6*g.uniform(.8,1.2),.2),MOSS2))
    for v,f,t in T:
        for s,kk in ((1,'R'),(-1,'L')): P2(k+kk,(v,f),t,s)
mossy('Arm',aV,aF,20,.35,.32,3,16,1.9); mossy('Forearm',fV,fF,9.5,.25,.26,5,12,1.5); mossy('Leg',lV,lF,.5,.45,.22,6,12,1.1)
rk=rock((10.7,-.6,26.0),(2.7,2.7,1.4),43,18,(.05,.55,.1)); mossy('Arm',*rk,24,.55,.34,9,9,2.2)
def vine(k,p,L,seed,s=1,out=(0,0,0),lv=1.):
    g=np.random.default_rng(seed); p=A(*p); n=max(4,int(L/1.3)); w=g.uniform(0,6); Q=[(*(p+A(*out)*(1-math.exp(-i*.9))*.8+A(.22*math.sin(w+i*.9),.22*math.cos(w+i*1.1),-L*i/(n-1))),.16*(1-.6*i/(n-1))) for i in range(n)]; f=(lambda vf:vf if s>0 else mir(*vf)); b.add(k,f(loft(Q,4,seed)),VINE)
    for i in range(1,n):
        for j in range(2): a=g.uniform(0,6.28); d=A(math.cos(a),math.sin(a),-.65); t=g.random(); at=A(*Q[i][:3])*(1-t)+A(*Q[i-1][:3])*t; b.add(k,f(leaf(at,d,A(math.cos(a),math.sin(a),.9),g.uniform(.75,1.15)*lv,g.uniform(.42,.62)*lv)),LEAF)
for i,(x,y,z,L) in enumerate(((6.9,2.6,24.6,6.2),(5.6,3.9,23.4,4.4),(-6.6,2.9,24.4,7.4),(-5.0,4.2,23.2,3.6),(3.9,-6.0,25,9.5),(1.4,-6.4,25,7.5),(-1.0,-6.4,25.2,10.5),(-3.4,-6.1,25,8.0),(5.9,-5.2,25,6.5),(-5.8,-5.3,25,7.6),(7.8,-1.4,23.0,5.6),(-7.8,-1.2,23.0,4.6),(2.9,3.0,14.6,4.0),(-2.8,2.9,14.4,5.0),(-4.2,.6,14.2,4.4),(4.3,.4,14.2,3.4))): vine('Vines',(x,y,z),L,200+i,1,(np.sign(x)*.4,np.sign(y)*.6,0))
for s,k in ((1,'R'),(-1,'L')):
    for i,(x,y,z,L) in enumerate(((12.6,1.5,23.4,4.8),(12.9,-2.6,22.6,6.0),(11.4,1.8,22.2,3.2))): vine('Arm'+k,(x,y,z),L*(1 if s>0 else .8),300+i+(s>0)*10,s,(.4,.2*np.sign(y),0))
    for i,(x,y,z,L) in enumerate(((14.4,1.2,11.4,3.6),(12.2,-2.4,13.2,4.6))): vine('Forearm'+k,(x,y,z),L,330+i+(s>0)*10,s,(.3,-.1,0))
for i in (4,5): vine('Horn',((5.4,5.2,34.2),(-3.4,5.4,35.0))[i-4],(3.4,2.6)[i-4],400+i,1)
# --- core and veins ---------------------------------------------------------------------------------------------------------------------
C=Sdf().add(ell((0,4.1,19.5),(1.45,1.25,1.8))).add(ell((.55,4.0,20.3),(.75,.8,.8)),.3).add(ell((-.6,4.0,20.2),(.7,.8,.75)),.3).add(cone((0,4.0,18.6),(0,4.2,17.3),.6,.15),.3); cV,cF=C.mesh((-3,1.5,16.5),(3,6.5,22.5),.1,130); b.add('Core',(cV,cF),MUSH)
from shapely.geometry import LineString
from shapely.ops import unary_union
def crack(P,w0,w1,g):
    P=np.array(P,float); o=[]
    for i in range(len(P)-1):
        a,c_=P[i],P[i+1]; mid=(a+c_)/2+g.normal(0,.10*np.linalg.norm(c_-a),2); w=w0+(w1-w0)*i/(len(P)-1); o+=[LineString([a,mid,c_]).buffer(w/2,cap_style=3,join_style=2,mitre_limit=2)]
    return o
g=np.random.default_rng(3); fr=[[(2.0,20.4),(3.0,21.4),(3.3,22.8),(4.6,23.9),(5.0,25.2)],[(3.0,21.4),(4.3,21.4),(5.2,20.6)],[(2.0,18.6),(2.7,17.4),(2.4,15.8),(3.1,14.4)],[(2.7,17.4),(3.7,16.6)],[(1.4,21.7),(1.5,23.2),(.9,24.6)]]; poly=[]
for P in fr:
    for s in (1,-1): poly+=crack([(x*s*g.uniform(.93,1.07),z+g.uniform(-.3,.3)*(i>0)) for i,(x,z) in enumerate(P)],.30,.10,g)
poly=unary_union(poly); b.add('GlowVeins',decal(bV,bF,poly,(0,4.0,0),(-1,0,0),(0,0,1),.06,3.4),0)
bk=[[(0,14.5),(.3,17),(-.3,19.2),(.2,21.6),(0,23.6)],[(.0,18.6),(1.6,20.2),(2.6,22.4)],[(0,17),(-1.7,18.6),(-2.7,20.8)]]; pb=unary_union(sum([crack(P,.32,.10,g) for P in bk],[])); b.add('GlowVeins',decal(bV,bF,pb,(0,-3.4,0),(1,0,0),(0,0,1),.06,3.),0)
# --- paint --------------------------------------------------------------------------------------------------------------------------------
from shapely import distance as sd, points as spts
rp={BARK:R('3a2920 6d5039 a07d59'),STONE:R('4b4842 7f796c b1aa98'),PALE:R('5a4636 8d7358 bfa27c'),HOLLOW:R('130d0b 221813 3a2a20'),CLAW:R('241c19 463831 74614f'),MOSS:R('333f1d 58682f 86964a'),MOSS2:R('3d4a22 6b7c38 9bab58'),LEAF:R('3c5a26 648a3a 9cbc5a'),VINE:R('33281c 54452c 7a6843'),FACE:R('46372c 7d6550 b09475'),HORN:R('4d3a2b 86684b bf9d74'),MUSH:R('b0601c ee9a34 ffd488')}
AMB=hexc('f2b04a')
def colour(P,C,N,tag,part):
    k=len(P); out=np.empty((k,3,3)); flat=np.zeros(k); Q=P*.7+C*.3
    for t,r in rp.items(): out[tag==t]=r
    lim=part!='Body'; wood=(tag==BARK)|(tag==FACE)|(tag==PALE)
    v=vnoise(C,2.2,5); out[wood&(v>.60)]=R('453930 7b6a59 ad9a82')                                     # weathered, greyer bark
    out[wood&(v<.30)]=R('30241d 594433 85694d')
    ms=(tag==BARK)&(N[:,2]>.30)&(vnoise(Q,1.6,7)>.46); out[ms]=rp[MOSS]
    ms=(tag==STONE)&(N[:,2]>.55)&(vnoise(Q,1.1,7)>.42); out[ms]=rp[MOSS]
    li=(tag==STONE)&(vnoise(C,.8,12)>.70)&(N[:,2]>-.1); out[li]=R('5f6a50 9aa583 c8cfae')                # lichen
    gr=np.char.startswith(part.astype(str),'Leg')&wood&(P[:,2]<1.6+vnoise(Q,.9,3)); out[gr]=R('2c241e 4d4034 75634e')
    hn=(tag==HORN)&(part=='Horn'); tt=np.clip((P[:,2]-33)/6,0,1)[:,None,None]; out=np.where(hn[:,None,None],out*(1-tt*.5)+R('6b533a b08e64 e2c795')*tt*.5,out)
    glow=np.zeros(k); bd=(part=='Body')
    for pl,y in ((poly,1),(pb,-1)):
        m=bd&(P[:,1]*y>.6)&(N[:,1]*y>.05)
        if m.any(): glow[m]=np.maximum(glow[m],.55*np.exp(-(sd(spts(np.c_[P[m][:,0]*(-1 if y>0 else 1),P[m][:,2]]),pl)/.38)**1.3))
    dc=np.linalg.norm((P-A(0,3.9,19.5))*A(1,.9,.85),axis=1); near=bd&(tag!=MUSH); glow[near]=np.maximum(glow[near],.75*np.exp(-((dc[near]-1.2).clip(0)/1.0)**1.5))
    flat[tag==MUSH]=0; e=(tag==HOLLOW)&(part=='Head'); er=(np.abs(P[:,0])>.3)&(P[:,2]>HO[2]+1.9*HS); glow[e&er]=.30
    return out,flat,(glow*(tag!=STONE)*(tag!=MOSS),AMB*A(.92,.80,.62)),tag==MUSH
def boost(c,k,t): return .55 if t in (LEAF,VINE) else (1.7 if k in ('Head','Jaw') else 1.)
b.build(colour,boost,solid={'Glow':'ffbe55'},size=1024,ss=int(os.environ.get('SS','2')))
