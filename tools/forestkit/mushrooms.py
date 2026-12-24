"""Glowing mushrooms: six shapes sharing one UV layout; one painted colour map per colour plus one glow mask.
Run with Blender's Python: mushrooms.py paint | build"""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T
OUT='/tmp/bl/mush'; import os; os.makedirs(OUT,exist_ok=True)
CELL={'cap':(0,0),'gill':(1,0),'stem':(0,1),'cup':(1,1)}   # column,row of a 2x2 sheet
# deep, body, light, core (the brightest, almost white)
COL={'Cyan':('1450a8','2f9cf0','86dcff','eaffff'),'Violet':('4a2aa4','8a5cf0','c4a2ff','f8efff'),'Pink':('8c2482','e455c0','ff9ee0','fff0fa'),
     'Teal':('0e6a70','22b8a4','84f2d0','efffef'),'Amber':('a8481c','f09038','ffd080','fffbe2')}
def paint():
    """v runs rim/base (0) to crown/top (1); u runs round the mushroom"""
    from PIL import Image, ImageFilter
    S=512; y,x=np.mgrid[0:S,0:S]/S; v=1-y; rng=np.random.default_rng(7); val=np.zeros((2*S,2*S)); glow=np.zeros((2*S,2*S))
    per=lambda n,seed:(lambda r:sum(r.uniform(.3,1)*np.sin(2*np.pi*(x*k+r.random())) for k in range(1,n)))(np.random.default_rng(seed))
    # cap: light gathers at the rim and in winding veins, round spots near the crown
    vein=np.zeros((S,S))
    for i in range(14):
        c=(i+rng.uniform(-.2,.2))/14; wob=.018*np.sin(v*9+i*2)+.010*np.sin(v*23+i); d=np.abs((x-c-wob+.5)%1-.5); vein=np.maximum(vein,np.exp(-(d/(.006+.006*(1-v)))**2)*smooth(1.0,.55,v)); vein=np.maximum(vein,.45*np.exp(-(d/.03)**2)*smooth(1,.4,v))
        if i%2: d2=np.abs((x-c-wob-.05*smooth(.62,.1,v)+.5)%1-.5); vein=np.maximum(vein,.8*np.exp(-(d2/.007)**2)*smooth(.62,.5,v))
    spots=np.zeros((S,S))
    for _ in range(26):
        cx,cy=rng.random(),rng.uniform(.30,.92); r=rng.uniform(.018,.042); q=np.hypot(((x-cx+.5)%1-.5),(v-cy)*.62)/r; spots=np.maximum(spots,smooth(1.15,.75,q))
    cap=.30+.18*smooth(.3,1,v)+.42*smooth(.30,.0,v)+.5*vein+.02*per(9,1); cap=np.maximum(cap,spots*.93)
    # gills: bright blades, brightest against the stem
    g=.5+.5*np.sin(2*np.pi*x*30); gill=.42+.38*g+.28*smooth(.3,1,v)
    stem=.38+.30*smooth(.45,1,v)+.12*smooth(.25,0,v)+.16*(.5+.5*np.sin(2*np.pi*x*9+3*np.sin(v*5)))*smooth(0,.6,v)
    cup=.40+.55*smooth(.5,1,v)+.22*(.5+.5*np.sin(2*np.pi*x*22+2*np.sin(v*6)))
    for k,a,e in (('cap',cap,.35+.65*np.clip((cap-.25)/.6,0,1)),('gill',gill,.55+.45*gill),('stem',stem,.18+.75*np.clip((stem-.3)/.6,0,1)),('cup',cup,.35+.65*cup)):
        c,r=CELL[k]; val[r*S:r*S+S,c*S:c*S+S]=a; glow[r*S:r*S+S,c*S:c*S+S]=e
    val=np.clip(val,0,1)
    for n,ramp in COL.items():
        R=np.array([hexc(h) for h in ramp]); t=val*3; i=np.clip(t.astype(int),0,2); f=(t-i)[...,None]; px=R[i]*(1-f)+R[i+1]*f
        Image.fromarray((np.clip(px,0,1)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.8)).resize((512,512),Image.LANCZOS).save(f'{OUT}/Mush{n}.png')
    Image.fromarray((np.clip(glow,0,1)*255).astype('uint8')).resize((512,512),Image.LANCZOS).save(f'{OUT}/MushGlow.png')
