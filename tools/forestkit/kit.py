"""Enchanted Forest kit. Everything except bark shares one atlas (KitAtlas + KitGlow emissive mask)."""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T, treelib
OUT='/tmp/bl/kit'; COLS=ROWS=8
CELL={}   # name -> (row,col0,n)
SHADES={ # leaf-type cells: 4 shades, inner shadow -> lit
 'broad':[('1d3428','2b4a33'),('28483a','3c6442'),('375c40','54804f'),('4a7248','7a9c5c')],
 'ancient':[('22371f','34502b'),('32502c','4a7038'),('466840','668c4a'),('5c7f46','93ab5e')],
 'willow':[('33482f','49633c'),('4a6540','66834f'),('658255','8aa468'),('8ba06a','c3cc92')],
 'moss':[('263a1f','38522a'),('344e28','4a6b34'),('46632f','65863f'),('5d7a38','8aa34d')],
 'under':[('1f3c30','2e5540'),('2b5240','40704f'),('3b6a4c','578c5a'),('548458','86ad68')],
 'ivy':[('21381f','30502a'),('2f4c29','436a35'),('42622f','5f8340'),('58793a','83a04c')]}
GRAD={ # painted gradients: bottom, top, glow(0..1)
 'pink':('b04a9c','f59ad8',.25),'violet':('6f48b8','b98cf2',.25),'white':('b9a6dc','f6ecff',.25),'lotus':('e0529f','ffc4e6',.8),
 'gold':('e09a35','ffe48a',.8),'stem':('2c4a2c','4d7340',0),'pad':('24503f','4a8a5c',0),'pad2':('1f4638','3c7550',0),
 'cap':('2f9fe0','a5f1ff',1),'capdark':('1f6fc0','58c4f5',.8),'gill':('5fd0ff','d5fbff',1),'mstem':('4aa8dc','b9f0ff',.65),
 'rockd':('4a4558','625c72',0),'rock':('5f5970','7f7892',0),'rockl':('7d7690','a49cb4',0),'soil':('4a3a30','6b5444',0),
 'water':('4aa6f0','d2f4ff',.55),'foam':('a8e0ff','ffffff',.7),'fur':('ffffff','ffffff',0)}
def layout():
    r=c=0
    for k in SHADES: CELL[k]=(r,c,4); c+=4; r,c=(r+1,0) if c>=8 else (r,c)
    for k in GRAD: CELL[k]=(r,c,1); c+=1; r,c=(r+1,0) if c>=8 else (r,c)
layout()
def atlas_files():
    from PIL import Image
    S=128; im=Image.new('RGB',(1024,1024),(60,80,55)); gl=Image.new('L',(1024,1024),0)
    names=list(SHADES); tmp=OUT+'/_l.png'
    leaf_atlas(tmp,[SHADES[k] for k in names],cell=256); L=Image.open(tmp)
    for i,k in enumerate(names):
        r,c,_=CELL[k]
        for j in range(4): im.paste(L.crop((j*256,i*256,j*256+256,i*256+256)).resize((S,S),Image.LANCZOS),((c+j)*S,r*S))
    y,x=np.mgrid[0:S,0:S]/S; rng=np.random.default_rng(3)
    for k,(a,b,g) in GRAD.items():
        r,c,_=CELL[k]; a,b=hexc(a)*255,hexc(b)*255; t=np.clip((1-y)+.06*np.sin(x*20+y*5),0,1)[...,None]
        px=a+(b-a)*t
        if k.startswith('rock'):
            n=Image.fromarray((rng.random((9,9))*255).astype('uint8')).resize((S,S),Image.BICUBIC); px=px*(.90+.2*np.array(n)[...,None]/255)
        im.paste(Image.fromarray(np.clip(px,0,255).astype('uint8')),(c*S,r*S)); gl.paste(Image.fromarray((np.full((S,S),g*255)*(.55+.45*t[...,0])).astype('uint8')),(c*S,r*S))
    # willow tips catch a little light
    im.save(OUT+'/KitAtlas.png'); gl.save(OUT+'/KitGlow.png')

