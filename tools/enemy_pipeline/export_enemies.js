// Exports each enemy vehicle from enemies.html (three.js r128) to a GLB for Godot, plus the rig data.
// usage: node export.js <enemies.html> <out dir>
// Needs: npm i three@0.128.0 (next to this script) and Playwright with Chrome.
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/npm-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const FILES = { technical: 'raider_technical.glb', bike: 'raider_bike.glb', rammer: 'rammer.glb' };
const three = f => path.join(__dirname, 'node_modules/three', f);

const PREP = async (id) => {
  const Z = window.__ccz, T = Z.T;
  Z.stop(); Z.pickVeh(id); const Vh = Z.cur(); Z.stopClip(true); Vh.manual = {}; Z.setDamage(Vh, 0, true); Z.frame(0, true);
  const root = Vh.root, r4 = v => Math.round(v * 1e4) / 1e4, arr = v => [r4(v.x), r4(v.y), r4(v.z)];
  root.position.set(0, 0, 0); root.rotation.set(0, 0, 0); root.visible = true; root.updateMatrixWorld(true);
  const triCount = vis => Z.tris(root, vis), triangles = triCount(false), trianglesOK = triCount(true);
  // drop what the game rebuilds itself: the muzzle light
  const kill = []; root.traverse(o => { if (o.isLight) kill.push(o) }); kill.forEach(o => o.parent.remove(o));
  // ---- keep every named node; merge every unnamed mesh into its nearest named node, one mesh per material
  const nearest = o => { for (let p = o.parent; p; p = p.parent) if (p.name) return p; return root };
  const named = []; root.traverse(o => { if (o.name && o !== root) named.push(o) });
  const jobs = new Map(), loose = []; root.traverse(o => { if (o.isMesh && !o.name) loose.push(o) });
  for (const m of loose) {
    const h = nearest(m), rel = new T.Matrix4().copy(h.matrixWorld).invert().multiply(m.matrixWorld);
    if (!jobs.has(h)) jobs.set(h, new Map()); const jm = jobs.get(h); if (!jm.has(m.material)) jm.set(m.material, []); jm.get(m.material).push({ g: m.geometry, rel, shadow: m.castShadow });
  }
  for (const n of named) { const p = nearest(n); if (n.parent !== p) p.attach(n) }
  loose.forEach(m => m.parent.remove(m));
  for (let again = true; again;) { again = false; const dead = []; root.traverse(o => { if (!o.name && !o.isMesh && o.children.length === 0 && o !== root) dead.push(o) }); dead.forEach(o => { o.parent.remove(o); again = true }) }
  const v = new T.Vector3(), nm = new T.Matrix3();
  for (const [h, jm] of jobs) for (const [mat, list] of jm) {
    let n = 0; list.forEach(j => { j.gg = j.g.index ? j.g.toNonIndexed() : j.g; n += j.gg.attributes.position.count });
    const P = new Float32Array(n * 3), N = new Float32Array(n * 3), U = new Float32Array(n * 2); let o = 0;
    for (const j of list) { const g = j.gg, c = g.attributes.position.count; nm.getNormalMatrix(j.rel);
      for (let i = 0; i < c; i++) { v.fromBufferAttribute(g.attributes.position, i).applyMatrix4(j.rel); P.set([v.x, v.y, v.z], (o + i) * 3); v.fromBufferAttribute(g.attributes.normal, i).applyMatrix3(nm).normalize(); N.set([v.x, v.y, v.z], (o + i) * 3); if (g.attributes.uv) U.set([g.attributes.uv.getX(i), g.attributes.uv.getY(i)], (o + i) * 2) }
      o += c }
    let g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(P, 3)); g.setAttribute('normal', new T.BufferAttribute(N, 3)); g.setAttribute('uv', new T.BufferAttribute(U, 2));
    g = T.BufferGeometryUtils.mergeVertices(g, 1e-4); const m = new T.Mesh(g, mat); m.name = h.name + '__' + (mat.name || 'mat'); h.add(m);
  }
  // named meshes: index their geometry too (shared geometry stays shared)
  const done = new Map(); root.traverse(o => { if (o.isMesh && !/__/.test(o.name)) { if (!done.has(o.geometry)) { let g = o.geometry; if (!g.attributes.normal) g.computeVertexNormals(); done.set(o.geometry, T.BufferGeometryUtils.mergeVertices(g, 1e-4)) } o.geometry = done.get(o.geometry) } });
  root.updateMatrixWorld(true);
  // ---- rig data
  const names = new Map(), dup = []; root.traverse(o => { if (!o.name) return; if (names.has(o.name)) dup.push(o.name); names.set(o.name, o) });
  const rel = o => arr(root.worldToLocal(o.getWorldPosition(new T.Vector3())));
  const nodes = []; root.traverse(o => { if (o === root || /__/.test(o.name)) return; nodes.push({ n: o.name, p: o.parent === root ? root.name : o.parent.name, t: arr(o.position), w: rel(o), h: !o.visible, mesh: !!o.isMesh }) });
  const meta = {
    node: root.name, name: Vh.n, role: Vh.role, triangles, triangles_default_look: trianglesOK,
    hidden: nodes.filter(n => n.h).map(n => n.n).sort(),
    pieces: Object.fromEntries(Object.keys(Vh.pv).map(k => [k, rel(Vh.pv[k])])),
    categories: Vh.cats,
    breakables: Vh.brk.map(b => { const n = Vh.pv[b.n], box = new T.Box3().setFromObject(n); return { node: b.n, at: b.at === 1 ? 'damaged' : b.at === 2 ? 'wrecked' : 'never', c0: arr(root.worldToLocal(box.getCenter(new T.Vector3()))), size: arr(box.getSize(new T.Vector3())), v: b.v || null } }),
    sag_when_damaged: Vh.sag.map(s => ({ node: s.n, rotation: s.r })),
    wreck_pose: Vh.wreck, rest: Vh.sig0,
    dents: Vh.dents.map(d => ({ ok: d.ok.name, dented: d.dn.name })),
    glass: Vh.glass.map(g => ({ node: g.g.name, ok: g.ok.name, cracked: g.cr.name, shows: g.at.map(a => ['ok', 'cracked', 'gone'][a]) })),
    overlays_when_damaged: Vh.over.map(o => o.name),
    fx: Object.fromEntries(Object.keys(Vh.fx).map(k => ['FX_' + k, { parent: Vh.fx[k].parent.name.replace(/_Mesh$/, ''), at: rel(Vh.fx[k]) }])),
    crew: Vh.people.map(p => ({ node: p.name, parent: p.P.parent.name, upper: p.U.name, head: p.H.name, limbs_node: p.Lg.name, lean: p.lean,
      limbs: [...p.arms, ...p.legs].map(l => ({ id: l.id, from: l.root.name, joint: arr(l.at), target: l.tgt.name, target_parent: l.tgt.parent.name.replace(/_Mesh$/, ''), pole: arr(l.pole), upper_len: l.l1, lower_len: l.l2, nodes: [l.up.name, l.lo.name, l.end.name] })) })),
    clips: Vh.clips.map(c => ({ id: c.id, name: c.n, about: c.d, settings: Object.fromEntries(Object.entries(c.P).map(([k, d]) => [k, { label: d[0], min: d[1], max: d[2], default: d[4] }])) })),
    nodes,
  };
  // ---- GLB
  const buf = await new Promise((res, rej) => new T.GLTFExporter().parse(root, res, { binary: true, onlyVisible: false, embedImages: true }));
  let bin = ''; const u8 = new Uint8Array(buf); for (let i = 0; i < u8.length; i += 0x8000) bin += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
  { let all = 0, vis = 0; root.traverse(o => { if (!o.isMesh) return; all++; for (let p = o; p && p !== root; p = p.parent) if (!p.visible) return; vis++ }); meta.surfaces = all; meta.surfaces_default_look = vis }
  return { glb: btoa(bin), meta, dup, meshes: (() => { let n = 0; root.traverse(o => { if (o.isMesh) n++ }); return n })() };
};

