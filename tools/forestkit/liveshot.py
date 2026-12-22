"""living-vein preview: liveshot.py out name dist zaim phase night|day [az] [res]"""
import sys; sys.path.insert(0,'/tmp/bl')
from render import *
import trees as T
out,n,dist,z,ph,mode=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]),float(sys.argv[5]),sys.argv[6]; az=float(sys.argv[7]) if len(sys.argv)>7 else .2; res=int(sys.argv[8]) if len(sys.argv)>8 else 600
KIT='/tmp/bl/kit/'; T.fresh(); bpy.ops.import_scene.gltf(filepath=f'{KIT}{n}.glb'); scene(); night=mode=='night'; bpy.data.objects['sun'].rotation_euler=(math.radians(48),0,math.radians(28))
if night:
    bpy.data.objects['sun'].data.energy=.35; bpy.data.objects['sun'].data.color=(.55,.7,1)
    bpy.context.scene.world.use_nodes=True
    for nd in bpy.context.scene.world.node_tree.nodes:
        if nd.type=='BACKGROUND': nd.inputs[1].default_value=.16; [bpy.context.scene.world.node_tree.links.remove(l) for l in list(nd.inputs[0].links)]; nd.inputs[0].default_value=(.10,.16,.34,1)
lin=lambda c:[(x/255)**2.2 for x in c]
def g(k,N): d=((ph-k/N+.5)%1)-.5; return math.exp(-(d/.08)**2) if d<0 else math.exp(-(d/.22)**1.5)
def lerp3(a,b,t): return [x+(y-x)*t for x,y in zip(a,b)]
with bpy.data.libraries.load(KIT+n+'Veins.blend') as (a,b): b.objects=a.objects
T_=[o for o in bpy.data.objects if o.type=='MESH' and 'Trunk' in o.name][0]
for o in b.objects:
    bpy.context.scene.collection.objects.link(o); tag=o.name.split('_')[-1]; o.data.materials.clear()
    if tag=='R':
        import json; m=bpy.data.materials.new('ridge'); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=1; x=nt.nodes.new('ShaderNodeTexImage'); x.image=bpy.data.images.load(KIT+'RidgeBark_Color.png'); q=nt.nodes.new('ShaderNodeMixRGB'); q.blend_type='MULTIPLY'; q.inputs[0].default_value=1; q.inputs[1].default_value=[c**2.2 for c in json.load(open(KIT+'ridge_tints.json'))[n]]+[1]; nt.links.new(x.outputs[0],q.inputs[2]); nt.links.new(q.outputs[0],bs.inputs['Base Color'])
        if night: y=nt.nodes.new('ShaderNodeTexImage'); y.image=bpy.data.images.load(KIT+'RidgeBark_Glow.png'); w=nt.nodes.new('ShaderNodeMixRGB'); w.blend_type='MULTIPLY'; w.inputs[0].default_value=1; w.inputs[1].default_value=(.02,.12,.07,1); nt.links.new(y.outputs[0],w.inputs[2]); nt.links.new(w.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=.6
        o.data.materials.append(m); continue
    v=g(int(tag[1:])-1,10); m=bpy.data.materials.new(o.name); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=.5
    im=[]
    for f in ('Color','Glow'): x=nt.nodes.new('ShaderNodeTexImage'); x.image=bpy.data.images.load(f'{KIT}VeinCore_{f}.png'); im.append(x)
    nt.links.new(im[0].outputs[0],bs.inputs['Base Color']); q=nt.nodes.new('ShaderNodeMixRGB'); q.blend_type='MULTIPLY'; q.inputs[0].default_value=1; q.inputs[1].default_value=(.12,.78,.44,1); nt.links.new(im[1].outputs[0],q.inputs[2]); nt.links.new(q.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=(.22+.75*v) if night else .10*v
    o.data.materials.append(m)
t=[o for o in bpy.data.objects if o.name.startswith(n+'_Trunk') or (o.type=='MESH' and 'Trunk' in o.name)][0]
for m in t.data.materials:
    nt=m.node_tree; bs=[x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'][0]; src=bs.inputs['Base Color'].links[0].from_socket; i=nt.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(f'{KIT}{n}_Halo.png'); i.image.colorspace_settings.name='Non-Color'
    mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[1].default_value=(.10,.72,.52,1); nt.links.new(i.outputs[0],mx.inputs[2]); m2=nt.nodes.new('ShaderNodeMixRGB'); m2.blend_type='MULTIPLY'; m2.inputs[0].default_value=1; nt.links.new(src,m2.inputs[1]); nt.links.new(mx.outputs[0],m2.inputs[2])
    nt.links.new(m2.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=1.0 if night else .25
dummy(dist*.11,-dist*.16); shot(out,(dist*math.sin(az),-dist*math.cos(az),max(5,z*.75)),(0,0,z),40,(res,res),8)
