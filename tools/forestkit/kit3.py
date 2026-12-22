"""Forest kit pass 3: diversity for the natural compositions (crooked, slender, twin, stilt-rooted and dead trees, fallen logs,
root arches, bare and stacked rocks, more plants). Same atlas and helpers as kit.py."""
from kit import *
def axis_of(P):
    P=np.array(P,float); s=spline(np.c_[P,np.zeros(len(P)),np.ones(len(P))],.25)
    def f(t): q=np.clip(t,0,1)*(len(s)-1); i=int(q); j=min(i+1,len(s)-1); w=q-i; return tuple(s[i,:2]*(1-w)+s[j,:2]*w)
    return f
def strands(k,cs,n,lo,hi,r0,r1,cell,size=2.0):
    for i in range(n):
        c=cs[i%len(cs)]; a=k.rng.random()*6.28; o=np.array([math.cos(a),math.sin(a),0]); k.strand(np.array(c)+o*k.rng.uniform(r0,r1),k.rng.uniform(lo,hi),o,cell,size=size,step=1.4,tone=-.3)
def CrookedA(img):
    rng=np.random.default_rng(31); ax=axis_of([(0,0),(5,1),(9.5,-1),(6,-3),(-1.5,-2),(-4,1.5)]); h=27
    S=thick(rng,ax,h,2.9,1.5,6,11,1.25,nstr=5,turn=.8); top=np.array([*ax(1),h-1.]); m=np.array([*ax(.45),h*.45])
    E=[(top,1.2,[-15,5,35],.3,2),(top,1.1,[2,9,37],.3,2),(top,1.1,[-4,-9,36],.3,1.5),(m,1.0,[20,-3,20],.25,1.5),(m+[0,0,4],.7,[15,8,25],.15,1)]; limbs(rng,S,None,E)
    tr=build_trunk('CrookedA_Trunk',S,2300,voxel=.17,outdir=OUT,moss=1.2); k=Kit(31)
    for e,r in (((-15,5,36),8),((2,9,38),8.5),((-4,-9,37),7.5),((-6,1,40),8),((20,-3,21),5.5)): k.clump(e,(r,r*.9,r*.42),int(26+r*2.4),4.2,'broad',.05,skirt=.4)
    strands(k,[(-15,5,35),(20,-3,20),(2,9,37)],14,3,9,3,7,'ivy',1.5); return tr,k.build('CrookedA_Leaves',img)
def CrookedB(img):
    rng=np.random.default_rng(37); ax=axis_of([(0,0),(-4,1),(-10,2),(-11,0),(-4,-3),(6,-2),(11,1)]); h=50
    S=thick(rng,ax,h,3.9,1.9,7,15,1.2,turn=.6); top=np.array([*ax(1),h-1.]); m=np.array([*ax(.4),h*.4])
    E=[(top,1.5,[26,6,58],.35,3),(top,1.4,[8,14,60],.35,3),(top,1.4,[12,-13,59],.35,2.5),(m,1.5,[-27,6,30],.3,2),(m+[0,0,8],1.1,[-20,-10,40],.25,2)]; limbs(rng,S,None,E)
    tr=build_trunk('CrookedB_Trunk',S,2900,voxel=.22,outdir=OUT,moss=1.0); k=Kit(37)
    for e,r in (((26,6,59),10),((8,14,61),10.5),((12,-13,60),10),((13,2,65),11),((-27,6,31),7.5),((-20,-10,41),6.5)): k.clump(e,(r,r*.92,r*.40),int(28+r*2.4),4.8,'ancient',.0,skirt=.45)
    strands(k,[(26,6,58),(-27,6,30),(-20,-10,40),(12,-13,59)],22,5,15,4,8,'ancient',1.9); return tr,k.build('CrookedB_Leaves',img)
def Slim(img):
    rng=np.random.default_rng(41); ax=axis_of([(0,0),(1.2,.3),(1.0,1.4),(2.4,1.8),(1.9,.7)]); h=38
    S=thick(rng,ax,h,1.35,.6,5,5.5,1.2,nstr=4); top=np.array([*ax(1),h-.5]); E=[(top,.55,[7,3,44],.15,1.2),(top,.55,[-4,4,45],.15,1.2),(np.array([*ax(.72),h*.72]),.45,[-5,-3,33],.12,1),(np.array([*ax(.85),h*.85]),.45,[7,-4,38],.12,1)]; limbs(rng,S,None,E)
    tr=build_trunk('Slim_Trunk',S,1200,voxel=.12,outdir=OUT,moss=.6); k=Kit(41)
    for e,r in (((6,3,45),5.6),((-3.5,3.5,46),5.8),((2,0,50),6),((-5,-3,34),3.8),((6.5,-3.5,39),4.6)): k.clump(e,(r,r,r*.5),int(18+r*2.6),3.5,'broad',.10,skirt=.45)
    return tr,k.build('Slim_Leaves',img)
