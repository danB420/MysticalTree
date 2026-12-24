"""Foxcat head, hand-placed planes (half model, mirrored). Head frame: x right, y = 0 at the nose going back, z = 0 under the jaw, crown 1.15."""
from sculpt import *
HP=dict(N=(0,.085,.345),NB=(0,.065,.25),L=(0,.02,.165),CH=(0,-.04,.075),J=(0,-.36,.0),JB=(0,-.70,.02),B1=(0,-.09,.45),B2=(0,-.185,.60),F=(0,-.25,.84),CF=(0,-.42,1.06),CR=(0,-.70,1.15),BT=(0,-1.02,1.04),BM=(0,-1.20,.70),NP=(0,-1.10,.28),
 ns=(.075,.04,.32),mt=(.12,-.11,.42),mb=(.18,-.06,.235),mc=(.145,-.09,.095),js=(.30,-.42,.05),bi=(.145,-.235,.665),ei=(.165,-.215,.47),eo=(.475,-.47,.60),ue=(.36,-.335,.375),bo=(.40,-.41,.80),te=(.535,-.68,.62),
 csf=(.235,-.42,1.0),cs=(.29,-.72,1.08),st=(.45,-.74,.88),ck=(.50,-.52,.335),T1=(.86,-.92,.43),nt=(.62,-.78,.315),T2=(.735,-.86,.20),bs=(.47,-1.02,.60),bts=(.28,-1.02,.95),bl=(.42,-1.0,.22),jbs=(.36,-.76,.055))
HF='N ns NB|N B1 mt ns|ns mt mb|ns mb NB|NB mb L|L mb mc|L mc CH|CH mc js J|B1 B2 bi|B1 bi ei|B1 ei mt|mt ei ue|mt ue mb|mb ue ck|mb ck js|mb js mc|ei bi bo eo ue|ue eo ck|eo bo te|eo te ck|B2 F bi|F csf bi|bi csf bo|F CF csf|CF CR cs csf|bo csf st|csf cs st|bo st te|ck te T1|ck T1 nt|ck nt T2|ck T2 js|js T2 jbs|js jbs JB J|te st bs|te bs T1|T1 bs bl|T1 bl nt|nt bl T2|T2 bl jbs|st cs bts|st bts bs|CR BT bts cs|BT BM bs bts|BM NP bl bs|NP JB jbs bl'
def head(cuts=1,smooth=.55):
    """-> V, F, plane id per face (head frame)"""
    bm=bmesh.new(); vm={}
    def vert(k,s):
        key=(k,s if abs(HP[k][0])>1e-6 else 0)
        if key not in vm: vm[key]=bm.verts.new((HP[k][0]*(s or 1),HP[k][1],HP[k][2]))
        return vm[key]
    lay=bm.faces.layers.int.new('pl')
    for s in (1,-1):
        for i,f in enumerate(HF.split('|')): q=bm.faces.new([vert(k,s) for k in f.split()][::s]); q[lay]=i*2+(s>0)
    assert all(len(e.link_faces)==2 for e in bm.edges),[(tuple(e.verts[0].co),tuple(e.verts[1].co)) for e in bm.edges if len(e.link_faces)!=2]
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.triangulate(bm,faces=bm.faces)
    P=np.array([v.co for v in bm.verts]); tips=[tuple(np.round(HP[k],3)) for k in ('T1','T2')]
    if cuts: bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=cuts,use_grid_fill=True,smooth=0); 
    if cuts and smooth:                    # round the skull a little, keep corners, tips and the flat eye planes
        co={v:v.co.copy() for v in bm.verts}
        for v in bm.verts:
            if (abs(round(abs(v.co.x),3)),round(v.co.y,3),round(v.co.z,3)) in tips: continue
            m=sum((e.other_vert(v).co for e in v.link_edges),v.co*0)/len(v.link_edges); co[v]=v.co.lerp(m,.28*smooth)
        for v,c in co.items(): v.co=c
    bmesh.ops.triangulate(bm,faces=bm.faces); bm.verts.index_update(); V=np.array([v.co for v in bm.verts]); F=np.array([[v.index for v in f.verts] for f in bm.faces]); pl=np.array([f[lay] for f in bm.faces]); bm.free(); return V,F,pl
def foxear():
    """right ear -> V,F,kind (0 shell, 1 rim, 2 inside)"""
    O=[(.20,-.02),(.36,.20),(.55,.42),(.98,.84),(.93,.42),(.86,.06),(.50,-.50)]; pos=lambda x,z,d: A(x,-.60-.34*(x-.2)-.12*z,1.12+z)-nz(A(.36,1,.08))*d
    c=A(.62,.02); V=[pos(x,z,0) for x,z in O]; q=[(.33,-.03),(.44,.14),(.59,.34),(.90,.70),(.85,.36),(.78,.07),(.52,-.32)]; V+=[pos(x,z,.10) for x,z in q]
    V+=[pos(.62,.0,.20),pos(.72,.34,.17),pos(.52,-.10,.36),pos(.68,.22,.33),pos(.82,.55,.20)]; F=[];K=[]
    for i in range(7):
        j=(i+1)%7; F+=[(i,j,7+j),(i,7+j,7+i)]; K+=[1,1]
    for t in ((7,8,14),(8,9,15),(8,15,14),(9,10,15),(10,11,15),(11,12,15),(12,14,15),(12,13,14),(13,7,14)): F.append(t); K.append(2)
    for t in ((0,1,16),(1,17,16),(1,2,17),(2,18,17),(2,3,18),(3,4,18),(4,17,18),(4,5,17),(5,16,17),(5,6,16),(6,0,16)): F.append(t); K.append(0)
    V=np.array(V); F=np.array(F); K=np.array(K); f=nz(A(.36,1,.08)); n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); s=n@f; bad=np.where(K==0,s>0,s<0); F[bad]=F[bad][:,::-1]; return V,F,K
