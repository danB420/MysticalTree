"""preview renders"""
from hublib import *
def setup(res=(1280, 720), sky=(.42, .58, .78), sun=3.6, sunrot=(50, 8, 125), suncol=(1, .93, .80), amb=.9, samples=20, fog=0):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = 'Standard'; w = sc.world or bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); b.inputs[0].default_value = (*sky, 1); b.inputs[1].default_value = amb
    l = bpy.data.lights.new('sun', 'SUN'); l.energy = sun; l.angle = .05; l.color = suncol; o = bpy.data.objects.new('sun', l); o.rotation_euler = [rad(v) for v in sunrot]; bpy.context.collection.objects.link(o); return o
def shot(path, at, to, lens=28):
    c = bpy.data.cameras.new('c'); c.lens = lens; c.clip_end = 5000; o = bpy.data.objects.new('c', c); bpy.context.collection.objects.link(o); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); sc = bpy.context.scene; sc.camera = o; sc.render.filepath = path; sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 90; bpy.ops.render.render(write_still=True)
def plain(name, col): m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = 1; return m
def ground(size=900, col=(.10, .20, .06), z=0): bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z)); o = bpy.context.object; o.data.materials.append(plain('g', col)); return o
def dummy(at, h=5.2):
    x, y, z = at
    for dz, s in ((1, (1, 2, 2)), (3, (1, 2, 2)), (4.6, (1.1, 1.1, 1.1))): bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + dz)); bpy.context.object.scale = s; bpy.context.object.data.materials.append(plain('d', (.8, .75, .7)))