class Kit(Leaves):
    def __init__(s,seed=1): super().__init__(ROWS,seed); s.kind='broad'; s.flat=[]
    def uv(s,x,y,row,col):
        r,c,n=CELL[row] if isinstance(row,str) else CELL[s.kind]
        return ((c+min(col,n-1)+.5+np.clip(x,-.56,.56)*.8)/COLS, 1-(r+1-(.08+np.clip(y,0,1)*.84))/ROWS)
    def poly(s,V,F,cell,col=0,uvs=None,normals=None,flat=True):
        """add faces; flat = unshared verts with face normals. uvs per vertex (x -.5...5, y 0..1)"""
        V=[np.array(v,float) for v in V]; lo=min(v[2] for v in V); hi=max(v[2] for v in V)+1e-6
        for f in F:
            n=np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]]); n/=np.linalg.norm(n)+1e-9; b=len(s.V)
            for k in f:
                s.V.append(V[k]); u=uvs[k] if uvs else (0,(V[k][2]-lo)/(hi-lo)); s.UV.append(s.uv(u[0],u[1],cell,col)); s.N.append(normals[k] if normals else n)
            s.F.append(tuple(range(b,b+len(f))))
    def slim(s,p,t,n,size,cell,col,nrm,w=.28):
        """two triangle willow leaf"""
        t=t/np.linalg.norm(t); b=np.cross(t,n); b/=np.linalg.norm(b)+1e-9; i=len(s.V)
        for x,y in ((0,0),(w,.42),(0,1),(-w,.42)): s.V.append(p+size*(x*b+y*t)); s.UV.append(s.uv(x,y,cell,col)); s.N.append(nrm)
        s.F+=[(i,i+1,i+2),(i,i+2,i+3)]
    def strand(s,p,length,out,cell='willow',size=1.5,sway=.8,step=1.0,tone=0):
        rng=s.rng; p=np.array(p,float); a=rng.random()*6.28; n=max(3,int(length/step)); ph=rng.random()*6
        side=np.array([-out[1],out[0],0.])
        for i in range(n):
            t=i/n; q=p+np.array([0,0,-i*step])+out*sway*math.sin(t*2.2)+side*.35*math.sin(ph+t*5)
            col=int(np.clip(1+tone+t*2.4+rng.normal(0,.4),0,3)); d=side if i%2 else -side
            s.slim(q,d*.75+np.array([0,0,-1.])+out*rng.normal(0,.4),out+rng.normal(0,.25,3),size*(1-.35*t)*rng.uniform(.9,1.2),cell,col,out*.7+np.array([0,0,.5]))
    def flower(s,p,h,size,cell,lean=None):
        rng=s.rng; p=np.array(p,float); a=rng.random()*6.28; up=np.array([rng.normal(0,.22),rng.normal(0,.22),1.]); up/=np.linalg.norm(up); top=p+up*h
        s.slim(p-np.array([0,0,.2]),up,np.array([math.cos(a),math.sin(a),0]),h+.2,'stem',0,np.array([0,0,1.]),w=.05/max(h,.3)*1.2)
        face=up+np.array([math.cos(a),math.sin(a),0])*.55; face/=np.linalg.norm(face); x=np.cross(face,[0,0,1.]); x/=np.linalg.norm(x); y=np.cross(face,x)
        for k in range(5):
            b=k*2*math.pi/5; d=x*math.cos(b)+y*math.sin(b); e=np.cross(face,d); q=top+d*size*.10
            s.poly([q,q+d*size*.62+e*size*.32+face*size*.16,q+d*size*1.0+face*size*.10,q+d*size*.62-e*size*.32+face*size*.16],[(0,3,2),(0,2,1)],cell,0,uvs=[(0,0),(.4,.6),(0,1),(-.4,.6)],normals=[face*.6+np.array([0,0,.5])]*4)
        c=top+face*size*.12; r=size*.2; ring=[c+(x*math.cos(b)+y*math.sin(b))*r for b in np.linspace(0,2*math.pi,5,endpoint=False)]
        s.poly(ring+[c+face*r*.8],[(i,(i+1)%5,5) for i in range(5)],'gold',0,normals=[face]*6)
    def blade(s,p,out,h,w,cell,col,curl=.8):
        """arching grass-like leaf, 4 tris"""
        p=np.array(p,float); side=np.array([-out[1],out[0],0.]); pts=[]
        for t,ww in ((0,.5),(.5,1),(1,0)): pts.append((p+out*h*curl*t*t+np.array([0,0,h*(t*1.5-.62*t*t)]),w*ww))
        V=[pts[0][0]-side*pts[0][1],pts[0][0]+side*pts[0][1],pts[1][0]-side*pts[1][1],pts[1][0]+side*pts[1][1],pts[2][0]]
        s.poly(V,[(0,1,3),(0,3,2),(2,3,4)],cell,col,uvs=[(-.2,0),(.2,0),(-.4,.5),(.4,.5),(0,1)],normals=[out*.3+np.array([0,0,1.])]*5)
    def mushroom(s,p,h,r,lean=0,tall=.42):
        rng=s.rng; p=np.array(p,float); a=rng.random()*6.28; L=np.array([math.cos(a),math.sin(a),0])*lean*h; N=8 if r>1 else 6
        def ring(c,rad,z,o=0): return [np.array([c[0]+math.cos(o+2*math.pi*k/N)*rad,c[1]+math.sin(o+2*math.pi*k/N)*rad,c[2]+z]) for k in range(N)]
        top=p+L+np.array([0,0,h]); a0=ring(p,r*.20,-.3); a1=ring(p+L*.4,r*.12,h*.45); a2=ring(top,r*.17,0)
        q=lambda i:[(i*N+k,i*N+(k+1)%N,(i+1)*N+(k+1)%N,(i+1)*N+k) for k in range(N)]
        s.poly(a0+a1+a2,q(0)+q(1),'mstem')
        c0=ring(top,r,-r*.16); c1=ring(top,r*.80,r*tall*.42,.0); c2=ring(top,r*.40,r*tall*.84,.0); tip=top+np.array([0,0,r*tall])
        s.poly(c0+c1+c2+[tip],q(0)+q(1)+[(2*N+k,2*N+(k+1)%N,3*N) for k in range(N)],'cap')
        s.poly(c0+a2,[(k,N+k,N+(k+1)%N,(k+1)%N) for k in range(N)],'gill',0,uvs=[(0,.2)]*N+[(0,1)]*N)
    def rock(s,c,rad,seed,moss=.0,sub=2,cell=None):
        import bmesh
        bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); c=np.array(c,float); rad=np.array(rad,float); V=[]
        for v in bm.verts:
            q=np.array(v.co); k=1+.30*mnoise.noise(Vector(q*1.1+seed))+.13*mnoise.noise(Vector(q*2.6-seed)); q=q*k; q=np.clip(q,-.92,.86); V.append(c+q*rad)
        tops=[]
        for f in bm.faces:
            idx=[v.index for v in f.verts]; A,B,C=[V[i] for i in idx]; n=np.cross(B-A,C-A); n/=np.linalg.norm(n)+1e-9; m=(A+B+C)/3
            if m[2]<c[2]-rad[2]*.6: continue
            nz=n[2]+.18*mnoise.noise(Vector(m*.35))
            if moss and nz>1-moss: tops.append((m,n)); s.poly([A,B,C],[(0,1,2)],'moss',1 if nz<.82 else 2,uvs=[(.3,.45),(.4,.7),(.2,.7)],normals=[n*.4+np.array([0,0,.6])]*3)
            else: s.poly([A,B,C],[(0,1,2)],'rockl' if n[2]>.55 else 'rock' if n[2]>.0 else 'rockd',0,uvs=[(-.4,.2),(.4,.3),(0,.9)])
        bm.free(); return tops
    def moss_fringe(s,c,rad,count,size,z=.35,cell='moss',spread=1.0,seed=0):
        """leafy moss draped over the crown of a boulder / mound"""
        rng=s.rng; c=np.array(c,float); rad=np.array(rad,float)
        for i in range(count):
            zz=1-(i+.5)/count*(1-z); a=i*2.39996+rng.normal(0,.2); r=math.sqrt(max(0,1-zz*zz)); q=np.array([r*math.cos(a),r*math.sin(a),zz])
            k=1+.30*mnoise.noise(Vector(q*1.1+seed))+.13*mnoise.noise(Vector(q*2.6-seed)); qq=np.clip(q*k,-.92,.86)
            n=q/rad; n/=np.linalg.norm(n); o=np.array([math.cos(a),math.sin(a),0.]); t=o*.8+np.array([0,0,-.9])*r; t-=n*t.dot(n)*.9; t+=rng.normal(0,.2,3)
            s.leaf(c+qq*rad*1.02-t*.2*size,t,n+rng.normal(0,.1,3),size*rng.uniform(.8,1.25),cell,int(np.clip(1.3+zz*1.6+rng.normal(0,.5),0,3)),n*.5+np.array([0,0,.6]),droop=.3,fold=.12)
    def fern(s,p,h,n,cell='under'):
        rng=s.rng; p=np.array(p,float)
        for i in range(n):
            a=i*2*math.pi/n+rng.normal(0,.2); o=np.array([math.cos(a),math.sin(a),0]); L=h*rng.uniform(.8,1.2); side=np.array([-o[1],o[0],0.])
            for k in range(1,7):
                t=k/6.5; q=p+o*L*t*.95+np.array([0,0,L*(2.1*t-1.5*t*t)]); sz=L*.42*(1.15-t)
                for sg in (1,-1): s.slim(q,side*sg+o*.55+np.array([0,0,-.18]),np.array([0,0,1.])+o*.2,sz,cell,int(np.clip(1+t*2+rng.normal(0,.4),0,3)),np.array([0,0,1.])+o*.3,w=.26)
    def build(s,name,img):
        o=super().build(name,img); return o
