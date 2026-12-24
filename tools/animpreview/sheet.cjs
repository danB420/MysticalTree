// node sheet.cjs <frames.json> <out.png> [view] [cell]   view: front | side | back | left | top | under (scenes in the water lie flat)
// Draws every frame of every scene as a contact sheet. Needs three (npm) in $VIEW and the FBX files next to it.
const fs = require('fs'), path = require('path'), http = require('http');
const { chromium } = require('playwright');
const VIEW = process.env.VIEW || '/tmp/view';
const [, , json, out, view = 'front', cell = '210'] = process.argv;
const page = `<!doctype html><body style="margin:0;background:#8b93a0"><script type="importmap">{"imports":{"three":"/node_modules/three/build/three.module.js","three/addons/":"/node_modules/three/examples/jsm/"}}</script>
<script type="module">
import * as T from 'three'; import {ConvexGeometry} from 'three/addons/geometries/ConvexGeometry.js'; import {FBXLoader} from 'three/addons/loaders/FBXLoader.js';
const data = await (await fetch('/data.json')).json(); const S=${+cell}, view='${view}';
const cols=Math.max(...data.scenes.map(s=>s.frames.length)), rows=data.scenes.length;
const r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true}); r.setSize(cols*S,rows*S); document.body.append(r.domElement); r.setScissorTest(true);
const tl=new T.TextureLoader();
const M=a=>{const m=new T.Matrix4();m.set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);return m};
const cache={}; async function fbx(f){return cache[f]??=await new FBXLoader().loadAsync('/'+f)}
const FACE={sword:'w_sword_starter',dagger:'w_dagger_thornfang',axe:'w_axe_mossbite',mace:'w_mace_stagsong',greatsword:'w_greatsword_rootcleaver',warstaff:'w_warstaff_emberroot',wand:'w_wand_starter',staff:'w_staff_dewlight',bow:'w_bow_starter',greatbow:'w_greatbow_oakheart',crossbow:'w_crossbow_briar',skull:'w_skull_starter'};
let weapons=null, atlas=null;
async function weapon(kind){ if(!weapons){weapons=await fbx('Weapons.fbx');weapons.updateMatrixWorld(true);atlas=await tl.loadAsync('/WeaponAtlas.png');atlas.flipY=true;atlas.colorSpace=T.SRGBColorSpace; }
 let m;weapons.traverse(o=>{if(o.isMesh&&o.name===FACE[kind])m=o}); const g=m.geometry.clone().applyMatrix4(m.matrixWorld); const ref={};weapons.traverse(o=>{if(/^Ref/.test(o.name))ref[o.name]=new T.Vector3().setFromMatrixPosition(o.matrixWorld)}); window.ref=ref;
 g.scale(.01,.01,.01); g.computeBoundingBox(); window.bb=(window.bb||{});window.bb[kind]=g.boundingBox; const off=ref; return new T.Mesh(g,new T.MeshLambertMaterial({map:atlas,side:2}))}
const COL={Head:'#e8b98f',UpperTorso:'#3f6fb0',LowerTorso:'#35507a',RightUpperArm:'#d0693f',RightLowerArm:'#e08a5c',RightHand:'#ffcf9f',LeftUpperArm:'#3e9d6d',LeftLowerArm:'#60bd8c',LeftHand:'#ffcf9f',RightUpperLeg:'#8a4030',RightLowerLeg:'#a85a46',RightFoot:'#4a2a22',LeftUpperLeg:'#2c6b4c',LeftLowerLeg:'#43895f',LeftFoot:'#1d4030'};
const eye={front:[-7,2.5,-10],side:[-13,1.5,0],back:[6,4,10],left:[13,1.5,0],top:[0.01,14,-0.5],under:[4,-12,-6]}[view];
const eyeR={front:[7,2.5,-10],side:[13,1.5,0]}[view]||eye;
for(let i=0;i<rows;i++){const sc=data.scenes[i]; const scene=new T.Scene(); scene.background=new T.Color(i%2?'#98a0ad':'#8b93a0'); scene.add(new T.HemisphereLight('#fff','#667',2.2)); const L=new T.DirectionalLight('#fff',2);L.position.set(-3,8,-6);scene.add(L);
 const floor=new T.Mesh(new T.PlaneGeometry(9,9),new T.MeshLambertMaterial({color:'#707a6a'}));floor.rotation.x=-Math.PI/2;floor.position.y=-3.01;scene.add(floor); const grid=new T.GridHelper(80,80,'#4a5245','#5d6757');grid.position.y=-3;scene.add(grid);
 const nodes={}; for(const p in sc.frames[0].parts){const k=p.replace(/^(Left|Right)/,'');const b=data.size[p],s=b.size;const m=new T.Mesh(b.hull?new ConvexGeometry(b.hull.map(v=>new T.Vector3(...v))):new T.BoxGeometry(s[0]*(k==='Head'?1:.85),s[1],s[2]*.85),new T.MeshLambertMaterial({color:COL[p],flatShading:true}));m.matrixAutoUpdate=false;scene.add(m);nodes[p]=m;
  if(p==='Head'){for(const x of [-.25,.25]){const e=new T.Mesh(new T.BoxGeometry(.14,.22,.05),new T.MeshBasicMaterial({color:'#222'}));e.position.set(x,.08,-.61);m.add(e)}}}
 const w=await weapon(sc.kind); w.matrixAutoUpdate=false; scene.add(w); const str=[0,1].map(()=>{const l=new T.Mesh(new T.CylinderGeometry(.03,.03,1),new T.MeshBasicMaterial({color:'#fff'}));scene.add(l);l.visible=false;return l});
 const arrow=new T.Mesh(new T.CylinderGeometry(.05,.05,3.5),new T.MeshBasicMaterial({color:'#ffe08a'}));scene.add(arrow);
 const cam=new T.PerspectiveCamera(30,1,.1,100); const E=view==='front'||view==='side'?(sc.rest?eye:eyeR):eye; cam.position.set(E[0]*1.15,E[1]*1.15,E[2]*1.15);cam.lookAt(0,-.4,0);
 for(let c=0;c<sc.frames.length;c++){const f=sc.frames[c]; for(const p in f.parts)nodes[p].matrix.copy(M(f.parts[p])); w.matrix.copy(M(f.weapon)); grid.position.z=((-f.x)%1+1)%1*-1; floor.position.y=-3.01-f.y;grid.position.y=-3-f.y;
  arrow.visible=false; if(sc.rest!=null&&f.pose.Sg>.5){const wm=M(f.weapon);const n=new T.Vector3(0,0,f.pose.Sd).applyMatrix4(wm), h=new T.Vector3(0,0,f.pose.Sd-3.5).applyMatrix4(wm);arrow.visible=true;arrow.position.copy(n).add(h).multiplyScalar(.5);arrow.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),h.clone().sub(n).normalize());}
  if(f.flat){const tilt=new T.Matrix4().makeRotationX(-Math.PI/2);for(const p in f.parts)nodes[p].matrix.premultiply(tilt);w.matrix.premultiply(tilt);floor.visible=grid.visible=false}
  r.setViewport(c*S,(rows-1-i)*S,S,S);r.setScissor(c*S,(rows-1-i)*S,S,S);scene.updateMatrixWorld(true);r.render(scene,cam);
  const d=document.createElement('div');d.style.cssText='position:absolute;font:11px sans-serif;color:#fff;left:'+(c*S+4)+'px;top:'+(i*S+2)+'px';d.textContent=(c?'':sc.name+'  ')+f.t.toFixed(2);document.body.append(d)}}
window.done=true;
</script>`;
const srv = http.createServer((q, s) => {
	const u = q.url.split('?')[0];
	if (u === '/') return s.writeHead(200, { 'content-type': 'text/html' }).end(page);
	const f = u === '/data.json' ? json : path.join(VIEW, u);
	fs.readFile(f, (e, b) => e ? s.writeHead(404).end() : s.writeHead(200, { 'content-type': /js$/.test(u) ? 'text/javascript' : 'application/octet-stream' }).end(b));
}).listen(0, async () => {
	const d = JSON.parse(fs.readFileSync(json));
	const cols = Math.max(...d.scenes.map(s => s.frames.length));
	const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
	const p = await b.newPage({ viewport: { width: cols * cell, height: d.scenes.length * cell } });
	p.on('console', m => /WebGL|GPU|GL Driver/.test(m.text()) || console.log(m.text())); p.on('pageerror', e => console.log('ERR', e.message));
	await p.goto(`http://localhost:${srv.address().port}/`);
	await p.waitForFunction('window.done', null, { timeout: 60000 });
	if (process.env.INFO) console.log(JSON.stringify(await p.evaluate(() => ({ ref: window.ref, bb: window.bb }))));
	await p.screenshot({ path: out });
	await b.close(); srv.close();
});
