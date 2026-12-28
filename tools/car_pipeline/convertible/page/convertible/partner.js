// His partner: on his feet where the passenger seat was, a rifle in his hands. The shapes come from crew.json, everything he does is in here.
// Headings: 0 = front, 90 = passenger side, 180 = rear, 270 = driver's side. In his own space the soles are at y 0, x is ahead of him, z to his right.
// The page (app.js) calls think(), move() and pose() every frame, in that order.
const D2R=PI/180,around=(a,b)=>((b-a)%360+540)%360-180;
// brings o[k] to a value the way something with weight moves: it speeds up and slows down. t = about how long it takes, max = its top speed
function glide(o,k,to,t,dt,max){const w=2/t,x=w*dt,e=1/(1+x+.48*x*x+.235*x*x*x),m=(max||1e9)*t,c=clamp(o[k]-to,-m,m),v=o[k+'_']||0,q=(v+w*c)*dt;o[k+'_']=(v-w*q)*e;return o[k]=o[k]-c+(c+q)*e}

/* ---------- 1. the two of them, full size. No roof to duck under, so nobody is squashed ---------- */
// The hips turn the upper body, the arms reach for whatever they hold (the kit's reach()).
let driver,partner;const LEAN=.31;
function figure(at,name){const bk=CREWD&&CREWD.people[name],P0=new T.Group();P0.name=name;at.add(P0);if(!bk)throw new Error('The two people did not load.');
 const U=new T.Group(),I=new T.Group(),H=new T.Group(),A=new T.Group(),rig=bk.P_Rig?rigMesh(bk.P_Rig,P0):null;(rig||crewMesh(bk.P,P0)).name=name+'_Legs';
 U.rotation.order='ZXY';I.position.set(0,-.95,0);P0.add(U);U.add(I);crewMesh(bk.U,I).name=name+'_Upper';H.position.set(.007,1.545,0);I.add(H);crewMesh(bk.H,H).name=name+'_Head';A.name=name+'_Arms';body.add(A);
 const arms=[-1,1].map(s=>{const t='Arm'+(s<0?'L':'R');return {s,sh:V(0,1.445,s*.185),up:crewMesh(bk[t+'_Up'],A),lo:crewMesh(bk[t+'_Lo'],A),hand:crewHand(bk,t,A,name),pn:V(1,0,0),on:true,tgt:V(0,0,0),pole:V(0,-1,0),wrist:V(0,0,0),el:V(0,0,0),tip:V(0,0,0),hd:V(1,0,0),hdw:V(1,0,0)}});return {P:P0,U,I,H,A,arms,rig}}
// legs with seven bones in them: pelvis, then thigh, shin and foot, left and right. The mesh is stored standing straight; every bone says how its part has moved since
function rigMesh(d,p){const m=crewMesh(d,p),b=CREWD.buf,n=d.nv,g=m.geometry,used=new Set(d.groups.map(q=>q[2]));p.remove(m);
 g.setAttribute('skinIndex',new T.BufferAttribute(new Uint16Array(new Uint8Array(b,d.si,n*4)),4));g.setAttribute('skinWeight',new T.BufferAttribute(new Uint8Array(b.slice(d.sw,d.sw+n*4)),4,true));
 const r=add(new T.SkinnedMesh(g,CREWM.map((k,i)=>{if(!used.has(i))return k;const c=k.clone();c.skinning=true;return c})),p),B=d.bones.map(k=>{const o=new T.Bone();o.name='Leg_'+k;o.matrixAutoUpdate=false;r.add(o);return o});
 r.frustumCulled=false;r.bind(new T.Skeleton(B,B.map(()=>new T.Matrix4())),new T.Matrix4());return r}

/* ---------- 2. his legs: the hips go where the pose says, the feet stay on the plate, the knees follow ---------- */
const PEL=V(0,.93,0),LEG=[-1,1].map(s=>({hip:V(0,.93,s*.092),knee:V(.012,.51,s*.098),ank:V(-.02,.085,s*.1)}));                       // how they were built
const FEET=[{at:V(.070,.085,-.122),toe:.12,knee:V(1,0,-.08)},{at:V(-.158,.085,.110),toe:-.66,knee:V(.82,0,.57)}];                       // where they stand, and which way toes and knees point
const l_f=V(0,0,0),l_y=V(0,0,0),l_z=V(0,0,0),l_t=V(0,0,0),l_h=V(0,0,0),l_k=V(0,0,0),l_e=V(0,0,0),l_n=V(0,0,0),l_p=V(0,0,0),l_o=V(0,0,0),l_a=V(0,0,0),l_m=new T.Matrix4(),l_q=new T.Quaternion(),l_r=new T.Quaternion(),l_u=new T.Euler(),ONE=V(1,1,1);
const frameQ=(up,front,out)=>{l_y.copy(up).normalize();l_f.copy(front).addScaledVector(l_y,-l_y.dot(front)).normalize();l_z.crossVectors(l_f,l_y);return out.setFromRotationMatrix(l_m.makeBasis(l_f,l_y,l_z))};
for(const l of LEG){const x=V(1,0,0),a=l.hip.clone().sub(l.knee),b=l.knee.clone().sub(l.ank);l.l1=a.length();l.l2=b.length();l.qt=frameQ(a,x,new T.Quaternion()).invert();l.qs=frameQ(b,x,new T.Quaternion()).invert()}
const setBone=(b,q,from,to)=>{l_t.copy(from).applyQuaternion(q).negate().add(to);b.matrix.compose(l_t,q,ONE);b.matrixWorldNeedsUpdate=true};
function setLegs(p,x,y,z,yaw,tilt){const B=p.rig.skeleton.bones;l_r.setFromEuler(l_u.set(0,yaw,-tilt,'YZX'));l_o.set(x,y,z);setBone(B[0],l_r,PEL,l_o);
 for(let i=0;i<2;i++){const l=LEG[i],F=FEET[i];l_h.copy(l.hip).sub(PEL).applyQuaternion(l_r).add(l_o);l_e.copy(F.at);l_n.subVectors(l_e,l_h);let L=l_n.length();const m=l.l1+l.l2-1e-3;l_n.multiplyScalar(1/L);if(L>m){L=m;l_e.copy(l_h).addScaledVector(l_n,L)}
  const a=(l.l1*l.l1-l.l2*l.l2+L*L)/(2*L);l_p.copy(F.knee).addScaledVector(l_n,-l_n.dot(F.knee)).normalize();l_k.copy(l_h).addScaledVector(l_n,a).addScaledVector(l_p,Math.sqrt(Math.max(0,l.l1*l.l1-a*a)));
  setBone(B[1+i*3],frameQ(l_a.subVectors(l_h,l_k),l_p,l_q).multiply(l.qt),l.hip,l_h);setBone(B[2+i*3],frameQ(l_a.subVectors(l_k,l_e),l_p,l_q).multiply(l.qs),l.knee,l_k);setBone(B[3+i*3],l_q.setFromEuler(l_u.set(0,F.toe,0,'YZX')),l.ank,l_e)}}

