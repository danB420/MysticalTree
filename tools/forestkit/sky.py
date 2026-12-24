import numpy as np, sys
from PIL import Image, ImageFilter
hx=lambda h:np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
S=1024
rng=np.random.default_rng(7); LAT=rng.random((3,64,64,64)).astype('f4')
def noise(p,s,k=0):
    q=p*s+31.7*k; i=np.floor(q).astype(int); f=q-i; f=f*f*(3-2*f); L=LAT[k%3]; o=0
    for a in (0,1):
        for b in (0,1):
            for c in (0,1): o=o+L[(i[...,0]+a)%64,(i[...,1]+b)%64,(i[...,2]+c)%64]*(f[...,0] if a else 1-f[...,0])*(f[...,1] if b else 1-f[...,1])*(f[...,2] if c else 1-f[...,2])
    return o
def fbm(p,s): return noise(p,s)*.46+noise(p,s*2.1,1)*.25+noise(p,s*4.3,2)*.15+noise(p,s*8.9,0)*.09+noise(p,s*17,1)*.05
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def ramp(t,stops):
    xs=[s[0] for s in stops]; C=np.array([hx(s[1]) for s in stops]); return np.stack([np.interp(t,xs,C[:,i]) for i in range(3)],-1)
DAY=[(-1,'8a5fb0'),(-.05,'d98ac4'),(.0,'ffb3c4'),(.07,'ff9fc4'),(.18,'e28cc4'),(.34,'b47cc8'),(.6,'8468bc'),(1,'6656a6')]
NIGHT=[(-1,'1b2358'),(-.05,'3a3f94'),(.0,'4a4aa8'),(.10,'353c94'),(.28,'20297a'),(.55,'141b5a'),(1,'0d1246')]
def paint(d,night):
    y=d[...,1]; az=np.arctan2(d[...,0],d[...,2]); warm=.5+.5*np.cos(az)
    c=ramp(y,NIGHT if night else DAY)
    if not night: c=c+(hx('ffc6b0')-c)*(ss(.30,.0,np.abs(y-.04))*.45*warm**2)[...,None]
    p=d*np.array([1,3.0,1])+np.array([5.3,1.7,9.1]); w=np.stack([noise(p,2.3,k) for k in range(3)],-1); n=fbm(p+w*.22,2.2)
    band=ss(-.02,.08,y)*ss(.56,.26,y); cov=ss(.49,.64,n)*band; core=ss(.54,.70,n)*band; lit=ss(-.02,.05,n-fbm(p+w*.22+np.array([0,.10,0]),2.2))
    if night: a,b,k=hx('3c46a2'),hx('6a72cc'),.42
    else: a,b,k=hx('a86cc8'),hx('ffc2da'),.85
    cl=a+(b-a)*lit[...,None]; c=c+(cl-c)*(cov*k*(.65+.35*core))[...,None]
    return c
def face(yaw,pitch,night,stars):
    v,u=np.mgrid[0:S,0:S]; u=(u+.5)/S*2-1; v=1-(v+.5)/S*2
    if pitch==0: f=np.stack([u,v,np.ones_like(u)],-1)
    else: f=np.stack([u,np.full_like(u,pitch),-v*pitch],-1)
    a=np.radians(yaw); f=f/np.linalg.norm(f,axis=-1,keepdims=True)
    d=np.stack([f[...,0]*np.cos(a)+f[...,2]*np.sin(a),f[...,1],-f[...,0]*np.sin(a)+f[...,2]*np.cos(a)],-1)
    im=np.clip(paint(d,night),0,255)
    im=Image.fromarray(np.clip(im+np.random.default_rng(1).normal(0,.8,im.shape),0,255).astype('uint8'))
    if stars and pitch>=0:
        r=np.random.default_rng(int(yaw)+pitch*999); L=Image.new('L',(S,S)); q=L.load()
        for _ in range(420 if pitch==0 else 560):
            x,y=r.integers(2,S-2,2); 
            if pitch==0 and y>S*.42: continue
            b=int(r.uniform(70,255)**1); q[int(x),int(y)]=b
            if r.random()<.16:
                for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)): q[int(x+dx),int(y+dy)]=int(b*.55)
        im=Image.fromarray(np.clip(np.array(im,float)+np.array(L.filter(ImageFilter.GaussianBlur(.6)),float)[...,None]*np.array([1.2,1.3,1.6]),0,255).astype('uint8'))
    return im
def moon():
    n=512; v,u=np.mgrid[0:n,0:n]; x=(u+.5)/n*2-1; y=1-(v+.5)/n*2; r=np.hypot(x,y)/.72; z=np.sqrt(np.clip(1-r*r,0,1)); p=np.stack([x/.72,y/.72,z],-1)
    m=ss(.48,.60,fbm(p+3,1.7)); c=hx('f2f0ff')+(hx('b9b6e2')-hx('f2f0ff'))*(m*.75)[...,None]; c=c+(hx('ffffff')-c)*(ss(.62,.72,fbm(p,5))*.4)[...,None]
    r2=np.random.default_rng(4)
    for _ in range(26):
        a,b=r2.uniform(-.8,.8,2); q=np.hypot(p[...,0]-a,p[...,1]-b); R=r2.uniform(.03,.11); c=c+(hx('a9a6d8')-c)*(ss(R,R*.7,q)*.30)[...,None]
    c*=(.90+.10*z)[...,None]; edge=ss(1.0,.975,r); halo=np.clip(1-(r-1)/.38,0,1)**2.4*.42*(r>=.97)
    al=np.maximum(edge,halo); c=c*edge[...,None]+hx('c3c4ff')*(1-edge[...,None])
    Image.fromarray(np.dstack([np.clip(c,0,255),al*255]).astype('uint8'),'RGBA').save('sky/Moon.png')
if __name__=='__main__':
    for nm,nt in ((('Day',False),) if sys.argv[1]=='d' else (('Night',True),)):
        fs=[face(k*90,0,nt,nt) for k in range(4)]
        for k,f in enumerate(fs): f.save(f'sky/{nm}{k}.png')
        face(0,1,nt,nt).save(f'sky/{nm}Up.png'); face(0,-1,nt,False).save(f'sky/{nm}Dn.png')
        strip=Image.new('RGB',(1600,400)); [strip.paste(f.resize((400,400)),(i*400,0)) for i,f in enumerate(fs)]; strip.save(f'sky/_{nm}.png')
    moon()