def Twin(img):
    rng=np.random.default_rng(43); S=[]
    for s in (0,math.pi):
        ax=lambda t,s=s:((3.4+7*max(0,t-.62)*2.2)*math.cos(s+t*4.2),(3.0+7*max(0,t-.62)*2.2)*math.sin(s+t*4.2)); S+=thick(rng,ax,46,2.7,1.5,5,13,1.15,nstr=5,turn=.5)
    a=np.array([3.4,0,45]); tops=[np.array([(3.4+5.85)*math.cos(s+4.2),(3.+5.85)*math.sin(s+4.2),45.]) for s in (0,math.pi)]; E=[]
    for q in tops: d=np.array([q[0],q[1],0])/np.linalg.norm(q[:2]); n=np.array([-d[1],d[0],0]); E+=[(q,1.2,q+d*14+[0,0,10],.3,2.5),(q,1.1,q+n*12+[0,0,13],.3,2),(q,1.0,q-n*9+d*3+[0,0,12],.3,2)]
    limbs(rng,S,None,E); tr=build_trunk('Twin_Trunk',S,3400,voxel=.22,outdir=OUT,moss=1.1); k=Kit(43)
    for (_,_,e,_,_),r in zip(E,(10,10.5,9,10.5,9.5,10)): k.clump(np.array(e)+[0,0,1],(r,r,r*.42),int(28+r*2.3),4.9,'broad',.03,skirt=.45)
    k.clump((0,0,62),(12,12,5),54,4.9,'broad',.12,skirt=.4); strands(k,[e[2] for e in E],16,4,11,4,8,'ivy',1.7); return tr,k.build('Twin_Leaves',img)
def Stilt(img):
    rng=np.random.default_rng(47); ax=lambda t:(3*math.sin(t*3),4*t*t); h=66; S=[]; z0=17
    S.append(spline([[*ax(t),lerp(z0,h,t),lerp(4.6,2.9,t)] for t in np.linspace(0,1,10)]))
    for i in range(9):                    # legs: one wide gap to walk through on either side
        a=2*math.pi*i/9+rng.normal(0,.12)
        if abs(math.sin(a))<.33: a+=.5*np.sign(math.sin(a)+.01)
        R=rng.uniform(15,22); bow=rng.uniform(.8,1.15); S.append(spline([[*(np.array([math.cos(a),math.sin(a)])*(R+7)),-2,.5],[*(np.array([math.cos(a+.06),math.sin(a+.06)])*(R+1.5)),.6,1.1],[*(np.array([math.cos(a),math.sin(a)])*R*.86*bow),6,1.55],[*(np.array([math.cos(a-.05),math.sin(a-.05)])*R*.55),13.5,1.8],[*(np.array([math.cos(a),math.sin(a)])*4.2),19.5,2.0],[*(np.array([math.cos(a+.3),math.sin(a+.3)])*3.7+ax(.25)),30,1.6],[*(np.array([math.cos(a+.7),math.sin(a+.7)])*3.0+ax(.6)),46,1.2]]))
    for i in range(7):                    # thinner roots that cross between the legs
        a=rng.random()*6.28; b=a+rng.uniform(.6,1.2); R=16; S.append(spline([[R*.72*math.cos(a),R*.72*math.sin(a),10,.5],[R*.8*math.cos((a+b)/2),R*.8*math.sin((a+b)/2),7,.55],[R*1.02*math.cos(b),R*1.02*math.sin(b),1.2,.6],[R*1.2*math.cos(b+.1),R*1.2*math.sin(b+.1),-1.2,.4]]))
    top=np.array([*ax(1),h-1.]); E=[(top,2.4,[24,8,80],.6,4),(top,2.4,[-22,10,79],.6,4),(top,2.2,[3,-20,82],.6,4),(top,2.2,[-2,24,86],.6,3),(np.array([*ax(.6),46]),2.0,[-26,-12,58],.5,2),(np.array([*ax(.7),50]),1.8,[25,-10,62],.5,2)]; limbs(rng,S,None,E)
    tr=build_trunk('Stilt_Trunk',S,5600,voxel=.30,outdir=OUT,moss=1.1); k=Kit(47); k.kind='ancient'
    for (_,_,e,_,_),r in zip(E,(15,15,15.5,14,11.5,11.5)): k.clump(np.array(e)+[0,0,1.5],(r,r,r*.5),66,6.4,'ancient',.02)
    k.clump((0,4,92),(16,16,8),62,6.4,'ancient',.1); strands(k,[e[2] for e in E],38,8,24,7,12,'ancient',2.2); return tr,k.build('Stilt_Leaves',img)
