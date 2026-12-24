"""one upload instead of thirty: small quads, each with one texture, as a GLB. texpack.py out.glb files..."""
import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T, os
T.fresh(); out=sys.argv[1]
for i,f in enumerate(sys.argv[2:]):
    n=os.path.basename(f)[:-4]; me=bpy.data.meshes.new(n); x=i*3; me.from_pydata([(x,0,0),(x+2,0,0),(x+2,2,.2),(x,2,0)],[],[(0,1,2,3)]); u=me.uv_layers.new(); [setattr(u.data[k],'uv',c) for k,c in enumerate(((0,0),(1,0),(1,1),(0,1)))]
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f); m.node_tree.links.new(t.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Base Color']); me.materials.append(m); bpy.context.collection.objects.link(bpy.data.objects.new(n,me))
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_image_format='AUTO'); print(os.path.getsize(out))