def limbs(rng,S,base,ends):
    for (p,r0,e,r1,lift) in ends: S.append(spline([list(np.array(p)-(np.array(e)-np.array(p))*.06)+[r0]]+limb(p,r0,e,r1,rng,lift=lift,n=4,wob=.8)))
from trees import limb,root,polar
def thick(rng,axis,h,r0,r1,nroots,reach,flare=1.0,nstr=7,turn=.35):
    """massive single trunk: fat core, shallow winding ribs that run out into roots"""
    S=[spline([[*axis(t),t*h,lerp(r0*.96,r1,t**.8)*(1+.42*math.exp(-t*8))] for t in np.linspace(0,1,14)]+[])]; S[0][0,2]=-1
    for i in range(nstr+nroots):
        a0=2*math.pi*i/(nstr+nroots)+rng.normal(0,.10); big=i%2==0; rr=r0*(.42 if big else .30)*rng.uniform(.9,1.1)
        pts=root(rng,a0,r0*1.18,r0*1.0*flare,reach*(rng.uniform(.85,1.2) if big else rng.uniform(.5,.8)),rr,below=-1.0,bend=.45)
        for t in np.linspace(r0*flare/h+.10,1,5):
            a=a0+turn*2*math.pi*t; ax=axis(t); w=lerp(r0*.86,r1*.72,t**.8)*(1+.36*math.exp(-t*8)); pts.append([ax[0]+w*math.cos(a),ax[1]+w*math.sin(a),t*h,rr*lerp(1,.62,t)])
        S.append(spline(pts))
    return S
