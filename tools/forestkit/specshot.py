"""one species per picture: natural light, player for scale. specshot.py out name dist zaim [az]"""
import sys; sys.path.insert(0,'/tmp/bl')
from render import *
import trees as T
out,n,dist,z=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]); res=int(sys.argv[5]) if len(sys.argv)>5 else 560; T.fresh(); bpy.ops.import_scene.gltf(filepath=f'/tmp/bl/kit/{n}.glb'); scene(); bpy.data.objects['sun'].rotation_euler=(math.radians(48),0,math.radians(28))
dummy(dist*.11,-dist*.16); shot(out,(dist*.2,-dist,z*.75),(0,0,z),40,(res,res),16)
