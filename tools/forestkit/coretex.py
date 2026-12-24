"""the glowing core: rounded sap channel, dark teal at the walls, light in the middle. Colour + emissive mask"""
import numpy as np; from PIL import Image, ImageFilter
rng=np.random.default_rng(4); W,H=64,256; u=(np.arange(W)+.5)/W*2-1; b=np.array([rng.random((H,8)).mean(1) for _ in range(1)])[0]
n=rng.random((16,4)); n=np.asarray(Image.fromarray((np.concatenate([n,n[:1]])*255).astype('uint8')).resize((W,H),Image.BICUBIC)).astype(float)/255
p=np.exp(-(u/.42)**2)[None]*(.45+.8*n); p=np.clip(p,0,1)[...,None]; e,c=np.array((9,26,21.)),np.array((40,122,92.))
Image.fromarray((e+(c-e)*p).astype('uint8')).save('/tmp/bl/kit/VeinCore_Color.png'); Image.fromarray((np.clip(p[...,0]**1.6,0,1)*255).astype('uint8')).save('/tmp/bl/kit/VeinCore_Glow.png')
