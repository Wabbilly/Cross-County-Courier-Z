// The page round the pickup: light, crew, what it tows, where the gun can reach, cameras and controls.
const $=s=>document.querySelector(s),stage=$('#stage'),cv=$('#cv'),small=Math.min(innerWidth,innerHeight)<700;
const PAINTS=[['Barn red','#7a1d18'],['Seafoam','#79c2ae'],['Surf blue','#2d6aa3'],['Tractor green','#2e6a3a'],['Taxi yellow','#efbd2c'],['Oxidized red','#9a3b2b'],['Bone white','#e4e1d8'],['Desert tan','#c4a272'],['Gloss black','#0f1012'],['Factory primer','#7d8285']];
const LOWER=[['Same','' ],['Bone white','#e4e1d8'],['Black','#141416']];
const KEY='cccz-pickup-2',DEF={tab:'up',ring:0,mg:0,front:0,plate:0,win:0,headgun:0,rocket:0,warhead:0,engine:0,tank:0,rim:0,stance:1,head:55,elev:0,sweep:true,seat:1,tow:0,next:0,paint:0,low:1,stripes:true,blind:false,hoodOpen:false,...Object.fromEntries(DKEY.map(k=>[k,0]))};
// one tier for the whole truck: the same recipe the first car's Full builds use, plus the two gun slots
const BUILDS=['Stock','Scavenged','Garage-built','Convoy','Modern'],build=v=>({ring:v,front:v,plate:v,win:v,headgun:v,rocket:v,warhead:Math.max(0,v-1),mg:Math.max(0,v-1),engine:Math.max(0,v-1),rim:[0,0,1,2,2][v],stance:[1,1,1,2,2][v],tank:[0,0,1,2,2][v]});
let state={...DEF};try{Object.assign(state,JSON.parse(localStorage.getItem(KEY))||{})}catch(e){}
const save=()=>{try{localStorage.setItem(KEY,JSON.stringify(state))}catch(e){}};

/* ---------- light: the first car's studio, unchanged, so the two can be compared fairly ---------- */
const renderer=new T.WebGLRenderer({canvas:cv,antialias:true,powerPreference:'high-performance'});
renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,2));renderer.outputEncoding=T.sRGBEncoding;renderer.toneMapping=T.ACESFilmicToneMapping;renderer.toneMappingExposure=1.0;
renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFSoftShadowMap;
scene.background=new T.Color(0x121315);scene.fog=new T.Fog(0x121315,16,44);
const camera=new T.PerspectiveCamera(30,1,.05,120);
{const es=new T.Scene(),g=new T.SphereGeometry(30,32,16),p=g.attributes.position,c=[],top=new T.Color(0x3a3f44),mid=new T.Color(0x1c1e20),bot=new T.Color(0x0b0c0d);
 for(let i=0;i<p.count;i++){const y=p.getY(i)/30,col=y>0?mid.clone().lerp(top,Math.pow(y,.8)):mid.clone().lerp(bot,Math.min(1,-y*3));c.push(col.r,col.g,col.b)}
 g.setAttribute('color',new T.Float32BufferAttribute(c,3));es.add(new T.Mesh(g,new T.MeshBasicMaterial({vertexColors:true,side:T.BackSide})));
 const L=(x,y,z,w,h,v)=>{const m=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({color:new T.Color(v,v,v),side:T.DoubleSide}));m.position.set(x,y,z);m.lookAt(0,.8,0);es.add(m)};
 L(0,9,0,10,1.2,.55);L(0,9,2.2,10,.5,.4);L(0,9,-2.2,10,.5,.4);L(0,1.9,9,16,.45,1.1);L(0,1.9,-9,16,.45,1.1);L(10,3,3,4,3,.8);L(-10,3.5,-2,3,3,.5);L(4,.6,8,6,.3,.3);
 scene.environment=new T.PMREMGenerator(renderer).fromScene(es,.02).texture}
scene.add(new T.HemisphereLight(0xd8d4c8,0x1a1816,.45));
const sun=new T.DirectionalLight(0xfff0dc,1.6);sun.position.set(3,9,4);sun.castShadow=true;sun.shadow.mapSize.set(small?1536:2048,small?1536:2048);sun.shadow.bias=-.0003;sun.shadow.normalBias=.015;scene.add(sun,sun.target);
const rimL=new T.DirectionalLight(0xb8ccff,.7);rimL.position.set(-6,3.5,-5);scene.add(rimL);const kick=new T.DirectionalLight(0xffe2c4,.35);kick.position.set(6,1.2,-2);scene.add(kick);
{floorT.repeat.set(14,14);const gm=new T.Mesh(new T.CircleGeometry(44,64),new T.MeshStandardMaterial({map:floorT,color:0x4a4846,roughness:.82,envMapIntensity:.25}));gm.rotation.x=-PI/2;gm.receiveShadow=true;scene.add(gm)}
const blobM=new T.MeshBasicMaterial({map:blobT,transparent:true,opacity:.85,depthWrite:false,color:0}),blob=(x,z,l,w,p)=>{const m=new T.Mesh(new T.PlaneGeometry(l,w),blobM);m.rotation.x=-PI/2;m.position.set(x,.004,z);(p||scene).add(m);return m};
blob(-.05,0,5.7,2.3);for(const x of [P.fa,P.ra])sides(s=>blob(x,s*.735,.7,.42));

