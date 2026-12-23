"""Beast kit: sculpt (signed distance) -> quadric-reduced planar mesh, hand-placed cages, conforming runes / moss, painted atlas.
Blender space: +Y forward, +Z up, +X right (Roblox: x, z, -y). 1 unit = 1 stud, feet on z = 0."""
import sys, os, math, json
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'..','forestkit'))
from sculpt import A,nz,smin,ell,cone,lock,raster,vnoise,saw,hexc,mir
import numpy as np, bpy, bmesh
from skimage import measure
from PIL import Image
WORK=os.environ.get('BEASTWORK','/tmp/beastart'); os.makedirs(WORK,exist_ok=True)
R=lambda s:np.array([hexc(h) for h in s.split()])
def fresh(): bpy.ops.wm.read_factory_settings(use_empty=True)
def norms(V,F): return nz(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]))
class Sdf:
    def __init__(s,sx=1.): s.items=[]; s.sx=A(1/sx,1,1)
    def add(s,f,k=.3,mirror=False,cut=False): s.items.append((f,k,mirror,cut)); return s
    def __call__(s,p):
        p=p*s.sx; d=np.full(p.shape[:-1],99.); m=p*A(-1,1,1)
        for f,k,mi,cut in s.items:
            for q in ((p,m) if mi else (p,)):
                d=-smin(-d,f(q),k) if cut else smin(d,f(q),k)
        return d
    def mesh(s,lo,hi,h,faces):
        lo,hi=A(*lo),A(*hi); n=np.ceil((hi-lo)/h).astype(int); ax=[lo[i]+h*np.arange(n[i]+1) for i in range(3)]; G=np.empty(n+1,'f')
        for i,x in enumerate(ax[0]): G[i]=s(np.stack(np.meshgrid([x],ax[1],ax[2],indexing='ij'),-1))[0]
        V,F,_,_=measure.marching_cubes(G,0.); V=V*h+lo; F=F[:,::-1]
        V,F=decim(V.astype(float),F,faces)
        c=V[F].mean(1); g=np.stack([s(c+A(*d)*.02)-s(c-A(*d)*.02) for d in np.eye(3)],-1)
        if (norms(V,F)*g).sum(1).mean()<0: F=F[:,::-1]
        return V,F.astype(int)
def decim(V,F,n):
    me=bpy.data.meshes.new('d'); me.from_pydata(V.tolist(),[],F.tolist()); bm=bmesh.new(); bm.from_mesh(me); h=np.median(np.linalg.norm(V[F[:,0]]-V[F[:,1]],axis=1)); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=h*.25); bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=h*.05); bmesh.ops.triangulate(bm,faces=bm.faces); m0=len(bm.faces); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new('d',me); bpy.context.collection.objects.link(o); m=o.modifiers.new('d','DECIMATE'); m.ratio=n/m0; m.use_collapse_triangulate=True
    e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V=np.array([v.co for v in e.vertices],float); F=np.array([p.vertices[:] for p in e.polygons]); bpy.data.objects.remove(o); return V,F
def tube(P):
    """chain of round cones through points (x,y,z,r) as one distance function"""
    P=[A(*p) for p in P]; C=[cone(a[:3],b[:3],a[3],b[3]) for a,b in zip(P,P[1:])]
    def f(p):
        d=C[0](p)
        for c in C[1:]: d=np.minimum(d,c(p))
        return d
    return f
def spl(P,n):
    """Catmull-Rom through rows of any width"""
    P=np.array(P,float); Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); o=[]
    for t in np.linspace(0,len(P)-1-1e-6,n):
        i=int(t); u=t-i; a,b,c,d=Q[i:i+4]; o.append(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3))
    return np.array(o)
