# Shared by the crew bake tools: a local copy of a Dev Tool page (three.js from node_modules) served on localhost and driven in headless Chrome.
import os, re, threading, http.server, socketserver, functools, shutil
from playwright.sync_api import sync_playwright
ROOT = os.getcwd(); SITE = os.path.join(ROOT, '_site')
CDN = 'https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js'
# garage.html keeps everything inside one function; this exposes what the tools need (the same names tools/car_pipeline/mkpage.py uses)
HOOK = "window.__int={driver,gunner,captive,armed,pitch,yaw,carriage,gSeat,M,body,scene,T,steerW,camera,renderer};\nwindow.__rrz="

def prep(src, name, hook=False, data=None):
    s = open(src).read()
    assert CDN in s, 'the page no longer loads three.js r128 from cdnjs'
    assert os.path.exists(os.path.join(ROOT, 'node_modules/three/build/three.min.js')), 'run: npm i three@0.128.0'
    s = s.replace(CDN, '/node_modules/three/build/three.min.js'); s = re.sub(r'<link[^>]*fonts\.g[^>]*>', '', s)
    if hook:
        assert 'window.__rrz=' in s; s = s.replace('window.__rrz=', HOOK, 1)
    os.makedirs(os.path.join(SITE, 'data'), exist_ok=True); open(os.path.join(SITE, name), 'w').write(s)
    if data: shutil.copy(data, os.path.join(SITE, 'data', 'crew_seated.json'))

class _Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

class Session:
    def __init__(self, page, wait, w=1100, h=700):
        socketserver.TCPServer.allow_reuse_address = True
        srv = socketserver.ThreadingTCPServer(('127.0.0.1', 0), functools.partial(_Quiet, directory=ROOT)); threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.p = sync_playwright().start()
        self.b = self.p.chromium.launch(channel='chrome', args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        self.pg = self.b.new_page(viewport={'width': w, 'height': h}); self.errs = []
        self.pg.on('pageerror', lambda e: self.errs.append(str(e)))
        self.pg.goto('http://127.0.0.1:%d/_site/%s' % (srv.server_address[1], page)); self.pg.wait_for_function(wait, timeout=90000)
    def ev(self, js, arg=None): return self.pg.evaluate(js, arg)
    def close(self): self.b.close(); self.p.stop()
