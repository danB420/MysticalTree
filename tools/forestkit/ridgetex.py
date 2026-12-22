"""bark of the ridges that carry the veins: root grain running lengthwise, dark where the ridge meets the trunk and in the
cut, moss here and there. Tileable along v; tinted per tree (ridge_tints.json = trunk colour / this texture's mean)."""
import numpy as np, json, glob, os; from PIL import Image
K='/tmp/bl/kit/'; W,H=128,1024; rng=np.random.default_rng(9)
def noise(ny,nx,oct=3,f=1.):
    out=np.zeros((H,W)); a=1.; tot=0
    for _ in range(oct):
        n=rng.random((ny,nx)); n=np.concatenate([n[-2:],n,n[:2]]); im=np.asarray(Image.fromarray((n*255).astype('uint8')).resize((W,int(H*(ny+4)/ny)),Image.BICUBIC)).astype(float)/255; o=im.shape[0]*2//(ny+4); out+=a*im[o:o+H]; tot+=a; a*=.5; ny*=2; nx=min(nx*2,W)
    return out/tot
u=((np.arange(W)+.5)/W)[None]; s=np.abs(u-.5)*2                       # 0 in the cut, 1 at the foot
grain=noise(10,14,3); fine=noise(24,40,2); g=np.clip((grain-.5)*2.2+(fine-.5)*.9+.5,0,1)
shade=np.interp(s[0],[0,.05,.13,.2,.55,.85,1],[.20,.42,1.12,1.10,.92,.62,.42])[None]
base=np.array((168,132,98.))*(.55+.62*g[...,None]); moss=np.clip((noise(7,3,2)-.53)*7,0,1)*np.clip(1.2-abs(s-.55)*1.6,0,1)*.75
base=base*(1-moss[...,None])+np.array((118,138,72.))*(.6+.55*g[...,None])*moss[...,None]; c=np.clip(base*shade[...,None],0,255)
Image.fromarray(c.astype('uint8')).save(K+'RidgeBark_Color.png')
glow=np.exp(-(s/.13)**2)*.8+np.exp(-(s/.3)**2)*.16; Image.fromarray((np.clip(glow*(.45+.75*g),0,1)*255).astype('uint8')).save(K+'RidgeBark_Glow.png')
m=c[:,int(W*.12):int(W*.88)].reshape(-1,3).mean(0); t={}
for f in glob.glob(K+'*_Trunk_Color.png'):
    a=np.asarray(Image.open(f).convert('RGB').resize((256,256))).reshape(-1,3).astype(float); a=a[a.sum(1)>60]; q=a.mean(0)/m*.98; t[os.path.basename(f)[:-16]]=[round(float(x),2) for x in q]
json.dump(t,open(K+'ridge_tints.json','w')); print(m,t)
