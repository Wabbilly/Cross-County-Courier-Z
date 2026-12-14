// Exports the two leads from the Dev Tool's people.html (three.js r128) to skinned GLBs for Godot, plus each one's ragdoll rig.
// usage: node export_people.js <people.html> <out dir>
// Needs: npm i three@0.128.0 (next to this script) and Playwright with Chrome.
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/npm-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const three = f => path.join(__dirname, 'node_modules/three', f);
const WHO = { greaser: 'greaser', seventies: 'seventies' };

// Runs inside the page. Builds one character as: a skeleton of 11 bones (Godot humanoid names), a Body mesh, and one mesh per
// switchable piece of crew gear (bare hands, gloved hands, sunglasses, holstered handgun), all skinned to the same skeleton.
const EXPORT = async (who) => {
  const Z = window.__ccz, T = Z.T, SEGS = Z.SEGS;
  const NAMES = { pelvis: 'Hips', chest: 'Chest', head: 'Head', uarmL: 'LeftUpperArm', farmL: 'LeftLowerArm', uarmR: 'RightUpperArm', farmR: 'RightLowerArm', thighL: 'LeftUpperLeg', shinL: 'LeftLowerLeg', thighR: 'RightUpperLeg', shinR: 'RightLowerLeg' };
  const PAR = { pelvis: null, chest: 'pelvis', head: 'chest', uarmL: 'chest', farmL: 'uarmL', uarmR: 'chest', farmR: 'uarmR', thighL: 'pelvis', shinL: 'thighL', thighR: 'pelvis', shinR: 'thighR' };
  const base = { kit: true, glasses: false, gloves: false, gun: false, drawn: false }, full = { kit: true, glasses: true, gloves: true, gun: true, drawn: false };
  const GEAR = ['Hands', 'Sunglasses', 'Handgun'];
  const PARTS = [['Body', base, t => !GEAR.includes(t)], ['Hands_Bare', base, t => t === 'Hands'], ['Hands_Gloved', full, t => t === 'Hands'], ['Sunglasses', full, t => t === 'Sunglasses'], ['Handgun_Holstered', full, t => t === 'Handgun']];
  const mName = m => { for (const k in Z.M) if (Z.M[k] === m) return k; return 'mat' };
  const root = new T.Group(); root.name = who === 'greaser' ? 'Greaser' : 'Seventies';
  let skel = null, bones = null; const info = { character: who, meshes: {}, bones: SEGS.map(s => NAMES[s]) };
  const texCache = new Map();
  // a copy of a canvas texture with its repeat baked into the UVs instead (repeat 1), optionally brightened by k
  const texCopy = (t, k) => {
    const key = t.uuid + ':' + k; if (texCache.has(key)) return texCache.get(key);
    const src = t.image, c = document.createElement('canvas'); c.width = src.width; c.height = src.height; const g = c.getContext('2d'); g.drawImage(src, 0, 0);
    if (k !== 1) { const d = g.getImageData(0, 0, c.width, c.height), a = d.data; for (let i = 0; i < a.length; i += 4) { a[i] = Math.min(255, a[i] * k); a[i + 1] = Math.min(255, a[i + 1] * k); a[i + 2] = Math.min(255, a[i + 2] * k) } g.putImageData(d, 0, 0) }
    const n = new T.CanvasTexture(c); n.wrapS = n.wrapT = T.RepeatWrapping; n.encoding = t.encoding; n.name = (t.name || 'tex') + (k !== 1 ? '_bright' : ''); texCache.set(key, n); return n
  };
  for (const [part, opts, only] of PARTS) {
    const K = Z.makeKind(who, Object.assign({}, opts, { only }));
    if (!K.tris) continue;
    if (!skel) {
      bones = {}; SEGS.forEach(s => { const b = new T.Bone(); b.name = NAMES[s]; bones[s] = b });
      SEGS.forEach((s, i) => {
        const W = new T.Matrix4().copy(K.inv[i]).invert(), P = PAR[s]; let L = W;
        if (P) L = new T.Matrix4().copy(K.inv[SEGS.indexOf(P)]).multiply(W);
        L.decompose(bones[s].position, bones[s].quaternion, bones[s].scale); if (P) bones[P].add(bones[s])
      });
      root.add(bones.pelvis); root.updateMatrixWorld(true); skel = new T.Skeleton(SEGS.map(s => bones[s]));
    }
    const G = K.geo; G.deleteAttribute('rest');
    const SI = G.attributes.skinIndex, C = G.attributes.color, U = G.attributes.uv, I = G.index;
    for (let i = 0; i < SI.count * 4; i++) if (SI.array[i] > 10) throw new Error(part + ': a vertex uses a flap bone');
    // per material: bake the texture repeat into the UVs; vertex colours above 1 (worn denim) are scaled into range and the texture brightened to match
    const mats = K.mats.map((m, mi) => {
      const grp = G.groups.find(g => g.materialIndex === mi), vs = new Set(); for (let i = grp.start; i < grp.start + grp.count; i++) vs.add(I.getX(i));
      let mx = 1; vs.forEach(v => { mx = Math.max(mx, C.getX(v), C.getY(v), C.getZ(v)) });
      if (mx > 1) vs.forEach(v => C.setXYZ(v, C.getX(v) / mx, C.getY(v) / mx, C.getZ(v) / mx));
      const n = new T.MeshStandardMaterial({ name: mName(m), color: m.color.clone(), roughness: m.roughness, metalness: m.metalness, side: m.side, transparent: m.transparent, opacity: m.opacity, vertexColors: true });
      if (m.emissive) n.emissive.copy(m.emissive);
      if (m.map) { const r = m.map.repeat, o = m.map.offset; vs.forEach(v => U.setXY(v, U.getX(v) * r.x + o.x, U.getY(v) * r.y + o.y)); n.map = texCopy(m.map, mx) }
      return n
    });
    const mesh = new T.SkinnedMesh(G, mats); mesh.name = part; root.add(mesh); mesh.bind(skel, new T.Matrix4());
    info.meshes[part] = { triangles: K.tris, materials: mats.map(m => m.name) };
  }
  root.updateMatrixWorld(true);
  const bb = new T.Box3(); root.traverse(o => { if (o.isMesh) { o.geometry.computeBoundingBox(); bb.union(o.geometry.boundingBox) } });
  info.height = +bb.max.y.toFixed(3);
  info.boneRest = {}; SEGS.forEach(s => { const p = new T.Vector3().setFromMatrixPosition(bones[s].matrixWorld); info.boneRest[NAMES[s]] = [p.x, p.y, p.z].map(v => +v.toFixed(4)) });
  const buf = await new Promise((res, rej) => new T.GLTFExporter().parse(root, res, { binary: true, onlyVisible: false, maxTextureSize: 1024 }));
  let s = '', a = new Uint8Array(buf); for (let i = 0; i < a.length; i += 0x8000) s += String.fromCharCode.apply(null, a.subarray(i, i + 0x8000));
  Z.setWho(who); const rig = typeof Z.rigJSON === 'function' ? Z.rigJSON() : Z.rigJSON;
  return { glb: btoa(s), info, rig: typeof rig === 'string' ? rig : JSON.stringify(rig, null, 1) };
};