class M:
    def __init__(s,seed): s.V=[];s.F=[];s.UV=[];s.N=[];s.rng=np.random.default_rng(seed)
    def lathe(s,prof,cell,axis,N,wob=0,seed=0,flip=False,half=False):
        """prof: (radius, height, v) list; axis(z)->centre xy; wob = rim waviness (share of the radius)"""
        c0,r0=CELL[cell]; P=[]; span=math.pi if half else 2*math.pi
        for (r,z,v) in prof:
            ring=[]
            for k in range(N+1):
                a=span*k/N; w=1+wob*math.sin(a*3+seed)+wob*.6*math.sin(a*5+seed*2); ax=axis(z); ring.append(np.array([ax[0]+math.cos(a)*r*w,ax[1]+math.sin(a)*r*w,z+wob*r*.5*math.sin(a*3+seed+1)*(r>.05)]))
            P.append(ring)
        P=np.array(P); du=np.gradient(P,axis=0); dv=np.empty_like(P); dv[:,1:-1]=P[:,2:]-P[:,:-2]; dv[:,0]=(P[:,1]-P[:,-2]) if not half else P[:,1]-P[:,0]; dv[:,-1]=dv[:,0] if not half else P[:,-1]-P[:,-2]
        n=np.cross(dv,du); n/=np.linalg.norm(n,axis=2)[...,None]+1e-9
        bad=np.linalg.norm(dv,axis=2)<1e-4; n[bad]=[0,0,1]
        if flip: n=-n
        b=len(s.V)
        for i,(r,z,v) in enumerate(prof):
            for k in range(N+1):
                s.V.append(P[i,k]); s.N.append(n[i,k]); s.UV.append(((c0+.02+.96*k/N)/2, 1-(r0+1-(.02+.96*v))/2))
        W=N+1
        for i in range(len(prof)-1):
            for k in range(N):
                a,bb,c,d=b+i*W+k,b+i*W+k+1,b+(i+1)*W+k+1,b+(i+1)*W+k; tri=[]
                if prof[i][0]>1e-3: tri.append((a,bb,c) if prof[i+1][0]>1e-3 else (a,bb,c))
                if prof[i+1][0]>1e-3: tri.append((a,c,d))
                s.F+=[t[::-1] for t in tri] if flip else tri
    def cap(s,p,h,r,tall,kind='parasol',lean=.08,stem=.13,N=12):
        """kind: parasol, bell, puff, trumpet"""
        rng=s.rng; p=np.array(p,float); a=rng.random()*6.28; L=np.array([math.cos(a),math.sin(a)])*lean*h; sd=rng.random()*9; H=p[2]+h
        ax=lambda z:p[:2]+L*np.clip((z-p[2])/h,0,1.0)**1.6
        z=lambda t:p[2]+h*t; w=r*stem
        if kind=='trumpet':  # one flowing funnel, the inside of the cup is the brightest part
            s.lathe([(w*1.7,z(-.08),0),(w*1.0,z(.18),.25),(w*.95,z(.5),.5),(r*.42,z(.78),.75),(r*.80,z(.93),.9),(r,z(1),1)],'stem',ax,N,.05,sd)
            s.lathe([(r,z(1),0),(r*.72,z(.93),.35),(r*.34,z(.80),.75),(0,z(.66),1)],'cup',ax,N,.05,sd); return
        s.lathe([(w*1.9,z(-.08),0),(w*1.25,z(.10),.15),(w*.9,z(.5),.55),(w*1.1,z(1.0),1)],'stem',ax,8)
        T_=r*tall
        if kind=='parasol': P=[(r*.96,-.24,0),(r,-.12,.08),(r*.90,.22,.35),(r*.66,.62,.62),(r*.34,.90,.85),(0,1.0,1)]; g=-.24
        elif kind=='bell': P=[(r*1.0,-.62,0),(r*.86,-.46,.10),(r*.72,-.05,.35),(r*.56,.40,.62),(r*.30,.82,.85),(0,1.0,1)]; g=-.62
        else: P=[(r*.62,-.42,0),(r*.92,-.18,.12),(r*1.0,.16,.35),(r*.84,.58,.62),(r*.48,.90,.85),(0,1.0,1)]; g=-.42
        s.lathe([(q,H+T_*zz,v) for q,zz,v in P],'cap',ax,N,.03 if kind!='puff' else .02,sd)
        s.lathe([(P[0][0],H+T_*g,0),(r*.45,H+T_*(g+.16),.55),(w*1.05,H+T_*(g+.10),1)],'gill',ax,N,.03 if kind!='puff' else .02,sd,flip=False)
    def shelf(s,z,r,t,x=0,N=9):
        """bracket fungus: half disc growing along +Y out of the plane y=0"""
        ax=lambda _:np.array([x,0.]); sd=s.rng.random()*9
        s.lathe([(r*.98,z,0),(r,z+t*.35,.1),(r*.72,z+t*.85,.5),(r*.30,z+t*1.15,.85),(0,z+t*1.25,1)],'cap',ax,N,.04,sd,half=True)
        s.lathe([(r*.98,z,0),(r*.5,z-t*.35,.6),(0,z-t*.9,1)],'gill',ax,N,.04,sd,half=True)
    def obj(s,name):
        o=mesh_obj(name,s.V,s.F); me=o.data; uv=me.uv_layers.new(name='UVMap'); vi=np.empty(len(me.loops),int); me.loops.foreach_get('vertex_index',vi)
        uv.data.foreach_set('uv',np.array(s.UV)[vi].ravel()); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); me.normals_split_custom_set([tuple(s.N[i]) for i in vi]); return o
