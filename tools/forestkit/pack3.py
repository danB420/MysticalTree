from pack import *
import shutil
D='/mnt/project-files/MysticalTreeReworked/ForestKit/pass3/'; os.makedirs(D,exist_ok=True)
T3=['CrookedA','CrookedB','Slim','Twin','Stilt','Snag','Stump','LogA','LogB','ArchC','Tangle']
P3=['BoulderBig','RockBareA','RockBareB','RockSlabs','Pebbles','Reeds','Clover','MossPatch','FlowersBells','FlowersWhite','FernBig','Sapling','TallGrass']
V3=['AncientTree','BroadA','BroadB','WillowA','WillowB','RootArchA','RootArchB','CrookedA','CrookedB','Slim','Twin','Stilt','Snag','Stump','LogA','ArchC','Tangle']
w=sys.argv[1]
if w=='t':
    pack(D+'KitTrees3.fbx',T3); [shutil.copy(KIT+n+'_Trunk_Color.png',D) for n in T3]
if w=='p': pack(D+'KitProps3.fbx',P3)
if w=='v': pack(D+'KitVeins.fbx',[n+'Veins' for n in V3+['GroundVein']]); [shutil.copy(KIT+n,D) for n in ('VeinSleeve.png','VeinPulse.png')]
