"""Guardian's Grove gate, boss arena, hidden cave, chests, toxic mushroom, cave entrance. Usage: world.py atlas | build props|arena|cave | shot ...
Front of every piece = +Y here (Roblox -Z)."""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from pk import *
import json
MATS={'stone':(('38343f','5d5866','85808d','b3adb9'),'stone'),'stoneb':(('3d3638','655b5c','8f8380','bcb0a8'),'stone'),'stonec':(('2f3140','505566','767c8c','a2a8b4'),'stone'),'stonedark':(('1f1c27','35313f','4e4959','6d6778'),'stone'),
 'floor':(('3c3843','625d69','827c87','a39da6'),'stone'),'floorb':(('423b40','6a6063','8b7f7e','ab9f9a'),'stone'),'cave':(('221d33','3d3553','5d5277','897ca2'),'stone'),'caveb':(('252236','403c58','5f5a78','8a85a0'),'stone'),
 'cavefloor':(('2c2638','4b4258','6d6277','958a9b'),'stone'),'soil':(('241c1c','40322d','5f4b40','806a59'),'stone'),'moss':(('202d1e','35482b','51683a','7f9450'),'leaf'),'ivy':(('1f3a24','34593a','527d43','87a856'),'leaf'),
 'hedge':(('13231a','21382a','35543a','55784d'),'leaf'),'fern':(('1b3a30','2f5c46','4b815a','80af76'),'leaf'),'bark':(('241918','453129','6a4d3c','967155'),'wood'),'barkdark':(('191318','312530','4c3b46','6e5860'),'wood'),
 'plank':(('341d20','5a3331','7f4d44','a86f5a'),'wood'),'plankb':(('2e1f18','573a28','85603f','b28a5c'),'wood'),'banner':(('2a1a4e','48308a','6545b4','8c68d6'),'cloth'),'bannerl':(('7a62b8','a58ce0','c9b4f4','eee2ff'),'cloth'),
 'gold':(('5c3a16','a06c25','d9a440','ffe08c'),'metal'),'bronze':(('3c2618','70492a','a87540','dbad6a'),'metal'),'iron':(('25272f','434753','6b707c','9ba1aa'),'metal'),'dark':(('08060c','110d18','1c1627','2b2338'),'cloth'),
 'violet':(('3a1f9c','6a3fd8','a274f6','ecd9ff'),'gem'),'violetdeep':(('24145e','42289c','6845cc','9c7af0'),'gem'),'flame':(('5a24c0','9548f0','cf8cff','fff0ff'),'gem'),'toxic':(('3f8a14','7cc81e','b9ee3c','f2ffa0'),'gem'),
 'cap':(('2a1656','4a2a90','6b42ba','9068d8'),'leaf'),'stem':(('6b5566','a08a90','cdb9b4','f0e4d8'),'cloth'),'lilac':(('4a35a8','7a5ee0','b098fa','f2e8ff'),'gem'),'teal':(('0f5f68','1f94a0','5fd4d0','ddfff8'),'gem'),'antler':(('4c3a2e','846a52','b89b78','e6d2ac'),'wood')}
AT=Atlas('PropAtlas',MATS,n=6)
X,Y,Z=A(1,0,0),A(0,1,0),A(0,0,1); STONE=('stone','stone','stoneb','stonec')
class glow:
    def __init__(s,b,layer='glow'): s.b,s.l=b,layer
    def __enter__(s): s.o=s.b.layer; s.b.layer=s.l
    def __exit__(s,*a): s.b.layer=s.o
class mesh(glow): pass
def pick(b,L): return L[int(b.rng.integers(len(L)))]
def stone(b,c,size,R=np.eye(3),mat=None,moss=.0,**k):
    kw=dict(bev=.09,jit=.022,chip=.18,angle=5); kw.update(k); b.block(c,size,mat or pick(b,STONE),R,tone=b.rng.uniform(-.07,.07)+kw.pop('tone',0),top=('moss',.75) if (m:=b.rng.random()<moss) else None,**kw)
    if m and size[0]>2: [tuft(b,np.array(c,float)+np.array(R)@A(b.rng.uniform(-.4,.4)*size[0],b.rng.uniform(-.4,.4)*size[1],size[2]/2),.8,6,.95,'moss' if q else 'ivy',lift=.12,w=.42) for q in range(min(5,int(size[0]*.7)))]
# ------------------------------------------------------------------ runes: thin inlaid strips, always one-sided towards the viewer
def strip(b,P,w,n,mat='violet',lift=.05,closed=False,tone=.15):
    P=[np.array(p,float) for p in P]; n=unit(n); m=len(P); d=[unit(P[(i+1)%m]-P[i]) for i in range(m)]; L=[];R=[]
    for i in range(m):
        d0=d[i-1] if (closed or i>0) else d[i]; d1=d[i] if (closed or i<m-1) else d[i-1]; a,c=np.cross(n,d0),np.cross(n,d1); k=a+c; k=k/max(.35,k.dot(k)/2)*w/2; L.append(P[i]-k+n*lift); R.append(P[i]+k+n*lift)
    for i in range(m if closed else m-1): k=(i+1)%m; b.face([L[i],L[k],R[k],R[i]],mat,tone,d[i])
def rune(b,c,n,up,size,kind=0,w=.09,**k):
    """glyphs of the owner's sheets: diamonds, stems, hooks, spiral"""
    n=unit(n); up=unit(np.array(up,float)-n*np.dot(up,n)); r=np.cross(up,n); c=np.array(c,float); q=lambda x,y:c+(r*x+up*y)*size; w=w*size; S=lambda P,cl=False:strip(b,[q(*p) for p in P],w,n,closed=cl,**k); D=lambda y,s,sy=1.3:S([(0,y-s*sy),(s,y),(0,y+s*sy),(-s,y)],True)
    if kind==0: D(.12,.42); D(.12,.16); S([(0,-.44),(0,-1.0)]); S([(-.2,-.62),(0,-.80),(.2,-.62)])
    elif kind==1: D(.45,.26); D(-.15,.26); S([(0,-.5),(0,-1)]); S([(0,.8),(0,1)])
    elif kind==2: S([(.35*math.cos(a)*(1-a/9),.35*math.sin(a)*(1-a/9)+.25) for a in np.linspace(0,7.5,12)]); S([(.36,.25),(.3,-.5),(0,-1)])
    elif kind==3: D(.1,.30,1); S([(0,.5),(0,1)]); S([(0,-.25),(0,-1)]); S([(-.42,.5),(-.55,.1),(-.35,-.4),(0,-.62),(.35,-.4),(.55,.1),(.42,.5)])
    elif kind==4: S([(0,-1),(0,1)]); S([(-.45,.75),(0,.35),(.45,.75)]); S([(-.45,.25),(0,-.15),(.45,.25)]); S([(-.3,-.35),(0,-.6),(.3,-.35)])
    else: S([(0,1),(-.4,.45),(0,-.05),(.4,.45)],True); S([(-.4,0),(0,-.5),(.4,0)]); S([(0,-.5),(0,-1)])
# ------------------------------------------------------------------ plants
def ivy(b,p,n,L,size=1.,mat='ivy',step=.62,sway=.25):
    """a hanging strand"""
    p=np.array(p,float); n=unit(n); s=unit(np.cross(n,Z)+A(1e-6,0,0)); m=max(2,int(L/(step*size)))
    for i in range(m): t=i/m; q=p-Z*i*step*size+n*.12*size+s*math.sin(i*.9)*sway*size; b.leaf(q,s*(.75 if i%2 else -.75)-Z,n+Z*.3+b.rng.normal(0,.2,3),size*(1.15-.45*t)*b.rng.uniform(.85,1.15),mat,.36,.06*b.rng.normal(),two=False)
def tuft(b,c,rad,n,size,mat='ivy',up=Z,w=.36,lift=.35):
    up=unit(up); a0=b.rng.random()*6
    for i in range(n): a=a0+i*2.4; o=unit(np.cross(up,A(math.cos(a),math.sin(a),.31))); q=.2+.8*math.sqrt(i/n); b.leaf(np.array(c,float)+o*rad*q*.7,o*q+up*lift,up+o*.2,size*b.rng.uniform(.8,1.2),mat,w,.05*(1-q),two=False)
def fern(b,c,n,size,mat='fern'):
    a0=b.rng.random()*6
    for i in range(n): a=a0+i*2*math.pi/n+b.rng.normal(0,.15); o=A(math.cos(a),math.sin(a),0); b.leaf(np.array(c,float),o+Z*b.rng.uniform(.55,1.3),Z-o*.6,size*b.rng.uniform(.8,1.2),mat,.17,0,droop=.45)
def shroom(b,p,h,r,capm='lilac',lean=(0,0),n=7,gl=True,stem='stem'):
    p=np.array(p,float); q=p+A(lean[0],lean[1],h); b.tube([(*(p-Z*.1*h),r*.34),(*lerp(p,q,.5),r*.18),(*q,r*.20)],5,stem,lambda i:-.05+.08*i); o=b.layer; b.layer='glow' if gl else o
    b.lathe([(r*.96,-.22*r),(r*1.0,-.08*r),(r*.80,.24*r),(r*.42,.52*r),(0,.66*r)],n,capm,lambda i:.22-.07*i,c=q,cap0=False,jit=.04); b.layer=o; b.rings([q+np.c_[np.cos(np.arange(n)*2*math.pi/n)*rr,np.sin(np.arange(n)*2*math.pi/n)*rr,np.full(n,z)] for rr,z in ((r*.94,-.20*r),(r*.18,-.05*r))][::-1],capm,.2,False,False)