/* ---------- crew: the same two people, the same arms, new seats ---------- */
let driver,gunner,rider,riderRope;
function buildCrew(){
 const cab=new T.Group();cab.position.set(DX,UP,0);body.add(cab);
 driver=person(cab,.05,-SIDE,{name:'Crew_Driver',skin:M.skinL,top:M.leather,chest:M.tee,pants:M.denim,hair:'greaser',hairM:M.hairG});
 const up=new T.Group();up.position.set(0,SEATY,0);turret.add(up);gunner=person(up,GX+.03,0,{name:'Crew_Gunner',skin:M.skinD,top:M.suede,collar:M.turtle,pants:M.slacks,hair:'afro',hairM:M.hairA,hy:1.15});
 rider=person(cab,.05,SIDE,{name:'FrontSeat_Passenger',skin:M.skinM,top:M.shirt,pants:M.denim,hair:'sack',hy:1.16,tilt:-.14});
 riderRope=mesh(new T.TorusGeometry(.04,.012,6,14),M.rope,rider.A,DX+.05+.185,UP+.957,SIDE,0,PI/2,0);riderRope.scale.set(1.9,1.15,1);
 [[driver,.03],[gunner,.05]].forEach(([p,l])=>{p.lean=l})}
const frontCrate=grp();frontCrate.name='FrontSeat_Crate';
{const g=frontCrate,x=.06,y=1.035,z=SIDE,w=.44,h=.40,d=.46;for(let i=0;i<4;i++){const yy=y+.05+i*.1;sides(s=>{rbox(w,.092,.018,M.wood,x,yy,z+s*(d/2),g,0,0,0,.003);rbox(.018,.092,d,M.wood,x+s*(w/2),yy,z,g,0,0,0,.003)});rbox(w/4-.006,.018,d,M.wood,x-w/2+w/8+i*w/4,y+h+.004,z,g,0,0,0,.003)}
 sides(s=>sides(q=>rbox(.045,h,.045,M.woodD,x+s*(w/2-.004),y+h/2,z+q*(d/2-.004),g,0,0,0,.004)));rbox(w-.02,h-.02,d-.02,M.woodD,x,y+h/2,z,g);for(const q of [-.11,.11]){rbox(w+.05,.008,.035,M.satin,x,y+h+.018,z+q,g,0,0,0,.002);rbox(.008,h,.035,M.satin,x+w/2+.024,y+h/2,z+q,g,0,0,0,.002)}}
const _q=V(0,0,0);
function hold(p,i,n,x,y,z,dx,dy,dz,palm,on,px,py,pz,pn){const a=p.arms[i];a.tgt.set(x,y,z).applyMatrix4(n.matrixWorld).applyMatrix4(_bi);a.hd.set(dx,dy,dz).transformDirection(n.matrixWorld).transformDirection(_bi);
 if(palm)a.pn.set(palm[0],palm[1],palm[2]).transformDirection(n.matrixWorld).transformDirection(_bi);else palmDef(a.hd,a.pn);a.on=on;_q.set(px,py,pz);if(pn)_q.transformDirection(pn.matrixWorld).transformDirection(_bi);a.pole.copy(_q);reach(p,a)}
function pose(t){if(!driver)return;
 for(const [p,f,r] of [[driver,0,4.2],[gunner,1.3,4.8],[rider,.6,3.1]]){const b=Math.sin((t+f)*PI*2/r);p.U.rotation.z=-(p.lean||0)+b*.010;p.U.position.y=.84+b*.0035}
 gunner.H.rotation.z=clamp(pitch.rotation.z*.7,-.35,.3)+.02;driver.H.rotation.y=.10*Math.sin(t*.37);rider.H.rotation.y=.25*Math.sin(t*.9);rider.H.rotation.z=-.14+.05*Math.sin(t*1.7);
 body.updateMatrixWorld(true);_bi.copy(body.matrixWorld).invert();const r=.165+.014;
 [-1,1].forEach((s,i)=>{const a=s*PI/3,S=Math.sin(a),C=Math.cos(a);hold(driver,i,steerW,S*r,C*r,.045,-S*.014,-C*.014,-.045,[-S,-C,0],true,.1,-1,s*.3);
  hold(gunner,i,pitch,-.305,.005,s*.042,1,0,0,[0,0,-s],true,-.15,-1,s*.55,turret);hold(rider,i,rider.P,.17,.955,s*.035,1,-.2,-s*.15,null,false,-.2,-.6,s)})}

/* ---------- trailers: the game's own sizes (tools/scenery_pipeline/models_cargo.py), simply dressed ---------- */
const trailer=new T.Group();trailer.name='Trailer';trailer.position.set(P.ball[0],0,0);car.add(trailer);const tow=[null,new T.Group(),new T.Group()],TOWBOX=[null,[-1.1,-5.8,.98,1.68],[-.85,-6.12,1.08,2.37]];
{const paint=cl(std({map:rustT,color:0xffffff,roughness:.8})),tb=cl(std({map:pitT,color:0x7f7d6c,roughness:.78})),tf=cl(std({map:pitT,color:0x5f6e75,roughness:.78}));
 [1,2].forEach(k=>{const g=tow[k],pm=k===1?tf:tb;trailer.add(g);const w=(x0,x1,h,d,m,y,z)=>rbox(Math.abs(x1-x0),h,d,m,(x0+x1)/2,y,z||0,g,0,0,0,.01);
  rbox(.30,.16,.16,M.dsteel,-.02,.44,0,g,0,0,0,.02);sides(s=>{bar(V(-.08,.47,s*.04),V(-1.25,.52,s*.62),.07,.07,M.dsteel,g,V(0,1,0));w(-.85,-6.12,.16,.10,M.dsteel,.55,s*.62);tube([V(-.02,.40,s*.06),V(-.35,.24,s*.16),V(-.80,.44,s*.36)],.010,M.steel,g)});
  rod(V(-.62,.20,.22),V(-.62,.92,.22),.032,M.steel,g);for(const x of [-4.18,-5.02])sides(s=>{const q=wheel(.36,.24,0,false);q.position.set(x,.36,s*.98);if(s<0)q.rotation.y=PI;g.add(q)});sides(s=>{rbox(1.9,.035,.34,pm,-4.6,.82,s*1.0,g,0,0,0,.012);rbox(.04,.12,.26,M.tail,-6.20,.60,s*.86,g,0,0,0,.01)});
  w(-.85,-6.12,.09,2.1,M.woodD,.70);sides(s=>w(-.85,-6.12,.15,.07,pm,.70,s*1.05));w(-.82,-.89,.15,2.17,pm,.70);w(-6.08,-6.15,.15,2.17,pm,.70);blob(-3.5,0,6.6,2.9,g);
  if(k===1){for(const z of [-.95,0,.95])rbox(.07,.95,.07,M.dsteel,-.89,1.215,z,g);for(let i=0;i<3;i++)rbox(.05,.20,2.04,M.wood,-.89,.92+i*.30,0,g);
   const L=[];sides(s=>{for(let r=0;r<6;r++)for(let c=0;c<4;c++)L.push([-3.45+(R()-.5)*.10,.88+r*.135,s*.5+(c-1.5)*.232])});inst(L,rbox(4.7,.118,.222,M.wood,0,-50,0,g).geometry,M.wood,g);for(const x of [-1.75,-3.5,-5.2])rbox(.06,.012,1.96,M.acc,x,1.625,0,g);for(const x of [-1.75,-3.5,-5.2])sides(s=>rbox(.06,.82,.012,M.acc,x,1.215,s*.975,g))}
  else{w(-.87,-6.10,1.58,2.10,pm,1.56);w(-.84,-6.13,.05,2.16,pm,2.345);for(let x=-1.15;x>-6;x-=.42)sides(s=>rbox(.05,1.52,.035,pm,x,1.56,s*1.058,g,0,0,0,.008));for(let z=-.8;z<=.81;z+=.4)rbox(.035,1.52,.05,pm,-.862,1.56,z,g,0,0,0,.008);
   sides(s=>{rbox(.03,1.44,.96,pm,-6.112,1.55,s*.50,g,0,0,0,.01);rod(V(-6.15,.86,s*.18),V(-6.15,2.26,s*.18),.016,M.steel,g)});w(-.86,-6.11,.06,2.14,M.rust,.80)}})}

