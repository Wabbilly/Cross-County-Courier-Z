#!/usr/bin/env python3
"""The convertible, step 1 of 2: from its Dev Tool page (three.js) to a raw GLB with a name on everything the game shows, hides or moves.

  python3 export.py <page folder> <three folder> <out folder> [crew.json]

  page folder   the Dev Tool's files as they are published: convertible.html, convertible/, pickup/, assets/, data/
  three folder  node_modules/three from  npm i three@0.128.0
  crew.json     the two people with their gloves and sunglasses (bake_full.py). Left out, the page's own file is used, which has neither.

Writes raw.glb and raw_meta.json. Step 2: optimize.py. What the names mean to the game: README.md beside this file.
"""
import functools, http.server, json, os, sys, threading
from playwright.sync_api import sync_playwright

SITE, THREE, OUT = map(os.path.abspath, sys.argv[1:4])
CREW = os.path.abspath(sys.argv[4]) if len(sys.argv) > 4 else None
SINK = 0.105      # the dark sheets behind the panels go this deep under the metal: no dent is deeper (CarRig.DENTS: 0.0945), so none of them ever shows through one

PREP = r"""
(SINK) => {
 const q=window.__convertible,meta={},V3=(x,y,z)=>new T.Vector3(x,y,z),by=(n,o)=>(o||body).getObjectByName(n),all=(re,o)=>{const l=[];(o||body).traverse(k=>{if(re.test(k.name))l.push(k)});return l};
 const need=(n,o)=>{const k=by(n,o);if(!k)throw new Error('the page has no '+n);return k},group=(n,p)=>{const g=new T.Group();g.name=n;p.add(g);return g},gone=o=>o&&o.parent&&o.parent.remove(o);
 window.__still=1;
 // ---- as it comes: stock everything, nothing broken, he stands and aims ahead
 Object.assign(state,build(0),{nose:0,lights:false,blink:false,trunk:1,trunkOpen:false,tow:0,next:0,paint:4,trim:0,stripe:0,hoodOpen:false,act:0,sweep:false,wear:0});for(const k of DKEY)state[k]=0;
 q.set({stand:1,head:0,elev:0});if(!ready)applyDamage();
 const {driver,partner}=q.crew(),bd=CREWD.people;
 // ---- what the game builds itself, or has no use for
 car.updateMatrixWorld(true);
 {const l=[];car.traverse(o=>{if(['Soot','Smoke','Halo','Scrape'].includes(o.name)||o.isSprite||o.isLight)l.push(o)});l.forEach(gone)}
 ['Trailer','Rocket_Mount'].forEach(n=>gone(by(n,car)));all(/^Magazine_Fresh$/).forEach(gone);struts.forEach(s=>{gone(s.t);gone(s.r)});all(/^Safety_Strap$/).forEach(gone);
 // ---- materials by the names the game knows
 for(const k in M)if(!/^crew_/.test(M[k].name||''))M[k].name=k;
 M.crack.name='scratch';M.cracked.name='crack';STRIPE.name='stripeD';M.blink.name='amber';M.cover.name='glass';
 M.paint2.map=null;M.paint2.name='trim';M.paint2.color.set('#17181a').convertSRGBToLinear();
 by('Plate_Rear').material.name='plate';body.traverse(o=>{if(o.isMesh&&o.material===M.tailO)o.material=M.tail2});
 for(const k of ['mgRed'])M[k].color.convertLinearToSRGB();      // (kept as it should look, see tools/car_pipeline/README.md, crew_flat)
 // ---- pieces of one part, one for each material: they become one part again
 car.traverse(o=>{if(o.parent&&o.name&&new RegExp('^'+(o.parent.name||'?').replace(/[^\w]/g,'.')+'_\\d+$').test(o.name))o.name=''});
 // ---- the dark sheets and the wheel wells go deeper, out of reach of any dent
 const v=V3(0,0,0),n=V3(0,0,0),sink=(o,deep)=>{o.geometry=o.geometry.clone();o.updateWorldMatrix(true,false);const m=new T.Matrix4().copy(body.matrixWorld).invert().multiply(o.matrixWorld),i=m.clone().invert(),p=o.geometry.attributes.position;let moved=0;
  for(let k=0;k<p.count;k++){v.fromBufferAttribute(p,k).applyMatrix4(m);let s=0;while(hull(v.x,v.y,v.z)>-deep&&s++<60){n.copy(hullN(v));v.addScaledVector(n,-.004)}if(s)moved++;v.applyMatrix4(i);p.setXYZ(k,v.x,v.y,v.z)}return moved};
 meta.sunk={};all(/^Shell_/).forEach(o=>{const k=o.name;meta.sunk[k]=sink(o,SINK)});
 all(/^(Fender_Back_|Wheel_Well_)/).forEach(o=>{o.geometry=o.geometry.clone();const p=o.geometry.attributes.position;let c=0;for(let k=0;k<p.count;k++){v.fromBufferAttribute(p,k);const s=Math.sign(v.z)||1,out=hullSide(clamp(v.x,-2.4,2.35),Math.max(.24,v.y))-.078;if(Math.abs(v.z)>out){p.setZ(k,s*out);c++}}meta.sunk[o.name]=c});
 // ---- the folded edges of the panels are dark on their inner side, so a gap between two of them is a dark line in any light
 {let cut=0;const inner=(o)=>{const g=o.geometry.index?o.geometry.toNonIndexed():o.geometry.clone(),A=g.attributes,n0=A.position.count,keep=[],fold=[];o.updateWorldMatrix(true,false);const m=new T.Matrix4().copy(body.matrixWorld).invert().multiply(o.matrixWorld);
   for(let i=0;i<n0;i+=3){let in3=true,deep=0;for(let k=0;k<3;k++){v.fromBufferAttribute(A.position,i+k).applyMatrix4(m);const f=hull(v.x,v.y,v.z);if(f>-.0021)in3=false;deep=Math.min(deep,f)}(in3&&deep<-.006?fold:keep).push(i,i+1,i+2)}
   if(!fold.length)return;const pick=l=>{const q=new T.BufferGeometry();for(const n in A){const w=A[n].itemSize,f=new Float32Array(l.length*w);l.forEach((i,j)=>{for(let c=0;c<w;c++)f[j*w+c]=A[n].array[i*w+c]});q.setAttribute(n,new T.BufferAttribute(f,w))}return q};
   o.geometry=pick(keep);const e=new T.Mesh(pick(fold),HEM);o.add(e);cut+=fold.length/3},HEM=new T.MeshStandardMaterial({color:0x050505,roughness:.95,side:T.DoubleSide});HEM.name='hem';
  all(/^(Fender_F[LR]_Skin(_Pop)?|Door_F[LR]_Skin|Quarter_R[LR]_Skin|Hood_T\d|Front_Skin(_Pop)?|TrunkLid_Skin|Bumper_Rear_Skin|Deck_Skin)$/).forEach(inner);meta.folds=cut}
 // ---- the nose is the car's own skin: what gets bolted on in front of it are the front ends
 const nose=need('Front_Stock');nose.name='Nose';nose.children[0].name='Nose_Mesh';need('Front_Skin').name='Nose_Skin';need('Front_Skin_Pop').name='Nose_Skin_Pop';const NM=nose.children[0];
 {const g=group('Front_Stock',NM);['R','L'].forEach(t=>{const o=need('Driving_Lamp_'+t);o.name='';g.attach(o)})}
 {const g=group('Nose_Lights_Pop',NM);g.visible=false;['Signal_FR_Pop','Signal_FL_Pop','Headlamp_Hole_R','Headlamp_Hole_L'].forEach(k=>{const o=need(k);o.name='';o.visible=true;o.children.forEach(c=>c.name='');g.attach(o)})}
 [1,2,3,4].forEach(t=>{need('Front_T'+t+'_Blinkers').name='Front_T'+t+'_Pop'});
 // the stripes: one part a panel
 [['Stripe_Hood','Stripes_Hood',need('Hood').children[0]],['Stripe_Front','Stripes_Nose',NM],['Stripe_Deck','Stripes_Deck',body],['Stripe_Trunk','Stripes_TrunkLid',need('TrunkLid').children[0]],['Stripe_Rear','Stripes_Rear',need('Bumper_Rear').children[0]]].forEach(([a,b,p])=>{const g=group(b,p);g.visible=false;all(new RegExp('^'+a+'$')).forEach(o=>{o.name='';o.visible=true;g.attach(o)})});
 // ---- both kinds of headlight. They stay when the nose or a fender is torn off
 {const g=group('Headlamps',body);['R','L'].forEach(t=>{const o=need('Headlamp_Fixed_'+t);o.name='';o.traverse(k=>{if(k!==o)k.name=''});g.attach(o)});
  const p=group('Headlamps_Pop',body);p.visible=false;['R','L'].forEach(t=>{const o=need('Headlamp_'+t);o.visible=true;p.attach(o);const w=o.userData.lamps;w.visible=true;w.scale.setScalar(1)})}
 // ---- doors: handle and slot are off when plating covers them
 knobs.forEach(o=>{const t=o.position.z<0?'L':'R',D=need('Door_F'+t).children[0];let g=by('Plate_Stock_DoorF'+t);if(!g)g=group('Plate_Stock_DoorF'+t,D);g.attach(o)});
 // ---- the painted deck behind the seats is the shell; what never moves joins the body, the cockpit or the panel it leaves with
 {const D=need('Deck');D.name='Body_Shell';all(/^Deck_/,D).forEach(o=>o.name='')}
 const loose=(re,to)=>all(re).forEach(o=>{o.name='';if(to)to.attach(o)});
 ['R','L'].forEach(t=>{loose(new RegExp('^(Shell_Fender_|Fender_Back_)'+t+'2?$'),need('Fender_F'+t).children[0]);loose(new RegExp('^(Door_Card_|Window_Seal_|Mirror_)'+t+'$'))});
 ['R','L'].forEach(t=>need('Shell_Door_'+t).name='DoorHole_F'+t);
 loose(/^(Shell_(Hip|Tail|Nose|Corner)_[LR]|Wheel_Well_|Rocker_|Cowl|Underbody|Tailpipe|Front_Mouth|Front_Grille|Front_Splitter|Lamp_Rear_|Marker_|Plate_Rear|Lamp_High|Fuel_Gap|Fuel_Flap)/);
 {const d=need('Hood_Dark');all(/^Shell_Hood_/,d).forEach(o=>o.name='')}
 {const C=need('Cockpit');loose(/^(Cockpit_Side_|Turn_Base)/,C);all(/^Magazine$/,need('Magazine_Crate')).forEach(o=>o.name='');loose(/^(Cockpit_Wall_|Bulkhead|Firewall|Dash|Gauges|Magazine_Crate)/)}
 loose(/^(Pillar_A_|Header)/);loose(/^(Trunk_Floor|Trunk_Seal)$/);
 // the lid's inner side is part of its skin, so a dent takes it along
 {const L=need('TrunkLid_Skin');['TrunkLid_Inner','TrunkLid_Panel'].forEach(k=>{const o=need(k);o.name='';L.attach(o)})}
 // ---- engines: what stands up through the hood is seen with the hood shut as well. The scoops are part of their hood
 need('Engine_T3_Top').name='EngineTop_T3';need('Engine_T4_Top').name='EngineTop_T4';need('Engine_Bay').name='EngineBay';
 for(let t=1;t<5;t++){const o=need('Hood_T'+t+'_Trim');o.name='';o.visible=true;need('Hood_T'+t).attach(o)}
 // ---- behind the panels
 for(const [a,b] of [['Lamp_Bracket_R','Under_Lamp_R'],['Lamp_Bracket_L','Under_Lamp_L'],['Under_Front','Under_Nose'],['Under_Rear','Under_Tail'],['Gun_Arms','Under_Guns']])need(a).name=b;
 // ---- the headlight guns hang on a smaller mount: its size goes into theirs
 {const o=need('Nose_Mount');o.name='';o.visible=true}all(/^Pod_[LR]$/).forEach(o=>o.name='');
 // ---- wheels: one tire, three rims to swap, measured on the stock stance
 {const st=STANCES[1][1],W=need('Wheels',car);W.children.filter(o=>/^Wheel_/.test(o.name)).forEach(g=>{const tag=g.name.slice(6),k=tag[0]==='R',r=k?st.r:st.f,w=(k?.305:.262)+st.w;while(g.children.length)g.remove(g.children[0]);g.rotation.z=0;
   [alloyWheel(r,w),wheel(r,w,1,false),wheel(r,w,2,false)].forEach((s,i)=>{const c=[...s.children];if(!i)g.add(c[0]);const R=new T.Group();R.name='Rim'+i+'_'+tag;R.visible=!i;c.slice(1).forEach(o=>R.add(o));g.add(R)})})}
 // ---- the people, on the names of the first car's two. Their gloves and sunglasses come from the same file
 [[driver,'Crew_Driver'],[partner,'Crew_Gunner']].forEach(([p,name])=>{p.P.name=name;p.P.children.forEach(o=>{if(/_Legs$/.test(o.name))o.name=''});p.U.name=name+'_Upper';p.H.name=name+'_Head';p.I.name='';p.I.children.forEach(o=>{if(o.isMesh)o.name=''});p.H.children.forEach(o=>{if(o.isMesh)o.name=''});
  p.arms.forEach(a=>{const s=a.s<0?'L':'R';a.up.name=name+'_Arm'+s+'_Up';a.lo.name=name+'_Arm'+s+'_Lo';a.hand.name=name+'_Arm'+s+'_Hand'});if(bd[name].Shades){const s=crewMesh(bd[name].Shades,p.H);s.name=name+'_Sunglasses';s.visible=false}});
 // his legs, standing straight, without their bones: optimize.py puts those back in, from the same file
 {const r=partner.rig,m=new T.Mesh(r.geometry.clone(),r.material);m.geometry.deleteAttribute('skinIndex');m.geometry.deleteAttribute('skinWeight');m.name='Crew_Gunner_Legs';partner.P.add(m);gone(r)}
 need('Driver_Place').name='';
 // the straps from his belt to the floor: each one a strip as long as 1, up its own y. The game stretches it
 ['L','R'].forEach(t=>{const g=new T.PlaneGeometry(.038,1);g.translate(0,.5,0);const m=new T.Mesh(g,M.belt);m.name='Safety_Strap_'+t;partner.P.add(m)});
 // ---- his rifles have the machine guns' names, one a tier, each with its own magazine
 {const R=need('Rifle');[1,2,3,4].forEach(t=>{const g=need('Rifle_T'+t);g.name='Gun_T'+t;need('Magazine',g).name='Mag_T'+t});flash.name='Flash_Gun';flash.visible=false}
 // ---- the crew's handguns, and what the driver carries his in
 {const a=pistol(body);a.name='Driver_Handgun';a.position.set(-.20,1.18,-1.05);const b=pistol(body);b.name='Gunner_Handgun';b.position.set(-.3,1.6,.4);pistolFlashes.slice(-2).forEach((f,i)=>{f.name=['Flash_DriverHandgun','Flash_GunnerHandgun'][i]});a.visible=b.visible=false;
  const h=group('Driver_Holster',driver.U);h.position.set(.035,-.02,-.185);rbox(.095,.150,.045,M.leatherB,0,0,0,h,0,0,.12,.008)}
 // ---- bullet holes, where the page puts them: two sheets a panel, by wear
 let holes=0;for(const z of ZN){if(!z.holes.length)continue;const h=Math.ceil(z.holes.length/2),on=z.P[0],to=on.isMesh?on:on.children[0];[z.holes.slice(0,h),z.holes.slice(h)].forEach((l,i)=>{if(!l.length)return;const g=holeMesh(z,[],0,l),p=g.attributes.position,c=g.attributes.color,N=g.attributes.normal,parts=[[[],[]],[[],[]]];
   for(let k=0;k<p.count;k+=3){const d=(c.getX(k)+c.getX(k+1)+c.getX(k+2)<.05)?0:1;for(let j=0;j<3;j++){parts[d][0].push(p.getX(k+j),p.getY(k+j),p.getZ(k+j));parts[d][1].push(N.getX(k+j),N.getY(k+j),N.getZ(k+j))}}
   parts.forEach(([a,b],d)=>{const q=new T.BufferGeometry();q.setAttribute('position',new T.Float32BufferAttribute(a,3));q.setAttribute('normal',new T.Float32BufferAttribute(b,3));const m=new T.Mesh(q,new T.MeshStandardMaterial(d?{name:'holeR',color:new T.Color(.28,.266,.246),metalness:.45,roughness:.5,side:T.DoubleSide}:{name:'holeD',color:new T.Color(.003,.003,.003),roughness:1,side:T.DoubleSide}));m.userData.mergeAs='Holes_L'+(i+1);to.add(m);holes++})})}
 meta.holes=holes;
 // ---- instanced rivets, bolts and weld beads become plain low meshes
 car.updateMatrixWorld(true);
 const LOW=new Map(),lower=g=>{if(!LOW.has(g)){g.computeBoundingBox();const s=g.boundingBox.getSize(V3(0,0,0)),b=g.boundingBox.getCenter(V3(0,0,0)),n=g.attributes.position.count,big=Math.max(s.x,s.y,s.z);let l=g;
   if(n>30&&big<.03){l=new T.ConeGeometry(Math.max(s.x,s.y)*.56,s.z,5,1,true).rotateX(PI/2);const p=l.attributes.position;for(let i=0;i<p.count;i++){if(p.getZ(i)>0){const a=i/5*PI*2;p.setXYZ(i,Math.cos(a)*s.x*.0,Math.sin(a)*s.y*.0,s.z*.5)}}l.translate(b.x,b.y,b.z);l.computeVertexNormals()}LOW.set(g,l)}return LOW.get(g)};
 const ims=[];car.traverse(o=>{if(o.isInstancedMesh)ims.push(o)});const m4=new T.Matrix4(),m3=new T.Matrix3();let inst0=0;
 ims.forEach(im=>{const s=lower(im.geometry),g=s.index?s.toNonIndexed():s,P=g.attributes.position,N=g.attributes.normal,n0=P.count,pos=new Float32Array(n0*3*im.count),nor=new Float32Array(n0*3*im.count);
  for(let k=0;k<im.count;k++){im.getMatrixAt(k,m4);m3.getNormalMatrix(m4);for(let i=0;i<n0;i++){v.fromBufferAttribute(P,i).applyMatrix4(m4);pos.set([v.x,v.y,v.z],(k*n0+i)*3);v.fromBufferAttribute(N,i).applyMatrix3(m3).normalize();nor.set([v.x,v.y,v.z],(k*n0+i)*3)}}inst0+=im.count;
  const o=new T.BufferGeometry();o.setAttribute('position',new T.BufferAttribute(pos,3));o.setAttribute('normal',new T.BufferAttribute(nor,3));const m=new T.Mesh(o,im.material);m.position.copy(im.position);m.quaternion.copy(im.quaternion);m.scale.copy(im.scale);m.visible=im.visible;im.parent.add(m);im.parent.remove(im)});
 meta.instances=inst0;
 // ---- what is left with a name, what is hidden, and the numbers the game's file is checked against
 car.name='Convertible';const names={},hidden=[];car.traverse(o=>{if(o.name){names[o.name]=(names[o.name]||0)+1;if(!o.visible)hidden.push(o.name)}});meta.names=Object.keys(names);meta.twice=Object.keys(names).filter(k=>names[k]>1);meta.hidden=[...new Set(hidden)];
 meta.pieces={};for(const k in pieces)meta.pieces[k]=pieces[k].position.toArray().map(x=>+x.toFixed(4));
 meta.zones=ZN.map(z=>({k:z.k,name:z.n,off:!!z.off,hp:z.hp,at:z.at,face:z.face,fly:z.fly||null,ajar:z.ajar||null,sag:z.sag||null}));meta.P=P;meta.stances=STANCES.map(s=>s[1]);
 let tris=0,meshes=0;car.traverse(o=>{if(o.isMesh){const g=o.geometry;tris+=(g.index?g.index.count:g.attributes.position.count)/3;meshes++}});meta.tris=Math.round(tris);meta.meshes=meshes;
 window.requestAnimationFrame=()=>0;
 car.traverse(o=>{for(const k of Object.keys(o.userData))if(k!=='mergeAs')delete o.userData[k];o.userData.vis=o.visible});
 return meta}
"""
EXPORT = r"""
() => new Promise((res, rej) => { new THREE.GLTFExporter().parse(car, buf => { const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([buf],{type:'model/gltf-binary'}));a.download='raw.glb';document.body.appendChild(a);a.click();res(buf.byteLength) }, {binary:true,onlyVisible:false,embedImages:true}) })
"""


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass


def main():
    srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=SITE))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    os.makedirs(OUT, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(channel='chrome', args=['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        pg = b.new_page(viewport={'width': 640, 'height': 480})
        # the page draws its rust and dirt with dice of its own; whatever else asks for one gets the same number every time
        pg.add_init_script("(()=>{let a=20261228;Math.random=()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}})()")
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))

        def outside(r):
            u = r.request.url
            f = os.path.join(THREE, 'build/three.min.js' if 'three.min.js' in u else 'examples/js/' + u.split('examples/js/')[1] if 'examples/js/' in u else '-')
            r.fulfill(path=f) if os.path.isfile(f) else r.abort()
        pg.route(lambda u: '127.0.0.1' not in u and not u.startswith(('data:', 'blob:')), outside)
        # gaps between panels: 8 mm instead of 5.6, so they still read as lines when the car is a hand wide
        src = open(os.path.join(SITE, 'convertible/convertible.js')).read(); assert src.count('const G=.0028;') == 1
        pg.route('**/convertible/convertible.js', lambda r: r.fulfill(body=src.replace('const G=.0028;', 'const G=.0040;'), content_type='text/javascript; charset=utf-8'))
        if CREW: pg.route('**/convertible/crew.json', lambda r: r.fulfill(path=CREW, content_type='application/json'))
        pg.goto('http://127.0.0.1:%d/convertible.html' % srv.server_port)
        pg.wait_for_function("window.__convertible&&window.__convertible.crew().partner&&!document.querySelector('#load')", timeout=180000)
        meta = pg.evaluate(PREP, SINK)
        meta['glass'] = pg.evaluate("Array.from({length:25},(_,i)=>Array.from({length:9},(_,j)=>glassAt(i/12-1,j/8).toArray().map(v=>+v.toFixed(5))))")      # the windshield, for cockpit.py
        pg.add_script_tag(path=os.path.join(THREE, 'examples/js/exporters/GLTFExporter.js'))
        with pg.expect_download(timeout=600000) as dl: size = pg.evaluate(EXPORT)
        dl.value.save_as(os.path.join(OUT, 'raw.glb'))
        json.dump(meta, open(os.path.join(OUT, 'raw_meta.json'), 'w'))
        print('raw.glb %.1f MB, %d triangles in %d meshes, %d names, %d hidden, %d rivets and the like' % (size / 1e6, meta['tris'], meta['meshes'], len(meta['names']), len(meta['hidden']), meta['instances']))
        print('names used more than once:', meta['twice'] or 'none', '| page errors:', errs[:5] or 'none')
        print('moved out of the way of dents:', sum(meta['sunk'].values()), 'corners | folded edges made dark:', round(meta['folds']), 'triangles')
        b.close()


main()
