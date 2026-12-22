"""Old-growth and folklore species: grand willow, oak, ash, hawthorn, rowan, yew, ancient cedar, hazel. Extends KitAtlas (free rows 5-7)."""
from kit import *
import treelib
NEW={'oak':(5,4,[('26351c','3b4d26'),('3d5228','586f33'),('5b7236','7e9444'),('7c8f48','b0b866')]),
 'ash':(6,0,[('22402a','2f5636'),('35603a','4c7d47'),('4f8049','74a35a'),('74a258','abcb7c')]),
 'yew':(6,4,[('1a2e22','274332'),('2a4a36','3c6247'),('3f6846','58865a'),('5f8a58','8db274')]),
 'cedar':(7,0,[('1f342c','2c463a'),('2f4c3f','43664f'),('46695a','61886b'),('64876c','93ae85')]),
 'hazel':(7,4,[('2f4420','43602b'),('46672e','638639'),('66883c','8eab4c'),('8daa50','c3d07a')])}
for n,(r,c,_) in NEW.items(): CELL[n]=(r,c,4)
CELL['berry']=(5,3,1)
def atlas():
    from PIL import Image
    im=Image.open(OUT+'/KitAtlas.png').convert('RGB'); tmp=OUT+'/_s.png'; leaf_atlas(tmp,[v[2] for v in NEW.values()],cell=256); L=Image.open(tmp); S=128
    for i,(r,c,_) in enumerate(NEW.values()):
        for j in range(4): im.paste(L.crop((j*256,i*256,j*256+256,i*256+256)).resize((S,S),Image.LANCZOS),((c+j)*S,r*S))
    y=np.linspace(1,0,S)[:,None,None]; b=hexc('8a1f1c')*255*(1-y)+hexc('e8583c')*255*y; im.paste(Image.fromarray(np.broadcast_to(b,(S,S,3)).astype('uint8')),(3*S,5*S)); im.save(OUT+'/KitAtlas2.png')
def bark(*c): treelib.BARK=c
U=np.array([0,0,1.])
def sph(rng,n,skirt=.35):
    for i in range(n):
        z=1-(i+.5)/n*(1+skirt); a=i*2.39996+rng.normal(0,.12); r=math.sqrt(max(0,1-z*z)); yield np.array([r*math.cos(a),r*math.sin(a),z])
def spray(k,p,d,L,cell,tone,pairs=4,w=.24,lf=.42,sag=.5,nrm=None):
    """feathered twig: paired leaflets along a drooping stem"""
    d=np.array(d,float); d/=np.linalg.norm(d); sd=np.cross(d,U); sd/=np.linalg.norm(sd)+1e-6; n=np.cross(sd,d); nr=n*.6+U*.5 if nrm is None else nrm
    for i in range(pairs):
        t=(i+.6)/pairs; q=p+d*L*t-U*sag*L*t*t*.6; c=int(np.clip(tone+t*.9+k.rng.normal(0,.35),0,3))
        for s in (1,-1): k.slim(q,sd*s+d*.65-U*.25*sag,n+k.rng.normal(0,.12,3),L*lf*(1.12-.45*abs(t-.4)),cell,c,nr,w=w)
    q=p+d*L-U*sag*L*.6; k.slim(q,d-U*sag,n,L*lf,cell,int(np.clip(tone+1,0,3)),nr,w=w)
