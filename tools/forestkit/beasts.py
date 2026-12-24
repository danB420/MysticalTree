"""Enchanted Forest creatures: faceted low-poly, one colour ramp per surface, one shared atlas (A + B colour variants).
Blender space: +Y forward, +Z up, +X right (exports to Roblox forward -Z). 1 unit = 1 stud, feet on z=0."""
import sys, math, json; sys.path.insert(0,'/tmp/bl')
import numpy as np, bpy
from treelib import spline, hexc
import trees as T
OUT='/tmp/bl/cr'
v=lambda *a: np.array(a,float)
nz=lambda a: a/(np.linalg.norm(a)+1e-9)
# ramp: dark, mid, light, glow ; second triple = variant B
R={
 'deer':('5a3222 9a5c38 cf8f5c',0,'5b5262 95879c d2c6d6'),'deerbelly':('a5785c dcb494 f6dfc6',0,'9a90a4 cfc6d6 f4eefa'),'spot':('e0c8b0 fbeedd ffffff',.25,'e0d8f0 f6f0ff ffffff'),
 'antler':('6a4a3a a88462 dcc098',0,'5c5470 9488ac cfc4e4'),'hoof':('1e1620 3a2a34 5c4650',0,'1e1a2c 38324c 5a5278'),'solar':('ffb84a ffe08a fffbe0',1,'ffb84a ffe08a fffbe0'),
 'rab':('5c4638 94755c c9a986',0,'9d94a6 dcd6e0 ffffff'),'rabbelly':('a48c78 dcc6ae fbefdf',0,'b9b2c2 f0ecf4 ffffff'),'earpink':('96586a cd8896 efb8bc',0,'b87890 e8a8b8 ffd4da'),
 'bow':('8a2f7c d357b0 ff9ed8',.12,'3d4cae 6b8cf0 b4d2ff'),'frog':('2f4a24 5c8438 9dbd58',0,'1f4a56 3b8a92 82cfc4'),'frogbelly':('97a066 cfd49c f1f0cc',0,'93b0a8 cfe6dc f2fff8'),
 'hat':('2e1c52 55358c 8560c4',0,'1d2a5e 34509c 5f86d8'),'hatband':('6c3a96 a45ad0 d898ff',.15,'8a5a2c d09a48 ffd98a'),'gem':('a05cff cc9aff f6e8ff',1,'5cc8ff 9ae6ff f0fdff'),
 'owl':('7a4a16 c98a2e f6c65c',.10,'74695e b8ab9c efe6d8'),'owldark':('4c2c12 85561e bd8534',0,'4a423e 7c7068 aa9c90'),'owlface':('d8bd94 f6e6c8 fffaf0',.12,'d8d0c8 f4f0ea ffffff'),'beak':('6a4a2e b48a50 e8c480',0,'55483c 94826c cdbb9e'),
 'fox':('80381a c4622c ee9a54',0,'6d6a88 a8a6c8 e0e0f6'),'foxwhite':('c09a84 f0d9c6 fffaf2',0,'bcb8d0 ecebf8 ffffff'),'foxdark':('2e1a18 54302a 7c4c3e',0,'2c2a44 4c4a70 74729c'),'foxglow':('a45cff cf9cff fff0ff',1,'5cb8ff 9cdcff f0fbff'),
 'squ':('6e3618 b0632c e09a56',0,'50424a 8a7680 c0aeb4'),'squbelly':('b88e68 ecd0a8 fff2dc',0,'b0a4a6 e2d9d8 fffaf6'),'bark':('3a241a 6c4630 a27850',0,'35303a 645c68 9a909c'),'leaf':('2f5226 5c8a38 a4c45c',0,'5a2f6a 9c58ac e0a0e4'),
 'stag':('8a7ea2 d2c8e0 ffffff',0,'5f8f8c a8d8cc f0fff8'),'stagdark':('342244 5a3f72 8a68a4',0,'1f3c4c 386478 5c96a4'),'mane':('6a1c74 c0348e ff86bc',.12,'1c5a74 34a0a8 86f0d4'),'mane2':('3f2270 7544b8 b58cf4',.12,'1e3c74 3a74b8 7cc0f4'),
 'eye':('0c0814 1a1026 2c1c3e',0,'0c0814 1a1026 2c1c3e'),'iris':('5a2aa0 9a5cf0 d8b0ff',.45,'2a62a0 5cb0f0 b0e8ff'),'shine':('ffffff ffffff ffffff',.6,'ffffff ffffff ffffff'),'nose':('2a1620 4c2c38 6c4450',0,'2a1620 4c2c38 6c4450'),
 'skin':('b06a72 dd9a98 f6c6bc',0,'b06a80 dd9aac f6c6d4')}
