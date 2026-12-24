import sys; sys.path.insert(0,'/tmp/bl')
from treelib import *; import trees as T, glob, os
KIT='/tmp/bl/kit/'
def pack(out,names):
    T.fresh(); objs=[]
    for n in names:
        with bpy.data.libraries.load(KIT+n+'.blend') as (a,b): b.objects=[o for o in a.objects]
        for o in b.objects:
            if len(o.data.polygons)<4: continue
            bpy.context.collection.objects.link(o)
            if o.name.split('.')[0].endswith('_hi'): o.name=n+'_Trunk'
            o.data.materials.clear(); objs.append(o)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]
    bpy.ops.export_scene.fbx(filepath=out,use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y')
    print('PACK',out,[(o.name,[round(v,1) for v in o.dimensions]) for o in objs],os.path.getsize(out))
if __name__=='__main__':
    D='/mnt/project-files/MysticalTreeReworked/ForestKit/'
    pack(D+'KitTrees.fbx',['AncientTree','WillowA','WillowB','BroadA','BroadB','RootArchA','RootArchB'])
    pack(D+'KitProps.fbx',['Mushrooms','MushroomsSmall','MushroomGiant','FlowersPink','FlowersViolet','Lotus','LilyPads','Fern','Bush','GrassTuft','MossRockA','MossRockB','MossMound','MossCliff','WaterSheet','Fairy'])