def cage(pts,faces,o=(0,0,0),s=1.):
    """right half given by hand, mirrored over x. returns V,F(tris),face-group index (order of the face list)"""
    bm=bmesh.new(); vm={}; L=bm.faces.layers.int.new('g')
    def vert(k,sg):
        key=(k,sg if abs(pts[k][0])>1e-6 else 0)
        if key not in vm: p=pts[k]; vm[key]=bm.verts.new((p[0]*(sg)*s+o[0],p[1]*s+o[1],p[2]*s+o[2]))
        return vm[key]
    for sg in (1,-1):
        for i,f in enumerate(faces.split('|')): q=bm.faces.new([vert(k,sg) for k in f.split()][::sg]); q[L]=i
    bad=[e for e in bm.edges if len(e.link_faces)!=2]
    if bad:
        inv={v:k for k,v in vm.items()}; raise SystemExit('open cage '+str([(inv[e.verts[0]],inv[e.verts[1]],len(e.link_faces)) for e in bad]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.triangulate(bm,faces=bm.faces,quad_method='SHORT_EDGE'); bm.verts.index_update()
    V=np.array([v.co for v in bm.verts],float); F=np.array([[v.index for v in f.verts] for f in bm.faces]); g=np.array([f[L] for f in bm.faces]); bm.free(); return V,F,g
def hull(P):
    from scipy.spatial import ConvexHull
    P=np.array(P,float); h=ConvexHull(P); F=h.simplices.copy(); c=P.mean(0); n=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); bad=(n*(P[F].mean(1)-c)).sum(1)<0; F[bad]=F[bad][:,::-1]
    u,i=np.unique(F,return_inverse=True); return P[u],i.reshape(-1,3)
def rock(c,r,seed,n=16,rot=None,flat=.25):
    """chunky faceted stone / plate: hull of jittered points on a box-ish ellipsoid"""
    rng=np.random.default_rng(seed); q=[]
    for i in range(n):
        z=1-2*(i+.5)/n; a=i*2.39996+rng.normal(0,.25); v=A(math.sqrt(1-z*z)*math.cos(a),math.sqrt(1-z*z)*math.sin(a),z); v=v/np.abs(v).max()**(1-flat)*rng.uniform(.88,1.08); q.append(v)
    q=np.array(q)*A(*r)
    if rot is not None: q=q@rotm(*rot).T
    return hull(q+A(*c))
def rotm(x=0,y=0,z=0):
    from math import cos as c,sin as s
    X=A((1,0,0),(0,c(x),-s(x)),(0,s(x),c(x))); Y=A((c(y),0,s(y)),(0,1,0),(-s(y),0,c(y))); Z=A((c(z),-s(z),0),(s(z),c(z),0),(0,0,1)); return Z@Y@X
def loft(P,sides=6,seed=0,jit=.0,tip=True,right=(1,0,0)):
    """branch / root / claw: rows x,y,z,r[,ry]; pointed end if tip"""
    P=np.array(P,float); rng=np.random.default_rng(seed); 
    if P.shape[1]==4: P=np.c_[P,P[:,3]]
    C=P[:,:3]; T=nz(np.gradient(C,axis=0)); r=A(*right); V=[];F=[]; n=len(P)
    if abs(nz(r).dot(T[0]))>.9: r=A(0,1,0)
    for i in range(n):
        t=T[i]; e=nz(r-t*r.dot(t)); f=np.cross(t,e); r=e; ph=(i%2)*math.pi/sides
        for k in range(sides): a=2*math.pi*k/sides+ph; j=1+rng.normal(0,jit); V.append(C[i]+(e*math.cos(a)*P[i,3]+f*math.sin(a)*P[i,4])*j)
    for i in range(n-1):
        for k in range(sides):
            a,b=i*sides+k,i*sides+(k+1)%sides; c,d=a+sides,b+sides
            F+= [(a,b,d),(a,d,c)] if i%2 else [(a,b,c),(b,d,c)]
    m=len(V); V.append(C[0]-T[0]*P[0,3]*.3); V.append(C[-1]+T[-1]*(P[-1,3]*(1.6 if tip else .35)))
    for k in range(sides): F.append((m,(k+1)%sides,k)); q=(n-1)*sides; F.append((m+1,q+k,q+(k+1)%sides))
    return np.array(V),np.array(F)
def shard(a,b,n,w,th): return lock(a,b,n,w,th)
def leaf(p,d,n,L,w,fold=.25):
    """pointed folded leaf, two sided thin solid (6 tris)"""
    p,d=A(*p),nz(A(*d)); n=A(*n); n=nz(n-d*n.dot(d)+1e-6); s=np.cross(d,n); m=p+d*L*.42
    V=np.array([p,m+s*w*.5+n*w*fold,p+d*L-n*L*.12,m-s*w*.5+n*w*fold,m-n*w*.10]); F=np.array([(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,1),(1,3,2)])
    c=V.mean(0); q=V[F]; m2=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]); bad=(m2*(q.mean(1)-c)).sum(1)<0; F[bad]=F[bad][:,::-1]; return V,F
