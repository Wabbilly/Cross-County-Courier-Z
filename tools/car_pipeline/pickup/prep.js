// Turns the pickup's page (Dev Tool, Car tab, Pickup) into what the game's model is made of. export_page.py runs it in the page, once it has loaded, and saves what is left in the scene.
// - every part that moves, swaps or comes off keeps a name of its own. A name is a promise: scripts/car_rig.gd shows and moves parts by it. Everything without a name melts into the named part it hangs on
// - the skins that dent (doors, fenders, bed sides, hood, tailgate, rear bumper) are built again from the page's own curves, with as many corners as a dent needs and no more: upper paint, lower paint and
//   stripes are one mesh, so they dent as one
// - what every car shares comes from the first car's model afterwards (graft.py): the crew, their handguns, the machine gun and the headlight guns
// Names that differ from the page: car_rig.gd shows "Ring_", "Hood_T" and "Engine_T" by their tier, so what belongs to no tier is called something else (RingBase, RingFloor, EngineTop_T3).
() => {
 window.__still = 1;
 const pk = window.__pickup, meta = {}, gone = [];
 pk.set({...pk.build(0), seat: 0, tow: 0, next: 0, head: 0, elev: 0, sweep: false, blind: false, stance: 1, rim: 0, hoodOpen: false, paint: 0, low: 1, stripes: true, ...Object.fromEntries(DKEY.map(k => [k, 0]))});
 car.name = 'Pickup';
 turret.rotation.set(0, 0, 0);
 const find = n => { const o = car.getObjectByName(n); if (!o) throw new Error('no part called ' + n); return o };
 const kill = o => { if (o && o.parent) { o.parent.remove(o); gone.push(o.name || o.type) } };
 const group = (p, name) => { const g = new T.Group(); g.name = name; p.add(g); return g };
 const every = (o, f) => { const l = []; o.traverse(q => l.push(q)); l.forEach(f) };
 // ---------- what the game makes itself, or takes from the first car
 every(car, o => { if (/^(Soot|Smoke|Scrape)$/.test(o.name) || o.isSprite || o.isLight) kill(o) });
 for (const n of ['Crew_Driver', 'Crew_Gunner', 'Crew_Driver_Arms', 'Crew_Gunner_Arms', 'FrontSeat_Passenger', 'FrontSeat_Passenger_Arms', 'Trailer', 'Rocket_Mount', 'Nose_Mount', 'Gun_Pitch']) kill(car.getObjectByName(n));
 every(car, o => { if (/^Holes_L/.test(o.name)) kill(o) });
 // ---------- materials: one paint, one lower paint, the rest by the names in kit.js
 for (const k in M) M[k].name = k;
 GM.forEach((m, i) => { if (m) m.name = 'guard' + i });
 M.paintD.name = 'paint'; M.paint2.name = 'paint2';
 const stripeM = new T.MeshStandardMaterial({map: grimeT, roughness: .7, side: T.DoubleSide, vertexColors: true}); stripeM.name = 'band';
 const plateM = [], stencilM = [];
 every(car, o => { if (!o.isMesh) return; if (o.material === M.paint) o.material = M.paintD;
  if (!o.material.name && o.material.map) { const w = o.material.map.image.width; if (w === 256) { o.material.name = 'plate'; plateM.push(o) } else if (w === 1024) { o.material.name = 'stencil'; stencilM.push(o) } } });
 // ---------- a sheet made of columns along the car: column(x) gives its outline from the bottom up as [z, y], kind[j] = what the strip from point j to j + 1 is made of (null: nothing)
 const UV = (x, y, z) => [(x + z * .4 + SIZE.len / 2) / SIZE.len, y / SIZE.high];
 const SC = ['#d8a03a', '#c9602a', '#7e2a22'].map(c => new T.Color(c).convertSRGBToLinear());
 function sheet(into, tris, home) {      // tris: [{p: [a, b, c], k: kind}] with their normals already turned the right way
  const pos = []; tris.forEach(t => t.p.forEach(v => pos.push(v.x, v.y, v.z)));
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); crease(g, 38);
  const N = g.attributes.normal, bins = {};
  tris.forEach((t, i) => { const m = /^s\d$/.test(t.k) ? 'stripe' : t.k, b = bins[m] = bins[m] || {p: [], n: [], u: [], c: []}; t.p.forEach((v, j) => { b.p.push(v.x - home.x, v.y - home.y, v.z - home.z); b.n.push(N.getX(i * 3 + j), N.getY(i * 3 + j), N.getZ(i * 3 + j));
   if (t.uv) b.u.push(...t.uv[j]); else b.u.push(...UV(v.x, v.y, v.z)); if (m === 'stripe') { const c = SC[+t.k[1]]; b.c.push(c.r, c.g, c.b) } }) });
  for (const m of ['paint', 'paint2', 'stripe', 'stencil', 'chrome', 'plate', 'black']) { const b = bins[m]; if (!b) continue; const q = new T.BufferGeometry(); q.setAttribute('position', new T.Float32BufferAttribute(b.p, 3)); q.setAttribute('normal', new T.Float32BufferAttribute(b.n, 3)); q.setAttribute('uv', new T.Float32BufferAttribute(b.u, 2));
   if (b.c.length) q.setAttribute('color', new T.Float32BufferAttribute(b.c, 3)); const mat = {paint: M.paintD, paint2: M.paint2, stripe: stripeM, chrome: M.chrome, black: M.black, stencil: stencilM[0] && stencilM[0].material, plate: plateM[0] && plateM[0].material}[m]; const o = new T.Mesh(q, mat); o.userData.exact = 1; into.add(o) }
  return tris.length }
 const _a = V(0, 0, 0), _b = V(0, 0, 0);
 function quad(out, a, b, c, d, dir, k, uv) {      // a b / c d, each triangle turned to look along dir; thin ones are left out
  for (const [p, q, r, i] of [[a, b, c, [0, 1, 2]], [b, d, c, [1, 3, 2]]]) { _a.subVectors(q, p); _b.subVectors(r, p); _a.cross(_b); if (_a.length() < 2e-7) continue; const flip = _a.dot(dir) < 0; out.push({p: flip ? [p, r, q] : [p, q, r], k, uv: uv && (flip ? [uv[i[0]], uv[i[2]], uv[i[1]]] : [uv[i[0]], uv[i[1]], uv[i[2]]])}) } }
 function sweepM(xs, column, kind, s, only) {      // only(x, j): leaves a strip's kind as it is, or paints it instead (where a stripe ends)
  const A = xs.map(x => column(x).map(q => V(x, q[1], s * q[0]))), out = [], c = V(0, 0, 0);
  for (let i = 0; i < A.length - 1; i++) for (let j = 0; j < A[0].length - 1; j++) { let k = kind[j]; if (!k) continue; const a = A[i][j], b = A[i + 1][j], g = A[i][j + 1], h = A[i + 1][j + 1]; const ty = g.y - a.y + h.y - b.y, tz = (g.z - a.z + h.z - b.z) * s; if (Math.abs(ty) + Math.abs(tz) < 1e-6) continue;
   if (only && /^s\d$/.test(k) && !only((xs[i] + xs[i + 1]) / 2)) k = 'paint'; quad(out, a, b, g, h, c.set(0, -tz, ty * s), k) }
  return out }
 // the same heights on every panel, so the stripes run through. In between: the crease in the side, the shoulder
 const ROWS = [.831, .865, .871, .905, .911, .945, .958, .978, 1.02, 1.07], KINDS = ['paint', 's2', 'paint', 's1', 'paint', 's0', 'paint', 'paint', 'paint', 'paint'], LOWN = 3, TURN = 3;
 function side(low, top, r, zin, down, cap) {      // low(x) = its lower edge, top(x) = its upper one, rounded over the shoulder by r and in to zin; down = on down the inside; cap(x, z) = the height of the flat part
  const kind = [...Array(LOWN).fill('paint2'), null, ...KINDS, 'paint', ...Array(TURN).fill('paint'), 'paint', ...(down ? ['paint'] : [])];
  const column = x => { const b = low(x), l = Math.min(b, P.split), o = []; for (let i = 0; i <= LOWN; i++) { const y = lerp(l, P.split, i / LOWN); o.push([sideSurf(x, y), y]) }
   const yt = top(x), e = yt - r, b1 = Math.min(Math.max(P.split, b), e - .001); o.push([sideSurf(x, b1), b1]); for (const y of ROWS) { const q = Math.min(Math.max(y, b1), e); o.push([sideSurf(x, q), q]) } o.push([sideSurf(x, e), e]);
   const z0 = sideSurf(x, e); for (let i = 1; i <= TURN; i++) { const a = i / TURN * PI / 2; o.push([z0 - r + Math.cos(a) * r, yt - r + Math.sin(a) * r]) } o.push([zin, cap ? cap(x, zin) : yt]); if (cap) o[o.length - 2][1] = cap(x, o[o.length - 2][0]); if (down) o.push([zin, down]); return o };
  return [column, kind] }
 // columns: the ends, round the wheel arches, and never further apart than gap
 function cols(a, b, gap, more) { const s = [a, b, ...(more || [])]; for (const c of [P.fa, P.ra]) for (const d of [0, .15, .27, .37, .435, .475, .5, .5102]) for (const q of [c - d, c + d]) if (q > Math.min(a, b) + .004 && q < Math.max(a, b) - .004) s.push(q);
  s.sort((p, q) => p - q); const o = []; s.forEach((x, i) => { if (i && x - s[i - 1] < 1e-4) return; if (i) { const n = Math.ceil((x - s[i - 1]) / gap - 1e-6); for (let k = 1; k < n; k++) o.push(lerp(s[i - 1], x, k / n)) } o.push(x) }); return o }
 // which of the page's own sheets these take the place of: everything painted that is a swept sheet of this panel
 const swap = (host, test) => { const l = host.children.filter(o => o.isMesh && test(o)); l.forEach(o => host.remove(o)); return l.length };
 const swept = o => (o.material === M.paintD || o.material === M.paint2 || STRIPE.includes(o.material)) && !o.geometry.parameters && o.position.lengthSq() < 1e-9 && o.geometry.attributes.position.count > 60;
 meta.sheets = {};
 const home0 = V(0, 0, 0);
 sides(s => { const t = s < 0 ? 'L' : 'R';
  const F = find('Fender_F' + t + '_Mesh'), D = find('Door_F' + t + '_Mesh'), B = find('Bed_Side_' + t + '_Mesh');
  for (const [host, nm, xs, [col, kind], a, b] of [
   [F, 'Fender_F' + t + '_Skin', cols(P.cowl, P.nose, .13, [P.cowl + .006, P.nose - .05]), side(lowY, x => topY(x, .85), .045, .672, 0, topY), P.cowl + .006, P.nose - .05],
   [D, 'Door_F' + t + '_Skin', cols(P.door[1], P.door[0], .115, [P.door[0] - .004, P.door[1] + .004]), side(() => .625, () => P.belt, .035, .765), P.door[1] + .004, P.door[0] - .004],
   [B, 'Bed_Side_' + t + '_Skin', cols(P.bed[1], P.bed[0], .14, [P.bed[0] - .006, P.bed[1] + .03]), side(lowY, () => P.rail, .03, .765, P.floor), P.bed[1] + .03, P.bed[0] - .006]]) {
   const n = swap(host, o => o.name === nm || (!o.name && swept(o))), g = group(host, nm);
   host.children.unshift(host.children.pop());
   meta.sheets[nm] = [n, sheet(g, sweepM(xs, col, kind, s, x => x > a && x < b), home0)] } });
 // the corner of the cab is part of the body: it does not come off and has no zone
 const SH = group(body, 'Body_Shell');
 swap(body, o => /^Cab_Corner_/.test(o.name) || (!o.name && STRIPE.includes(o.material)) || (!o.name && o.material === M.paint2 && swept(o)));
 sides(s => { const [col, kind] = side(() => .625, () => P.belt, .035, .765); sheet(SH, sweepM(cols(P.cab, P.door[1] - .01, .2, [P.cab + .004, P.door[1] - .014]), col, kind, s, x => x > P.cab + .004 && x < P.door[1] - .014), home0) });
 // hoods: the page's own height, on a coarser grid that keeps the edges of its raised panel and the hole of the two big engines
 { const H = find('Hood_Mesh'), hy = (x, z) => topY(x, z) + .015 * ease(clamp((.40 - Math.abs(z)) / .06, 0, 1)) * ease(clamp((2.26 - x) / .10, 0, 1)) * ease(clamp((x - 1.03) / .08, 0, 1));
  for (let t = 1; t <= 4; t++) { const o = HOLES[t - 1], old = find('Hood_T' + t), g = group(H, 'Hood_T' + t); H.remove(old); const trim = find('Hood_T' + t + '_Trim'); trim.name = ''; trim.visible = true; g.add(trim); g.visible = t === 1;
   const X = [P.cowl + .022, 1.03, 1.057, 1.083, 1.11, 1.25, 1.40, 1.55, 1.70, 1.85, 2.0, 2.16, 2.193, 2.227, 2.26, P.nose - .012], Z = [0, .11, .225, .34, .36, .38, .40, .53, .664], xs = [...X.filter(x => !o || Math.abs(x - o[0]) > .035 && Math.abs(x - o[1]) > .035), ...(o ? [o[0], o[1]] : [])].sort((a, b) => a - b),
    zh = [...Z.filter(z => !o || Math.abs(z - o[2]) > .03), ...(o ? [o[2]] : [])].sort((a, b) => a - b), zs = [...zh.slice(1).map(z => -z).reverse(), ...zh], pt = (x, z) => V(x, hy(x, z), z), out = [];
   for (let i = 0; i < xs.length - 1; i++) for (let j = 0; j < zs.length - 1; j++) { const x = (xs[i] + xs[i + 1]) / 2, z = (zs[j] + zs[j + 1]) / 2; if (o && x > o[0] && x < o[1] && Math.abs(z) < o[2]) continue; quad(out, pt(xs[i], zs[j]), pt(xs[i + 1], zs[j]), pt(xs[i], zs[j + 1]), pt(xs[i + 1], zs[j + 1]), V(0, 1, 0), 'paint') }
   meta.sheets['Hood_T' + t] = sheet(g, out, home0) } }
 // tailgate: a plate with a raised field, its outside cut into a grid; the lettering lies on the same corners a millimetre further out
 { const G = P.bed[1], TG = find('Tailgate_Mesh'); every(TG, o => { if (o.isMesh && (o.material === M.paintD || o.material.name === 'stencil')) kill(o) });
  const g = group(TG, 'Tailgate_Skin'), Y = [.8025, .8625, .878, .92, .965, 1.0525, 1.072, 1.0875, 1.13, 1.1675].map(y => +y.toFixed(4)), Z = [-.71, -.61, -.594, -.42, -.21, 0, .21, .42, .594, .61, .71], up = (y, z) => y > .87 && y < 1.08 && Math.abs(z) < .60, X = (y, z) => G - .033 - (up(y, z) ? .009 : 0), out = [], dir = V(-1, 0, 0), pt = (y, z, o) => V(X(y, z) - (o || 0), y, z);
  for (let i = 0; i < Y.length - 1; i++) for (let j = 0; j < Z.length - 1; j++) quad(out, pt(Y[i], Z[j]), pt(Y[i + 1], Z[j]), pt(Y[i], Z[j + 1]), pt(Y[i + 1], Z[j + 1]), dir, 'paint');
  const e = G + .007, y0 = Y[0], y1 = Y[Y.length - 1], z0 = Z[0], z1 = Z[Z.length - 1]; quad(out, V(e, y0, z0), V(e, y1, z0), V(e, y0, z1), V(e, y1, z1), V(1, 0, 0), 'paint');
  for (let j = 0; j < Z.length - 1; j++) for (const [y, d] of [[y0, -1], [y1, 1]]) quad(out, pt(y, Z[j]), pt(y, Z[j + 1]), V(e, y, Z[j]), V(e, y, Z[j + 1]), V(0, d, 0), 'paint'); for (let i = 0; i < Y.length - 1; i++) for (const [z, d] of [[z0, -1], [z1, 1]]) quad(out, pt(Y[i], z), pt(Y[i + 1], z), V(e, Y[i], z), V(e, Y[i + 1], z), V(0, 0, d), 'paint');
  if (stencilM[0]) { const YS = [.878, .92, .965, 1.0525], ZS = [-.56, -.42, -.21, 0, .21, .42, .56], u = z => (z + .56) / 1.12, v = y => (y - .8775) / .175; for (let i = 0; i < YS.length - 1; i++) for (let j = 0; j < ZS.length - 1; j++) quad(out, pt(YS[i], ZS[j], .0012), pt(YS[i + 1], ZS[j], .0012), pt(YS[i], ZS[j + 1], .0012), pt(YS[i + 1], ZS[j + 1], .0012), dir, 'stencil', [[u(ZS[j]), v(YS[i])], [u(ZS[j]), v(YS[i + 1])], [u(ZS[j + 1]), v(YS[i])], [u(ZS[j + 1]), v(YS[i + 1])]]) }
  meta.sheets.Tailgate_Skin = sheet(g, out, home0) }
 // ---------- parts without a hinge stand at the car's middle, in car space: car_rig.gd turns them about a point given there (sag_at)
 function flatten(name) { const o = find(name), g = group(body, name), w = new T.Group(); car.updateMatrixWorld(true); w.matrixAutoUpdate = false; w.matrix.copy(g.matrixWorld).invert().multiply(o.parent.matrixWorld); g.add(w); w.add(o); every(o, q => { q.name = '' }); o.visible = g.visible = true; return g }
 for (const n of ['Front_Stock', 'Front_T1', 'Front_T2', 'Front_T3', 'Front_T4']) flatten(n).visible = n === 'Front_Stock';
 // the rear bumper dents, so its bar gets corners along its length
 { const o = find('Bumper_Rear_Mesh'), bar = o.children.find(q => q.material === M.chrome && q.geometry.parameters === undefined) || o.children[0]; o.remove(bar); const g = flatten('Bumper_Rear'), prof = [], w = .07, h = .06, r = .02; for (const [cx, cy, a0] of [[-w + r, -h + r, PI], [w - r, -h + r, PI * 1.5], [w - r, h - r, 0], [-w + r, h - r, PI * .5]]) for (const a of [0, .5, 1]) prof.push([cx + Math.cos(a0 + a * PI / 2) * r, cy + Math.sin(a0 + a * PI / 2) * r]); prof.push(prof[0]);
  const zs = [-.80, -.785, ...lin(-.76, .76, 10), .785, .80], k = z => Math.abs(z) > .79 ? .8 : 1, at = (q, z) => V(-2.465 + q[0] * k(z), .6 + q[1] * k(z), z), out = []; for (let i = 0; i < zs.length - 1; i++) for (let j = 0; j < prof.length - 1; j++) { const mx = (prof[j][0] + prof[j + 1][0]) / 2, my = (prof[j][1] + prof[j + 1][1]) / 2; quad(out, at(prof[j], zs[i]), at(prof[j], zs[i + 1]), at(prof[j + 1], zs[i]), at(prof[j + 1], zs[i + 1]), V(mx, my, 0), 'chrome') }
  for (const z of [-.8, .8]) for (let j = 0; j < prof.length - 1; j++) quad(out, V(-2.465, .6, z), at(prof[j], z), V(-2.465, .6, z), at(prof[j + 1], z), V(0, 0, z), 'chrome');
  meta.sheets.Bumper_Rear = sheet(g, out, home0) }
 // number plates: a picture each, so a part of their own (a dent in the bumper starts from the corners of its first material)
 plateM.forEach((o, i) => { const g = group(find(o.position.x < 0 ? 'Bumper_Rear' : 'Front_Stock'), o.position.x < 0 ? 'Bumper_Rear_Plate' : 'Front_Stock_Plate'); g.add(o) });
 // ---------- glass that goes down into the door, with its crack and its guard
 for (const [t, k, old] of [['L', 'df', 'dw'], ['R', 'dp', 'gw']]) { const D = find('Door_F' + t + '_Mesh'), W = group(D, 'Window_F' + t); find('Crack_' + old).name = 'Crack_' + k; for (const n of ['Glass_' + k, 'Crack_' + k, ...[1, 2, 3, 4].map(i => `Win_T${i}_${k}`)]) W.add(find(n)); find('Window_Frame_' + t).name = '' }
 every(car, o => { if (/^Crack_/.test(o.name)) o.material.name = 'crack' });
 // ---------- bullet holes: half of them show with light wear, all with heavy wear. They ride on the panel
 { const HM = std({color: 0xffffff, vertexColors: true, metalness: .45, roughness: .5, side: T.DoubleSide}); HM.name = 'hole'; const hosts = {hood: 'Hood_Mesh', lid: 'Tailgate_Mesh', fenL: 'Fender_FL_Mesh', fenR: 'Fender_FR_Mesh', dFL: 'Door_FL_Mesh', dFR: 'Door_FR_Mesh', qL: 'Bed_Side_L_Mesh', qR: 'Bed_Side_R_Mesh', roof: 'Body'}; meta.holes = {};
  for (const z of ZN) { if (!hosts[z.k] || !z.holes.length) continue; const h = Math.ceil(z.holes.length / 2); [z.holes.slice(0, h), z.holes.slice(h)].forEach((l, i) => { if (!l.length) return; const p = [], n = [], c = [], N = 7; for (const q of l) { const u = V(0, 0, 0).copy(Math.abs(q.n.y) < .9 ? V(0, 1, 0) : V(1, 0, 0)).cross(q.n).normalize(), w = q.n.clone().cross(u), at = (r, a, o) => q.c.clone().addScaledVector(u, Math.cos(a) * r).addScaledVector(w, Math.sin(a) * r).addScaledVector(q.n, o), put = (v, k) => { p.push(v.x, v.y, v.z); n.push(q.n.x, q.n.y, q.n.z); c.push(k, k * .95, k * .88) };
     for (let j = 0; j < N; j++) { const a = j / N * PI * 2, b = (j + 1) / N * PI * 2; for (const [r, e, o, k] of [[0, a, .0034, .003], [.011, a, .0034, .003], [.011, b, .0034, .003], [.0105, a, .0028, .28], [.019, a, .0028, .28], [.019, b, .0028, .28], [.0105, a, .0028, .28], [.019, b, .0028, .28], [.0105, b, .0028, .28]]) put(at(r, e, o), k) } }
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(n, 3)); g.setAttribute('color', new T.Float32BufferAttribute(c, 3)); const m = new T.Mesh(g, HM), o = group(find(hosts[z.k]), 'Holes_L' + (i + 1)); o.add(m); o.visible = false }); meta.holes[z.k] = z.holes.length } }
 // ---------- the dark sheet behind each door gives way with it (car_rig.gd, _behind)
 { const l = body.children.filter(o => o.isMesh && o.material === M.liner && o.geometry.parameters && Math.abs((o.geometry.parameters.width || 0) - 1.48) < .001); if (l.length !== 2) throw new Error('door sheets ' + l.length); l.forEach(o => group(body, 'DoorHole_F' + (o.position.z < 0 ? 'L' : 'R')).add(o)) }
 // ---------- the ring: what stands still, what turns, and one part a tier for each
 { const rb = find('Ring_Base'); rb.name = 'RingBase'; find('Ring_Base_Mesh').name = ''; flattenAll(rb);
  every(turret, o => { if (o.isMesh && o.geometry.type === 'TorusGeometry') { const q = o.geometry.parameters; o.geometry = new T.TorusGeometry(q.radius, q.tube, 6, 36) } });
  const rf = group(turret, 'RingFloor'); [...turret.children].forEach(o => { if (o !== rf && !/^(Ring_T|Gun_Mount)/.test(o.name)) { o.name = ''; rf.add(o) } });
  // barbed wire: a few turns less, and fewer corners
  const w = find('Ring_Wire'); w.name = ''; w.geometry = new T.TubeGeometry(new RingCoil(.766, 1.860, .034, 44), 44 * 5, .0044, 3, true);
  if (!find('Ring_Stock').children.length) kill(find('Ring_Stock')) }
 function flattenAll(o) { every(o, q => { if (q !== o) q.name = '' }) }
 // each can has a name in the page; here they are part of the tier that brings them
 every(car, o => { if (/^GasCan_/.test(o.name)) o.name = '' });
 // ---------- engines: what comes through the hood stands on the engine and stays when the hood goes
 for (let t = 1; t <= 4; t++) every(find('Engine_T' + t), o => { if (/^Engine_T\d_\d$/.test(o.name)) o.name = ''; if (o.isMesh && !o.material.name && o.material.map) o.material.name = 'engineD' });
 for (const t of [3, 4]) find('Engine_T' + t + '_Top').name = 'EngineTop_T' + t;
 // ---------- wheels: one tyre a corner and three rims to swap; the axles go up and down with them
 { const W = find('Wheels'), st = STANCES[1][1], loose = W.children.filter(o => !o.name); for (const x of [P.fa, P.ra]) { const a = group(W, 'Axle_' + (x > 0 ? 'F' : 'R')); a.position.set(0, st.r, 0); loose.filter(o => Math.abs(o.position.x - x) < .8 && Math.sign(o.position.x - .1) === Math.sign(x)).forEach(o => { o.position.y -= st.r; a.add(o) }) }
  for (const wg of W.children.filter(o => /^Wheel_/.test(o.name))) { const tag = wg.name.slice(6); while (wg.children.length) wg.remove(wg.children[0]); wg.rotation.z = 0; for (let k = 0; k < 3; k++) { const w = wheel(st.r, st.w, k, true), ch = [...w.children]; if (!k) { wg.add(ch[0]); wg.add(ch[1]) } const rg = group(wg, 'Rim' + k + '_' + tag); rg.visible = k === 0; ch.slice(2).forEach(c => rg.add(c)) } } }
 every(find('Spare'), o => { o.name = '' });
 // ---------- everything that never moves: painted sheets in the shell, the rest in the body itself
 for (const n of ['Nose_Bars', 'Nose_Lamp', 'Nose_Beaten']) { const o = find(n); o.parent.remove(o); flattenAll(o); const g = group(body, n); o.name = ''; g.add(o); g.visible = n !== 'Nose_Beaten'; o.visible = true }
 // the antenna is thinner than the body may be off, so it goes with the finer piece it stands beside
 { const a = []; car.updateMatrixWorld(true); body.traverse(o => { if (o.isMesh && !o.name && o.geometry.parameters && o.geometry.parameters.radiusTop === .0028 && o.geometry.parameters.height > .6) a.push(o) }); if (a.length !== 1) throw new Error('antennas: ' + a.length); find('Fender_Back_R').attach(a[0]) }
 for (const n of ['Nose', 'Roll_Bar']) { const o = find(n); flattenAll(o); o.name = '' }
 every(body, o => { if (/^(Rocker_|Pillar_|Lamp_Rear_|Seat_Bench|Cab_Corner_)/.test(o.name)) o.name = '' });
 for (const n of ['Steering_Wheel', 'TowHitch', 'Wiper_L_Mesh', 'Wiper_R_Mesh']) every(find(n), o => { if (o.name !== n && o.name !== 'TowBall' && !/^Cabin_/.test(o.name)) o.name = '' });
 { const inBody = o => { for (let p = o.parent; p; p = p.parent) if (p.name) return p === body; return false }, l = []; body.traverse(o => { if (o.isMesh && !o.name && (o.material === M.paintD || o.material === M.paint2) && inBody(o)) l.push(o) }); car.updateMatrixWorld(true); l.forEach(o => { const w = new T.Group(); w.matrixAutoUpdate = false; w.matrix.copy(SH.matrixWorld).invert().multiply(o.parent.matrixWorld); SH.add(w); w.add(o) }); meta.shell = l.length }
 for (const n of ['Hood_Dark']) { const o = find(n), g = group(body, n); o.name = ''; g.add(o) }
 for (const n of ['Under_Front', 'Under_Rear', 'Under_Tail', 'Under_Fender_FL', 'Under_Fender_FR', 'Engine_Bay', 'Bed_Ammo', 'FrontSeat_Crate']) flattenAll(find(n));
 for (const n of ['Fuel_Stock', 'Fuel_BigTank', 'Fuel_Cell']) flattenAll(find(n));
 // ---------- bolts, rivets and weld beads: as plain meshes with a handful of corners each
 const LOW = new Map([[BEAD, [new T.SphereGeometry(.0085, 3, 2), 3]], [RIV, [new T.SphereGeometry(.0108, 4, 2), 1]], [BOLT, [new T.CylinderGeometry(.0085, .0115, .012, 5, 1, true).rotateX(PI / 2), 1]]]), cap = new T.CircleGeometry(.0085, 5).translate(0, 0, .006);
 // the studs round the beadlock rims are what makes them: four sides each, and they stay as they are
 const STUD = [new T.CylinderGeometry(.0085, .0125, .012, 4, 1, true).rotateX(PI / 2), new T.CircleGeometry(.0085, 4).rotateZ(PI / 2).translate(0, 0, .006)], onRim = o => { for (let p = o; p; p = p.parent) if (/^Rim2_/.test(p.name)) return true; return false };
 const m4 = new T.Matrix4(), m3 = new T.Matrix3(), v = V(0, 0, 0); let inst0 = 0;
 const ims = []; car.traverse(o => { if (o.isInstancedMesh) ims.push(o) });
 ims.forEach(im => { const low = LOW.get(im.geometry), stud = im.geometry === BOLT && onRim(im), geos = stud ? STUD : low ? (im.geometry === BOLT ? [low[0], cap] : [low[0]]) : [im.geometry], step = low ? low[1] : 1, p = [], n = []; for (let i = 0; i < im.count; i += step) { im.getMatrixAt(i, m4); m3.getNormalMatrix(m4); inst0++; for (const g0 of geos) { const g = g0.index ? g0.toNonIndexed() : g0, A = g.attributes.position, N = g.attributes.normal; for (let k = 0; k < A.count; k++) { v.fromBufferAttribute(A, k).applyMatrix4(m4); p.push(v.x, v.y, v.z); v.fromBufferAttribute(N, k).applyMatrix3(m3).normalize(); n.push(v.x, v.y, v.z) } } }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(n, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(new Float32Array(p.length / 3 * 2), 2)); const m = new T.Mesh(g, im.material); if (stud) m.userData.exact = 1; m.position.copy(im.position); m.quaternion.copy(im.quaternion); m.scale.copy(im.scale); im.parent.add(m); im.parent.remove(im) });
 meta.instances = inst0;
 // ---------- what is hidden to begin with
 for (const n of ['Engine_Bay', 'Under_Front', 'Under_Rear', 'Under_Tail', 'Under_Fender_FL', 'Under_Fender_FR', 'Nose_Beaten']) find(n).visible = false;
 const hidden = []; car.traverse(o => { if (o.name && !o.visible) hidden.push(o.name) }); meta.hidden = hidden;
 meta.breakables = ZN.map(z => ({k: z.k, n: z.n, off: z.off || 0, hp: z.hp, at: z.at, face: z.face, fly: z.fly || null, ajar: z.ajar || null, sag: z.sag || null})); meta.glass = PN.map(g => ({k: g.k, n: g.n, hp: g.hp}));
 meta.pieces = {}; car.traverse(o => { if (o.name && o.userData.base) meta.pieces[o.name] = o.position.toArray().map(x => +x.toFixed(4)) });
 const names = []; car.traverse(o => { if (o.name) names.push(o.name) }); meta.names = names; let tris = 0; car.traverse(o => { if (o.isMesh) { const g = o.geometry; tris += (g.index ? g.index.count : g.attributes.position.count) / 3 } }); meta.tris = tris;
 meta.gone = gone.length; window.requestAnimationFrame = () => 0;
 car.traverse(o => { o.userData = o.userData.exact ? {vis: o.visible, exact: 1} : {vis: o.visible} });
 return meta;
}
