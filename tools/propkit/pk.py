"""Prop kit core: small mesh builder with painted ramps. 1 unit = 1 stud, Z up, +Y forward (Roblox: Y up, -Z forward).
Every face names a material (a painted cell of the atlas) and a tone; the finished tone adds facet jitter, sky light and
ray-cast occlusion, so shadows, worn edges and facets are painted into the UVs and one 1024 texture serves everything."""
import bpy, bmesh, math, os, numpy as np
from mathutils import Vector, noise as mnoise
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon
W=os.environ.get('PROP_OUT','/tmp/propart/out'); os.makedirs(W,exist_ok=True)
A=lambda *v: np.array(v,float)
lerp=lambda a,b,t:a+(b-a)*t
def unit(v): v=np.array(v,float); return v/(np.linalg.norm(v)+1e-9)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def hexc(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def rot(axis,deg):
    a=unit(axis); t=math.radians(deg); K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+math.sin(t)*K+(1-math.cos(t))*K@K
def spline(pts,n=6):
    p=np.array(pts,float); p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); out=[]
    for i in range(1,len(p)-2):
        a,b,c,d=p[i-1:i+3]
        for t in np.linspace(0,1,n,endpoint=False): out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    out.append(p[-2]); out=np.array(out)
    if out.shape[1]>3: out[:,3]=np.maximum(out[:,3],.004)
    return out