/* ---------- where the gun can point ---------- */
// What stands in the way, as boxes in vehicle space: [x from, x to, z from, z to, top]
const SOLID=[[-.48,.585,-.72,.72,P.roof],[P.cowl,P.nose,-.85,.85,1.20],[-.71,-.58,-.70,.70,1.775],[P.bed[1],P.bed[0],.755,.89,1.195],[P.bed[1],P.bed[0],-.89,-.755,1.195],[P.bed[1]-.06,P.bed[1],-.86,.86,1.175]];
const lifted=()=>STANCES[state.stance][1].b,solids=()=>state.tow?[...SOLID,[P.ball[0]+TOWBOX[state.tow][1],P.ball[0]+TOWBOX[state.tow][0],-TOWBOX[state.tow][2],TOWBOX[state.tow][2],TOWBOX[state.tow][3]-lifted()]]:SOLID; // trailers stand on the ground, the gun on the truck
const DOWN=-30*PI/180,UPMAX=45*PI/180,CLEAR=.085;
// the lowest the barrel may point on this heading (radians, negative = down). It is what the ring's cam would do on the real thing: lift the gun over the cab by itself.
function lowest(h,list){const c=Math.cos(h),s=Math.sin(h),px=P.ring+c*P.gunR,pz=s*P.gunR;let m=DOWN;for(const [x0,x1,z0,z1,top] of list){let a=0,b=40;for(const [p,d,l,u] of [[px,c,x0,x1],[pz,s,z0,z1]]){if(Math.abs(d)<1e-6){if(p<l||p>u)b=-1;continue}const t0=(l-p)/d,t1=(u-p)/d;a=Math.max(a,Math.min(t0,t1));b=Math.min(b,Math.max(t0,t1))}
  if(b<=a)continue;const over=top+CLEAR-P.gunY;m=Math.max(m,over<0?-Math.atan(-over/b):Math.atan(over/Math.max(a,.25)))}return m}
// how far from the middle of the ring a round first comes down to chest height (1 m)
const nearest=(h,l)=>{const p=lowest(h,l);return p<-.0005?P.gunR+(P.gunY+lifted()-1)/Math.tan(-p):1e3};
let REACH=[],blindMesh=null,blindLine=null;
function reachMap(){const l=solids();REACH=Array.from({length:360},(_,d)=>nearest(d*PI/180,l));const R0=16,pos=[],ln=[];
 for(let d=0;d<360;d++){const a=d*PI/180,b=(d+1)*PI/180,r=Math.min(R0,REACH[d]),q=Math.min(R0,REACH[(d+1)%360]);pos.push(P.ring,0,0,P.ring+Math.cos(b)*q,0,Math.sin(b)*q,P.ring+Math.cos(a)*r,0,Math.sin(a)*r);ln.push(P.ring+Math.cos(a)*r,0,Math.sin(a)*r)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));const e=new T.BufferGeometry();e.setAttribute('position',new T.Float32BufferAttribute(ln,3));
 if(!blindMesh){blindMesh=new T.Mesh(g,new T.MeshBasicMaterial({color:0xff3a2e,transparent:true,opacity:.42,side:T.DoubleSide,depthWrite:false,toneMapped:false,fog:false}));blindMesh.position.y=.012;blindLine=new T.LineLoop(e,new T.LineBasicMaterial({color:0xff8a7c,toneMapped:false,fog:false}));blindLine.position.y=.016;scene.add(blindMesh,blindLine)}else{blindMesh.geometry.dispose();blindMesh.geometry=g;blindLine.geometry.dispose();blindLine.geometry=e}}
function readout(){if(!$('#read'))return;const f=d=>REACH[d],ft=P.ring-(-2.535),deg=REACH.filter(r=>r>12).length,m=v=>v<900?`${Math.max(0,v).toFixed(1)} m`:null,k=['','flatbed','box trailer'][state.tow];
 $('#read').innerHTML=[['In front',m(P.ring+f(0)-2.49),'past the bumper'],['Beside',m(f(90)-.88),'from the door'],f(180)>900?['Behind','Blocked',`by the ${k}`]:['Behind',m(f(180)-ft),'past the gate'],['Blind arc',deg+'°',deg?'chest high at 12 m':'clear all around at 12 m']].map(([a,b,c])=>`<div><span>${a}</span><b>${b}</b><small>${c}</small></div>`).join('')}