def crown(k,c,rad,n,L,cell,droop=.5,skirt=.35,light=0,cover=1.,cw=.30,**kw):
    """leaf-covered dome with feathered twigs round the rim and underneath"""
    c=np.array(c,float); rad=np.array(rad,float); rng=k.rng; k.kind=cell; k.core(c,rad*.98,cell); m=int(n*1.7*cover)
    for i in range(m):                      # overlapping leaf blades flowing down over the dome
        u=(i+.5)/m; th=math.acos(1-u*1.02); a=i*2.39996+rng.normal(0,.12); q=np.array([math.sin(th)*math.cos(a),math.sin(th)*math.sin(a),math.cos(th)]); nm=q/rad; nm/=np.linalg.norm(nm)
        t=np.array([math.cos(th)*math.cos(a),math.cos(th)*math.sin(a),-math.sin(th)])*rad; t=t/np.linalg.norm(t)+rng.normal(0,.35,3); sz=L*rng.uniform(.75,1.05)
        for s in (-1,0,1): b=np.cross(nm,t); b/=np.linalg.norm(b)+1e-6; k.slim(c+q*rad*.80+nm*.12-t*sz*.25,t+b*s*.75,nm+b*s*.3+rng.normal(0,.12,3),sz*(1 if s==0 else .8),cell,int(np.clip(2.9-u*2.0+light+rng.normal(0,.5),0,3)),nm*.6+U*.5,w=cw)
    for i in range(n):                      # twigs
        u=(i+.5)/n; z=.35-(.35+skirt)*u; a=i*2.39996+rng.normal(0,.15); r=math.sqrt(max(0,1-z*z)); o=np.array([math.cos(a),math.sin(a),0.]); e=np.array([o[0]*r,o[1]*r,z if z>0 else z*.45])
        d=o*.85+U*(.25*max(z,0)-droop)+rng.normal(0,.2,3); spray(k,c+e*rad*.74,d,L*rng.uniform(.85,1.25),cell,1.2+1.2*max(z,-.6)+light,nrm=o*.6+U*.5,sag=droop,**kw)
def berries(k,p,r,n,cell='berry',s=.42):
    for i in range(n):
        q=np.array(p)+k.rng.normal(0,r,3); V=[q+np.array(v)*s for v in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))]; k.poly(V,[(0,2,4),(2,1,4),(1,3,4),(3,0,4),(2,0,5),(1,2,5),(3,1,5),(0,3,5)],cell)
def blossom(k,c,rad,n,size):
    c=np.array(c,float); rad=np.array(rad,float)
    for q in sph(k.rng,n,.15):
        nm=q/rad; nm/=np.linalg.norm(nm); p=c+q*rad*np.array([1.06,1.06,1.1]); x=np.cross(nm,[.3,.1,1.]); x/=np.linalg.norm(x); y=np.cross(nm,x); s=size*k.rng.uniform(.7,1.25); a0=k.rng.random()*2
        for j in range(5): b=a0+j*1.2566; d=x*math.cos(b)+y*math.sin(b); e=np.cross(nm,d); k.poly([p,p+d*s*.6-e*s*.34+nm*s*.18,p+d*s+nm*s*.12,p+d*s*.6+e*s*.34+nm*s*.18],[(0,1,2),(0,2,3)],'fur',0,normals=[nm*.7+U*.4]*4)
def fin(k,name,img): return k.build(name+'_Leaves',img)
def trunk(name,S,tris,vx,moss): return build_trunk(name+'_Trunk',S,tris,voxel=vx,outdir=OUT,moss=moss)
def WillowGrand(img):          # a full curtain that almost sweeps the ground
    bark('3a2c20','5f4a36','8c7152','bfa67c','9c7a50'); rng=np.random.default_rng(101); ax=lambda t:(5*math.sin(t*2.6)*t,-4*t*t)
    S=thick(rng,ax,34,6.2,3.6,9,21,1.2,turn=.5); top=np.array([*ax(1),33.]); E=[(top,2.3,[-20,4,54],.6,6),(top,2.3,[21,8,53],.6,6),(top,2.1,[5,-24,55],.6,6),(top,2.1,[-3,20,57],.6,6),(top,2.0,[2,-3,64],.6,2),([ax(.6)[0],-2,21],1.8,[-19,-15,38],.4,4)]; limbs(rng,S,None,E)
    tr=trunk('WillowGrand',S,4600,.28,1.); k=Kit(101); st=k.strand; k.strand=lambda p,l,o,**w: st(p,l,o,**{**w,'size':2.5,'step':1.55}); willow_crown(k,(2,-2,60),(25,24,12),86,42,105,5.0)
    for e,r,l in (((-21,4,54),12,40),((22,8,53),12,39),((5,-25,54),12,41),((-3,22,56),12,42),((-20,-16,38),8,26)): willow_crown(k,e,(r,r,6),19,l,32,4.4,-.04)
    return tr,fin(k,'WillowGrand',img)
