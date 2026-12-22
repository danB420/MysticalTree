from foxhead import *
import trees as TT
TT.fresh()
S=Sculpt(); LK=[]
def lk(a,b,n,w,th,mirror=False):
    v,f=lock(a,b,n,w,th); LK.append((v,f,0))
    if mirror: v,f=mir(v,f); LK.append((v,f,0))
# torso, neck
S.add(ell((0,.72,2.2),(.52,.60,.80),.12)).add(ell((0,-.1,2.38),(.47,1.0,.56)),.3).add(ell((0,-.95,2.38),(.50,.62,.60)),.3)
S.add(cone((0,.80,2.6),(0,1.12,3.25),.48,.36),.25)
# head: hand-placed planes from the reference (foxhead.py)
HO,HS=A(0,2.02,2.90),1.13
hV,hF,hP=head(); hV=hV*HS+HO
# front legs
S.add(ell((.33,.62,2.1),(.24,.40,.66)),.12,True).add(cone((.37,.66,1.7),(.37,.70,.95),.25,.175),.12,True).add(cone((.37,.70,.95),(.37,.74,.28),.175,.165),.05,True)
S.add(ell((.38,.90,.17),(.20,.29,.17)),.10,True)
for d in (-.12,0,.12): S.add(ell((.38+d,1.09-abs(d)*.4,.125),(.075,.13,.115)),.025,True)
# hind legs
S.add(ell((.35,-1.0,2.0),(.28,.50,.66),-.25),.12,True).add(cone((.41,-.82,1.62),(.41,-1.34,.92),.27,.15),.12,True).add(cone((.41,-1.34,.92),(.41,-1.24,.28),.15,.16),.05,True)
S.add(ell((.42,-1.06,.17),(.20,.30,.17)),.10,True)
for d in (-.12,0,.12): S.add(ell((.42+d,-.86-abs(d)*.4,.125),(.075,.13,.115)),.025,True)
# chest ruff and a few locks on the silhouette
for a,b,n,w in (((0,1.12,2.45),(0,1.30,1.80),(0,1,.3),.30),((.30,.98,2.75),(.42,1.14,2.32),(.5,1,.3),.20),((.24,.96,2.1),(.24,1.06,1.45),(.3,1,0),.20)): lk(a,b,n,w,.12,True)

# tail: slim root, full brush, flame tip
C=[A(0,-1.42,2.50,.20),A(0,-1.85,2.34,.36),A(0,-2.35,2.05,.54),A(0,-2.9,1.86,.62),A(0,-3.4,1.94,.48),A(0,-3.75,2.16,.24)]
for a,b in zip(C,C[1:]): S.add(cone(a[:3],b[:3],a[3],b[3]),.12)
for a,b,n,w in (((0,-3.35,2.1),(0,-4.6,2.85),(1,0,0),.40),((0,-3.0,2.2),(0,-3.85,2.86),(1,0,0),.30),((0,-3.1,1.8),(0,-4.2,2.12),(1,0,0),.32)): lk(a,b,n,w,.17)
for a,b,w in (((.28,-3.1,2.05),(.38,-3.95,2.36),.2),((.33,-2.6,1.95),(.44,-3.2,1.95),.2)): lk(a,b,(1,0,0),w,.12,True)
dens=lambda p: np.where(p[:,2]<.45,4.5,1.)
V,F=S.mesh((-1.2,-4.6,-.04),(1.2,2.4,3.75),.03,int(sys.argv[1]) if len(sys.argv)>1 else 1700,dens)
eV,eF,eK=foxear(); eV=eV*HS+HO; E2=[]
for a,b,w in (((.52,-.74,.70),(.70,-.74,1.10),.075),((.46,-.70,.80),(.55,-.70,1.13),.055)):      # pale fur in the ear
    v,f=lock(A(*a)*HS+HO,A(*b)*HS+HO,(.4,1,.1),w*HS,.045); E2+=[(v,f,6),(*mir(v,f),6)]