/* ---------- the two it gets compared with: the game's own models, still, only fetched when asked for ---------- */
const NEXT=[['Nothing'],['First car','pickup/car1.json',-2.75],['Raider technical','pickup/technical.json',-2.5]],guests=[];
// one JSON file per model: nodes, meshes in 16-bit numbers, pictures as data addresses
function readModel(J,done){const bin=atob(J.data),buf=new Uint8Array(bin.length);for(let i=0;i<bin.length;i++)buf[i]=bin.charCodeAt(i);const B=buf.buffer;
 Promise.all(J.images.map(u=>new Promise(r=>{const im=new Image();im.onload=()=>r(im);im.onerror=()=>r(null);im.src=u}))).then(ims=>{
  const mats=J.materials.map(m=>{const o={name:m.n,color:new T.Color().fromArray(m.c),opacity:m.c[3],side:m.d?T.DoubleSide:T.FrontSide};if(m.t!=null&&ims[m.t]){const t=new T.Texture(ims[m.t]);t.wrapS=t.wrapT=T.RepeatWrapping;t.flipY=false;t.encoding=T.sRGBEncoding;t.anisotropy=8;if(m.ts)t.repeat.fromArray(m.ts);if(m.to)t.offset.fromArray(m.to);t.needsUpdate=true;o.map=t}
   if(m.a==='BLEND'){o.transparent=true;o.depthWrite=false}if(m.a==='MASK')o.alphaTest=m.ac;if(m.un)return new T.MeshBasicMaterial(o);o.metalness=m.me;o.roughness=m.ro;if(m.e)o.emissive=new T.Color().fromArray(m.e);return new T.MeshStandardMaterial(o)}),lit=new Map(),
  q=(o,n,k,l,e)=>{const s=new Uint16Array(B,o,n*k),f=new Float32Array(n*k);for(let i=0;i<n;i++)for(let c=0;c<k;c++)f[i*k+c]=l[c]+s[i*k+c]/65535*e[c];return new T.BufferAttribute(f,k)},tint=new T.Color(),
  geo=J.meshes.map(ps=>ps.map(d=>{const g=new T.BufferGeometry();g.setAttribute('position',q(d.p,d.nv,3,d.pl,d.pe));g.setAttribute('normal',new T.BufferAttribute(new Int8Array(B,d.n,d.nv*3),3,true));if(d.u!=null)g.setAttribute('uv',q(d.u,d.nv,2,d.ul,d.ue));g.setIndex(new T.BufferAttribute(new Uint16Array(B,d.i,d.ni),1));let m=mats[d.m];
   if(d.c!=null){const c=new Uint8Array(B,d.c,d.nv*4),f=new Float32Array(d.nv*3),srgb=/^(enemy|crew_flat)/.test(m.name);for(let i=0;i<d.nv;i++){tint.setRGB(c[i*4]/255,c[i*4+1]/255,c[i*4+2]/255);if(srgb)tint.convertSRGBToLinear();tint.toArray(f,i*3)}g.setAttribute('color',new T.BufferAttribute(f,3));if(!lit.has(m)){const v=m.clone();v.vertexColors=true;lit.set(m,v)}m=lit.get(m)}return [g,m]})),
  nodes=J.nodes.map(d=>{const o=new T.Group();o.name=d.n;if(d.t)o.position.fromArray(d.t);if(d.r)o.quaternion.fromArray(d.r);if(d.s)o.scale.fromArray(d.s);if(d.m!=null)for(const [g,m] of geo[d.m]){const h=new T.Mesh(g,m);h.castShadow=h.receiveShadow=!m.transparent;if(m.transparent)h.renderOrder=2;if(/^paintD?$/.test(m.name))m.color.set('#2d6aa3').convertSRGBToLinear();o.add(h)}return o}),root=new T.Group();
  J.nodes.forEach((d,i)=>(d.p!=null?nodes[d.p]:root).add(nodes[i]));done(root)})}
function bring(i){guests.forEach((g,k)=>{if(g&&g.isObject3D)g.visible=k===i});if(!i||guests[i]){reframe();return}guests[i]=true;const say=t=>{const n=$('#nextNote');if(n)n.textContent=t};say('Loading the model…');
 fetch(NEXT[i][1]).then(r=>{if(!r.ok)throw r.status;return r.json()}).then(J=>readModel(J,o=>{o.position.set(0,0,NEXT[i][2]);blob(0,0,5.9,2.4,o);scene.add(o);guests[i]=o;if(window.Finish&&i===1)Finish.guest('muscle',o);o.visible=state.next===i;dress();say('');reframe()})).catch(()=>{guests[i]=null;say('That model did not load. Tap it again to retry.')})}
// the first car wears the same tiers as the pickup, slot by slot; its Roof follows the pickup's Gun ring
let carRk=null;
function dress(){const o=guests[1];if(!o||!o.isObject3D)return;const s=state;if(!carRk)carRk=rocketMount(o.getObjectByName('Body'),RKCAR);carRk.fit(s.rocket,s.warhead);const t=k=>k?'T'+k:'Stock',W={Front:t(s.front),Plate:t(s.plate),Win:t(s.win),Roof:t(s.ring),Hood:t(s.engine+1),Engine:t(s.engine+1),HeadlightGun:t(s.headgun),Gun:t(s.mg+1)},b=[-.06,0,.17][s.stance],r=[.34,.36,.41][s.stance];
 o.traverse(n=>{let m=/^(Front|Plate|Win|Roof|Hood|Engine|HeadlightGun|Gun)_(Stock|T\d)/.exec(n.name);if(m){n.visible=m[2]===W[m[1]];return}if(m=/^Rim(\d)_/.exec(n.name)){n.visible=+m[1]===s.rim;return}if(m=/^Fuel_(Stock|BigTank|Cell)/.exec(n.name)){n.visible=['Stock','BigTank','Cell'][s.tank]===m[1];return}
  if(/^HeadlightGun_[LR]$/.test(n.name))n.visible=s.headgun>0;else if(/^Wheel_[FR][LR]$/.test(n.name)){n.position.y=r;n.scale.setScalar(r/.36)}else if(n.name==='Body')n.position.y=b})}