def Oak(img):                  # squat, immense, limbs as long as the tree is tall
    bark('30261c','55432f','836a4a','b59a6e','8e6c43'); rng=np.random.default_rng(103); ax=lambda t:(1.5*math.sin(t*3),1.2*t)
    S=thick(rng,ax,22,6.4,4.6,9,17,1.25,nstr=8,turn=.12); t=np.array([*ax(.93),20.]); E=[]
    for i,(a,R,z) in enumerate(((.2,33,30),(1.2,25,41),(2.2,31,33),(3.3,35,27),(4.2,26,42),(5.2,31,32),(.0,6,49))): e=np.array([R*math.cos(a),R*math.sin(a),z]); E.append((t+e*np.array([.09,.09,0]),2.7 if R>8 else 2.4,e,.7,-2 if i in(0,3) else 3))
    limbs(rng,S,None,E); lo=[(E[0][2]*np.array([.6,.6,1])+[0,0,-4],1.1,E[0][2]+np.array([4,13,-5]),.35,1),(E[3][2]*np.array([.6,.6,1])+[0,0,-3],1.1,E[3][2]+np.array([-3,-13,-2]),.35,1)]
    tr=trunk('Oak',S,5200,.28,1.1); k=Kit(103); k.kind='oak'
    for (_,_,e,_,_),r in zip(E,(12.5,13,12.5,12.5,13,12.5,14)):
        k.clump(np.array(e)+[0,0,2.5],(r,r,r*.62),int(42+r*1.6),5.2,'oak',.04)
        for j in range(2): a=rng.random()*6.28; k.clump(np.array(e)+[r*.72*math.cos(a),r*.72*math.sin(a),4.5+3*j],(r*.55,r*.55,r*.42),24,4.4,'oak',.12)
    k.clump((0,0,49),(17,17,9),66,5.4,'oak',.14); return tr,fin(k,'Oak',img)
def Ash(img):                  # tall and airy, branches sweep up, feathered leaves
    bark('3b342a','63594a','948872','c6bb9f','8a7a5e'); rng=np.random.default_rng(107); ax=lambda t:(1.6*math.sin(t*2.4),1.2*math.sin(t*3.2))
    S=thick(rng,ax,46,3.0,1.7,7,10,1.15,nstr=6,turn=.08); E=[]
    for z,a,R,dz,r in ((25,.4,15,17,1.0),(30,2.5,16,17,1.0),(33,4.4,15,18,1.0),(38,1.4,13,19,1.0),(41,3.4,12,20,1.0),(44,5.4,12,18,1.0),(45.5,0,2,25,1.2)): b=np.array([*ax(z/46),z]); E.append((b,r,b+[R*math.cos(a),R*math.sin(a),dz],.28,-2.4))
    limbs(rng,S,None,E); tr=trunk('Ash',S,3000,.2,.8); k=Kit(107)
    for (_,_,e,_,_),r in zip(E,(9,9.5,9.5,10,10,10,12)): crown(k,e,(r,r,r*.60),int(10+r*1.3),r*.46,'ash',droop=.45,pairs=3,w=.24,lf=.50)
    return tr,fin(k,'Ash',img)
def Hawthorn(img):             # low, twisted, bent by wind, covered in white blossom
    bark('2e241d','503e30','7a604a','a98c69','7c5a40'); rng=np.random.default_rng(109); ax=axis_of([(0,0),(1.5,1),(3.8,.2),(4.5,-1),(7,0)]); S=thick(rng,ax,13,1.6,1.0,6,7,1.2,nstr=5,turn=1.1)
    S+=thick(rng,axis_of([(-1.2,.8),(-2.4,1.8),(-1.5,3),(-3,4)]),11,1.0,.6,3,4,1.1,nstr=3,turn=.9); t=np.array([*ax(1),12.6]); u=np.array([-3,4,10.6]); E=[(t,.8,[15,2,18],.18,1.5),(t,.8,[9,-7,19],.18,1.5),(t,.75,[4,3,21],.18,1),(u,.55,[-9,7,16],.15,1),(u,.55,[-3,9,18],.15,1),(np.array([*ax(.5),6.5]),.45,[-3,-6,12],.12,1)]; limbs(rng,S,None,E)
    tr=trunk('Hawthorn',S,2300,.13,1.2); k=Kit(109); k.kind='broad'
    for (_,_,e,_,_),r in zip(E,(5.6,5.6,6,4.6,4.8,3.4)): k.clump(np.array(e)+[0,0,.8],(r*1.1,r*1.1,r*.55),int(24+r*4),2.5,'broad',.06); blossom(k,np.array(e)+[0,0,.9],(r*1.1,r*1.1,r*.58),int(11+r*3.6),.95)
    return tr,fin(k,'Hawthorn',img)
