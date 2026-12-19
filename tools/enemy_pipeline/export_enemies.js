// Step 1 of 2: reads each enemy vehicle out of enemies.html (three.js r128) in headless Chrome, exactly as the page builds it.
// usage: node export_enemies.js <enemies.html> <raw dir> [id ...]
// Writes <raw dir>/<id>.json (node tree, rig data, materials), <id>.bin (positions and normals) and tex/<material>.png.
// Step 2 (optimize_enemies.py) turns that into the files the game ships.
// Needs: npm i three@0.128.0 (next to this script, or THREE=<folder>) and Playwright with Chrome.
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/npm-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const THREE_DIR = process.env.THREE || path.join(__dirname, 'node_modules/three');

const PREP = async (id) => {
  const Z = window.__ccz, T = Z.T;
  Z.stop(); Z.pickVeh(id); const Vh = Z.cur(); Z.stopClip(true); Vh.manual = {}; Z.setDamage(Vh, 0, true); Z.frame(0, true);
  const root = Vh.root, r4 = v => Math.round(v * 1e4) / 1e4, arr = v => [r4(v.x), r4(v.y), r4(v.z)];
  root.position.set(0, 0, 0); root.rotation.set(0, 0, 0); root.visible = true; root.updateMatrixWorld(true);
  const kill = []; root.traverse(o => { if (o.isLight || o.isSprite) kill.push(o) }); kill.forEach(o => o.parent.remove(o));      // viewer only
  const matName = m => { for (const k in Z.M) if (Z.M[k] === m) return k; throw new Error('a mesh uses a material that is not in M: ' + m.name) };
  // ---- the whole tree, named or not, and every mesh's triangles
  const ids = new Map(), tree = [], chunks = []; let off = 0;
  root.traverse(o => { ids.set(o, tree.length);
    const e = { n: o.name || null, p: o === root ? -1 : ids.get(o.parent), t: o.position.toArray(), q: o.quaternion.toArray(), s: o.scale.toArray(), v: o.visible };
    if (o.isMesh) { let g = o.geometry; if (!g.attributes.normal) g.computeVertexNormals(); if (g.index) g = g.toNonIndexed(); const c = g.attributes.position.count;
      e.m = matName(o.material); e.at = off; e.c = c; e.uv = !!g.attributes.uv;
      chunks.push(new Float32Array(g.attributes.position.array.slice(0, c * 3)), new Float32Array(g.attributes.normal.array.slice(0, c * 3)), e.uv ? new Float32Array(g.attributes.uv.array.slice(0, c * 2)) : new Float32Array(c * 2)); off += c * 8 }
    tree.push(e) });
  const bin = new Float32Array(off); { let o = 0; for (const c of chunks) { bin.set(c, o); o += c.length } }
  // ---- people with several stances: where the leg pieces sit on the pelvis in each
  const seats = {}; for (const m of Vh.men || []) { seats[m.p.name] = { first: m.first, at: {} };
    for (const k of Z.STANCES) { Z.poseMan(m, k); Z.frame(0, true); root.updateMatrixWorld(true); const inv = m.p.P.matrixWorld.clone().invert(), o = seats[m.p.name].at[k] = {};
      for (const l of m.p.legs) for (const q of [l.up, l.lo, l.end]) o[q.name] = inv.clone().multiply(q.matrixWorld).toArray() }
    Z.poseMan(m, m.first) } Z.frame(0, true); root.position.set(0, 0, 0); root.rotation.set(0, 0, 0); root.updateMatrixWorld(true);
  // ---- rig data
  const names = new Map(), dup = []; root.traverse(o => { if (!o.name) return; if (names.has(o.name)) dup.push(o.name); names.set(o.name, o) });
  const nearest = o => { for (let p = o.parent; p; p = p.parent) if (p.name) return p; return root };
  const rel = o => arr(root.worldToLocal(o.getWorldPosition(new T.Vector3())));
  const meta = {
    node: root.name, name: Vh.n, role: Vh.role,
    movers: Vh.mv, solo: Vh.solo,
    pieces: Object.fromEntries(Object.keys(Vh.pv).map(k => [k, rel(Vh.pv[k])])),
    categories: Vh.cats,
    breakables: Vh.brk.map(b => { const n = Vh.pv[b.n], box = new T.Box3().setFromObject(n); return { node: b.n, at: b.at === 1 ? 'damaged' : b.at === 2 ? 'wrecked' : 'never', c0: arr(root.worldToLocal(box.getCenter(new T.Vector3()))), size: arr(box.getSize(new T.Vector3())), v: b.v || null } }),
    sag_when_damaged: Vh.sag.map(s => ({ node: s.n, rotation: s.r })),
    wreck_pose: Vh.wreck, rest: Vh.sig0,
    dents: Vh.dents.map(d => ({ ok: d.ok.name, dented: d.dn.name })),
    glass: Vh.glass.map(g => ({ node: g.g.name, ok: g.ok.name, cracked: g.cr.name, shows: g.at.map(a => ['ok', 'cracked', 'gone'][a]) })),
    overlays_when_damaged: Vh.over.map(o => o.name),
    fx: Object.fromEntries(Object.keys(Vh.fx).map(k => ['FX_' + k, { parent: nearest(Vh.fx[k]).name.replace(/_Mesh$/, ''), at: rel(Vh.fx[k]) }])),
    crew: Vh.people.map(p => ({ node: p.name, parent: nearest(p.P).name, upper: p.U.name, head: p.H.name, limbs_node: p.Lg.name, lean: p.lean,
      limbs: [...p.arms, ...p.legs].map(l => ({ id: l.id, from: l.root.name, joint: arr(l.at), target: l.tgt.name, target_parent: nearest(l.tgt).name.replace(/_Mesh$/, ''), pole: arr(l.pole), upper_len: l.l1, lower_len: l.l2, nodes: [l.up.name, l.lo.name, l.end.name] })),
      ragdoll: p.ragdoll.map(b => ({ ...b, neutral: b.neutral.map(r4) })), ...(seats[p.name] ? { seats: seats[p.name] } : {}), foot_on_shin: { at: [.07, .265, 0], turn: [r4(Math.PI), 0, 0] }, ...(p.more || {}) })),
    clips: Vh.clips.map(c => ({ id: c.id, name: c.n, about: c.d, settings: Object.fromEntries(Object.entries(c.P).map(([k, d]) => [k, { label: d[0], min: d[1], max: d[2], default: d[4] }])) })),
    ...(Vh.extra || {}),
  };
  // ---- materials: linear colour, shine, and the picture if there is one
  const mats = {}, pics = {}; for (const k in Z.M) { const m = Z.M[k]; mats[k] = { color: m.color.toArray(), metal: m.metalness || 0, rough: m.roughness == null ? 1 : m.roughness, opacity: m.opacity, emissive: m.emissive ? m.emissive.toArray().map(v => v * m.emissiveIntensity) : [0, 0, 0], repeat: m.map ? m.map.repeat.toArray() : null };
    if (m.map) pics[k] = m.map.image.toDataURL('image/png').split(',')[1] }
  let s = ''; const u8 = new Uint8Array(bin.buffer); for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
  return { tree, meta, mats, pics, bin: btoa(s), dup, tris: off / 24 };
};

