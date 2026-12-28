#!/usr/bin/env python3
"""What his partner has to know about the car, worked out on its Dev Tool page: python3 partner_tables.py <page folder> <three folder> <out: partner.json> [poses.json]

partner.json (goes into assets/cars/convertible/):
  low    for every rifle, up and low, and everything that can stand in his way (the bare car, each roll cage, window guard, wing and engine, each trailer at each ride height):
         how far down he can point the rifle at each heading, 0 to 357 in steps of 3, in tenths of a degree. He may go as low as the highest of those that are on the car.
         The page looks up how high the car is under his barrel, his magazine and his front elbow, two centimetres apart (lowestAt() in convertible/partner.js).
poses.json (for the check, tools/car_pipeline/convertible/check_partner.gd): where his body, his arms, his legs and the rifle are on the page in a few hundred poses.
"""
import functools, http.server, json, os, sys, threading
from playwright.sync_api import sync_playwright
SITE, THREE, OUT = map(os.path.abspath, sys.argv[1:4]); POSES = os.path.abspath(sys.argv[4]) if len(sys.argv) > 4 else None

LOW = r"""()=>{window.__still=1;const STEP=3,N=120,base=()=>Object.assign(state,build(0),{nose:0,tow:0,stand:0,trunkOpen:false,engine:0,stance:1});for(const k of DKEY)state[k]=0;
 const one=(o)=>{const r=[];for(let g=0;g<4;g++){const s=[];for(let k=0;k<2;k++){base();Object.assign(state,{gun:g},o);MUZ=MUZS[g];RF=RIFLES[g];const b=state.tow&&TOWBOX[state.tow],box=b&&[P.ball[0]+b[1],P.ball[0]+b[0],-b[2],b[2],b[3]-STANCES[state.stance][1].b],l=[];
   for(let i=0;i<N;i++)l.push(Math.ceil(lowestAt(i*STEP*D2R,box,k)/D2R*10));s.push(l)}r.push(s)}return r};
 const low={bare:one({})};for(let t=1;t<5;t++){low['cage'+t]=one({cage:t});low['win'+t]=one({win:t});low['wing'+t]=one({wing:t})}for(let t=2;t<4;t++)low['engine'+(t+1)]=one({engine:t});for(let t=1;t<3;t++)for(let s=0;s<3;s++)low['tow'+t+s]=one({tow:t,stance:s});
 // is the highest of the parts as good as all of them together?
 let worst=0,where='';const R1=(()=>{let a=5;return()=>{a=a*16807%2147483647;return a/2147483647}})();for(let q=0;q<60;q++){const o={cage:Math.floor(R1()*5),win:Math.floor(R1()*5),wing:Math.floor(R1()*5),engine:Math.floor(R1()*4),gun:Math.floor(R1()*4)},k=q%2;base();Object.assign(state,o);MUZ=MUZS[o.gun];RF=RIFLES[o.gun];
  for(let i=0;i<N;i+=5){const real=lowestAt(i*STEP*D2R,null,k)/D2R*10,L=n=>low[n]?low[n][o.gun][k][i]:-999,made=Math.max(L('bare'),L('cage'+o.cage),L('win'+o.win),L('wing'+o.wing),L('engine'+(o.engine+1)));if(Math.abs(made-real)>Math.abs(worst)){worst=made-real;where=JSON.stringify(o)+' '+i*STEP+(k?' low':' up')}}}
 base();return {low,worst,where}}"""

