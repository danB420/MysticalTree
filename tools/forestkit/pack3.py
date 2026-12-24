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
S4=['WillowGrand','Oak','Ash','Hawthorn','Rowan','Yew','Cedar','Hazel']; D4=D.replace('pass3','pass4'); os.makedirs(D4,exist_ok=True)
D5=D.replace('pass3','pass5'); os.makedirs(D5,exist_ok=True)
V4=V3+['CrookedA','CrookedB']+S4[:-1]
if w=='s': pack(D4+'KitTrees4.fbx',S4); [shutil.copy(KIT+n+'_Trunk_Color.png',D4+n+'_Bark.png') for n in S4]; shutil.copy(KIT+'KitAtlas2.png',D4)
if w=='l2':
    L=list(dict.fromkeys(V4)); pack(D5+'KitVeins5a.fbx',[n+'Veins' for n in L[:12]]); pack(D5+'KitVeins5b.fbx',[n+'Veins' for n in L[12:]])
if w=='l': pack(D5+'KitVeins5.fbx',[n+'Veins' for n in dict.fromkeys(V4)]); [shutil.copy(KIT+n+'.png',D5) for n in [*(k+'_Halo' for k in dict.fromkeys(V4)),'VeinCore_Color','VeinCore_Glow']]