def willow_crown(k,c,rad,nstr,length,leafn,sz=2.6,tone=0):
    """dome of small leaves with long hanging strands round the rim"""
    c=np.array(c,float); rad=np.array(rad,float); rng=k.rng; k.kind='willow'; k.core(c,rad*1.12,'willow')
    for i in range(int(leafn*1.0)):                      # crown: overlapping slim leaves flowing down the dome
        u=(i+.5)/(leafn*1.0); th=math.acos(1-u*.92); a=i*2.39996+rng.normal(0,.1)
        for j in range(3):
            t2=th+j*.11; aa=a+rng.normal(0,.05); q=np.array([math.sin(t2)*math.cos(aa),math.sin(t2)*math.sin(aa),math.cos(t2)]); n=q/rad; n/=np.linalg.norm(n)
            t=np.array([math.cos(t2)*math.cos(aa),math.cos(t2)*math.sin(aa),-math.sin(t2)])*rad+rng.normal(0,1.6,3)
            k.slim(c+q*rad*(1+.03*j)+n*.15,t,n+rng.normal(0,.2,3),sz*rng.uniform(.95,1.4),'willow',int(np.clip(2.6-u*1.7+rng.normal(0,.5)+tone*2,0,3)),n*.6+np.array([0,0,.5]),w=.30)
    for i in range(nstr):
        a=i*2.39996+rng.normal(0,.15); r=math.sqrt(rng.uniform(.35,1.0)); o=np.array([math.cos(a),math.sin(a),0.])
        z=-rad[2]*.10*(1 if r<.8 else -.6); k.strand(c+o*rad*r*1.0+np.array([0,0,z]),length*rng.uniform(.5,1.1),o,size=1.8,step=1.15,tone=tone*2)