def crystals(b,c,n,L,spread=1.,mat='violet',up=Z):
    for i in range(n): a=i*2.4+b.rng.random(); q=0 if i==0 else 1; o=A(math.cos(a),math.sin(a),0); l=L*(1 if i==0 else b.rng.uniform(.35,.7)); b.crystal(np.array(c,float)+o*q*spread*b.rng.uniform(.4,.8)-Z*.2*l,up+o*q*b.rng.uniform(.25,.6),l*1.2,l*.19,mat,6,tone=.05)
def boulder(b,c,r,mat=None,moss=.4,fl=.75):
    P=np.array([unit(q) for q in b.rng.normal(0,1,(15,3))])*np.array([r,r*b.rng.uniform(.8,1.1),r*fl]); b.hull(P+np.array(c,float),mat or pick(b,STONE),b.rng.uniform(-.06,.06),angle=12,top=('moss',.70) if b.rng.random()<moss else None)
def rootpath(b,P,mat='bark',sides=8,n=4,jag=.09,vein=None,look=None,vw=.16,twist=.05,tone=0.):
    """gnarled root; vein = layer name for a light channel that runs along the side which faces `look`"""
    S=spline(P,n); Rg=b.tube(S,sides,mat,lambda i:tone+.05*math.sin(i*1.7),jag=jag,twist=twist)
    if vein:
        N=len(S); Q=[]
        for i in range(1,N-1): p=S[i]; t=unit(S[i+1][:3]-S[i-1][:3]); d=np.array(look,float)-p[:3]; d=unit(d-t*d.dot(t)); s=np.cross(t,d); d2=unit(d+s*.55*math.sin(i*.55)); Q.append((*(p[:3]+d2*p[3]*1.02),max(.06,p[3]*vw*(.65+.5*math.sin(i*1.3+1)**2))))
        with mesh(b,vein): b.tube(Q,4,'violet',.1,sq=.5)
    return S
# ================================================================== gate
def arcstone(b,r0,r1,a0,a1,z0,z1,mat=None,moss=.0,tone=0.,c=(0,0),j=.08):
    P=[]
    for r in (r0,r1):
        for a in (a0,(a0+a1)/2,a1):
            for z in (z0,z1):
                g=.10; rr=r+(g if r==r0 else -g); P+=[(rr,a,z)]
    pts=[]
    for r,a,z in P:
        o=A(math.cos(a),math.sin(a),0); t=A(-o[1],o[0],0); sr=1 if r>(r0+r1)/2 else -1; sa=np.sign(a-(a0+a1)/2)
        if z==z1: pts+=[o*r+t*-sa*.05+Z*(z-.16),o*(r-sr*.16)-t*sa*.18+Z*z]
        else: pts.append(o*r-t*sa*.05+Z*z)
    pts=np.array(pts)+A(c[0],c[1],0)+b.rng.normal(0,j*.5,(len(pts),3))*A(1,1,.35); b.hull(pts,mat or pick(b,STONE),b.rng.uniform(-.07,.07)+tone,top=('moss',.8) if b.rng.random()<moss else None,angle=6)
def gate(b):
    rng=b.rng; T=5; top=T*1.05                                # five steps to a round terrace
    b.lathe([(20.4,-1.5),(20.4,.3)],14,'stonedark',0)
    for k in range(T):
        r1=21.5-k*2.1; r0=r1-3.0; n=13-k; z1=(k+1)*1.05
        for i in range(n):
            a0=math.radians(-12)+(math.pi+math.radians(24))*i/n; a1=math.radians(-12)+(math.pi+math.radians(24))*(i+1)/n; side=min(i,n-1-i)==0; arcstone(b,r0,r1,a0,a1,z1-1.5,z1+rng.uniform(-.05,.05),moss=.55 if side else .06)
    b.lathe([(11.9,top-1.6),(11.9,top-.08)],14,'floor',0)
    for i in range(10): a0=i*math.pi/5; arcstone(b,6.6,12.6,a0,a0+math.pi/5,top-1,top+.05+rng.uniform(-.04,.04),mat='floor')
    for i in range(6): a0=i*math.pi/3; arcstone(b,.4,6.4,a0,a0+math.pi/3,top-1,top+.05,mat='floorb')
    for i in range(9):                                        # rough footing at the back
        a=math.pi+i*math.pi/8; stone(b,(17.5*math.cos(a),14*math.sin(a)*.72-1.5,1.6+rng.uniform(-.4,.7)),(6.6,5.2,rng.uniform(4,7)),rot(Z,math.degrees(a)+90+rng.normal(0,6)),moss=.6)
    # altar and stone
    arc=[(2.9,top),(3.3,top+.15),(3.2,top+.8),(2.7,top+1.0),(2.7,top+1.35),(3.05,top+1.5),(2.9,top+1.95),(2.2,top+2.0)]; b.lathe(arc,8,'stone',lambda i:[-.1,.05,.0,.1,-.12,.08,.12,.06][i],phase=math.pi/8)
    with glow(b): rune(b,(0,2.93,top+.95),Y,Z,.42,0,.13)
    with glow(b): strip(b,[A(1.75*math.cos(a),1.75*math.sin(a),top+2.0) for a in np.linspace(0,2*math.pi,8,endpoint=False)],.16,Z,closed=True)
    with mesh(b,'Crystal'): b.gem((0,0,top+8.3),Z,1.75,3.9,3.3,'violet',6,.02,band=.10); [b.gem((x,y,top+z),A(x*.2,0,1),.32,.8,.7,'violet',5) for x,y,z in ((2.5,.3,6.6),(-2.3,.6,9.9),(-2.6,-.3,5.8))]
    # piers and arch (opening 13 wide)
    for s in (1,-1):
        z=top
        for i,(h,w) in enumerate(((2.0,5.2),(3.3,4.2),(3.0,4.1),(3.2,4.2),(1.3,5.0))): stone(b,(s*8.9+rng.normal(0,.06),-1.5,z+h/2),(w,w*.95,h-.06),rot(Z,rng.normal(0,1.6)),moss=.15*(i==4)); z+=h
        sp=z; z=top-.8                                        # taller outer tower that carries the banner
        for i,(h,w) in enumerate(((3.0,6.4),(4.2,5.0),(4.0,4.9),(4.3,5.0),(3.2,4.9),(1.5,6.4),(.9,5.2))): stone(b,(s*14.1+rng.normal(0,.08),-2.4,z+h/2),(w,w*.92,h-.06),rot(Z,rng.normal(0,1.8)),moss=.8 if i>=5 else .08); z+=h
        tw=z
        for k,(x,y,zz,sz) in enumerate(((13.0,-1.6,tw+.7,2.0),(15.4,-3.0,tw+.6,1.7))): stone(b,(s*x,y,zz),(sz*1.3,sz,sz),rot(A(.3,.2,1),rng.uniform(-25,25)),moss=.9)
        # banner: pole, cloth in soft folds with a border and the diamond
        yb=.65; b.tube([(s*14.1-2.35,yb,tw-3.6,.17),(s*14.1+2.35,yb,tw-3.6,.17)],6,'bronze',.05); [b.gem((s*14.1+e*2.5,yb,tw-3.6),X,.34,.34,.34,'gold',6) for e in (1,-1)]
        nx,nz=6,9; W_,H=3.7,11.2
        def cl(u,v): return A(s*14.1+(u-.5)*W_*(1-.05*v),yb+.16+.24*math.sin(u*9+v*2)*(.25+v)+.10*math.sin(v*7),tw-3.75-H*v-(1.7*(1-abs(2*u-1)) if v>.999 else 0))
        for i in range(nx):
            for j in range(nz):
                u0,u1,v0,v1=i/nx,(i+1)/nx,j/nz,(j+1)/nz; q=[cl(u0,v1),cl(u1,v1),cl(u1,v0),cl(u0,v0)]; bd=i in(0,nx-1); e=.16*math.sin(u0*9+v0*2+1.2); b.face(q[::-1],'bannerl' if (bd and False) else 'banner',(-.18 if bd else .04)+e-.06*v0,Z); b.face(q,'banner',-.15,Z)
        for off,m,t in ((0,'bannerl',.05),):
            cx,cz=s*14.1,tw-3.75-4.6
            for P,cc in (([(0,-2.5),(1.25,0),(0,2.5),(-1.25,0)],True),([(0,-.95),(.48,0),(0,.95),(-.48,0)],True),([(-.9,-2.6),(0,-3.9),(.9,-2.6)],False),([(-.9,2.5),(0,3.7),(.9,2.5)],False)): strip(b,[A(cx-p[0],yb+.62,cz+p[1]) for p in P],.24,Y,m,0,cc,t)
    N=9; R=6.9; cz=sp
    for i in range(N):
        a0,a1=math.pi*i/N,math.pi*(i+1)/N
        if i==N//2: continue
        P=[]; out=R+3.9+rng.uniform(-.25,.35)
        for r in (R,out):
            for a in (a0+.012,a1-.012):
                for y in (-3.4,.45): P.append(A(r*math.cos(a),y,cz+r*math.sin(a)*1.02))
        P=np.array(P); cc=P.mean(0); Q=[]
        for p in P:
            for ax_ in range(3): e=np.zeros(3); e[ax_]=1; Q.append(p-(p-cc)*e*.10+rng.normal(0,.05,3))
        b.hull(Q,pick(b,STONE),rng.uniform(-.06,.06),top=('moss',.62) if i in (2,3,5,6) and rng.random()<.6 else None,angle=5)
    kz=cz+R; K=[(-1.5,kz-1.0),(1.5,kz-1.0),(2.5,kz+3.6),(1.7,kz+6.6),(0,kz+8.6),(-1.7,kz+6.4),(-2.5,kz+3.6)]          # tall keystone
    b.hull([A(x*q,y,kz+3+(z-kz-3)*q) for x,z in K for y,q in ((-4.0,.93),(-3.6,1),(.9,1),(1.35,.88))],'stone',.05,angle=5)
    with glow(b): rune(b,(0,1.38,kz+3.6),Y,Z,1.75,0,.12)
    for s in (1,-1):
        stone(b,(s*3.5,-1.4,kz+3.4),(2.6,3.2,2.6),rot(Y,s*28),moss=1); stone(b,(s*5.6,-1.6,kz+1.8),(2.2,2.8,1.8),rot(Y,s*40),moss=1)
        # brazier on its plinth
        c=A(s*17.6,8.2,0); z=0
        for h,w in ((1.6,7.0),(3.6,5.0),(1.0,6.0)): stone(b,c+Z*(z+h/2),(w,w,h-.05),rot(Z,s*20+rng.normal(0,2)),moss=.35); z+=h
        b.lathe([(1.3,z),(1.1,z+.5),(1.5,z+.9),(2.9,z+1.7),(3.35,z+2.4),(3.35,z+2.9),(2.8,z+2.9),(2.3,z+2.2),(0,z+2.0)],8,'stonec',lambda i:[-.1,-.1,0,.05,.12,.2,.05,-.1,-.1][i],c=c*A(1,1,0)); 
        with glow(b): b.lathe([(2.4,z+2.35),(0,z+2.55)],8,'flame',.0,c=c*A(1,1,0),cap0=False); rune(b,c+rot(Z,s*20)@A(0,2.56,3.5),rot(Z,s*20)@Y,Z,1.1,5,.12)
        with mesh(b,'Flame'):
            for x,y,h,r in ((0,0,6.4,1.5),(1.2,.4,3.9,1.0),(-1.1,.5,4.4,1.05),(.2,-1.1,4.0,1.0),(-.3,1.3,3.2,.85)): flame(b,c+A(x,y,z+2.3),h,r,'flame',5,(x*.25,y*.2,0))
        for x,y,n,L in ((20.6,4.2,5,4.6),(15.0,12.6,4,3.4),(23.5,8.5,4,3.2),(19.8,-3.5,4,4.0)): crystals(b,(s*x,y,0),n,L,2.0)
        for i in range(7): a=math.radians(rng.uniform(-35,55)); r=rng.uniform(20.5,25); boulder(b,(s*r*math.cos(a),r*math.sin(a),.2),rng.uniform(.9,2.1))
        for i in range(12): a=math.radians(rng.uniform(-60,62)); r=rng.uniform(20,24.5); fern(b,(s*r*math.cos(a),r*math.sin(a),-.1),7,rng.uniform(2.0,3.4),'fern' if i%3 else 'ivy')
        # ivy: tower tops, arch shoulders, keystone
        for x,y,zz in ((14.1,.2,tw-2.2),(17.0,-2,tw-2),(11.4,.3,tw-2.3),(9.5,.8,sp),(6.9,.6,cz+5.5),(4.8,.6,cz+8.4),(2.6,1.0,cz+9.6)):
            tuft(b,(s*x,y-.8,zz+.9),1.6,7,1.7,'ivy'); [ivy(b,(s*x+rng.uniform(-1.5,1.5),y+.1,zz+.5),(0,1,.1),rng.uniform(2.2,6.2) if x>8 else rng.uniform(1,2.6),1.25) for _ in range(3)]
        for j in range(5): ivy(b,(s*(17.0+.2),-2.4+rng.uniform(-2,2),tw-2+rng.uniform(-1,0)),(s,0,.1),rng.uniform(3,9),1.35)
        for j in range(4): shroom(b,(s*(22+rng.uniform(-1,2)),rng.uniform(-2,3),0),rng.uniform(.9,2.0),rng.uniform(.5,.9))
    for i in range(13):                                       # worn flagstones leading up
        x=rng.uniform(-9,9); y=23.5+(i%4)*3.1+rng.uniform(-.5,.5); a=np.sort(rng.uniform(0,6.28,7)); r=rng.uniform(1.5,2.5); x=(-10,-3.5,3.2,9.8,-6.8,0,6.6,-12.5,-3,3.4,12.6,-1,6)[i]; y=(23.5,24.6,24.4,23.2,27.6,28.4,27.8,20.8,32,32.2,20.6,35.6,36)[i]; b.hull([A(x+q*r*math.cos(t)*1.35,y+q*r*math.sin(t),z) for t in a for q,z in ((1,-.5),(1,.12),(.88,.3))],pick(b,('floor','floorb','stonec')),rng.uniform(-.08,.05),top=None)