def shell(V,F,sel,th,drop=0.,seed=0,sub=False):
    """thick patch grown on top of chosen faces (moss): offset copy + skirt down to the skin"""
    f=F[sel]; n=norms(V,F); vn=np.zeros_like(V); [np.add.at(vn,F[:,k],n) for k in range(3)]; vn=nz(vn); u,i=np.unique(f,return_inverse=True); f=i.reshape(-1,3); m=len(u); rng=np.random.default_rng(seed)
    E={}
    for t in f:
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): E[(a,b)]=E.get((a,b),0)+1
    rim=[(a,b) for a,b in E if (b,a) not in E]; isrim=np.zeros(m,bool); 
    for a,b in rim: isrim[a]=isrim[b]=True
    k=np.where(isrim,.55,1.)*rng.uniform(.75,1.25,m); top=V[u]+vn[u]*(th*k)[:,None]; bot=V[u]-vn[u]*.12; bot[:,2]-=drop*isrim*rng.uniform(.2,1,m)
    return np.vstack([top,bot]),np.array([*f.tolist(),*[t for a,b in rim for t in ((a,m+a,b),(b,m+a,m+b))]])
def stroke(P,w):
    """2D polyline -> shapely polygon of width w (mitred, square ends cut to points)"""
    from shapely.geometry import LineString
    return LineString(P).buffer(w/2,cap_style=2,join_style=2,mitre_limit=3)
def glyph(lines,w):
    from shapely.ops import unary_union
    return unary_union([stroke(l,w) for l in lines])
def decal(V,F,poly,o,ux,uy,lift=.05,depth=2.5):
    """lay a 2D polygon (shapely) on the mesh along -(ux x uy): exact clip on every facing triangle, pushed out by lift; has a thin rim"""
    from shapely.geometry import Polygon
    from shapely.ops import triangulate
    o,ux,uy=A(*o),nz(A(*ux)),A(*uy); uy=nz(uy-ux*uy.dot(ux)); w=np.cross(ux,uy); n=norms(V,F); vn=np.zeros_like(V); [np.add.at(vn,F[:,k],n) for k in range(3)]; vn=nz(vn)
    q=V-o; X=np.c_[q@ux,q@uy]; Z=q@w; OV=[];OF=[]
    x0,y0,x1,y1=poly.bounds; T=X[F]; ok=(n@w>.12)&(np.abs(Z[F].mean(1))<depth)&(T[...,0].max(1)>x0)&(T[...,0].min(1)<x1)&(T[...,1].max(1)>y0)&(T[...,1].min(1)<y1)
    for i in np.where(ok)[0]:
        t=Polygon(X[F[i]]); 
        if t.area<1e-6: continue
        c=t.intersection(poly); G=[g for g in getattr(c,'geoms',[c]) if g.geom_type=='Polygon' and g.area>1e-4]
        a,b,d=X[F[i]]; M=np.linalg.inv(np.c_[b-a,d-a])
        for g in G:
            import mapbox_earcut as me
            r=[np.array(g.exterior.coords)[:-1],*[np.array(h.coords)[:-1] for h in g.interiors]]; pts=np.vstack(r); tri=me.triangulate_float64(pts,np.cumsum([len(k) for k in r]).astype('u4')).reshape(-1,3)
            uv=(pts-a)@M.T; bc=np.c_[1-uv.sum(1),uv]; P=bc@V[F[i]]+nz(bc@vn[F[i]])*lift; m=sum(len(v) for v in OV); OV.append(P); q3=P[tri]; nn=np.cross(q3[:,1]-q3[:,0],q3[:,2]-q3[:,0]); fl=nn@n[i]<0; tri=tri.copy(); tri[fl]=tri[fl][:,::-1]; OF.append(tri+m)
    if not OV: raise SystemExit('decal missed')
    V2,F2=np.vstack(OV),np.vstack(OF); key=np.round(V2,3); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); F2=inv.reshape(-1)[F2]; F2=F2[(F2[:,0]!=F2[:,1])&(F2[:,1]!=F2[:,2])&(F2[:,0]!=F2[:,2])]; return V2[ix],F2
class Grid:
    """a sampled distance field (fast occlusion lookups)"""
    def __init__(s,f,lo,hi,h):
        s.lo=A(*lo); s.h=h; n=np.ceil((A(*hi)-s.lo)/h).astype(int); ax=[s.lo[i]+h*np.arange(n[i]+1) for i in range(3)]; s.G=np.empty(n+1,'f')
        for i,x in enumerate(ax[0]): s.G[i]=f(np.stack(np.meshgrid([x],ax[1],ax[2],indexing='ij'),-1))[0]
    def __call__(s,p):
        from scipy.ndimage import map_coordinates
        return map_coordinates(s.G,((p-s.lo)/s.h).reshape(-1,3).T,order=1,mode='nearest').reshape(p.shape[:-1])
