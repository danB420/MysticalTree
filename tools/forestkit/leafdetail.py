"""a little more definition in the leaves (dan 2026-12-23): twice the pixels, finer side veins, a soft darker rim and a
fold along the middle. Same colours and mean brightness.   leafdetail.py in.png out.png   (needs opencv)"""
import numpy as np, cv2, sys
S=256; a=cv2.imread(sys.argv[1]).astype(np.float32); out=cv2.resize(a,(2048,2048),interpolation=cv2.INTER_CUBIC)
OL=np.array([(.0,.0),(.54,.27),(.21,.42),(.32,.74),(.0,1.0)]); OL=np.vstack([OL,OL[-2:0:-1]*(-1,1)])      # the leaf outline of treelib
P=lambda p:(np.array([(.5+p[0]*.8),1-(.08+p[1]*.84)])*S)
def lines(L,w,b):
    k=np.zeros((S*4,S*4),np.uint8)
    for p,q in L: cv2.line(k,tuple(int(v*4) for v in P(p)),tuple(int(v*4) for v in P(q)),255,int(w*4),cv2.LINE_AA)
    return cv2.GaussianBlur(cv2.resize(k,(S,S),interpolation=cv2.INTER_AREA).astype(np.float32)/255,(0,0),b)
main=[((0,.02),(0,.97))]+[(a0,(b0[0]*s,b0[1])) for s in (-1,1) for a0,b0 in (((0,.04),(.48,.26)),((0,.36),(.28,.70)))]
side=[]
for p,q in main[1:]:
    p,q=np.array(p,float),np.array(q,float); d=q-p; n=np.array([-d[1],d[0]]); n/=np.linalg.norm(n)
    for t in (.3,.5,.7):
        for s in (-1,1): c=p+d*t; side.append((c,c+d*.16+n*s*.085*(1.15-t)))
for t in (.16,.27,.52,.64,.78,.88):
    for s in (-1,1): side.append(((0,t),(s*.15*(1.05-t*.6),t+.09)))
V=lines(main,3.2,.8); F=lines(side,1.8,.7); yy,xx=np.mgrid[0:S,0:S]
poly=np.zeros((S,S),np.uint8); cv2.fillPoly(poly,[np.array([P(p) for p in OL]).round().astype(int)],1); dist=cv2.distanceTransform(poly,cv2.DIST_L2,5)
rim=np.where(poly>0,np.exp(-dist/7),1); fold=np.where(xx>S/2,1.,-1.)*np.clip(np.abs(xx-S/2)/8,0,1)
sh=np.roll(V,3,0)*(1-V)
mul=1+.16*V+.10*F-.10*np.roll(F,2,0)*(1-F)-.14*sh-.13*rim+.035*fold; mul/=mul[poly>0].mean()
for r in range(8):
    for c in range(8):
        if r in (3,4) or (r==5 and c<4): continue
        y,x=r*S,c*S; out[y:y+S,x:x+S]*=mul[...,None]
cv2.imwrite(sys.argv[2],out.clip(0,255).round().astype(np.uint8)); print(a.mean(),out.mean())