def Ancient(img):
    rng=np.random.default_rng(5); ax=lambda t:(-9*t**1.6+3*math.sin(t*5)*t,2*math.sin(t*3))
    S=thick(rng,ax,44,8.2,4.8,9,27,1.25); top=np.array([*ax(1),43.])
    E=[(top+[0,0,-3],3.0,[-30,6,62],.8,4),(top+[0,0,-2],3.2,[6,16,70],.8,3),(top+[0,0,-3],3.0,[-6,-24,64],.8,4),(top+[0,0,-1],2.8,[-14,2,80],.7,0),([ax(.62)[0]+3,0,27],3.2,[34,-6,50],.8,-3),([ax(.8)[0],3,35],2.4,[14,26,56],.6,2)]
    limbs(rng,S,None,E)
    tr=build_trunk('AncientTree_Trunk',S,5200,voxel=.30,outdir=OUT,moss=.8); k=Kit(3); k.kind='ancient'
    for (_,_,e,_,_),r in zip(E,(17,17,17,18,15.5,14)): k.clump(np.array(e)+[0,0,1.5],(r,r,9.5),82,6.8,'ancient',.02)
    k.clump((-12,0,84),(18,18,10),70,6.8,'ancient',.1)
    for i in range(46):
        e=E[i%6][2]; a=k.rng.random()*6.28; o=np.array([math.cos(a),math.sin(a),0]); k.strand(np.array(e)+o*k.rng.uniform(9,14.5),k.rng.uniform(9,24),o,size=2.2,step=1.6,tone=-.4)
    return tr,k.build('AncientTree_Leaves',img)
def WillowA(img):
    rng=np.random.default_rng(8); ax=lambda t:(8*math.sin(t*1.7)*t,1.5*math.sin(t*4))
    S=thick(rng,ax,24,3.9,2.3,7,15,1.2); top=np.array([*ax(1),23.]); E=[(top,1.6,[-7,2,37],.5,2),(top,1.6,[20,6,36],.5,3),(top,1.5,[8,-12,38],.5,2),(top,1.5,[8,12,40],.5,2)]; limbs(rng,S,None,E)
    tr=build_trunk('WillowA_Trunk',S,2600,voxel=.2,outdir=OUT); k=Kit(4)
    willow_crown(k,(7,1,41),(17,16,9),120,27,120,3.0)
    for e in ((-9,3,35),(22,5,34),(8,-13,35)): willow_crown(k,e,(8,8,4.5),34,20,40,2.8,-.05)
    return tr,k.build('WillowA_Leaves',img)
def WillowB(img):
    rng=np.random.default_rng(18); ax=lambda t:(-17*t**1.3,3*math.sin(t*3))
    S=thick(rng,ax,25,3.7,2.0,7,14,1.2); top=np.array([*ax(1),24.]); E=[(top,1.5,[-32,2,33],.4,3),(top,1.5,[-8,9,37],.4,2),(top,1.4,[-14,-11,36],.4,2),([ax(.55)[0],0,14],1.5,[9,2,25],.4,2)]; limbs(rng,S,None,E)
    tr=build_trunk('WillowB_Trunk',S,2600,voxel=.2,outdir=OUT); k=Kit(6)
    willow_crown(k,(-17,0,38),(16,14,8),105,27,105,3.0)
    for e,r in (((-32,2,32),9),((-7,9,35),8),((10,2,26),7)): willow_crown(k,e,(r,r,4.5),32,17,38,2.8,-.05)
    return tr,k.build('WillowB_Leaves',img)
