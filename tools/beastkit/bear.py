"""Rune Bear: sculpted body, hand-placed head, runes laid exactly on the facets."""
from bk import *
b=Beast('RuneBear'); B=b.part('Body',(0,-1,7.2)); H=b.part('Head',(0,5.2,8.6),'Body'); J=b.part('Jaw',(0,8.15,7.05),'Head')
for k,x,y,z in (('LegFL',-2.6,3.0,6.9),('LegFR',2.6,3.0,6.9),('LegHL',-2.2,-4.7,6.7),('LegHR',2.2,-4.7,6.7)): b.part(k,(x,y,z),'Body')
FUR,BELLY,MASK,CHEST,PAW,CLAW,NOSE,MOUTH,TOOTH,INEAR,MOSS,LEAF,EYE,DARKF=range(14)
# --- body -------------------------------------------------------------------------------------------------------------
S=Sdf(1.2).add(ell((0,3.2,6.9),(2.7,3.2,3.1))).add(ell((0,1.7,9.6),(1.7,2.9,2.8),-.12),.7).add(ell((2.0,2.5,8.3),(1.55,2.0,2.25),.25),.3,True)
S.add(ell((0,-1.4,7.3),(2.75,4.2,2.75)),.8).add(ell((0,-4.9,7.5),(2.5,3.0,2.7)),.6).add(ell((1.75,-5.0,7.3),(1.35,2.3,2.2),-.1),.25,True)
S.add(cone((0,3.8,8.7),(0,7.2,8.7),2.7,2.2),.6).add(ell((0,5.6,6.6),(1.8,1.7,2.1),.3),.5).add(cone((0,-7.3,8.2),(0,-8.3,7.3),.75,.45),.2)
bV,bF=S.mesh((-5,-9.4,2.5),(5,10,13.2),.13,430); b.add(B,(bV,bF),FUR); b.occ.append(S)
for a,c,n,w,t in (((.0,6.6,6.4),(0,7.0,3.9),(0,1,.3),.95,.45),((1.1,6.0,6.5),(1.35,6.2,4.1),(.5,1,.2),.95,.45),((2.0,5.0,6.6),(2.35,5.2,4.6),(1,.8,.2),.8,.4),   # chest ruff
                  ((1.3,-.6,5.0),(1.3,-2.6,3.9),(.6,0,-.7),.8,.35),((.6,-2.4,4.8),(.6,-4.4,4.1),(.4,0,-1),.8,.35)): b.add(B,shard(a,c,n,w,t),FUR if a[1]<2 else CHEST,True)
# --- legs -------------------------------------------------------------------------------------------------------------
def leg(k,sg,front):
    L=Sdf(); y0=3.2 if front else -4.9
    if front:
        L.add(ell((2.75,3.0,5.9),(1.5,1.95,2.35),.08)).add(cone((2.95,2.7,5.0),(3.05,3.2,1.6),1.65,1.28),.35).add(ell((3.05,3.75,.72),(1.5,1.9,.88)),.35); toe=(3.05,5.4)
    else:
        L.add(ell((2.3,-4.5,6.0),(1.45,2.2,2.5),-.2)).add(cone((2.6,-3.7,4.7),(2.7,-5.8,2.5),1.65,1.05),.35).add(cone((2.7,-5.8,2.5),(2.7,-5.3,.9),1.05,1.05),.3).add(ell((2.75,-4.6,.66),(1.3,1.9,.78)),.35); toe=(2.75,-2.95)
    for i,d in enumerate((-.98,-.34,.32,.94)): L.add(ell((toe[0]+d,toe[1]-.30*abs(d)**1.5-.25,.5),(.36,.62,.5)),.08)
    L.add(lambda p:p[...,2]*-1.,.05,cut=False) if False else None
    y=toe[1]; V,F=L.mesh((.2,y-6.5,-.6),(5.4,y+1.2,9.6),.10,290); V[:,2]=np.maximum(V[:,2],0.); f=lambda vf:vf if sg>0 else mir(*vf)
    b.add(k,f((V,F)),FUR if front else DARKF); b.occ.append((lambda L:lambda p:np.minimum(L(p),L(p*A(-1,1,1))))(L)) if sg>0 else None
    for i,d in enumerate((-.98,-.34,.32,.94)):
        x=toe[0]+d; yy=toe[1]-.30*abs(d)**1.5+.18; b.add(k,f(loft([(x,yy,.62,.20,.22),(x*1.0+d*.05,yy+.55,.55,.15,.17),(x+d*.08,yy+1.0,.20,.06,.07)],4)),CLAW)
    if front: fur=(((3.0,1.7,5.6),(3.2,.55,3.7),(.5,-1,0),.8,.35),((3.1,2.2,4.0),(3.3,1.3,2.3),(.5,-1,0),.65,.3))
    else: fur=(((3.0,-5.9,5.8),(3.1,-7.3,3.9),(.5,-1,0),.85,.35),((2.85,-6.3,3.7),(2.95,-7.1,2.1),(.5,-1,0),.6,.3))
    for a,c,n,w,t in fur: b.add(k,f(shard(a,c,n,w,t)),FUR if front else DARKF)