def Snag(img):
    rng=np.random.default_rng(53); S=[]; r0=3.4; S.append(spline([[0,0,-1,r0*1.25],[0,0,4,r0*.95],[.4,.2,9,r0*.72],[.6,.2,11,r0*.4]]))
    for i in range(11):
        a=2*math.pi*i/11+rng.normal(0,.1); pts=root(rng,a,r0*1.15,r0*1.1,11*rng.uniform(.6,1.15),1.0,below=-1.,bend=.5); H=rng.uniform(9,22)
        for t in (.3,.6,.85,1.): pts.append([r0*(.95-.12*t)*math.cos(a+t*.5),r0*(.95-.12*t)*math.sin(a+t*.5),H*t,lerp(1.15,.18,t**2.2)])
        S.append(spline(pts))
    S.append(spline([[1,1,12,.9],[6,3,15,.55],[10,2,19,.3],[12,3,24,.12]])); tr=build_trunk('Snag_Trunk',S,2100,voxel=.17,outdir=OUT,moss=1.8); k=Kit(53)
    for i in range(70):
        a=rng.random()*6.28; z=rng.uniform(1,15)*rng.random()**.5; o=np.array([math.cos(a),math.sin(a),0.]); k.leaf(o*(r0*(1.35-.03*z)+.5)+[0,0,z],np.array([0,0,-1.])+o*.4+rng.normal(0,.3,3),o+[0,0,.3],2.3*rng.uniform(.7,1.25),'ivy' if a>2 else 'moss',int(rng.integers(0,4)),o*.6+np.array([0,0,.5]))
    k.fern((1.8,-1.2,9.5),2.6,6); return tr,k.build('Snag_Leaves',img)
def Stump(img):
    rng=np.random.default_rng(59); S=thick(rng,lambda t:(0,0),3.6,2.6,2.5,8,8.5,1.1,nstr=6,turn=.05); tr=build_trunk('Stump_Trunk',S,1300,voxel=.14,outdir=OUT,moss=1.9); k=Kit(59)
    for i in range(26):
        a=rng.random()*6.28; o=np.array([math.cos(a),math.sin(a),0.]); r=rng.uniform(.6,2.9); k.leaf(o*r+[0,0,4.0+(.2 if r<2 else -.5)],o+rng.normal(0,.4,3)-[0,0,.5*(r>2)],np.array([0,0,1.])+o*.4,1.7*rng.uniform(.7,1.2),'moss',int(rng.integers(1,4)),np.array([0,0,1.]))
    k.fern((.8,.5,3.8),1.9,6); return tr,k.build('Stump_Leaves',img)
