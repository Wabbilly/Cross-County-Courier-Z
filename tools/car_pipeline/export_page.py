# Saves what a vehicle's page (Dev Tool, Car tab) shows as a raw GLB, after a script of that vehicle has turned it into the parts the game needs.
#   python3 export_page.py <page.html> <prep.js> <out folder>        ->  raw_car.glb, raw_meta.json
# The page runs from its own folder in a headless Chrome. three.js r128 and its GLTFExporter come from node_modules (npm i three@0.128.0) in the folder this is started from.
import functools, http.server, json, os, sys, threading
from playwright.sync_api import sync_playwright

page, prep, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)
THREE = os.path.join(os.environ.get('THREE', 'node_modules/three'), '')
EXPORT = r"""
() => new Promise((res, rej) => {
  new THREE.GLTFExporter().parse(car, buf => { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([buf], {type: 'model/gltf-binary'})); a.download = 'raw_car.glb'; document.body.appendChild(a); a.click(); res(buf.byteLength) },
    {binary: true, onlyVisible: false, embedImages: true}) })
"""
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=os.path.dirname(os.path.abspath(page))))
threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(executable_path='/usr/bin/google-chrome' if os.path.exists('/usr/bin/google-chrome') else None, args=['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    pg = b.new_page(viewport={'width': 900, 'height': 600})
    # the same dice every time, so an export only changes what was changed in the page
    pg.add_init_script("(()=>{let a=20261228;Math.random=()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}})()")
    errs = []
    pg.on('pageerror', lambda e: errs.append(str(e)[:400]))
    def three(r):
        u = r.request.url
        f = THREE + ('build/three.min.js' if 'three.min.js' in u else 'examples/js/' + u.split('examples/js/')[1] if 'examples/js/' in u else '')
        r.fulfill(path=f) if os.path.isfile(f) else r.abort()
    pg.route(lambda u: '127.0.0.1' not in u and not u.startswith(('data:', 'blob:')), three)
    pg.goto('http://127.0.0.1:%d/%s' % (srv.server_port, os.path.basename(page)))
    pg.wait_for_function(os.environ.get('READY', 'window.__pickup && !document.querySelector("#load")'), timeout=60000)
    pg.add_script_tag(path=THREE + 'examples/js/exporters/GLTFExporter.js')
    meta = pg.evaluate(open(prep).read()[open(prep).read().index('() =>'):])
    with pg.expect_download(timeout=300000) as dl:
        n = pg.evaluate(EXPORT)
    dl.value.save_as(os.path.join(out, 'raw_car.glb'))
    json.dump(meta, open(os.path.join(out, 'raw_meta.json'), 'w'))
    print('bytes', n, 'tris', round(meta['tris']), 'names', len(meta['names']), 'hidden', len(meta['hidden']), 'instances', meta.get('instances'), 'errors', errs[:5])
    b.close()