/* ---------- cameras ---------- */
let view='orbit',touched=false,fovB=30;const cur={th:.72,ph:1.28,d:9},goal={...cur},camT=V(0,.95,0),camG=V(0,.95,0),ptr=new Map();let pinch=0;
const portrait=()=>camera.aspect<1;
function reframe(){let d=portrait()?10.4:camera.aspect<1.25?10.8:camera.aspect<1.5?9.9:9.2;camG.set(-.05,portrait()?1.2:1.0,0);if(state.tow){camG.x=-2.9;d*=1.55}if(state.next){camG.z=-1.3;d*=1.22}if(view==='above'){camG.set(state.tow?-2.6:-1,0,0);d*=state.blind?1.75:1.25}goal.d=d;const w=state.tow?8.5:4.8;Object.assign(sun.shadow.camera,{left:-w,right:w,top:w,bottom:-w,near:1,far:26});sun.shadow.camera.updateProjectionMatrix();sun.target.position.copy(camG);sun.position.copy(camG).add(V(3,9,4))}
const CHASE={at:[-10.5,5.4,0],look:[16,-2.4,0],fov:54,back:5.0};     // CFG.run.cams[0] in the game; 'back' is how much further it pulls away with a trailer on
const across=deg=>2*Math.atan(Math.tan(deg*PI/360)/camera.aspect)*180/PI;
const DRIVER={at:CEYE,look:CLOOK,fov:()=>Math.max(across(58),74)};     // CFG.run.cams, "Driver", with this car's own place for it (scripts/cars/pickup.gd)
function setView(v){view=v;touched=true;low=false;if(v==='orbit'){goal.th=.72;goal.ph=1.28}if(v==='side'){goal.th=PI/2;goal.ph=1.47}if(v==='above'){goal.th=PI;goal.ph=.02}reframe();
 const me=v==='gunner',him=v==='driver';if(gunner){gunner.H.visible=!me;gunner.U.visible=!me;driver.H.visible=!him;driver.U.visible=!him}apply();cv.style.cursor=me?'crosshair':'grab';lens();document.querySelectorAll('#views button').forEach(b=>{const on=b.dataset.v===v;b.classList.toggle('on',on);b.setAttribute('aria-pressed',on)});hint()}
// the launcher hangs where the usual view cannot see it: go down to it while you choose one, and back up afterwards
let low=false;function lookLow(on){if(view!=='orbit'||on===low)return;low=on;touched=true;if(on){goal.th=.58;goal.ph=1.50;camG.set(1.45,.62,state.next?-1.2:0);goal.d=(portrait()?7:5.4)*(state.next?1.5:1)}else{goal.th=.72;goal.ph=1.28;reframe()}}
// go and look at a part that was just hit, or back to the usual view
const lookTo=p=>{if(!p)return;if(view!=='orbit')setView('orbit');low=false;touched=true;if(p==='home'){goal.th=.72;goal.ph=1.28;reframe()}else{goal.th=p[0];goal.ph=p[1]}};
function lens(){camera.fov=view==='gunner'?Math.min(95,across(portrait()?72:88)):view==='driver'?DRIVER.fov():view==='chase'?across(portrait()?CHASE.fov:84):view==='orbit'||view==='side'||view==='above'?fovB:fovB;camera.updateProjectionMatrix()}
function hint(){$('#hint').textContent=view==='gunner'?'Drag to turn the ring. It goes all the way around.':view==='chase'?'The game’s chase camera, at its real height and distance.':view==='driver'?'The game’s driver camera.':''}
cv.addEventListener('pointerdown',e=>{cv.setPointerCapture(e.pointerId);ptr.set(e.pointerId,{x:e.clientX,y:e.clientY})});
cv.addEventListener('pointermove',e=>{const p=ptr.get(e.pointerId);if(!p)return;const dx=e.clientX-p.x,dy=e.clientY-p.y;p.x=e.clientX;p.y=e.clientY;
 if(ptr.size===2){const [a,b]=[...ptr.values()],dd=Math.hypot(a.x-b.x,a.y-b.y);if(pinch)goal.d=clamp(goal.d*pinch/dd,2.2,34);pinch=dd;return}
 if(view==='gunner'){state.sweep=false;state.head=(state.head+dx*.25+360)%360;state.elev=clamp(state.elev-dy*.15,-30,45);sync()}else if(view!=='chase'&&view!=='driver'){goal.th+=dx*.007;goal.ph=clamp(goal.ph-dy*.005,.02,1.53);if(view==='side'){view='orbit';setTimeout(()=>document.querySelectorAll('#views button').forEach(b=>b.classList.toggle('on',b.dataset.v==='orbit')))}}});
const lift=e=>{ptr.delete(e.pointerId);if(ptr.size<2)pinch=0;save()};cv.addEventListener('pointerup',lift);cv.addEventListener('pointercancel',lift);
cv.addEventListener('wheel',e=>{e.preventDefault();goal.d=clamp(goal.d*(1+e.deltaY*.001),2.2,34)},{passive:false});
$('#views').addEventListener('click',e=>{const b=e.target.closest('button');if(b)setView(b.dataset.v)});
const sizeRO=new ResizeObserver(()=>{const w=stage.clientWidth,h=stage.clientHeight;if(!w||!h)return;renderer.setSize(w,h,false);camera.aspect=w/h;fovB=w/h<1?40:30;lens();const d=goal.d;reframe();if(!touched)cur.d=goal.d;else if(!state.tow&&!state.next&&view!=='above')goal.d=d});sizeRO.observe(stage);