def log(name,seed,L,r,tris,plate):
    def f(img):
        rng=np.random.default_rng(seed); y=lambda x:1.6*math.sin(x*.13+seed); X=np.linspace(-L/2,L/2,9)
        P=[[x,y(x),r*.62+.5*math.sin(x*.2),lerp(r,r*.55,i/8)] for i,x in enumerate(X)]; S=[spline(P)]
        for j in range(6): a=j*1.047; S.append(spline([[p[0]+rng.normal(0,.3),p[1]+p[3]*.75*math.cos(a+i*.12),p[2]+p[3]*.75*math.sin(a+i*.12),p[3]*.38] for i,p in enumerate(P)]))
        for x,s in ((L*.12,1),(L*.28,-1),(L*.40,1),(-L*.1,-1)): q=S[0][int((x/L+.5)*(len(S[0])-1))]; S.append(spline([[*q[:3],q[3]*.5],[q[0]+1.5,q[1]+s*r*1.3,q[2]+r*1.0,q[3]*.32],[q[0]+3.2+rng.uniform(0,2),q[1]+s*r*rng.uniform(1.7,3),q[2]+r*rng.uniform(1.6,3.2),.12]]))
        if plate:                         # torn-out roots
            for i in range(11): a=i*.571+rng.normal(0,.15); R=r*rng.uniform(1.6,3.1); S.append(spline([[-L/2+2.5,y(-L/2)+r*.4*math.cos(a),r*.8+r*.4*math.sin(a),r*.42],[-L/2-.4,y(-L/2)+r*1.1*math.cos(a),r*.9+r*1.1*math.sin(a),r*.30],[-L/2-1.6+rng.uniform(-1,1),y(-L/2)+R*.75*math.cos(a+.2),r*.9+R*.75*math.sin(a+.2),r*.18],[-L/2-.8+rng.uniform(-2,1.5),y(-L/2)+R*math.cos(a+.35),r*.9+R*math.sin(a+.35),.12]]))
        tr=build_trunk(name+'_Trunk',S,tris,voxel=.17,outdir=OUT,moss=1.7); k=Kit(seed); s=S[0]
        for i in range(int(L*4.2)):
            q=s[rng.integers(2,len(s)-3)]
            if math.sin(q[0]*.35+seed)<-.25 and rng.random()<.85: continue          # bare stretches of bark
            a=rng.normal(0,.6); d=np.array([0,math.sin(a),math.cos(a)])*q[3]*1.22; n=d/np.linalg.norm(d); k.leaf(q[:3]+d,np.array([rng.normal(0,.7),math.sin(a)+rng.normal(0,.4),-.3]),n,1.9*rng.uniform(.7,1.3),'moss' if rng.random()<.7 else 'ivy',int(np.clip(2+math.cos(a)-abs(a)+rng.normal(0,.5),0,3)),n*.5+np.array([0,0,.6]))
        for x in rng.uniform(-L*.4,L*.4,3): q=s[int((x/L+.5)*(len(s)-1))]; k.fern(q[:3]+[0,0,q[3]*1.05],rng.uniform(1.5,2.4),6)
        for x in rng.uniform(-L*.4,L*.4,4): q=s[int((x/L+.5)*(len(s)-1))]; k.strand(q[:3]+[0,q[3]*rng.choice([-1,1])*1.1,q[3]*.7],q[2]+q[3]*.6,np.array([0,1.,0]),'ivy',size=1.2,step=.9)
        return tr,k.build(name+'_Leaves',img)
    return f
def ArchC(img):                           # two root bundles that grew into each other; low and lopsided
    rng=np.random.default_rng(67); P=np.array([[-15,1,-1.5],[-10.5,.5,3.5],[-6,-.5,8.6],[0,-.6,10.4],[5,.3,9.2],[9,1,5],[12,.6,1],[15,0,-1.5]],float); S=[]
    for j in range(5):
        a0=j*1.257; S.append(spline([[p[0],p[1]+1.25*math.cos(a0+i*.95),p[2]+1.25*math.sin(a0+i*.95),(1.15,.95,.8,.75,.7,.8,.9,.6)[i]*(1.15 if j<2 else .8)] for i,p in enumerate(P)]))
    for sg,bx in ((-1,-11),(1,11.5)):
        for i in range(5): a=(math.pi if sg<0 else 0)+rng.uniform(-1.4,1.4); R=rng.uniform(5,9); S.append(spline([[bx+R*math.cos(a),R*math.sin(a)*.9,-1,.3],[bx+R*.5*math.cos(a),R*.5*math.sin(a),.9,.65],[bx+sg*-.6,.5,4.2,.8]]))
    tr=build_trunk('ArchC_Trunk',S,2500,voxel=.16,outdir=OUT,moss=1.5); k=Kit(67); s=spline(np.c_[P,np.ones(len(P))*1.9])
    for q in s[8:-8]:
        for _ in range(3): a=rng.normal(0,.7); d=np.array([rng.normal(0,.3),math.sin(a)*2.3,math.cos(a)*2.3]); n=d/np.linalg.norm(d); k.leaf(q[:3]+d,np.array([rng.normal(0,.6),math.sin(a),-.4]),n,2.1*rng.uniform(.7,1.3),'ivy' if rng.random()<.6 else 'moss',int(np.clip(2+math.cos(a)-abs(a)*.8+rng.normal(0,.5),0,3)),n*.6+np.array([0,0,.5]))
    for _ in range(16): q=s[rng.integers(14,len(s)-14)]; o=np.array([0,rng.choice([-1.,1.]),0]); k.strand(q[:3]+o*1.6,rng.uniform(1.5,4.5),o,'ivy',size=1.3,step=.9)
    return tr,k.build('ArchC_Leaves',img)
