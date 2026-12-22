"""Rewrites KitGlow so petals carry their own light: bright heart and tips, fine veins between. Same layout as KitAtlas."""
import sys; sys.path.insert(0,'/tmp/bl')
import numpy as np; from PIL import Image; from kit import CELL
g=Image.open('/tmp/bl/kit/KitGlow.png').convert('L'); S=128; y,x=np.mgrid[0:S,0:S]/S; v=1-y; u=np.abs(x-.5)*2
for k,top in (('pink',.8),('violet',.8),('white',.75),('lotus',1.0),('gold',1.0)):
    r,c,_=CELL[k]; vein=np.exp(-((u*3)%1-.5)**2/.03)*.22*v; a=.34+.50*np.exp(-(v/.28)**2)+.34*np.clip((v-.45)/.5,0,1)+vein*(1-u)
    g.paste(Image.fromarray((np.clip(a*top,0,1)*255).astype('uint8')),(c*S,r*S))
g.save('/tmp/bl/kit/KitGlow2.png')