/* ---------- controls ---------- */
const GUNS=MGN.map(n=>n.split(' · ')),chips=(k,l,c)=>`<div class="chips" role="group">${l.map((n,i)=>`<button class="chip${i===c?' on':''}" data-k="${k}" data-i="${i}" aria-pressed="${i===c}">${n}</button>`).join('')}</div>`;
const slider=(id,l,a,b)=>`<div class="sl"><div class="slh"><label for="${id}">${l}</label><b id="${id}V"></b></div><input type="range" id="${id}" min="${a}" max="${b}" step="1"></div>`;
const SEATS=[['Empty','Nothing up front. The seat pays nothing.'],['Crate','One crate, belted to the seat. It rides where the gunner sits in the first car.'],['Passenger','Hands tied, sack over the head, same as in the first car’s back seat.']],TOWS=[['Nothing','The gun reaches all the way around.'],['Flatbed','Lower than the gun, but a full load hides whatever is close behind it.'],['Box trailer','Taller than the gun. It shuts off part of what is behind.']];
const TABS=[['up','Upgrades'],['stats','Stats'],['gun','Gunner'],['load','Cargo'],['dmg','Damage'],['look','Paint']],T5=['Stock','T1','T2','T3','T4'],T4=T5.slice(1);
const SLOTS=[['ring','Gun ring',T5,'Everything around the gunner. It takes the place of the first car’s roof armor.'],['mg','Machine gun',T4],['front','Front end',T5],['plate','Body plating',T5],['win','Window guards',T5],['headgun','Headlight guns',['None',...T4]],['rocket','Rockets',['None',...T4],'Bolted under the nose, the same as on the first car. They fire straight ahead.'],['warhead','Warhead',PARTN.warhead,'It changes the tip of the rocket.'],['engine','Engine',T4],['tank','Gas tank',['Stock','Bigger tank','Fuel cell']],['rim','Wheels',RIMS]];
const plain=(k,i)=>PARTN[k][i].replace(/^T\d · /,''),whole=()=>BUILDS.findIndex((_,v)=>Object.entries(build(v)).every(([k,x])=>state[k]===x));
const builds=()=>`<div class="chips" role="group">${BUILDS.map((n,i)=>`<button class="chip${whole()===i?' on':''}" data-b="${i}" aria-pressed="${whole()===i}">${n}</button>`).join('')}</div>`;
// one line of the comparison: both numbers, and a bar for each on the same scale
const stat=([n,a,b,max,f])=>`<div role="row"><span role="rowheader">${n}</span><b role="cell">${f(a)}</b><i role="cell">${f(b)}</i><em aria-hidden="true"><u style="width:${a/max*100}%"></u><s style="width:${b/max*100}%"></s></em></div>`;
const versus=(h,rows)=>`<div class="grp vs" role="table" aria-label="${h}"><div role="row" class="hd"><h3 role="columnheader">${h}</h3><b role="columnheader">Pickup</b><i role="columnheader">First car</i></div>${rows}</div>`;
const PANES={dmg:damagePane,
 stats:s=>{if(!GAME)return `<div class="grp"><p role="status">${GAME===null?'Loading the first car’s numbers…':'The first car’s numbers did not load. Reload the page to try again.'}</p></div>`;const r=RACE(s);return `<div class="grp"><h3>Both with the same upgrades</h3>${builds()}</div>
${versus('Pickup does better',r.better.map(stat).join(''))}${versus('Pickup does worse',r.worse.map(stat).join(''))}${versus('Size',SIZES.map(([n,a,b])=>`<div role="row"><span role="rowheader">${n}</span><b role="cell">${a}</b><i role="cell">${b}</i></div>`).join(''))}
<div class="grp"><h3>Same on both</h3><p>Damage per round, sights, steering, towing and what every upgrade costs.</p></div>
<div class="grp"><h3>Getting it</h3><p>$15,000 for now. You start with the first car. Once three quarters of its upgrades are in, this one and the convertible are both for sale at any depot. Buy one, both or neither, and drive the one you like. It comes stock and gets its own upgrades.</p></div>`},
 up:s=>`<div class="grp"><h3>Full builds</h3><p>Sets every upgrade to one tier. Same four tiers as the first car.</p>${builds()}</div>
<div class="grp"><h3>Park it next to</h3><p>The first car wears the same tiers as the pickup, so you can compare them.</p>${chips('next',NEXT.map(x=>x[0]),s.next)}<p id="nextNote" role="status"></p></div>
${SLOTS.filter(([k])=>k!=='warhead'||s.rocket).map(([k,n,l,w])=>`<div class="grp"><h3>${n}</h3>${w?`<p>${w}</p>`:''}<p class="nm">${plain(k,s[k])}</p>${chips(k,l,s[k])}</div>`).join('')}
<div class="grp"><h3>Stance</h3>${chips('stance',STANCES.map(x=>x[0]),s.stance)}</div>`,
 gun:s=>`<div class="grp"><h3>Aim</h3><p>The floor, seat, gunner, gun and shield turn as one piece. Over the cab the gun lifts itself clear of the roof.</p>${slider('head','Facing',0,359)}${slider('elev','Up and down',-30,45)}
<div class="chips"><button class="chip${s.sweep?' on':''}" data-t="sweep" aria-pressed="${s.sweep}">Turn by itself</button><button class="chip${s.blind?' on':''}" data-t="blind" aria-pressed="${s.blind}">Show what it can’t hit</button></div></div>
<div class="grp"><h3>How close it can hit</h3><p>Chest-high targets.</p><div id="read" aria-live="polite"></div></div>`,
 load:s=>`<div class="grp"><h3>Front seat</h3><p>${SEATS[s.seat][1]}</p>${chips('seat',SEATS.map(x=>x[0]),s.seat)}</div>
<div class="grp"><h3>Towing</h3><p>${TOWS[s.tow][1]}</p>${chips('tow',TOWS.map(x=>x[0]),s.tow)}</div>
<div class="grp"><h3>Switching at a depot</h3><p>The trailer stays hitched. The front seat takes the trunk or back-seat load that pays the most per mile left. If a load won’t fit, the game warns you first: keep the car you’re in, or switch and come back for that load later.</p><img src="assets/cars/load-wont-fit.jpg" loading="lazy" alt="Two screens of the game. Left, you change from the muscle car to the convertible with a prisoner on board: his place is crossed out. His ticket to Oklahoma City pays $1,785. He waits in Albuquerque, is due on day 64, and is gone after day 68, which costs $180. Two buttons: keep the muscle car with him, or switch and leave him there. Right, back in the muscle car: the prisoner is the first job for the back seat, marked &quot;waits for you&quot;." style="display:block;width:100%;height:auto;aspect-ratio:1100/1183;border-radius:12px;border:1px solid var(--line)"></div>`,
 look:s=>`<div class="grp"><h3>Paint</h3><div class="sw">${PAINTS.map(([n,c],i)=>`<button class="${i===s.paint?'on':''}" data-k="paint" data-i="${i}" aria-pressed="${i===s.paint}"><span style="background:${c}"></span>${n}</button>`).join('')}</div></div>
${window.Finish?Finish.pane():''}<div class="grp"><h3>Lower half</h3>${chips('low',LOWER.map(x=>x[0]),s.low)}</div><div class="grp"><h3>Side stripes</h3><div class="chips"><button class="chip${s.stripes?' on':''}" data-t="stripes" aria-pressed="${s.stripes}">${s.stripes?'On':'Off'}</button></div></div>`};
function pane(){const s=state;if(!PANES[s.tab])s.tab='up';$('#tabs').innerHTML=TABS.map(([k,n])=>`<button data-tab="${k}" class="${k===s.tab?'on':''}" aria-pressed="${k===s.tab}">${n}</button>`).join('');$('#pane').innerHTML=PANES[s.tab](s)+'<button class="big ghost" id="note">Note for Claude</button>';sync();readout()}
const SIZES=[['Length','5.03 m','5.75 m'],['Width','1.86 m','2.12 m'],['Roof height','1.82 m','1.44 m'],['Gun height','2.08 m','1.11 m']];
function sync(){const h=$('#head');if(!h)return;h.value=Math.round(state.head)%360;$('#elev').value=Math.round(state.elev);const n=['front','front right','right','back right','back','back left','left','front left'][Math.round(state.head/45)%8];$('#headV').textContent=`${Math.round(state.head)%360}° ${n}`;const lo=Math.round(lowest(state.head*PI/180,solids())*180/PI),e=Math.max(lo,Math.round(state.elev));$('#elevV').textContent=`${e>0?'+':''}${e}°${state.elev<lo-1?' (held up)':''}`;const b=document.querySelector('[data-t=sweep]');if(b&&b.classList.contains('on')!==state.sweep){b.classList.toggle('on',state.sweep);b.setAttribute('aria-pressed',state.sweep)}}
function apply(){fit(state);noseShow();dress();$('#bRocket').hidden=!state.rocket;const c=PAINTS[state.paint][1],l=LOWER[state.low][1]||c;for(const [m,k] of [[M.paint,c],[M.paintD,c],[M.paint2,l]])m.color.set(k).convertSRGBToLinear();stripes.forEach(m=>m.visible=state.stripes);mgShow();
 frontCrate.visible=state.seat===1;if(rider){const v=state.seat===2;rider.P.visible=rider.A.visible=v}[1,2].forEach(i=>tow[i].visible=state.tow===i);buildWheels();trailer.rotation.z=Math.atan2(body.position.y,4.6);trailer.position.y=body.position.y*.9;
 const b=state.blind;reachMap();blindMesh.visible=blindLine.visible=b;applyDamage();if(window.Finish)Finish.wear(state.wear);cabShow(view==='driver',state);save()}