/* ---------- 3. three ways to stand, and everything between them ---------- */
// x y z: his hips. py pt: how the pelvis is turned and tipped. yaw roll lean: how his chest is turned off his line of fire, and leans into it. nod tilt: his head. bx by bz: where the butt sits off his shoulder joint. bt: the slope of his belt
const STANCE={up:{x:0,y:.900,z:0,py:-.524,pt:.052,yaw:-.70,roll:.07,lean:.15,nod:.20,tilt:.38,bx:.060,by:.040,bz:-.052,bt:0},
 low:{x:-.105,y:.715,z:0,py:-.593,pt:.244,yaw:-.72,roll:.09,lean:.47,nod:.00,tilt:.38,bx:.058,by:.052,bz:-.052,bt:.10},
 duck:{x:-.160,y:.595,z:0,py:-.480,pt:.40,yaw:-.62,roll:.06,lean:.80,nod:.00,tilt:.38,bx:.058,by:.052,bz:-.052,bt:.24}},S={...STANCE.up};
function stance(h,d){const {up,low,duck}=STANCE;for(const k in S)S[k]=lerp(lerp(low[k],up[k],h),duck[k],d)}
// what he is doing right now, each from 0 to 1: h up, d ducked, c rifle at rest (muzzle up), g left hand on the windshield frame. look, nod: where he looks when he is not aiming, degrees. pull: how hard a turn throws him, -1 to 1
const me={h:0,d:0,c:1,g:0,look:0,nod:0,pull:0,turn:20,hunch:0};let aimH=20,pitchNow=0;
// RF = the rifle he holds right now. Each has its own magazine, a fresh one for his hand and one to drop
let RF=RIFLES[0],MUZ=[],MUZS=[],gd=[1,0],lh=null,lp=null;const rifle=named(new T.Group(),'Rifle');flash.scale.set(.72,.72,.72);rifle.add(flash,plight);
RIFLES.forEach(r=>{rifle.add(r.g);r.at=r.mag.position.clone();r.spare=r.mag.clone(true);r.spare.name='Magazine_Fresh';r.spare.visible=false;r.g.add(r.spare);r.drop=r.mag.clone(true);r.drop.visible=false;scene.add(r.drop)});
// put another rifle in his hands: which one shows, how his hands lie on it, where it fires from, how many rounds it holds
function takeRifle(i){const n=RIFLES[i];MUZ=MUZS[i]||MUZ;if(RF===n&&lh)return;RF=n;RIFLES.forEach(r=>{r.g.visible=r===n;r.spare.visible=r.drop.visible=false;r.mag.visible=true;r.mag.position.copy(r.at);r.mag.rotation.set(0,0,0)});const u=v=>{const d=Math.hypot(...v);return v.map(k=>k/d)};gd=u(n.gripDir);lh=n.gh?u(n.gh):LH;lp=n.gp?u(n.gp):LP;
 flash.position.x=n.muzzle+.10;plight.position.set(n.muzzle+.10,0,0);rounds=n.rounds;burst=0;rl.on=false;job.ready=false;job.swap='';dropT=0}
const mk=()=>({rx:0,ry:0,rz:0,p:V(0,0,0),q:new T.Quaternion(),h:new T.Quaternion()}),AIM=mk(),REST=mk(),LOAD=mk(),_j=V(0,0,0),_q=V(0,0,0),_eu=new T.Euler(),_xq=new T.Quaternion(),X1=V(1,0,0),Z1=V(0,0,1);
const shoulder=o=>_j.copy(partner.arms[1].sh).sub(_q.set(0,.95,0)).applyEuler(_eu.set(o.rx,o.ry,o.rz,'ZXY')).add(_q.set(S.x-.012,S.y+.020,S.z));
// shooting: butt at the shoulder, cheek on the stock. el = how far the barrel points up. The whole upper body goes with it: he leans in to shoot down, straightens up to shoot high
function aimPose(el,kick,b,o){o.rx=S.roll;o.ry=S.yaw;o.rz=-(S.lean-.42*el)+(b||0)+kick*.9;shoulder(o);const c=Math.cos(el),s=Math.sin(el),[ux,uy]=RF.butt;
 o.p.set(_j.x+S.bx*c-S.by*s-(ux*c-uy*s)-kick*c,_j.y+S.bx*s+S.by*c-(ux*s+uy*c)-kick*s,_j.z+S.bz);o.q.setFromAxisAngle(Z1,el);o.h.setFromEuler(_eu.set(S.tilt,0,el*.82-S.nod,'ZXY'))}
// resting: the rifle upright in his right hand, muzzle ahead of him and out past his shoulder, chest ahead, eyes wherever he looks. With both hands on it, or ducked, he holds it closer to his chest
const UPQ=frameQ(V(-.86,.50,.05),V(.50,.86,.10),new T.Quaternion());
function restPose(b,o){const l=clamp(me.look,-95,95)*D2R;o.rx=-.03;o.ry=-.10-l*.26*(1-Math.abs(me.pull));o.rz=-lerp(lerp(.40,.07,me.h),.80,me.d)+(b||0);shoulder(o);o.q.copy(UPQ);
 o.p.set(RF.grip[0],RF.grip[1],0).applyQuaternion(UPQ).negate().add(_j).add(_q.set(lerp(.110,.180,me.g)-.02*me.d+RF.rest[0],lerp(-.235,-.335,me.g)+.150*me.d+RF.rest[1],lerp(.005,.070,me.g)+RF.rest[2]));o.h.setFromEuler(_eu.set(0,-l,me.nod*D2R,'YZX'))}