names=list(R); N=8; CS=64
def atlas():
    from PIL import Image
    for vi,suf in ((0,'A'),(2,'B')):
        im=np.zeros((N*CS,N*CS,3)); gl=np.zeros((N*CS,N*CS))
        for i,k in enumerate(names):
            a,b,c=[hexc(h)*255 for h in R[k][vi].split()]; t=(np.arange(CS)[::-1]/(CS-1))[:,None]
            col=np.where(t<.5,a+(b-a)*t*2,b+(c-b)*(t*2-1)); y,x=(i//N)*CS,(i%N)*CS
            im[y:y+CS,x:x+CS]=col[:,None,:]; gl[y:y+CS,x:x+CS]=R[k][1]*255
        Image.fromarray(im.astype('uint8')).save(f'{OUT}/CreatureAtlas{suf}.png'); Image.fromarray(gl.astype('uint8')).save(f'{OUT}/CreatureGlow.png')
class Beast:
    def __init__(s,seed=1): s.P={}; s.J={}; s.rng=np.random.default_rng(seed)
    def part(s,name,pivot=(0,0,0),parent=None):
        s.P.setdefault(name,([],[],[])); s.J[name]=(tuple(map(float,pivot)),parent); return name
    def face(s,part,pts,ramp,shade=None,up=.26):
        V,F,U=s.P[part]; n=nz(np.cross(pts[1]-pts[0],pts[2]-pts[0])); t=.5+up*n[2]+s.rng.normal(0,.055) if shade is None else shade
        t=float(np.clip(t,.04,.96)); i=names.index(ramp); u=((i%N)+.5)/N; w=1-((i//N)+1-t)/N; b=len(V)
        for k,p in enumerate(pts): V.append(p); U.append((u+.02*((k%2)-.5),w+.003*(k-1)))
        F.append(tuple(range(b,b+len(pts))))
    def loft(s,part,P,ramp,sides=8,right=(1,0,0),cap=True,step=None,flat=0):
        """P rows: x,y,z,rx,ry. ramp: name or f(centre,normal)->name"""
        P=np.array(P,float)
        if step: P=spline_n(P,step)
        C=P[:,:3]; Tn=np.gradient(C,axis=0); rings=[]; r=np.array(right,float)
        for c,t,row in zip(C,Tn,P):
            t=nz(t); e=nz(r-t*r.dot(t)); f=np.cross(e,t); rings.append([c+e*math.cos(a)*row[3]+f*math.sin(a)*row[4] for a in (np.arange(sides)+.5)*2*math.pi/sides])
        get=ramp if callable(ramp) else (lambda c,n:ramp); mid=C.mean(0)
        def put(q,ci):
            n=nz(np.cross(q[1]-q[0],q[2]-q[0])); m=sum(q)/len(q)
            if n.dot(m-ci)<0: q=q[::-1]; n=-n
            s.face(part,q,get(m,n))
        for i in range(len(P)-1):
            for k in range(sides):
                a,b,c,d=rings[i][k],rings[i][(k+1)%sides],rings[i+1][(k+1)%sides],rings[i+1][k]; ci=(C[i]+C[i+1])/2
                if (k+i)%2: put([a,b,c],ci); put([a,c,d],ci)
                else: put([a,b,d],ci); put([b,c,d],ci)
        if cap:
            for ri,c,t,row in ((rings[0],C[0],-Tn[0],P[0]),(rings[-1],C[-1],Tn[-1],P[-1])):
                tip=c+nz(t)*min(row[3],row[4])*.45
                for k in range(sides): put([ri[k],ri[(k+1)%sides],tip],c-nz(t)*.1)
    def ball(s,part,c,r,ramp,sub=1):
        import bmesh
        bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); c=np.array(c,float); r=np.array(r,float)*np.ones(3); get=ramp if callable(ramp) else (lambda c,n:ramp)
        for f in bm.faces:
            q=[c+np.array(x.co)*r for x in f.verts]; n=nz(np.cross(q[1]-q[0],q[2]-q[0])); s.face(part,q,get(sum(q)/3,n))
        bm.free()
    def tuft(s,part,p,d,n,L,w,ramp,shade=None,curl=0.):
        """folded shard of fur / feather: root p, direction d, facing n"""
        p,d,n=np.array(p,float),nz(np.array(d,float)),np.array(n,float); n=nz(n-d*n.dot(d)); b=np.cross(d,n)
        t=(.5+.26*n[2]+s.rng.normal(0,.09)) if shade is None else shade
        a=p; tip=p+d*L-n*curl*L; r=p+d*L*.45+n*w*.35; l=p+d*L*.42+b*w*.5; q=p+d*L*.42-b*w*.5
        s.face(part,[a,l,r][::-1],ramp,t+.03); s.face(part,[l,tip,r][::-1],ramp,t+.10); s.face(part,[a,q,r],ramp,t-.05); s.face(part,[q,tip,r],ramp,t+.02)
    def coat(s,part,c,r,n,L,w,ramp,sweep=(0,-1,-.35),zmin=-.3,sel=None,curl=.12):
        """shards over an ellipsoid, swept back"""
        c=np.array(c,float); r=np.array(r,float)*np.ones(3); get=ramp if callable(ramp) else (lambda c,n:ramp)
        for i in range(n):
            z=1-2*(i+.5)/n; a=i*2.39996; q=v(math.sqrt(1-z*z)*math.cos(a),math.sqrt(1-z*z)*math.sin(a),z)
            if z<zmin or (sel and not sel(q)): continue
            m=nz(q/r); d=np.array(sweep,float); d=nz(d-m*m.dot(d)*.9+m*.12); p=c+q*r*.97
            s.tuft(part,p-d*L*.3,d,m,L*s.rng.uniform(.8,1.2),w*s.rng.uniform(.85,1.15),get(p,m),curl=curl)
    def surf(s,part,p,n):
        """outermost hit of the ray p+n*t with the part"""
        V,F,_=s.P[part]; best=0.; V=np.array(V)
        for f in F:
            a,b,c=V[f[0]],V[f[1]],V[f[2]]; e,g=b-a,c-a; h=np.cross(n,g); d=e.dot(h)
            if abs(d)<1e-9: continue
            q=(p-n*.3)-a; u=q.dot(h)/d; w=np.cross(q,e); vv=n.dot(w)/d
            if u>=-.01 and vv>=-.01 and u+vv<=1.02: best=max(best,g.dot(w)/d-.3)
        return p+n*min(best,.5)
    def eye(s,part,p,n,r,iris='iris'):
        p,n=np.array(p,float),nz(np.array(n,float)); up=nz(v(0,0,1)-n*n[2]); sd=np.cross(up,n); p=s.surf(part,p,n)+n*r*.03
        def disc(c,ra,rb,ramp,sh,k=8): 
            pts=[c+sd*math.cos(a)*ra+up*math.sin(a)*rb for a in np.arange(k)*2*math.pi/k]
            for i in range(k):
                q=[c+n*ra*.22,pts[i],pts[(i+1)%k]]
                if np.cross(q[1]-q[0],q[2]-q[0]).dot(n)<0: q=q[::-1]
                s.face(part,q,ramp,sh)
        disc(p,r*1.0,r*1.12,'eye',.3); disc(p+n*r*.14-up*r*.12,r*.68,r*.74,iris,.45); disc(p+n*r*.27,r*.36,r*.44,'eye',.2,6); disc(p+n*r*.40+up*r*.38+sd*r*.26,r*.26,r*.26,'shine',.9,5)
    def leafear(s,part,p,tip,w,ramp,inner,face):
        """cupped ear: base p, tip, facing direction"""
        p,tip,f=np.array(p,float),np.array(tip,float),nz(np.array(face,float)); d=tip-p; f=nz(f-d*f.dot(d)/d.dot(d)); b=nz(np.cross(d,f)); prof=((0,.32),(.18,.78),(.45,1),(.74,.62),(1,0)); th=w*.22
        A=[(p+d*t-f*th*(.2+k),b*w*.5*k) for t,k in prof]; I=[(p+d*t+f*0.02*w-f*th*.35*k,b*w*.5*k*.70) for t,k in prof]
        for (c0,e0),(c1,e1),(i0,j0),(i1,j1) in zip(A,A[1:],I,I[1:]):
            for sg in (1,-1):
                R0,R1=c0+f*th*k_(e0,w)+sg*e0,c1+f*th*k_(e1,w)+sg*e1
                for q,rp,want in (([c0-f*th*.4,R0,R1],ramp,-f),([c0-f*th*.4,R1,c1-f*th*.4],ramp,-f),([i0+sg*j0,R0,R1],ramp,f),([i0+sg*j0,R1,i1+sg*j1],ramp,f),([i0-f*th*.3,i0+sg*j0,i1+sg*j1],inner,f),([i0-f*th*.3,i1+sg*j1,i1-f*th*.3],inner,f)):
                    if np.linalg.norm(np.cross(q[1]-q[0],q[2]-q[0]))<1e-7: continue
                    if np.cross(q[1]-q[0],q[2]-q[0]).dot(want)<0: q=q[::-1]
                    s.face(part,q,rp)
    def export(s,name):
        T.fresh(); im=bpy.data.images.load(f'{OUT}/CreatureAtlasA.png'); m=bpy.data.materials.new('a'); m.use_nodes=True; nt=m.node_tree; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=im; b=nt.nodes['Principled BSDF']; nt.links.new(tx.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.9
        g=bpy.data.images.load(f'{OUT}/CreatureGlow.png'); g.colorspace_settings.name='Non-Color'; gx=nt.nodes.new('ShaderNodeTexImage'); gx.image=g; nt.links.new(tx.outputs[0],b.inputs['Emission Color']); nt.links.new(gx.outputs[0],b.inputs['Emission Strength']); obs=[]; info={}
        for k,(V,F,U) in s.P.items():
            me=bpy.data.meshes.new(f'{name}_{k}'); me.from_pydata([tuple(p) for p in V],[],F); uv=me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv',np.array(U,'f').ravel()[:]); me.materials.append(m); o=bpy.data.objects.new(f'{name}_{k}',me); bpy.context.collection.objects.link(o); obs.append(o)
            A=np.array(V); info[k]=dict(pivot=s.J[k][0],parent=s.J[k][1],lo=A.min(0).tolist(),hi=A.max(0).tolist(),tris=sum(len(f)-2 for f in F))
        json.dump(info,open(f'{OUT}/{name}.json','w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{name}.blend')
        print(name,'tris',sum(i['tris'] for i in info.values()),'size',np.round(np.max([i['hi'] for i in info.values()],0)-np.min([i['lo'] for i in info.values()],0),1),flush=True)
def k_(e,w): return min(1,np.linalg.norm(e)/(w*.5))
def spline_n(P,step):
    out=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,len(P)-1)]; n=max(1,int(round(np.linalg.norm(c[:3]-b[:3])/step)))
        for k in range(n):
            t=k/n; q=.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3); q[3:]=np.maximum(q[3:],.02); out.append(q)
    return np.array(out+[P[-1]])
def M(p,sg): return [[sg*q[0]]+list(q[1:]) for q in p]
def two(top,bot,z): return lambda m,n: bot if n[2]<z else top

def deer():
    b=Beast(1); B=b.part('Body'); bel=two('deer','deerbelly',-.45)
    b.loft(B,[[0,-2.35,4.75,.42,.5],[0,-1.9,4.8,.86,.98],[0,-.9,4.62,.82,.92],[0,.2,4.6,.86,1.0],[0,1.2,4.78,.84,1.12],[0,1.85,5.05,.5,.72]],bel,10,step=.6)
    b.coat(B,(0,1.55,4.55),(.72,.55,.95),46,1.0,.55,'deerbelly',(0,-.2,-1),-.8,lambda q:q[1]>.1)
    for sg in (1,-1):
        for i in range(13):
            y=-1.9+i*.27; z=5.45-.14*(i%3)-.0; x=.42+.17*(i%3); p=v(sg*x,y,4.68+.93*math.sqrt(max(0,1-(x/.86)**2))); n=nz(v(sg*x/.7,0,p[2]-4.68)); e=nz(np.cross(n,v(0,1,0))); r=.09+.03*(i%2)
            b.face(B,[p+n*.03+e*r,p+n*.03+v(0,r*1.3,0),p+n*.03-e*r,p+n*.03-v(0,r*1.3,0)][::(1 if sg>0 else 1)],'spot',.8)
    for i in range(9): a=i*.7; b.tuft(B,(0.16*math.cos(a),-2.35,4.95+.16*math.sin(a)),(.3*math.cos(a),-.7,-.6+.4*math.sin(a)),(math.cos(a),-1,math.sin(a)),.95,.36,'deerbelly' if i%2 else 'deer')
    H=b.part('Head',(0,1.5,5.0),'Body')
    b.loft(H,[[0,1.25,4.85,.62,.78],[0,1.75,5.6,.47,.58],[0,2.1,6.4,.36,.43],[0,2.25,7.0,.33,.38]],lambda m,n:'deerbelly' if n[1]>.72 else 'deer',9,step=.5)
    b.loft(H,[[0,1.95,7.12,.30,.30],[0,2.3,7.2,.43,.42],[0,2.75,7.1,.38,.36],[0,3.2,6.9,.23,.23],[0,3.5,6.8,.18,.17]],lambda m,n:'deerbelly' if n[2]<-.35 or m[1]>3.35 else 'deer',9,step=.35)
    b.ball(H,(0,3.62,6.86),(.13,.09,.09),'nose')
    for sg in (1,-1):
        b.eye(H,(sg*.385,2.72,7.2),(sg*1,.42,.12),.17); b.leafear(H,(sg*.33,2.05,7.4),(sg*1.25,1.75,7.75),.5,'deer','earpink',(sg*.3,1,.1))
        an=[[sg*.17,2.12,7.5,.12,.12],[sg*.55,1.75,8.2,.11,.11],[sg*1.05,1.75,8.95,.09,.09],[sg*1.12,2.05,9.6,.06,.06],[sg*.92,2.35,10.1,.02,.02]]; b.loft(H,an,'antler',5,step=.4)
        for p,q in (((.40,1.88,7.95),(.5,2.55,8.55)),((.78,1.72,8.55),(1.45,1.5,9.1)),((1.05,1.78,9.0),(.85,2.4,9.35)),((1.1,1.95,9.35),(1.6,2.0,9.95))): b.loft(H,[[sg*p[0],p[1],p[2],.08,.08],[sg*(p[0]+q[0])/2+sg*.08,(p[1]+q[1])/2,(p[2]+q[2])/2-.05,.06,.06],[sg*q[0],q[1],q[2],.015,.015]],'antler',5)
    c=v(0,2.55,8.25)                                              # solar star over the forehead
    for i in range(8):
        a=i*math.pi/4; L=.62 if i%2==0 else .34; d=v(math.cos(a),0,math.sin(a)); e=v(-d[2],0,d[0])*.12
        for y in (.13,-.13): q=[c+v(0,y,0),c+d*.13+e,c+d*L]; b.face(H,q,'solar',.9); b.face(H,[c+v(0,y,0),c+d*L,c+d*.13-e],'solar',.7)
    for nme,sg,F in (('LegFL',-1,1),('LegFR',1,1),('LegHL',-1,0),('LegHR',1,0)):
        k=b.part(nme,(sg*.48,1.15 if F else -1.5,4.6),'Body')
        P=[[.42,1.15,4.75,.36,.52],[.5,1.2,3.6,.27,.33],[.5,1.3,2.55,.18,.2],[.5,1.22,1.4,.12,.13],[.5,1.22,.55,.14,.15],[.5,1.32,.3,.16,.19]] if F else [[.40,-1.55,4.85,.42,.72],[.52,-1.35,3.7,.33,.5],[.52,-1.72,2.75,.19,.24],[.5,-2.0,2.1,.15,.19],[.5,-1.85,1.1,.12,.13],[.5,-1.75,.5,.14,.15],[.5,-1.62,.3,.16,.19]]
        b.loft(k,M(P,sg),lambda m,n:'hoof' if m[2]<.42 else 'deer',7,step=.55); y=P[-1][1]; b.loft(k,M([[.5,y,.34,.17,.2],[.5,y+.1,.02,.2,.26]],sg),'hoof',6)
    b.export('StarDeer')

def rabbit():
    b=Beast(2); B=b.part('Body'); bel=two('rab','rabbelly',-.5)
    b.loft(B,[[0,-2.6,2.9,.8,.9],[0,-1.9,3.2,1.6,1.7],[0,-.6,3.5,1.65,1.75],[0,.7,3.8,1.35,1.5],[0,1.6,4.3,.95,1.1],[0,1.9,4.9,.7,.7]],bel,10,step=.8)
    b.coat(B,(0,1.35,3.7),(1.15,1.0,1.35),60,1.35,.85,'rabbelly',(0,-.1,-1),-.75,lambda q:q[1]>.05); b.coat(B,(0,-1.0,3.45),(1.62,2.0,1.72),70,1.3,.85,'rab',(0,-1,-.3),-.1,lambda q:q[2]<.95)
    H=b.part('Head',(0,1.6,4.9),'Body')
    hc=lambda m,n:'rabbelly' if (m[2]<5.75 and n[2]<.2) or m[1]>3.35 else 'rab'
    b.loft(H,[[0,1.2,5.6,.6,.62],[0,1.7,6.0,1.02,1.02],[0,2.4,6.05,1.0,.98],[0,3.05,5.8,.72,.70],[0,3.5,5.65,.42,.42]],hc,10,step=.5)
    b.ball(H,(0,3.78,5.82),(.17,.1,.13),'nose')
    for sg in (1,-1):
        b.eye(H,(sg*.88,2.75,6.25),(sg*1,.55,.1),.31)
        for i in range(6): b.tuft(H,(sg*.8,2.1+.12*i,5.6-.08*i),(sg*.75,-.5,-.6-.1*i),(sg*1,.3,.2),1.0,.5,'rabbelly' if i%2 else 'rab')
        for z in (0,.12,-.12): b.tuft(H,(sg*.3,3.55,5.62+z),(sg*1,.12,z*1.6),(0,.4,1),1.2,.035,'shine',.6)
    for i in range(5): b.tuft(H,(.2*(i-2),1.75-.0*i,6.95),(.12*(i-2),-.4,.6),(0,1,.4),.75,.4,'rab')
    E=b.part('Ears',(0,1.7,6.7),'Head')
    for sg in (1,-1): b.leafear(E,(sg*.42,1.7,6.75),(sg*1.05,.55,10.3),1.12,'rab','earpink',(sg*.35,1,.25))
    W=b.part('Bow',(0,1.75,4.9),'Body')
    ring=[[1.16*math.cos(a),1.35+.98*math.sin(a),4.95+.30*math.sin(a)*-1,.17,.24] for a in np.linspace(0,2*math.pi,13)]; b.loft(W,ring,'bow',5,right=(0,0,1),cap=False)
    k=v(0,2.42,4.55); b.ball(W,k,(.26,.24,.28),'bow')
    for sg in (1,-1):
        L=[k+v(sg*.15,0,0),k+v(sg*1.25,.05,.72),k+v(sg*1.5,.05,.05),k+v(sg*1.2,.05,-.52)]; f=k+v(sg*.85,.42,.08); g=k+v(sg*.85,-.25,.08)
        for q in ([L[0],L[1],f],[L[1],L[2],f],[L[2],L[3],f],[L[3],L[0],f]): b.face(W,q if np.cross(q[1]-q[0],q[2]-q[0])[1]>0 else q[::-1],'bow',.45+.3*(q[0][2]>k[2]))
        for q in ([L[0],L[1],g],[L[1],L[2],g],[L[2],L[3],g],[L[3],L[0],g]): b.face(W,q if np.cross(q[1]-q[0],q[2]-q[0])[1]<0 else q[::-1],'bow',.3)
        b.tuft(W,k+v(0,.05,-.1),(sg*.45,.12,-1),(0,1,0),1.75,.62,'bow',.5)
    F=b.part('LegsF',(0,1.1,3.0),'Body'); G=b.part('LegsH',(0,-1.5,2.6),'Body')
    for sg in (1,-1):
        b.loft(F,M([[.72,1.15,3.4,.48,.6],[.74,1.35,2.2,.36,.4],[.74,1.35,1.0,.30,.32],[.74,1.5,.42,.36,.42]],sg),'rab',8,step=.7); b.loft(F,M([[.74,1.2,.32,.34,.30],[.74,1.75,.30,.42,.30],[.74,2.15,.24,.3,.2]],sg),'rabbelly',7)
        b.ball(G,(sg*1.18,-1.35,2.45),(.72,1.45,1.6),'rab',2); b.coat(G,(sg*1.2,-1.35,2.45),(.72,1.45,1.6),44,1.05,.7,'rab',(0,-.8,-.6),-.6,lambda q:q[0]*sg>.1)
        b.loft(G,M([[1.25,-1.7,.8,.45,.55],[1.25,-1.2,.42,.46,.40],[1.25,.1,.36,.50,.34],[1.25,.75,.26,.34,.22]],sg),'rabbelly',8)
    Tl=b.part('Tail',(0,-2.8,3.2),'Body'); b.ball(Tl,(0,-3.05,3.3),(.6,.55,.6),'rabbelly',1); b.coat(Tl,(0,-3.05,3.3),.62,34,.8,.45,'rabbelly',(0,-1,.5),-1)
    b.export('GiganticRabbit')

def frog():
    b=Beast(3); B=b.part('Body'); g=lambda m,n:'frogbelly' if (m[1]>.35 and m[2]<1.35 and n[2]<.35) or n[2]<-.5 else 'frog'
    b.loft(B,[[0,-1.35,.75,.5,.45],[0,-.9,.95,1.05,.85],[0,-.1,1.15,1.25,1.0],[0,.6,1.35,1.22,.92],[0,1.15,1.35,.95,.62],[0,1.4,1.3,.55,.3]],g,10,step=.4)
    for sg in (1,-1): b.ball(B,(sg*.72,.62,2.05),(.46,.46,.44),'frog',2); b.eye(B,(sg*.92,.93,2.12),(sg*.62,.8,.12),.36)
    m=[v(math.sin(a)*1.12,.62+.86*math.cos(a),1.36-.10*math.cos(a*2.)) for a in np.linspace(-1.25,1.25,9)]
    for p,q in zip(m,m[1:]): e=v(0,0,.035); b.face(B,[p-e,q-e,q+e,p+e][::-1] if np.cross(q-p,e)[1]<0 else [p-e,q-e,q+e,p+e],'nose',.2)
    for i in range(26):                                               # cape collar
        a=-2.6+i*5.2/25; o=v(math.sin(a),-math.cos(a),0); b.tuft(B,v(0,-.15,1.55)+o*v(.85,.7,0),o*1.0+v(0,0,-1.0),o+v(0,0,.5),1.25,.62,'hat')
    for sg in (1,-1):
        for i in range(5): b.tuft(B,(sg*(.95-.15*i),.5+.17*i,.98),(sg*.4,.45,-.65),(sg*.5,1,.2),.55,.4,'hat')
    b.ball(B,(0,1.43,.78),(.17,.13,.24),'gem')
    h=b.part('hat',(0,.2,2.35),'Body'); n=14
    rim=[v(1.95*math.cos(a)*(1+.05*math.sin(a*3)),.1+1.75*math.sin(a),2.42+.16*math.sin(a*2+.6)) for a in np.arange(n)*2*math.pi/n]; inn=[v(.98*math.cos(a),.08+.9*math.sin(a),2.72) for a in np.arange(n)*2*math.pi/n]; und=[v(.8*math.cos(a),.08+.72*math.sin(a),2.38) for a in np.arange(n)*2*math.pi/n]
    for i in range(n):
        j=(i+1)%n; b.face(h,[rim[i],rim[j],inn[j]],'hat'); b.face(h,[rim[i],inn[j],inn[i]],'hat'); b.face(h,[rim[j],rim[i],und[i]],'hat',.22); b.face(h,[rim[j],und[i],und[j]],'hat',.18)
    b.loft(h,[[0,.08,2.68,1.0,.92],[0,.06,2.95,.94,.87]],'hatband',12,cap=False); b.loft(h,[[0,.06,2.93,.92,.85],[0,-.05,3.5,.70,.64],[.04,-.28,4.1,.46,.42],[.1,-.62,4.55,.27,.25],[.16,-1.05,4.62,.14,.13],[.2,-1.35,4.35,.05,.05]],'hat',9,step=.45)
    b.ball(h,(0,1.0,2.86),(.2,.1,.24),'gem'); b.ball(h,(.21,-1.42,4.12),(.1,.1,.18),'gem')
    f=b.part('frontlegs',(0,.6,.85),'Body'); k=b.part('backlegs',(0,-.6,.6),'Body')
    for sg in (1,-1):
        b.loft(f,M([[.85,.7,1.0,.3,.32],[1.15,.85,.55,.2,.22],[1.08,1.05,.14,.17,.13]],sg),'frog',7); b.ball(k,(sg*1.12,-.45,.68),(.42,.8,.58),'frog',1); b.loft(k,M([[1.3,-.9,.3,.24,.22],[1.42,-.1,.16,.24,.14],[1.45,.35,.1,.2,.09]],sg),'frog',6)
        for q,part,y in ((1.1,f,1.15),(1.45,k,.35)):
            for d in (-.5,0,.5): b.tuft(part,(sg*q,y,.12),(sg*.15+d,1,-.05),(0,0,1),.55,.2,'frogbelly')
    b.export('WitchFrog')

def owl():
    b=Beast(4); B=b.part('Body')
    b.loft(B,[[0,-.75,.95,.42,.38],[0,-.35,1.5,.85,.80],[0,0,2.3,1.08,1.0],[0,.18,3.2,1.0,.92],[0,.2,3.75,.72,.68]],lambda m,n:'owlface' if n[1]>.35 else 'owl',10,step=.55)
    b.coat(B,(0,.02,2.4),(1.08,1.0,1.55),120,.85,.5,lambda p,n:'owlface' if n[1]>.35 else ('owl' if b.rng.random()<.65 else 'owldark'),(0,-.15,-1),-.95)
    for sg in (1,-1):
        b.loft(B,[[sg*.42,.15,1.2,.26,.3],[sg*.42,.22,.6,.15,.16],[sg*.42,.25,.15,.11,.11]],lambda m,n:'owlface' if m[2]>.5 else 'beak',6)
        for d in (-.45,0,.45): b.tuft(B,(sg*.42,.3,.12),(d,1,-.12),(0,0,1),.5,.16,'beak')
        b.tuft(B,(sg*.42,.2,.12),(0,-1,-.1),(0,0,1),.35,.15,'beak')
    H=b.part('head',(0,.2,3.75),'Body')
    b.ball(H,(0,.2,4.35),(.92,.82,.86),'owl',2); b.coat(H,(0,.2,4.35),(.92,.82,.86),54,.6,.4,lambda p,n:'owl' if b.rng.random()<.7 else 'owldark',(0,-1,-.5),-.7,lambda q:q[1]<.35)
    n=22; rim=[]                                                      # heart face
    for a in np.arange(n)*2*math.pi/n:
        r=.80*(1-.17*max(0,math.sin(a))**6*1.6+.05*math.cos(2*a)); rim.append(v(r*math.cos(a)*1.02,.86-.12*math.cos(a)**2,4.34+r*math.sin(a)*(1.05 if math.sin(a)<0 else .95)))
    c=v(0,1.0,4.3)
    for i in range(n):
        j=(i+1)%n; a=(rim[i]+rim[j])/2-v(0,0,4.34); mid=[c+(q-c)*.55+v(0,.03,0) for q in (rim[i],rim[j])]
        for q in ([c,mid[0],mid[1]],[mid[0],rim[i],rim[j]],[mid[0],rim[j],mid[1]]): q=q if np.cross(q[1]-q[0],q[2]-q[0])[1]>0 else q[::-1]; b.face(H,q,'owlface',.62+.1*(i%2))
        o=nz(rim[i]-v(0,.86,4.34)); b.tuft(H,rim[i]-o*.1,o+v(0,-.7,0),v(0,1,0)+o*.4,.34,.26,'owldark' if i%3 else 'owl')
    for sg in (1,-1): b.eye(H,(sg*.34,1.04,4.42),(sg*.25,1,0),.235,'solar')
    b.loft(H,[[0,1.05,4.4,.1,.16],[0,1.22,4.2,.09,.12],[0,1.2,3.98,.03,.04]],'beak',5)
    for nme,sg in (('leftwing',-1),('rightwing',1)):
        w=b.part(nme,(sg*.92,.2,3.45),'Body'); b.loft(w,[[sg*.95,.25,3.45,.16,.42],[sg*1.12,.1,2.7,.17,.62],[sg*1.08,-.25,1.7,.13,.5],[sg*.95,-.6,.9,.06,.2]],'owl',7,step=.5)
        for row,(z0,L,m,wd) in enumerate(((3.45,.8,4,.5),(2.95,1.0,5,.5),(2.35,1.35,6,.46),(1.75,1.55,6,.42))):
            for i in range(m): y=.62-i*(1.25/(m-1))-row*.12; b.tuft(w,(sg*(1.16+.03*(3-row)),y,z0-.1*i),(sg*.04,-.38,-1),(sg*1,0,.1),L,wd,('owl','owldark','owl')[(i+row)%3],curl=.08)
    t=b.part('tail',(0,-.65,1.1),'Body')
    for i in range(7): x=(i-3)*.16; b.tuft(t,(x,-.62,1.25-.03*abs(i-3)),(x*.5,-.75,-.85),(0,-.8,.6),1.7-.1*abs(i-3),.36,'owldark' if i%2 else 'owl')
    b.export('GoldenBarnOwl')

def quadlegs(b,F,Hd,ramp,foot,scale=1,step=.5,pivF=None,pivH=None):
    for nme,sg,f in (('LegFL',-1,1),('LegFR',1,1),('LegHL',-1,0),('LegHR',1,0)):
        P=F if f else Hd; k=b.part(nme,(sg*P[0][0],P[0][1],P[0][2]),'Body'); b.loft(k,M(P,sg),ramp,7,step=step); x,y,z,r,_=P[-1]
        foot(b,k,sg*x,y,r)
def paw(ramp):
    def f(b,k,x,y,r): b.loft(k,[[x,y-r*.6,r*.7,r*1.05,r*.72],[x,y+r*.7,r*.72,r*1.25,r*.75],[x,y+r*1.7,r*.5,r*.8,r*.45]],ramp,7)
    return f
def foxcat():
    b=Beast(5); B=b.part('Body'); bel=two('fox','foxwhite',-.45)
    b.loft(B,[[0,-1.55,2.35,.4,.45],[0,-1.15,2.4,.68,.74],[0,-.3,2.35,.66,.70],[0,.55,2.45,.68,.80],[0,1.05,2.75,.46,.55]],bel,9,step=.45)
    b.coat(B,(0,.85,2.4),(.66,.55,.85),46,.95,.5,'foxwhite',(0,-.15,-1),-.8,lambda q:q[1]>0); b.coat(B,(0,-.35,2.42),(.70,1.25,.74),44,.75,.45,'fox',(0,-1,-.25),0)
    for sg in (1,-1):                                                 # glowing vein marks on the haunch
        for p,q in (((.70,-.75,2.75),(.74,-1.1,2.4)),((.74,-1.1,2.4),(.72,-.9,2.05)),((.74,-1.1,2.4),(.62,-1.42,2.3)),((.72,.25,2.8),(.76,.05,2.45))): b.loft(B,[[sg*p[0]*1.0,p[1],p[2],.05,.05],[sg*q[0]*1.0,q[1],q[2],.025,.025]],'foxglow',4)
    H=b.part('Head',(0,.95,2.8),'Body')
    b.loft(H,[[0,.7,2.6,.45,.55],[0,1.05,3.2,.42,.46]],'fox',8); hc=lambda m,n:'foxwhite' if m[2]<3.42 and n[2]<.3 and m[1]>1.4 else 'fox'
    b.loft(H,[[0,.75,3.6,.45,.42],[0,1.15,3.72,.74,.66],[0,1.55,3.62,.66,.56],[0,1.95,3.42,.34,.30],[0,2.25,3.36,.17,.15]],hc,10,step=.32); b.ball(H,(0,2.4,3.42),(.1,.07,.07),'nose')
    for sg in (1,-1):
        b.eye(H,(sg*.43,1.68,3.72),(sg*.72,.8,.1),.23); b.leafear(H,(sg*.42,1.05,4.15),(sg*.85,.75,5.35),.78,'fox','foxwhite',(sg*.3,1,.1)); b.tuft(H,(sg*.80,.76,5.05),(sg*.15,-.1,1),(0,1,0),.55,.2,'foxdark')
        for i in range(6): b.tuft(H,(sg*.55,1.35-.07*i,3.55-.1*i),(sg*1,-.35,-.25-.13*i),(sg*.4,1,.3),.8,.36,'foxwhite' if i%2 else 'fox')
        for z in (0,.1): b.tuft(H,(sg*.15,2.2,3.35+z),(sg*1,.1,z),(0,.4,1),.8,.025,'shine',.6)
    quadlegs(b,[[.42,.75,2.4,.28,.36],[.44,.8,1.5,.2,.22],[.44,.8,.7,.15,.16],[.44,.85,.3,.16,.16]],[[.42,-1.05,2.4,.36,.52],[.46,-.9,1.6,.26,.34],[.46,-1.3,.95,.15,.17],[.46,-1.15,.3,.16,.16]],lambda m,n:'foxdark' if m[2]<.95 else 'fox',paw('foxwhite'))
    chain(b,'Tail',[(0,-1.5,2.45,.24),(0,-2.2,2.6,.5),(0,-2.9,3.1,.72),(0,-3.4,3.9,.70),(0,-3.55,4.7,.40),(0,-3.45,5.3,.08)],3,'fox','foxwhite',26,.9,.5)
    b.export('Foxcat')
def chain(b,name,P,n,ramp,tipramp,per,L,w,parent='Body',side=0,leaf=False):
    """tail of n jointed segments covered in shards; P rows x,y,z,r"""
    Q=spline_n(np.array([[*p[:3],p[3],p[3]] for p in P],float),.22); m=len(Q); par=parent
    for i in range(n):
        a,e=int(m*i/n),min(m-1,int(m*(i+1)/n)+1); k=b.part(f'{name}{i+1}',Q[a][:3],par); par=k; seg=Q[a:e+1]; t0=i/n
        b.loft(k,seg[::2] if len(seg)>4 else seg,tipramp if i==n-1 and tipramp!=ramp else ramp,7)
        for j in range(per):
            u=(j+.5)/per; q=Q[int(a+(e-a)*u)]; d=nz(Q[min(m-1,int(a+(e-a)*u)+1)][:3]-Q[max(0,int(a+(e-a)*u)-1)][:3]); x=nz(np.cross(d,v(1,0,0)+v(0,.01,0))); y=np.cross(d,x); an=j*2.39996; o=x*math.cos(an)+y*math.sin(an); T_=t0+u/n
            rp=tipramp if T_>.62+.1*b.rng.random() else ramp
            if leaf and b.rng.random()<.30*T_+.08: b.tuft(k,q[:3]+o*q[3]*.95,d*.4+o*.9,d+o*.2,L*.95,w*1.1,'leaf')
            else: b.tuft(k,q[:3]+o*q[3]*.85,d+o*.28,o,L*b.rng.uniform(.85,1.25)*(.7+.6*T_),w,rp,curl=.1)
def squirrel():
    b=Beast(6); B=b.part('Body'); bel=lambda m,n:'squbelly' if n[1]*.7-n[2]*.7>.45 else 'squ'
    b.loft(B,[[0,-1.0,1.05,.42,.42],[0,-.6,1.25,.74,.78],[0,.0,1.6,.70,.76],[0,.45,2.05,.52,.58],[0,.6,2.4,.38,.42]],bel,9,step=.4); b.coat(B,(0,.35,1.75),(.55,.42,.7),30,.7,.4,'squbelly',(0,-.1,-1),-.8,lambda q:q[1]>.1)
    H=b.part('Head',(0,.55,2.35),'Body'); hc=lambda m,n:'squbelly' if m[2]<2.62 and n[2]<.25 and m[1]>.7 else 'squ'
    b.loft(H,[[0,.15,2.7,.36,.36],[0,.5,2.85,.62,.58],[0,.95,2.78,.58,.52],[0,1.3,2.62,.34,.32],[0,1.5,2.55,.18,.17]],hc,10,step=.3); b.ball(H,(0,1.62,2.6),(.08,.06,.06),'nose')
    for sg in (1,-1):
        b.eye(H,(sg*.45,1.02,2.9),(sg*.85,.6,.12),.22); b.leafear(H,(sg*.34,.45,3.25),(sg*.62,.25,4.05),.5,'squ','squbelly',(sg*.3,1,0)); b.tuft(H,(sg*.58,.27,3.85),(sg*.1,-.15,1),(0,1,0),.6,.18,'squ')
        for i in range(3): b.tuft(H,(sg*.5,.7-.08*i,2.6-.09*i),(sg*1,-.4,-.4),(sg*.4,1,.2),.5,.28,'squbelly' if i%2 else 'squ')
    quadlegs(b,[[.38,.45,1.75,.2,.26],[.42,.75,1.1,.14,.15],[.42,.8,.5,.11,.11],[.42,.85,.2,.12,.11]],[[.5,-.45,1.2,.34,.56],[.62,-.15,.8,.30,.42],[.62,-.55,.42,.16,.2],[.62,-.2,.2,.14,.12]],'squ',paw('squbelly'),step=.4)
    chain(b,'Tail',[(0,-.95,1.1,.26),(0,-1.7,1.25,.48),(0,-2.35,2.0,.70),(0,-2.5,3.1,.86),(0,-2.2,4.3,.92),(0,-1.4,5.2,.85),(0,-.5,5.35,.62),(0,.05,4.85,.36),(0,.0,4.35,.08)],4,'bark','squ',30,1.15,.55,leaf=True)
    b.export('LongTailSquirrel')
def stagling():
    b=Beast(7); B=b.part('Body'); bel=two('stag','stagdark',-.62)
    b.loft(B,[[0,-2.0,4.35,.38,.42],[0,-1.55,4.4,.72,.82],[0,-.6,4.25,.66,.72],[0,.4,4.35,.72,.90],[0,1.2,4.6,.62,.86],[0,1.6,4.95,.42,.55]],bel,9,step=.55); b.coat(B,(0,1.2,4.45),(.62,.5,.85),40,1.0,.5,'stag',(0,-.3,-1),-.8,lambda q:q[1]>-.1)
    for sg in (1,-1):
        for i in range(6): b.tuft(B,(sg*.6,-1.5+.12*i,4.75-.1*i),(sg*.1,-.9,-.5),(sg*1,0,.3),1.1,.42,'mane2' if i%2 else 'stagdark')
    H=b.part('Head',(0,1.35,4.95),'Body')
    b.loft(H,[[0,1.15,4.7,.52,.66],[0,1.6,5.6,.36,.44],[0,1.75,6.7,.28,.33],[0,1.8,7.7,.25,.29],[0,1.95,8.3,.25,.28]],'stag',8,step=.55)
    hc=lambda m,n:'stagdark' if m[1]>3.05 else ('mane2' if n[2]>.75 and m[1]<2.6 else 'stag')
    b.loft(H,[[0,1.6,8.45,.24,.24],[0,2.0,8.55,.38,.36],[0,2.45,8.45,.34,.31],[0,2.9,8.2,.2,.19],[0,3.25,8.05,.13,.12]],hc,9,step=.32); b.ball(H,(0,3.36,8.09),(.08,.06,.06),'nose')
    for sg in (1,-1):
        b.eye(H,(sg*.335,2.42,8.55),(sg*1,.45,.1),.17); b.loft(H,[[sg*.14,2.15,8.85,.08,.08],[sg*.25,1.75,9.45,.06,.06],[sg*.2,1.15,9.95,.015,.015]],'stag',5,step=.4)
    E=b.part('Ears',(0,1.9,8.7),'Head')
    for sg in (1,-1): b.leafear(E,(sg*.28,1.85,8.65),(sg*1.75,.0,9.9),.62,'mane','stag',(sg*.35,.8,.5))
    for i,(z0,z1) in enumerate(((7.4,8.9),(6.2,7.6),(4.9,6.4))):          # flowing mane, three sections
        yb=1.55-.05*i; k=b.part(f'Mane{i+1}',(0,yb-.15,(z0+z1)/2),'Head')
        for j in range(26):
            u=b.rng.random(); z=z0+(z1-z0)*u; a=b.rng.normal(0,.75); o=v(math.sin(a),-math.cos(a),0); b.tuft(k,v(0,yb-(.18 if z<8 else -.1),z)+o*.2,o*.55+v(0,-.55,-.5+.35*(i==0)),o+v(0,0,.6),b.rng.uniform(1.3,2.3)+.35*i,.5,('mane','mane','mane2')[j%3],curl=-.12)
    for j in range(9): a=(j-4)*.28; b.tuft(H,(math.sin(a)*.25,2.05,8.85),(math.sin(a)*.8,-.65,.55),(0,.8,.6),1.05,.36,'mane' if j%2 else 'mane2')
    leg=lambda m,n:'stagdark' if m[2]<2.6 else 'stag'
    def hoof(b,k,x,y,r): b.loft(k,[[x,y,.36,.15,.18],[x,y+.08,.02,.18,.24]],'hoof',6); [b.tuft(k,(x+.1*math.cos(a),y+.1*math.sin(a),.75),(math.cos(a)*.5,math.sin(a)*.5-.2,-1),(math.cos(a),math.sin(a),.3),.6,.26,'mane2') for a in np.arange(5)*1.257]
    quadlegs(b,[[.38,1.0,4.5,.3,.46],[.42,1.05,3.3,.22,.27],[.42,1.15,2.2,.14,.16],[.42,1.05,1.1,.1,.11],[.42,1.1,.32,.13,.14]],[[.38,-1.35,4.5,.36,.62],[.44,-1.15,3.4,.28,.4],[.44,-1.75,2.2,.14,.18],[.44,-1.6,1.1,.1,.11],[.44,-1.5,.32,.13,.14]],leg,hoof)
    chain(b,'Tail',[(0,-1.95,4.55,.16),(0,-2.7,4.8,.24),(0,-3.6,4.4,.3),(0,-4.4,3.6,.32),(0,-5.2,3.1,.26),(0,-6.1,3.3,.14),(0,-6.7,3.8,.04)],4,'mane2','mane',22,1.35,.5)
    b.export('EtherealStagling')
ALL=dict(deer=deer,rabbit=rabbit,frog=frog,owl=owl,foxcat=foxcat,squirrel=squirrel,stagling=stagling)
def pack():
    T.fresh(); allo=[]; info={}
    for n in ('StarDeer','GiganticRabbit','WitchFrog','GoldenBarnOwl','Foxcat','LongTailSquirrel','EtherealStagling'):
        with bpy.data.libraries.load(f'{OUT}/{n}.blend') as (a,b): b.objects=[o for o in a.objects]
        for o in b.objects: bpy.context.collection.objects.link(o); o.data.materials.clear(); allo.append(o)
        info[n]=json.load(open(f'{OUT}/{n}.json'))
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in allo]
    D='/mnt/project-files/MysticalTreeReworked/ForestKit/creatures/'; import os,shutil; os.makedirs(D,exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=D+'Creatures.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
    for f in ('CreatureAtlasA.png','CreatureAtlasB.png','CreatureGlow.png'): shutil.copy(OUT+'/'+f,D)
    shutil.copy('/tmp/bl/beasts.py',D); json.dump(info,open(D+'rig.json','w'))
    r=lambda q:'%.3f,%.3f,%.3f'%(q[0],q[2],-q[1]); out=[]
    for n,ps in info.items():
        for k,i in ps.items(): lo,hi=np.array(i['lo']),np.array(i['hi']); c=(lo+hi)/2; s=hi-lo; out.append(f"{n}|{k}|{i['parent'] or ''}|{r(i['pivot'])}|{r(c)}|%.3f,%.3f,%.3f"%(s[0],s[2],s[1]))
    open(D+'rig.txt','w').write('\n'.join(out)); print('\n'.join(out))
if __name__=='__main__':
    if sys.argv[1]=='pack': pack(); sys.exit()
    if sys.argv[1]=='atlas': atlas()
    else: [ALL[k]() for k in sys.argv[1:]]