def Rowan(img):                # slender stems, feathered leaves, red berries
    bark('3a332c','655a4e','978a78','c9bfa8','84705c'); rng=np.random.default_rng(113); S=[]; E=[]
    for i,(a,R,h,r) in enumerate(((.5,6,31,1.15),(2.5,6.5,26,.95),(4.4,7.5,21,.9))):
        d=np.array([math.cos(a),math.sin(a)]); S+=thick(rng,lambda t,d=d,R=R:(d[0]*(.9+R*t**1.5)+1.3*math.sin(t*4.5)*d[1],d[1]*(.9+R*t**1.5)-1.3*math.sin(t*4.5)*d[0]),h,r,r*.5,3,5,1.1,nstr=3,turn=.1); tip=np.array([d[0]*(.9+R)-1.27*d[1],d[1]*(.9+R)+1.27*d[0],h-.3])
        for j in range(3): b=a+(j-1)*1.3; tq=1-j*.07; ro=R*tq**1.5+.9; w_=1.3*math.sin(tq*4.5); E.append((np.array([d[0]*ro+w_*d[1],d[1]*ro-w_*d[0],h*tq-.3]),r*.42,tip+[6*math.cos(b),6*math.sin(b),5.5-j*1.2],.12,.6))
    limbs(rng,S,None,E); tr=trunk('Rowan',S,2300,.13,.6); k=Kit(113)
    for i,(_,_,e,_,_) in enumerate(E):
        r=5.6 if i%3==0 else 4.8; crown(k,e,(r,r,r*.62),14,2.7,'ash',droop=.5,light=-.35,pairs=3,w=.22,lf=.5)
        for j in range(3): a=rng.random()*6.28; berries(k,np.array(e)+[r*.8*math.cos(a),r*.8*math.sin(a),-r*.18],.42,6)
    return tr,fin(k,'Rowan',img)
def Yew(img):                  # many stems fused round a hollow you can walk into; dark needles
    bark('351d16','5e3527','8f5840','bd8562','a4573a'); rng=np.random.default_rng(127); S=[]; E=[]
    for i in range(11):
        a=.62+i*(2*math.pi-1.24)/10; r=rng.uniform(1.5,2.3); R=5.4*rng.uniform(.93,1.07); d=np.array([math.cos(a),math.sin(a)]); s=np.array([-d[1],d[0]]); h=rng.uniform(16,25); tw=rng.uniform(-3,3); lean=rng.uniform(4,12)
        P=root(rng,a,R+1.5,3.2,R+rng.uniform(6,12),r*.75,below=-1.,bend=.5)+[[*(d*R),6,r],[*(d*(R-1.6)+s*tw*.4),12,r*.92],[*(d*(R-2.2)+s*tw),h*.8,r*.8]]; S.append(spline(P)); b=np.array([*(d*(R-2.2)+s*tw),h*.8]); E.append((b,r*.72,[*(d*(R+lean+4)+s*tw*2),h+rng.uniform(2,7)],.25,1.5))
    for i in range(3): S.append(spline([[-3+i*2.5,-3+i*3,9,1.6],[-1+i,0,14,2.2],[0,1.5-i,20,1.7],[1-i,0,27,.8]]))
    limbs(rng,S,None,E); tr=trunk('Yew',S,4600,.24,1.2); k=Kit(127)
    for i,(_,_,e,_,_) in enumerate(E): r=rng.uniform(7.5,9.5); crown(k,np.array(e)+[0,0,.5],(r,r,r*.45),13,4.2,'yew',droop=.75,skirt=.25,pairs=4,w=.20,lf=.46,cw=.2,light=.1)
    for c,r in (((0,0,31),11),((-5,4,27),9),((4,-5,28),9)): crown(k,c,(r,r,r*.5),18,4.6,'yew',droop=.6,light=.25,pairs=4,w=.20,lf=.46,cw=.2)
    return tr,fin(k,'Yew',img)