class Beast:
    def __init__(s,name): s.name=name; s.P={}; s.J={}; s.G={}; s.occ=[]; s.tex={}
    def part(s,k,pivot=(0,0,0),parent=None,group='A'): s.P[k]=[]; s.J[k]=(tuple(map(float,pivot)),parent); s.G[k]=group; return k
    def add(s,k,vf,tag,mirror=False):
        V,F=vf[0],vf[1]; tag=np.full(len(F),tag) if np.isscalar(tag) else np.asarray(tag); s.P[k].append((V,F,tag))
        if mirror: v,f=mir(V,F); s.P[k].append((v,f,tag))
    def joined(s,k):
        V=[];F=[];T=[];n=0
        for v,f,t in s.P[k]: V.append(v);F.append(f+n);T.append(t);n+=len(v)
        return np.vstack(V),np.vstack(F),np.concatenate(T)
    def build(s,colour,boost=None,size=1024,solid=(),light=None,ss=2):
        """colour(P,C,N,tag,part)->(ramp k,3,3),(flat),(emit tint or None)"""
        fresh(); groups={}
        for k in s.P: groups.setdefault(s.G[k],[]).append(k)
        info={}
        for g,ks in groups.items():
            V=[];F=[];T=[];W=[];n=0
            for i,k in enumerate(ks): v,f,t=s.joined(k); V.append(v);F.append(f+n);T.append(t);W.append(np.full(len(f),i));n+=len(v)
            V,F,T,W=np.vstack(V),np.vstack(F),np.concatenate(T),np.concatenate(W); a=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1); ok=a>1e-6; F,T,W=F[ok],T[ok],W[ok]
            if g not in solid:
                uv=unwrapall(V,F,(lambda c,k,t:1.) if boost is None else boost,T,[ks[i] for i in W]); pth=f'{WORK}/{s.name}_{g}.png'
                paint(pth,V,F,T,np.array([ks[i] for i in W]),uv,s.occ,colour,size,ss)
                mat=material(f'{s.name}_{g}',pth)
            else: uv=np.zeros((len(F),3,2)); mat=material(f'{s.name}_{g}',None,solid[g])
            for i,k in enumerate(ks):
                m=W==i; f=F[m]; u,inv=np.unique(f,return_inverse=True); me=bpy.data.meshes.new(f'{s.name}_{k}'); me.from_pydata(V[u].tolist(),[],inv.reshape(-1,3).tolist()); 
                if len(me.polygons)!=m.sum(): raise SystemExit('dup faces')
                L=me.uv_layers.new(name='UV'); L.data.foreach_set('uv',uv[m].reshape(-1).astype('f')); me.materials.append(mat); o=bpy.data.objects.new(f'{s.name}_{k}',me); bpy.context.collection.objects.link(o)
                pv,pa=s.J[k]; info[k]=dict(pivot=pv,parent=pa,lo=V[u].min(0).tolist(),hi=V[u].max(0).tolist(),tris=int(m.sum()),group=g)
        json.dump(info,open(f'{WORK}/{s.name}.json','w')); bpy.ops.wm.save_as_mainfile(filepath=f'{WORK}/{s.name}.blend',compress=False)
        for k,i in info.items(): print(f"{s.name} {k:9s} {i['tris']:6d} {np.round(np.array(i['hi'])-i['lo'],1)}")
        lo=np.min([i['lo'] for i in info.values()],0); hi=np.max([i['hi'] for i in info.values()],0); print('TOTAL',sum(i['tris'] for i in info.values()),np.round(lo,1),np.round(hi,1))
