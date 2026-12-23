"""both atlases in one upload: small quads named after the texture, as a GLB"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from pk import *
reset()
for i,n in enumerate(('WeaponAtlas','PropAtlas')):
    me=bpy.data.meshes.new(n); x=i*3; me.from_pydata([(x,0,0),(x+2,0,0),(x+2,2,.2),(x,2,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); [setattr(u.data[k],'uv',c) for k,c in enumerate(((0,0),(1,0),(1,1),(0,1)))]
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{W}/{n}.png'); m.node_tree.links.new(t.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Base Color']); me.materials.append(m); bpy.context.collection.objects.link(bpy.data.objects.new(n,me))
bpy.ops.export_scene.gltf(filepath=W+'/PropTextures.glb',export_format='GLB',export_image_format='AUTO')
