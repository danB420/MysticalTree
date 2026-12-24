"""tileable hand painted bark (dan 2026-12-23: the bark looked "like a game from 2004"): long plates with soft shoulders,
deep creases and fine grain. Colour (neutral, tinted by the part), normal and roughness for the MaterialVariant ForestBark,
whose detail shows through the tree's own painted texture.   barktile.py <outdir>   (needs opencv)"""
import numpy as np, cv2, sys
S=2048; Z=S/1024; O=sys.argv[1]; rng=np.random.default_rng(21)
def noise(sx,sy,seed):                           # smooth noise that repeats at the edges; widths for 1024 texels
    sx,sy=sx*Z,sy*Z
    f=np.fft.fftfreq(S)[:,None],np.fft.fftfreq(S)[None]; g=np.exp(-2*np.pi**2*((f[0]*sy)**2+(f[1]*sx)**2))
    n=np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((S,S)))*g).real; return n/n.std()
def blur(a,s): s=s*Z; p=int(s*3)+2; return cv2.GaussianBlur(np.pad(a,p,mode='wrap'),(0,0),s)[p:-p,p:-p]
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
y,x=np.mgrid[0:S,0:S]/S; wx=x+.020*noise(60,90,1)+.006*noise(14,40,2); wy=y+.03*noise(50,60,3)
C,R=7,3; P=[((i+.5+.32*rng.uniform(-1,1))/C,(j+.5*(i%2)+.35*rng.uniform(-1,1)+.25)/R,rng.uniform(-1,1)) for i in range(C) for j in range(R)]
K=.11; F1=np.full((S,S),9.); F2=F1.copy(); tone=np.zeros((S,S))
for px,py,t in P:
    for ox in (-1,0,1):
        for oy in (-1,0,1):
            d=np.hypot(wx-px-ox,(wy-py-oy)*K); new=d<F1; F2=np.where(new,F1,np.minimum(F2,d)); F1=np.where(new,d,F1); tone=np.where(new,t,tone)
e=blur(F2-F1,1.5); q=np.hypot((np.roll(e,-1,1)-np.roll(e,1,1))/2,(np.roll(e,-1,0)-np.roll(e,1,0))/2); e=(F2-F1)/np.maximum(blur(q,6)*S,.55)   # every crease equally wide, level or upright
plate=ss(0,.055,e)**.7; crease=1-ss(.0,.016,e); lip=ss(.010,.022,e)*(1-ss(.026,.05,e))
fib=noise(5,70,5)*.45+noise(2.2,34,6)*.35+noise(.9,16,13)*.4; split=ss(1.5,2.3,noise(4,46,7))*plate; broad=noise(46,120,8)
h=blur(plate*1.0+tone*.10+broad*.07+fib*.035*plate-split*.35,1.2)
gx=(np.roll(h,-1,1)-np.roll(h,1,1))*.5; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*.5; k=11.*Z
n=np.dstack([-gx*k,gy*k,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)        # OpenGL: green up
lit=np.clip(n@np.array([-.55,.45,.70]),0,1)
dep=.22+.78*ss(-.9,1.0,noise(26,80,12))                                              # creases come and go, no even stripes
v=.62+.42*(lit-.7)+.09*tone+.045*broad+.075*np.tanh(fib)+.15*lip*ss(-.6,.8,noise(20,50,9)); v=v*(1-.45*crease*dep)*(1-.5*blur((e<.004).astype(float),.7)*dep)*(1-.30*split)*(1-.24*(1-plate)*dep)
warm=np.array([.94,.99,1.03]); cool=np.array([1.02,1.0,.975]); m=ss(-1,1,noise(70,90,10))[...,None]              # b,g,r
c=v[...,None]*(cool*(1-m)+warm*m)*(1-.10*(crease*dep)[...,None]*np.array([1.6,.7,-.6]))
cv2.imwrite(O+'/BarkTile_Color.png',(np.clip(c,0,1)*255).round().astype(np.uint8)); cv2.imwrite(O+'/BarkTile_Normal.png',((n[...,::-1]*.5+.5)*255).round().astype(np.uint8))
cv2.imwrite(O+'/BarkTile_Rough.png',(np.clip(.86+.10*crease-.10*lip,0,1)*255).astype(np.uint8)); print('mean',c.reshape(-1,3).mean(0)[::-1])