(async () => {
  const [page_, out] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ executablePath: process.env.CHROME || '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
  const rig = {};
  for (const id of Object.keys(FILES)) {
    const page = await browser.newPage({ viewport: { width: 1280, height: 760 } }); const errs = [];
    page.on('pageerror', e => errs.push(e.message));
    await page.route('**/*', r => { const u = r.request().url(); if (u.includes('three.min.js')) return r.fulfill({ path: three('build/three.min.js'), contentType: 'application/javascript' }); if (u.startsWith('file:')) return r.continue(); return r.abort() });
    await page.goto('file://' + path.resolve(page_) + '#' + id);
    await page.waitForFunction(() => window.__ccz, null, { timeout: 60000 });
    await page.addScriptTag({ path: three('examples/js/exporters/GLTFExporter.js') });
    await page.addScriptTag({ path: three('examples/js/utils/BufferGeometryUtils.js') });
    const r = await page.evaluate(PREP, id);
    const glb = Buffer.from(r.glb, 'base64'); fs.writeFileSync(path.join(out, FILES[id]), glb);
    r.meta.file = FILES[id]; r.meta.bytes = glb.length; rig[id] = r.meta;
    console.log(id, FILES[id], (glb.length / 1e6).toFixed(2) + ' MB', 'tris', r.meta.triangles, 'drawn OK', r.meta.triangles_default_look, 'nodes', r.meta.nodes.length, 'meshes', r.meshes, 'hidden', r.meta.hidden.length, r.dup.length ? 'DUPLICATE NAMES: ' + r.dup.join(',') : 'names unique', errs.length ? 'ERRORS ' + errs.join('|') : '');
    await page.close();
  }
  fs.writeFileSync(path.join(out, 'enemies_rig.json'), JSON.stringify(rig));
  await browser.close();
})();
