// SCALE=.3 node shot.cjs ... shrinks a giant to the size of the stage
// node shot.cjs name out.png W H cols "az,el,dist,tx,ty,tz[,clip,t]" ...   (az 0 = front, 90 = its left side towards us)
const { chromium } = require('playwright'), fs = require('fs');
const [,, name, out, W, H, cols, ...cams] = process.argv, D = process.env.CRITTERWORK || '/tmp/critter';
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage();
  p.on('pageerror', (e) => console.log('ERR', e.message));
  await p.setContent('<body style="margin:0"></body>');
  await p.addScriptTag({ path: D + '/viewer.bundle.js' });
  const d = fs.readFileSync(`${D}/${name}.json`, 'utf8'), t = 'data:image/png;base64,' + fs.readFileSync(`${D}/${name}.png`).toString('base64');
  await p.evaluate(`window.D=${d}`);
  const u = await p.evaluate(async ({ t, W, H, cols, cams, process_nolabel, K }) => {
    const { makeCritter, makeStage, THREE } = window.Critter;
    const im = new Image(); im.src = t; await im.decode();
    const tx = new THREE.Texture(im); tx.needsUpdate = true;
    const cv = document.createElement('canvas'), st = makeStage(cv, { keep: true });
    st.r.setSize(W, H, false); st.cam.aspect = W / H; st.cam.updateProjectionMatrix();
    const c = makeCritter(window.D, tx); c.mesh.scale.setScalar(K); st.s.add(c.mesh);
    const o = document.createElement('canvas'); o.width = W * cols; o.height = H * Math.ceil(cams.length / cols); const g = o.getContext('2d');
    cams.forEach((s, i) => {
      const [az, el, di, x, y, z, clip, time] = s.split(',').map((v, j) => (j > 1 && j < 6 ? v * K : v));
      if (clip) c.apply(clip, +time);
      const a = az * Math.PI / 180, e = el * Math.PI / 180, q = new THREE.Vector3(+x, +z, -y);
      st.cam.position.set(q.x - Math.sin(a) * Math.cos(e) * di, q.y + Math.sin(e) * di, q.z - Math.cos(a) * Math.cos(e) * di); st.cam.lookAt(q);
      st.r.render(st.s, st.cam); g.drawImage(cv, (i % cols) * W, Math.floor(i / cols) * H);
      if (clip && !process_nolabel) { g.fillStyle = '#fff'; g.font = '15px sans-serif'; g.fillText(clip + ' ' + time, (i % cols) * W + 8, Math.floor(i / cols) * H + 20); }
    });
    return o.toDataURL('image/png');
  }, { t, W: +W, H: +H, cols: +cols, cams, process_nolabel: !!process.env.NOLABEL, K: +(process.env.SCALE || 1) });
  fs.writeFileSync(out, Buffer.from(u.split(',')[1], 'base64'));
  await b.close();
})();