def Cedar(img):                # Yakushima giant: gnarled column, broken crown, flat tiers of needles
    bark('33231c','5b4034','876453','b8957c','8d5a44'); rng=np.random.default_rng(131); ax=lambda t:(2.5*math.sin(t*3),2*math.sin(t*4))
    S=thick(rng,ax,72,8.8,2.0,12,18,1.3,nstr=9,turn=.22)
    for i in range(7): a=rng.random()*6.28; z=rng.uniform(5,26); b=np.array([*ax(z/72)]); w=8.6-z*.07; d=np.array([math.cos(a),math.sin(a)]); S.append(spline([[*(b+d*w*.8),z-3,1.2],[*(b+d*w*1.02),z,2.4],[*(b+d*w*.8),z+3.4,1.1]]))       # burls
    E=[]
    for i,z in enumerate((27,32,36,40,44,48,52,56,60,64,68)): a=i*2.39996+.5; R=lerp(23,9,(z-27)/41); b=np.array([*ax(z/72),z]); E.append((b,1.7-.08*i,b+[R*math.cos(a),R*math.sin(a),3+.25*i],.35,-2.5))
    top=np.array([*ax(1),71.]); E+=[(top,1.9,[-4,3,88],.25,1),(top,1.5,[6,-3,80],.12,1)]; limbs(rng,S,None,E); tr=trunk('Cedar',S,6000,.32,1.3); k=Kit(131)
    for i,(p,_,e,_,_) in enumerate(E):
        e=np.array(e); p=np.array(p); r=10.5-.42*i if i<11 else 6; q=dict(droop=.18,skirt=.25,light=.15,pairs=4,w=.17,lf=.44,cw=.17)
        crown(k,p+(e-p)*.95+[0,0,1.2],(r,r,r*.34),12,r*.42,'cedar',**q)
        if i<10: crown(k,p+(e-p)*.52+[0,0,2.6],(r*.72,r*.72,r*.27),7,r*.36,'cedar',**q)
    for z,r in ((73,7.5),(79,6.5),(85,5)): crown(k,(-1.5,1,z),(r,r,r*.45),10,3.,'cedar',**q)
    for i in range(14): a=rng.random()*6.28; z=rng.uniform(4,24); o=np.array([math.cos(a),math.sin(a),0]); k.strand(np.array([*ax(z/72),z])+o*8.8,rng.uniform(2,6),o,'moss',size=1.7,step=1.2)
    return tr,fin(k,'Cedar',img)
def Hazel(img):                # coppice: a fountain of thin stems from one stool
    bark('3b2c20','644c38','967655','c8a87a','a2744a'); rng=np.random.default_rng(137); S=[spline([[0,0,-1,2.2],[0,0,.8,1.9],[.2,0,1.8,1.2]])]; T=[]
    for i in range(12): a=i*2.39996; R=rng.uniform(4.5,9.5); h=rng.uniform(12,18); d=np.array([math.cos(a),math.sin(a)]); S.append(spline([[*(d*.6),.3,.55],[*(d*1.6),4,.48],[*(d*R*.5),h*.62,.38],[*(d*R),h,.16]])); T.append((*(d*R),h))
    for i in range(6): a=i*1.05+.3; S.append(spline(root(rng,a,1.8,1.2,rng.uniform(4,6),.6,below=-.8)))
    tr=trunk('Hazel',S,1700,.13,1.2); k=Kit(137); k.kind='hazel'
    for i,e in enumerate(T): r=rng.uniform(3.4,4.6); k.clump(np.array(e)+[0,0,.4],(r,r,r*.62),21,2.7,'hazel',.05)
    k.clump((0,0,15.5),(5.5,5.5,3),30,2.8,'hazel',.1); return tr,fin(k,'Hazel',img)
from kit3 import axis_of
SPEC=dict(WillowGrand=WillowGrand,Oak=Oak,Ash=Ash,Hawthorn=Hawthorn,Rowan=Rowan,Yew=Yew,Cedar=Cedar,Hazel=Hazel); BUILD.update(SPEC)
def run2(n):
    T.fresh(); im=bpy.data.images.load(OUT+'/KitAtlas2.png'); im.pack(); objs=BUILD[n](im)
    for o in objs: o.data.calc_loop_triangles(); print('TRIS',o.name,len(o.data.loop_triangles),[round(x,1) for x in o.dimensions],flush=True)
    T.OUT=OUT; T.export(n,objs); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{n}.blend')
if __name__=='__main__':
    if sys.argv[1]=='atlas': atlas()
    else: [run2(n) for n in sys.argv[1:]]