# ------------------------------------------------------------------ atlas
class Atlas:
    """name -> (ramp of 4 hex colours dark..light, grain kind). n x n cells of a square sheet; big = double size cells"""
    def __init__(s,name,mats,n=8,size=1024): s.name=name; s.mats=mats; s.n=n; s.size=size; s.cell={k:(i//n,i%n) for i,k in enumerate(mats)}; assert len(mats)<=n*n,len(mats)
    path=property(lambda s:f'{W}/{s.name}.png')
    def paint(s):
        from PIL import Image, ImageFilter
        C=s.size//s.n; im=Image.new('RGB',(s.size,s.size),(70,64,70)); rng=np.random.default_rng(11)
        def nz(h,w): return np.array(Image.fromarray((rng.random((h,w))*255).astype('uint8')).resize((C,C),Image.BICUBIC),float)/255-.5
        for k,(ramp,grain) in s.mats.items():
            r,c=s.cell[k]; v=1-(np.mgrid[0:C,0:C][0]+.5)/C; R=np.array([hexc(h) for h in ramp])
            if grain=='wood': t=v+.20*nz(46,3)+.10*nz(20,7)-.30*np.clip(nz(34,4)-.22,0,1); 
            elif grain=='stone': t=v+.12*nz(9,9)+.12*nz(22,20)+.07*nz(50,50)
            elif grain=='metal': t=v+.09*nz(40,3)+.08*nz(7,7)
            elif grain=='leaf': t=v+.12*nz(12,12)+.10*nz(30,9)
            elif grain=='gem': t=v+.10*nz(5,5)+.05*nz(14,14)
            else: t=v+.09*nz(10,10)+.06*nz(26,20)
            t=np.clip(t,0,1)*3; i=np.clip(t.astype(int),0,2); f=(t-i)[...,None]; px=R[i]*(1-f)+R[i+1]*f
            px=px*(1+.05*nz(7,7)[...,None]*A(1,.2,-1))            # small hue drift: warm and cool dabs
            im.paste(Image.fromarray((np.clip(px,0,1)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.6)),(c*C,r*C))
        im.save(s.path); return im
# ------------------------------------------------------------------ builder
class B:
    def __init__(s,atlas,seed=1): s.a=atlas; s.f=[]; s.rng=np.random.default_rng(seed); s.M=[(np.eye(3),A(0,0,0))]; s.dens=.8; s.layer='main'; s.sink=None
    # transform stack
    def push(s,R=np.eye(3),t=(0,0,0)): R0,t0=s.M[-1]; s.M.append((R0@np.array(R),R0@np.array(t,float)+t0))
    def pop(s): s.M.pop()
    def face(s,pts,mat,tone=0.,grain=None,ao=1.):
        R,t=s.M[-1]; P=np.array(pts,float)@R.T+t; g=None if grain is None else R@np.array(grain,float)
        if s.layer=='glow' : ao=0
        s.f.append([P,mat,np.broadcast_to(np.array(tone,float),(len(P),)).copy(),g,ao,s.layer])
    def tri(s,V,F,mat,tone=0.,grain=None,ao=1.):
        V=np.array(V,float)
        for i,f in enumerate(F): s.face(V[list(f)],mat[i] if isinstance(mat,list) else mat,tone[i] if isinstance(tone,(list,np.ndarray)) else tone,grain,ao)
    def rings(s,Rg,mat,tone=0.,cap0=True,cap1=True,grain=None,close=True):
        """skin over a list of rings (each n x 3, counter clockwise seen from the end)"""
        n=len(Rg[0]); T=(lambda i:tone(i)) if callable(tone) else (lambda i:tone)
        for i in range(len(Rg)-1):
            for j in range(n if close else n-1):
                k=(j+1)%n; q=[Rg[i][j],Rg[i][k],Rg[i+1][k],Rg[i+1][j]]; tt=[T(i),T(i),T(i+1),T(i+1)]
                if np.linalg.norm(q[2]-q[3])<1e-5: q,tt=q[:3],tt[:3]
                elif np.linalg.norm(q[0]-q[1])<1e-5: q,tt=q[1:],tt[1:]
                m=mat(i,j) if callable(mat) else mat; s.face(q,m,tt,grain if grain is not None else Rg[i+1].mean(0)-Rg[i].mean(0))
        mm=mat(0,0) if callable(mat) else mat; m2=mat(len(Rg)-2,0) if callable(mat) else mat
        if cap0 and np.ptp(Rg[0],axis=0).max()>1e-4: s.face(Rg[0][::-1],mm,T(0)-.05)
        if cap1 and np.ptp(Rg[-1],axis=0).max()>1e-4: s.face(Rg[-1],m2,T(len(Rg)-1)+.05)
    def tube(s,P,sides,mat,tone=0.,sq=1.,twist=0.,jag=0.,cap0=True,cap1=True,up=None,phase=0.):
        """P: n x 4 (x,y,z,radius); sq flattens the second axis; jag makes every other corner stand out (ridges)"""
        P=np.array(P,float); T=np.gradient(P[:,:3],axis=0); T/=np.linalg.norm(T,axis=1)[:,None]+1e-9
        n=np.array(up,float) if up is not None else (A(0,1,0) if abs(T[0][1])<.8 else A(1,0,0)); R=[]
        for i,(p,t) in enumerate(zip(P,T)):
            n=n-t*n.dot(t); n/=np.linalg.norm(n)+1e-9; b=np.cross(t,n); a=phase+np.arange(sides)*2*math.pi/sides+twist*i
            r=p[3]*(1+jag*np.where(np.arange(sides)%2,1,-1)); R.append(p[:3]+(np.cos(a)*r)[:,None]*n+(np.sin(a)*r*sq)[:,None]*b)
        s.rings(R,mat,tone,cap0,cap1); return R
    def lathe(s,prof,sides,mat,tone=0.,c=(0,0,0),phase=0.,jit=0.,**k):
        """prof (radius,z) from low to high"""
        c=np.array(c,float); a=phase+np.arange(sides)*2*math.pi/sides; w=1+jit*s.rng.normal(0,1,sides)
        s.rings([c+np.c_[np.cos(a)*r*w,np.sin(a)*r*w,np.full(sides,z)] for r,z in prof],mat,tone,grain=k.pop('grain',(0,0,1)),**k)
    def blade(s,st,mat,edge,tone=0.,single=False,fuller=.55,ew=.45):
        """st: (z,yc,front half width,back half width,half thickness), foot to tip. hexagonal section with ground edges"""
        R=[]
        for z,y,f,b,t in st:
            if single: R.append([A(0,y+f,z),A(-t,y+f*(1-ew),z),A(-t*fuller,y+(f-b)*.3,z),A(-t,y-b,z),A(t,y-b,z),A(t*fuller,y+(f-b)*.3,z),A(t,y+f*(1-ew),z)])
            else: R.append([A(0,y+f,z),A(-t,y+f*(1-ew),z),A(-t*fuller,y,z),A(-t,y-b*(1-ew),z),A(0,y-b,z),A(t,y-b*(1-ew),z),A(t*fuller,y,z),A(t,y+f*(1-ew),z)])
        n=len(R[0]); E={0,n-1} if single else {0,3,4,n-1}; R=[np.array(r) for r in R]
        for i in range(len(R)-1):
            for j in range(n):
                k=(j+1)%n; P=[R[i][j],R[i][k],R[i+1][k],R[i+1][j]]; q=[P[0]]
                for p in P[1:]:
                    if np.linalg.norm(p-q[-1])>1e-4 and np.linalg.norm(p-q[0])>1e-4: q.append(p)
                if len(q)<3: continue
                tn=tone(i/(len(R)-1)) if callable(tone) else tone; e=j in E
                s.face(q,edge if e else mat,tn+(.16 if e else (-.10 if fuller<1 and j in ((1,2,5,6) if not single else (1,2,4,5)) else 0)),(0,0,1))
        s.face(R[0][::-1],mat,-.1)
    def plate(s,out,thick,mat,edge=None,bevel=.12,tone=0.,rim=.25,mid=0.,etone=.14):
        """bevelled plate cut from an outline of (y,z) points; thickness along x; mid raises the middle"""
        O=np.array(out,float); n=len(O); ar=.5*np.sum(O[:,0]*np.roll(O[:,1],-1)-np.roll(O[:,0],-1)*O[:,1])
        if ar<0: O=O[::-1]
        d=np.roll(O,-1,0)-O; d/=np.linalg.norm(d,axis=1)[:,None]+1e-9; nn=np.c_[-d[:,1],d[:,0]]; bis=nn+np.roll(nn,1,0); L=np.linalg.norm(bis,axis=1); bis/=L[:,None]+1e-9; k=np.minimum(1/np.maximum(L/2,.35),2.0); I=O+bis*(bevel*k)[:,None]
        cen=I.mean(0); t=thick/2; to3=lambda P,x:np.c_[np.broadcast_to(x,len(P)),P]
        T=tessellate_polygon([[Vector((p[0],p[1],0)) for p in I]]); gd=(0,1,0) if np.ptp(O[:,0])>np.ptp(O[:,1]) else (0,0,1)
        for sg in (1,-1):
            o=to3(O,sg*t*rim); i_=to3(I,sg*t)
            for j in range(n):
                h=(j+1)%n; q=[o[j],o[h],i_[h],i_[j]]; s.face(q if sg>0 else q[::-1],edge or mat,tone+etone,to3(d[j:j+1],0)[0])
            for f in T:
                q=i_[list(f)]; nrm=np.cross(q[1]-q[0],q[2]-q[0]); s.face(q if nrm[0]*sg>0 else q[::-1],mat,tone,gd)
        a,b=to3(O,t*rim),to3(O,-t*rim)
        for j in range(n): h=(j+1)%n; s.face([b[j],b[h],a[h],a[j]],edge or mat,tone+etone+.05,to3(d[j:j+1],0)[0])
    def hull(s,pts,mat,tone=0.,hl=.18,angle=7,grain=None,top=None):
        """convex stone/wood block; faces that are small beside the largest one count as worn edges. top=(mat,limit) recolours up faces"""
        bm=bmesh.new(); vs=[bm.verts.new(tuple(p)) for p in np.array(pts,float)]; bmesh.ops.convex_hull(bm,input=vs)
        for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
        bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(angle),verts=bm.verts,edges=bm.edges); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
        mx=max(f.calc_area() for f in bm.faces)
        for f in bm.faces:
            P=np.array([v.co for v in f.verts]); w=smooth(.30,.06,f.calc_area()/mx); m=mat; tt=tone+hl*w*(.5+.5*(f.normal.z>-.2))
            if top and f.normal.z>top[1]: m=top[0]
            s.face(P,m,tt,grain)
        bm.free()
    def block(s,c,size,mat,R=np.eye(3),bev=.12,jit=.05,tone=0.,chip=.0,**k):
        """chipped cut stone"""
        z=np.array(size,float)/2; b=bev*min(size); P=[]
        for i in range(8):
            g=A(*[1 if i>>a&1 else -1 for a in range(3)]); q=1.0+(2.6*s.rng.random() if s.rng.random()<chip else 0)
            for a in range(3): e=g*z-g*b*q*(np.arange(3)!=a); P.append(e)
        P=np.array(P)+s.rng.normal(0,1,(24,3))*jit*min(size); s.hull(P@np.array(R).T+np.array(c,float),mat,tone,**k)
    def crystal(s,base,axis,L,r,mat,n=6,tone=0.,tip=.34,foot=.12,sq=1.):
        ax=unit(axis); x=unit(np.cross(ax,A(.3,.9,.2))); y=np.cross(ax,x); a0=s.rng.random()*6; base=np.array(base,float); R=[]; w=s.rng.uniform(.82,1.16,n)
        for t,q in ((0,.62),(foot,.95),(1-tip,1.0),(1,.0)):
            R.append(np.array([base+ax*L*(t+(s.rng.normal(0,.03) if t==1-tip else 0))+(x*math.cos(a0+j*2*math.pi/n)+y*math.sin(a0+j*2*math.pi/n)*sq)*r*q*w[j]+(x*.12*r if t==1 else 0) for j in range(n)]))
        for i in range(3):
            for j in range(n):
                k=(j+1)%n; q=[R[i][j],R[i][k],R[i+1][k],R[i+1][j]]; q=q[:3] if i==2 else q; sh=s.rng.uniform(-.16,.20); lo=[-.10,-.02,.10,.22]; tt=[lo[i],lo[i],lo[i+1],lo[i+1]][:len(q)]; s.face(q,mat,np.array(tt)+tone+sh,ax,.6)
        s.face(R[0][::-1],mat,-.2)
    def gem(s,c,axis,r,l1,l2,mat,n=6,tone=0.,band=.18,sq=1.,side=None):
        """double pointed cut stone"""
        ax=unit(axis); x=unit(np.cross(ax,side if side is not None else A(.31,.9,.17))); y=np.cross(ax,x); c=np.array(c,float); ring=lambda z,q:np.array([c+ax*z+(x*math.cos(j*2*math.pi/n)+y*math.sin(j*2*math.pi/n)*sq)*r*q for j in range(n)])
        R=[ring(-l1,0),ring(-band*l1,1),ring(band*l2,1),ring(l2,0)]
        for i in range(3):
            for j in range(n):
                k=(j+1)%n; q=[R[i][j],R[i][k],R[i+1][k],R[i+1][j]]; q=[q[0],q[2],q[3]] if i==0 else q[:3] if i==2 else q
                s.face(q,mat,tone+[-.14,.06,.16][i]+(.14 if j%2 else -.08)+s.rng.uniform(-.06,.06),ax,.4)
    def leaf(s,p,d,n,size,mat,w=.34,tone=0.,fold=.22,droop=.15,two=True):
        """folded leaf with a full belly and a drawn-out tip"""
        p=np.array(p,float); d=unit(d); n=np.array(n,float); n=unit(n-d*n.dot(d)); b=np.cross(d,n); q=lambda x,y:p+size*(d*y+b*x-n*fold*abs(x)-n*droop*y*y)
        c=[q(0,0),q(0,.42),q(0,1)]; big=size*w>.045
        for sg in (1,-1):
            e,g=q(sg*w,.34),q(sg*w*.62,.70); L=([c[0],e,c[1]],[c[1],e,g],[c[1],g,c[2]]) if big else ([c[0],e,c[1]],[c[1],e,c[2]])
            for k,F in enumerate(L):
                F=F if sg>0 else F[::-1]; t=tone+.10+s.rng.uniform(-.05,.05)+.06*sg+.07*k; s.face(F,mat,t,d,.35)
                if two: s.face(F[::-1],mat,t-.12,d,.35)
    def sdf(s,f,lo,hi,h,tris,matf,tonef=None,sym=False,smoothit=1,flip=False,ao=1.,grain=None):
        """facetted solid from a distance field (vectorised on n x 3 arrays); matf(centres,normals)->names"""
        from skimage.measure import marching_cubes
        ax=[np.arange(l,u+h,h) for l,u in zip(lo,hi)]; G=np.stack(np.meshgrid(*ax,indexing='ij'),-1); sh=G.shape[:3]; G=G.reshape(-1,3)
        D=np.concatenate([f(G[i:i+200000]) for i in range(0,len(G),200000)]).reshape(sh); V,F,_,_=marching_cubes(D,0.,spacing=(h,)*3); V=V+np.array(lo)
        me=bpy.data.meshes.new('t'); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new('t',me); bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active=o; m=o.modifiers.new('s','SMOOTH'); m.iterations=smoothit; m.factor=.5; d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,tris/len(F)); d.use_collapse_triangulate=True
        if sym: d.use_symmetry=True; d.symmetry_axis='X'
        e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V=np.array([v.co for v in e.vertices]); F=np.array([p.vertices[:3] for p in e.polygons]); bpy.data.objects.remove(o)
        C=V[F].mean(1); N=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N/=np.linalg.norm(N,axis=1)[:,None]+1e-9
        g=f(C+N*h*.5)-f(C-N*h*.5); 
        if np.median(g)<0: F=F[:,::-1]; N=-N
        if flip: F=F[:,::-1]; N=-N
        M=matf(C,N); T=tonef(C,N) if tonef else np.zeros(len(C))
        for t,m,k in zip(F,M,T): s.face(V[t],m,k,grain,ao)
        return C,N
    # -------------------------------------------------------------- finish
    def finish(s,name,aod=1.2,rays=20,jit=.07,sky=.13,aok=.62,only=None,floor=None):
        """returns the objects: name and (if there are any glow faces) name_Glow"""
        if not s.f: return []
        rng=np.random.default_rng(5); V=[];F=[]
        for P,_,_,_,_,ly in s.f: F.append(range(len(V),len(V)+len(P))); V+=P.tolist()
        if floor is not None: e=1e3; F.append(range(len(V),len(V)+4)); V+=[[-e,-e,floor],[e,-e,floor],[e,e,floor],[-e,e,floor]]
        bvh=BVHTree.FromPolygons(V,[list(f) for f in F]); u=rng.normal(0,1,(rays,3)); u/=np.linalg.norm(u,axis=1)[:,None]; out={}; n=s.a.n
        for P,mat,tone,g,ao,ly in s.f:
            N=np.zeros(3)
            for i in range(1,len(P)-1): N+=np.cross(P[i]-P[0],P[i+1]-P[0])
            N=unit(N); c=P.mean(0); t=.52+tone+sky*N[2]+rng.normal(0,jit)*(ao if ao<1 else 1)
            if ao>0:
                w=np.where((u@N)[:,None]<0,-u,u); w=w+N*.25; vals=[]
                for p in P:
                    o=Vector(p+(c-p)*.12+N*.012*aod); occ=0.
                    for d in w:
                        h=bvh.ray_cast(o,Vector(d),aod)
                        if h[0] is not None: occ+=1-.6*h[3]/aod
                    vals.append(occ/len(w))
                t=t-aok*ao*np.array(vals)
            t=np.broadcast_to(t,(len(P),))
            if g is None or np.linalg.norm(g-N*g.dot(N))<.05:
                e=np.roll(P,-1,0)-P; g=e[np.linalg.norm(e,axis=1).argmax()]
            g=unit(g-N*np.dot(g,N)); a=P@g*s.dens; b=P@np.cross(N,g)*s.dens; a=a-a.min(); b=b-b.mean(); sp=a.max(); 
            if sp>.86: a*=.86/sp; b*=.86/sp; sp=.86
            m=np.abs(b).max(); b=b*min(1,.11/(m+1e-9)); U=.07+rng.uniform(0,.86-sp)+a; Q=np.clip(t+b,.05,.95); r,cc=s.a.cell[mat]; d=out.setdefault(ly,([],[],[],[]))
            i0=len(d[0]); d[0].extend(P.tolist()); d[1].append(tuple(range(i0,i0+len(P)))); d[2].extend(np.c_[(cc+U)/n,1-(r+1-Q)/n].tolist())
        res=[]
        for ly,(V,F,UV,_) in out.items():
            nm=name if ly=='main' else name+'_Glow' if ly=='glow' else name+'_'+ly; me=bpy.data.meshes.new(nm); me.from_pydata(V,[],F); uv=me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv',np.array(UV).ravel())
            me.polygons.foreach_set('use_smooth',[False]*len(F)); me.update(); o=bpy.data.objects.new(nm,me); bpy.context.collection.objects.link(o)
            m=o.modifiers.new('t','TRIANGULATE'); bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply({'object':o},modifier='t') if bpy.app.version<(4,0) else bpy.ops.object.modifier_apply(modifier='t')
            me.materials.append(material(s.a,any(k in ly.lower() for k in ('glow','vein','flame','crystal','rune','portal')))); res.append(o)
        return res