// changing the magazine: the rifle tucked under his right arm, muzzle up over everything, turned so the magazine faces his left hand, eyes on it
const LOADQ=new T.Quaternion().setFromAxisAngle(Z1,.74).multiply(new T.Quaternion().setFromAxisAngle(X1,-.46)),TUCK=[.015,-.185,.045];
function loadPose(b,o){o.rx=.04;o.ry=-.54;o.rz=-lerp(lerp(.42,.20,me.h),.80,me.d)+(b||0);shoulder(o);o.q.copy(LOADQ);o.p.set(RF.butt[0],RF.butt[1],0).applyQuaternion(LOADQ).negate().add(_j).add(_q.set(TUCK[0]+RF.tuck[0],TUCK[1]+RF.tuck[1],TUCK[2]+RF.tuck[2]));o.h.setFromEuler(_eu.set(.10,.10,-.62,'YZX'))}

/* ---------- 4. putting him together ---------- */
const straps=[];
function buildCrew(){
 const seat=named(new T.Group(),'Driver_Place');seat.position.set(...P.seat);body.add(seat);driver=figure(seat,'Crew_Driver');driver.U.position.set(-.012,.020,0);
 const feet=named(new T.Group(),'Partner_Place');feet.position.y=P.plate;turret.add(feet);partner=figure(feet,'Crew_Gunner');feet.add(rifle);
 // his safety belt: webbing round the hips, and two straps down to the rings in the floor plate. The straps are drawn again as he moves
 const g=partner.belt=named(new T.Group(),'Safety_Belt');partner.P.add(g);const at=(a,h)=>V(.004+Math.cos(a)*.146,.055+h,Math.sin(a)*.196),l=[];for(let i=0;i<=40;i++){const a=i/40*2*PI;l.push([at(a,-.026),at(a,.026)])}ribbon(l,M.belt,g).castShadow=true;rbox(.012,.060,.070,M.chrome,at(0,0).x,.055,0,g,0,0,0,.004);
 for(const [a,b] of [[2.45,2.55],[-2.35,-2.45]]){const p=at(a,-.010),n=16,k=new T.BufferGeometry(),ix=[],nr=[];rbox(.010,.034,.046,M.steel,p.x,p.y-.020,p.z,g,0,-a,0,.003);for(let i=0;i<=n;i++){nr.push(Math.cos(b),.1,Math.sin(b),Math.cos(b),.1,Math.sin(b));if(i<n)ix.push(i*2,i*2+1,i*2+2,i*2+1,i*2+3,i*2+2)}
  k.setAttribute('position',new T.BufferAttribute(new Float32Array(nr.length),3));k.setAttribute('normal',new T.Float32BufferAttribute(nr,3));k.setIndex(ix);const m=add(new T.Mesh(k,M.belt),partner.P);m.frustumCulled=false;m.name='Safety_Strap';straps.push({k,p,q:V(Math.cos(b)*.235,.022,Math.sin(b)*.235),side:V(-Math.sin(b)*.019,0,Math.cos(b)*.019),out:Math.sign(b)*.018,n})}}
function setBelt(){const g=partner.belt;g.position.set(S.x,S.y,S.z);g.rotation.set(0,S.yaw*.75,-S.bt,'YZX');g.updateMatrix();
 for(const {k,p,q,side,out,n} of straps){const a=k.attributes.position;l_a.copy(p).applyMatrix4(g.matrix);l_t.copy(l_a).lerp(q,.5).add(l_e.set(-.030,-.020,out));for(let i=0;i<=n;i++){const t=i/n,u=1-t;l_p.set(0,0,0).addScaledVector(l_a,u*u).addScaledVector(l_t,2*u*t).addScaledVector(q,t*t);a.setXYZ(i*2,l_p.x+side.x,l_p.y,l_p.z+side.z);a.setXYZ(i*2+1,l_p.x-side.x,l_p.y,l_p.z-side.z)}a.needsUpdate=true}}
function hold(p,i,n,x,y,z,dx,dy,dz,palm,on,px,py,pz,pn){const a=p.arms[i];a.tgt.set(x,y,z).applyMatrix4(n.matrixWorld).applyMatrix4(_bi);a.hd.set(dx,dy,dz).transformDirection(n.matrixWorld).transformDirection(_bi);
 if(palm)a.pn.set(palm[0],palm[1],palm[2]).transformDirection(n.matrixWorld).transformDirection(_bi);else palmDef(a.hd,a.pn);a.on=on;_q.set(px,py,pz);if(pn)_q.transformDirection(pn.matrixWorld).transformDirection(_bi);a.pole.copy(_q);reach(p,a)}