for k,s,f in (('LegFL',-1,1),('LegFR',1,1),('LegHL',-1,0),('LegHR',1,0)): leg(k,s,f)
# --- head: planes placed by hand ----------------------------------------------------------------------------------------
HO,HS=A(0,11.6,7.0),1.16
HP=dict(NT=(0,-.10,1.50),NF=(0,.0,.92),PH=(0,-.10,.50),LB=(0,-.30,.12),BR0=(0,-1.05,1.72),BR1=(0,-1.95,2.02),BRW=(0,-2.45,2.86),FO=(0,-3.2,3.55),CR=(0,-4.3,3.85),OC=(0,-5.6,3.2),NK=(0,-5.8,1.4),BK=(0,-5.5,.0),PB=(0,-3.2,.38),
 nt=(.42,-.20,1.44),ns=(.50,-.22,.98),m1=(.56,-1.0,1.62),m2=(.66,-1.75,1.88),s1=(.82,-.62,.86),s2=(1.12,-1.55,1.02),l1=(.60,-.42,.12),l2=(1.02,-1.35,.05),l3=(1.35,-2.45,-.14),
 ei=(.70,-2.05,2.10),eo=(1.58,-2.75,2.22),bi=(.62,-2.30,2.78),bo=(1.62,-2.80,2.92),ue=(1.28,-2.30,1.52),ck=(1.85,-2.85,1.05),zy=(2.25,-3.35,1.95),te=(2.05,-3.55,2.90),
 fs=(1.0,-3.25,3.42),cs=(1.25,-4.3,3.62),R1=(2.95,-4.35,1.25),R2=(2.45,-3.9,.10),R3=(1.75,-3.7,-.55),bs1=(2.3,-5.2,2.5),bs2=(2.4,-5.4,.9),bs3=(1.4,-5.4,-.35),bts=(1.5,-5.3,3.15))
HF='NT NF ns nt|NF PH ns|PH LB l1|PH l1 s1 ns|NT nt m1 BR0|BR0 m1 m2 BR1|nt ns s1 m1|m1 s1 s2 m2|s1 l1 l2 s2|s2 l2 l3 ck|s2 ck ue|m2 s2 ue ei|BR1 m2 ei bi|BR1 bi BRW|ei ue eo bo bi|ue ck zy eo|eo zy te bo|BRW bi fs FO|bi bo fs|bo te fs|FO fs cs CR|fs te cs|CR cs bts OC|cs te bs1 bts|te zy R1 bs1|zy ck R1|ck l3 R2|ck R2 R1|l3 R3 R2|R1 R2 bs2|R1 bs2 bs1|R2 R3 bs3 bs2|OC bts bs1 NK|NK bs1 bs2|NK bs2 bs3 BK|LB l1 l2 PB|PB l2 l3|PB l3 R3|PB R3 bs3 BK'
names=HF.split('|'); hV,hF,hg=cage(HP,HF,HO,HS); tag=np.full(len(hF),FUR)
for i,n in enumerate(names):
    k=set(n.split()); t=FUR
    if i in (0,1): t=NOSE
    elif i<12: t=MASK
    elif 'PB' in k: t=MOUTH
    tag[hg==i]=t
