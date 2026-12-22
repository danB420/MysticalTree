"""final bark textures: holes the bake left (transparent texels showed as pale triangles) filled from the nearest bark,
the forest's bark tint baked in, no alpha. They go on MeshPart.TextureID, which needs no Roblox texture pack."""
import numpy as np, glob, os; from PIL import Image, ImageFilter
K='/tmp/bl/kit/'; O=K+'bark/'; os.makedirs(O,exist_ok=True)
for f in sorted(glob.glob(K+'*_Trunk_Color.png')):
    im=Image.open(f).convert('RGBA'); a=np.asarray(im).astype(np.float32); m=(a[...,3]>200)&(a[...,:3].sum(-1)>24); acc=a[...,:3]*m[...,None]; w=m.astype(np.float32); out=acc.copy(); have=m.copy()
    for k in range(1,9):       # push-pull: fill from ever coarser averages
        s=2**k; h=a.shape[0]//s; c=acc.reshape(h,s,h,s,3).sum((1,3)); n=w.reshape(h,s,h,s).sum((1,3)); g=n>(.12*s*s if k<8 else 0); col=np.where(g[...,None],c/np.maximum(n,1)[...,None],0)
        up=np.repeat(np.repeat(col,s,0),s,1); gu=np.repeat(np.repeat(g,s,0),s,1); t=gu&~have; out[t]=up[t]; have|=gu
    out*=np.array((178,206,214))/255; n=os.path.basename(f)[:-16]; Image.fromarray(np.clip(out,0,255).astype('uint8')).save(O+n+'_Bark.png'); print(n,a.shape[0],round(float(1-m.mean()),2),end='; ')