const grab=.0547,LH=[.10,Math.sin(.42),Math.cos(.42)],LP=[0,Math.cos(.42),-Math.sin(.42)],MH=[-.15,.10,.983],MP=[-.985,0,-.15],FRAME={at:[-.058,1.304,.235],h:[.86,-.50,.06],p:[-.50,-.86,0]};      // how each hand lies on what it holds. FRAME: the top bar of the windshield, in front of him
const spotA={p:V(0,0,0),h:V(0,0,0),n:V(0,0,0)},spotB={p:V(0,0,0),h:V(0,0,0),n:V(0,0,0)},spot=(o,n,x,y,z,h,p)=>{o.p.set(x-h[0]*.060,y-h[1]*.060,z-h[2]*.060).applyMatrix4(n.matrixWorld).applyMatrix4(_bi);o.h.set(...h).transformDirection(n.matrixWorld).transformDirection(_bi);o.n.set(...p).transformDirection(n.matrixWorld).transformDirection(_bi)};
// the left hand on its way from one thing to another. bow: how far it swings out in front of him on the way
function between(k,lift,on,px,py,pz,bow){const a=partner.arms[0];k=clamp(k,0,1);a.tgt.lerpVectors(spotA.p,spotB.p,k);if(k>0&&k<1){const s=bow?bowK(k):Math.sin(k*PI);a.tgt.y+=lift*s;if(bow){a.tgt.x+=bow*s*Math.cos(aimH*D2R);a.tgt.z+=bow*s*Math.sin(aimH*D2R)}}a.hd.lerpVectors(spotA.h,spotB.h,k).normalize();a.pn.lerpVectors(spotA.n,spotB.n,k).normalize();a.on=on;a.pole.copy(_q.set(px,py,pz).transformDirection(turret.matrixWorld).transformDirection(_bi));reach(partner,a)}
let clockP=0;
function pose(t){if(!driver)return;clockP=t;const d=driver,p=partner,B=(f,r)=>Math.sin((t+f)*PI*2/r),pull=me.pull*lerp(.4,1,me.g),tip=rl.on?smooth(0,.12,rl.t)*(1-smooth(.80,.96,rl.t)):0,b=B(1.3,3.9)*.006;
 // the driver: breathes, checks round him, leans against a turn, and ducks when somebody fires over his head
 d.U.rotation.set(-pull*.10,0,LEAN+B(0,4.2)*.006-me.hunch*.13);d.H.rotation.set(pull*.05,.10*Math.sin(t*.37)+.16*Math.sin(t*.83)*Math.max(0,Math.sin(t*.21)),-LEAN+.02-me.hunch*.26);
 // his partner. S = how he stands right now. With the hand on the frame he sways, and in a turn his hips swing out while the chest stays
 stance(clamp(me.h,0,1),clamp(me.d,0,1));S.z=-pull*.045+B(.4,5.3)*.006*me.c;S.y+=B(1.3,3.9)*.003;setLegs(p,S.x,S.y,S.z,S.py+me.c*.24,S.pt);setBelt();
 aimPose(pitchNow,kickB,b,AIM);restPose(b+B(0,2.7)*.004,REST);const w=ease(clamp(me.c,0,1)),far=x=>x*x,soon=x=>1-(1-x)*(1-x);                 // the rifle tips up first and comes down after, and the other way round on the way back, so it never sweeps through the windshield
 p.U.position.set(S.x-.012,S.y+.020,S.z);p.U.rotation.set(lerp(AIM.rx,REST.rx,w)-pull*.17,lerp(AIM.ry,REST.ry,w),lerp(AIM.rz,REST.rz,w));rifle.position.lerpVectors(AIM.p,REST.p,far(w));rifle.quaternion.copy(AIM.q).slerp(REST.q,soon(w));
 if(tip){loadPose(b,LOAD);const U=p.U.rotation;U.set(lerp(U.x,LOAD.rx-pull*.17,tip),lerp(U.y,LOAD.ry,tip),lerp(U.z,LOAD.rz,tip));rifle.position.lerp(LOAD.p,far(tip));rifle.quaternion.slerp(LOAD.q,soon(tip))}
 // his head is on the stock while he aims. Turning to something new, the eyes get there first
 const early=smooth(14,40,Math.abs(me.lead||0))*(1-w)*(1-tip);_xq.copy(AIM.h);if(early>0)_xq.slerp(l_q.setFromEuler(_eu.set(.10,-clamp(me.lead,-70,70)*D2R,-.04,'YZX')),early);_xq.slerp(REST.h,w);if(tip)_xq.slerp(LOAD.h,tip);p.H.quaternion.copy(l_q.copy(p.U.quaternion).invert()).multiply(_xq);
 magPose();body.updateMatrixWorld(true);_bi.copy(body.matrixWorld).invert();const r=.165+.015;
 [-1,1].forEach((s,i)=>{const a=s*PI*.30,S0=Math.sin(a),C=Math.cos(a);hold(d,i,steerW,S0*r,C*r,.052,-S0*.014,-C*.014,-.052,[-S0,-C,0],true,.15,-1,s*.42)});
 hold(p,1,rifle,RF.grip[0]-gd[0]*grab,RF.grip[1]-gd[1]*grab,0,gd[0],gd[1],0,[0,0,-1],true,-.45,-1,.55,turret);
 const guard=o=>spot(o,rifle,RF.guard[0],RF.guard[1],0,lh,lp);
 if(!rl.on){const f=ease(clamp(me.g,0,1));if(f<=0){hold(p,0,rifle,RF.guard[0]-lh[0]*.060,RF.guard[1]-lh[1]*.060,-lh[2]*.060,...lh,lp,true,-.05,-.50,-.95,turret);return}guard(spotA);spot(spotB,body,...FRAME.at,FRAME.h,FRAME.p);between(f,.07,f<.06||f>.94,lerp(-.05,-.10,f),lerp(-.50,-.52,f),lerp(-.95,-.85,f));return}
 // changing the magazine: the hand goes where the magazine goes
 const q=rl.t,m=q<.26?RF.mag:RF.spare,mag=()=>spot(spotB,m,...RF.grab,MH,MP);let mix;
 if(q<.12){guard(spotA);mag();mix=ease(q/.12)}else if(q<.26){mag();mix=1}else if(q<.48){spot(spotA,rifle,.262,-.300,-.020,MH,MP);mag();mix=ease((q-.26)/.21)}else if(q<.78){mag();mix=1}else{spot(spotA,RF.mag,...RF.grab,MH,MP);guard(spotB);mix=ease(clamp((q-.78)/.13,0,1))}
 const e=smooth(0,.14,q)*(1-smooth(.82,.98,q));const bag=q>=.26&&q<.48;between(mix,bag?BOW[1]:-.05,!(q>.27&&q<.47)&&!(q>.02&&q<.10)&&!(q>.80&&q<.89),lerp(-.05,lerp(.02,.15,me.d),e),lerp(-.50,lerp(-.90,-.28,me.d),e),lerp(-.95,lerp(-.50,-.95,me.d),e),bag?BOW[0]:0)}

