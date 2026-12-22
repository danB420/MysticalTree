"""Creature sculpting kit v2: signed-distance sculpt -> clean planar low-poly mesh -> painted texture (markings, eyes, facet light).
Blender space: +Y forward, +Z up, +X right; 1 unit = 1 stud, feet on z = 0."""
import sys, math; sys.path.insert(0,'/tmp/bl')
import numpy as np, bpy, bmesh
from skimage import measure
from PIL import Image
OUT='/tmp/bl/c2'
A=lambda *a: np.array(a,float)
nz=lambda a: a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-9)
def smin(a,b,k):
    h=np.clip(k-np.abs(a-b),0,None)/k; return np.minimum(a,b)-h*h*k*.25
def ell(c,r,rot=0.):                      # ellipsoid, rot = pitch about X
    c=A(*c); r=A(*r); ca,sa=math.cos(rot),math.sin(rot)
    def f(p):
        q=p-c; y=q[...,1]*ca+q[...,2]*sa; z=-q[...,1]*sa+q[...,2]*ca; q=np.stack([q[...,0],y,z],-1)
        k0=np.linalg.norm(q/r,axis=-1); k1=np.linalg.norm(q/(r*r),axis=-1); return k0*(k0-1)/(k1+1e-9)
    return f
def cone(a,b,ra,rb,sx=1.):                # round cone; sx squeezes it across X round its own axis
    a,b=A(*a),A(*b); d=b-a; L=d.dot(d)
    def f(p):
        q=p-a; t=np.clip((q@d)/L,0,1); w=q-t[...,None]*d
        if sx!=1.: w=w*A(1/sx,1,1)
        return (np.linalg.norm(w,axis=-1)-(ra+(rb-ra)*t))*min(1,sx)
    return f
def blade(a,b,n,w,th,bow=.15):            # fur lock: flat pointed shard from a to b, n = its face normal
    a,b=A(*a),A(*b); d=b-a; L=np.linalg.norm(d); d=d/L; n=nz(A(*n)-d*A(*n).dot(d)); s=np.cross(d,n)
    def f(p):
        q=p-a; t=q@d/L; tc=np.clip(t,0,1); wid=w*np.where(tc<.35,.75+.25*tc/.35,(1-tc)/.65)+.004; thk=th*np.where(tc<.35,1,(1-tc)/.65)+.004
        u=q@s; h=q@n-bow*L*0-bow*(4*tc*(1-tc))*th*2; e=np.sqrt((u/wid)**2+(h/thk)**2); dl=np.maximum(np.maximum(-t,t-1)*L,0)
        return np.maximum((e-1)*np.minimum(wid,thk),dl)*.8
    return f
class Sculpt:
    def __init__(s): s.items=[]
    def add(s,f,k=.12,mirror=False): s.items.append((f,k,mirror)); return s
    def sdf(s,p):
        d=np.full(p.shape[:-1],9.); m=p*A(-1,1,1)
        for f,k,mir in s.items:
            d=smin(d,f(p),k)
            if mir: d=smin(d,f(m),k)
        return d
    def mesh(s,lo,hi,h,faces,density=None):
        lo,hi=A(*lo),A(*hi); n=np.ceil((hi-lo)/h).astype(int); n[0]+=n[0]%2; ax=[lo[i]+h*np.arange(n[i]+1) for i in range(3)]
        G=np.empty(n+1,'f')
        for i,x in enumerate(ax[0]): G[i]=s.sdf(np.stack(np.meshgrid([x],ax[1],ax[2],indexing='ij'),-1))[0]
        V,F,_,_=measure.marching_cubes(G,0.); V=V*h+lo; F=F[:,::-1]
        
        import pyvista as pv, pyacvd
        w=(density(V) if density else np.ones(len(V))).astype('f8')
        c=pyacvd.Clustering(pv.PolyData(V,np.hstack([np.full((len(F),1),3),F]).astype(int)),weights=w**4 if False else w)
        c.cluster(faces//2,maxiter=200); r=c.create_mesh(); V=np.array(r.points,float); F=np.array(r.faces).reshape(-1,4)[:,1:]
        for _ in range(3):                    # pull the corners back onto the sculpt (clustering shrinks it)
            e=.01; g=np.stack([s.sdf(V+A(*d)*e)-s.sdf(V-A(*d)*e) for d in np.eye(3)],-1); V=V-nz(g)*s.sdf(V)[:,None]
        T=V[F]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); g=np.stack([s.sdf(T.mean(1)+A(*d)*.01)-s.sdf(T.mean(1)-A(*d)*.01) for d in np.eye(3)],-1)
        bad=(n*g).sum(1)<0; F[bad]=F[bad][:,::-1]; return V,F
