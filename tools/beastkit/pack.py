"""pack.py: both beasts -> one Beasts.fbx, textures, rig table (Roblox space) for tools/worldgen/BeastCreatures.luau"""
from bk import *; import shutil,re
D=os.environ.get('BEASTOUT','/mnt/project-files/MysticalTreeReworked/BeastKit/'); os.makedirs(D,exist_ok=True); fresh(); objs=[]; rows=[]; r=lambda q:'%.3f,%.3f,%.3f'%(q[0],q[2],-q[1])
for n in ('RuneBear','AncientGuardian'):
    info=json.load(open(f'{WORK}/{n}.json'))
    with bpy.data.libraries.load(f'{WORK}/{n}.blend') as (a,b_): b_.objects=[o for o in a.objects if o.startswith(n+'_')]
    for o in b_.objects: bpy.context.collection.objects.link(o); o.data.materials.clear(); objs.append(o)
    for k,i in info.items(): lo,hi=np.array(i['lo']),np.array(i['hi']); c=(lo+hi)/2; s=hi-lo; rows.append(f"{n}|{k}|{i['parent'] or ''}|{r(i['pivot'])}|{r(c)}|%.3f,%.3f,%.3f|{i['group']}"%(s[0],s[2],s[1])); assert i['tris']<10000
    for f in os.listdir(WORK):
        if re.fullmatch(n+r'_[ABC]\.png',f): shutil.copy(f'{WORK}/{f}',D+f)
for o in objs:                            # fail loudly on geometry Roblox would reject or show inside out
    assert o.data.uv_layers and len(o.data.polygons)<10000; assert all(len(p.vertices)==3 for p in o.data.polygons)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active=objs[0]
bpy.ops.export_scene.fbx(filepath=D+'Beasts.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
rig='\n'.join(rows); open(WORK+'/rig.txt','w').write(rig+'\n'); L=os.path.join(HERE,'..','worldgen','BeastCreatures.luau'); t=open(L).read(); t=re.sub(r'local RIG = \[\[\n.*?\]\]',lambda m:'local RIG = [[\n'+rig+'\n]]',t,flags=re.S); open(L,'w').write(t); print(rig)