nb=len(F); plane=planes(V,F,130,lambda c:np.where(c[:,2]<.5,.16,.36)); p0=plane.max()+2; p0+=p0%2
V,F,tag=join([(V,F,0),*LK,(hV,hF,3),(eV,eF,4+(eK==2)),(*mir(eV,eF),4+(eK==2)),*E2]); nl=sum(len(l[1]) for l in LK); tag[(tag==5)]=5
p1=p0+hP.max()+2; p1+=p1%2; plane=np.concatenate([plane,p1+np.arange(nl)//2,p0+hP,p1+nl+np.arange(len(F)-nb-nl-len(hF))])
rim=np.concatenate([eK==1,eK==1]); ei=len(F)-sum(len(e[1]) for e in E2)-len(rim); tag[ei:ei+len(rim)][rim]=7
S.add(ell(tuple(HO+A(0,-.62,.55)*HS),(.5,.56,.52)),.05)      # stand-in for the occlusion bake only
print('tris',len(F),'size',np.round(V.max(0)-V.min(0),2))
R=lambda s:np.array([hexc(h) for h in s.split()])
FOX,CREAM,DARK,PINK,NOSE=R('5c3422 9c5c38 c98a58'),R('a08270 dabda4 f2dfcc'),R('2a1616 4a2a26 74493c'),R('8e5058 c98a88 ecbcb0'),R('3a2020 6e3c38 a0645a')
BLACK=R('1c100e 1c100e 1c100e')
def colour(P,N,tag):
    ax=np.abs(P[:,0]); y,z=P[:,1],P[:,2]; n=len(P); out=np.repeat(FOX[None],n,0); flat=np.zeros(n)
    def lay(m,c): out[m]=c
    wob=.10*(vnoise(P,.22,1)-.5)
    body=tag==0; trunk=body
    # throat, chest, belly
    front=(y-(.80+.55*ax)+wob+.10*saw(z*2.6+ax*2)); lay(trunk&(front>0)&(z>1.25)&(ax<.52)&(y>.3),CREAM)
    lay(trunk&(z<1.98+.12*saw(y*2.4)+wob)&(ax<.40)&(y>-.75)&(y<.75)&(N[:,2]<.35),CREAM)
    # legs: cream inside, feet and front edge; brown sleeve ends in a ragged point
    fl=trunk&(y>.2)&(z<1.75); lay(fl&(z<.72+.45*np.clip((y-.62)/.2,-1,1)+.16*saw(ax*5+y*2)+wob),CREAM); lay(fl&(ax<.30)&(N[:,0]*np.sign(P[:,0])<-.2),CREAM)
    hl=trunk&(y<-.45)&(y>-1.9)&(z<2.15); lay(hl&(z<.62+.55*np.clip((y+1.12)/.22,-1,1)+.14*saw(ax*5+y*2)+wob),CREAM); lay(hl&(y>-.66+.35*(1.55-z)*0+.10*saw(z*3)+wob)&(z>.9),CREAM); lay(hl&(ax<.30)&(N[:,0]*np.sign(P[:,0])<-.2),CREAM)
    # tail tip
    s=-y; lay(body&(s>3.12+.42*saw(np.arctan2(P[:,0],z-2.)*.80+.25)+wob),CREAM)
    # face, in head coordinates
    hd=tag==3; q=(P-HO)/HS; hx,hy,hz=np.abs(q[:,0]),q[:,1],q[:,2]; edge=.012*(vnoise(P,.12,4)-.5)
    under=.405-.10*np.clip((hx-.12)/.22,0,1)+.10*np.clip((hx-.40)/.25,0,1)*np.clip((.75-hx)/.1,0,1)+edge           # cream line: high by the nose, dips under the eye, rises along the cheek
    lay(hd&(hz<under)&(hy>-.95),CREAM)
    lay(hd&(hx<np.interp(hz,[.40,.62,.80,1.02],[.125,.085,.065,.0]))&(hz>.38)&(hz<1.02)&(hy>-.5),CREAM)                           # blaze
    ec,eo_,up=A(.312,-.342,.555),nz(A(.31,-.255,.05)),A(0,0,1.); en=nz(np.cross(up,eo_)); en=en*np.sign(en[1]); up=np.cross(eo_,en); up=up*np.sign(up[2])
    Q=np.stack([hx,hy,hz],-1)-ec; u,v=Q@eo_,Q@up; near=hd&(np.abs(Q@en)<.2)&(hy>-.62); v=v-.24*u; u=u*1.06; v=v*1.13
    TAN=R('b98352 cf9a62 e0b27c')
    lay(near&(((u+.055)/.075)**2+((v-.215-.25*(u+.05))/.036)**2<1),R('cfa27c dfb892 ecc9a6'))                             # brow spot
    top=lambda w,h:h*np.sqrt(np.clip(1-np.clip((u+.02)/w,-1,1)**2,0,1)); bot=lambda w,h:h*(1-np.clip(np.abs(u)/w,0,1)**2.4)
    lay(near&(np.abs(u)<.20)&(v<.05)&(v>-bot(.20,.165)),TAN)                                                                     # gold patch under the eye
    lash=near&(np.abs(u)<.175)&(v<top(.19,.150)+.012*(u>0))&(v>-bot(.175,.112)); lay(lash,BLACK); flat[lash]=1
    fl=near&(u>.12)&(u<.255)&(v>.045+.55*(u-.12))&(v<.105+.36*(u-.12)); lay(fl,BLACK); flat[fl]=1                              # outer lash flick
    ir=near&(np.abs(u+.006)<.142)&(v<top(.155,.108))&(v>-bot(.150,.098)); g=np.clip((v+.095)/.15,0,1)[:,None]; g=g*g*(3-2*g)
    col=hexc('7e5230')*(1-g)+hexc('241512')*g; out[ir]=np.repeat(col[ir][:,None],3,1); flat[ir]=1
    pu=ir&(((u+.004)/.066)**2+((v-.012)/.080)**2<1); lay(pu,R('140c0c 140c0c 140c0c')); flat[pu]=1
    hi=ir&((((u-.040)/.030)**2+((v-.050)/.030)**2<1)|(((u+.052)/.013)**2+((v+.040)/.014)**2<1)); lay(hi,R('fff8ee fff8ee fff8ee')); flat[hi]=1
    lay(hd&(hy>.00)&(hz>.262)&(hx<.085*np.clip((hz-.235)/.06,0,1))&(hz<.37),NOSE)
    MO=R('4e2c28 4e2c28 4e2c28'); mz=.168-.045*np.sin(np.clip(hx/.17,0,1)*math.pi)+.05*np.clip((hx-.12)/.12,0,1)
    lay(hd&(np.abs(hz-mz)<.0085)&(hx<.215)&(hy>-.25),MO); lay(hd&(hx<.007)&(hz<.27)&(hz>.165)&(hy>-.12),MO)
    lay(hd&(hy<-.70)&(hz<.60+.12*saw(hx*3.))&(hz>=under),R('4a241c 7a452e 9c6040'))                                                # shaded fur behind the cheek
    # ears: dark edge, pink inside, brown shell with dark upper half
    t=np.clip((hz-.62)/1.34,0,1); lay(tag==7,DARK); lay((tag==7)&(t<.42)&(hx<.62),FOX); lay(tag==5,PINK); low=((tag==5)|(tag==7))&(hz<1.16+.16*saw(hx*4.5))&(hz<1.02+(hx-.50)*1.1); lay(low,CREAM); lay((tag==4)&(t>.62+.10*saw(hx*4)),DARK); lay(tag==6,CREAM)
    toe=body&(z<.20)&(((y>1.0)&(y>.5))|((y<-.72)&(y>-.95)))&(np.minimum(np.abs(ax-.33+.0-np.where(y>0,0,.04)),np.abs(ax-.44-np.where(y>0,0,.04)))<.011); lay(toe,R('8a6456 8a6456 8a6456'))
    lay(np.abs(P[:,0]*0+1)*0>1,BLACK)
    return out,flat
o,uv=unwrap('Foxcat',V,F,lambda c:2.2 if c[2]>2.95 and c[1]>1.25 and c[2]<4.1 else 1.)
pth=paint('Foxcat',V,F,tag,uv,S,colour,1024,plane=plane)
finish('Foxcat',o,pth)

D='/mnt/project-files/MysticalTreeReworked/ForestKit/creatures2/'; import os,shutil; os.makedirs(D,exist_ok=True)
bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.export_scene.fbx(filepath=D+'Foxcat.fbx',use_selection=True,path_mode='STRIP',mesh_smooth_type='FACE',add_leaf_bones=False,axis_forward='-Z',axis_up='Y'); shutil.copy(pth,D)