def material(atlas,glow=False):
    nm=atlas.name+('_Glow' if glow else ''); m=bpy.data.materials.get(nm)
    if m: return m
    m=bpy.data.materials.new(nm); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(atlas.path,check_existing=True); nt.links.new(t.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.9; b.inputs['Specular IOR Level'].default_value=.15
    if glow: nt.links.new(t.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=1.5
    return m
# distance fields
def ell(P,c,r): q=(P-np.array(c))/np.array(r,float); k=np.linalg.norm(q,axis=1); return (k-1)*min(r)
def cap(P,a,b,ra,rb):
    a,b=np.array(a,float),np.array(b,float); d=b-a; t=np.clip((P-a)@d/d.dot(d),0,1); return np.linalg.norm(P-a-t[:,None]*d,axis=1)-(ra+(rb-ra)*t)
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
def ref_marks(at=(0,0,0),d=40.):
    """three tiny tetrahedra (0, +X, +Y): the Studio builder reads scale, turn and origin of the import from them"""
    r=[]
    for n,o in (('RefO',(0,0,0)),('RefX',(d,0,0)),('RefY',(0,d,0))):
        c=A(*at)+A(*o); q=.2; V=[(c+A(*v)*q).tolist() for v in ((1,1,1),(1,-1,-1),(-1,1,-1),(-1,-1,1))]; me=bpy.data.meshes.new(n); me.from_pydata(V,[],[(0,1,2),(0,3,1),(0,2,3),(1,3,2)]); me.uv_layers.new(name='UVMap'); ob=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(ob); r.append(ob)
    return r
def export(path,objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.export_scene.fbx(filepath=path,use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
def stage(res,cam,look,lens=50,bg=(.05,.05,.09),sun=2.2,fill=.55,ortho=None,samples=20,sunrot=(48,8,-35),view='Standard'):
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.max_bounces=3; sc.cycles.use_denoising=True; sc.view_settings.view_transform=view; sc.render.resolution_x,sc.render.resolution_y=res; sc.render.threads_mode='FIXED'; sc.render.threads=3
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); co.location=cam; co.rotation_euler=(Vector(look)-Vector(cam)).to_track_quat('-Z','Y').to_euler(); c.lens=lens; c.clip_end=5000; sc.camera=co
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*bg,1); w.node_tree.nodes['Background'].inputs[1].default_value=1
    if sun:
        l=bpy.data.lights.new('s','SUN'); l.energy=sun; l.angle=.05; l.color=(1,.95,.88); lo=bpy.data.objects.new('s',l); lo.rotation_euler=[math.radians(q) for q in sunrot]; sc.collection.objects.link(lo)
        l=bpy.data.lights.new('f','SUN'); l.energy=fill; l.color=(.7,.75,1); l.use_shadow=False; lo=bpy.data.objects.new('f',l); lo.rotation_euler=(math.radians(65),0,math.radians(50)); sc.collection.objects.link(lo)
    return co
def point(p,e,col,r=.5):
    l=bpy.data.lights.new('p','POINT'); l.energy=e; l.color=col; l.shadow_soft_size=r; o=bpy.data.objects.new('p',l); o.location=p; bpy.context.scene.collection.objects.link(o)
def shoot(path): bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True)
