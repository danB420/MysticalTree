"""python export.py rabbit -> WORK/<name>.fbx: one skinned mesh + its bones, for Roblox (the clips travel as Luau data, see clips.py)"""
import json, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

name = sys.argv[1]
W = os.environ.get('CRITTERWORK', '/tmp/critter')
d = json.load(open(f'{W}/{name}.json'))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.scale_length = .01        # 1 unit = 1 stud after import
V, F, uv = np.array(d['v']), np.array(d['f']), np.array(d['uv'])
me = bpy.data.meshes.new(name)
me.from_pydata(V.tolist(), [], F.tolist())
me.uv_layers.new(name='UVMap').data.foreach_set('uv', uv.reshape(-1).astype('f'))
for p in me.polygons:
    p.use_smooth = False
o = bpy.data.objects.new(name, me)
bpy.context.collection.objects.link(o)
arm = bpy.data.armatures.new('Rig')
a = bpy.data.objects.new('Rig', arm)
bpy.context.collection.objects.link(a)
bpy.context.view_layer.objects.active = a
bpy.ops.object.mode_set(mode='EDIT')
for b in d['bones']:                                      # every bone points the same way: rest rotation = identity
    e = arm.edit_bones.new(b['n'])
    e.head = Vector(b['h'])
    e.tail = e.head + Vector((0, .3, 0))
    e.roll = 0
    if b['p']:
        e.parent = arm.edit_bones[b['p']]
bpy.ops.object.mode_set(mode='OBJECT')
g = [o.vertex_groups.new(name=b['n']) for b in d['bones']]
for i, (w, bi) in enumerate(zip(d['w'], d['b'])):
    for x, k in zip(w, bi):
        if x > 0:
            g[k].add([i], x, 'ADD')
o.parent = a
m = o.modifiers.new('Rig', 'ARMATURE')
m.object = a
mat = bpy.data.materials.new(name)
me.materials.append(mat)
bpy.ops.export_scene.fbx(filepath=f'{W}/{name}.fbx', use_selection=False, object_types={'ARMATURE', 'MESH'}, add_leaf_bones=False, bake_anim=False, axis_forward='-Z', axis_up='Y',
                         mesh_smooth_type='FACE', primary_bone_axis='Y', secondary_bone_axis='X')
print(name, os.path.getsize(f'{W}/{name}.fbx') // 1024, 'KB')
