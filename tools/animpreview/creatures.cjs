// node creatures.cjs <frames.json> <out.png> [view] [cell]   view: side | front | back
// Contact sheet of creature scenes. $VIEW holds three (npm), Creatures.fbx, Beasts.fbx and their pictures.
const fs = require('fs'), path = require('path'), http = require('http');
const { chromium } = require('playwright');
const VIEW = process.env.VIEW || '/tmp/view';
const [, , json, out, view = 'side', cell = '200'] = process.argv;
const page = `<!doctype html><body style="margin:0"><script type="importmap">{"imports":{"three":"/node_modules/three/build/three.module.js","three/addons/":"/node_modules/three/examples/jsm/"}}</script>
<script type="module">
import * as T from 'three'; import {FBXLoader} from 'three/addons/loaders/FBXLoader.js';
const data=await (await fetch('/data.json')).json(), S=${+cell}, view='${view}';
const cols=Math.max(...data.scenes.map(s=>s.frames.length)), rows=data.scenes.length;
const r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true}); r.setSize(cols*S,rows*S); document.body.append(r.domElement); r.setScissorTest(true);
const M=a=>{const m=new T.Matrix4();m.set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);return m};
const tl=new T.TextureLoader(), cache={}; const get=async f=>cache[f]??=await new FBXLoader().loadAsync('/'+f);
const tex=async f=>{if(!cache[f]){const t=await tl.loadAsync('/'+f);t.colorSpace=T.SRGBColorSpace;cache[f]=t}return cache[f]};
for(let i=0;i<rows;i++){const sc=data.scenes[i], bear=sc.model==='RuneBear'; const fbx=await get(bear?'Beasts.fbx':'Creatures.fbx'); fbx.updateMatrixWorld(true); const map=await tex(bear?'RuneBear_A.png':'CreatureAtlasA.png');
 const scene=new T.Scene(); scene.background=new T.Color(i%2?'#98a0ad':'#8b93a0'); scene.add(new T.HemisphereLight('#fff','#778',2.4)); const L=new T.DirectionalLight('#fff',1.8);L.position.set(-5,9,-4);scene.add(L);
 const floor=new T.Mesh(new T.PlaneGeometry(60,60),new T.MeshLambertMaterial({color:'#707a6a',transparent:true,opacity:.8}));floor.rotation.x=-Math.PI/2;floor.position.y=-.02;scene.add(floor); const grid=new T.GridHelper(80,40,'#3a4235','#59634f');scene.add(grid);
 const nodes={}; for(const p in sc.frames[0].parts){let m=null;fbx.traverse(o=>{if(o.isMesh&&o.name===sc.model+'_'+p)m=o});if(!m){console.log('no mesh',sc.model,p);continue}
  const g=m.geometry.clone().applyMatrix4(m.matrixWorld);g.scale(.01,.01,.01);const n=new T.Mesh(g,new T.MeshLambertMaterial({map,side:2}));n.matrixAutoUpdate=false;scene.add(n);nodes[p]=n}
 const h=sc.height, D=(bear?4.3:h<2?7:h<3?5.2:4.1)*h; const cam=new T.PerspectiveCamera(32,1,.1,300); const E={side:[1,.25,0],front:[.75,.4,-1],back:[.7,.5,1]}[view]; const e=new T.Vector3(...E).normalize().multiplyScalar(D*1.35); cam.position.set(e.x,e.y+h*.9,e.z);cam.lookAt(0,h*.95,0);
 for(let c=0;c<sc.frames.length;c++){const f=sc.frames[c]; for(const p in nodes)nodes[p].matrix.copy(M(f.parts[p])); grid.position.set(0,-f.y,((f.x)%2+2)%2);floor.position.y=-.02-f.y;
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
	await p.screenshot({ path: out });
	await b.close(); srv.close();
});