(async () => {
  const [page_, out, ...only] = process.argv.slice(2); fs.mkdirSync(path.join(out, 'tex'), { recursive: true });
  const browser = await chromium.launch({ executablePath: process.env.CHROME || '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
  const open = async id => { const page = await browser.newPage({ viewport: { width: 640, height: 400 } }); page.errs = []; page.on('pageerror', e => page.errs.push(e.message));
    await page.route('**/*', r => { const u = r.request().url(); if (u.includes('three.min.js')) return r.fulfill({ path: path.join(THREE_DIR, 'build/three.min.js'), contentType: 'application/javascript' }); if (u.startsWith('file:')) return r.continue(); return r.abort() });
    await page.goto('file://' + path.resolve(page_) + (id ? '#' + id : '')); await page.waitForFunction(() => window.__ccz, null, { timeout: 60000 }); return page };
  const first = await open(); const all = await first.evaluate(() => window.__ccz.IDS); await first.close();
  let bad = 0;
  for (const id of only.length ? only : all) {      // a fresh page each: the page's seeded random then gives every vehicle the same dents each time
    const page = await open(id), r = await page.evaluate(PREP, id);
    for (const k in r.pics) fs.writeFileSync(path.join(out, 'tex', k + '.png'), Buffer.from(r.pics[k], 'base64'));
    fs.writeFileSync(path.join(out, id + '.bin'), Buffer.from(r.bin, 'base64'));
    fs.writeFileSync(path.join(out, id + '.json'), JSON.stringify({ id, meta: r.meta, tree: r.tree, mats: r.mats }));
    console.log(id, 'triangles', r.tris, 'nodes', r.tree.length, r.dup.length ? 'DUPLICATE NAMES: ' + r.dup.join(', ') : 'names unique', page.errs.length ? 'ERRORS ' + page.errs.join(' | ') : '');
    if (r.dup.length || page.errs.length) bad = 1;
    await page.close();
  }
  await browser.close(); process.exit(bad);
})();