tag[[('ck' in names[g].split() and 'l3' in names[g].split()) for g in hg]]=MASK
b.add(H,(hV,hF),tag); q=lambda *p:tuple(HO+A(*p)*HS)
hs=Sdf().add(ell(q(0,-4.0,1.7),(2.4*HS,1.9*HS,2.0*HS))).add(cone(q(0,-3,1.1),q(0,-.9,.95),1.2*HS,.75*HS),.3); b.occ.append(hs)
# heavy brow ridge, ears, cheek ruff
b.add(H,hull([q(.45,-2.10,2.72),q(1.72,-2.62,2.98),q(1.75,-2.95,3.05),q(.55,-2.6,3.12),q(1.1,-2.95,3.35),q(.5,-2.22,2.55),q(1.66,-2.70,2.72)]),FUR,True)
def ear():
    c=A(1.75,-4.05,3.45); r=nz(A(.75,0,.62)); f=nz(A(.35,1,-.05)); f=nz(f-r*f.dot(r)); u=np.cross(f,r); u=u*np.sign(u[2]); r2=r; O=[];I=[]
    for a in (-100,-62,-25,12,50,88,118): a=math.radians(a); d=r2*math.cos(a)+u*math.sin(a); O.append(c+r2*.25+d*.74); I.append(c+r2*.23+d*.52+f*.12)
    base=c-r2*.55; O=[base-u*.55,*O,base+u*.55]; I=[base-u*.35+f*.1,*I,base+u*.35+f*.1]; V=[*O,*I,c+r2*.15-f*.22,c+r2*.2-f*.62,base-f*.5]; n=len(O); F=[];T=[]
    for i in range(n):
        j=(i+1)%n; F+=[(i,j,n+j),(i,n+j,n+i),(n+i,n+j,2*n),(j,i,2*n+1)]; T+=[FUR,FUR,INEAR,FUR]
    V=np.array([HO+p*HS for p in V]); F=np.array(F); 
    if norms(V,F[:1])[0].dot(f)<0: F=F[:,::-1]
    return V,F,np.array(T)