def flame(b,p,h,r,mat,n=5,lean=(0,0,0),tone=0.,tw=.45):
    p=np.array(p,float); L=np.array(lean,float); w=b.rng.choice([-1.,1.]); d=A(math.cos(p[0]),math.sin(p[0]),0); st=((0,.30),(.12,.85),(.28,1),(.46,.72),(.64,.46),(.82,.24),(1,0))
    b.rings([np.array([p+Z*h*t+L*t**1.6+d*w*r*.8*math.sin(t*5.2)*t+q*r*A(math.cos(j*2*math.pi/n+tw*i),math.sin(j*2*math.pi/n+tw*i),0) for j in range(n)]) for i,(t,q) in enumerate(st)],mat,lambda i:tone+.32-.10*i,grain=Z)
# ================================================================== arena
def slab(b,poly,mat,z=0.,tone=0.,gap=.22,h=1.2):
    """paving slab: worn bevel, top painted in soft patches"""
    P=np.array(poly,float); c=P.mean(0); n=len(P); d=np.roll(P,-1,0)-P; d/=np.linalg.norm(d,axis=1)[:,None]+1e-9; nn=np.c_[-d[:,1],d[:,0]]; bis=nn+np.roll(nn,1,0); L=np.linalg.norm(bis,axis=1); k=np.minimum(1/np.maximum(L/2,.4),2); bis=bis/L[:,None]*k[:,None]
    o=P+bis*gap*(1+b.rng.uniform(0,.6,(n,1))); i=o+bis*b.rng.uniform(.25,.5,(n,1)); g=lambda Q,zz:np.c_[Q,np.full(len(Q),zz)]
    out,mid,top=g(o,z-h),g(o,z-.22),g(i,z); tv=b.rng.uniform(-.06,.06,n)
    for j in range(n): q=(j+1)%n; b.face([out[j],out[q],mid[q],mid[j]],mat,tone-.15); b.face([mid[j],mid[q],top[q],top[j]],mat,tone+.13)
    m=c+(i-c)*.55*b.rng.uniform(.8,1.15,(n,1)); M=g(m,z); tm=b.rng.uniform(-.05,.05,n); cc=A(*c,z)
    for j in range(n): q=(j+1)%n; b.face([top[j],top[q],M[q],M[j]],mat,[tone+tv[j]-.03,tone+tv[q]-.03,tone+tm[q],tone+tm[j]]); b.face([M[j],M[q],cc],mat,[tone+tm[j],tone+tm[q],tone+.02])
