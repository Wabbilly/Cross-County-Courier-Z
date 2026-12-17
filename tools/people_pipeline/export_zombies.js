// Exports the two zombies from the Dev Tool's people.html: full-detail geometry with what the game needs to dress it, the joints and
// ragdoll capsules, the colour lists, and every zombie clip baked to one matrix per bone per frame.
// usage: node export_zombies.js <people.html> <out.json>      then: python3 lod_zombies.py <out.json> <lods.json>, then bake_zombies.gd (README)
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/npm-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const THREE_JS = process.env.THREE_JS || path.join(__dirname, 'node_modules/three/build/three.min.js');

const EXPORT = (who) => {
  const Z = window.__ccz, T = Z.T, r5 = v => Math.round(v * 1e5) / 1e5, r3 = v => Math.round(v * 1e3) / 1e3;
  const K = Z.makeKind(who, { look: 0, all: true }), G = K.geo, P = G.attributes.position, N = G.attributes.normal, U = G.attributes.uv, C = G.attributes.color, SI = G.attributes.skinIndex, SW = G.attributes.skinWeight, SEG = G.attributes.seg, n = P.count;
  const zone = new Array(n).fill(0), tint = new Array(n * 3).fill(1), tex = new Map();
  const toS = v => v <= .0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - .055;
  const sample = (m, u, v) => { if (!m) return [1, 1, 1]; let d = tex.get(m); if (!d) { const i = m.image, c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0); d = { w: i.width, h: i.height, a: g.getImageData(0, 0, i.width, i.height).data }; tex.set(m, d) }
    u = u * m.repeat.x; v = v * m.repeat.y; u -= Math.floor(u); v -= Math.floor(v); const x = Math.min(d.w - 1, Math.floor(u * d.w)), y = Math.min(d.h - 1, Math.floor((1 - v) * d.h)), k = (y * d.w + x) * 4; return [d.a[k] / 255, d.a[k + 1] / 255, d.a[k + 2] / 255] };
  // tint = what multiplies the zone's colour at this vertex: the texture there times the painted face (lips, sockets), as seen (sRGB)
  K.mats.forEach((m, mi) => { const g = G.groups.find(q => q.materialIndex === mi), seen = new Set(); for (let i = g.start; i < g.start + g.count; i++) seen.add(G.index.getX(i));
    seen.forEach(v => { zone[v] = Z.ZONES.indexOf(m.userData.zone || (m === Z.M.sole ? 'socket' : 'eye')); const t = sample(m.map, U.getX(v), U.getY(v)); tint[v * 3] = r3(t[0] * toS(C.getX(v))); tint[v * 3 + 1] = r3(t[1] * toS(C.getY(v))); tint[v * 3 + 2] = r3(t[2] * toS(C.getZ(v))) }) });
  const wound = [], wstr = []; for (let i = 0; i < n; i++) { let b = 0, w = 0; for (let k = 0; k < Z.ZWOUNDS.length; k++) { const s = Z.zWound(k, K.zrest[i * 3], K.zrest[i * 3 + 1], K.zrest[i * 3 + 2]); if (s > b) { b = s; w = k } } wound.push(w); wstr.push(r3(b)) }
  // the clips: every frame as 11 matrices that move the rest-pose mesh straight to the pose (3 rows of 4 each)
  const clips = [], rows = [], F = Z.newFrames(), pts = Z.PN.map(() => new T.Vector3()), M = new T.Matrix4(), one = new T.Vector3(1, 1, 1);
  for (const id in Z.PAZ) { const c = Z.PAZ[id]; clips.push({ id: id.slice(2), start: rows.length, frames: c.frames, seconds: c.len, loop: !!c.loop });
    for (let f = 0; f < c.frames; f++) { const u = c.len * (c.loop ? f / c.frames : f / (c.frames - 1)); Z.zPose(K, c, Math.min(u, c.len - 1e-4), { x: 0, y: 0, z: 0, yaw: 0 }, pts); Z.frames(pts, F, K.R0); const row = [];
      Z.SEGS.forEach((s, i) => { M.compose(F[s].o, F[s].q, one).multiply(K.inv[i]); const e = M.elements; row.push(e[0], e[4], e[8], e[12], e[1], e[5], e[9], e[13], e[2], e[6], e[10], e[14]) }); rows.push(row.map(r5)) } }
  const was = Z.state.who; Z.state.who = who; const rig = Z.rigJSON(); Z.state.who = was;
  return { who, tris: K.tris, pos: Array.from(P.array, r5), nor: Array.from(N.array, r3), rest: K.zrest.map(r3), idx: Array.from(G.index.array), seg: Array.from(SEG.array), bi: Array.from(SI.array), bw: Array.from(SW.array, r3), zone, tint, piece: K.zpiece, wound, wstr, clips, rows, rig };
};

(async () => {
  const [page, out] = process.argv.slice(2); if (!page || !out) { console.error('usage: node export_zombies.js <people.html> <out.json>'); process.exit(1) }
  const browser = await chromium.launch({ executablePath: process.env.CHROME || '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const pg = await browser.newPage({ viewport: { width: 400, height: 400 } }); pg.on('pageerror', e => console.error('page error:', e.message));
  await pg.route('**/*', r => { const u = r.request().url(); if (/three(\.min)?\.js/.test(u)) return r.fulfill({ path: THREE_JS, contentType: 'application/javascript' }); if (/fonts/.test(u)) return r.fulfill({ body: '', contentType: 'text/css' }); return r.continue() });
  await pg.goto('file://' + path.resolve(page)); await pg.waitForFunction(() => window.__ccz && window.__ccz.PAZ, null, { timeout: 90000 }); await pg.evaluate(() => window.__ccz.stop());
  const d = { palette: await pg.evaluate(() => window.__ccz.ZPAL), zones: await pg.evaluate(() => window.__ccz.ZONES), pieces: await pg.evaluate(() => window.__ccz.ZPIECES), wounds: await pg.evaluate(() => window.__ccz.ZWOUNDS.map(w => w[0])), bodies: [] };
  for (const who of ['zombie', 'zombieBig']) { const r = await pg.evaluate(EXPORT, who); d.bodies.push(r); console.log(who, r.tris, 'triangles,', r.pos.length / 3, 'vertices,', r.rows.length, 'frames') }
  fs.writeFileSync(out, JSON.stringify(d)); await browser.close();
})();