(async () => {
  const [page, out] = process.argv.slice(2);
  if (!page || !out) { console.error('usage: node export_people.js <people.html> <out dir>'); process.exit(1) }
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ executablePath: process.env.CHROME || '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const pg = await browser.newPage({ viewport: { width: 400, height: 400 } });
  pg.on('pageerror', e => console.error('page error:', e.message));
  await pg.route('**/*', r => { const u = r.request().url(); if (/three(\.min)?\.js/.test(u)) return r.fulfill({ path: three('build/three.min.js'), contentType: 'application/javascript' }); if (/fonts/.test(u)) return r.fulfill({ body: '', contentType: 'text/css' }); return r.continue() });
  await pg.goto('file://' + path.resolve(page)); await pg.waitForFunction(() => window.__ccz && window.__ccz.makeKind);
  await pg.addScriptTag({ path: three('examples/js/exporters/GLTFExporter.js') });
  const summary = {};
  for (const who in WHO) {
    const r = await pg.evaluate(EXPORT, who);
    fs.writeFileSync(path.join(out, who + '.glb'), Buffer.from(r.glb, 'base64'));
    fs.writeFileSync(path.join(out, who + '_rig.json'), r.rig + '\n');
    summary[who] = r.info; console.log(who, JSON.stringify(Object.fromEntries(Object.entries(r.info.meshes).map(([k, v]) => [k, v.triangles]))), 'height', r.info.height);
  }
  fs.writeFileSync(path.join(out, 'people_export.json'), JSON.stringify(summary, null, 1) + '\n');
  await browser.close();
})();
