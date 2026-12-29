/* How the paint shines (note N54): the game's switch, Matte, Gloss or High gloss, with the game's own numbers (data/parts.json, "finish", written by --dump-parts). The garage, the pickup and the
   convertible all load this file, and the choice is one for all three, as in the game (cccz-finish in this browser).
   It only changes how the page draws. The materials keep every value they have, so a car exported from the page is the same whatever is picked here: the game puts its own paint on it
   (scripts/car_paint.gd, car_paint.gdshaderinc in the repo). The shader below is that one, line by line, for this page's light. Change both together.
   A car that is parked beside the page's own wears it too (guest).
   Not here: the engine that high gloss mirrors in the hood, and the colors of the country, which only a run has. */
window.Finish = (() => {
 const KEY = 'cccz-finish', T = THREE;
 const HERE = {mirrors: 1.0, lamps: .12, dust: .35, deep: .9, own: .5, light: [.92, 1.02, .94], brown: [.95, 1.05, .62]};      // this studio has other lamps than the game's garage and is toned another way: shares of the game's numbers with which the two look alike
 const NAMED = ['chrome', 'chromeD', 'glass', 'lensD', 'amber', 'tail', 'tail2', 'grille', 'brushed', 'alloy'];
 const NUM = ['deep', 'deep_pale', 'rich', 'rough', 'coat', 'veil', 'graze', 'sides', 'tint', 'uneven', 'dusty', 'line_high', 'streak_slim'], COL = ['dust', 'sky_high', 'sky_low', 'land', 'under'], LIT = ['line', 'streak'];
 const START = {deep: .8, deep_pale: .8, rich: 1.15, rough: .24, coat: .5, veil: 0, graze: 1, sides: 1, tint: 0, uneven: .05, dusty: 0, line_high: .07, streak_slim: 30, dust: '736047', sky_high: '4d73b3', sky_low: 'e6e6eb', land: '594d40', under: '0d0d0d', line: ['fff7eb', 0], streak: ['fff7eb', 0], bands: [.05, .55, .35, 1], streak_way: [0, -1]};
 const lin = h => new T.Color('#' + h).convertSRGBToLinear();
 const PAINTED = ['paint', 'paintD', 'paint2', 'stripe', 'stripeD', 'band', 'white', 'whiteD'];      // on a parked car: what the game's file calls paint, and the lines of its liveries
 const U = {g_on: {value: 0}, g_lamps: {value: 1}, g_here: {value: 0}, g_bands: {value: new T.Vector4()}, g_streak_way: {value: new T.Vector2()}};
 NUM.forEach(k => U['g_' + k] = {value: START[k]}); COL.forEach(k => U['g_' + k] = {value: lin(START[k])}); LIT.forEach(k => U['g_' + k] = {value: new T.Vector4()});
 const cars = {};      // its id in the game -> its paint's picture, what differs from car to car, and chrome, glass and the like: [name in the game's file, how rough it is now (below 0: as it is)]
 let list = [], sides = {}, me = '', worn = 0, id = 'gloss';
 try { id = localStorage.getItem(KEY) || id } catch (e) {}

 const HEAD = `
uniform float g_on, g_filth, g_lamps, g_here, ${NUM.map(k => 'g_' + k).join(', ')};
uniform vec3 ${COL.map(k => 'g_' + k).join(', ')};
uniform vec4 g_bands, g_line, g_streak;
uniform vec2 g_streak_way;
uniform sampler2D g_dust_map;
varying float g_upright;
vec3 g_mirrored(vec3 r) {
 vec3 up = mix(g_sky_low, g_sky_high, smoothstep(0.0, g_bands.y, r.y)), down = mix(g_land, g_under, smoothstep(0.0, g_bands.z, -r.y));
 vec3 c = mix(down, up, smoothstep(-g_bands.x, g_bands.x, r.y));
 c += g_line.rgb * g_line.a * smoothstep(0.0, g_line_high, r.y) * (1.0 - smoothstep(g_line_high, g_line_high * 2.2, r.y));
 c += g_streak.rgb * g_streak.a * pow(max(dot(normalize(r.xz + vec2(0.0001)), g_streak_way), 0.0), g_streak_slim) * smoothstep(0.05, 0.4, r.y) * (1.0 - smoothstep(0.5, 0.9, r.y));
 return c * g_bands.w;
}
`;
 const COLOR = `
 float g_d = 0.0, g_shine = 0.0, g_pale = 0.0, g_warm = 0.0, g_keep = 1.0; vec3 g_own = vec3(1.0);
 if (g_on > 0.5) {
  vec3 m = vec3(1.0), c = diffuse;
  #ifdef USE_COLOR
   c *= vColor;
  #endif
  #ifdef USE_MAP
   m = texelColor.rgb;
   g_d = texture2D(g_dust_map, vec2(0.5, vUv.y + g_uneven * (0.5 + 0.5 * sin(vUv.x * 31.0 + 1.3) * sin(vUv.x * 83.0)))).r * g_dusty;
  #endif
  g_pale = dot(c, vec3(0.299, 0.587, 0.114));
  float yellow = clamp((min(c.r, c.g) - c.b) / max(max(c.r, c.g), 0.001), 0.0, 1.0);
  c = max(mix(vec3(g_pale), c, mix(mix(g_rich, 1.0, 0.8 * yellow), 1.0, g_filth)), vec3(0.0)) * mix(mix(g_deep, g_deep_pale, smoothstep(0.25, 0.7, g_pale)), 1.0, g_filth) * m;
  float most = max(max(c.r, c.g), max(c.b, 0.001));
  g_warm = g_tint * clamp((max(c.r, c.g) - c.b) / most, 0.0, 1.0);
  g_own = mix(vec3(1.0), c / most, max(g_warm, g_here * (1.0 - min(c.r, min(c.g, c.b)) / most)));      // (g_here: only on this page)
  g_shine = (1.0 - g_d) * (1.0 - 0.75 * g_filth);
  g_keep = mix(1.0, g_sides, smoothstep(0.75, 0.97, g_upright));
  diffuseColor.rgb = mix(c, g_dust, g_d);
 }`;
 const NORMAL = `
 if (g_on > 0.5) {
  float facing = clamp(dot(normal, normalize(vViewPosition)), 0.0, 1.0);
  diffuseColor.rgb *= 1.0 - g_veil * (1.0 - g_warm) * (1.0 - 0.6 * smoothstep(0.25, 0.7, g_pale)) * g_shine * pow(1.0 - facing, 2.0);
 }`;
 const LAYER = `
 if (g_on > 0.5) {
  float coat = mix(0.2, g_coat, g_shine) * g_keep;
  material.specularColor = vec3(0.16 * coat * coat);
  #ifdef CLEARCOAT
   material.clearcoat = 0.0;
  #endif
 }`;
 const LIGHT = `
 #if defined( RE_IndirectSpecular )
 if (g_on > 0.5) {
  vec3 n = geometry.normal;
  float facing = dot(n, geometry.viewDir);
  if (facing < 0.02) n = normalize(n + geometry.viewDir * (0.02 - facing));
  vec3 seen = g_mirrored(inverseTransformDirection(reflect(-geometry.viewDir, n), viewMatrix));
  seen = mix(seen, mix(g_land, g_sky_low, 0.35) * g_bands.w * 0.7, smoothstep(0.2, 0.8, length(fwidth(geometry.normal))));
  radiance = seen * g_own * mix(g_graze, 1.0, smoothstep(0.0, 0.4, facing)) * mix(0.12, 1.0, g_shine);
 }
 #endif`;
 const after = (s, chunk, more) => s.replace(`#include <${chunk}>`, `#include <${chunk}>` + more);

 const car = which => cars[which] = {map: null, smooth: [], own: {g_dust_map: {value: null}, g_sides: {value: 1}, g_filth: {value: 0}}};
 function paint(m, c) {      // a material that is painted. Until a finish is on it draws exactly as before
  c.map = c.map || m.map;
  m.onBeforeCompile = s => {
   Object.assign(s.uniforms, U, c.own);
   s.vertexShader = after(after(s.vertexShader, 'common', '\nvarying float g_upright;'), 'begin_vertex', '\n g_upright = abs(normal.z);');
   let f = after(s.fragmentShader, 'clipping_planes_pars_fragment', HEAD);
   f = after(f, 'color_fragment', COLOR);
   f = after(f, 'roughnessmap_fragment', '\n if (g_on > 0.5) roughnessFactor = mix(0.85, g_rough + 0.25 * g_filth, 1.0 - g_d);');
   f = after(f, 'metalnessmap_fragment', '\n if (g_on > 0.5) metalnessFactor = 0.0;');
   f = after(f, 'normal_fragment_maps', NORMAL);
   f = after(f, 'lights_physical_fragment', LAYER);
   f = after(f, 'lights_fragment_maps', LIGHT);
   s.fragmentShader = after(f, 'lights_fragment_end', '\n if (g_on > 0.5) reflectedLight.directSpecular *= g_lamps;');
  };
  m.customProgramCacheKey = () => 'finish paint';
  m.needsUpdate = true;
 }
 const near = (v, l) => l.reduce((a, b) => Math.abs(b - v) < Math.abs(a - v) ? b : a), two = v => String(v).padStart(2, '0');
 function sleek(m, k, c) {      // one that only gets smoother. Chrome, glass and lamps go by their names, plain metal by how much of a metal and how rough it is, as in the game's file (flat_m50_r50)
  const name = NAMED.includes(k) || /^flat_/.test(k) ? k : m.map || m.transparent ? '' : `flat_m${two(near(m.metalness * 100, [0, 25, 50, 75, 90]))}_r${near(m.roughness * 100, [30, 50, 70, 90])}`; if (!name) return;
  const u = {value: -1}; c.smooth.push([name, u]);
  m.onBeforeCompile = s => { s.uniforms.g_rough_now = u; s.fragmentShader = after(after(s.fragmentShader, 'clipping_planes_pars_fragment', '\nuniform float g_rough_now;\n'), 'roughnessmap_fragment', '\n if (g_rough_now >= 0.0) roughnessFactor = g_rough_now;') };
  m.customProgramCacheKey = () => 'finish smooth';
  m.needsUpdate = true;
 }
 // Every car's paint has the dust that lies low on the body in its picture. How much there is at each height: the middle one of a row's pixels, so that the rust spots do not count.
 function dust(map, from, full) {
  let c = map.image; const w = c.width, h = c.height; if (!c.getContext) { const k = document.createElement('canvas'); k.width = w; k.height = h; k.getContext('2d').drawImage(c, 0, 0); c = k }
  const px = c.getContext('2d').getImageData(0, 0, w, h).data, rows = [], step = Math.max(8, w >> 7), L = x => { x /= 255; return x <= .04045 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4 };
  for (let y = 0; y < h; y++) { const r = []; for (let x = 0; x < w; x += step) r.push(1 - L(px[(y * w + x) * 4 + 2])); r.sort((a, b) => a - b); rows.push(r[r.length >> 1]) }
  const most = Math.max(.05, ...rows), worst = rows.indexOf(Math.max(...rows)), out = new Uint8Array(h * 4);
  for (const way of [1, -1]) for (let y = worst; y >= 0 && y < h && rows[y] / most > .03; y += way) { const t = Math.min(1, Math.max(0, (rows[y] / most - from) / (full - from))), at = (map.flipY ? h - 1 - y : y) * 4; out[at] = out[at + 1] = out[at + 2] = 255 * t * t * (3 - 2 * t); out[at + 3] = 255 }
  const t = new T.DataTexture(out, 1, h, T.RGBAFormat); t.magFilter = t.minFilter = T.LinearFilter; t.wrapT = T.RepeatWrapping; t.needsUpdate = true; return t }

 function show() {
  const f = list.find(q => q.id === id) || {}, on = !!f.paint;
  U.g_on.value = on ? 1 : 0;
  for (const k in cars) cars[k].smooth.forEach(([n, u]) => { u.value = on && f.mats[n] ? f.mats[n][0] : -1 });
  if (on) {
   const v = {...START, ...f.paint, ...f.garage};
   v.dusty *= HERE.dust; v.deep *= HERE.deep; v.deep_pale *= HERE.deep; U.g_lamps.value = HERE.lamps; U.g_here.value = HERE.own;
   const as = (hex, by) => { const c = lin(hex); return new T.Color(c.r * by[0], c.g * by[1], c.b * by[2]) };
   NUM.forEach(k => U['g_' + k].value = v[k]); COL.forEach(k => U['g_' + k].value.copy(k === 'dust' ? as(v[k], HERE.brown) : k === 'sky_low' ? as(v[k], HERE.light) : lin(v[k])));
   LIT.forEach(k => { const c = as(v[k][0], HERE.light); U['g_' + k].value.set(c.r, c.g, c.b, v[k][1]) });
   U.g_bands.value.set(v.bands[0], v.bands[1], v.bands[2], v.bands[3] * HERE.mirrors);
   U.g_streak_way.value.set(-v.streak_way[1], v.streak_way[0]);      // (in the game's garage the car points the other way: its front is the way of -z there, and of +x here)
   const d = f.dust.garage; for (const k in cars) { const c = cars[k]; c.own.g_sides.value = sides[k] ?? 1; if (c.map) c.own.g_dust_map.value = c[d] = c[d] || dust(c.map, d[0], d[1]) }
  }
  document.querySelectorAll('[data-finish]').forEach(b => { const it = b.dataset.finish === id; b.classList.toggle('on', it); b.setAttribute('aria-pressed', it) });
 }
 function set(to) { id = to; try { localStorage.setItem(KEY, id) } catch (e) {} show() }
 addEventListener('storage', e => { if (e.key === KEY && e.newValue) { id = e.newValue; show() } });      // picked on another car's page
 document.addEventListener('click', e => { const b = e.target.closest('[data-finish]'); if (b) set(b.dataset.finish) });

 return {
  get id() { return id }, set, uniforms: U,
  // which: the car's id in the game. painted: the materials that are. M: all of the page's. Call it last, once nothing is copied from these materials any more
  dress(which, painted, M) {
   painted = painted.filter(Boolean); me = which; const c = car(which); c.own.g_filth.value = worn; painted.forEach(m => paint(m, c));
   for (const k in M) { const m = M[k]; if (m && m.isMeshStandardMaterial && !painted.includes(m)) sleek(m, k, c) }
   fetch('data/parts.json').then(r => r.json()).then(J => { if (!J.finish) return; list = J.finish.list; sides = J.finish.sides; if (!list.some(f => f.id === id)) id = J.finish.standard; show() }).catch(() => {}) },
  // a car that stands beside it: its materials have the names of the game's file
  guest(which, root) {
   const c = car(which), seen = new Set();
   root.traverse(n => { if (n.isMesh) [].concat(n.material).forEach(m => { if (seen.has(m) || !m.isMeshStandardMaterial) return; seen.add(m); PAINTED.includes(m.name) ? paint(m, c) : sleek(m, m.name, c) }) });
   show() },
  wear(n) { worn = [0, .42, 1][n | 0]; if (cars[me]) cars[me].own.g_filth.value = worn },      // battle wear takes the shine away, as lost health does in the game
  pane: () => `<div class="grp"><h3>Finish</h3><p>One switch for all cars, free, as in the game's paint shop.</p><div class="chips">${[['matte', 'Matte'], ['gloss', 'Gloss'], ['high', 'High gloss']].map(([k, n]) => `<button class="chip${k === id ? ' on' : ''}" data-finish="${k}" aria-pressed="${k === id}">${n}</button>`).join('')}</div></div>`,
 };
})();