const described=()=>{const s=state,w=whole();return `[Pickup] ${w>=0?BUILDS[w]+' build':SLOTS.filter(([k])=>s[k]).map(([k,n,l])=>`${n.toLowerCase()} ${l[s[k]]}`).join(', ')||'stock'}, facing ${Math.round(s.head)}°, front seat ${SEATS[s.seat][0].toLowerCase()}, towing ${TOWS[s.tow][0].toLowerCase()}, ${PAINTS[s.paint][0]} over ${LOWER[s.low][0].toLowerCase()}${damageSaid()}: `};
$('#panel').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;const P0=$('#panel'),y=P0.scrollTop,d=b.dataset;if(b.id==='note'){if(parent!==window)parent.postMessage({rrz:'note',kind:'Change',text:described()},'*');return}
 let id;if(d.z||d.g||d.x){const r=damageTap(d);if(!r)return;apply();lookTo(r.look);pane();P0.scrollTop=y;const f=document.querySelector(r.id);if(f)f.focus({preventScroll:true});return}if(d.tab){state.tab=d.tab;pane();save();P0.scrollTop=0;const f=$(`[data-tab=${d.tab}]`);if(f)f.focus({preventScroll:true});return}
 if(d.b){Object.assign(state,build(+d.b));id=`[data-b="${d.b}"]`}else if(d.t){state[d.t]=!state[d.t];id=`[data-t=${d.t}]`;if(d.t==='hoodOpen'&&state.hoodOpen)lookTo([.56,1.02])}else if(d.k){state[d.k]=+d.i;if(!state.rocket)state.warhead=0;id=`[data-k=${d.k}][data-i="${d.i}"]`}else return;
 apply();lookLow(state.rocket>0&&(d.k==='rocket'||d.k==='warhead'));if(d.k==='tow'||d.t==='blind')reframe();pane();if(d.k==='next')bring(state.next);P0.scrollTop=y;const f=document.querySelector(id);if(f)f.focus({preventScroll:true})});
