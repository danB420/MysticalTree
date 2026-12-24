"""previews of the world pieces: shots.py gate|chests|toxic|entrance|arena|arenatop|cave1.."""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from pk import *
def load(f): bpy.ops.wm.open_mainfile(filepath=f'{W}/{f}.blend'); [setattr(b,'use_nodes',True) for b in ()]
def man(p,h=5.2,yaw=0):
    m=bpy.data.materials.new('man'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.75,.6,.5,1)
    for c,s in (((0,0,1),(1.8,.9,2)),((0,0,3),(2,1,2)),((0,0,4.6),(1.2,1.2,1.2)),((1.5,0,3),(.9,.9,2)),((-1.5,0,3),(.9,.9,2))): bpy.ops.mesh.primitive_cube_add(size=1,location=[c[i]+p[i] for i in range(3)]); o=bpy.context.object; o.scale=s; o.data.materials.append(m)
def ground(z=0,col=(.05,.075,.03)):
    bpy.ops.mesh.primitive_plane_add(size=600,location=(0,0,z-.05)); m=bpy.data.materials.new('g'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*col,1); bpy.context.object.data.materials.append(m)
def hidef(*n):
    for o in list(bpy.data.objects):
        if o.type=='MESH' and not any(o.name.startswith(k) for k in n): bpy.data.objects.remove(o)
w=sys.argv[1]; out=sys.argv[2] if len(sys.argv)>2 else f'{W}/{w}.png'; V=(.8,.55,1)
if w in('gate','gateback','gatefar'):
    load('Props2'); hidef('BossGate'); ground(); man((4,27,0)); dusk=dict(bg=(.16,.14,.26),sun=2.6,fill=1.0,sunrot=(48,0,150) if w!='gateback' else (48,0,20))
    for s in (1,-1): point((s*17.6,8.2,12),1800,V,1.5)
    point((0,3,14),1500,V,1); stage((1500,1000),*{'gate':((24,72,20),(0,4,13)),'gateback':((-30,-66,24),(0,0,12)),'gatefar':((0,88,7),(0,0,15))}[w],lens=40,**dusk)
if w in ('chests','chestclose'):
    load('Props2'); hidef(*sys.argv[3:] or ['chest_']); ground()
    for o in bpy.data.objects:
        if 'chest_' in o.name: o.rotation_euler=(0,0,math.radians(-14)); o.location.x=74+(o.location.x-74)*.72
        if w=='chestclose' and 'Lid' in o.name: o.location+=Vector((0,-1.4,2.6)); o.rotation_euler=(math.radians(60),0,0)
    stage((1700,640),(76,66,9.5),(74,40,2.7),lens=34,bg=(.2,.19,.28),sun=3.2,fill=1.2,sunrot=(48,0,160))
if w=='toxic': load('Props2'); hidef('ToxicMushroom'); ground(); man((66.5,0,0)); stage((1000,760),(63,17,5),(61.6,0,3.3),lens=42,bg=(.2,.19,.28),sun=3.2,fill=1.2,sunrot=(48,0,160))
if w=='entrance': load('Props2'); hidef('CaveEntrance'); ground(); man((108,14,0)); point((100,-4,4),1500,V,1); stage((1300,860),(112,40,12),(100,0,5),lens=36,bg=(.13,.17,.28),sun=2.6,fill=1.2,sunrot=(48,0,160))
if w.startswith('arena'):
    load('Arena'); man((0,-30,0)); point((0,0,9),6000,V,3); dusk=dict(bg=(.20,.17,.32),sun=2.8,fill=1.0,sunrot=(42,0,160))
    stage((1600,900),*{'arena':((0,-58,8),(0,30,14)),'arenatop':((0,-150,150),(0,0,0)),'arenaside':((40,-20,7),(-60,30,16)),'arenafloor':((10,-26,18),(0,4,0))}[w],lens=24 if w!='arenatop' else 38,**dusk)
if w.startswith('cave'):
    import json; load('Cave'); I=json.load(open(W+'/cave.json'))['HiddenCave']; man((3,-34,0))
    for r in I['roots']: point((r[0]*.75,r[1]*.75+1,r[2]),2600,V,2)
    for r in I['moss']: point(r,700,(.45,.85,.95),1.5)
    point((0,44,12),4200,(.85,.65,1),2); point((-19,-8,4),1200,(.55,.6,1),2); point((21,18,4),1200,(.55,.6,1),2)
    stage((1600,900),*{'cave1':((0,-46,6),(0,20,12)),'cave2':((-14,34,6),(18,-20,11)),'cave3':((6,18,6),(0,50,8)),'cave4':((0,8,6),(-8,-60,8))}[w],lens=22,bg=(.10,.08,.17),sun=0,samples=20)
shoot(out)