def unwrapall(V,F,boost,T,W):
    me=bpy.data.meshes.new('u'); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new('u',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.0,area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
    u=np.empty(len(F)*6,'f'); me.uv_layers.active.data.foreach_get('uv',u); u=u.reshape(-1,3,2)
    par=np.arange(len(F))                 # islands: faces sharing an edge with the same uv
    def fd(i):
        while par[i]!=i: par[i]=par[par[i]]; i=par[i]
        return i
    E={}
    for i,t in enumerate(F):
        for e in range(3):
            a,b=t[e],t[(e+1)%3]; ua,ub=u[i,e],u[i,(e+1)%3]; k=(min(a,b),max(a,b)); q=(ua,ub) if a<b else (ub,ua)
            if k in E:
                j,p=E[k]
                if abs(p[0]-q[0]).max()<1e-5 and abs(p[1]-q[1]).max()<1e-5: par[fd(i)]=fd(j)
            else: E[k]=(i,q)
    root=np.array([fd(i) for i in range(len(F))]); c=V[F].mean(1); k=np.array([boost(c[i],W[i],T[i]) for i in range(len(F))]); a3=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1); d1,d2=u[:,1]-u[:,0],u[:,2]-u[:,0]; a2=np.abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])
    for r in np.unique(root): m=root==r; u[m]*=k[m].mean()*math.sqrt(a3[m].sum()/max(a2[m].sum(),1e-12))
    me.uv_layers.active.data.foreach_set('uv',u.reshape(-1)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.004,rotate=True,shape_method='CONVEX'); bpy.ops.object.mode_set(mode='OBJECT')
    u=np.empty(len(F)*6,'f'); me.uv_layers.active.data.foreach_get('uv',u); bpy.data.objects.remove(o); u=u.reshape(-1,3,2); u=(u-u.min((0,1)))/(u.max()-u.min())*.995+.002; return u
def paint(pth,V,F,tag,part,uv,occ,colour,size,ss):
    S=size*ss; fid,bc=raster(uv,S,3*ss); m=fid>=0; f=fid[m]; B=bc[m]; T=V[F]; FN=norms(V,F); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); rng=np.random.default_rng(3); C0=T.mean(1); jit=rng.normal(0,.10,len(F)).clip(-.18,.18); gd=nz(rng.normal(0,1,(len(F),3))); sz=np.sqrt(ar)
    H=np.stack([ar/np.linalg.norm(T[:,2]-T[:,1],axis=1),ar/np.linalg.norm(T[:,0]-T[:,2],axis=1),ar/np.linalg.norm(T[:,1]-T[:,0],axis=1)],1); C=np.empty((len(f),3),'f'); big=V.max()-V.min(); e0=big*.0016
    for a in range(0,len(f),300000):
        g=f[a:a+300000]; bb=B[a:a+300000]; P=(T[g]*bb[...,None]).sum(1); N=FN[g]; r=colour(P,C0[g],N,tag[g],part[g]); ramp,flat,glow=r[:3]
        d=np.min([o(P+N*big*.012) for o in occ],0)/(big*.012); d2=np.min([o(P+N*big*.035) for o in occ],0)/(big*.035); ao=np.clip(d,0,1)*.45+np.clip(d2,0,1)*.55; ao=np.clip(ao,.25,1); ao=np.where(r[3],1.,ao) if len(r)>3 else ao
        t=.50+.20*N[:,2]+.07*N[:,1]+jit[g]+.10*((P-C0[g])*gd[g]).sum(1)/(sz[g]+1e-6)-.42*(1-ao)+.05*(vnoise(P,big*.03,3)-.5)
        edge=(np.clip(bb,0,1)*H[g]).min(1); t=np.clip(t+.07*np.exp(-(edge/e0)**2),0,1)[:,None]
        c=np.where(t<.5,ramp[:,0]+(ramp[:,1]-ramp[:,0])*t*2,ramp[:,1]+(ramp[:,2]-ramp[:,1])*(t*2-1)); c=np.where(flat[:,None]>0,ramp[:,1],c)
        if glow is not None: c=c*(1-glow[0][:,None])+glow[1]*glow[0][:,None]
        C[a:a+300000]=c
    im=np.zeros((S,S,3),'f'); im[m]=C; im[~m]=np.median(C,0); im=im.reshape(size,ss,size,ss,3).mean((1,3)); Image.fromarray((np.clip(im,0,1)*255).astype('uint8')[::-1]).save(pth); print('painted',pth,round(m.mean(),2))
def material(name,pth,col=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=1.; b.inputs['Specular IOR Level'].default_value=0.
    if pth: tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=bpy.data.images.load(pth); nt.links.new(tx.outputs[0],b.inputs['Base Color'])
    else:
        c=hexc(col); c=np.where(c<.04045,c/12.92,((c+.055)/1.055)**2.4); b.inputs['Base Color'].default_value=(*c,1); b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=.9
    return m
