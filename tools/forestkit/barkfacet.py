"""tileable faceted bark after dan's material board (2026-12-23): long angular shards that lie over each other in three
depths, each with a crooked ridge, a lit and a shaded plane and a few flat cuts; soft dark gaps between. Matt, low
contrast, no grain. Neutral colour: the corner colours of each trunk (barkuv.py) tint it per species. Mean .543.
barkfacet.py <out.png>   (needs opencv)"""
import numpy as np, cv2, sys
S=2048; rng=np.random.default_rng(31); img=np.zeros((S,S,3),np.float32)
SH,HI=np.array([1.02,.90,1.0]),np.array([.93,.985,1.0])               # b,g,r: gaps go wine-brown, lit planes stay warm
def tone(v): t=np.clip((v-.34)/.34,0,1); return v*(SH*(1-t)+HI*t)
PH=rng.uniform(0,6.28,6)
def flow(x,y): return .042*np.sin(6.283*y+PH[0]+1.6*np.sin(6.283*x+PH[1]))+.013*np.sin(12.566*y+PH[2]+6.283*x)      # all shards bend together
def shard(cx,cy,w,h,lean,v,r,soft):
    n=max(4,int(h/.14)); t=np.linspace(0,1,n+1)+np.r_[0,r.uniform(-.25,.25,n-1),0]/n; prof=np.interp(t,[0,.16,.38,.7,.88,1],[.10,.55,.95,1,.60,.06])
    bow=np.cumsum(r.normal(0,.10,n+1))*w; bow-=np.linspace(bow[0],bow[-1],n+1); mid=np.c_[cx+(t-.5)*h*lean+bow,cy+(t-.5)*h]
    a=mid-np.c_[prof*w*.5*r.uniform(.72,1.22,n+1),np.zeros(n+1)]; b=mid+np.c_[prof*w*.5*r.uniform(.72,1.22,n+1),r.uniform(-.045,.045,n+1)*np.r_[0,np.ones(n-1),0]]; a[:,1]+=r.uniform(-.045,.045,n+1)*np.r_[0,np.ones(n-1),0]
    k=np.clip(.60+np.cumsum(r.normal(0,.10,n+1)),.34,.80)[:,None]; m=a*(1-k)+b*k; m[1:-1,1]+=r.uniform(-.055,.055,n-1)
    for q in (a,b,m): q[:,0]+=flow(q[:,0],q[:,1])
    #                                   # ridge, right of the middle: broad lit side
    pad=int(.05*S); lo=np.floor(np.minimum(a.min(0),b.min(0))*S).astype(int)-pad; hi=np.ceil(np.maximum(a.max(0),b.max(0))*S).astype(int)+pad; W,H=hi-lo
    Q=lambda p:((np.asarray(p)*S-lo)*2*16).round().astype(np.int32); col=np.zeros((H*2,W*2,3),np.float32); al=np.zeros((H*2,W*2),np.uint8); out=np.vstack([a,b[::-1]]); cv2.fillPoly(al,[Q(out)],255,cv2.LINE_AA,4); col[:]=tone(v)
    for i in range(n):
        lt,rt=v*(1.04+r.normal(0,.018)),v*(.85+r.normal(0,.022)); g=t[i]; lt*=1.05-.12*g; rt*=1.04-.10*g
        cv2.fillPoly(col,[Q([a[i],m[i],m[i+1],a[i+1]])],tone(lt).tolist(),cv2.LINE_AA,4); cv2.fillPoly(col,[Q([m[i],b[i],b[i+1],m[i+1]])],tone(rt).tolist(),cv2.LINE_AA,4)
        if r.random()<.4:                                             # a flat cut across one plane
            p=[a[i],m[i],a[i+1]] if r.random()<.5 else [m[i],m[i+1],a[i+1]]; cv2.fillPoly(col,[Q(p)],tone(lt*r.uniform(.94,1.05)).tolist(),cv2.LINE_AA,4)
        if r.random()<.4: cv2.fillPoly(col,[Q([m[i],b[i+1],m[i+1]])],tone(rt*r.uniform(.90,1.07)).tolist(),cv2.LINE_AA,4)
    cv2.polylines(col,[Q(a)],False,tone(v*1.13).tolist(),5,cv2.LINE_AA,4); cv2.polylines(col,[Q(m)],False,tone(v*1.06).tolist(),2,cv2.LINE_AA,4)
    col=cv2.resize(col,(int(W),int(H)),interpolation=cv2.INTER_AREA); A=cv2.resize(al,(int(W),int(H)),interpolation=cv2.INTER_AREA).astype(np.float32)/255
    d=int(.007*S); s=cv2.GaussianBlur(np.roll(A,(d,d),(0,1)),(0,0),.0085*S)*soft; ix=np.ix_(np.arange(lo[1],hi[1])%S,np.arange(lo[0],hi[0])%S)
    bg=img[ix]; bg=bg*(1-s[...,None]*(1-np.array([.80,.72,.78]))*1.0); img[ix]=bg*(1-A[...,None])+col*A[...,None]
def layer(C,R,w,h,v,dv,jit,soft,lean=.10,keep=1.):
    L=[((i+.5+rng.uniform(-jit,jit))/C,(j+.5*(i%2)+rng.uniform(-.3,.3))/R) for i in range(C) for j in range(R)]; rng.shuffle(L)
    for x,y in L:
        if rng.random()<keep: shard(x,y,w/C*rng.uniform(.75,1.3),h/R*rng.uniform(.8,1.25),rng.normal(0,lean),v+rng.uniform(-dv,dv),rng,soft)
img[:]=tone(.33)
layer(8,2,1.35,1.5,.43,.035,.3,.55,.05)
layer(7,2,1.0,1.3,.54,.045,.25,.6,.05)
layer(6,2,.74,1.12,.71,.045,.12,.65,.03)
layer(6,2,.34,.55,.62,.05,.3,.5,.05,.4)
f=np.fft.fftfreq(S); g=np.exp(-2*np.pi**2*((f[:,None]*30)**2+(f[None]*9)**2)); w=np.fft.ifft2(np.fft.fft2(rng.standard_normal((S,S)))*g).real; im=img*(1+.016*np.clip(w/w.std(),-2,2)[...,None].astype(np.float32))
im=cv2.copyMakeBorder(im.astype(np.float32),16,16,16,16,cv2.BORDER_WRAP); im=cv2.GaussianBlur(im,(0,0),1.3)[16:-16,16:-16]
im=np.clip(im*.543/im.mean(),0,1); cv2.imwrite(sys.argv[1],(im*255).round().astype(np.uint8)); L=im.mean(-1); print('mean',im.reshape(-1,3).mean(0)[::-1].round(3),'pct',np.percentile(L,[10,50,88]).round(3),'max',L.max().round(2))