/* ---------- 5. where he can shoot: all the way round. Where the windshield, the driver or the car is in the way he lifts the barrel over it ---------- */
const lifted=()=>STANCES[state.stance][1].b,DOWN=-38*D2R,UPMAX=50*D2R,CLEAR=.055,HEAD={x:P.seat[0]-.175,z:P.seat[2],r:.17,top:P.seat[1]+.870};                              // the driver's head. The barrel passes at least 13 cm over it
const TILT=Array.from({length:10},(_,i)=>i*10-40),TOWBOX=[null,[-1.1,-5.8,.98,1.68],[-.85,-6.12,1.08,2.37]];                             // MUZ, for the rifle in his hands: standing [0] and crouched [1], per tilt: where the rifle starts, from the spot he turns on: ahead, up from the road, to the right. It moves, because he leans as he tilts
// how high the car is at a place seen from above: the windshield, the door tops, the metal, the driver (bareAt), and the cage, guards, wing and engine that are on it (tallAt, in tiers.js). Nothing over the rest of the open cockpit
function highAt(x,z,air){return Math.max(bareAt(x,z,air),tallAt(x,z))}
function bareAt(x,z,air){const a=Math.abs(z),hd=Math.hypot(x-HEAD.x,z-HEAD.z);if(hd<HEAD.r)return HEAD.top+(air?.13:0);if(x>-.88&&x<-.73&&Math.abs(z-HEAD.z)<.13)return 1.24;if(hd<.27)return 1.07;if(x>P.nose||x<P.tail||a>hullSide(clamp(x,-2.4,2.35),.70))return 0;
 if(x>-.17&&x<.70){let t=.5,s=0;for(let i=0;i<5;i++){s=a/lerp(.768,.580,clamp(t,0,1));t=((.668-.185*s*s-.030*s**4)-x)/(.708-.095*s*s-.030*s**4)}if(s<=1.13&&t>=-.02&&t<=1.07)return lerp(.895,P.header+.012,clamp(t,0,1))}
 if(x>P.pit&&x<.62)return a>rim(x)-.02?.892:0;return hullTop(x,z)}
const muz=(k,el)=>{const i=clamp(el/D2R/10+4,0,8.999),n=Math.floor(i),a=MUZ[k][n],b=MUZ[k][n+1];return [0,1,2].map(j=>lerp(a[j],b[j],i-n))};
// the lowest he may point on this heading (radians, negative = down): the barrel's line has to clear whatever stands under it, and so do the magazine and, a hand to the left, his front elbow, which hang lower (RF.hang)
const room=k=>state.cage||state.win||state.gun?k?.062:.026:.020;                                                             // how much air stays under them: more with armor or a bigger rifle on, most when he is low
function lowestAt(h,box,k){const c=Math.cos(h),s=Math.sin(h),rz=MUZ[k][4][2],line=[],low=[],at=(D,w,air)=>{const x=P.stand[0]+c*D-s*w,z=P.stand[1]+s*D+c*w;return box&&x>box[0]&&x<box[1]&&z>box[2]&&z<box[3]?box[4]:highAt(x,z,air)};
 for(let D=.02;D<(box?9:4.6);D+=D<4.6?.04:.15){const y=at(D,rz,true),q=D<1.2?Math.max(...[0,.10,.20,.30,.40].map(w=>at(D,rz-w))):0;if(y)line.push([D,y]);if(q)low.push([D,q])}
 const ok=el=>{const [rx,ry]=muz(k,el),t=Math.tan(el);for(const [D,y] of line)if(D-rx>.05&&ry+(D-rx)*t<y+CLEAR)return false;for(const [D,y] of low){const g=D-rx;if(g>-.05&&g<.42&&ry+g*t-RF.hang<y+room(k))return false}return true};
 if(ok(DOWN))return DOWN;let a=DOWN,b=UPMAX;for(let i=0;i<11;i++){const m=(a+b)/2;ok(m)?b=m:a=m}return b}
const LOWS={},lows=k=>{const b=state.tow&&TOWBOX[state.tow],n=[k,state.gun,state.tow,b?state.stance:'',state.cage,state.win,state.wing,state.engine].join();return LOWS[n]||(LOWS[n]=Array.from({length:361},(_,i)=>lowestAt(i*D2R,b&&[P.ball[0]+b[1],P.ball[0]+b[0],-b[2],b[2],b[3]-lifted()],k)))};
const lowAt=(deg,k)=>{const l=lows(k),i=((deg%360)+360)%360,n=Math.floor(i);return lerp(l[n],l[n+1],i-n)},lowest=deg=>lerp(lowAt(deg,1),lowAt(deg,0),clamp(me.h,0,1));      // halfway up, a straight line between the two is always on the safe side
// how far from where he stands a round first comes down to chest height (1 m). k: 0 standing, 1 crouched
const nearest=(deg,k)=>{const p=lowAt(deg,k),[rx,ry]=muz(k,p);return p<-.0005?rx+(ry+lifted()-1)/Math.tan(-p):1e3};
function measure(){MUZS=RIFLES.map((_,i)=>{takeRifle(i);return [1,0].map(h=>{stance(h,0);return TILT.map(e=>{aimPose(e*D2R,0,0,AIM);return [AIM.p.x,AIM.p.y+P.plate,AIM.p.z]})})});takeRifle(state.gun)}
// what it takes to hit a place: which way to face, how high to hold, and whether he has to stand up for it
const aimAt=(x,z,y)=>{const dx=x-P.stand[0],dz=z-P.stand[1],D=Math.hypot(dx,dz),rz=MUZ[0][4][2],head=((Math.atan2(dz,dx)-Math.asin(clamp(rz/D,-1,1)))/D2R+720)%360,el=k=>{let e=0;for(let i=0;i<4;i++){const [rx,ry]=muz(k,e);e=Math.atan2(y-lifted()-ry,D-rx)}return e},up=el(0),low=el(1);return {D,head,up,low,can:up>lowAt(head,0),must:low<lowAt(head,1)+.004}};

/* ---------- 6. steel targets that pop up round the car, so there is something to see him do ---------- */
const TG=[];{const s=new T.Shape();s.moveTo(-.17,0);s.lineTo(-.19,.72);s.quadraticCurveTo(-.25,.98,-.235,1.16);s.quadraticCurveTo(-.21,1.27,-.07,1.30);s.lineTo(-.06,1.345);s.absarc(0,1.45,.118,-2.1,-1.04,true);s.lineTo(.07,1.30);s.quadraticCurveTo(.21,1.27,.235,1.16);s.quadraticCurveTo(.25,.98,.19,.72);s.lineTo(.17,0);
 const g=new T.ExtrudeGeometry(s,{depth:.010,bevelEnabled:true,bevelThickness:.002,bevelSize:.002,bevelSegments:1,curveSegments:14}),face=cl(std({map:grimeT,color:0xb9b4a6,roughness:.8,side:T.DoubleSide})),ring=new T.RingGeometry(.060,.092,30),dot=new T.CircleGeometry(.030,20),red=cl(std({color:0x9c1f17,roughness:.7}));g.rotateY(PI/2);
 for(let i=0;i<5;i++){const o=new T.Group(),f=sub(o,'Plate');o.name='Target_'+i;scene.add(o);f.position.y=.075;mesh(g,face,f);for(const k of [ring,dot])mesh(k,red,f,.0145,1.0,0,0,PI/2,0);rbox(.30,.035,.46,M.dsteel,0,.0175,0,o,0,0,0,.006);rod(V(0,.075,-.22),V(0,.075,.22),.014,M.steel,o,10);sides(q=>rbox(.05,.07,.02,M.dsteel,0,.055,q*.205,o,0,0,0,.004));o.visible=false;TG.push({o,f,x:0,z:0,up:0,hp:0,on:false,jolt:0,t:0})}}
