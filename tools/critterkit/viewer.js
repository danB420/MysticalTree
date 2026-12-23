// Creature viewer: window.CRITTERS = [{name, v, f, uv, w, b, bones, clips, tex}] -> skinned, flat shaded, with cross-fades.
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';

const conv = (x, y, z) => [x, z, -y];

export function makeCritter(d, tex) {
  const n = d.f.length;
  const pos = new Float32Array(n * 9), uv = new Float32Array(n * 6), sw = new Float32Array(n * 12), si = new Uint16Array(n * 12);
  for (let i = 0; i < n; i++) for (let k = 0; k < 3; k++) {
    const v = d.f[i][k], o = i * 3 + k;
    pos.set(conv(...d.v[v]), o * 3);
    uv.set(d.uv[i][k], o * 2);
    sw.set(d.w[v], o * 4);
    si.set(d.b[v], o * 4);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  g.setAttribute('skinWeight', new THREE.BufferAttribute(sw, 4));
  g.setAttribute('skinIndex', new THREE.BufferAttribute(si, 4));
  g.computeVertexNormals();
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  const glow = new Set(d.glow || []), lit = new THREE.MeshStandardMaterial({ map: tex, roughness: 1, metalness: 0, flatShading: true });
  if (glow.size) for (let i = 0, a = 0; i < n; i = a) {        // runs of faces that glow or don't
    while (a < n && glow.has(a) === glow.has(i)) a++;
    g.addGroup(i * 3, (a - i) * 3, glow.has(i) ? 1 : 0);
  }
  const m = new THREE.SkinnedMesh(g, glow.size ? [lit, new THREE.MeshBasicMaterial({ color: d.glowColor })] : lit);
  m.castShadow = m.receiveShadow = true;
  m.frustumCulled = false;
  const by = {}, list = d.bones.map((b) => {
    const o = new THREE.Bone();
    o.name = b.n;
    by[b.n] = { o, h: new THREE.Vector3(...conv(...b.h)), p: b.p };
    return o;
  });
  for (const b of d.bones) {
    const e = by[b.n];
    e.rest = e.h.clone();
    if (b.p) { e.rest.sub(by[b.p].h); by[b.p].o.add(e.o); } else m.add(e.o);
    e.o.position.copy(e.rest);
  }
  m.updateMatrixWorld(true);
  m.bind(new THREE.Skeleton(list));
  const q1 = new THREE.Quaternion(), q2 = new THREE.Quaternion(), v1 = new THREE.Vector3();
  // pose at time t, blended over the current pose with weight k
  function apply(clip, t, k = 1) {
    const c = d.clips[clip];
    if (!c) return;
    let x = t * c.fps;
    const last = c.n - 1;
    x = c.loop ? ((x % last) + last) % last : Math.min(Math.max(x, 0), last);
    const i = Math.min(Math.floor(x), last - 1), u = x - i;
    for (const b in by) {
      if (!c.q[b]) { by[b].o.quaternion.slerp(q1.identity(), k); continue; }
      const a = c.q[b], s = i * 4;
      q1.set(a[s], a[s + 2], -a[s + 1], a[s + 3]);
      q2.set(a[s + 4], a[s + 6], -a[s + 5], a[s + 7]);
      q1.slerp(q2, u);
      by[b].o.quaternion.slerp(q1, k);
    }
    for (const b in by) {
      const a = c.p[b], r = by[b].rest;
      if (a) {
        const s = i * 3, f = (j) => a[s + j] + (a[s + 3 + j] - a[s + j]) * u;
        v1.set(r.x + f(0), r.y + f(2), r.z - f(1));
      } else v1.copy(r);
      by[b].o.position.lerp(v1, k);
    }
  }
  return { mesh: m, apply, data: d, bones: by };
}

export function makeStage(canvas, opts = {}) {
  const r = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: !!opts.keep });
  r.shadowMap.enabled = true;
  r.shadowMap.type = THREE.PCFSoftShadowMap;
  const s = new THREE.Scene();
  const bg = new THREE.Color(opts.bg || '#2f2a42');
  s.background = bg;
  s.add(new THREE.HemisphereLight('#fff3ea', '#8a7a90', 1.75));
  const key = new THREE.DirectionalLight('#fff0dd', 2.1);
  key.position.set(-6, 11, -8);
  key.castShadow = true;
  key.shadow.mapSize.set(2048, 2048);
  Object.assign(key.shadow.camera, { left: -9, right: 9, top: 9, bottom: -9, near: 1, far: 40 });
  key.shadow.normalBias = .03;
  s.add(key, key.target);
  const floor = new THREE.Mesh(new THREE.CircleGeometry(60, 48), new THREE.MeshStandardMaterial({ color: opts.floor || '#37314c', roughness: 1 }));
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  s.add(floor);
  s.fog = new THREE.Fog(bg, 24, 55);
  const cam = new THREE.PerspectiveCamera(28, 1, .1, 100);
  return { r, s, cam, key, floor, THREE, OrbitControls };
}
window.Critter = { makeCritter, makeStage, THREE, OrbitControls };
