"""renders: shoot.py Creature out.png WxH spec... ; spec = yaw,pitch,zoom[,tx,ty,tz][@pose]  yaw 0 = front, 90 = its right side... ; tiles left to right"""
import sys,os,json,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from bk import *; from mathutils import Matrix,Vector,Euler
import poses
def setup(name,bg='3b3350'):
    bpy.ops.wm.open_mainfile(filepath=f'{WORK}/{name}.blend'); sc=bpy.context.scene; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.62,.60,.70,1); w.node_tree.nodes['Background'].inputs[1].default_value=.75
    sc.render.engine='CYCLES'; sc.cycles.samples=int(os.environ.get('SPP','12')); sc.cycles.use_denoising=True; sc.cycles.max_bounces=2; sc.view_settings.view_transform='Standard'; sc.render.film_transparent=True; sc.render.threads_mode='FIXED'; sc.render.threads=4
    s=bpy.data.lights.new('s','SUN'); s.energy=2.6; s.color=(1,.95,.86); s.angle=.05; so=bpy.data.objects.new('s',s); so.rotation_euler=Euler((math.radians(42),0,math.radians(-150))); sc.collection.objects.link(so)
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); sc.camera=co; return sc,co,so
def pose(name,p):
    info=json.load(open(f'{WORK}/{name}.json')); P=poses.POSES[name].get(p,{}); M={}
    def world(k):
        if k in M: return M[k]
        i=info[k]; pv=Vector(i['pivot']); q=P.get(k,{}); rx,ry,rz=[math.radians(a) for a in q.get('r',(0,0,0))]; L=Matrix.Translation(pv+Vector(q.get('t',(0,0,0))))@(Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(ry,4,'Y')@Matrix.Rotation(rx,4,'X'))@Matrix.Translation(-pv); par=i['parent']; M[k]=(world(par)@L) if par else L; return M[k]
    for k in info:
        if f'{name}_{k}' in bpy.data.objects: bpy.data.objects[f'{name}_{k}'].matrix_world=world(k)
    lo=np.min([i['lo'] for i in info.values()],0); hi=np.max([i['hi'] for i in info.values()],0); return lo,hi
def tile(sc,co,so,name,spec,W,H,bg='4a4163',raw=False):
    sp,_,ps=spec.partition('@'); v=[float(x) for x in sp.split(',')]; lo,hi=pose(name,ps or 'rest'); c=(lo+hi)/2; size=max(hi-lo)
    if len(v)>3: c=A(*v[3:6])
    yaw,pit=math.radians(v[0]),math.radians(v[1]); d=A(math.sin(yaw)*math.cos(pit),math.cos(yaw)*math.cos(pit),math.sin(pit)); dist=size*3.4; co.location=Vector(c+d*dist); co.rotation_euler=(-Vector(d)).to_track_quat('-Z','Y').to_euler(); co.data.lens=36*3.4*v[2]*.9; co.data.clip_end=1000
    so.rotation_euler=(-Vector(nz(d*.55+A(math.cos(yaw)*-.55,math.sin(yaw)*.55,0)+A(0,0,.95)))).to_track_quat('-Z','Y').to_euler()
    sc.render.resolution_x=W; sc.render.resolution_y=H; sc.render.filepath=f'{WORK}/_t.png'; bpy.ops.render.render(write_still=True); im=np.asarray(Image.open(f'{WORK}/_t.png').convert('RGBA'),'f')/255; 
    if raw: return im
    b=hexc(bg); g=np.linspace(-.05,.04,H)[:,None,None]; return np.clip(im[...,:3]*im[...,3:]+(b+g)*(1-im[...,3:]),0,1)
if __name__=='__main__':
    name,out,wh=sys.argv[1:4]; W,H=map(int,wh.split('x')); sc=setup(name); T=[tile(*sc,name,s,W,H) for s in sys.argv[4:]]; cols=int(os.environ.get('COLS',len(T))); 
    while len(T)%cols: T.append(np.full_like(T[0],.25))
    im=np.vstack([np.hstack(T[i:i+cols]) for i in range(0,len(T),cols)]); Image.fromarray((im*255).astype('uint8')).save(out)