eV,eF,eT=ear(); b.add(H,(eV,eF),eT,True)
for a,c,n,w,t in (((2.35,-3.9,1.9),(3.1,-5.9,1.0),(1,.3,.1),.85,.34),((2.2,-3.7,.6),(2.75,-5.4,-.7),(1,.3,-.4),.85,.34),((1.3,-3.6,-.35),(1.5,-4.9,-1.7),(.3,.4,-1),.75,.3),((1.9,-4.6,3.0),(2.4,-6.7,2.5),(1,0,.6),.85,.3),((.6,-4.6,3.6),(.75,-6.8,3.3),(.2,0,1),.9,.3)): b.add(H,shard(q(*a),q(*c),n,w*HS,t*HS),FUR,True)
# eyes: raised almond lens, painted in eye coordinates
ec=(A(*HP['ei'])+A(*HP['eo'])+A(*HP['ue'])+A(*HP['bi'])+A(*HP['bo']))/5+A(.02,.02,-.05); en=nz(A(.52,1,-.02)); er=nz(np.cross(en,A(0,0,1))); er=er*np.sign(er[0]); eu=np.cross(er,en); eu=eu*np.sign(eu[2]); er=nz(er+eu*.12); eu=nz(eu-er*eu.dot(er))
ring=[(-.52,-.10),(-.28,.17),(.05,.26),(.36,.20),(.52,.04),(.30,-.19),(-.02,-.26),(-.32,-.23)]
EV=[ec+er*x+eu*y+en*.0 for x,y in ring]+[ec+er*x*.6+eu*y*.6+en*.17 for x,y in ring]+[ec-en*.35]; n=len(ring); EF=[]
for i in range(n): j=(i+1)%n; EF+=[(i,j,n+j),(i,n+j,n+i),(j,i,2*n)]
EF+=[(n,n+i,n+i+1) for i in range(1,n-1)]; EV=np.array([HO+p*HS for p in EV]); EF=np.array(EF); 
if norms(EV,EF[-1:])[0].dot(en)<0: EF=EF[:,::-1]
b.add(H,(EV,EF),EYE,True)
def tooth(a,c,w): return loft([(*a,w),(*(A(*a)*.5+A(*c)*.5),w*.72),(*c,w*.12)],4,tip=True)
for x,y,L,w in ((.56,-.62,.52,.15),(.34,-.45,.2,.09),(.82,-1.05,.2,.09),(.98,-1.45,.22,.11),(1.1,-1.85,.2,.11)): b.add(H,tooth(q(x,y,.22),q(x,y-.05,.22-L),w*HS),TOOTH,True)
# --- jaw -----------------------------------------------------------------------------------------------------------------
JP=dict(JF=(0,-.62,.05),JC=(0,-.50,-.50),JU=(0,-1.6,-.98),JB=(0,-3.5,-.72),JT=(0,-3.5,.02),a1=(.46,-.80,.06),a2=(.95,-1.7,-.04),a3=(1.26,-2.6,-.16),a4=(1.15,-3.5,.05),b1=(.44,-.70,-.52),b2=(.88,-1.6,-.80),b3=(1.36,-2.75,-.86),b4=(1.05,-3.6,-.6))
JFc='JF a1 b1 JC|JC b1 b2 JU|JU b2 b3 JB|a1 a2 b2 b1|a2 a3 b3 b2|a3 a4 b4 b3|b3 b4 JB|JF a1 a2 JT|a2 a3 JT|a3 a4 JT|JT a4 b4 JB'
jV,jF,jg=cage(JP,JFc,HO,HS); jt=np.where(np.isin(jg,(7,8,9)),MOUTH,MASK); b.add(J,(jV,jF),jt)
for x,y,L,w in ((.42,-.88,.44,.13),(.16,-.76,.2,.08),(.72,-1.6,.18,.1),(.86,-2.0,.18,.1)): b.add(J,tooth(q(x,y,-.05),q(x,y+.03,-.05+L),w*HS),TOOTH,True)
b.add(J,shard(q(0,-1.3,-.6),q(0,-2.3,-1.35),(0,.5,-1),.45,.2),MASK)
# --- moss and leaves on the back ---------------------------------------------------------------------------------------------
c=bV[bF].mean(1); n=norms(bV,bF); rngm=np.random.default_rng(12); m=(n[:,2]>.5)&(c[:,2]>8.6)&(np.abs(c[:,0])<2.3)&(c[:,1]<2.9)&(c[:,1]>-7)&(rngm.random(len(c))>.16); b.add(B,shell(bV,bF,m,.26,.10,2),MOSS)
rng=np.random.default_rng(8); top=np.where(m)[0]
for i in rng.choice(top,min(26,len(top)),replace=False):
    p=c[i]+n[i]*.22; a=rng.uniform(0,6.28)
    for j in range(3): d=A(math.cos(a+j*2.1),math.sin(a+j*2.1),.55+rng.uniform(0,.5)); b.add(B,leaf(p,d,n[i]+A(0,0,.3),rng.uniform(.55,.95),rng.uniform(.34,.5)),LEAF)