const live=()=>TG.filter(t=>t.on);
// kind 'far': 6 to 10 m out, one where he gets up for it and one where he stays low, in turn. 'close': right by the car
function popUp(kind){const t=TG.find(t=>!t.on&&t.up<=0);if(!t)return;const u=(a,b)=>a+R()*(b-a),side=P.half;
 for(let i=0;i<40;i++){let x,z;if(kind==='far'){const a=(job.zone?u(LOWZ[0]+14,LOWZ[1]-14):u(LOWZ[1]+12,LOWZ[0]+348))*D2R,D=u(6.2,9.8);x=P.stand[0]+Math.cos(a)*D;z=P.stand[1]+Math.sin(a)*D}else{const w=state.tow?R()*.75:R();if(w<.28){x=u(-1.7,1.9);z=side+u(.8,1.6)}else if(w<.58){x=u(-1.5,.9);z=-side-u(1.3,2.2)}else if(w<.80){x=P.nose+u(.7,1.8);z=u(-.7,.9)}else{x=P.tail-u(.7,1.6);z=u(-.8,.9)}}
  if(state.tow&&x<P.tail+.3&&Math.abs(z)<2)continue;if(state.next&&z<-.6)continue;if(TG.some(q=>q.on&&Math.hypot(q.x-x,q.z-z)<1.1))continue;const a=aimAt(x,z,1.05);if(!a.can||(kind==='far'&&job.zone&&a.must&&!state.tow))continue;
  Object.assign(t,{x,z,on:true,hp:kind==='far'?5:4,jolt:0,t:0,far:kind==='far'});t.o.position.set(x,0,z);t.o.rotation.y=-Math.atan2(P.stand[1]-z,P.stand[0]-x);t.o.visible=true;if(kind==='far')job.zone=1-job.zone;return t}}
function targetStep(dt){for(const t of TG){if(!t.o.visible)continue;t.up=clamp(t.up+(t.on?dt/.22:-dt/.30),0,1);t.jolt*=Math.exp(-11*dt);const k=t.on?t.up*t.up*(3-2*t.up):t.up*t.up;t.f.rotation.z=(1-k)*PI/2*.97+t.jolt*Math.cos(t.t*46)*.09;t.t+=dt;if(!t.on&&t.up<=0)t.o.visible=false}}
const dropAll=()=>TG.forEach(t=>t.on=false);
// one round: the first plate in its way takes it
const _o=V(0,0,0),_d=V(0,0,0);
function strike(){rifle.updateWorldMatrix(true,false);_o.set(0,0,0).applyMatrix4(rifle.matrixWorld);_d.set(1,0,0).transformDirection(rifle.matrixWorld);const h=Math.hypot(_d.x,_d.z)||1e-6;let best=null,far=1e9;for(const t of TG)if(t.on&&t.up>.5){const x=t.x-_o.x,z=t.z-_o.z,s=(x*_d.x+z*_d.z)/h,off=Math.abs(x*_d.z-z*_d.x)/h,y=_o.y+_d.y/h*s;if(s>0&&s<far&&off<.24&&y>.08&&y<1.62){best=t;far=s}}
 if(best){best.hp--;best.jolt=1;best.t=0;if(best.hp<=0)best.on=false}}