def Tangle(img):                          # roots creeping over the ground; some loops high enough to step under
    rng=np.random.default_rng(71); S=[]
    for i in range(9):
        x=-15; y=rng.uniform(-6,6); pts=[[x,y,-1.3,.5]]; H=rng.uniform(1.2,4.2) if i%3 else rng.uniform(4,6)
        for j in range(5): x+=rng.uniform(4,7); y+=rng.normal(0,2.6); pts.append([x,y,H*abs(math.sin(j*1.35+i))-.4,rng.uniform(.6,1.15)])
        pts.append([x+4,y+rng.normal(0,2),-1.4,.3]); S.append(spline(pts))
    tr=build_trunk('Tangle_Trunk',S,2400,voxel=.16,outdir=OUT,moss=1.8); k=Kit(71)
    for i in range(90):
        s=S[rng.integers(len(S))]; q=s[rng.integers(3,len(s)-3)]
        if q[2]<.4: continue
        a=rng.normal(0,.6); n=np.array([0,math.sin(a),math.cos(a)]); k.leaf(q[:3]+n*q[3]*1.1,rng.normal(0,.7,3)-[0,0,.3],n,1.5*rng.uniform(.7,1.3),'moss',int(rng.integers(1,4)),n*.5+np.array([0,0,.6]))
    return tr,k.build('Tangle_Leaves',img)
def P_boulder(k):
    for c,r,s,m in (((0,0,4.5),(9,8,10),61,.30),((8.5,-3,2),(6,5.5,6),62,.45),((-7,5,1.2),(5,4.5,4.2),63,.0)): k.rock(c,r,s,m); m and k.moss_fringe(c,r,34,2.5,.55,seed=s)
def P_bare(k): k.rock((0,0,1.2),(4.6,3.6,4.2),64,0)
def P_bareb(k): k.rock((0,0,.4),(2.6,3.4,1.9),65,0); k.rock((2.9,1.2,.1),(1.3,1.2,1.0),66,0,sub=1)
def P_slab(k):
    for c,r,s,m in (((0,0,.6),(9,6,2.0),67,.35),((1.5,1.2,3.0),(6.6,4.6,1.5),68,.5),((-3.2,-1.5,4.7),(3.6,2.8,1.1),69,.0)): k.rock(c,r,s,m)
    k.moss_fringe((1.5,1.2,3.0),(6.6,4.6,1.5),22,1.7,.5,seed=68)
def P_pebbles(k):
    for i in range(11): a=i*2.4; r=.5*i**.85; s=k.rng.uniform(.35,1.1); k.rock((r*math.cos(a),r*math.sin(a),s*.1),(s*1.2,s,s*.7),70+i,.35 if i%4==0 else 0,sub=1)
def P_reeds(k):
    for i in range(22):
        a=i*2.4; r=.25+.38*math.sqrt(i); o=np.array([math.cos(a),math.sin(a),0]); k.blade((r*math.cos(a),r*math.sin(a),-1.),o,k.rng.uniform(4.6,8),.34,'under',k.rng.integers(1,4),.22)
    for i in range(5):
        a=i*2.2; p=np.array([.9*math.cos(a),.9*math.sin(a),-1.]); h=k.rng.uniform(5.5,8); k.slim(p,np.array([.04*math.cos(a),.04*math.sin(a),1.]),np.array([1.,0,0]),h,'stem',0,np.array([0,0,1.]),w=.012); q=p+np.array([.04*math.cos(a),.04*math.sin(a),1.])*h*.9; k.rock(q,(.2,.2,.75),5+i,sub=1,cell='soil')
def P_clover(k):
    for i in range(54):
        a=i*2.39996; r=.52*math.sqrt(i); o=np.array([math.cos(a),math.sin(a),0]); k.leaf(np.array([r*math.cos(a),r*math.sin(a),.12+.25*k.rng.random()]),o+[0,0,.35],np.array([0,0,1.])-o*.3,k.rng.uniform(.8,1.35),'under' if i%3 else 'moss',int(k.rng.integers(1,4)),np.array([0,0,1.]))
    for i in range(6): a=i*1.9; r=k.rng.uniform(.6,3.3); k.flower((r*math.cos(a),r*math.sin(a),0),.6,.42,'white')
