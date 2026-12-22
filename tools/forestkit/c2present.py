import sys; sys.path.insert(0,'/tmp/bl')
from render import *; import trees as T
from PIL import Image
T.fresh(); n='Foxcat'
with bpy.data.libraries.load(f'/tmp/bl/c2/{n}.blend') as (a,b): b.objects=[o for o in a.objects if o.startswith(n)]
o=b.objects[0]; bpy.context.collection.objects.link(o); scene(); bpy.data.objects['sun'].rotation_euler=(math.radians(48),0,math.radians(18)); bpy.data.lights['sun'].energy=3.0
bpy.data.materials['g'].node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.075,.055,.115,1)
bg=bpy.context.scene.world.node_tree.nodes['Background']; bg.inputs[0].default_value=(.42,.40,.52,1); bg.inputs[1].default_value=.8
P=[]
for k,a,cam in (('1',35,(0,-13,3.0)),('2',78,(0,-13,3.0)),('3',5,(0,-13,3.0)),('4',195,(0,-13,3.0)),('5',28,'h')):
    o.rotation_euler.z=math.radians(180-a); p=f'/tmp/bl/c2/_p{k}.png'
    o.location.x={'2':-1.0,'4':0.}.get(k,0)
    if cam=='h': shot(p,(0,-7,4.1),(0,0,3.75),80,(760,760),24)
    else: shot(p,cam,(0,0,2.45),62,(760,760),24)
    P.append(Image.open(p).convert('RGB'))
r=Image.open('/mnt/user-data/uploads/e386615d-image.png').convert('RGB').crop((36,372,742,622)); r=r.resize((2280,int(250*2280/706)),3)
W=Image.new('RGB',(2280,r.height+1520),(58,46,80)); W.paste(r,(0,0)); [W.paste(i,((k%3)*760,r.height+(k//3)*760)) for k,i in enumerate(P)]; W=W.crop((0,0,2280,r.height+1520)); W.paste(P[4].resize((1520-0,760)) if False else P[4],(760,r.height+760)); W.paste(P[3],(0,r.height+760))
from PIL import ImageDraw
W.save('/tmp/fxp.png')