def lock(a,b,n,w,th,bow=.10):
    """solid fur lock: pointed shard a->b, n = outward side"""
    a,b=A(*a),A(*b); d=b-a; L=np.linalg.norm(d); d=d/L; n=nz(A(*n)-d*A(*n).dot(d)); s=np.cross(d,n); V=[]
    for t,k in ((0,.75),(.42,1.)): c=a+d*L*t+n*bow*L*4*t*(1-t); V+=[c+s*w*k,c+n*th*k,c-s*w*k,c-n*th*k*.6]
    V.append(b); F=[]
    for i in range(4): j=(i+1)%4; F+=[(i,j,4+j),(i,4+j,4+i),(4+i,4+j,8)]
    V=np.array(V); F=np.array(F); T=V[F]; m=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); bad=(m*(T.mean(1)-(a+d*L*.35))).sum(1)<0; F[bad]=F[bad][:,::-1]; return V,F
def ear(base,tip,w,face,cup=.32,th=.07,bend=.0,rows=5,cols=6,prof=(.94,1.,.86,.64,.36,.0)):
    """cupped ear shell; returns V,F,inner mask"""
    p,t=A(*base),A(*tip); d=t-p; f=nz(A(*face)-d*A(*face).dot(d)/d.dot(d)); s=nz(np.cross(d,f)); V=[];F=[];I=[]
    tv=np.linspace(0,1,len(prof))
    for side in (0,1):
        for i,v in enumerate(tv):
            for j in range(cols+1):
                u=j/cols*2-1; hw=w*.5*prof[i]; c=cup*w*prof[i]*(1-u*u); q=p+d*v-f*(c-(0 if side else 0))+s*u*hw+f*bend*4*v*(1-v)*w
                if side: q=q+f*th*(1-abs(u)**3)*(1-v**4)
                V.append(q)
    R=len(prof); C=cols+1
    for side in (0,1):
        for i in range(R-1):
            for j in range(cols):
                a=side*R*C+i*C+j; b,c,e=a+1,a+C+1,a+C; T=[(a,b,c),(a,c,e)] if (i+j)%2 else [(a,b,e),(b,c,e)]
                for t_ in T: F.append(t_ if side else t_[::-1]); I.append(side)
    V=np.array(V); F=np.array(F); I=np.array(I)
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); ok=np.linalg.norm(n,axis=1)>1e-7
    if n[I==1].sum(0).dot(f)<0: F=F[:,::-1]
    return V,F[ok],I[ok]
def mir(V,F): return V*A(-1,1,1),F[:,::-1]
def join(L):
    V=[];F=[];T=[];n=0
    for v,f,t in L: V.append(v);F.append(f+n);T.append(np.full(len(f),t) if np.isscalar(t) else t);n+=len(v)
    return np.concatenate(V),np.concatenate(F),np.concatenate(T)
def unwrap(name,V,F,boost):
    """boost: f(face centres)->uv scale per face. Returns object, uv (faces,3,2)"""
    me=bpy.data.meshes.new(name); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.004,area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
    bm=bmesh.new(); bm.from_mesh(me); uv=bm.loops.layers.uv.verify(); bm.faces.ensure_lookup_table(); seen=set()
    for f0 in bm.faces:                   # scale each island by its mean boost
        if f0.index in seen: continue
        st=[f0]; isl=[]; seen.add(f0.index)
        while st:
            f=st.pop(); isl.append(f)
            for l in f.loops:
                l2=l.link_loop_radial_next
                if l2 is l or l2.face.index in seen: continue
                if (l[uv].uv-l2.link_loop_next[uv].uv).length<1e-5 and (l.link_loop_next[uv].uv-l2[uv].uv).length<1e-5: seen.add(l2.face.index); st.append(l2.face)
        k=np.mean([boost(A(*f.calc_center_median())) for f in isl])
        for f in isl:
            for l in f.loops: l[uv].uv*=k
    bm.to_mesh(me); bm.free()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.006); bpy.ops.object.mode_set(mode='OBJECT')
    u=np.empty(len(me.loops)*2,'f'); me.uv_layers.active.data.foreach_get('uv',u); return o,u.reshape(-1,3,2)
def raster(uv,size,pad=3):
    """texel -> face id, barycentrics (padded past the edges)"""
    fid=np.full((size,size),-1,int); bc=np.zeros((size,size,3),'f'); best=np.full((size,size),1e9,'f'); P=uv*size
    for i,t in enumerate(P):
        x0,y0=np.maximum(np.floor(t.min(0)-pad),0).astype(int); x1,y1=np.minimum(np.ceil(t.max(0)+pad),size-1).astype(int)
        X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5); a,b,c=t; D=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(D)<1e-9: continue
        w1=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/D; w2=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/D; w0=1-w1-w2
        hs=[abs(D)/(np.linalg.norm(e)+1e-9) for e in (c-b,a-c,b-a)]; out=np.maximum(np.maximum(-w0*hs[0],-w1*hs[1]),-w2*hs[2])   # px outside
        s=(slice(y0,y1+1),slice(x0,x1+1)); m=(out<pad)&(np.maximum(out,0)<best[s]); best[s][m]=np.maximum(out,0)[m]; fid[s][m]=i; bc[s][m]=np.stack([w0,w1,w2],-1)[m]
    return fid,bc