$('#panel').addEventListener('input',e=>{if(e.target.id==='head'){state.head=+e.target.value;state.sweep=false}if(e.target.id==='elev')state.elev=+e.target.value;sync();save()});
let noseT=0,noseShot=0,noseSide=0,burst=0,shotT=0,flashT=0,kickB=0;$('#bFire').addEventListener('click',()=>{burst=9;if(state.headgun)noseT=1.5});let rkWait=0;$('#bRocket').addEventListener('click',()=>{if(rkWait>0||!state.rocket)return;rkWait=.8;rocketFire(rockets,state.rocket,state.warhead)});$('#bReset').addEventListener('click',()=>{state=Object.assign(state,DEF);guests.forEach(g=>g&&g.isObject3D&&(g.visible=false));apply();pane();setView('orbit')});

/* ---------- every frame ---------- */
let aimP=0,clock=0,last=0;const quiet=matchMedia('(prefers-reduced-motion:reduce)');
function step(dt){clock+=dt;if(state.sweep&&!quiet.matches){state.head=(state.head+dt*16)%360;if((step.n=(step.n||0)+1)%6===0)sync()}
 const h=state.head*PI/180;turret.rotation.y=-h;const want=Math.max(lowest(h,solids()),state.elev*PI/180);aimP=lerp(aimP,want,1-Math.exp(-14*dt));pitch.rotation.z=Math.max(aimP,lowest(h,solids()));
 shotT-=dt;flashT-=dt;kickB*=Math.exp(-16*dt);if(burst>0&&shotT<=0){burst--;shotT=.085;flashT=.045;kickB=.030;flash.rotation.x=R()*6;tracerAt(pitch,MGTIP[state.mg]+.2,0,55,1.3)}pitch.position.x=-kickB;flash.visible=flashT>0;plight.intensity=flashT>0?2.2:0;
 noseT-=dt;noseShot-=dt;noseK=clamp(noseK+(noseT>0?dt:-dt)/.32,0,1);let ns=0;for(const t in NG)NG[t].f.visible=false;if(noseT>0&&noseK>.98){const o=NG[noseSide?'L':'R'];if(noseShot<=0){noseShot=.10;noseSide^=1;tracerAt(o.s,NGTIP[state.headgun]-NGX+.12,0,55,1.1)}if(noseShot>.055){o.f.visible=true;ns=.02}}nosePose(noseK,ns);
 rkWait-=dt;rockets.step(dt);rocketStep(dt);
 for(const o of trc)if(o.life>0){o.life-=dt;o.m.position.addScaledVector(o.v,dt);o.m.material.opacity=Math.max(0,o.life/o.L);if(o.life<=0)o.m.visible=false}
 damageStep(dt);pose(clock)}
const _e=V(0,0,0),_l=V(0,0,0);
function aimCam(dt){const k=dt?1-Math.exp(-7*dt):1;cur.th=lerp(cur.th,goal.th,k);cur.ph=lerp(cur.ph,goal.ph,k);cur.d=lerp(cur.d,goal.d,k);camT.lerp(camG,k);
 if(view==='gunner'){const h=state.head*PI/180,p=pitch.rotation.z;_e.set(GX-.06,P.gunY+.33,0).applyMatrix4(turret.matrixWorld);camera.position.copy(_e);_l.set(Math.cos(h)*Math.cos(p),Math.sin(p)-.16,Math.sin(h)*Math.cos(p)).add(_e);camera.up.set(0,1,0);camera.lookAt(_l);return}
 if(view==='driver'){const a=DRIVER.look*PI/180;camera.up.set(0,1,0);camera.position.set(...DRIVER.at).add(body.position);camera.lookAt(camera.position.x+Math.cos(a),camera.position.y+Math.sin(a),camera.position.z);return}
 if(view==='chase'){const b=state.tow?CHASE.back:0;camera.up.set(0,1,0);camera.position.set(CHASE.at[0]-b,CHASE.at[1]+b*.42,0);camera.lookAt(...CHASE.look);return}
 const s=Math.sin(cur.ph);if(view==='above')camera.up.set(1,0,0);else camera.up.set(0,1,0);camera.position.set(camT.x+Math.cos(cur.th)*s*cur.d,camT.y+Math.cos(cur.ph)*cur.d,camT.z+Math.sin(cur.th)*s*cur.d);if(camera.position.y<.12)camera.position.y=.12;camera.lookAt(camT)}
function frame(t){requestAnimationFrame(frame);if(!stage.clientWidth||window.__still)return;const dt=Math.min(.05,(t-last)/1000||.016);last=t;step(dt);aimCam(dt);renderer.render(scene,camera)}
crewLoad(J=>{try{setCrew(J);buildCrew();apply();if(window.Finish)Finish.dress('pickup',[M.paint,M.paintD,M.paint2,...STRIPE],M);pane();if(state.next)bring(state.next);reframe();Object.assign(cur,{d:goal.d});camT.copy(camG);$('#load').remove();requestAnimationFrame(frame)}catch(e){console.error(e);$('#load').textContent='This device could not start the 3D view.'}});
fetch('data/parts.json').then(r=>{if(!r.ok)throw r.status;return r.json()}).then(J=>{GAME=J}).catch(()=>{GAME=false}).then(()=>{if(state.tab==='stats'&&$('#pane').firstChild)pane()});
window.__pickup={state,build,fit,parts,guests,step,aimCam,setView,apply,pane,bring,get REACH(){return REACH},lowest,solids,renderer,scene,camera,car,body,goal,cur,camT,camG,turret,draw(){car.updateMatrixWorld(true);aimCam(0);renderer.render(scene,camera)},set(o){Object.assign(state,o);apply();pane();reframe();if('next' in o)bring(state.next);step(.5);step(.5);Object.assign(cur,goal);camT.copy(camG)}};
