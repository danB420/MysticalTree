"""a little more definition in the bark (dan 2026-12-23: "a tiny bit"): twice the pixels, the painted grooves and ridges
drawn crisper, and fine brush strokes that follow the grain already in the texture. Hue and mean brightness stay.
barkdetail.py [names]  bark/<n>_Bark.png -> bark2/<n>_Bark.png   (needs opencv)"""
import numpy as np, cv2, glob, os, sys; cv2.setNumThreads(1)
K='/tmp/bl/kit/'; O=K+'bark2/'; os.makedirs(O,exist_ok=True); S=2048
GRAIN,CRISP,EDGE=.10,.25,-.9         # EDGE below 0: the stripes themselves get softer, only their lines sharper
def nb(a,m,s):                                   # blur that does not reach over the edge of a UV island
    w=cv2.GaussianBlur(m,(0,0),s); b=cv2.GaussianBlur(a*(m if a.ndim==2 else m[...,None]),(0,0),s); w=np.maximum(w,1e-3); return b/(w if a.ndim==2 else w[...,None])
def fill(a,m):                                    # every texel outside m takes the nearest bark
    _,lab=cv2.distanceTransformWithLabels((m<.5).astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    ys,xs=np.nonzero(m>.5); at=np.zeros((lab.max()+1,2),int); at[lab[ys,xs]]=np.c_[ys,xs]; q=at[lab]; return a[q[...,0],q[...,1]]
def grain(L,m):                                  # direction of the grain at every texel
    b=nb(L,m,2.); gx,gy=cv2.Sobel(b,cv2.CV_32F,1,0),cv2.Sobel(b,cv2.CV_32F,0,1); e=cv2.erode(m,np.ones((9,9))); gx*=e; gy*=e
    xx,yy,xy=[cv2.GaussianBlur(q,(0,0),9) for q in (gx*gx,gy*gy,gx*gy)]; t=.5*np.arctan2(2*xy,xx-yy)+np.pi/2; return np.cos(t).astype(np.float32),np.sin(t).astype(np.float32)
def along(img,m,dx,dy,n,step):                   # average along the grain, inside the island only
    yy0,xx0=np.mgrid[0:S,0:S].astype(np.float32); acc=img.copy(); w=np.ones((S,S),np.float32)
    for sg in (1,-1):
        x,y=xx0.copy(),yy0.copy(); px,py=dx*sg,dy*sg; live=np.ones((S,S),np.float32)
        for i in range(n):
            x+=px*step; y+=py*step; live*=cv2.remap(m,x,y,cv2.INTER_NEAREST); k=live*(1-i/n); q=cv2.remap(img,x,y,cv2.INTER_LINEAR); acc+=q*(k if img.ndim==2 else k[...,None]); w+=k
            vx,vy=cv2.remap(dx,x,y,cv2.INTER_NEAREST),cv2.remap(dy,x,y,cv2.INTER_NEAREST); s=np.where(vx*px+vy*py<0,-1,1).astype(np.float32); px,py=vx*s,vy*s
    return acc/(w if img.ndim==2 else w[...,None])
Y=np.array([.114,.587,.299],np.float32)
for f in sorted(glob.glob(K+'bark/*_Bark.png')):
    n=os.path.basename(f)[:-9]
    if sys.argv[1:] and n not in sys.argv[1:]: continue
    a=cv2.imread(f); src=cv2.imread(K+n+'_Trunk_Color.png'); L=a.astype(np.float32)@Y; med=cv2.medianBlur(a,5).astype(np.float32)@Y
    m=((src.sum(-1)>24)&(L>.62*med)).astype(np.uint8)          # specks the bake missed: not bark
    solid=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((5,5),np.uint8)); a=fill(a,m*cv2.erode(solid,np.ones((3,3),np.uint8)))
    a=cv2.resize(a.astype(np.float32)/255,(S,S),interpolation=cv2.INTER_CUBIC).clip(0,1); m=cv2.resize(solid,(S,S),interpolation=cv2.INTER_NEAREST).astype(np.float32)
    was=(a@Y*m).sum(); dx,dy=grain(a@Y,m); a=along(a,m,dx,dy,8,1.5)                    # grooves become unbroken strokes
    L=a@Y; d1=L-nb(L,m,3.); d2=L-nb(L,m,11.)
    g=along(cv2.GaussianBlur(np.random.default_rng(len(n)).standard_normal((S,S)).astype(np.float32),(0,0),1.6),m,dx,dy,18,1.6); g-=cv2.GaussianBlur(g,(0,0),14); g=np.tanh(g/g.std()*.9)
    k=CRISP*np.tanh(d1/.08)*.16+EDGE*np.tanh(d2/.16)*.08
    mul=np.clip((L+k)/np.maximum(L,.04),.55,1.5)*(1+GRAIN*g); mul*=was/(mul*L*m).sum()
    cv2.imwrite(O+n+'_Bark.png',(np.clip(fill(a*mul[...,None],m),0,1)*255).round().astype(np.uint8)); print(n,end=' ',flush=True)