# --- runes ---------------------------------------------------------------------------------------------------------------
b.part('Runes',(0,-1,7.2),'Body','Glow'); b.part('HeadRunes',(0,5.2,8.6),'Head','Glow')
def arc(c,r,a0,a1,n): return [(c[0]+r*math.cos(math.radians(a)),c[1]+r*math.sin(math.radians(a))) for a in np.linspace(a0,a1,n)]
U=lambda w,top,bot:[(w*math.sin(a),bot+(top-bot)*(1-math.cos(a))**1.25) for a in np.linspace(-1.5708,1.5708,9)]
G_SHO=[[(0,1.6),(.55,.95),(0,.3),(-.55,.95),(0,1.6)],[(0,.3),(0,-1.45)],U(1.15,.55,-.35),U(.75,-.55,-1.1),[(0,1.98),(0,2.3)]]      # seed over a tree
G_FLA=[[(0,1.25),(0,-1.2)],U(.95,1.0,.25),U(1.2,.15,-.65),[(0,1.25),(.32,1.62),(0,1.99),(-.32,1.62),(0,1.25)],[(-.5,-1.55),(0,-1.2),(.5,-1.55)]]
G_SM1=[[(-.5,.5),(0,-.1),(.5,.5)],[(0,-.1),(0,-.7)],[(-.25,.75),(.25,.75)]]
G_SM2=[[(0,.6),(.45,0),(0,-.6),(-.45,0),(0,.6)]]
G_HEAD=[[(0,.62),(.30,.20),(0,-.20),(-.30,.20),(0,.62)],[(0,-.20),(0,-.85)],[(-.52,.05),(-.32,-.38),(0,-.6)],[(.52,.05),(.32,-.38),(0,-.6)]]
runes=[]
def put(k,VF,lines,w,o,ux,uy,scale=1.):
    g=glyph([[(x*scale,y*scale) for x,y in l] for l in lines],w); runes.append((g,A(*o),nz(A(*ux)),A(*uy)))
    for sg in (1,-1):
        M=A(sg,1,1)
        if sg<0 and abs(o[0])<1e-6: continue
        ux2=A(*ux)*M*(1 if sg>0 else 1); lines2=g
        if sg<0:                              # mirrored placement
            from shapely.affinity import scale as sc; lines2=sc(g,-1,1,origin=(0,0)); ux2=-ux2
        b.add(k,decal(*VF,lines2,A(*o)*M,ux2,A(*uy)*M,.055),0)
BV=(bV,bF); side=lambda x,y,z:(x,y,z)
put('Runes',BV,G_SHO,.23,(4.0,2.4,8.7),(0,1,0),(-.3,0,1),.95)
put('Runes',BV,G_FLA,.22,(3.5,-1.5,7.35),(0,1,0),(-.1,0,1),.95)
put('Runes',BV,G_SM2,.17,(3.4,-3.1,7.6),(0,1,0),(-.2,0,1),.7)
put('Runes',BV,G_SHO,.22,(3.4,-5.0,8.7),(0,1,0),(-.4,0,1),.62)
put('HeadRunes',(hV,hF),G_HEAD,.13*HS,q(0,-3.0,3.4),(-1,0,0),(0,-.75,.66),1.05*HS)
# --- paint -----------------------------------------------------------------------------------------------------------------
from shapely import distance as sd, points as spts
ramps={FUR:R('3e2821 6d4934 a0714c'),BELLY:R('33221f 57392d 7f573f'),DARKF:R('38241f 624030 93674a'),MASK:R('7a583f b18a63 d9b88e'),CHEST:R('6b4632 9a6d4a c4966a'),PAW:R('2e1f1d 4b3129 6d4a3a'),CLAW:R('4a3f38 8a7b68 c9bca2'),NOSE:R('1d1518 342529 5b444a'),MOUTH:R('4c1f22 7d3a38 a5584f'),
 TOOTH:R('b7a88c e0d4b8 f6eed8'),INEAR:R('5d3f35 8d6650 b18a70'),MOSS:R('37431f 5a6a33 84934c'),LEAF:R('3d5528 66823c 9ab35c'),EYE:R('150d0c 150d0c 150d0c')}