def broad(name,seed,h,r0,tiers,tris):
    def f(img):
        rng=np.random.default_rng(seed); ax=lambda t:(2.5*math.sin(t*3+seed),2*math.sin(t*2.3+seed)-2*math.sin(seed)*0)
        S=thick(rng,ax,h*.72,r0,r0*.52,6,r0*3.0,1.1); ends=[]
        for (z,off,rt,cnt) in tiers:
            for j in range(cnt):
                a=j*2*math.pi/cnt+z*.13; e=[ax(1)[0]+off*math.cos(a),ax(1)[1]+off*math.sin(a),z]; zz=min(h*.70,z-5-off*.45); ends.append((np.array([*ax(zz/(h*.72)),zz]),r0*.40,e,.4,1.5,rt))
        limbs(rng,S,None,[e[:5] for e in ends]); tr=build_trunk(name+'_Trunk',S,tris,voxel=.26,outdir=OUT); k=Kit(seed)
        for (_,_,e,_,_,rt) in ends: k.clump(np.array(e)+[0,0,1],(rt,rt,rt*.40),int(30+rt*2.3),4.9,'broad',.10*(e[2]/h-.75),skirt=.45)
        return tr,k.build(name+'_Leaves',img)
    return f
def arch(name,seed,span,hh,r,tris):
    def f(img):
        rng=np.random.default_rng(seed); S=[]
        P=[[-span*.5-6,0,-2,r*1.25],[-span*.46,1,hh*.35,r*1.12],[-span*.28,1.5,hh*.86,r],[0,0,hh*1.0,r*.92],[span*.28,-1.5,hh*.82,r*.86],[span*.47,-1,hh*.32,r*.9],[span*.5+5,0,-2,r]]
        S.append(spline(P)); 
        for i in range(6):
            a=i*1.05; S.append(spline([[p[0],p[1]+p[3]*.72*math.cos(a+j*.5),p[2]+p[3]*.72*math.sin(a+j*.5),p[3]*.42] for j,p in enumerate(P)]))
        for sg in (-1,1):
            for i in range(6):
                a=rng.uniform(-1.3,1.3)+(math.pi if sg<0 else 0); b=np.array([sg*span*.48,0,0])
                S.append(spline([[*(b[:2]+np.array([math.cos(a),math.sin(a)])*d),z,q] for d,z,q in ((r*rng.uniform(3,4.6),-1,.35),(r*2.1,.9,r*.24),(r*1.2,3,r*.34),(r*.3,hh*.42,r*.36))]))
        tr=build_trunk(name+'_Trunk',S,tris,voxel=.22,outdir=OUT,moss=1.25); k=Kit(seed); s=spline(P)
        for q in s[int(len(s)*.12):int(len(s)*.88)]:
            for _ in range(9):
                a=k.rng.normal(0,.62); d=np.array([k.rng.normal(0,.5),math.sin(a)*q[3]*1.22,math.cos(a)*q[3]*1.22]); n=d/np.linalg.norm(d); t=np.array([k.rng.normal(0,.6),math.sin(a)*1.0+k.rng.normal(0,.4),-.25-abs(math.sin(a))])
                k.leaf(q[:3]+d,t,n,3.0*k.rng.uniform(.75,1.3),'ivy',int(np.clip(2.0+math.cos(a)-abs(a)*.8+k.rng.normal(0,.4),0,3)),n*.6+np.array([0,0,.5]))
        for _ in range(26):
            q=s[k.rng.integers(int(len(s)*.2),int(len(s)*.8))]; o=np.array([0,k.rng.choice([-1.,1.]),0]); k.strand(q[:3]+o*q[3]*k.rng.uniform(.6,1.1),k.rng.uniform(3,hh*.5),o,'ivy',size=1.5,step=1.1)
        for _ in range(16):
            q=s[k.rng.integers(int(len(s)*.2),int(len(s)*.8))]; k.flower(q[:3]+np.array([0,k.rng.normal(0,1),q[3]*1.15]),1.0,1.1,k.rng.choice(['pink','violet','white']))
        return tr,k.build(name+'_Leaves',img)
    return f
def props(fn):
    def f(img): k=Kit(fn[1]); fn[0](k); return (k.build(fn[2],img),)
    return f