/* ---------- 7. what he does and when ---------- */
// The rule: his angle decides. The windshield and the driver are in the way of a low rifle, so ahead and over the driver he gets up. The passenger door and the trunk are not, so there he stays low, and hits just as close (lowestAt says so: 65 to 240).
// On top of that he gets up for anything close, over a trailer, and now and then to look around. He ducks to change the magazine, and holds on in a hard turn.
// The two ends come from the car as it stands there: low as far round as a low rifle still hits within 70 cm of where a high one does. Stock 65 to 240. A roll cage or a wing is in its way too, so with one of those on he stays low only over his own door
let LOWZ=[65,240],LOWMID=152.5,LOWHALF=87.5;const offLow=deg=>Math.abs(around(LOWMID,deg));
function lowZone(){if(!state.cage&&!state.wing){LOWZ=[65,240];LOWMID=152.5;LOWHALF=87.5;return}const tow=state.tow;state.tow=0;const ok=d=>nearest(d,1)<=nearest(d,0)+.7;let a=95,b=95;while(a>40&&ok(a-1))a--;while(b<250&&ok(b+1))b++;state.tow=tow;LOWZ=[a,b];LOWMID=(a+b)/2;LOWHALF=(b-a)/2}
const upAt=deg=>job.up=offLow(deg)>LOWHALF-(job.up?10:1)?1:0;                      // once up he goes low only when he is well past the line, so he never bobs on it
const CLOSE=3.4,DUCKH=64,ACTS=[['A bit of everything',[['rest',3.6],['far',2],['rest',1.4],['look',3.4],['close',2],['turn',1],['rest',2.4],['close',1],['far',1],['look',3.0],['turn',-1]]],['Nothing around',[['rest',4.6],['look',3.6]]],['Targets all around',[['far',2],['far',2],['far',2],['rest',1.6]]],['Close targets',[['close',2],['rest',1.6]]],['Reloading',[['empty',7],['far',1]]],['Hard turns',[['turn',1],['rest',1.4],['turn',-1],['rest',1.4]]]];
const SAY={rest:'Nothing around. He stays low, holds on and keeps an eye out.',look:'Nothing around. He gets up for a better look.',front:'Ahead. He gets up and shoots over the windshield.',over:'Past the driver. He gets up and shoots over him.',side:'Off to the side. He gets low and shoots over the door.',back:'Behind. He gets low and shoots over the trunk.',close:'Close by. He gets up and shoots down at it.',trail:'Behind the trailer. He gets up and shoots over it.',cage:'Behind. He gets up and shoots over the roll cage.',wing:'Behind. He gets up and shoots over the wing.',duck:'Magazine empty. He turns away from the driver, ducks and puts in a fresh one.',swap:'Magazine empty. He puts in a fresh one.',turn:'Hard turn. He gets low and holds on.',hand:'You are aiming. Up ahead and over the driver, low to the side and behind.',hand2:'You are aiming. Low over his own door, up everywhere else.',trunk:'The trunk is open. He waits.'};
const job={up:0,zone:0,i:-1,t:0,step:null,tgt:null,gap:0,upT:0,hand:0,lookT:0,say:'',act:-1,turnT:0},to={h:0,d:0,c:1,g:1,head:12,el:0,look:0,nod:0,pull:0,quick:.15};
let rounds=RF.rounds,burst=0,shotT=0,flashT=0,kickB=0;
function nextStep(){const l=ACTS[state.act][1];job.i=(job.i+1)%l.length;job.step=l[job.i];job.t=0;job.waves=0;const [k,n]=job.step;if(k==='far'||k==='close')for(let i=0;i<n;i++)popUp(k);if(k==='empty'){rounds=Math.min(rounds,n);nextStep()}if(k==='turn')job.turnT=0}
const steady=()=>quiet.matches||state.trunkOpen;
function think(dt){const by=state.stand===0;to.pull=0;to.quick=.15;job.gap-=dt;job.upT-=dt;if(job.hand>0)job.hand-=dt;
 if(job.act!==state.act){job.act=state.act;job.i=-1;job.step=null;dropAll()}
 // the magazine is empty. By himself: muzzle up, away from the driver, down behind the windshield, and only then the change. While somebody else is aiming, or looking through his eyes, he does it where he stands, so nobody's view gets turned
 if(rl.on||(!rounds&&burst===0&&shotT<=0)){if(!job.swap)job.swap=state.stand===1||(by&&(job.hand>0||view==='gunner'))?'here':'duck';to.g=0;to.el=state.elev*D2R;if(job.swap==='here'){to.h=1;to.d=0;to.c=0;to.head=state.head;to.quick=.05;job.ready=me.h>.8;job.say=SAY.swap}
  else{const near=Math.abs(around(DUCKH,aimH));to.h=0;to.head=DUCKH;to.c=1;to.d=near<12&&!(rl.on&&rl.t>.84)?state.win?.80:1:0;job.ready=near<8&&me.d>.55&&me.c>.9;job.say=SAY.duck}return}
 job.swap='';
 if(!by){if(live().length)dropAll();job.step=null;to.h=state.stand===1?1:0;to.d=0;to.c=0;to.g=0;to.head=state.trunkOpen?30:state.head;to.el=state.elev*D2R;to.quick=.05;job.say='';return}
  // somebody else is aiming: the sliders, a finger in the gunner's view, the Fire button
 if(job.hand>0&&!state.trunkOpen){const el=state.elev*D2R;if(!upAt(state.head)&&el<lowAt(state.head,1)-.015&&lowAt(state.head,0)<lowAt(state.head,1)-.02)job.upT=.9;to.h=job.up||job.upT>0?1:0;to.d=0;to.c=0;to.g=0;to.head=state.head;to.el=el;to.quick=.05;job.say=LOWZ[1]<200?SAY.hand2:SAY.hand;return}
 if(steady()){if(live().length)dropAll();to.h=0;to.d=0;to.c=1;to.g=1;to.head=state.trunkOpen?30:12;to.el=0;to.look=0;to.nod=0;job.say=state.trunkOpen?SAY.trunk:SAY.rest;return}
 if(!job.step)nextStep();job.t+=dt;const [k,n]=job.step;
 if((k==='far'||k==='close')&&!live().length&&burst===0&&job.t>.5)nextStep();else if((k==='rest'||k==='look')&&job.t>n)nextStep();else if((k==='far'||k==='close')&&job.t>14)dropAll();
 if(k==='turn'){job.turnT+=dt;const t=job.turnT;to.pull=t<1.7?n:0;to.h=0;to.d=0;to.c=1;to.g=1;to.head=12;to.el=0;to.look=t<1.7?-n*28:0;to.nod=0;job.say=SAY.turn;if(t>2.5)nextStep();return}
 if(!job.tgt||!job.tgt.on){let b=1e9;job.tgt=null;for(const t of TG)if(t.on&&t.up>.6){const a=aimAt(t.x,t.z,1.05),c=Math.abs(around(aimH,a.head))/60+a.D*.12;if(c<b){b=c;job.tgt=t}}if(job.tgt)job.gap=.10}
 const t=job.tgt;if(!t)burst=0;                                       // it fell in the middle of a burst: he stops
 if(t){const a=aimAt(t.x,t.z,1.05),up=upAt(a.head)||a.must||a.D<CLOSE;if(up)job.upT=a.D<CLOSE?1.1:.3;to.h=up||job.upT>0||(me.c<.5&&me.h>.5&&offLow(aimH)>LOWHALF)?1:0;to.d=0;to.c=0;to.g=0;to.head=a.head;to.el=lerp(a.low,a.up,clamp(me.h,0,1));const q=around(0,a.head);
  job.say=job.up?Math.abs(q)>125?state.cage?SAY.cage:SAY.wing:q<-47?SAY.over:SAY.front:a.D<CLOSE?SAY.close:up?SAY.trail:Math.abs(q)<150?SAY.side:SAY.back;
  if(burst===0&&job.gap<=0&&rounds>0&&Math.abs(around(aimH,a.head))<1.4+4/a.D&&Math.abs(pitchNow-to.el)<.035&&Math.abs(me.h-to.h)<.10&&me.c<.06&&me.d<.08){burst=Math.min(rounds,(t.far?3:4)+Math.floor(R()*3));job.gap=.50+R()*.50}return}
 // nothing to shoot at: low with a hand on the windshield, or up for a look. The eyes keep moving
 const up=k==='look';job.lookT-=dt;if(job.lookT<=0){const l=up?[-62,-20,24,70,96,-80]:[-40,8,42,74,-12];let v;do v=l[Math.floor(R()*l.length)];while(Math.abs(v-to.look)<18);to.look=v+R()*10-5;to.nod=up?R()*4-1:R()*6-2;job.lookT=up?.7+R()*.6:.9+R()*1.3}
 to.h=up?1:0;to.d=0;to.c=1;to.g=1;to.head=12;to.el=0;job.say=up?SAY.look:SAY.rest}