def split(poly,rng):
    """crack: cut a polygon along a jagged line"""
    P=[np.array(p) for p in poly]; n=len(P); i=int(rng.integers(n)); j=(i+n//2)%n; i,j=min(i,j),max(i,j); a=(P[i]+P[(i+1)%n])/2; c=(P[j]+P[(j+1)%n])/2; m=(a+c)/2+rng.normal(0,.10*np.linalg.norm(a-c),2); return [P[i+1:j+1]+[c,m,a],P[j+1:]+P[:i+1]+[a,m,c]]
def arena(b):
    rng=b.rng
    with mesh(b,'Floor'):
        b.lathe([(93,-.7),(80,-1.2),(0,-1.0)],40,'soil',-.05,cap0=False)
        RR=[(0,13.6,1),(13.6,25,9),(25,38,13),(38,51,17),(51,64,21),(64,77.5,25)]
        for r0,r1,n in RR:
            off=rng.random()
            for i in range(n):
                a0,a1=[(i+k+off)*2*math.pi/n for k in (0,1)]; m=36 if n==1 else 4
                if n==1: P=[(r1*math.cos(a),r1*math.sin(a)) for a in np.linspace(0,2*math.pi,24,endpoint=False)]
                else: P=[(r1*math.cos(a),r1*math.sin(a)) for a in np.linspace(a0,a1,m)]+[(r0*math.cos(a),r0*math.sin(a)) for a in np.linspace(a1,a0,m)]
                L=[P]
                if n>1:
                    for _ in range(int(rng.integers(0,3)) if r1>30 else int(rng.integers(0,2))): k=int(rng.integers(len(L))); L=L[:k]+split(L[k],rng)+L[k+1:]
                for q in L:
                    if r1>70 and rng.random()<.16: continue
                    outer=r1>63; slab(b,q,('floor','floor','floorb')[int(rng.integers(3))],rng.uniform(-.10,.0) if not outer else rng.uniform(-.35,.1),rng.uniform(-.07,.05)-.05*(r1>50))
        for i in range(130): a=rng.random()*6.283; r=math.sqrt(rng.uniform(.30,1))*77; q=[13.6,25,38,51,64][int(np.argmin(np.abs(np.array([13.6,25,38,51,64])-r)))]+rng.normal(0,.25) if r<63 else r; tuft(b,(q*math.cos(a),q*math.sin(a),-.15),.7,4,1.0 if r<63 else 1.7,'moss',lift=.05,w=.45)
    with glow(b,'RuneCircle'):
        C=lambda r,n,a0=0.,a1=2*math.pi:[A(r*math.cos(a),r*math.sin(a),0) for a in np.linspace(a0,a1,n,endpoint=False)]
        strip(b,C(12.6,40),.42,Z,closed=True); strip(b,C(9.4,36),.24,Z,closed=True); strip(b,C(3.1,16),.26,Z,closed=True)
        for k in range(2): strip(b,[A(8.9*math.cos(a),8.9*math.sin(a),0) for a in np.arange(4)*math.pi/2+k*math.pi/4],.26,Z,closed=True)
        rune(b,(0,0,0),Z,Y,2.2,0,.12)
        for i in range(12): a=i*math.pi/6; o=A(math.cos(a),math.sin(a),0); rune(b,o*11.0,Z,o,1.15,i%6,.13)
        for i in range(8):                                    # rays run out to a broken outer ring
            a=i*math.pi/4+math.pi/8; o=A(math.cos(a),math.sin(a),0); strip(b,[o*13.9,o*24.4],.22,Z); rune(b,o*31.5,Z,o,2.4,(i*2+1)%6,.10)
            strip(b,[A(37.4*math.cos(t),37.4*math.sin(t),0) for t in np.linspace(a-.30,a+.30-.12*(i%3),9)],.26,Z)
    with mesh(b,'Stones'):
        n=14; gapi=n*3//4                                     # the way in is at -Y
        for i in range(n):
            a=i*2*math.pi/n+math.pi/2+math.pi/n; o=A(math.cos(a),math.sin(a),0); R=rot(Z,math.degrees(a)+90); r=71+rng.uniform(-1,1.5); c=o*r; H=rng.choice([33,29,24,14,31]) if i%4!=2 else rng.uniform(9,15); w=rng.uniform(6.2,8.0); broken=H<18
            stone(b,c+Z*.9,(w*1.55,w*1.25,2.6),R,moss=.4); stone(b,c+Z*2.8,(w*1.25,w*1.02,1.5),R,moss=.2)
            tl=rot(R@X,rng.normal(0,2.2)); z=3.4; hs=[]; sg=max(2,int(H//8))
            P=[]
            for k in range(sg+1):
                t=k/sg; q=w*(1-.26*t)/2
                for x,y in ((1,.72),(-1,.72),(-1,-.72),(1,-.72)): P.append((x*q,y*q,t*H,k))
            for k in range(sg):                               # drums of the pillar, each a chipped block
                L=[np.array(p[:3]) for p in P if p[3] in (k,k+1)]; cc=np.mean(L,0); V=[]
                for p in L:
                    for ax_ in range(3): e=np.zeros(3); e[ax_]=1; V.append(p-(p-cc)*e*.10+rng.normal(0,.10,3))
                if k==sg-1: V=[v if v[2]<cc[2] else v*A(.8,.8,1)+Z*(rng.uniform(-3.5,.5) if broken else rng.uniform(-1,1.6)*np.sign(v[0])) for v in V]
                b.hull((np.array(V)@tl.T@R.T)+c+Z*z,pick(b,STONE),rng.uniform(-.06,.06),top=('moss',.6) if k==sg-1 else None,angle=5)
            with glow(b,'StonesGlow'):
                f=lambda zz:(tl@A(0,.72*w*(1-.26*zz/H)/2+.12,zz)); nrm=R@A(0,1,.095*w*.26*10/H if False else .06)
                if not broken: rune(b,R@f(H*.60)+c+Z*z,nrm,Z,3.0,i%6,.13); rune(b,R@f(H*.28)+c+Z*z,nrm,Z,1.7,(i*3+1)%6,.14)
                else: rune(b,R@f(H*.42)+c+Z*z,nrm,Z,2.0,i%6,.14)
            for j in range(5): x=rng.uniform(-w*.4,w*.4); zz=H+z-.6 if not broken else H*.75+z; ivy(b,R@(tl@A(x*.8,.5*w*(.52),0))+c+Z*zz,o*-1,rng.uniform(3,H*.6),1.9)
            tuft(b,c+Z*(H+z-.3-(2 if broken else 0)),w*.35,8,2.6,'ivy')
            for j in range(3): p=c+R@A(rng.uniform(-w,w),rng.uniform(.8,1.1)*w*.62,0); fern(b,p,7,rng.uniform(2.6,4.0)); 
            crystals(b,c+R@A(rng.choice([-1,1])*w*.85,w*.3,0),4,rng.uniform(3.2,5.6),2.2) if i%2 else None
        for i,ai in enumerate((1,4,6,9,11)):                  # broken arches between pillars
            a=ai*2*math.pi/n+math.pi/2; o=A(math.cos(a),math.sin(a),0); R=rot(Z,math.degrees(a)+90); c=o*75; Rr=8.2; N=11; stop=(11,7,11,6,8)[i]
            for s in (1,-1):
                z=0
                for k in range(4 if s>0 or stop>9 else 2): h=4.0+rng.uniform(-.3,.3); stone(b,c+R@A(s*10.0,0,0)+Z*(z+h/2),(4.6,4.6,h-.05),R@rot(Z,rng.normal(0,3)),moss=.15); z+=h
            for k in range(stop):
                a0,a1=math.pi*k/N,math.pi*(k+1)/N; V=[]
                for r in (Rr,Rr+3.8):
                    for t in (a0+.01,a1-.01):
                        for y in (-2.0,2.0): V.append(A(r*math.cos(t),y,16+r*math.sin(t)))
                V=np.array(V); cc=V.mean(0); V=[p-(p-cc)*np.eye(3)[q]*.11+rng.normal(0,.07,3) for p in V for q in range(3)]; b.hull(np.array(V)@R.T+c,pick(b,STONE),rng.uniform(-.06,.06),top=('moss',.55) if rng.random()<.5 else None,angle=5)
                if rng.random()<.8: ivy(b,c+R@A((Rr+1.5)*math.cos(a0),2.1,16+(Rr+1.5)*math.sin(a0)),o*-1,rng.uniform(3,9),1.8)
        for i in range(26):                                   # fallen drums and rubble, all outside r 65
            a=rng.random()*6.283; r=rng.uniform(67,77); s=rng.uniform(1.6,4.2); (stone(b,(r*math.cos(a),r*math.sin(a),s*.32),(s*1.5,s,s*.9),rot(A(rng.normal(),rng.normal(),2),rng.uniform(0,90)),moss=.5) if i%2 else boulder(b,(r*math.cos(a),r*math.sin(a),s*.2),s))
        for i in range(34): a=rng.random()*6.283; r=rng.uniform(66,78); fern(b,(r*math.cos(a),r*math.sin(a),-.2),7,rng.uniform(2.6,4.6),'fern' if i%3 else 'ivy')
        for i in range(16):
            a=rng.random()*6.283; r=rng.uniform(66,76)
            for j in range(3): b.layer='Stones'; p=(r*math.cos(a)+rng.normal(0,1.2),r*math.sin(a)+rng.normal(0,1.2),0); stem=b.layer; shroomL(b,p,rng.uniform(1.4,3.2),rng.uniform(.7,1.3))
    for half in (0,1):
        with mesh(b,'Thicket'+'AB'[half]):                    # a wall of the forest itself: hedge mass, giant roots, leaves
            m=30; hh=[-1,7,16,25,34,43]; rg=[]
            for k,z in enumerate(hh):
                row=[]
                for i in range(m+1):
                    a=math.pi*half+math.pi*i/m; r=86+3.2*mnoise.noise(Vector((math.cos(a)*5,math.sin(a)*5,z*.09)))*2-(z/45)**2*7+(6 if k==5 else 0); row.append(A(r*math.cos(a),r*math.sin(a),z+(5*mnoise.noise(Vector((math.cos(a)*6,math.sin(a)*6,3))) if k>=4 else 0)))
                rg.append(row)
            for k in range(5):
                for i in range(m): b.face([rg[k][i+1],rg[k][i],rg[k+1][i]],'hedge',-.18+.04*k); b.face([rg[k][i+1],rg[k+1][i],rg[k+1][i+1]],'hedge',-.18+.04*k)
        for i in range(17):                                   # roots rise, lean along the wall and dive into their neighbours
            a=math.pi*half+math.pi*(i+.5)/17+rng.normal(0,.03); w=rng.choice([-1,1])*rng.uniform(.14,.42); big=i%3==0; r0=rng.uniform(4.2,5.8) if big else rng.uniform(1.6,2.9); H=rng.uniform(36,50) if big else rng.uniform(20,40); P=[]
            for t in np.linspace(0,1,8): aa=a+w*(t**1.2)+.05*math.sin(t*7+i); r=78.5+rng.uniform(-.8,.8)+(5.5*math.sin(t*math.pi*.9) if not big else 9*t*t); P.append((r*math.cos(aa),r*math.sin(aa),-2+H*math.sin(t*math.pi*(.5 if big else .62)),r0*(1-(.86 if big else .72)*t)))
            f=A(P[0][0],P[0][1],0); P[0]=(*(f*.965)[:2],-2,r0*.8)
            with mesh(b,'Roots'+'AB'[half]):
                rootpath(b,P,'bark' if i%4 else 'barkdark',8 if big else 6,3,.10,'RootsGlow' if big else None,(0,0,18),.13,.06)
                for j in range(3 if big else 1): q=a+rng.uniform(-.09,.09); rootpath(b,[(*(A(math.cos(a),math.sin(a))*79),4,r0*.45),(*(A(math.cos(q),math.sin(q))*75.5),1.4,r0*.32),(*(A(math.cos(q+.02),math.sin(q+.02))*71.5),-.7,r0*.12)],'bark',5,3,.08)
        for i in range(620):
            a=math.pi*half+rng.random()*math.pi; z=43*rng.random()**.62; o=A(math.cos(a),math.sin(a),0); r=84.0-(z/45)**2*7+6*mnoise.noise(Vector((o[0]*5,o[1]*5,z*.09)))-rng.uniform(0,3.2); s=A(-o[1],o[0],0)
            with mesh(b,'Leaves'+'AB'[half]): b.leaf(o*r+Z*(z+1),-Z*rng.uniform(.6,1.2)+s*rng.normal(0,.55)-o*.45,-o+Z*.55+rng.normal(0,.15,3),rng.uniform(4.2,7.6),'hedge' if rng.random()<.45 else 'ivy',.40,-.16+.30*(z/45)+rng.normal(0,.04),two=False)
        for i in range(120):
            a=math.pi*half+rng.random()*math.pi; o=A(math.cos(a),math.sin(a),0); r=rng.uniform(76,90)
            with mesh(b,'Leaves'+'AB'[half]): b.leaf(o*r+Z*rng.uniform(41,47),-o*rng.uniform(.2,1)+rng.normal(0,.5,3),Z+rng.normal(0,.25,3),rng.uniform(6,9.5),'ivy',.42,.12,two=False)
        for i in range(26):
            a=math.pi*half+rng.random()*math.pi; o=A(math.cos(a),math.sin(a),0)
            with mesh(b,'Leaves'+'AB'[half]): ivy(b,o*rng.uniform(75.5,79)+Z*rng.uniform(26,44),-o,rng.uniform(8,20),3.0,'ivy' if i%2 else 'fern')
def shroomL(b,p,h,r): 
    o=b.layer; shroom(b,p,h,r,gl=False); 
# ================================================================== hidden cave: x -45..45, y -66..64, z 0..44
POOLS=[(-19,-8,11.5,8.5),(21,18,10.5,12),(0,-57,6.4,5.2)]; ALTAR=(0,47); COLS=[(-24,24,3.2),(27,-14,3.0)]
def caveair(P):
    x,y,z=P.T; n=lambda f,s:np.sin(x*f+s)*np.cos(y*f*1.1+s*2)+.6*np.sin(y*f*1.7-z*f*1.3+s)+.5*np.sin(z*f*1.9+x*f*.7+s*3)
    d=ell(P,(0,8,6),(41,46,37)); d=smin(d,ell(P,(-20,-14,5),(24,24,25)),6); d=smin(d,ell(P,(20,20,5),(24,28,30)),6); d=smin(d,ell(P,(0,46,5),(20,17,24)),5); d=smin(d,cap(P,(0,-34,5),(0,-58,5),11,10),5); d=smin(d,ell(P,(-34,16,4),(12,13,14)),4)
    d=d+1.5*n(.11,.7)+.8*n(.27,2.1)
    q=np.stack([np.round(x/6.5+.35*np.sin(y*.21)),np.round(y/6.5+.35*np.sin(z*.23)),np.round(z/5.5+.35*np.sin(x*.19))],1); h=np.modf(np.abs(np.sin(q@np.array([12.9898,78.233,37.719]))*43758.5453))[0]; d=d+1.5*(h-.5)*smooth(1.,6.,z)     # blocky rock beds
    return d
def cavefloorz(P): x,y=P[:,0],P[:,1]; return .16*np.sin(x*.4)*np.cos(y*.33)-.1
def cavefield(P):
    d=caveair(P); fl=cavefloorz(P); a=smax(d,fl-P[:,2],1.6)                     # air stops at the floor
    for x,y,rx,ry in POOLS: a=smin(a,ell(P,(x,y,.2),(rx,ry,2.9)),.8)
    for x,y,r in COLS: dd=np.hypot(P[:,0]-x-1.2*np.sin(P[:,2]*.12),P[:,1]-y)-(r+4.2*np.exp(-np.abs(P[:,2])/5)+9*np.exp(-np.maximum(0,34-P[:,2])/9)); a=smax(a,-dd,2.)
    return -a
def cave_ray(P,D,mx=80):
    """march from an air point to the rock"""
    P=np.array(P,float); D=unit(D); t=0
    for _ in range(160):
        v=-cavefield((P+D*t)[None])[0]
        if v>-.12: return P+D*t
        t+=max(.25,min(3,-v*.6))
        if t>mx: return None
    return P+D*t
def cavenormal(p): e=.4; g=np.array([cavefield((p+np.eye(3)[i]*e)[None])[0]-cavefield((p-np.eye(3)[i]*e)[None])[0] for i in range(3)]); return unit(g)
def cave(b):
    rng=b.rng; info={}
    from skimage.measure import marching_cubes
    b2=B(b.a); b2.sdf(cavefield,(-62,-78,-7),(62,72,50),1.5,9500,lambda C,N:['cavefloor' if (n[2]>.72 and c[2]<1.5) else ('cave' if mnoise.noise(Vector(c*.05))>-.05 else 'caveb') for c,n in zip(C,N)],lambda C,N:-.02+.10*np.array([mnoise.noise(Vector(c*.08+3)) for c in C])-.10*smooth(18,40,C[:,2]),smoothit=2)
    for f in b2.f: c=f[0].mean(0); f[5]='Floor' if f[1]=='cavefloor' or c[2]<-.3 else ('WallsA' if c[1]<8 else 'WallsB'); b.f.append(f)
    drips=[]
    with mesh(b,'Formations'):
        def spike(p,n,L,r,down):
            k=6; d=-Z if down else Z; R=[]; base=np.array(p,float)-d*1.4; w=rng.uniform(.8,1.2,k); lean=rng.normal(0,.05,2)
            bl=rng.uniform(.10,.22)
            for t,q in ((0,1.45),(.10,1.0),(.27,.80),(.33,.88),(.55,.52),(.61,.60),(.86,bl+.08),(1,.0 if down else .06)): q=q*rng.uniform(.92,1.08); R.append(base+d*(L+1.4)*t+A(lean[0],lean[1],0)*L*t+np.c_[np.cos(np.arange(k)*1.047+t)*r*q*w,np.sin(np.arange(k)*1.047+t)*r*q*w,np.zeros(k)]*(1,1,1))
            b.rings(R if not down else [r_[::-1] for r_ in R],'cave' if rng.random()<.6 else 'caveb',(lambda i:-.06+.03*i+(.10 if i in(3,5) else 0)),True,not down,grain=Z); return base+d*(L+1.4)
        cnt=0
        for i in range(400):
            if cnt>=62: break
            x,y=rng.uniform(-40,40),rng.uniform(-50,58); s=A(x,y,6.)
            if cavefield(s[None])[0]<2.5: continue
            p=cave_ray(s,Z)
            if p is None or p[2]<14: continue
            big=rng.random()<.3; L=rng.uniform(8,15) if big else rng.uniform(2.5,7); L=min(L,p[2]-11); tip=spike(p,None,L,L*rng.uniform(.17,.26),True); cnt+=1
            if L>5.5 or any(((x-q[0])/q[2])**2+((y-q[1])/q[3])**2<1 for q in POOLS): drips.append((round(float(tip[0]),1),round(float(tip[1]),1),round(float(tip[2]),1)))
        stal=[]
        for i in range(700):
            if len(stal)>=26: break
            a=rng.random()*6.283; s=A(rng.uniform(-38,38),rng.uniform(-44,56),4.)
            e=-cavefield(s[None])[0]
            if not(-4.2<e<-.8) or abs(s[0])<9 or any(((s[0]-q[0])/(q[2]+2))**2+((s[1]-q[1])/(q[3]+2))**2<1 for q in POOLS) or any(math.hypot(s[0]-q[0],s[1]-q[1])<q[2]+2.6 for q in stal): continue
            L=rng.uniform(3.2,6) if rng.random()<.6 else rng.uniform(7,11); r=L*rng.uniform(.22,.30)*(1 if L<7 else .8); spike((s[0],s[1],0),None,L,r,False); stal.append((s[0],s[1],r,L)); 
            if rng.random()<.7: spike((s[0]+r*1.5,s[1]+rng.normal(0,.6),0),None,L*.4,r*.6,False)
        # altar: a natural stair of broken beds
        ax,ay=ALTAR
        for r,z0,z1,n in ((9.6,-1,.95,11),(7.4,.3,1.95,10),(5.3,1.2,3.0,9)): b.hull([A(ax+r*q*math.cos(a)*rng.uniform(.93,1.05),ay+r*q*math.sin(a)*rng.uniform(.93,1.05),z+(rng.normal(0,.03) if z==z1 else 0)) for a in np.arange(n)*2*math.pi/n for z,q in ((z0,1.05),(z1-.35,1.0),(z1,.94))],'cavefloor',.08,angle=9)
        for i in range(9): a=math.radians(-20+220*i/8); b.crystal((ax+8.4*math.cos(a),ay+7.6*math.sin(a),.8),(math.cos(a)*.35,math.sin(a)*.35,1),rng.uniform(2.6,6),rng.uniform(.5,.95),'violetdeep' if i%3 else 'violet',tone=.12)
        for x,y,rx,ry in POOLS:                               # stones and moss round the water
            for i in range(9): a=i*.7+rng.normal(0,.2); boulder(b,(x+(rx+.3)*math.cos(a),y+(ry+.3)*math.sin(a),-.1),rng.uniform(.6,1.5),'caveb',0,.6)
    with mesh(b,'Roots'):                                     # ancient roots break through the roof, follow the walls and reach the floor
        info['roots']=[]
        for i,(a,r0) in enumerate(((20,2.8),(62,2.3),(118,2.7),(158,2.2),(196,2.9),(236,2.2),(318,2.6),(348,2.0),(90,1.9))):
            o=A(math.cos(math.radians(a)),math.sin(math.radians(a)),0); c=A(0,6,0); P=[]; top=cave_ray(c+o*A(1,1.25,0)*rng.uniform(15,27)+Z*10,Z); P.append((*(top+Z*6),r0*1.15)); P.append((*(top-Z*2),r0))
            for z,e in ((24,1.0),(15,1.2),(7,1.3),(1.5,1.6)):
                aa=a+rng.normal(0,4)+(15-z)*.7*(1 if i%2 else -1); oo=A(math.cos(math.radians(aa)),math.sin(math.radians(aa)),0); h=cave_ray(c+Z*z,oo)
                if h is None: continue
                P.append((*(h-oo*r0*e*.75),r0*(.95-.35*(24-z)/24)))
            l=np.array(P[-1][:3]); oo=unit(A(l[0],l[1]-6,0)); s=A(-oo[1],oo[0],0)*(1 if i%2 else -1); P.append((*(l-oo*5+s*4-Z*1.0),r0*.42)); P.append((*(l-oo*9+s*7-Z*2.6),r0*.2))
            S=rootpath(b,P,'barkdark' if i%3 else 'bark',8,4,.11,'Vein%d'%(i%3+1),(0,6,9),.15,.05); info['roots'].append([round(float(v),1) for v in S[len(S)//2][:3]])
            for j in range(3): q=S[int(len(S)*rng.uniform(.25,.75))]; d=unit(A(-q[0],6-q[1],0))+A(-d_(q)[1],d_(q)[0],0)*rng.uniform(-1.4,1.4); e=q[:3]+d*rng.uniform(3,6)-Z*rng.uniform(4,9); rootpath(b,[(*q[:3],q[3]*.5),(*((q[:3]+e)/2+Z*1.5),q[3]*.36),(*e,q[3]*.10)],'barkdark',5,3,.08,'Vein%d'%(j+1) if j==0 else None,(0,6,9),.16)
        for i in range(16):                                   # hair roots from the roof
            s=A(rng.uniform(-30,30),rng.uniform(-34,46),8.)
            if cavefield(s[None])[0]<4: continue
            p=cave_ray(s,Z); 
            if p is None: continue
            L=min(p[2]-12,rng.uniform(4,13)); rootpath(b,[(*(p+Z),.45),(*(p+A(rng.normal(0,1),rng.normal(0,1),-L*.5)),.28),(*(p+A(rng.normal(0,1.6),rng.normal(0,1.6),-L)),.04)],'barkdark',4,3,.05)
    with mesh(b,'Moss'):                                      # moss that glows by itself, in patches; colour, not light
        sp=[]
        for i in range(120):
            a=rng.random()*6.283; z=rng.uniform(1,22)*rng.random()**.6; s=A(rng.uniform(-14,14),rng.uniform(-20,34),max(2,z)); 
            if cavefield(s[None])[0]<1: continue
            p=cave_ray(s,A(math.cos(a),math.sin(a),rng.uniform(-.2,.1)))
            if p is None: continue
            n=cavenormal(p); m='teal' if mnoise.noise(Vector(p*.06))>.0 else 'lilac'; tuft(b,p+n*.1,rng.uniform(1.5,3.4),int(rng.integers(10,18)),rng.uniform(.75,1.25),'fern' if i%3==0 else m,n,.50,.10); 
            if i%8==0: sp.append([round(float(v),1) for v in p+n*3])
        info['moss']=sp[:8]
        for i in range(150): a=rng.random()*6.283; q=POOLS[i%3]; f=rng.uniform(1.03,1.45); p=A(q[0]+q[2]*f*math.cos(a),q[1]+q[3]*f*math.sin(a),0.); tuft(b,p,.9,4,.95,'teal' if i%4 else 'lilac',lift=.35) if cavefield(p[None]+Z*2)[0]>.8 else None
    with mesh(b,'Mushrooms'):
        k=0
        for i in range(300):
            if k>=30: break
            q=POOLS[i%3] if i%2 else None; a=rng.random()*6.283; p=A(q[0]+q[2]*1.25*math.cos(a),q[1]+q[3]*1.25*math.sin(a),0) if q else A(rng.uniform(-36,36),rng.uniform(-40,54),0); e=cavefield((p+Z*2)[None])[0]
            if e<.9 or (q is None and e>5) or any(math.hypot(p[0]-s[0],p[1]-s[1])<s[2]+.9 for s in stal) or math.hypot(p[0]-ALTAR[0],p[1]-ALTAR[1])<10.5 or any(((p[0]-w[0])/w[2])**2+((p[1]-w[1])/w[3])**2<1.15 for w in POOLS): continue
            k+=1; h=rng.uniform(1.0,2.9)
            for j in range(int(rng.integers(2,5))): t=j*2.3; shroom2(b,p+A(math.cos(t),math.sin(t),0)*(.0 if j==0 else rng.uniform(.6,1.4)),h*(1 if j==0 else rng.uniform(.35,.7)),h*(.42 if j==0 else .26),('lilac','teal','violet')[k%3])
    with mesh(b,'Water'):
        for x,y,rx,ry in POOLS: b.f.append([np.array([A(x+rx*1.04*math.cos(a),y+ry*1.04*math.sin(a),-.55) for a in np.linspace(0,2*math.pi,14,endpoint=False)]),'lilac',np.linspace(-.35,-.1,14),None,0,'Water'])
    info['drips']=drips[:16]; info['stalagmites']=[[round(float(v),1) for v in s] for s in stal]; info['colliders']=colliders(); return info
def d_(q): return unit(A(q[0],q[1]-6,0))
def shroom2(b,p,h,r,m): shroom(b,p,h,r,m)
def colliders(cell=4.):
    """floor boxes (x0,y0,x1,y1,top) and wall segments traced from the field at knee height"""
    from skimage.measure import find_contours, approximate_polygon
    xs=np.arange(-56,56,cell); ys=np.arange(-76,72,cell); fl=[]
    for y in ys:
        row=[]
        for x in xs:
            c=A(x+cell/2,y+cell/2,2.); d=cavefield(c[None])[0]; pool=any(((c[0]-q[0])/q[2])**2+((c[1]-q[1])/q[3])**2<.80 for q in POOLS); row.append(None if d<-6 else (-2.4 if pool else 0.))
        i=0
        while i<len(row):
            if row[i] is None: i+=1; continue
            j=i
            while j<len(row) and row[j]==row[i]: j+=1
            fl.append([float(xs[i]),float(y),float(xs[i]+(j-i)*cell),float(y+cell),row[i]]); i=j
    out=[]                                                      # merge equal rows
    for f in fl:
        for g in out:
            if g[0]==f[0] and g[2]==f[2] and g[4]==f[4] and abs(g[3]-f[1])<1e-6: g[3]=f[3]; break
        else: out.append(f)
    h=.5; gx,gy=np.arange(-60,60,h),np.arange(-78,74,h); G=np.stack(np.meshgrid(gx,gy,indexing='ij'),-1).reshape(-1,2); D=np.max([cavefield(np.c_[G,np.full(len(G),z)]) *1. if False else -cavefield(np.c_[G,np.full(len(G),z)]) for z in (3.,)],0).reshape(len(gx),len(gy)); W_=[]
    for c in find_contours(D,0.):
        c=approximate_polygon(c,1.6)
        for p,q in zip(c[:-1],c[1:]): W_.append([round(float(v),1) for v in (gx[0]+p[0]*h,gy[0]+p[1]*h,gx[0]+q[0]*h,gy[0]+q[1]*h)])
    return dict(floor=out,walls=W_)
# ================================================================== chests: origin = middle of the base; lid parts keep their place
def chest(b,kind):
    W2,D2,H=(2.7,1.65,2.1) if kind!='guardian' else (3.1,1.9,2.35); fr={'secret1':'stone','standard':'iron','guardian':'stonec'}[kind]; pl={'secret1':'plank','standard':'plankb','guardian':'barkdark'}[kind]; rng=b.rng; g={'secret1':'violet','standard':'teal','guardian':'violet'}[kind]
    def fram(c,s,R=np.eye(3),t=0.): b.block(c,s,fr,R,bev=.14,jit=.02 if fr=='iron' else .035,chip=.0 if fr=='iron' else .22,tone=t+.03,angle=4)
    with mesh(b,'Body'):
        for i in range(3):                                    # planks, front/back and sides
            z=.35+(H-.45)*(i+.5)/3; h=(H-.45)/3-.03; [b.block((0,s*(D2-.12),z),(W2*2-.3,.26,h),pl,bev=.12,jit=.02,tone=rng.uniform(-.08,.06),grain=X) for s in (1,-1)]; [b.block((s*(W2-.12),0,z),(.26,D2*2-.3,h),pl,bev=.12,jit=.02,tone=rng.uniform(-.08,.06),grain=Y) for s in (1,-1)]
        b.block((0,0,.28),(W2*2-.2,D2*2-.2,.3),pl,bev=.1,tone=-.1,grain=X)
        for sx in (1,-1):
            for sy in (1,-1): fram((sx*(W2-.12),sy*(D2-.10),H/2),(.72,.66,H),rot(Z,rng.normal(0,1.2))); fram((sx*(W2-.12),sy*(D2-.10),.18),(.95,.88,.42))
            fram((sx*(W2+.0),0,H-.20),(.46,D2*2-.6,.42))
        for sy in (1,-1): fram((0,sy*(D2+.0),H-.20),(W2*2-.7,.46,.42)); fram((0,sy*(D2-.02),.30),(W2*2-.8,.36,.34))
        b.lathe([(1.0,H-.62),(.8,H-.35),(.35,H-.12),(0,H-.05)],9,'gold',lambda i:.05*i,cap0=False); n=0
        for i in range(26): a=i*2.4; r=.40*math.sqrt(i); x,y=r*math.cos(a)*1.02,r*math.sin(a)*.62; b.push(rot(A(rng.normal(),rng.normal(),.2),rng.uniform(5,45)),(x,y,H-.30-.10*r+.2*(r<1))); b.lathe([(.22,-.04),(.22,.04)],6,'gold',lambda i:.1*i+rng.uniform(-.05,.1)); b.pop()
        b.block((0,0,H-.75),(W2*2-.5,D2*2-.5,.3),'gold',bev=.1,jit=.0,tone=-.2)
    with mesh(b,'Lid'):
        N=7; arch=lambda t,e:A(0,D2*1.0*math.cos(t)*e,H+.04+(1.55 if kind!='guardian' else 1.7)*math.sin(t)*e)
        for i in range(N):
            a0,a1=math.pi*i/N+.015,math.pi*(i+1)/N-.015; V=[arch(a,e)+X*x for a in (a0,a1) for e in (.88,1.0) for x in (-W2+.2,W2-.2)]; b.hull([v+rng.normal(0,.012,3) for v in V],pl,rng.uniform(-.08,.08),grain=X)
        for sx in (1,-1):
            for i in range(5):                                # stone hoops at both ends
                a0,a1=math.pi*i/5+.01,math.pi*(i+1)/5-.01; V=[arch(a,e)+X*(sx*(W2-.12)+x) for a in (a0,(a0+a1)/2,a1) for e in (.90,1.13) for x in (-.36,.36)]; b.hull([v*1+rng.normal(0,.022,3) for v in V],fr,rng.uniform(-.05,.08),angle=6)
            b.face(np.array([arch(a,.95)+X*sx*(W2-.18) for a in np.linspace(0,math.pi,8)])[::1 if sx>0 else -1],pl,-.05,Y); 
        b.face(np.array([A(x,y,H+.05) for x,y in ((-W2+.2,-D2*.88),(-W2+.2,D2*.88),(W2-.2,D2*.88),(W2-.2,-D2*.88))]),'dark',.1)
        for sy in (1,-1): fram((0,sy*(D2+.0),H+.18),(W2*2-.75,.42,.34))
        if kind!='standard': fram((0,0,H+1.62 if kind=='secret1' else H+1.78),(.01 if kind=='secret1' else 1.0,1.1,.30)) if kind=='guardian' else None
        O=lambda s,sy=1.25:[(s*math.sin(a),s*sy*math.cos(a)) for a in np.arange(4)*math.pi/2]                                    # the lock: a framed diamond
        zc=H+.18; yf=D2+.10
        if kind=='standard': b.block((0,yf+.05,zc-.10),(1.15,.34,1.35),'bronze',bev=.2,jit=.01,tone=.05); b.gem((0,yf+.24,zc-.05),Y,.36,.05,.16,'teal',6,.05,band=.5)
        else:
            s=.98 if kind=='secret1' else 1.12; q=.60*s; o1,i1=np.array(O(s)),np.array(O(q)); 
            for j in range(4):
                k=(j+1)%4; V=[A(p[0],yy,zc+p[1]) for p in (o1[j],o1[k],i1[j],i1[k]) for yy in (yf-.25,yf+.20)]+[A(*((p*.86+r_*.14)[[0]]),yf+.32,zc+(p*.86+r_*.14)[1]) for p,r_ in ((o1[j],i1[j]),(o1[k],i1[k]),(i1[j],o1[j]),(i1[k],o1[k]))]; b.hull(V,'stone' if kind=='secret1' else 'gold',.12,angle=4)
        if kind=='guardian':
            for sx in (1,-1):                                  # branch horns of the guardian
                S=rootpath(b,[(sx*1.0,D2*.55,H+1.35,.24),(sx*1.7,D2*.75,H+1.95,.22),(sx*2.5,D2*.72,H+2.2,.17),(sx*3.0,D2*.55,H+2.9,.08),(sx*2.95,D2*.45,H+3.4,.02)],'antler',6,3,.06); 
                for t,d in ((.35,(sx*.1,.5,1)),(.6,(sx*.9,.3,.5))): p=S[int(t*len(S))]; b.tube([(*p[:3],p[3]*.8),(*(p[:3]+unit(d)*.4),p[3]*.45),(*(p[:3]+unit(d)*.8+Z*.1),.01)],4,'antler',lambda i:.06*i)
                b.block((sx*(W2+.02),0,H+.75),(.42,.6,.8),'gold',bev=.2,jit=.02)
    if kind!='standard':
        with glow(b): s=.52 if kind=='secret1' else .60; b.gem((0,D2+.18,H+.18),Y,s,.05,.34,'violet',4,.05,band=.3,side=X,sq=1.0)
        # stretch the gem to the tall diamond of the sheet
        for f in b.f:
            if f[5]=='glow': f[0][:,2]=H+.18+(f[0][:,2]-H-.18)*1.28; f[5]='LidGlow'
    if kind=='guardian':
        with glow(b,'BodyGlow'): [rune(b,(sx*1.75,D2+.02,H*.52),Y,Z,.62,5,.13) for sx in (1,-1)]
    if kind!='standard':
        with mesh(b,'Lid'):
            for i in range(4 if kind=='secret1' else 3): x=[2.4,-2.5,1.6,-1.2][i]; tuft(b,(x,.35,H+1.68),.7,8,.66,'ivy'); [ivy(b,(x+rng.uniform(-.5,.5),D2*.80,H+1.32),(0,1,.5),rng.uniform(.3,.6),.52) for _ in range(2)]
        with mesh(b,'Body'):
            for x,L in ((2.45,1.6),(1.2,1.0),(-2.4,1.3),(-1.4,.7),(2.7,1.2)): ivy(b,(x,D2+.22,H-.1),(0,1,.1),L,.52)
            for i in range(4): ivy(b,(W2+.15,rng.uniform(-1.2,1.2),H-.05),(1,0,.1),rng.uniform(.7,1.8),.52); ivy(b,(-W2-.15,rng.uniform(-1.2,1.2),H-.05),(-1,0,.1),rng.uniform(.6,1.5),.5)
    with mesh(b,'Body'):
        if kind=='secret1':                                   # it stands in its own little garden
            for i in range(13): a=i*.483+rng.normal(0,.1); fern(b,(3.1*math.cos(a),2.1*math.sin(a),0),6,rng.uniform(.9,1.5),'fern' if i%3 else 'ivy') if not(.9<a<2.2) else None
            for p,h,r in (((-3.3,1.1,0),1.55,.50),((-3.0,1.9,0),.95,.34),((-3.75,1.7,0),.8,.28),((3.3,1.1,0),1.2,.40),((3.6,.4,0),.8,.28)): shroom(b,p,h,r,'lilac')
            for f in b.f:
                if f[5]=='glow': f[5]='BodyGlow'
            [boulder(b,p,r,'stone',.3) for p,r in (((1.9,2.3,.1),.48),((-1.7,2.4,.05),.32),((3.0,1.9,.05),.3))]
    return dict(hinge=[0,-D2,H+.04])
def toxic(b):
    with mesh(b,'Stem'):
        P=[(1.75,-.4),(1.55,.15),(1.12,1.0),(.92,2.1),(.98,3.1),(1.25,3.9)]; b.lathe(P,9,'stem',lambda i:-.18+.07*i,jit=.05); [b.gem((1.05*math.cos(a),1.05*math.sin(a),h),A(math.cos(a),math.sin(a),.2),.24,.1,.16,'stem',6,.05) for a,h in ((.7,1.6),(1.6,2.6),(2.9,1.9),(4.4,2.4),(5.4,1.5))]
        for i in range(16): a=i*2.4; r=1.5+.5*(i%3); fern(b,(r*math.cos(a),r*math.sin(a),-.05),5,b.rng.uniform(1.2,2.0),('fern','ivy')[i%2])
        for a,h,r,d in ((.5,1.9,.75,3.0),(2.7,1.5,.6,3.1),(4.3,1.1,.42,2.6),(5.6,.9,.35,3.2)): shroom(b,(d*math.cos(a),d*math.sin(a),0),h,r,'lilac',n=7)
        for f in b.f:
            if f[5]=='glow': f[5]='StemGlow'
        [boulder(b,(2.6*math.cos(a),2.6*math.sin(a),0),.45,'stone',.5) for a in (1.4,3.6)]
    z=3.7; prof=[(4.30,-.55),(4.42,-.22),(3.75,.62),(2.75,1.45),(1.75,2.15),(.85,2.62),(0,2.80)]; n=13; b.rng=np.random.default_rng(4); w=1+.045*b.rng.normal(0,1,n)
    def pt(a,t): i=min(int(t),len(prof)-2); f=t-i; r=lerp(prof[i][0],prof[i+1][0],f); zz=lerp(prof[i][1],prof[i+1][1],f); return A(math.cos(a)*r,math.sin(a)*r,z+zz)
    with mesh(b,'Cap'):
        b.rings([np.array([pt(a,i)*A(w[j],w[j],1)+Z*.22*math.sin(a*3+1)*(i<2) for j,a in enumerate(np.arange(n)*2*math.pi/n)]) for i in range(len(prof))],'cap',lambda i:[-.22,-.10,.02,.07,.10,.14,.16][i],False,False,grain=Z)
        G=np.arange(26)*math.pi/13                             # gills: folded underside
        R=[np.array([A(math.cos(a)*r,math.sin(a)*r,z+zz+(.16 if j%2 else -.10)*(q)) for j,a in enumerate(G)]) for r,zz,q in ((1.15,-.95,.5),(2.5,-.72,1),(4.24,-.50,.35))]
        with glow(b,'CapGlow'): b.rings(R[::-1],'toxic',lambda i:-.22+.13*i,False,False)
    with glow(b,'CapGlow'):
        for a,t,r in ((.2,1.5,.62),(1.25,1.2,.45),(2.0,2.4,.60),(3.0,1.5,.55),(3.9,2.2,.45),(4.6,1.1,.62),(5.5,2.0,.5),(.9,3.2,.42),(4.3,3.4,.40),(2.6,.9,.30),(5.9,.9,.32),(5.0,2.9,.28)):
            dt=r/1.0; da=r/max(.9,pt(a,t)[0]**2+pt(a,t)[1]**2)**.5 if False else r/max(.9,math.hypot(*pt(a,t)[:2])); w_=b.rng.uniform(.8,1.12,8); up=lambda q,l:q+unit(A(q[0],q[1],4.5))*l
            q=[up(pt(a+da*1.2*math.cos(k)*w_[j],np.clip(t+dt*.8*math.sin(k)*w_[j],.05,4.9)),.09) for j,k in enumerate(np.arange(8)*.7854)]; c=up(pt(a,t),.20)
            for j in range(8): e=[q[j],q[(j+1)%8],c]; nn=np.cross(e[1]-e[0],e[2]-e[0]); b.face(e if nn.dot(c-A(0,0,2))>0 else e[::-1],'toxic',A(-.08,-.08,.2) if nn.dot(c-A(0,0,2))>0 else A(.2,-.08,-.08))
    return dict(capPivot=[0,0,z+.1])
def entrance(b):
    rng=b.rng
    with mesh(b,'Hollow'):
        for i in range(11):                                    # roots that knot themselves into a mouth
            t=i/10; k=(i-5)/5; y=-4.5*abs(k)+rng.uniform(-1,1); x0=-13-rng.uniform(0,3); hh=12.3-3.0*abs(k)+rng.uniform(-1.6,1.9); r=rng.choice([.8,1.2,1.7,2.1])*rng.uniform(.9,1.1); k=k*rng.choice([1,1,-.8]) if i not in(0,10) else k
            P=[(x0+rng.normal(0,1),y+k*3.4,-2,r*1.1),(-10.8+rng.normal(0,.5),y+k*1.6,3.6,r*1.15),(-6.6,y+rng.normal(0,.7),hh*.80,r),(0+rng.normal(0,1),y+rng.normal(0,.8),hh,r*.95),(6.6,y+rng.normal(0,.7),hh*.80,r),(10.8+rng.normal(0,.5),y-k*1.0,3.6,r*1.1),(14+rng.uniform(0,2.5),y+k*3.0,-2,r)]
            rootpath(b,P,'bark' if i%3 else 'barkdark',7,3,.10,'Vein' if i in (3,5,7,9) else None,(0,22,4),.17,.07)
        for i in range(13): a=math.radians(rng.uniform(172,212) if i%2 else rng.uniform(328,368)); r=rng.uniform(14.5,18); q=A(r*math.cos(a),r*.62*math.sin(a)-2,0); rootpath(b,[(*(q*.7+Z*3.5),1.1),(*(q+Z*.9),.8),(*(q*1.35+A(0,0,-1.2)),.25)],'barkdark',6,3,.09)
        for i in range(16): a=math.radians(rng.uniform(160,380)); r=rng.uniform(13,18); boulder(b,(r*math.cos(a),r*.85*math.sin(a)-2.5,.4),rng.uniform(1.6,3.6),None,.5)
        for x,y,r in ((-9.6,5.2,2.0),(10.0,4.8,2.4),(-13,7,1.4),(13,8,1.2)): boulder(b,(x,y,.3),r,None,.7)
        # throat: a dark funnel going down to the light
        n=11; R=[]
        for rx,rz,y,cz in ((9.6,8.6,2.0,3.6),(8.4,7.6,-1.5,3.4),(6.6,6.0,-6,2.4),(5.0,4.6,-10,1.0)): R.append(np.array([A(rx*math.cos(t)*rng.uniform(.95,1.05),y,cz+rz*math.sin(t)*rng.uniform(.95,1.05)) for t in np.arange(n)*2*math.pi/n]))
        for i in range(3):
            for j in range(n): k=(j+1)%n; q=[R[i][j],R[i][k],R[i+1][k],R[i+1][j]]; nn=np.cross(q[1]-q[0],q[2]-q[0]); inn=A(0,q[0][1],3)-np.mean(q,0); b.face(q if nn.dot(inn)>0 else q[::-1],'stonedark',-.05-.10*i,None)
        for i in range(12): a=math.radians(rng.choice([rng.uniform(150,390),rng.uniform(-20,28),rng.uniform(152,200)])); fern(b,(rng.uniform(11,15)*math.cos(a),rng.uniform(7,10)*math.sin(a),0),7,rng.uniform(2.4,4),'fern')
        for i in range(9): x=rng.uniform(-8,8); tuft(b,(x,rng.uniform(-2,2.5),13.2-abs(x)*.42),1.7,7,2.0,'moss'); ivy(b,(x,3.2,11.6-abs(x)*.5),(0,1,.1),rng.uniform(1.5,3.6),1.4,'fern')
        for x,y,h,r in ((-8.2,6.4,2.2,1.0),(-9.4,7.4,1.3,.6),(8.6,6.8,1.8,.8),(9.8,6.2,1.1,.5)): shroom(b,(x,y,0),h,r,'lilac')
        for f in b.f:
            if f[5]=='glow': f[5]='MushGlow'
    with glow(b,'Portal'): e=R[3]; c=e.mean(0); [b.face([e[(j+1)%n]+Y*.2,e[j]+Y*.2,c+Y*.2] if np.cross(e[j]-e[(j+1)%n],c-e[(j+1)%n])[1]>0 else [e[j]+Y*.2,e[(j+1)%n]+Y*.2,c+Y*.2],'violet',A(-.2,-.2,.25)) for j in range(n)]
    return dict(portal=[0,-9.8,1.0])
def build(what):
    reset(); os.path.exists(AT.path) or AT.paint(); info={}
    def put(name,f,at=(0,0,0),seed=1,**k):
        b=B(AT,seed); b.dens=k.pop('dens',.12); r=f(b) or {}
        for q in b.f:
            if name=='HiddenCave' and q[5]=='glow': q[5]='GlowTeal' if q[1]=='teal' else 'GlowLilac'
            if q[5]=='Stones': q[5]='StonesA' if q[0].mean(0)[1]>=0 else 'StonesB'
        ob=b.finish(name,**k)
        for o in ob: 
            for v in ():pass
            o.location=at; print(o.name,tris(o),flush=True)
        bpy.context.view_layer.update(); r['parts']={o.name:tris(o) for o in ob}; r['at']=list(at); info[name]=r; return ob
    if what=='props':
        O=put('BossGate',gate,(0,0,0),7,aod=5,rays=20,dens=.10,floor=-.02)+put('ToxicMushroom',toxic,(60,0,0),3,aod=1.6,dens=.35,floor=-.02)+put('CaveEntrance',entrance,(100,0,0),5,aod=6,dens=.11,floor=-.6)
        for i,k in enumerate(('standard','guardian','secret1')): O+=put('chest_'+k,lambda b,k=k:chest(b,k),(60+i*14,40,0),4+i,aod=1.1,dens=.42,floor=-.02)
        f='Props2'; 
    if what=='arena': O=put('BossArena',arena,(0,0,0),11,aod=9,rays=14,dens=.055); f='Arena'
    if what=='cave': O=put('HiddenCave',cave,(0,0,0),9,aod=9,rays=14,dens=.06,sky=.06,aok=.55); f='Cave'
    json.dump(info,open(f'{W}/{what}.json','w')); bpy.ops.wm.save_as_mainfile(filepath=f'{W}/{f}.blend')
    M=ref_marks((0,0,0)); 
    for o in O: o.select_set(True)
    export(f'{W}/{f}.fbx',O+M)
if __name__=='__main__':
    if sys.argv[1]=='atlas': AT.paint()
    if sys.argv[1]=='build': build(sys.argv[2])