def P_mush(k): [k.mushroom(p,h,r,.06) for p,h,r in (((0,0,0),3.4,1.9),((2.1,.8,0),1.9,1.1),((-1.7,1.2,0),1.4,.8),((.9,-1.6,0),1.0,.55))]
def P_mushs(k): [k.mushroom(p,h,r,.1) for p,h,r in (((0,0,0),1.3,.75),((1.0,.3,0),.8,.45),((-.5,.9,0),.6,.35))]
def P_mushg(k): k.mushroom((0,0,0),17,9,.06,.46); k.mushroom((8,3,0),9,4.6,.08); k.mushroom((-6,5,0),6,3.0,.1)
def flowers(cells):
    def g(k):
        for i in range(8):
            a=i*2.4; r=.5+i*.32; k.flower((r*math.cos(a),r*math.sin(a),0),k.rng.uniform(1.4,2.9),k.rng.uniform(.85,1.35),cells[i%len(cells)])
        for i in range(12):
            a=i*2.1; r=k.rng.uniform(.2,2.2); k.blade((r*math.cos(a),r*math.sin(a),-.1),np.array([math.cos(a),math.sin(a),0]),k.rng.uniform(1,1.7),.22,'under',k.rng.integers(0,3))
    return g
def P_lotus(k):
    for n,r,h,t in ((9,1.7,.25,.35),(8,1.25,.7,.75),(5,.7,.9,1.4)):
        for i in range(n):
            a=i*2*math.pi/n+r; o=np.array([math.cos(a),math.sin(a),0]); e=np.array([-o[1],o[0],0]); b=o*.2+np.array([0,0,.25]); tip=o*r+np.array([0,0,.25+h*1.1]); m=(b+tip)/2+o*.18-np.array([0,0,.1])
            k.poly([b,m+e*.42+[0,0,.12],tip,m-e*.42+[0,0,.12],m],[(0,4,1),(1,4,2),(2,4,3),(3,4,0)],'lotus',0,uvs=[(0,0),(.4,.5),(0,1),(-.4,.5),(0,.5)],normals=[o*.4+np.array([0,0,.8])]*5)
    k.poly([[.3*math.cos(b),.3*math.sin(b),.45] for b in np.linspace(0,5.03,5)]+[[0,0,.8]],[(i,(i+1)%5,5) for i in range(5)],'gold')
    pad(k,(0,0,.08),3.0,'pad')
def pad(k,c,r,cell,a0=.3):
    c=np.array(c,float); n=11; V=[c]+[c+np.array([r*(1+.05*math.sin(i*3))*math.cos(a),r*math.sin(a),.07+.05*math.sin(i*2.)]) for i,a in enumerate(np.linspace(a0,a0+5.75,n))]
    k.poly(V,[(0,i,i+1) for i in range(1,n)],cell,0,uvs=[(0,0)]+[((i%2-.5)*.8,1) for i in range(n)],normals=[np.array([0,0,1.])]*(n+1))
def P_pads(k): [pad(k,p,r,c,a) for p,r,c,a in (((0,0,.1),2.4,'pad',.4),((3.6,1.4,.06),1.6,'pad2',2),((-1.2,3.4,.08),1.9,'pad2',4),((1.8,-3.2,.05),1.2,'pad',5))]
def P_fern(k): k.fern((0,0,0),3.8,9)
def P_bush(k):
    k.kind='under'
    for c,r in (((0,0,1.2),2.6),((2.2,.7,.8),1.8),((-1.4,1.7,.7),1.9)): k.clump(c,(r,r,r*.8),20,r*.72,'under',.03,skirt=.3)
def P_grass(k):
    for i in range(24):
        a=i*2.4; r=k.rng.uniform(0,2.2); k.blade((r*math.cos(a),r*math.sin(a),-.1),np.array([math.cos(a),math.sin(a),0]),k.rng.uniform(1.4,3.1),.42,'under',k.rng.integers(0,4),.55)
def mossrock(rad,seed,n,ls):
    def g(k): k.rock((0,0,rad[2]*.25),rad,seed,.50); k.moss_fringe((0,0,rad[2]*.25),rad,n,ls,.42,seed=seed)
    return g
def P_mound(k): k.rock((0,0,-.6),(9,7.5,3.6),21,.95); k.moss_fringe((0,0,-.6),(9,7.5,3.6),64,2.5,.12,seed=21)
def P_cliff(k):
    for c,r,s in (((0,0,5),(11,8,9),31),((9,3,3),(8,7,6),32),((-9,2,4),(8,7,7),33)): k.rock(c,r,s,.42); k.moss_fringe(c,r,44,2.9,.45,seed=s)