def Parasol(m):
    for p,h,r in (((0,0,0),3.9,2.0),((2.3,.9,0),2.2,1.15),((-1.9,1.3,0),1.5,.85),((.8,-1.7,0),1.0,.55)): m.cap(p,h,r,.62,'parasol')
def Bell(m):
    for p,h,r in (((0,0,0),4.6,1.05),((1.3,.8,0),3.3,.85),((-1.2,.6,0),2.7,.72),((.3,-1.3,0),1.9,.55),((-.9,-1.0,0),1.3,.42)): m.cap(p,h,r,1.75,'bell',.12,.16,10)
def Puff(m):
    for p,h,r in (((0,0,0),1.3,1.35),((1.9,.6,0),.8,.85),((-1.3,1.2,0),.6,.65),((.6,-1.6,0),.45,.5),((-1.5,-.7,0),.35,.38)): m.cap(p,h,r,.95,'puff',.05,.36,10)
def Trumpet(m):
    for p,h,r in (((0,0,0),2.9,1.35),((1.5,.9,0),2.0,.95),((-1.2,.9,0),1.5,.75),((-.2,-1.4,0),1.1,.55)): m.cap(p,h,r,0,'trumpet',.16,.16,11)
def Sprout(m):
    for i in range(11):
        a=i*2.39996; q=.28+.40*math.sqrt(i); h=2.0*math.exp(-q*.35)*m.rng.uniform(.7,1.15); m.cap((q*math.cos(a),q*math.sin(a),0),h,h*.17+.10,1.0,'parasol',.18,.24,5)
def Shelf(m):
    for z,r,x in ((0,1.7,0),(1.5,1.25,.7),(2.6,.85,-.3),(-1.0,1.0,-.9)): m.shelf(z,r,.42*r**.5,x)
def Giant(m): m.cap((0,0,0),17,8.6,.52,'parasol',.07,.13,16); m.cap((8,3,0),9.5,4.4,.60,'parasol',.10,.14,14); m.cap((-6,5,0),6,2.9,.62,'parasol',.12,.14,12)
def GiantBell(m): m.cap((0,0,0),19,5.0,1.5,'bell',.12,.15,14); m.cap((6,-2,0),12,3.6,1.5,'bell',.16,.15,12); m.cap((-4,4,0),7,2.4,1.5,'bell',.12,.15,10)
B={'MushParasol':Parasol,'MushBell':Bell,'MushPuff':Puff,'MushTrumpet':Trumpet,'MushSprout':Sprout,'MushShelf':Shelf,'MushGiant':Giant,'MushGiantBell':GiantBell}
def build():
    T.fresh(); objs=[]
    for i,(n,f) in enumerate(B.items()): m=M(i+3); f(m); o=m.obj(n); o.data.calc_loop_triangles(); print(n,len(o.data.loop_triangles),[round(d,1) for d in o.dimensions]); objs.append(o)
    bpy.ops.wm.save_as_mainfile(filepath=OUT+'/mush.blend')
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]
    bpy.ops.export_scene.fbx(filepath=OUT+'/KitMushrooms.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
def shot():
    """contact sheet, emission = map * mask, to judge the paint"""
    bpy.ops.wm.open_mainfile(filepath=OUT+'/mush.blend'); sc=bpy.context.scene; cs=list(COL); gi=bpy.data.images.load(OUT+'/MushGlow.png'); gi.colorspace_settings.name='Non-Color'
    for i,n in enumerate(B):
        o=bpy.data.objects[n]; big='Giant' in n; o.location=((i%4)*7-10.5,(i//4)*-1+0,-(i//4)*7+ (0 if n!='MushShelf' else 1.5)); o.scale=[.28 if big else 1]*3
        if n=='MushShelf': o.rotation_euler=(0,0,math.pi)
        m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{OUT}/Mush{cs[i%5]}.png'); g=nt.nodes.new('ShaderNodeTexImage'); g.image=gi; mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1
        nt.links.new(t.outputs[0],mx.inputs[1]); nt.links.new(g.outputs[0],mx.inputs[2]); nt.links.new(t.outputs[0],bs.inputs['Base Color']); nt.links.new(mx.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=.9; o.data.materials.append(m)
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); co.location=(0,-34,5); co.rotation_euler=(math.radians(84),0,0); c.lens=42; sc.camera=co
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.02,.06,1)
    sc.render.engine='CYCLES'; sc.cycles.samples=12; sc.cycles.max_bounces=2; sc.view_settings.view_transform='Standard'; sc.render.resolution_x,sc.render.resolution_y=1100,650; sc.render.filepath=OUT+'/sheet.png'; bpy.ops.render.render(write_still=True)
if __name__=='__main__': [globals()[a]() for a in sys.argv[1:]]