// from what he wants to what he does: nothing jumps, everything has weight
function move(dt){const f=window.__pose;glide(me,'h',to.h,to.h>me.h?.20:.22,dt);glide(me,'d',to.d,.21,dt);glide(me,'c',to.c,to.c>me.c?.20:.14,dt);glide(me,'look',to.look,.13,dt,420);glide(me,'nod',to.nod,.16,dt);glide(me,'pull',to.pull,.17,dt);
 const off=around(me.turn,to.head);me.lead=off;glide(me,'turn',me.turn+off,to.quick,dt,to.quick<.1?900:330);aimH=((me.turn%360)+360)%360;glide(me,'g',to.g&&Math.abs(around(FRAMEH,aimH))<7&&me.c>.80&&!rl.on?1:0,.13,dt);
 glide(me,'hunch',flashT>0&&Math.abs(around(268,aimH))<46?1:0,flashT>0?.05:.30,dt);if(f)Object.assign(me,f);if(f&&'turn' in f)aimH=((f.turn%360)+360)%360;
 const low=lowest(aimH);pitchNow=Math.max(low,lerp(pitchNow,Math.max(low,to.el),1-Math.exp(-13*dt)));turret.rotation.y=-aimH*D2R}
const FRAMEH=12;

/* ---------- 8. shots, empty cases, a fresh magazine ---------- */
// when the magazine is empty he changes it
function shoot1(dt){shotT-=dt;flashT-=dt;kickB*=Math.exp(-15*dt);if(burst>0&&shotT<=0&&!rl.on&&me.c<.12){burst--;rounds--;shotT=RF.rate;flashT=.045;kickB=.016;flash.rotation.x=R()*6;tracerAt(rifle,RF.muzzle+.2,0,55,1.1);brassOut();strike()}flash.visible=flashT>0;plight.intensity=flashT>0?2.0:0;if(!rounds&&!burst&&shotT<=0&&!rl.on&&job.ready){rl.on=true;rl.t=0}
 for(const o of trc)if(o.life>0){o.life-=dt;o.m.position.addScaledVector(o.v,dt);o.m.material.opacity=Math.max(0,o.life/o.L);if(o.life<=0)o.m.visible=false}}
// empty cases: out to his right, a bounce or two on the road, gone
const BR=[];{const g=new T.CylinderGeometry(.0052,.0056,.039,8).rotateZ(PI/2);for(let i=0;i<16;i++){const m=new T.Mesh(g,M.brass);m.visible=false;scene.add(m);BR.push({m,v:V(0,0,0),w:V(0,0,0),t:0})}}let bi=0;
function brassOut(){const o=BR[bi++%BR.length];rifle.updateWorldMatrix(true,false);o.m.position.set(...RF.eject).applyMatrix4(rifle.matrixWorld);rifle.getWorldQuaternion(o.m.quaternion);o.v.set(.5+R()*.8,1.5+R()*.7,2.0+R()*.9).applyQuaternion(o.m.quaternion);o.w.set(R()*20-10,R()*24-12,R()*20-10);o.t=1.5;o.m.visible=true}
function brassStep(dt){for(const o of BR)if(o.t>0){o.t-=dt;o.v.y-=9.8*dt;o.m.position.addScaledVector(o.v,dt);o.m.rotation.x+=o.w.x*dt;o.m.rotation.y+=o.w.y*dt;if(o.m.position.y<.008&&o.v.y<0){o.m.position.y=.008;o.v.y*=-.35;o.v.x*=.5;o.v.z*=.5;o.w.multiplyScalar(.4)}if(o.t<=0)o.m.visible=false}}
// changing the magazine, 2.6 seconds: old one out and dropped, a fresh one off his hip, in, and back to the front grip
const rl={on:false,t:0,secs:2.6},dropV=V(0,0,0);let dropT=0;
function reloadStep(dt){const dropM=RF.drop;if(dropT>0){dropT-=dt;dropV.y-=9.8*dt;dropM.position.addScaledVector(dropV,dt);dropM.rotation.z+=3*dt;if(dropM.position.y<.03){dropM.position.y=.03;dropV.set(0,0,0);dropM.rotation.set(PI/2,0,dropM.rotation.z)}if(dropT<=0)dropM.visible=false}
 if(!rl.on)return;const a=rl.t;rl.t+=dt/rl.secs;if(a<.26&&rl.t>=.26){RF.mag.updateWorldMatrix(true,false);RF.mag.matrixWorld.decompose(dropM.position,dropM.quaternion,dropM.scale);dropV.set(0,-.4,0);dropM.visible=true;dropT=1.6}if(rl.t>=1){rl.on=false;rounds=RF.rounds;job.ready=false}}
const M1=[.030,-.108,-.012,.26],_m=V(0,0,0),BOW=[.05,-.20],bowK=k=>Math.sin(PI*Math.pow(clamp(k,0,1),2.4));      // BOW: how far the hand swings out past his chest, ahead and down, most of it near the belt
function magPose(){const m=RF.mag,spare=RF.spare,MAG0=RF.at,q=rl.t;m.visible=!rl.on||q<.26||q>=.78;spare.visible=rl.on&&q>=.47&&q<.78;const out=(o,k)=>{o.position.set(MAG0.x+M1[0]*k,MAG0.y+M1[1]*k,M1[2]*k);o.rotation.set(0,0,M1[3]*k)};if(!rl.on){out(m,0);return}out(m,q<.26?smooth(.12,.25,q):0);
 if(rl.on&&q>=.24&&q<.78){out(spare,1-smooth(.68,.775,q));const k=1-ease(clamp((q-.49)/.20,0,1));if(k>0){rifle.updateMatrix();const s=bowK(k);spare.position.applyMatrix4(rifle.matrix).lerp(_m.set(S.x+.10,S.y+.175,-.225),k);spare.position.x+=BOW[0]*s;spare.position.y+=BOW[1]*s;spare.position.applyMatrix4(l_m.copy(rifle.matrix).invert());spare.rotation.z+=k*.5}}}