POSE = r"""()=>{const out=[],m=o=>o.toArray().map(x=>+x.toFixed(6));Object.assign(state,build(0),{stand:0,tow:0,trunkOpen:false});
 const P4=[{h:1,d:0,c:0,g:0},{h:0,d:0,c:0,g:0},{h:.5,d:0,c:0,g:0},{h:1,d:0,c:1,g:0},{h:0,d:0,c:1,g:1},{h:0,d:0,c:1,g:.5},{h:0,d:0,c:1,g:.03,look:42,nod:4},{h:1,d:0,c:1,g:1,look:-62,nod:-1},{h:0,d:1,c:1,g:0},{h:.3,d:.6,c:.8,g:0},{h:.8,d:0,c:.4,g:0,lead:55},{h:1,d:0,c:0,g:0,lead:-30},{h:0,d:0,c:1,g:1,pull:1,look:-28},{h:0,d:0,c:1,g:1,pull:-.6,look:28}];
 const T4=[.02,.08,.12,.18,.26,.30,.40,.47,.55,.66,.74,.80,.88,.95],E4=[-30,-12,0,14,40];let n=0;
 const snap=(g,p,el,q,t,turn,kick)=>{state.gun=g;takeRifle(g);Object.assign(me,{h:0,d:0,c:0,g:0,look:0,nod:0,pull:0,hunch:0,lead:0},p);me.turn=turn;aimH=turn;pitchNow=el*D2R;kickB=kick;turret.rotation.y=-turn*D2R;rl.on=q>=0;rl.t=q>=0?q:0;pose(t);const {partner:p1}=__convertible.crew();body.updateMatrixWorld(true);
  out.push({gun:g,me:{...p},el,q,t,turn,kick,U:[m(p1.U.position),m(p1.U.quaternion)],H:m(p1.H.quaternion),R:[m(rifle.position),m(rifle.quaternion)],belt:[m(p1.belt.position),m(p1.belt.quaternion)],bones:p1.rig.skeleton.bones.map(b=>m(b.matrix)),
   arms:p1.arms.map(a=>({el:m(a.el),wrist:m(a.wrist),hand:[m(a.hand.position),m(a.hand.quaternion)],on:!!a.on,short:+a.short.toFixed(5)})),mag:[m(RF.mag.position),+RF.mag.rotation.z.toFixed(6),RF.mag.visible],spare:[m(RF.spare.position),+RF.spare.rotation.z.toFixed(6),RF.spare.visible]});n++};
 for(let g=0;g<4;g++){P4.forEach((p,i)=>snap(g,p,E4[(i+g)%5],-1,1.234+i*.7,[0,64,152,268][(i+g)%4],i%3?0:.016));T4.forEach((q,i)=>{snap(g,{h:0,d:1,c:1,g:0},0,q,2.5+i,64,0);snap(g,{h:1,d:0,c:0,g:0},E4[i%5],q,3.1+i,(i*47)%360,0);if(i%2)snap(g,{h:0,d:0,c:0,g:0},E4[(i+2)%5],q,4+i,(i*83)%360,0)});for(const e of E4)for(const h of [0,1])snap(g,{h,d:0,c:0,g:0},e,-1,.5,(e+40)*3,0)}
 return {poses:out,muz:MUZS.map(a=>a.map(b=>b.map(v=>v.map(x=>+x.toFixed(6))))),aims:[[4,1,1.05],[6,-3,1.05],[-5,2,1.05],[-3,-6,.6],[.5,2.2,1.05],[14,0,1.4]].flatMap(q=>[0,1,2,3].map(g=>{state.gun=g;takeRifle(g);const a=aimAt(...q);return {gun:g,at:q,head:a.head,up:a.up,low:a.low}}))}}"""


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=SITE)); threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(channel='chrome', args=['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']); pg = b.new_page(viewport={'width': 400, 'height': 300})
    pg.on('pageerror', lambda e: print('PAGE ERROR', str(e)[:300]))
    pg.route(lambda u: '127.0.0.1' not in u and not u.startswith(('data:', 'blob:')), lambda r: r.fulfill(path=os.path.join(THREE, 'build/three.min.js')) if 'three.min.js' in r.request.url else r.abort())
    pg.goto('http://127.0.0.1:%d/convertible.html' % srv.server_port); pg.wait_for_function("window.__convertible&&window.__convertible.crew().partner&&!document.querySelector('#load')", timeout=180000)
    r = pg.evaluate(LOW); json.dump({"step": 3, "low": r['low']}, open(OUT, 'w'), separators=(',', ':'))
    print('%s: %d KB, %d tables. The parts one by one against all together: at most %.1f degrees off (%s)' % (os.path.basename(OUT), os.path.getsize(OUT) / 1024, len(r['low']) * 8, r['worst'] / 10, r['where']))
    if POSES: d = pg.evaluate(POSE); json.dump(d, open(POSES, 'w'), separators=(',', ':')); print(os.path.basename(POSES), len(d['poses']), 'poses')
    b.close()
