"""writes the measured cave data and weapon light colours into tools/worldgen/PropKit.luau"""
import json,re,os
W=os.environ.get('PROP_OUT','/tmp/propart/out'); F=__file__.rsplit('/',2)[0]+'/worldgen/PropKit.luau'; s=open(F).read()
c=json.load(open(W+'/cave.json'))['HiddenCave']; w=json.load(open(W+'/weapons.json')); r=lambda v:f'{round(float(v),1)+0:g}'; T=lambda *v:'{ '+', '.join(r(x) for x in v)+' }'
def block(k,rows): return f'\t{k} = {{\n'+''.join(f'\t\t{x},\n' for x in rows)+'\t},\n'
R=[T(x*.75,z,-(y*.75+1)) for x,y,z in c['roots']]; M=[T(x,z,-y) for x,y,z in c['moss'][:6]]
t='local CAVE = {\n\tarrival = { 0, 3, 45 }, -- facing -Z, towards the altar\n\tchest = { 0, 3, -47 }, -- top of the altar; the chest looks towards +Z\n\texit = { 0, 1, 57 }, -- the small pool in the entry nook\n'
t+=block('pools',[T(x,-y,rx,ry) for x,y,rx,ry in ((-19,-8,11.5,8.5),(21,18,10.5,12),(0,-57,6.4,5.2))])+block('rootLights',R)+block('mossLights',M)+block('drips',[T(x,z,-y) for x,y,z in c['drips']])+block('stalagmites',[T(x,-y,q,h) for x,y,q,h in c['stalagmites']]+[T(-24,-24,3.6,40),T(27,14,3.4,40)])
t+=block('floor',[T(x0,-y1,x1,-y0,z) for x0,y0,x1,y1,z in c['colliders']['floor']])+block('walls',[T(a,-b,d,-e) for a,b,d,e in c['colliders']['walls']])+'}\n'
s=re.sub(r'(--#CAVE\n).*?(--#END)',lambda m:m[1]+t+m[2],s,flags=re.S)
g='local WEAPON_LIGHT: { [string]: Color3 } = {\n'+''.join(f'\t{k} = Color3.fromRGB({int(v["glow"][:2],16)}, {int(v["glow"][2:4],16)}, {int(v["glow"][4:],16)}),\n' for k,v in w.items() if v['glow'])+'}\n'
s=re.sub(r'(--#WEAPONS\n).*?(--#END)',lambda m:m[1]+g+m[2],s,flags=re.S); open(F,'w').write(s)