def hexc(h): return A(*[int(h[i:i+2],16) for i in (0,2,4)])/255
def vnoise(p,s,seed=0):                   # cheap smooth 3D value noise 0..1
    q=p/s+seed*17.3; i=np.floor(q).astype(int); f=q-i; f=f*f*(3-2*f); r=0
    for dx in (0,1):
        for dy in (0,1):
            for dz in (0,1):
                h=(np.sin((i[...,0]+dx)*127.1+(i[...,1]+dy)*311.7+(i[...,2]+dz)*74.7+seed)*43758.5453)%1
                r=r+h*np.where(dx,f[...,0],1-f[...,0])*np.where(dy,f[...,1],1-f[...,1])*np.where(dz,f[...,2],1-f[...,2])
    return r
def saw(x): return 2*np.abs(x-np.floor(x)-.5)    # 0..1 zigzag for ragged fur edges
def planes(V,F,k,scale,seed=1):
    """group faces into broad flat planes (the hand-cut look); scale(centres)->local plane size"""
    from scipy.cluster.vq import kmeans2
    T=V[F]; c=T.mean(1); n=nz(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); X=np.concatenate([c/scale(c)[:,None],n*1.15],1); rng=np.random.default_rng(seed)
    side=np.where(c[:,0]<0,-1.,1.); X[:,0]=np.abs(X[:,0]); X[:,3]*=side                # mirrored planes
    _,l=kmeans2(X,X[rng.choice(len(X),k,replace=False)],iter=25,minit='matrix',seed=seed); return l*2+(side>0)
def paint(name,V,F,tag,uv,sculpt,colour,size=1024,seed=1,plane=None,ss=2):
    """colour(P,N,tag)->(ramp,flat). Plane light, occlusion and bright plane edges are baked; painted at ss x size."""
    S=size*ss; fid,bc=raster(uv,S,3*ss); m=fid>=0; f=fid[m]; B=bc[m]; T=V[F]; FN=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar=np.linalg.norm(FN,axis=1); rng=np.random.default_rng(seed)
    if plane is None: plane=np.arange(len(F))
    pn=np.zeros((plane.max()+1,3)); np.add.at(pn,plane,FN); PN=nz(pn)[plane]; FN=nz(FN); jit=rng.normal(0,.085,plane.max()//2+1)[plane//2]
    H=np.stack([ar/np.linalg.norm(T[:,2]-T[:,1],axis=1),ar/np.linalg.norm(T[:,0]-T[:,2],axis=1),ar/np.linalg.norm(T[:,1]-T[:,0],axis=1)],1)
    key=np.round(V*1e4).astype(int); _,vid=np.unique(key,axis=0,return_inverse=True); vid=vid.reshape(-1); E={}
    for i,t in enumerate(vid[F]):
        for e in range(3): E.setdefault(tuple(sorted((t[(e+1)%3],t[(e+2)%3]))),[]).append((i,e))
    for l in E.values():                  # only borders between planes count as edges
        if len(l)==2 and plane[l[0][0]]==plane[l[1][0]]:
            for i,e in l: H[i,e]=9
    C=np.empty((len(f),3),'f')
    for a in range(0,len(f),400000):
        g=f[a:a+400000]; bb=B[a:a+400000]; P=(T[g]*bb[...,None]).sum(1); N=PN[g]
        ramp,flat=colour(P,FN[g],tag[g]); Q=P+FN[g]*0
        occ=np.clip(sculpt.sdf(Q+FN[g]*.22)/.22,0,1)*.6+np.clip(sculpt.sdf(Q+FN[g]*.6)/.6,0,1)*.4
        t=.52+.25*N[:,2]+.06*N[:,1]+jit[g]+.05*(vnoise(P,.16,3)-.5)+.03*(vnoise(P*A(1,.4,.4),.05,5)-.5)-.34*(1-occ)
        edge=(np.clip(bb,0,1)*H[g]+(H[g]>8)*9).min(1); t=np.clip(t+.06*np.exp(-(edge/.016)**2),0,1)[:,None]
        c=np.where(t<.5,ramp[:,0]+(ramp[:,1]-ramp[:,0])*t*2,ramp[:,1]+(ramp[:,2]-ramp[:,1])*(t*2-1)); C[a:a+400000]=np.where(flat[:,None]>0,ramp[:,1],c)
    im=np.zeros((S,S,3),'f'); im[m]=C; im[~m]=C.mean(0); im=im.reshape(size,ss,size,ss,3).mean((1,3)); pth=f'{OUT}/{name}.png'; Image.fromarray((np.clip(im,0,1)*255).astype('uint8')[::-1]).save(pth); return pth
def finish(name,o,pth):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=bpy.data.images.load(pth); b=nt.nodes['Principled BSDF']; nt.links.new(tx.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.95; b.inputs['Specular IOR Level'].default_value=.1
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-4)
    for f in bm.faces: f.smooth=True
    for e in bm.edges: e.smooth=len(e.link_faces)==2 and e.calc_face_angle(9)<math.radians(38)
    bm.to_mesh(o.data); bm.free(); o.data.materials.clear(); o.data.materials.append(m); o.name=name; bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{name}.blend')