def P_moss(k):
    for i in range(70):
        a=i*2.39996; r=.62*math.sqrt(i); o=np.array([math.cos(a),math.sin(a),0]); k.leaf(np.array([r*math.cos(a),r*math.sin(a)*.75,.55*math.exp(-(r/3.4)**2)-.05]),o+[0,0,-.12],np.array([0,0,1.])+o*.2,k.rng.uniform(1.3,2.1),'moss',int(np.clip(2.4-r*.35+k.rng.normal(0,.6),0,3)),np.array([0,0,1.]),droop=.1)
def bell(k,p,h,size,cell):
    """nodding bell flowers up one arched stem"""
    p=np.array(p,float); a=k.rng.random()*6.28; o=np.array([math.cos(a),math.sin(a),0]); k.blade(p,o,h,.12,'stem',0,.5)
    for t in (.62,.76,.9,1.0):
        q=p+o*h*.5*t*t+np.array([0,0,h*(t*1.5-.62*t*t)]); s=size*(1.25-t*.5); r=[q+np.array([math.cos(b)*s*.42,math.sin(b)*s*.42,-s*.8]) for b in np.linspace(0,5.03,5)]
        k.poly([q]+r,[(0,i+1,(i+1)%5+1) for i in range(5)],cell,0,uvs=[(0,1)]+[(0,.1)]*5)
def P_bells(k):
    for i in range(7): a=i*2.4; r=.35*i**.8; bell(k,(r*math.cos(a),r*math.sin(a),0),k.rng.uniform(1.8,3.2),.7,'capdark' if i%3 else 'violet')
    for i in range(10): a=i*2.1; r=k.rng.uniform(.2,1.9); k.blade((r*math.cos(a),r*math.sin(a),-.1),np.array([math.cos(a),math.sin(a),0]),k.rng.uniform(1,1.9),.3,'under',k.rng.integers(0,3))
def P_fernbig(k): k.fern((0,0,0),6.2,11); k.fern((2.6,1.4,0),3.4,7)
def P_sapling(k):
    k.kind='broad'
    for h,o,r in ((9,(0,0),2.4),(6.5,(2.1,.6),1.7),(7.6,(-1.5,1.4),1.9)):
        b=np.array([o[0]*.3,o[1]*.3,-.3]); t=np.array([o[0],o[1],h]); d=t-b; k.slim(b,d,np.array([1.,0,0]),np.linalg.norm(d),'soil',0,np.array([0,1.,.3]),w=.028); k.slim(b,d,np.array([0,1.,0]),np.linalg.norm(d),'soil',0,np.array([1.,0,.3]),w=.028); k.clump(t,(r,r,r*.7),15,1.9,'broad',.12,skirt=.5)
def P_tall(k):
    for i in range(26): a=i*2.4; r=.42*math.sqrt(i); k.blade((r*math.cos(a),r*math.sin(a),-.1),np.array([math.cos(a),math.sin(a),0]),k.rng.uniform(2.4,4.8),.26,'under' if i%4 else 'willow',k.rng.integers(1,4),.6)
B3={'CrookedA':CrookedA,'CrookedB':CrookedB,'Slim':Slim,'Twin':Twin,'Stilt':Stilt,'Snag':Snag,'Stump':Stump,'LogA':log('LogA',61,36,2.5,2700,True),'LogB':log('LogB',63,17,1.35,1500,False),'ArchC':ArchC,'Tangle':Tangle}
for i,(n,f) in enumerate({'BoulderBig':P_boulder,'RockBareA':P_bare,'RockBareB':P_bareb,'RockSlabs':P_slab,'Pebbles':P_pebbles,'Reeds':P_reeds,'Clover':P_clover,'MossPatch':P_moss,'FlowersBells':P_bells,'FlowersWhite':flowers(['white','white','gold']),'FernBig':P_fernbig,'Sapling':P_sapling,'TallGrass':P_tall}.items()): B3[n]=props((f,80+i,n))
BUILD.update(B3)
if __name__=='__main__': [run(n) for n in sys.argv[1:]]
