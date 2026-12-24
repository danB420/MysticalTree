import sys; sys.path.insert(0,'/tmp/bl')
from render import *; import trees as T
from PIL import Image
n=sys.argv[1]; T.fresh()
with bpy.data.libraries.load(f'/tmp/bl/c2/{n}.blend') as (a,b): b.objects=[o for o in a.objects if o.startswith(n)]
o=b.objects[0]; bpy.context.collection.objects.link(o)
scene(); bpy.data.objects['sun'].rotation_euler=(math.radians(50),0,math.radians(20))
S=int(sys.argv[2]) if len(sys.argv)>2 else 700; V=[('q',35),('s',88),('f',2),('b',180)]
V=V if len(sys.argv)<4 else [(k,float(a)) for k,a in (x.split(':') for x in sys.argv[3].split(','))]
P=[]
for k,a in V:
    o.rotation_euler.z=math.radians(180-a); p=f'/tmp/bl/c2/_{n}_{k}.png'; head=k.startswith('h')
    if head: shot(p,(0,-7,3.9),(0,0,3.7),85,(S,S),16)
    else: shot(p,(0,-15,3.6),(0,0,2.5),70,(S,S),16)
    P.append(Image.open(p).convert('RGB'))
W=Image.new('RGB',(S*len(P),S)); [W.paste(i,(k*S,0)) for k,i in enumerate(P)]; W.save(f'/tmp/bl/c2/{n}_sheet.png')