def P_fall(k):
    """curved water sheet 12 wide 20 high (origin at foot centre); scale to fit"""
    W=9; n=9; m=9; rng=k.rng; V=[]
    for j in range(m):
        t=j/(m-1); z=20*(1-t**1.25); y=-4.2*(1-math.exp(-3.2*t))+4.2*.0
        for i in range(n): x=(i/(n-1)-.5)*12*(1+.12*t); V.append([x,y-.45*(i%2)*(.5+t)-.2*math.sin(i*1.9+j),z])
    F=[(j*n+i,(j+1)*n+i,(j+1)*n+i+1,j*n+i+1) for j in range(m-1) for i in range(n-1)]
    for q in F: k.poly(V,[q],'foam' if (q[0]%n) in (0,7) and rng.random()<.6 or q[0]//n in (0,7) else 'water',0,uvs=[((a%n)/(n-1)-.5,1-(a//n)/(m-1)) for a in range(len(V))])
def P_fairy(k):
    b=np.array([0,0,0.]); k.rock((0,0,.55),(.13,.13,.13),3,sub=1); 
    k.poly([[.1,0,.42],[-.05,.09,.42],[-.05,-.09,.42],[.2,0,-.2],[-.1,.17,-.2],[-.1,-.17,-.2]],[(0,1,4,3),(1,2,5,4),(2,0,3,5)],'lotus')
    for sg in (1,-1):
        for z,l in ((.45,.75),(.05,.5)): k.poly([[-.05,sg*.05,.25],[-.12,sg*l*.6,z+.35],[-.2,sg*l,z+.1],[-.12,sg*l*.55,z-.2]],[(0,1,2),(0,2,3)],'gill',0,uvs=[(0,0),(.3,.6),(0,1),(-.3,.6)])
BUILD={'AncientTree':Ancient,'WillowA':WillowA,'WillowB':WillowB,
 'BroadA':broad('BroadA',2,58,5.4,[(41,14,11.5,3),(50,6,17,1),(59,1,14,1)],2400),'BroadB':broad('BroadB',7,74,6.0,[(46,15,11,3),(57,9,14,2),(68,4,15,1),(76,0,11,1)],2600),
 'RootArchA':arch('RootArchA',12,50,22,5.0,3400),'RootArchB':arch('RootArchB',15,34,15,3.6,2800),
 'Mushrooms':props((P_mush,1,'Mushrooms')),'MushroomsSmall':props((P_mushs,2,'MushroomsSmall')),'MushroomGiant':props((P_mushg,3,'MushroomGiant')),
 'FlowersPink':props((flowers(['pink','pink','violet']),4,'FlowersPink')),'FlowersViolet':props((flowers(['violet','violet','white']),5,'FlowersViolet')),
 'Lotus':props((P_lotus,6,'Lotus')),'LilyPads':props((P_pads,7,'LilyPads')),'Fern':props((P_fern,8,'Fern')),'Bush':props((P_bush,9,'Bush')),'GrassTuft':props((P_grass,10,'GrassTuft')),
 'MossRockA':props((mossrock((6,5,4),4,50,2.1),11,'MossRockA')),'MossRockB':props((mossrock((3.4,4,2.6),9,36,1.5),12,'MossRockB')),'MossMound':props((P_mound,13,'MossMound')),
 'MossCliff':props((P_cliff,14,'MossCliff')),'WaterSheet':props((P_fall,15,'WaterSheet')),'Fairy':props((P_fairy,16,'Fairy'))}
def run(n):
    T.fresh(); im=bpy.data.images.load(OUT+'/KitAtlas.png'); im.pack(); objs=BUILD[n](im)
    for o in objs: o.data.calc_loop_triangles(); print('TRIS',o.name,len(o.data.loop_triangles),[round(x,1) for x in o.dimensions],flush=True)
    T.OUT=OUT; T.export(n,objs); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{n}.blend')
if __name__=='__main__':
    if sys.argv[1]=='atlas': atlas_files()
    else: [run(n) for n in sys.argv[1:]]
