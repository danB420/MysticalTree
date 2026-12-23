"""Conduit cores with a lit crest and darker flanks in the corner colours, uneven along the way, so that the unlit cores
look round and grown, not flat (2026-12-23). kit/<n>Veins.blend -> pass7/KitCores.fbx; the game gives the colour."""
import bpy, numpy as np, glob, os
bpy.ops.wm.read_homefile(use_empty=True); D='/mnt/project-files/MysticalTreeReworked/ForestKit/pass7/'; n=0
for f in sorted(glob.glob('/tmp/bl/kit/*Veins.blend')):
    with bpy.data.libraries.load(f) as (a,b): b.objects=[o for o in a.objects if '_V' in o]
    for o in [o for o in b.objects if o.data.polygons and o.data.uv_layers]:
        bpy.context.collection.objects.link(o); m=o.data; m.materials.clear(); k=len(m.loops); q=np.empty(k*2); m.uv_layers[0].data.foreach_get('uv',q); u,v=q.reshape(-1,2).T
        s=np.clip(1-np.abs(u-.5)*2,0,1); c=(.40+.60*s)*(.86+.14*np.sin(v*5.3+n)*np.sin(v*2.1+1)); r=np.ones((k,4)); r[:,:3]=np.clip(c,0,1)[:,None]**2.2
        at=m.color_attributes.new('Col','BYTE_COLOR','CORNER'); at.data.foreach_set('color',r.ravel()); m.color_attributes.active_color=at; o.select_set(True); n+=1
bpy.ops.export_scene.fbx(filepath=D+'KitCores.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',colors_type='SRGB',prioritize_active_color=True,add_leaf_bones=False,axis_forward='-Z',axis_up='Y'); print(n,os.path.getsize(D+'KitCores.fbx'))