TEAL=hexc('4fd6cf')
def colour(P,C,N,tag,part):
    n=len(P); out=np.empty((n,3,3)); flat=np.zeros(n); Q=P*.8+C*.2; ax,y,z=np.abs(Q[:,0]),Q[:,1],Q[:,2]; w=vnoise(Q,.8,2)*.5-.55+.7*saw(np.arctan2(Q[:,0]-np.sign(Q[:,0])*2.9,Q[:,1]-np.where(Q[:,1]>0,3.2,-5.2))*1.3)
    for k,r in ramps.items(): out[tag==k]=r
    body=part=='Body'; legs=np.char.startswith(part.astype(str),'Leg'); fur=(tag==FUR)|(tag==DARKF)
    out[body&fur&(z<5.4+(vnoise(Q,1.,2)-.5)*1.2)&(N[:,2]<.1)]=ramps[BELLY]
    out[body&fur&(y>5.9)&(ax<1.5)&(z<7.4)]=ramps[CHEST]
    out[body&fur&(N[:,2]>.35)&(z>9.3)]=R('4a3026 80583d b5865a')                                      # sun-bleached hump and back
    out[legs&fur&(z<2.6+w*1.6)]=ramps[PAW]; out[legs&fur&(z<1.25+w*.5)]=R('271b1a 40302c 5f4a40')
    # muzzle blends into the mask; bridge a little darker
    hq=(P-HO)/HS; hx,hy,hz=np.abs(hq[:,0]),hq[:,1],hq[:,2]; hd=part=='Head'
    out[hd&(tag==MASK)&(hx<.5)&(hz>1.3)]=R('6a4933 9c724f c79b70')
    out[hd&(tag==FUR)&(hy>-3.3)&(hy<-2.0)&(hz<1.7)]=R('6a4933 966b4a bd8f63')
    out[hd&(tag==FUR)&(hz>2.2)&(hy>-3.0)&(hx>.9)]=ramps[DARKF]
    no=hd&(tag==NOSE); hl=no&(((hx-.24)/.14)**2+((hz-.95)/.09)**2<1); out[hl]=R('0e090b 0e090b 0e090b')
    out[no&(hz>1.33)]=R('4a383e 6e5a60 93808a')
    lip=(hd&(tag==MASK)&(hz<.17)); out[lip]=R('2c1c1c 46302c 5e433a')
    e=tag==EYE; Qe=np.stack([hx,hy,hz],-1)-ec; u,v=Qe@er,Qe@eu; out[e]=R('1a100f 1a100f 1a100f'); flat[e]=1
    ir=e&(((u-.0)/.27)**2+((v-.0)/.21)**2<1); g=np.clip((v+.2)/.36,0,1)[:,None]; col=hexc('a8652c')*(1-g)+hexc('3a1c10')*g; out[ir]=col[ir][:,None]
    pu=e&(((u-.0)/.12)**2+((v-.02)/.14)**2<1); out[pu]=R('0d0707 0d0707 0d0707'); hi=e&(((u-.09)/.06)**2+((v-.09)/.055)**2<1); out[hi]=R('fff4e2 fff4e2 fff4e2')
    glow=np.zeros(n)                              # soft light of the runes on the fur
    for i,(g,o,ux,uy) in enumerate(runes):
        uy=nz(uy-ux*uy.dot(ux)); w0=np.cross(ux,uy); sel=(hd if i==len(runes)-1 else body); p=P*np.where(P[:,:1]<0,A(-1,1,1),1) if o[0]>0 else P; d=p-o; m=sel&(np.abs(d@w0)<2.2)&(np.linalg.norm(d,axis=1)<4)&((N*np.sign(P[:,:1]*1. if o[0]>0 else 1)*A(1,0,0)).sum(1)*np.sign(o[0])>-.3)
        if m.any(): glow[m]=np.maximum(glow[m],.55*np.exp(-(sd(spts(np.c_[d[m]@ux,d[m]@uy]),g)/.30)**1.4))
    return out,flat,(glow*fur*1.,TEAL*.62)
def boost(c,k,t): return .5 if t in (LEAF,CLAW,TOOTH) else 1.9 if k in('Head','Jaw') and c[1]>8 else (1.25 if k in('Head','Jaw') else 1.)
b.build(colour,boost,solid={'Glow':'5fd6cc'})
