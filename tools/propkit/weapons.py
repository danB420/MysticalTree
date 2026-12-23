"""The 28 weapons. Grip at the origin, shaft +Z (Roblox +Y), edge / aim +Y (Roblox -Z). Usage: weapons.py build|sheet [ids]"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from pk import *
import json, pk
QL=[1.]                                                    # spline quality, lowered for the richest weapons
def spline(p,n=6): return pk.spline(p,max(1,int(round(n*QL[0]))))
MATS={
 'wood':(('2c1c16','553726','7f5638','ad8053'),'wood'),'wooddark':(('1a1214','35221f','56382d','7d5641'),'wood'),'birch':(('5d5148','97897a','cbbda6','efe6d2'),'wood'),'root':(('2a1d1c','4f372c','77563d','a37f58'),'wood'),
 'char':(('120d10','2a1d1f','463030','6d4a40'),'wood'),'willow':(('38322a','62573f','8f8159','bfb183'),'wood'),'yew':(('3a1d16','70392a','a05b3a','cf9159'),'wood'),'leather':(('2a1714','4f2c22','764633','a16b4b'),'cloth'),
 'cord':(('4a3a2c','7b644a','a88d68','d1ba90'),'cloth'),'violet':(('2c1c46','4a3070','6c4a9a','9471c4'),'cloth'),'iron':(('2b2d36','4c505c','757a86','a9aeb6'),'metal'),'irondark':(('1b1c24','343641','535662','7e828c'),'metal'),
 'steel':(('454c5c','7a8492','aab3bd','e2e7ea'),'metal'),'silver':(('5a6484','8f9cbc','c1cde2','f3f7ff'),'metal'),'bronze':(('3c2618','70492a','a87540','dbad6a'),'metal'),'gold':(('5c3a16','a06c25','d9a440','ffe08c'),'metal'),
 'palegold':(('8a6a3c','c8a566','efd79c','fff6d8'),'metal'),'verdigris':(('22413e','3d6b62','66988a','9cc6b2'),'metal'),'bone':(('594737','9a8468','d0bd9c','f4ead2'),'stone'),'antler':(('4c3a2e','846a52','b89b78','e6d2ac'),'wood'),
 'stone':(('34323e','57545f','807c86','aeaab0'),'stone'),'moss':(('24351d','3e5a2a','62833a','93b255'),'leaf'),'leaf':(('1f3d2a','356340','56904f','8fc06c'),'leaf'),'willowleaf':(('3a5138','5d7e4c','8aab66','bcd48f'),'leaf'),
 'goldleaf':(('7a4a18','b9802c','e3b34c','fbe49a'),'leaf'),'oakleaf':(('3c3a1a','6b6a28','9a9a3c','cbc968'),'leaf'),'autumn':(('5a2016','97401f','cc6c2c','f0a850'),'leaf'),'thorn':(('2b1420','55283a','843f4c','bd7068'),'wood'),
 'briar':(('1f2a20','37493a','56694a','839566'),'wood'),'rose':(('5a1230','97244a','cf4b6a','f59aa6'),'leaf'),'capred':(('55161c','94302a','c9543a','ef9058'),'leaf'),'cream':(('8d7a66','c4b196','e8dcc0','fffbea'),'cloth'),
 'dark':(('0b080d','160f17','241a24','382a35'),'cloth'),'chitin':(('17121a','2c2128','463640','6b5860'),'metal'),'amberwing':(('7a4313','bd7a23','eab548','ffe89a'),'gem'),'feather':(('3b2a26','6d4f3c','a17d56','d5b483'),'leaf'),
 'featherwhite':(('75685e','ad9f90','ddd3c2','fbf7ec'),'leaf'),'lotus':(('843566','c4609a','eb9cc4','ffe0ee'),'leaf'),'dawn':(('b0565c','de8a72','f6c08c','fff1d0'),'metal'),
 'blue':(('1b3a8a','2f6fd0','63aef2','d2f0ff'),'gem'),'cyan':(('125a78','2498b4','63d4dc','dbfffb'),'gem'),'purple':(('3a2290','6a45cc','a07df0','e8d8ff'),'gem'),'amber':(('8a3e10','d07a1c','f7b83e','fff2b0'),'gem'),
 'ember':(('7a1a10','cf4218','f98a30','ffe68c'),'gem'),'green':(('125a3c','279a62','66d890','e0ffdc'),'gem'),'sky':(('2b5f9c','569cd2','98d2f0','f0fdff'),'gem'),'pink':(('8a2a68','cf559a','f598c8','ffe8f4'),'gem'),
 'sun':(('d88a2c','f8c04c','ffe590','fffdec'),'gem'),'teal':(('0f5f58','1f9c88','5fdcb8','ddfff0'),'gem'),'ice':(('6f9cd0','a4cdf0','d6f0ff','ffffff'),'gem'),'barrow':(('3a2f2c','6b5850','988471','c8b69c'),'stone'),
 'sap':(('2f5a48','5c9670','a3cf94','f0f6cf'),'metal'),'cloud':(('7f93b8','b1c5de','dcebf6','ffffff'),'cloth'),'turf':(('28402a','456a35','6e9648','a6c86c'),'leaf')}
AT=Atlas('WeaponAtlas',MATS)
X,Y,Z=A(1,0,0),A(0,1,0),A(0,0,1); GL={}                     # GL: glow colour of each weapon (Studio)
def wrap(b,z0,z1,r,n,mat,tone=0.,sides=7,over=.16,yc=lambda z:0.):
    """bound grip: bands that swell and sink"""
    P=[]
    for i in range(n): a,c=lerp(z0,z1,i/n),lerp(z0,z1,(i+1)/n); d=c-a; P+=[(r*.96,a),(r*(1+over),a+d*.5)]
    P.append((r*.98,z1)); b.rings([np.c_[np.cos(np.arange(sides)*2*math.pi/sides)*q*.92,np.sin(np.arange(sides)*2*math.pi/sides)*q*1.12+yc(z),np.full(sides,z)+.03*np.sin(np.arange(sides)*2*math.pi/sides)] for q,z in P],mat,lambda i:tone+(.12 if i%2 else -.14),grain=(1,.2,0))
def ring(b,z,r,h,mat,sides=8,tone=0.,yc=0.): b.lathe([(r*.86,z-h/2),(r,z-h*.25),(r,z+h*.25),(r*.86,z+h/2)],sides,mat,lambda i:tone+(.12 if i in(1,2) else -.05),c=(0,yc,0))
def torus(b,c,axis,R,r,mat,n=14,m=5,tone=0.,a0=0.,a1=2*math.pi,taper=0.,sq=1.):
    ax=unit(axis); x=unit(np.cross(ax,Z if abs(ax[2])<.9 else X)); y=np.cross(ax,x); full=abs(a1-a0)>6.28; c=np.array(c,float); Rg=[]
    for i in range(n+(0 if full else 1)):
        a=a0+(a1-a0)*i/n; o=x*math.cos(a)+y*math.sin(a); q=r*(1-taper*abs(2*i/n-1)**2); Rg.append(np.array([c+o*(R+q*math.cos(t))-ax*q*sq*math.sin(t) for t in np.arange(m)*2*math.pi/m]))
    if full: Rg.append(Rg[0])
    b.rings(Rg,mat,tone,not full,not full)
def vine(b,P,r,mat='root',sides=4,n=4,tone=0.,**k): return b.tube(spline(P if len(P[0])>3 else [(*p,r) for p in P],n),sides,mat,tone,**k)
def helix(z0,z1,r,turns,a0=0,n=10,yc=lambda z:0.,xs=1.,ys=1.): return [(math.cos(a0+turns*2*math.pi*t)*(r(t) if callable(r) else r)*xs,math.sin(a0+turns*2*math.pi*t)*(r(t) if callable(r) else r)*ys+yc(lerp(z0,z1,t)),lerp(z0,z1,t)) for t in np.linspace(0,1,n)]
def tuft(b,c,rad,n,size,mat='moss',up=Z,w=.42):
    for i in range(n): a=i*2.4; o=unit(np.cross(up,A(math.cos(a),math.sin(a),.3))); q=.25+.75*math.sqrt(i/n); b.leaf(np.array(c)+o*rad*q*.6+up*.03,o*q+up*.35,up+o*.2,size*b.rng.uniform(.8,1.2),mat,w,.06*(1-q),two=False)
def antler(b,p,s,H,W,r=.09,mat='antler',tone=0.,back=0.,tines=4,sides=5):
    """one side; s = -1/+1 along x"""
    p=np.array(p,float); P=[p,p+A(s*W*.45,-.05*H+back*.2,H*.16),p+A(s*W*.95,-.14*H+back*.5,H*.42),p+A(s*W*1.0,-.08*H+back*.8,H*.72),p+A(s*W*.72,.02*H+back,H)]
    S=spline([(*q,lerp(r,r*.22,(i/4)**1.1)) for i,q in enumerate(P)],3); b.tube(S,sides,mat,lambda i:tone-.12+.3*i/len(S))
    for k in range(tines):
        t=.18+.68*k/max(1,tines-1); q=S[int(t*(len(S)-1))]; L=H*(.34-.05*k)*(1 if k else .85); d=unit(A(s*(.35-.5*t),.75 if k%2==0 else .25,.95)); b.tube([q*A(1,1,1,.85),(*(q[:3]+d*L*.5+A(s*.04,.04,0)),q[3]*.6),(*(q[:3]+d*L+A(0,-.02,L*.12)),.008)],4,mat,lambda i:tone+.13*i)
def flame(b,p,h,r,mat,n=5,lean=(0,0,0),tone=0.,tw=.45):
    """a lick of fire: fat foot, a waist, a tip that curls"""
    p=np.array(p,float); L=np.array(lean,float); sd=unit(np.cross(Z,L+A(.01,0,0))) ; w=b.rng.choice([-1.,1.]); st=((0,.30),(.12,.85),(.28,1),(.46,.72),(.64,.46),(.82,.24),(1,0))
    b.rings([np.array([p+Z*h*t*(1-.10*t)+L*t**1.6+sd*w*r*.75*math.sin(t*5.2)*t+q*r*A(math.cos(j*2*math.pi/n+tw*i),math.sin(j*2*math.pi/n+tw*i),0) for j in range(n)]) for i,(t,q) in enumerate(st)],mat,lambda i:tone+.30-.075*i,grain=Z)
def star(b,c,R,r,mat,axis=X,n=4,th=.12,tone=0.,a0=0.):
    ax=unit(axis); x=unit(np.cross(ax,Y if abs(ax[1])<.8 else Z)); y=np.cross(ax,x); c=np.array(c,float); O=[c+(x*math.cos(a0+i*math.pi/n)+y*math.sin(a0+i*math.pi/n))*(R if i%2==0 else r) for i in range(2*n)]
    for sg in (1,-1):
        for i in range(2*n): q=[c+ax*th*sg,O[i],O[(i+1)%(2*n)]]; b.face(q if sg>0 else q[::-1],mat,A(.2,0,0)+tone+(.12 if i%2 else -.08))
def string(b,a,c,mat='cord',r=.02,mid=None,layer=None):
    P=[a]+([mid] if mid is not None else [])+[c]; o=b.layer; b.layer=layer or o; b.tube([(*p,r) for p in P],3,mat,.2); b.layer=o
def pommel(b,z,r,mat,n=6,sq=1.): b.gem((0,0,z),Z,r,r*1.05,r*.8,mat,n,band=.35,sq=sq)
class glow:
    def __init__(s,b): s.b=b
    def __enter__(s): s.b.layer='glow'
    def __exit__(s,*a): s.b.layer='main'
D={}
def weapon(f): D['w_'+f.__name__]=f; return f
# ================================================================== warrior
@weapon
def sword_starter(b):
    b.blade([(.62,0,.27,.27,.075),(1.2,0,.265,.265,.075),(1.35,0,.21,.265,.07),(1.5,0,.26,.262,.07),(2.6,0,.24,.24,.062),(2.72,0,.24,.19,.06),(2.86,0,.235,.235,.06),(3.4,0,.215,.215,.05),(3.95,0,0,0,.012)],'iron','steel',fuller=.45)
    wrap(b,-.42,.42,.115,6,'leather'); ring(b,.46,.15,.10,'bronze')
    G=[(0,-.86,.62,.085),(0,-.5,.50,.12),(0,0,.52,.15),(0,.5,.50,.12),(0,.86,.62,.085)]; b.tube(spline(G,2),6,'wood',lambda i:.05,sq=.95,jag=.06)
    for y in (-.84,.84): b.lathe([(.10,-.07),(.125,0),(.10,.07)],6,'bronze',.05,c=(0,y,.61))
    b.lathe([(.10,-.46),(.17,-.56),(.18,-.68),(.10,-.80),(.04,-.84)][::-1],7,'wood',.05); ring(b,-.47,.135,.08,'bronze')
    vine(b,[(.10,-.1,.40),(.16,.12,.5),(.02,.17,.58),(-.13,.05,.52),(-.12,-.12,.44)],.028,'cord',4,2)     # a strip of cloth and one leaf tied to the guard
    b.leaf((.13,.10,.5),(.5,.35,-.9),(1,.2,.2),.42,'leaf',.3); b.leaf((.13,.04,.5),(.5,-.3,-.8),(1,0,.2),.34,'leaf',.3,-.08)
@weapon
def axe_mossbite(b):
    ax=lambda z:.10*math.sin(z*1.3+.4); H=spline([(0,ax(z),z,r) for z,r in ((-1.45,.10),(-1.2,.15),(-.6,.115),(.3,.115),(1.2,.125),(2.0,.15),(2.6,.17),(2.95,.13))],3); b.tube(H,7,'root',.0,jag=.09,twist=.12)
    wrap(b,-.5,.38,.125,6,'leather',yc=ax); b.lathe([(.03,-1.62),(.14,-1.52),(.16,-1.4),(.12,-1.28)],6,'irondark',.05,c=(0,ax(-1.4),0))
    E=[(.10,2.55),(.55,2.72),(.98,3.05),(1.16,2.95),(1.22,2.72),(1.10,2.62),(1.26,2.45),(1.27,2.22),(1.13,2.12),(1.25,1.95),(1.18,1.62),(.98,1.28),(.80,1.12),(.78,1.42),(.62,1.75),(.30,1.98),(.10,2.0)]
    b.plate(E,.20,'irondark','steel',.12,rim=.12,etone=.10); b.plate([(-.10,2.5),(-.42,2.52),(-.62,2.38),(-.58,2.14),(-.38,2.06),(-.10,2.04)],.24,'irondark','iron',.07,rim=.5)
    for x in (.16,-.16): vine(b,[(x*.4,-.2,1.72),(x*1.2,.05,1.95),(x*1.15,.26,2.25),(x*1.1,.10,2.55),(x*.5,-.12,2.78)],.055,'root',4,3); vine(b,[(x*.6,-.16,2.72),(x*1.2,.0,2.5),(x*1.1,-.22,2.22),(x*1.1,-.02,1.95),(x*.4,.12,1.66)],.045,'root',4,3,-.05)
    for c,r,n,s in (((0,.30,2.68),.34,9,.30),((0,.04,2.94),.20,7,.26),((0,-.42,2.50),.2,6,.22),((0,.74,2.86),.24,6,.22)): tuft(b,c,r,n,s)
    for x in (.1,-.1): b.leaf((x,.42,2.62),(x*2,.1,-1),(x*8,0,.2),.42,'moss',.36); b.leaf((x*1.2,.12,2.35),(x,.1,-1),(x*8,0,.2),.36,'moss',.36,-.05)
@weapon
def dagger_thornfang(b):
    c=lambda z:.30*(z/1.6)**2 if z>0 else 0; S=[(z,c(z),f,k,t) for z,f,k,t in ((.36,.17,.17,.075),(.62,.20,.17,.075),(.9,.19,.155,.07),(1.2,.165,.13,.06),(1.5,.12,.09,.045),(1.78,0,0,.01))]
    b.blade(S,'thorn','bone',fuller=1.25,ew=.5,tone=lambda t:-.02+.12*t)
    for z,s in ((.66,-1),(.98,-1),(1.24,-1)): q=A(0,c(z)-.13,z); b.tube([(*q,.06),(*(q+A(0,-.11,-.02)),.04),(*(q+A(0,-.20,-.13)),.006)],4,'thorn',lambda i:.12*i)
    for i in range(3): vine(b,helix(-.42,.40,.075,1.4,i*2.09,8),.062,'briar',5,2,-.05+.05*i)
    for z,a in ((-.2,.6),(.02,2.6),(.2,4.4),(-.34,3.6)): o=A(math.cos(a),math.sin(a),0); b.tube([(*(o*.10+Z*z),.03),(*(o*.21+Z*(z+.05)),.004)],3,'thorn',.1)
    for s in (1,-1): b.tube(spline([(0,0,.34,.08),(0,s*.20,.37,.075),(0,s*.40,.50,.05),(0,s*.46,.70,.006)],2),5,'thorn',lambda i:.04*i)
    b.leaf((.06,.06,.36),(1,.6,.2),(0,-.2,1),.30,'leaf',.34); b.leaf((-.06,.02,.36),(-1,.2,.1),(0,0,1),.26,'leaf',.34); b.gem((0,0,-.50),Z,.115,.16,.10,'rose',6)
@weapon
def greatsword_rootcleaver(b):
    # a slab of old iron, snapped at the end, that a root has split and holds together
    b.plate([(.30,1.05),(.52,1.25),(.55,2.4),(.60,3.6),(.62,4.75),(.38,5.35),(-.18,5.05),(-.40,4.72),(-.34,4.40),(-.46,4.1),(-.44,2.9),(-.40,1.9),(-.42,1.3),(-.24,1.02)],.24,'irondark','iron',.17,rim=.10,etone=.18)
    for x in (.125,-.125): b.plate([(-.03,1.5),(.07,1.55),(.05,2.4),(.14,3.2),(.05,4.1),(-.03,3.3),(-.09,2.5)],.02,'dark','dark',.02,-.2); 
    for k,(x,ph) in enumerate(((.14,0),(-.14,1.5))): vine(b,[(x*.5,-.05,.92,.13),(x*1.2,.12+.1*math.sin(ph),1.5,.11),(x*1.15,-.12,2.1,.10),(x*1.1,.12,2.75,.085),(x*1.1,-.02,3.4,.07),(x*1.05,.18,3.95,.05),(x*.9,.10,4.5,.02)],0,'root',5,3,lambda i:-.02+.012*i)
    vine(b,[(-.14,-.1,2.3,.07),(-.05,-.42,2.55,.07),(.12,-.44,2.8,.06),(.16,-.12,3.05,.04)],0,'root',5,3); vine(b,[(.13,.2,1.7,.07),(.07,.58,1.95,.07),(-.10,.56,2.15,.06),(-.15,.2,2.4,.04)],0,'root',5,3)
    for s in (1,-1): vine(b,[(0,s*.05,.86,.20),(0,s*.42,.80,.17),(0,s*.80,.94,.12),(.02,s*1.02,1.24,.07),(0,s*.92,1.46,.02)],0,'root',6,3,lambda i:.02*i); vine(b,[(.05,s*.3,.78,.09),(.05,s*.62,.62,.07),(-.02,s*.86,.66,.02)],0,'root',5,3)
    b.hull([A(.24*math.cos(a),.30*math.sin(a),z) for a in np.arange(7)*.9 for z in (.70,1.02)]+[A(0,0,1.14)],'root',.05,grain=Z)
    b.tube(spline([(0,0,-1.0,.13),(0,.02,-.4,.12),(0,-.02,.3,.125),(0,0,.8,.15)],3),7,'root',-.05,jag=.05); wrap(b,-.75,.55,.13,8,'leather')
    for a in (0,2.1,4.2): vine(b,[(.06*math.cos(a),.06*math.sin(a),-.9,.07),(.20*math.cos(a+.5),.20*math.sin(a+.5),-1.10,.06),(.12*math.cos(a+1),.12*math.sin(a+1),-1.32,.03)],0,'root',4,2,.05)
    b.gem((0,0,-1.12),Z,.11,.12,.12,'amber',6); b.leaf((0,.9,1.4),(.3,.3,1),(1,0,0),.36,'oakleaf',.36); b.leaf((.1,-.9,1.3),(.5,-.4,.8),(1,0,0),.32,'oakleaf',.36); tuft(b,(.12,.1,1.12),.2,6,.2)
@weapon
def mace_stagsong(b):
    b.tube(spline([(0,0,-1.15,.09),(0,0,-.5,.105),(0,0,.5,.105),(0,0,1.5,.115),(0,0,2.1,.14)],3),7,'wooddark',0,jag=.05); wrap(b,-.62,.42,.115,7,'violet')
    for z,r in ((-.68,.15),(.48,.16),(1.05,.15),(1.62,.18)): ring(b,z,r,.12,'gold')
    b.gem((0,0,-1.22),Z,.15,.22,.14,'gold',6)
    with glow(b): b.gem((0,0,2.62),Z,.24,.44,.44,'sun',7)
    b.lathe([(.16,1.9),(.30,2.02),(.33,2.12),(.22,2.2)],8,'gold',lambda i:.06*i); b.lathe([(.12,3.02),(.15,3.09),(.09,3.17),(.03,3.32),(0,3.42)],8,'gold',.05)
    for i in range(4):                                   # four antlers hold the heart of the mace; their tines are the flanges
        b.push(rot(Z,90*i+45)); S=spline([(0,.22,2.08,.10),(0,.48,2.20,.115),(0,.64,2.52,.10),(.04,.58,2.92,.085),(.02,.44,3.22,.065),(-.04,.52,3.58,.012)],3); b.tube(S,6,'antler',lambda i:-.02+.012*i)
        for q,d,L in ((S[len(S)*3//16],A(.1,.9,-.15),.34),(S[len(S)*6//16],A(-.15,1,.55),.50),(S[len(S)*9//16],A(.2,.9,.9),.42),(S[len(S)*12//16],A(-.3,-.25,1),.22)): b.tube([(*q[:3],q[3]*.8),(*(q[:3]+unit(d)*L*.55),q[3]*.55),(*(q[:3]+unit(d)*L+Z*.06),.008)],5,'antler',lambda i:.05+.12*i)
        b.pop()
    for i in range(4):                                   # small bells: it sings when swung
        b.push(rot(Z,90*i),(0,0,0)); b.tube([(0,.20,2.0,.016),(0,.31,1.88,.016)],3,'gold',0); b.lathe([(.095,1.60),(.085,1.66),(.06,1.78),(.02,1.86)],6,'gold',.12,c=(0,.31,0)); b.pop()
@weapon
def sword_dawnheart(b):
    # the blade opens like a window at its foot and a small sun hangs in it
    w=lambda z:.30-.02*z
    for s in (1,-1):
        b.plate([(s*.05,.86),(s*.34,.98),(s*.40,1.42),(s*.27,1.92),(s*.02,2.22),(0,2.02),(s*.13,1.80),(s*.21,1.45),(s*.16,1.12)],.15,'gold','palegold',.045,.02)
    b.blade([(2.02,0,.10,.10,.07),(2.2,0,.24,.24,.08),(2.7,0,.27,.27,.075),(3.5,0,.235,.235,.065),(4.0,0,.21,.21,.055),(4.62,0,0,0,.01)],'dawn','palegold',fuller=.5,tone=lambda t:-.22+.42*t)
    with glow(b): b.gem((0,0,1.46),Z,.115,.24,.28,'sun',6); [b.plate([(-.018,z),(.018,z),(.022,z+.42),(0,z+.56),(-.022,z+.42)],.125,'sun','sun',.008,.1) for z in (2.35,)]
    for s in (1,-1):                                     # wing guard: three feathers of light a side
        for k,(l,a,t) in enumerate(((1.02,12,.0),(.80,34,.05),(.56,58,.10))):
            d=A(0,s*math.cos(math.radians(a)),math.sin(math.radians(a))); n=A(0,-d[2]*s,abs(d[1])); p=A(0,s*.10,.66); P=[p-n*.02,p+d*l*.35-n*.12,p+d*l*.8-n*.09,p+d*l+n*.10,p+d*l*.6+n*.06,p+d*l*.2+n*.10]; b.plate([(q[1],q[2]) for q in P],.13-.025*k,'gold' if k%2==0 else 'palegold','palegold',.04,t-.05)
    b.gem((0,0,.70),X,.20,.17,.17,'gold',8,band=.5); b.gem((0,0,.70),X,.11,.21,.21,'rose',6,band=.6)
    b.tube([(0,0,-.55,.095),(0,0,.55,.11)],7,'wooddark'); wrap(b,-.46,.44,.105,7,'cream',-.1); ring(b,.50,.15,.09,'gold'); ring(b,-.52,.14,.09,'gold')
    star(b,(0,0,-.80),.27,.13,'gold',X,8,.10); b.gem((0,0,-.80),X,.09,.14,.14,'amber',6,band=.6)
@weapon
def greatsword_worldbough(b):
    # two living boughs wound into a blade: silver wood, a green-gold edge that is still sap, leaves and star fruit
    prof=[(1.25,.16,.16),(1.6,.40,.40),(2.4,.44,.42),(3.3,.42,.38),(4.2,.36,.33),(5.0,.26,.24),(5.75,0,0)]
    b.blade([(z,.05*math.sin(z*1.1),f,k,.10 if z<5.7 else .012) for z,f,k in prof],'sap','palegold',fuller=.8,ew=.30,tone=lambda t:-.16+.30*t)
    for k in range(2):
        s=1-2*k; P=[]
        for z in np.linspace(.75,5.2,11): t=(z-.75)/4.45; a=t*math.pi*2.6+k*math.pi; P.append((math.cos(a)*(.17-.09*t),math.sin(a)*(.33-.16*t)+.05*math.sin(z*1.1),z,lerp(.135,.03,t)))
        b.tube(spline(P,3),6,'birch',lambda i:-.05+.008*i,jag=.05)
    for k,(z,s) in enumerate(((1.7,1),(2.5,-1),(3.3,1),(4.0,-1),(4.7,1))):      # twigs that leave the blade, with young leaves
        p=A(.0,s*.30,z); q=p+A(.05,s*.30,.30-.03*k); b.tube([(*p,.045),(*((p+q)/2+A(0,s*.05,0)),.032),(*q,.012)],4,'birch',.05)
        for d in ((.5,s*.8,.6),(-.5,s*.7,.5),(0,s*.5,1)): b.leaf(q,d,(d[0]*2,-s*.4,.6),.44-.03*k,'willowleaf' if k%2 else 'leaf',.33,.08)
    for s in (1,-1):
        vine(b,[(0,s*.05,.72,.17),(0,s*.40,.74,.14),(0,s*.78,.98,.10),(0,s*.98,1.36,.06),(0,s*.82,1.62,.045),(0,s*.66,1.46,.02)],0,'birch',6,3,lambda i:.01*i)
        vine(b,[(.08,s*.2,.66,.08),(.10,s*.55,.60,.07),(0,s*.86,.72,.02)],0,'birch',5,3)
        for d in ((.3,s*1,.4),(-.3,s*.8,.8)): b.leaf((0,s*.95,1.36),d,(0,-s*.3,1),.36,'leaf',.34,.05)
        with glow(b): b.gem((0,s*.80,1.44),Z,.085,.11,.12,'sun',6)
    b.gem((0,0,.86),X,.21,.20,.20,'gold',6,band=.5)
    with glow(b): b.gem((0,0,.86),X,.12,.25,.25,'green',6,band=.6); b.gem((0,0,-1.24),Z,.10,.13,.13,'green',6)
    b.tube(spline([(0,0,-1.0,.13),(0,0,-.3,.12),(0,0,.4,.125),(0,0,.75,.17)],3),7,'birch',-.08,jag=.06); wrap(b,-.78,.46,.125,8,'moss',-.1); ring(b,.52,.17,.10,'gold'); ring(b,-.82,.16,.10,'gold')
    for i in range(5): a=i*1.257; o=A(math.cos(a),math.sin(a),0); vine(b,[(*(o*.08-Z*.92),.055),(*(o*.21-Z*1.08),.05),(*(o*.20-Z*1.30),.035),(*(o*.05-Z*1.46),.012)],0,'birch',4,2,.02)
# ================================================================== mage
@weapon
def wand_starter(b):
    b.tube(spline([(0,0,-.55,.10),(.01,-.03,-.3,.085),(0,.02,.1,.075),(.03,.05,.6,.068),(-.02,-.02,1.05,.06),(0,.02,1.35,.075)],3),6,'wood',0,jag=.07); wrap(b,-.28,.18,.078,5,'cord',-.05,6)
    b.lathe([(.03,-.70),(.11,-.64),(.13,-.55),(.09,-.46)],6,'wood',.05); b.tube([(.05,.05,.62,.05),(.13,.17,.78,.035),(.15,.20,.90,.02)],4,'wood',.05); b.leaf((.15,.20,.9),(.3,.5,1),(0,-1,.4),.26,'leaf',.34)
    for a in (.3,2.4,4.5): o=A(math.cos(a),math.sin(a),0); vine(b,[(*(o*.03+Z*1.28),.045),(*(o*.15+Z*1.42),.04),(*(o*.15+Z*1.60),.028),(*(o*.07+Z*1.74),.008)],0,'wood',4,2,.04)
    b.gem((0,0,1.56),Z,.105,.20,.30,'blue',6)
@weapon
def staff_dewlight(b):
    b.tube(spline([(0,0,-2.7,.05),(0,0,-2.5,.09),(.03,.03,-1.6,.095),(-.02,-.03,-.5,.10),(.02,.03,.6,.095),(0,-.05,1.6,.10),(0,-.10,2.15,.105)],3),7,'willow',0,jag=.06); wrap(b,-.42,.45,.105,6,'leather')
    # fern crozier: the shaft uncoils at its head and a drop of dew hangs in the curl
    C=[]
    for t in np.linspace(0,1,17): a=math.radians(200-t*560); r=.62*(1-t)**.85+.10; C.append((0,.34+r*math.cos(a),2.75+r*math.sin(a)+.05,lerp(.115,.035,t)))
    b.tube(spline([(0,-.10,2.0,.105)]+C,2),6,'willow',lambda i:-.02+.004*i,jag=.05)
    for i in range(1,15,1): p=np.array(C[i]); o=unit(A(0,p[1]-.34,p[2]-2.8)); [b.leaf(p[:3]+o*p[3]*.6,o+A(s*.9,0,0),A(s*.2,0,0)+o,.27*(1-i/19),'leaf',.30,.02*i/2-.05,two=False) for s in (1,-1)]
    with glow(b): b.lathe([(.0,2.24),(.12,2.32),(.155,2.44),(.11,2.58),(.03,2.74),(0,2.84)],7,'cyan',lambda i:.25-.05*i,c=(0,.36,0))
    b.lathe([(.04,2.80),(.05,2.86),(.02,2.94)],5,'silver',.1,c=(0,.36,0))
    for z,a in ((1.25,.5),(1.7,2.8),(-1.3,4.2)): o=A(math.cos(a),math.sin(a),0); b.leaf(o*.08+Z*z,o+Z*.7,Z-o*.5,.36,'leaf',.32); b.leaf(o*.08+Z*z,unit(np.cross(Z,o))+Z*.4,Z,.28,'leaf',.32,-.05)
    for z in (1.0,1.95): ring(b,z,.13,.08,'silver')
@weapon
def wand_sporecaller(b):
    b.tube(spline([(0,0,-.60,.05),(0,0,-.45,.10),(.02,-.02,0,.09),(0,.02,.5,.085),(.01,-.02,.95,.10),(0,.01,1.25,.13)],3),6,'barrow',lambda i:-.05+.012*i,jag=.05); wrap(b,-.32,.22,.09,5,'moss',-.05,6)
    def shroom(p,h,r,ln=(0,0),cap_='capred',sd=8):
        p=np.array(p,float); q=p+A(ln[0],ln[1],h); b.tube([(*p,r*.30),(*lerp(p,q,.5),r*.20),(*q,r*.24)],6,'cream',lambda i:-.10+.05*i); b.lathe([(r*.96,-.20*r),(r*1.02,-.02*r),(r*.86,.30*r),(r*.52,.60*r),(0,.74*r)],sd,cap_,lambda i:-.12+.07*i,c=q,cap0=False,jit=.04)
        with glow(b): b.rings([q+np.c_[np.cos(np.arange(sd)*2*math.pi/sd)*rr,np.sin(np.arange(sd)*2*math.pi/sd)*rr,np.full(sd,z)] for rr,z in ((r*.24,.03*r),(r*.94,-.18*r))][::1],'teal',lambda i:.2-.25*i,False,False)
        for a,t in ((.4,.35),(1.7,.62),(2.9,.30),(4.1,.55),(5.3,.34)): z=lerp(.02,.62,t)*r; rr=r*(1.0-.62*t); o=A(math.cos(a),math.sin(a),0); n=unit(o*.7+Z*(.35+t)); b.gem(q+o*rr*.93+Z*z*1.0,n,r*.13,.02,.03,'cream',5,.12)
    shroom((0,.01,1.2),.38,.42,(.02,.04)); shroom((.04,.08,.95),.30,.20,(.18,.20),sd=7); shroom((-.05,-.05,1.05),.22,.17,(-.20,-.15),sd=7); shroom((0,-.06,.72),.14,.11,(.12,-.16),sd=6)
    for z,a in ((.55,1),(.75,4)): o=A(math.cos(a),math.sin(a),0); b.lathe([(0,-.03),(.13,0),(.10,.05),(0,.08)],7,'capred',lambda i:.05*i,c=o*.10+Z*z)
@weapon
def staff_moonwell(b):
    b.tube(spline([(0,0,-2.75,.04),(0,0,-2.5,.085),(0,0,-1,.095),(0,0,.5,.095),(0,0,1.85,.10)],3),8,'wooddark',0); wrap(b,-.42,.45,.10,6,'violet')
    for z,r in ((-2.42,.12),(-1.2,.125),(.62,.135),(1.5,.13)): ring(b,z,r,.13,'silver')
    for k in range(2): vine(b,helix(.75,1.95,.125,1.0,k*math.pi,8),.032,'silver',4,3)
    O=[]                                                 # the moon stands on its back and holds the well between its horns
    for a in np.linspace(math.radians(118),math.radians(422),19): O.append((.0+.86*math.cos(a),2.86+.86*math.sin(a)))
    for a in np.linspace(math.radians(414),math.radians(126),17): O.append((.0+.635*math.cos(a),3.04+.66*math.sin(a)))
    b.plate(O,.22,'silver','silver',.055,-.02,rim=.3); b.lathe([(.10,1.85),(.20,1.95),(.14,2.06)],8,'silver',.05)
    with glow(b): b.lathe([(0,2.64),(.17,2.70),(.275,2.84),(.29,2.98),(.21,3.14),(.09,3.21),(0,3.22)],8,'blue',lambda i:-.05+.06*i,jit=.02)
    b.rings([A(0,0,2.72+z)+np.c_[np.cos(np.arange(9)*.698)*r,np.sin(np.arange(9)*.698)*r,np.zeros(9)] for r,z in ((.10,-.18),(.30,-.02),(.36,.16),(.31,.17),(.24,0))],'silver',lambda i:-.05+.05*i,True,False)
    for s in (1,-1): star(b,(0,s*.70,3.86-.06),.14,.05,'palegold',X,4,.05); b.tube([(0,s*.42,2.12,.03),(0,s*.62,1.80,.028),(0,s*.50,1.52,.012)],4,'silver',.05); b.gem((0,s*.62,1.70),Z,.06,.12,.10,'blue',5)
@weapon
def warstaff_emberroot(b):
    H=spline([(0,0,-2.35,.14),(.03,.03,-1.6,.13),(-.03,-.02,-.6,.12),(.02,.03,.5,.125),(-.03,-.02,1.4,.15),(0,0,2.0,.20)],3); b.tube(H,7,'char',0,jag=.10,twist=.10); wrap(b,-.55,.55,.13,7,'leather')
    for z in (-.62,.62): ring(b,z,.18,.12,'bronze')
    b.lathe([(.0,-3.05),(.10,-2.72),(.20,-2.46),(.22,-2.32),(.16,-2.18)],6,'bronze',lambda i:.12-.05*i); [b.tube([(*(A(math.cos(a),math.sin(a),0)*.14-Z*2.36),.05),(*(A(math.cos(a),math.sin(a),0)*.34-Z*2.46),.035),(*(A(math.cos(a),math.sin(a),0)*.40-Z*2.70),.006)],4,'bronze',.05) for a in (.8,2.9,5.0)]
    for i in range(5):                                   # a burnt root fist closed round a live coal
        a=i*1.257+.3; o=A(math.cos(a),math.sin(a),0); u=A(-o[1],o[0],0); R=.50 if i%2 else .56; top=3.25 if i%2 else 3.55
        vine(b,[(*(o*.08+Z*1.75),.13),(*(o*.38+u*.08+Z*2.12),.13),(*(o*R+u*.14+Z*2.55),.115),(*(o*R*.86+u*.05+Z*2.98),.085),(*(o*.22-u*.04+Z*top),.02)],0,'char',5,3,lambda i:-.02+.02*i,jag=.10)
        with glow(b): vine(b,[(*(o*.335+u*.16+Z*2.02),.012),(*(o*(R+.085)+u*.17+Z*2.42),.028),(*(o*(R+.085)*.99+u*.12+Z*2.72),.026),(*(o*(R*.9+.06)+u*.05+Z*3.0),.008)],0,'ember',3,2,.1)
    with glow(b): b.gem((0,0,2.60),Z,.30,.42,.50,'ember',7,.05,band=.35)
    with glow(b):
        for z0,a in ((1.0,.5),(-1.15,2.5),(-1.7,5)): P=[(*(A(math.cos(a+k*.25),math.sin(a+k*.25),0)*.125+Z*(z0+k*.16)),[.008,.026,.022,.026,.008][k]) for k in range(5)]; b.tube(P,3,'ember',.05)
@weapon
def wand_starfall(b):
    b.tube(spline([(0,0,-.62,.05),(0,0,-.5,.09),(0,0,0,.08),(0,0,.6,.06),(0,0,1.15,.055)],3),7,'wooddark',0); wrap(b,-.36,.20,.085,5,'violet',0,7); ring(b,.26,.115,.07,'gold',7); ring(b,-.41,.11,.07,'gold',7); star(b,(0,0,-.72),.15,.06,'gold',X,4,.06)
    b.push(rot(X,-18),(0,.02,1.55)); 
    with glow(b): star(b,(0,0,0),.56,.14,'ice',X,4,.17); 
    star(b,(0,0,0),.36,.20,'gold',X,4,.11,0,math.pi/4)
    b.pop()
    for k in range(3):                                   # the tail of the star winds down the shaft as three ribbons
        a0=k*2.09; P=[]
        for t in np.linspace(0,1,9): a=a0+t*4.2; r=.05+.16*math.sin(math.pi*min(1,t*1.15))*(1-.35*t); P.append((math.cos(a)*r,math.sin(a)*r-.10*(1-t)**2*0,1.42-1.12*t,lerp(.05,.012,t)))
        b.tube(spline(P,2),4,('gold','blue','palegold')[k],lambda i:.12-.012*i,sq=.45)
    for p,r in (((.0,.40,1.12),.11),((.0,-.34,1.32),.08),((.0,.30,.72),.07)): star(b,p,r,r*.36,'palegold',X,4,.035,.1)
@weapon
def staff_firstlight(b):
    b.tube(spline([(0,0,-2.8,.05),(0,0,-2.6,.09),(.02,.02,-1.4,.095),(-.02,-.02,0,.10),(.02,.0,1.2,.105),(0,0,1.75,.12)],3),7,'birch',0,jag=.05); wrap(b,-.42,.45,.105,6,'goldleaf',-.12); ring(b,.52,.145,.09,'gold'); ring(b,-.49,.145,.09,'gold'); ring(b,1.45,.16,.10,'gold')
    for s in (1,-1):                                     # the wood parts and bends into a gate of light
        vine(b,[(0,s*.04,1.65,.11),(0,s*.34,1.98,.10),(0,s*.68,2.45,.09),(0,s*.74,2.98,.075),(0,s*.50,3.44,.055),(0,s*.10,3.66,.02)],0,'birch',6,3,lambda i:.008*i,jag=.05)
        vine(b,[(.06,s*.10,1.7,.05),(.12,s*.42,2.2,.045),(.06,s*.60,2.75,.03),(.02,s*.66,3.1,.01)],0,'birch',4,3,.05)
        for z,y,d in ((2.2,.52,(0,1,.2)),(2.75,.76,(0,1,.6)),(3.2,.66,(0,.8,1)),(3.5,.38,(0,.3,1))):
            for x in (.5,-.5): b.leaf((0,s*y,z),(x,s*d[1],d[2]),(-x*.5,-s*.4,.8),.36,'goldleaf',.32,.05)
    torus(b,(0,0,2.78),X,.50,.030,'gold',18,4,.1)
    for i in range(12): a=i*math.pi/6; o=A(0,math.cos(a),math.sin(a)); L=.17 if i%2 else .10; b.plate([((o*r+A(0,-o[2],o[1])*w)[1],2.78+(o*r+A(0,-o[2],o[1])*w)[2]) for r,w in ((.49,-.035),(.49+L,0),(.49,.035))],.05,'palegold','palegold',.012,.05)
    with glow(b): b.gem((0,0,2.78),Z,.20,.24,.24,'sun',8,.05,band=.45); [b.gem((0,y,z),Z,.045,.09,.09,'sun',4) for y,z in ((0,3.86),(.30,3.98),(-.30,3.98))]
    b.lathe([(0,-3.0),(.08,-2.84),(.10,-2.7),(.06,-2.6)],6,'gold',.1)
# ================================================================== ranger: forward is +Y, the string is on the -Y side
def bow_limb(b,P,mat,sides=6,sq=.62,tone=0.,jag=.04,n=4): b.tube(spline(P,n),sides,mat,tone,sq=sq,jag=jag,up=Y)
@weapon
def bow_starter(b):
    for s in (1,-1):
        bow_limb(b,[(0,.02,s*.0,.11),(0,.03,s*.42,.11),(0,-.02,s*1.0,.10),(0,-.26,s*1.65,.078),(0,-.56,s*2.12,.058),(0,-.62,s*2.38,.045),(0,-.50,s*2.52,.018)],'yew',tone=lambda i:-.05+.012*i); 
        b.tube([(0,-.575,s*2.18,.075),(0,-.60,s*2.28,.072)],6,'cord',.05); b.tube([(0,.03,s*.44,.13),(0,.03,s*.52,.13)],6,'cord',.05)
    wrap(b,-.36,.36,.115,6,'leather',yc=lambda z:.02); string(b,(0,-.60,-2.30),(0,-.60,2.30))
    b.tube([(.03,-.02,.62,.03),(.10,.10,.60,.02),(.10,.20,.56,.006)],4,'featherwhite',0); b.leaf((.09,.10,.52),(.3,.2,-1),(1,0,0),.44,'featherwhite',.18); b.leaf((.09,.04,.5),(.3,-.15,-1),(1,0,0),.36,'feather',.18)
@weapon
def bow_willowsong(b):
    for s,k in ((1,1.12),(-1,.88)):                      # longer above the hand than below
        bow_limb(b,[(0,.02,0,.095),(0,.06,s*.5*k,.095),(0,.02,s*1.15*k,.08),(0,-.30,s*1.75*k,.062),(0,-.66,s*2.15*k,.045),(0,-.72,s*2.42*k,.032),(0,-.48,s*2.58*k,.024),(0,-.36,s*2.42*k,.010)],'willow',tone=lambda i:-.02+.008*i)
        vine(b,helix(s*.42,s*1.5*k,.10,1.2,0 if s>0 else 2,8,lambda z:.05-.10*(abs(z)/1.4)**2),.026,'silver',4,2)
        for q in (.50,1.55*k): b.tube([(0,.05-.10*(q>1)*1.5,s*q-.05,.125 if q<1 else .10),(0,.05-.10*(q>1)*1.5,s*q+.05,.125 if q<1 else .10)],6,'silver',.05)
    for i,(z,y) in enumerate(((2.70,-.50),(2.30,-.70),(1.95,-.40),(1.55,-.10),(-1.7,-.52))):   # hanging strands
        for j in range([7,8,6,4,3][i]):
            for x in ((.05,-.05) if j%2 else (0,)): b.leaf((x,y+.02*math.sin(j+i),z-.05-j*.155),(x*4,.12*math.sin(j*1.7+i),-1),(1 if j%2 else -1,.4,.2),.27,'willowleaf',.26,.10-.015*j)
    wrap(b,-.36,.36,.10,6,'moss',-.08,yc=lambda z:.03); string(b,(0,-.68,-2.05),(0,-.68,2.60),'silver',.017)
    for y,z in ((-.44,1.62),): b.lathe([(.075,0),(.065,.06),(.045,.13),(.01,.18)],6,'silver',.12,c=(0,y,z-.75))
@weapon
def greatbow_oakheart(b):
    for s in (1,-1):
        bow_limb(b,[(0,.04,0,.17),(0,.10,s*.55,.20),(0,.10,s*1.15,.19),(0,-.10,s*1.85,.16),(0,-.50,s*2.50,.125),(0,-.80,s*2.92,.10),(0,-.74,s*3.16,.05)],'wood',7,.72,lambda i:-.05+.010*i,.09)
        for z,y,l in ((.75,.27,.62),(1.45,.18,.55),(2.05,-.08,.45)): b.plate([(y-.02,s*(z-l*.5)),(y+.09,s*(z-l*.28)),(y+.13,s*(z+l*.05)),(y+.06,s*(z+l*.34)),(y-.08,s*(z+l*.52)),(y-.13,s*z)],.30-.05*(z>2),'wooddark','willow',.05,.02)
        b.tube([(0,-.76,s*2.80,.135),(0,-.79,s*2.92,.13)],7,'bronze',.05); b.tube([(0,.06,s*.50,.235),(0,.07,s*.62,.235)],7,'bronze',.05)
        for d,x in (((.6,.7,.8*s),.06),((-.6,.5,.7*s),-.06),((.1,.9,.2*s),0)): b.leaf((x,.10,s*2.0),d,(x*4,-.5,s*1),.46,'oakleaf',.36,.04)
        vine(b,[(.1,.05,s*.30,.07),(.16,.12,s*.85,.06),(-.05,.24,s*1.3,.05),(-.14,.05,s*1.7,.02)],0,'root',5,3,.04)
    b.hull([A(.21*math.cos(a),.12+.23*math.sin(a),z) for a in np.arange(8)*.785 for z in (.40,.86)],'wood',.03,grain=Z)
    b.gem((0,.30,.63),Y,.15,.10,.16,'gold',7,band=.6); [b.leaf((x,.12,z),(x*3,.5,s*.9),(x*5,-.3,.2),.40,'oakleaf',.36) for x,z,s in ((.16,.95,1),(-.16,.95,1),(.16,.30,-1),(-.16,.30,-1))]
    with glow(b): b.gem((0,.32,.63),Y,.12,.10,.22,'amber',6,band=.6)
    wrap(b,-.40,.36,.165,6,'leather',yc=lambda z:.04); string(b,(0,-.80,-2.92),(0,-.80,2.92),r=.024)
    b.lathe([(0,-.20),(.08,-.12),(.09,.0)],6,'oakleaf',.05,c=(0,.22,-.72)); b.lathe([(.11,-.0),(.12,.05),(.04,.12)],6,'wooddark',.05,c=(0,.22,-.72))
@weapon
def bow_moonthread(b):
    for s in (1,-1):
        O=[(.10,s*.30),(.22,s*.75),(.17,s*1.3),(-.08,s*1.85),(-.46,s*2.30),(-.90,s*2.56),(-.50,s*2.14),(-.20,s*1.62),(-.05,s*1.15),(-.06,s*.72),(-.07,s*.30)]
        b.plate(O,.15,'silver','silver',.045,-.03,rim=.25)                    # one crescent blade a side
        vine(b,[(0,.16,s*.34,.05),(0,.42,s*.85,.045),(0,.34,s*1.45,.035),(0,.05,s*1.95,.018)],0,'wooddark',5,3,.05)
        for i,(y,z,r) in enumerate(((.31,.92,.125),(.27,1.34,.10),(.13,1.70,.075))): b.lathe([(r*.7,-.035),(r,-.015),(r,.015),(r*.7,.035)],9,'palegold',.05,c=(0,0,0)) if False else b.gem((0,y,s*z),X,r,.05,.05,'palegold' if i%2==0 else 'silver',9,.05,band=.8)
        b.gem((0,-.78,s*2.24),Z,.05,.16,.12,'blue',5); string(b,(0,-.80,s*2.50),(0,-.78,s*2.34),'silver',.012)
        vine(b,[(.06,.02,s*.36,.03),(.10,.05,s*.62,.03),(.09,-.02,s*.95,.02),(.08,.10,s*1.2,.006)],0,'gold',4,3,.1); vine(b,[(-.06,.02,s*.36,.03),(-.10,.05,s*.62,.03),(-.09,-.02,s*.95,.02),(-.08,.10,s*1.2,.006)],0,'gold',4,3,.1)
    b.tube([(0,.02,-.42,.11),(0,.03,0,.10),(0,.02,.42,.11)],7,'wooddark'); wrap(b,-.30,.30,.10,5,'violet'); ring(b,.40,.15,.10,'gold'); ring(b,-.40,.15,.10,'gold')
    with glow(b): b.tube([(0,-.86,-2.52,.012),(0,-.86,0,.018),(0,-.86,2.52,.012)],3,'ice',.2); b.gem((0,.22,.0+.52),Z,.07,.12,.14,'ice',6)
@weapon
def greatbow_skyroot(b):
    # roots that never touched earth: they carry scraps of sky island and long feather leaves
    for s in (1,-1):
        for k in range(2):
            P=[(0,.04,s*.10,.13),(0,.14,s*.6,.13),(0,.14,s*1.2,.115),(0,-.06,s*1.9,.09),(0,-.48,s*2.5,.065),(0,-.86,s*2.92,.045),(0,-.70,s*3.2,.02)]; Q=[]
            for i,p in enumerate(P): a=i*1.15+k*math.pi; w=.085*(1-i/9); Q.append((math.cos(a)*w,p[1]+math.sin(a)*w,p[2],p[3]))
            b.tube(spline(Q,4),6,'birch',lambda i,k=k:-.04+.008*i+.03*k,jag=.07)
        for i,(z,y,l) in enumerate(((1.0,.20,.85),(1.4,.12,.80),(1.8,-.02,.70),(2.15,-.22,.58))):      # wing of long leaves
            d=A(0,.85-.12*i,s*(.55+.15*i)); [b.leaf((x,y,s*z),d+A(x*2,0,0),(1 if x>0 else -1,0,.1),l,m,.20,t,fold=.1,droop=.10) for x,m,t in ((.05,'sky',.02),(-.05,'cloud',-.02))]
        c=A(0,-.98,s*3.02+(.0 if s>0 else 0)); up=Z                            # small island at each tip
        b.hull(np.array([[.22*math.cos(a)*q+b.rng.normal(0,.02),.22*math.sin(a)*q+b.rng.normal(0,.02),z] for a in np.arange(7)*.9 for q,z in ((1,0),(.72,-.14),(.25,-.34))])+c,'stone',.18); b.lathe([(.23,0),(.21,.05),(.10,.09),(0,.10)],7,'turf',lambda i:.05*i,c=c,jit=.06,cap0=False)
        for a in (.5,2.5,4.4): b.leaf(c+A(.10*math.cos(a),.10*math.sin(a),.08),A(math.cos(a),math.sin(a),1.4),A(-math.cos(a),-math.sin(a),1),.20,'leaf',.3,.08)
        b.tube([(0,.10,s*.44,.19),(0,.11,s*.56,.19)],7,'palegold',.02)
    b.crystal((0,.18,.60),(0,.5,1),.52,.11,'sky'); b.crystal((.09,.16,.62),(.5,.5,.9),.34,.07,'sky'); b.crystal((-.09,.16,.62),(-.5,.5,.8),.30,.07,'sky')
    with glow(b): b.tube([(0,-.90,-2.98,.014),(0,-.90,0,.020),(0,-.90,2.98,.014)],3,'sky',.2); b.gem((0,.32,.0+.62),Y,.09,.08,.13,'sky',6)
    wrap(b,-.36,.36,.135,6,'cloud',-.15,yc=lambda z:.05); vine(b,[(.1,.1,-.5,.06),(.0,.24,-.8,.05),(-.12,.16,-1.1,.03),(-.05,.28,-1.35,.008)],0,'birch',5,3)
def stock(b,mat,L0=-.95,L1=1.75,tone=0.):
    """crossbow tiller along +Y, a pistol grip at the origin"""
    b.plate([(L0,.02),(L0-.05,.40),(L0+.10,.52),(-.35,.50),(-.10,.56),(L1,.60),(L1+.05,.50),(L1-.05,.38),(.45,.32),(.30,.20),(.20,.24),(-.25,.24),(-.55,.16)],.26,mat,mat,.05,tone,rim=.55)
    b.plate([(-.17,.30),(-.20,-.05),(-.30,-.42),(-.22,-.56),(.02,-.54),(.08,-.30),(.10,.0),(.20,.30)],.22,mat,mat,.05,tone+.02,rim=.45)
    b.tube([(0,.30,.26,.028),(0,.34,.08,.028),(0,.24,-.02,.022)],4,'bronze',.05)
@weapon
def crossbow_briar(b):
    stock(b,'wood'); b.plate([(-.18,.12),(-.22,-.15),(-.28,-.40),(.04,-.40),(.09,-.12),(.12,.12)],.26,'leather','leather',.05,rim=.5)
    for s in (1,-1):                                     # limbs: two bramble canes twisted together, thorns and all
        for k in range(2): vine(b,[(0,1.52,.50+.05*k,.085),(s*.42,1.62-.05*k,.58-.06*k,.08),(s*.88,1.50+.05*k,.50+.05*k,.065),(s*1.26,1.18,.52-.03*k,.045),(s*1.48,.86+.05*k,.52,.016)],0,'briar',5,3,lambda i,k=k:-.05+.06*k+.01*i,jag=.05)
        for x,y in ((.35,1.70),(.62,1.67),(.92,1.56),(1.14,1.38)): b.tube([(s*x,y-.05,.54,.04),(s*(x+.05),y+.09,.56,.022),(s*(x+.02),y+.20,.60,.004)],4,'thorn',lambda i:.12*i)
        string(b,(s*1.38,1.0,.53),(0,.10,.66),'cord',.02)
        b.leaf((s*.55,1.52,.60),(s*.5,-.6,.5),(0,.2,1),.36,'leaf',.34); b.leaf((s*1.0,1.40,.56),(s*.7,-.3,.6),(0,.2,1),.32,'leaf',.34,-.04)
    vine(b,[(.10,1.60,.36,.06),(-.16,1.35,.42,.055),(-.12,1.10,.62,.05),(.14,.85,.58,.045),(.15,.60,.36,.03),(0,.45,.28,.01)],0,'briar',5,3)
    for i in range(3):                                   # one rose at the nose
        for j in range(5): a=j*1.257+i*.6; o=A(math.cos(a),0,math.sin(a)); b.leaf(A(0,1.80+.03*i,.50),o*(1-.28*i)+Y*(.25+.45*i),Y-o*.3,.27-.05*i,'rose',.46,-.05+.08*i)
    b.gem((0,1.88,.5),Y,.05,.03,.06,'amber',5); b.tube([(0,.10,.68,.028),(0,1.62,.68,.028)],5,'wooddark',.1); b.lathe([(0,0),(0.001,0)],3,'iron') if False else b.gem((0,1.72,.68),Y,.06,.10,.22,'steel',4)
    b.lathe([(.10,.50),(.11,.56),(.05,.64)],6,'bronze',.05,c=(0,.10,0)); b.plate([(-.98,.10),(-1.04,.40),(-.86,.44),(-.82,.08)],.30,'bronze','bronze',.03,rim=.7)
@weapon
def crossbow_hornet(b):
    b.plate([(-.17,.30),(-.20,-.05),(-.30,-.42),(-.22,-.56),(.02,-.54),(.08,-.30),(.10,.0),(.20,.30)],.22,'wooddark','wooddark',.05,rim=.45); b.plate([(-.18,.12),(-.22,-.15),(-.28,-.40),(.04,-.40),(.09,-.12),(.12,.12)],.26,'violet','violet',.05,rim=.5); b.tube([(0,.30,.26,.028),(0,.34,.08,.028),(0,.24,-.02,.022)],4,'gold',.05)
    # the abdomen, banded gold and black, is the butt; it narrows to a waist over the hand
    P=[(-1.28,.40,.03),(-1.12,.41,.15),(-.92,.42,.225),(-.72,.43,.255),(-.52,.44,.24),(-.34,.45,.185),(-.20,.46,.11),(-.08,.46,.12),(.18,.47,.18),(.46,.48,.19),(.72,.48,.14)]
    b.tube([(0,y,z,r) for y,z,r in P],8,lambda i,j:('chitin','gold')[i%2] if i<6 else 'chitin',lambda i:.05,up=Z,sq=.92)
    b.plate([(.55,.40),(.50,.56),(1.0,.62),(1.70,.60),(1.76,.50),(1.62,.40)],.20,'wooddark','gold',.05,rim=.5)
    b.tube(spline([(0,1.55,.50,.20),(0,1.74,.49,.19),(0,1.90,.47,.10)],2),7,'chitin',.05,up=Z)                          # head
    with glow(b): [b.gem((s*.15,1.76,.56),(s*1,.55,.35),.095,.05,.08,'amber',6) for s in (1,-1)]
    b.gem((0,2.02,.47),Y,.055,.14,.46,'gold',4,.1)                                                                     # stinger bolt
    for s in (1,-1):
        vine(b,[(s*.06,1.86,.58,.025),(s*.22,2.04,.74,.02),(s*.36,2.16,.70,.006)],0,'chitin',4,3)
        for (x1,y1,z1),w,t in (((1.62,.62,.72),.30,.02),((1.22,.36,.40),.22,-.08)):                                    # wing limbs: veined amber
            p=A(s*.12,1.36,.55); q=A(s*x1,y1,z1); d=q-p; L=np.linalg.norm(d); d/=L; e=unit(np.cross(d,Z))*s*-1; e=e if e[1]>0 else -e; n=np.cross(d,e); O=[p,p+d*L*.28+e*w*.55,p+d*L*.62+e*w*.72,q+e*w*.05,p+d*L*.72-e*w*.62,p+d*L*.34-e*w*.42]; c=p+d*L*.5; 
            for sg in (1,-1):
                for i in range(6): f=[c+n*.035*sg,O[i]+n*.012*sg,O[(i+1)%6]+n*.012*sg]; nn=np.cross(f[1]-f[0],f[2]-f[0]); b.face(f if nn.dot(n)*sg>0 else f[::-1],'amberwing',A(.18,-.08,-.08)+t+.08*(i%2))
            b.tube([(*p,.05),(*(p+d*L*.45+e*w*.50),.035),(*(q+e*.0),.016)],4,'chitin',.1); b.tube([(*p,.03),(*(c-e*.02),.02),(*(p+d*L*.8-e*w*.2),.008)],3,'chitin',.05)
        string(b,(s*1.54,.68,.72),(0,.05,.70),'palegold',.018)
        for y,z in ((.95,.44),(1.2,.44)): vine(b,[(s*.08,y,z,.03),(s*.26,y+.06,z+.02,.026),(s*.34,y+.02,z-.22,.008)],0,'chitin',4,2,.05)
    b.lathe([(.08,.62),(.09,.70),(.04,.76)],6,'gold',.05,c=(0,.05,0))
# ================================================================== summoner: a focus that floats over the palm. centre = pivot, looks along +Y
def skull(b,kind,mat='bone',tris=560,tone=0.,s=1.,dark='dark'):
    """one sculpted animal skull; every kind has its own proportions. returns eye centres (right side) in stud units"""
    K={ # brain radii, brain centre, muzzle end (y,z), muzzle radii base/tip, eye (x,y,z), eye r, cheek width, nose r, height of teeth
     'human':dict(br=(.46,.54,.50),bc=(0,-.10,.16),mz=(.36,-.26),mr=(.30,.20),eye=(.185,.40,.06),er=(.135,.20,.135),ck=.40,nose=(.075,.10,.10),ny=(.50,-.10),jaw=1),
     'bear':dict(br=(.44,.52,.40),bc=(0,-.18,.12),mz=(.62,-.14),mr=(.28,.20),eye=(.23,.27,.10),er=(.11,.14,.10),ck=.50,nose=(.10,.12,.10),ny=(.80,-.04),jaw=1),
     'fox':dict(br=(.36,.46,.33),bc=(0,-.26,.10),mz=(.86,-.12),mr=(.22,.105),eye=(.21,.17,.10),er=(.115,.17,.10),ck=.43,nose=(.055,.10,.06),ny=(.92,-.06),jaw=.6),
     'deer':dict(br=(.34,.44,.33),bc=(0,-.30,.16),mz=(.92,-.24),mr=(.22,.125),eye=(.24,.10,.12),er=(.12,.15,.12),ck=.33,nose=(.075,.22,.07),ny=(.92,-.14),jaw=.4),
     'owl':dict(br=(.50,.44,.44),bc=(0,-.12,.08),mz=(.40,-.10),mr=(.20,.10),eye=(.25,.26,.10),er=(.205,.24,.205),ck=.30,nose=(.03,.05,.03),ny=(.55,.0),jaw=0),
     'root':dict(br=(.46,.52,.48),bc=(0,-.10,.12),mz=(.46,-.26),mr=(.26,.15),eye=(.20,.36,.05),er=(.15,.20,.115),ck=.36,nose=(.05,.10,.09),ny=(.55,-.12),jaw=.8),
     'beast':dict(br=(.46,.56,.38),bc=(0,-.24,.12),mz=(.88,-.16),mr=(.31,.20),eye=(.27,.24,.12),er=(.12,.19,.085),ck=.54,nose=(.08,.12,.08),ny=(1.02,-.02),jaw=1)}[kind]
    bc,mz,e=K['bc'],K['mz'],K['eye']
    def f(P):
        Q=P.copy(); Q[:,0]=np.abs(Q[:,0]); d=ell(Q,bc,K['br']); d=smin(d,cap(Q,(0,.10,-.06),(0,mz[0],mz[1]),*K['mr']),.14)
        d=smin(d,cap(Q,(K['ck']*.72,.28,-.10),(K['ck']*.86,-.14,-.08),.085,.06),.07)                      # cheek bone
        d=smin(d,cap(Q,(.05,e[1]+.10,e[2]+e[2]*.3+K['er'][2]*.95),(e[0]+K['er'][0]*.55,e[1]-.03,e[2]+K['er'][2]*.98),.07,.05),.08)   # brow
        if K['jaw']: d=smin(d,cap(Q,(K['ck']*.62,-.02,-.34),(.07,mz[0]*.92,mz[1]-.24*K['jaw']-.06),.105,.085),.05)
        if kind=='owl': d=smin(d,cap(Q,(0,.34,-.02),(0,.60,-.20),.13,.03),.06)
        d=smax(d,-ell(Q,e,K['er']),.03); d=smax(d,-ell(Q,(K['nose'][0]*.7,*K['ny']),K['nose']),.02)
        d=smax(d,-ell(Q,(K['ck']*.62,.10,-.13),(.09,.20,.09)),.04)                                        # hollow behind the cheek
        if K['jaw']: d=smax(d,-ell(Q,(0,mz[0]*.5,-.40 if kind!='human' else -.45),(.17,mz[0]*.50,.045)),.02)   # mouth
        return d
    def m(C,N):
        Q=C.copy(); Q[:,0]=np.abs(Q[:,0]); i=(ell(Q,e,np.array(K['er'])*1.0)<-.012)&((Q[:,1]<e[1]+.09)); return [dark if a else mat for a in i]
    def t(C,N): return tone+.10*smooth(-.3,.5,C[:,2])-.12*smooth(-.1,-.6,C[:,1])+.10*np.array([mnoise.noise(Vector(c*2.3)) for c in C])
    b.push(np.eye(3)*s); b.sdf(f,(-.75,-.95,-.75),(.75,1.25,.75),.045,tris,m,t,sym=True); b.pop(); return A(*e)*s
def eyes(b,e,mat,r=.075,l=.10,back=.03):
    with glow(b):
        for sg in (1,-1): b.gem((e[0]*sg,e[1]-back,e[2]),Y,r*1.25,l*.6,l,mat,4,.1,side=A(1,0,0))
def teeth(b,y,z,w,n,l,mat='bone'):
    for i in range(n):
        for s in (1,-1): x=w*(1-.35*i/n); b.tube([(s*x,y-.11*i,z,.035),(s*x,y-.11*i+.01,z-l*(1.5 if i==1 else 1),.006)],4,mat,.12)
@weapon
def skull_starter(b):
    e=skull(b,'human'); eyes(b,e,'green',.06,.08)
    with glow(b):                                        # the crack runs from the crown to the left eye
        P=[(-.20,.52,.24),(-.30,.40,.42),(-.20,.30,.58),(-.31,.12,.60),(-.18,-.02,.68)]
        for a,c in zip(P[:-1],P[1:]): b.tube([(*a,.020),(*c,.016)],3,'green',.0)
    b.tube([(-.24,.31,.56,.016),(-.02,.27,.63,.006)],3,'dark'); teeth(b,.52,-.30,.13,3,.09)
    b.tube(spline([(0,-.30,.62,.0),(0,-.30,.62,.01)],1),3,'bone') if False else None
    torus(b,(0,-.05,-.44),Z,.34,.045,'cord',12,4); b.gem((0,.31,-.50),Z,.06,.12,.08,'bronze',5)
@weapon
def skull_mosscrown(b):
    e=skull(b,'bear'); eyes(b,e,'amber',.05,.07); teeth(b,.76,-.20,.15,3,.12)
    for i in range(26): a=i*2.4; r=.42*math.sqrt(i/26); p=A(r*math.cos(a),-.18+r*1.15*math.sin(a),0); p[2]=.12+.42*math.sqrt(max(0,1-(p[0]/.47)**2-((p[1]+.18)/.55)**2)); n=unit((p-A(0,-.18,.0))/A(.44,.52,.40)); b.leaf(p-n*.02,A(p[0],p[1]+.18,-.05)+A(.01,0,0),n,.26*b.rng.uniform(.8,1.2),'moss',.44,.05,two=False)
    for i in range(7): a=i*.9; o=A(math.cos(a),math.sin(a),0); b.leaf(A(0,-.18,.36)+o*A(.38,.44,0),o*.75+Z*.8,Z-o*.6,.42,'leaf',.26,.02)            # crown of leaves
    for p,h,r in (((.14,-.10,.50),.20,.15),((-.10,-.30,.50),.14,.11),((-.18,.02,.46),.11,.08)):
        q=A(*p)+Z*h; b.tube([(*p,r*.32),(*q,r*.26)],5,'cream',-.05); b.lathe([(r,-.03),(r*.86,.05),(r*.45,.11),(0,.13)],7,'capred',lambda i:.05*i,c=q)
@weapon
def skull_foxfire(b):
    e=skull(b,'fox'); eyes(b,e,'cyan',.065,.09); teeth(b,.84,-.20,.085,3,.09)
    for s in (1,-1): b.plate([(-.52,.22),(-.38,.36),(-.62,.86),(-.74,.60)],.07,'bone','bone',.03,.0) if False else b.hull([A(s*.16,-.18,.34),A(s*.36,-.26,.24),A(s*.26,-.42,.32),A(s*.36,-.36,.86),A(s*.24,-.25,.40)],'bone',.06)
    # foxfire: cold flames that stream back from the crown, one small tail each side
    for p,h,r,l,m in (((0,-.40,.34),.80,.17,(0,-.50,0),'cyan'),((.17,-.42,.24),.62,.13,(.20,-.42,0),'teal'),((-.17,-.42,.24),.68,.13,(-.22,-.40,0),'teal'),((0,-.62,.10),.52,.15,(0,-.62,0),'cyan'),((.0,-.16,.40),.55,.11,(0,-.24,0),'teal'),((.20,-.56,.0),.38,.11,(.14,-.55,0),'cyan'),((-.20,-.56,.0),.40,.11,(-.14,-.55,0),'cyan')): flame(b,p,h,r,m,5,l)
    with glow(b): [b.gem(p,Z,r,r*1.3,r*2.2,'ice',4) for p,r in (((.0,-.95,1.10),.035),((.24,-.72,.92),.03),((-.26,-.80,.98),.03),((.10,-.62,1.34),.025))]; flame(b,(0,-.20,.42),.34,.06,'ice',4,(0,-.10,0))
    vine(b,[(.36,-.10,-.06,.03),(.20,.30,-.30,.03),(-.20,.30,-.30,.03),(-.36,-.10,-.06,.03)],0,'rose',4,3); b.leaf((.06,.33,-.31),(.3,.1,-1),(0,1,0),.34,'rose',.22); b.leaf((-.06,.33,-.31),(-.3,.1,-1),(0,1,0),.30,'rose',.22)
@weapon
def skull_antlered(b):
    e=skull(b,'deer'); eyes(b,e,'purple',.06,.09)
    for s in (1,-1): antler(b,(s*.18,-.24,.42),s,1.15,.55,.075,back=-.28,tines=4); [b.leaf((s*.22,-.22,.44),(s*math.cos(a),math.sin(a),.5),(0,0,1),.24,'moss',.4) for a in (0,1.6,3)]
    b.gem((0,.26,.42),(0,.7,1),.10,.05,.10,'purple',6)
    for s in (1,-1): string(b,(s*.60,-.30,.86),(s*.60,-.30,.48),'cord',.012); b.gem((s*.60,-.30,.40),Z,.055,.12,.09,'purple',5); b.leaf((s*.60,-.30,.62),(s*.3,0,-1),(0,1,0),.26,'feather',.2)
    vine(b,[(.26,.18,.36,.028),(.0,.34,.38,.03),(-.26,.18,.36,.028),(-.34,-.2,.36,.02)],0,'root',4,3); [b.leaf((x,.32,.40),(x*2,.6,.6),(0,-.4,1),.20,'violet',.4,.1) for x in (-.13,.13)]
@weapon
def skull_owlking(b):
    e=skull(b,'owl'); eyes(b,e,'amber',.11,.10,.04)
    for s in (1,-1): torus(b,(s*.25,.335,.10),(s*.35,1,.12),.20,.028,'gold',12,4,.05)                             # gilded eye rings
    b.tube(spline([(0,.42,.06,.10),(0,.62,-.04,.085),(0,.70,-.20,.05),(0,.64,-.34,.008)],2),6,'gold',lambda i:-.02+.03*i,up=X)
    R=.40; b.rings([A(0,-.12,0)+np.c_[np.cos(np.arange(10)*.628)*r*1.05,np.sin(np.arange(10)*.628)*r,np.full(10,z)] for r,z in ((R,.40),(R*1.05,.44),(R*1.05,.52),(R,.55),(R*.9,.52),(R*.88,.40))],'gold',lambda i:-.05+.05*i,False,False,grain=X)
    for i in range(9):
        a=math.pi/2+i*2*math.pi/9; o=A(math.cos(a),math.sin(a),0); u=A(-o[1],o[0],0); H=.62 if i==0 else .40 if i in(1,8,3,6) else .30; p=A(0,-.12,.50)+o*R*1.0; b.hull([p+u*.10,p-u*.10,p+u*.10-o*.05,p-u*.10-o*.05,p+u*.06+Z*H*.45+o*.05,p-u*.06+Z*H*.45+o*.05,p+Z*H+o*.10],'gold',.03)
        if i in (0,1,8): b.gem(p+Z*.10+o*.05,o,.06,.02,.05,'amber' if i else 'ember',6)
    for s in (1,-1): [b.leaf((s*.40,-.10-.10*k,.24-.10*k),(s*(1-.1*k),-.55,.75-.32*k),(0,.8,.4),.62-.05*k,('feather','featherwhite','feather','goldleaf')[k],.20,.04) for k in range(4)]   # ear tufts and ruff
    for i in range(9): a=math.pi+.35+i*(math.pi-.7)/8; o=A(math.cos(a),math.sin(a)*.8,0); b.leaf(A(0,-.12,-.18)+o*.36,o*.9-Z*.75,Z+o,.50,'feather' if i%2 else 'featherwhite',.24,.0)
@weapon
def skull_rootmother(b):
    e=skull(b,'root','birch',tone=-.04); eyes(b,e,'pink',.075,.09)
    S=[[(0,.46,.44,.05),(.16,.20,.60,.06),(.30,-.20,.56,.06),(.36,-.50,.24,.05),(.30,-.64,-.2,.04),(.36,-.60,-.62,.012)],[(.12,.48,.30,.04),(.34,.28,.38,.055),(.46,-.06,.30,.055),(.46,-.32,-.02,.045),(.42,-.38,-.44,.035),(.52,-.30,-.86,.01)],
       [(.10,.50,-.06,.035),(.34,.42,-.08,.045),(.45,.12,-.10,.05),(.40,-.10,-.34,.04),(.26,-.02,-.66,.03),(.32,.10,-.98,.008)],[(.05,.30,.58,.05),(.10,-.10,.66,.06),(.12,-.50,.50,.055),(.10,-.72,.10,.045),(.14,-.72,-.40,.03),(.06,-.60,-.84,.01)]]
    for P in S:
        for s in (1,-1): j=b.rng.normal(0,.02,(6,3)); vine(b,[(s*p[0]+q[0],p[1]+q[1],p[2]+q[2],p[3]*.95) for p,q in zip(P,j)],0,'root',5,3,lambda i:-.05+.010*i,jag=.08)
    b.push(rot(X,-38),(0,.30,.56))                       # lotus on the brow
    for n,r,h in ((7,.34,.10),(6,.26,.20),(4,.15,.27)):
        for i in range(n): a=i*2*math.pi/n+r*9; o=A(math.cos(a),math.sin(a),0); b.leaf(o*.04,o*r+Z*h,Z-o*.6,math.hypot(r,h)*1.05,'lotus',.34,.06+h*.4,droop=-.05)
    with glow(b): b.gem((0,0,.10),Z,.06,.05,.12,'sun',6)
    b.pop()
    for s in (1,-1): [b.leaf((s*x,y,z),(s*.8,-.2,.7),(0,0,1),.24,'leaf',.34) for x,y,z in ((.30,.1,.52),(.46,-.2,.20),(.34,-.55,.30))]; b.lathe([(.0,-.05),(.045,0),(0,.07)],5,'pink',.1,c=(s*.52,-.30,-.90))
@weapon
def skull_worldbeast(b):
    e=skull(b,'beast',tris=640); eyes(b,e,'green',.065,.12); teeth(b,.98,-.20,.17,4,.13)
    for s in (1,-1):                                     # ram horns of living wood
        P=[]
        for t in np.linspace(0,1,10): a=math.radians(80-t*400); r=.44*(1-.55*t); P.append((s*(.30+.42*t),-.40+r*math.cos(a)*1.0,.12+r*math.sin(a),lerp(.165,.02,t)))
        b.tube(spline(P,2),7,'root',lambda i:-.08+.014*i+(.08 if i%2 else 0),jag=.0); q=P[3]
        for k in (2,4,6): b.leaf(P[k][:3]+A(s*.08,0,.03),(s*.8,-.3,.6),(0,0,1),.24,'leaf',.34,.06)
        b.hull([A(s*.13,.34,.24),A(s*.32,.26,.22),A(s*.24,.10,.30),A(s*.27,.20,.48),A(s*.16,.22,.32)],'bone',.08)
    for k,(y,z,h) in enumerate(((.56,.16,.10),(.40,.24,.13),(.22,.36,.0))):
        if h: b.gem((0,y,z),(0,.3,1),.05,.03,h,'bone',4,.1)
    b.tube(spline([(0,-.20,.42,.12),(.03,-.18,.58,.07),(-.03,-.24,.76,.055),(0,-.20,.92,.04)],2),6,'root',.02,jag=.1)     # and a small world tree on its crown
    for a in (.4,2.5,4.6): vine(b,[(0,-.2,.50,.05),(.20*math.cos(a),-.2+.20*math.sin(a),.50,.04),(.34*math.cos(a),-.2+.36*math.sin(a),.36,.012)],0,'root',4,2); b.tube([(0,-.21,.78,.03),(.16*math.cos(a),-.21+.16*math.sin(a),.92,.012)],3,'root',.05)
    for c,r in (((0,-.20,1.06),.24),((.18,-.10,.94),.15),((-.16,-.12,.95),.16),((-.02,-.42,.94),.17)): b.hull(np.array(c)+np.array([unit(q)*A(1,1,.72)*r for q in b.rng.normal(0,1,(16,3))]),'leaf',.04); tuft(b,A(*c)+Z*r*.45,r,8,r*1.05,'turf')
    with glow(b): [b.gem(p,Z,.035,.05,.06,'sun',4) for p in ((.20,.06,1.06),(-.22,.0,1.0),(.04,.02,1.24),(.12,-.36,1.16),(-.14,-.48,1.08))]; torus(b,(0,-.20,.40),Z,.62,.014,'green',18,3,.1)
GLOWCOL=dict(sun='ffd98a',cyan='7fe6ee',blue='7fbcf5',ember='ff8a3a',teal='66e0c0',ice='cfeaff',green='7fe8a0',sky='a6dcf6',amber='ffbe55',purple='b493ff',pink='ff9fd0')
LEAN={'w_mace_stagsong':.4,'w_greatsword_worldbough':.45,'w_greatsword_rootcleaver':.67,'w_greatbow_skyroot':.6,'w_skull_rootmother':.5,'w_skull_worldbeast':.5,'w_staff_firstlight':.67,'w_bow_willowsong':.7}
FORCE={'w_greatsword_worldbough':'green','w_skull_worldbeast':'green','w_skull_foxfire':'cyan'}
def make(n):
    QL[0]=LEAN.get(n,1.); b=B(AT,seed=sum(map(ord,n))); b.dens=.75; D[n](b); g=[f[1] for f in b.f if f[5]=='glow']; g=FORCE.get(n) or (max(set(g),key=g.count) if g else None)
    for f in b.f:                                        # one glow colour each (Neon has no texture): the rest is painted bright
        if f[5]=='glow' and f[1]!=g: f[5]='main'; f[2]=f[2]+.18
    return b.finish(n,aod=.45 if 'skull' in n else .40,rays=18,sky=.07,aok=.75),g
if __name__=='__main__':
    what=sys.argv[1]; ids=[('w_'+i if not i.startswith('w_') else i) for i in sys.argv[2:]] or list(D)
    if what=='atlas': AT.paint(); sys.exit()
    reset(); AT.paint() if not os.path.exists(AT.path) else None; info={}
    H=dict(zip(D,['Apprentice Sword','Mossbite Axe','Thornfang','Rootcleaver','Stagsong','Dawnheart','Worldbough','Apprentice Wand','Dewlight','Sporecaller','Moonwell','Emberroot','Starfall','Firstlight','Hunter Bow','Willowsong','Oakheart','Moonthread','Skyroot','Briar','Hornet','Cracked Necro Skull','Mosscrown','Foxfire','Antlered','Owlking','Rootmother','Worldbeast']))
    if what=='build':
        objs=[]
        for n in ids:
            ob,g=make(n); info[n]=dict(tris=sum(map(tris,ob)),glow=GLOWCOL.get(g),size=[round(float(v),2) for v in np.ptp(np.array([c for o in ob for c in o.bound_box]),axis=0)]); print(n,info[n],flush=True); objs+=ob
        objs+=ref_marks(); export(W+'/Weapons.fbx',objs); bpy.ops.wm.save_as_mainfile(filepath=W+'/weapons.blend'); json.dump(info,open(W+'/weapons.json','w'),indent=1)
    if what=='sheet':
        import colorsys; out=os.environ.get('SHEET',W+'/weapons_sheet.png'); cols=int(os.environ.get('COLS','7')); skl=all('skull' in i for i in ids); cw,ch=(3.4,3.4) if skl else (4.4,8.4); R=float(os.environ.get('TURN','-62'))
        for k,n in enumerate(ids):
            ob,_=make(n); c,r=k%cols,k//cols; P=np.concatenate([np.array([v.co for v in o.data.vertices]) for o in ob]); 
            if skl: M=rot(Z,-90+125) if False else rot(X,8)@rot(Z,float(os.environ.get('TURN','145')))
            elif 'crossbow' in n: M=rot(X,52)@rot(Z,-35)
            else: M=rot(Y,8)@rot(Z,R)
            Q=P@M.T; mid=(Q.max(0)+Q.min(0))/2; mid[1]=0
            for o in ob: V=np.array([v.co for v in o.data.vertices])@M.T-mid+A(c*cw,0,-r*ch); o.data.vertices.foreach_set('co',V.ravel()); o.data.update()
            cu=bpy.data.curves.new('t','FONT'); cu.body=H[n]; cu.size=.42 if not skl else .3; cu.align_x='CENTER'; to=bpy.data.objects.new('t',cu); to.location=(c*cw,-.2,-r*ch-ch*.47); to.rotation_euler=(math.pi/2,0,0); bpy.context.collection.objects.link(to); m=bpy.data.materials.get('txt') or bpy.data.materials.new('txt'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.9,.85,.7,1); m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=1; cu.materials.append(m)
        rows=(len(ids)+cols-1)//cols; w,h=cols*cw,rows*ch; px=int(os.environ.get('PX','1800')); cx,cz=(cols-1)*cw/2,-(rows-1)*ch/2; stage((px,int(px*h/w)),(cx,-60,cz),(cx,0,cz),bg=(.075,.085,.11),ortho=max(w,h),sun=4.2,fill=1.6,samples=16); shoot(out)
