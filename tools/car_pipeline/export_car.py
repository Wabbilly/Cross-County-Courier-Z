# Exports the car from the Dev Tool garage page (three.js r128) to a raw GLB, with every swappable,
# moving and breakable part as a named node. Run mkpage.py first. Output: raw_car.glb, raw_meta.json
import json, os, sys
from playwright.sync_api import sync_playwright

PREP = r"""
() => {
 const I=window.__int, R=window.__rrz, T=I.T, car=R.car, body=I.body, meta={};
 const namedAnc=o=>{for(let p=o.parent;p;p=p.parent)if(p.name)return p;return null};
 // ---- neutral state: stock everything, gun stowed, nothing broken
 R.startClip && R.startClip('none');
 Object.assign(R.state,{front:0,plate:0,win:0,roof:0,engine:0,rim:1,stance:1,livery:0,tank:0,trunk:0,back:0,handgun:1,headgun:0,mg:0,noseOut:false,hood:false,trunkOpen:false,off:[],anim:'none',deployed:false,wear:0});
 for(const k in R.state) if(/^[dg]_/.test(k)) R.state[k]=0;
 R.apply();
 for(const b of [2,3,0]){R.state.back=b;R.apply();for(let i=0;i<60;i++)R.frame(.05,true)}
 R.state.handgun=0;R.apply();for(let i=0;i<80;i++)R.frame(.05,true);
 // ---- names for everything the game shows, hides or moves
 for(const k in I.M) I.M[k].name=k;
 // the machine guns' paint is stored the way it should look: the game's renderer shows vertex colours as they are stored (see README, crew_flat)
 for(const k of ['mgTan','mgBand','mgDark','mgRed']) I.M[k].color.convertLinearToSRGB();
 I.parts.win.forEach((list,t)=>list.forEach((o,i)=>{o.name='Win_T'+t+'_'+i}));
 I.stripeSets.forEach((g,i)=>{g.name=i<4?'Stripes_Hood_T'+(i+1):'Stripes_TrunkLid'});
 const dn=['DoorFR','DoorRR','DoorFL','DoorRL'];
 const livN=[null,'Livery_Bumblebee','Livery_Stripes','Livery_Taxi','Livery_Police'];
 I.liv.forEach((g,i)=>{if(!g)return;(g.userData.extra||[]).forEach((x,j)=>{if(!x.name)x.name=livN[i]+'_'+(i===1?'Lid':dn[j])});delete g.userData.extra});
 I.roofItems[0].name='Livery_Taxi_RoofSign';I.roofItems[1].name='Livery_Police_Lightbar';
 I.flash.name='Flash_Gun';['Flash_GunnerHandgun','Flash_DriverHandgun','Flash_BackSeat'].forEach((n,i)=>{if(I.pistolFlashes[i])I.pistolFlashes[i].name=n});
 I.armedGun.name='BackSeat_Armed_Handgun';
 for(const k in I.glassM){I.glassM[k].name='Glass_'+k;I.crackM[k].name='Crack_'+k}
 [I.driver,I.gunner,I.captive,I.armed].forEach(p=>{const n=p.P.name;p.U.name=n+'_Upper';p.H.name=n+'_Head';p.arms.forEach(a=>{const s=a.s<0?'L':'R';a.up.name=n+'_Arm'+s+'_Up';a.lo.name=n+'_Arm'+s+'_Lo';a.hand.name=n+'_Arm'+s+'_Hand'})});
 // ---- drop what the game rebuilds itself: soot layers, smoke sprites, the muzzle light
 const kill=[];car.traverse(o=>{if(o.name==='Soot'||o.isSprite||o.isLight)kill.push(o)});kill.forEach(o=>o.parent.remove(o));
 // ---- bullet holes: one merged mesh per panel and wear level
 I.holes.forEach(h=>{h.g.userData.mergeAs='Holes_L'+h.lvl;h.g.visible=true});
 // ---- wheels: one tyre, three rim styles to swap
 const st=I.STV[1];
 car.getObjectByName('Wheels').children.forEach(wg=>{const tag=wg.name.slice(6);while(wg.children.length)wg.remove(wg.children[0]);
  for(let sty=0;sty<3;sty++){const w=I.wheel(st.r,st.w,sty,false),ch=[...w.children];
   if(sty===1){wg.add(ch[0]);wg.add(ch[1])}
   const rg=new T.Group();rg.name='Rim'+sty+'_'+tag;rg.visible=sty===1;ch.slice(2).forEach(c=>rg.add(c));wg.add(rg)}});
 // ---- parts bolted to a fender or quarter panel ride with it: move them under the panel
 const hostOf=new Map();
 function host(b,G){const inner=b.nd.children[0];if(!G||G===body||G.name==='Body')return inner;const key=b.nd.name+'|'+G.name;let h=hostOf.get(key);
  if(!h){h=new T.Group();h.name=G.name+'_'+b.nd.name.replace('_','');h.visible=G.visible;inner.add(h);hostOf.set(key,h)}return h}
 const instRoute=new Map();   // InstancedMesh -> Map(index -> host)
 car.updateMatrixWorld(true);
 I.BR.forEach(b=>{if(!b.nd||!/^(Fender|Quarter)/.test(b.nd.name))return;
  b.R.forEach(r=>{r.o.matrixAutoUpdate=true;host(b,namedAnc(r.o)).attach(r.o)});
  b.I.forEach(r=>{let m=instRoute.get(r.o);if(!m)instRoute.set(r.o,m=new Map());m.set(r.i,host(b,namedAnc(r.o)))})});
 car.updateMatrixWorld(true);
 // ---- instanced rivets, bolts and weld beads become plain low-poly meshes
 const LOW={35:[new T.SphereGeometry(.0085,3,2),2],54:[new T.SphereGeometry(.011,4,2),1]};
 const ims=[];car.traverse(o=>{if(o.isInstancedMesh)ims.push(o)});
 const m4=new T.Matrix4(),m3=new T.Matrix3(),v=new T.Vector3();
 function bake(geo,mats){const g=geo.index?geo.toNonIndexed():geo,P=g.attributes.position,N=g.attributes.normal,n=P.count,pos=new Float32Array(n*3*mats.length),nor=new Float32Array(n*3*mats.length);
  mats.forEach((M,k)=>{m3.getNormalMatrix(M);for(let i=0;i<n;i++){v.fromBufferAttribute(P,i).applyMatrix4(M);pos.set([v.x,v.y,v.z],(k*n+i)*3);v.fromBufferAttribute(N,i).applyMatrix3(m3).normalize();nor.set([v.x,v.y,v.z],(k*n+i)*3)}});
  const out=new T.BufferGeometry();out.setAttribute('position',new T.BufferAttribute(pos,3));out.setAttribute('normal',new T.BufferAttribute(nor,3));return out}
 let instCount=0;
 ims.forEach(im=>{const low=LOW[im.geometry.attributes.position.count],geo=low?low[0]:im.geometry,step=low?low[1]:1,route=instRoute.get(im)||new Map(),groups=new Map();
  for(let i=0;i<im.count;i++){const h=route.get(i)||null;if(step>1&&i%step)continue;im.getMatrixAt(i,m4);if(!groups.has(h))groups.set(h,[]);groups.get(h).push(m4.clone())}
  groups.forEach((mats,h)=>{instCount+=mats.length;const mesh=new T.Mesh(bake(geo,mats),im.material);
   if(h){ // instance matrices are in the instanced mesh's parent space; the host sits in panel space
    im.parent.add(mesh);mesh.position.copy(im.position);mesh.quaternion.copy(im.quaternion);mesh.scale.copy(im.scale);mesh.updateMatrixWorld(true);h.attach(mesh)}
   else{mesh.position.copy(im.position);mesh.quaternion.copy(im.quaternion);mesh.scale.copy(im.scale);im.parent.add(mesh)}});
  im.parent.remove(im)});
 meta.instances=instCount;
 // ---- what is hidden by default, and rig data the game needs
 const hidden=[];car.traverse(o=>{if(o.name&&!o.visible)hidden.push(o.name)});meta.hidden=hidden;
 meta.pieces={};for(const k in R.pieces)meta.pieces[k]=R.pieces[k].userData.base.toArray().map(x=>+x.toFixed(4));
 meta.breakables=I.BR.map(b=>({k:b.k,name:b.n,node:b.nd?b.nd.name:null,hole:b.hole||null,side:b.side||0,up:b.up.toArray(),v:b.v.toArray(),c0:b.c0.toArray().map(x=>+x.toFixed(3))}));
 meta.glass=I.GL;meta.win=I.WIN;
 const names=[];car.traverse(o=>{if(o.name)names.push(o.name)});meta.names=names;
 let tris=0;car.traverse(o=>{if(o.isMesh){const g=o.geometry;tris+=(g.index?g.index.count:g.attributes.position.count)/3}});meta.tris=tris;
 R.pause&&R.pause(true);window.requestAnimationFrame=()=>0;      // the page's own loop must not run on the stripped scene
 car.traverse(o=>{for(const k of Object.keys(o.userData))if(!['base','mergeAs','L'].includes(k))delete o.userData[k];if(o.userData.base)o.userData.base=o.userData.base.toArray()});
 return meta;
}
"""
EXPORT = r"""
() => new Promise((res, rej) => {
  const car = window.__rrz.car;
  car.traverse(o => { o.userData.vis = o.visible; });
  new THREE.GLTFExporter().parse(car, buf => {
    const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([buf], {type: 'model/gltf-binary'})); a.download = 'raw_car.glb'; document.body.appendChild(a); a.click(); res(buf.byteLength);
  }, {binary: true, onlyVisible: false, embedImages: true});
})
"""
with sync_playwright() as p:
    b = p.chromium.launch(channel='chrome', args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--allow-file-access-from-files'])
    pg = b.new_page(viewport={'width': 1000, 'height': 800})
    # the page rolls dice for rust, grime and cracks: the same dice every time, so an export only changes what was changed in the page
    pg.add_init_script("(()=>{let a=20261219;Math.random=()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}})()")
    errs = []
    pg.on('pageerror', lambda e: errs.append(str(e) + ' @ ' + (e.stack or '')[:200]))
    pg.goto('file://' + os.path.abspath('page.html'))
    pg.wait_for_function('window.__rrz && window.__int', timeout=60000)
    meta = pg.evaluate(PREP)
    with pg.expect_download(timeout=300000) as dl:
        n = pg.evaluate(EXPORT)
    dl.value.save_as('raw_car.glb')
    json.dump(meta, open('raw_meta.json', 'w'))
    print('bytes', n, 'tris', meta['tris'], 'names', len(meta['names']), 'hidden', len(meta['hidden']), 'instances', meta['instances'], 'errors', errs[:5])
    b.close()
