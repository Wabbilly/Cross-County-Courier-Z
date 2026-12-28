// What shows on the convertible when a panel is gone, and its damage table. Loaded after tiers.js. How damage works is pickup/damage.js, the same for every vehicle.
const UNDER={},under=(n,o)=>{const g=sub(body,n);g.visible=false;UNDER[n]={g,by:o};return g};      // each group shows while one of the zones in "by" is off the car
const studs2=(l,g)=>inst(l.flatMap(([x,y,z])=>[[x,y,z+.010],[x,y,z-.010]]),BOLT,M.steel,g);
/* ---------- 1. engine bay: hood or a front fender ---------- */
{const B=under('Engine_Bay',['hood','fenL','fenR','bumpF']);
 // firewall, floor, and the walls beside the engine with the wheel wells behind them
 rbox(.014,.52,1.30,M.primer,.742,.560,0,B,0,0,0,.004);rbox(1.34,.012,1.02,M.gap,1.40,.318,0,B,0,0,0,.004);
 sides(s=>{const o=[[.74,.32],[.74,.800],[1.10,.752],[1.40,.700],[1.75,.640],[2.04,.560],[2.04,.32]];ext(shp(o),.010,M.primer,s*.492,0,B);
  // the rail the fender is bolted to, out over the wheel, and two braces down to the wall
  const R3=[V(.74,.800,s*.660),V(1.10,.782,s*.700),V(1.45,.745,s*.715),V(1.78,.670,s*.690),V(2.02,.590,s*.640)];for(let i=0;i<4;i++)bar(R3[i],R3[i+1].clone().add(R3[i+1].clone().sub(R3[i]).setLength(.006)),.046,.016,M.primer,B,V(0,1,0));for(const [a,y] of [[1.10,.752],[1.75,.640]])bar(V(a,y-.004,s*.492),R3[a<1.5?1:3].clone().add(V(0,-.008,0)),.040,.010,M.primer,B,V(0,1,0));bar(V(2.02,.555,s*.492),R3[4].clone().add(V(0,-.008,0)),.040,.010,M.primer,B,V(0,1,0));
  inst([[.92,.798,.682],[1.27,.770,.708],[1.62,.713,.702],[1.90,.636,.665]].map(([x,y,z])=>[x,y+.004,s*z,PI/2]),BOLT,M.steel,B);
  tube([V(.76,.740,s*.455),V(1.20,.690,s*.470),V(1.70,.585,s*.455),V(1.96,.560,s*.400)],.008,M.black,B);rbox(1.36,.075,.060,M.satin,1.56,.360,s*.390,B,0,0,0,.010)});
 // the radiator leans back under the low nose, two fans behind it, a frame round it
 radiator(B,2.030,.468,.74,.270,.46,2);{const a=V(1.965,.606,0);bar(V(a.x,a.y,-.640),V(a.x,a.y,.640),.045,.018,M.satin,B,V(0,1,0));sides(s=>bar(V(1.970,.600,s*.400),V(2.100,.340,s*.400),.040,.018,M.satin,B,V(0,0,1)))}
 booster(B,.750,.665,-.330,.82);battery(B,1.780,.545,-.350);washer(B,1.800,.500,.375);
 tube([V(1.970,.575,.230),V(1.840,.640,.170),V(1.560,.720,.050)],.018,M.black,B);tube([V(2.060,.375,-.250),V(1.860,.400,-.190),V(1.560,.500,-.050)],.018,M.black,B);
 tube([V(1.710,.655,-.310),V(1.600,.660,-.320),V(1.340,.560,-.330),V(1.200,.480,-.240)],.008,M.acc,B);tube([V(1.850,.655,-.310),V(1.720,.690,-.200),V(1.550,.620,-.120)],.008,M.black,B);
 [-.035,.035].forEach(z=>tube([V(1.55,.640,z),V(1.34,.640,z+.24),V(1.00,.690,z+.28),V(.755,.700,z+.26)],.009,M.black,B))}
/* ---------- 2. behind each front fender: hinges, spring, two arms to the wheel ---------- */
sides(s=>{const t=s<0?'L':'R',B=under('Under_Fender_F'+t,['fen'+t]);
 ext(shp([[.655,.262],[.655,.800],[.760,.790],[.985,.520],[.985,.262]]),.012,M.primer,s*.800,0,B);rbox(.040,.545,.130,M.primer,.676,.545,s*.862,B,0,0,0,.008);for(const y of [.400,.690]){rbox(.052,.046,.018,M.dsteel,.690,y,s*.930,B,0,0,0,.004);cyl(.009,.009,.058,M.steel,.706,y,s*.938,B,null,10)}
 coilover(B,V(P.fa+.02,.330,s*.585),V(P.fa-.03,.705,s*.555),.042,6);rbox(.120,.020,.120,M.primer,P.fa-.03,.716,s*.560,B,0,0,0,.004);
 for(const [y,d,z1] of [[.270,.150,.700],[.560,.110,.680]]){bar(V(P.fa+d,y+.012,s*.470),V(P.fa+.012,y,s*z1),.034,.022,M.dsteel,B,V(0,1,0));bar(V(P.fa-d,y+.012,s*.470),V(P.fa-.012,y,s*z1),.034,.022,M.dsteel,B,V(0,1,0));cyl(.018,.018,.040,M.satin,P.fa,y,s*z1,B,null,12)}});
// the outer half of the wheel well and the dark sheet behind a fender: only there while the fender is
sides(s=>{const t=s<0?'L':'R',l=[body.getObjectByName('Fender_Back_'+t+'2'),body.getObjectByName('Shell_Fender_'+t)];l.forEach((o,i)=>UNDER['Fender_Back_'+t+i]={g:o,by:['fen'+t],not:true})});
/* ---------- 3. what carries the headlights once the nose or a fender is gone ---------- */
sides(s=>{const t=s<0?'L':'R',B=under('Lamp_Bracket_'+t,['bumpF','fen'+t]);bar(V(2.075,.545,s*.400),V(2.060,.560,s*.640),.050,.012,M.satin,B,V(0,1,0));bar(V(2.030,.400,s*.405),V(2.045,.548,s*.620),.032,.010,M.satin,B,V(1,0,0));bar(V(2.062,.556,s*.560),V(1.830,.640,s*.740),.044,.012,M.satin,B,V(0,1,0));rbox(.110,.012,.110,M.satin,2.020,.578,s*.630,B,0,0,.25,.003);tube([V(2.000,.560,s*.560),V(1.930,.520,s*.520),V(1.880,.560,s*.500)],.006,M.black,B)});
/* ---------- 4. behind the nose: a crash beam on two short rails, and a cross member that holds the rocket launcher ---------- */
{const B=under('Under_Front',['bumpF']),bow=z=>2.345-.235*(z/.75)**2;flatBar([-.60,-.45,-.30,-.15,0,.15,.30,.45,.60].map(z=>V(bow(z),.452,z)),.105,.048,M.alu,B,36);for(const y of [.424,.480])flatBar([-.58,-.30,0,.30,.58].map(z=>V(bow(z)+.0245,y,z)),.010,.004,M.dsteel,B,30);
 sides(s=>{rbox(.270,.085,.070,M.satin,2.160,.440,s*.390,B,0,0,0,.010);rbox(.012,.125,.110,M.satin,2.238,.448,s*.390,B,0,0,0,.004);inst([[2.246,.492,s*.420,0,PI/2,0],[2.246,.404,s*.360,0,PI/2,0]],BOLT,M.steel,B);cyl(.055,.036,.085,M.black,2.215,.395,s*.225,B,'x',20)});rbox(.090,.046,.80,M.satin,2.200,.338,0,B,0,0,0,.010);
 // foam that the cover sat on, half of it torn away
 flatBar([-.56,-.44,-.30,-.16].map(z=>V(bow(z)+.040,.462,z)),.080,.034,M.black,B,16)}
// and the headlight guns: no hit ever takes them off (note N8), so they stand on arms of their own
{const B=under('Gun_Arms',['bumpF']);UNDER.Gun_Arms.if=()=>state.headgun>0;const [x,z]=[NOSE_GUN.x,NOSE_GUN.z],y=topY(x,z);sides(s=>{bar(V(2.235,.480,s*z),V(x-.055,y+.010,s*z),.052,.016,M.satin,B,V(1,0,0));bar(V(2.120,.470,s*z),V(x-.230,y+.030,s*z),.052,.014,M.satin,B,V(1,0,0));rbox(.250,.012,.090,M.satin,x-.150,y+.024,s*z,B,0,0,-.18,.004)})}
/* ---------- 5. behind the tail: the back wall of the trunk, a beam, and four sockets on their wires ---------- */
{const B=under('Under_Rear',['bumpR']);ext(shp([[-.735,.420],[-.765,.560],[-.765,.800],[-.690,.900],[.690,.900],[.765,.800],[.765,.560],[.735,.420]]),.010,M.primer,0,0,(()=>{const q=sub(B);q.rotation.y=-PI/2;q.position.x=-2.272;return q})());
 flatBar([-.66,-.44,-.22,0,.22,.44,.66].map(z=>V(-2.345+.120*(z/.7)**2,.575,z)),.095,.040,M.alu,B,30);sides(s=>{rbox(.060,.080,.070,M.satin,-2.305,.575,s*.400,B,0,0,0,.008);
  P.lamp.forEach(([z,y],i)=>{const L=.055+.030*i+(s>0?.020:0);tube([V(-2.274,y-.010,s*z*.90),V(-2.305,y+.004,s*z*.92),V(-2.330,y-L*.5,s*z*.93),V(-2.322,y-L,s*z*.935)],.0045,M.black,B,false,18);cyl(.016,.013,.030,M.black,-2.320,y-L-.014,s*z*.936,B,null,14);cyl(.010,.012,.014,M.lens,-2.320,y-L-.034,s*z*.936,B,null,12)});
  for(const [y,z] of [[.860,.560],[.440,.620],[.860,.200]])cyl(.010,.010,.008,M.steel,-2.279,y,s*z,B,'x',8)})}
/* ---------- 6. the damage table. A zone's key is the first car's key for the same place, so the game's table of hits fits. The nose and the tail are whole covers: the lamps of the tail leave with it, the headlights stay.
   off: bolted on, so it can tear off (the rest dents and rips). hp: how much damage takes it from new to torn, times this car's share of health. at: its middle. face: the way it looks. fly: how it leaves.
   ajar / sag: how it hangs once it is dented. keep: no dent here. look: where the camera goes ---------- */
const byName=(p,re)=>pieces[p].children[0].children.filter(o=>re.test(o.name)),inBody=n=>body.getObjectByName(n);
const DMG={health:.75,gap:(p,d)=>{const f=t=>hull(p.x-d.x*t,p.y-d.y*t,p.z-d.z*t);let a=0,b=.02,fa=f(0),fb=f(b);if(fa>=0)return 0;while(fb<0&&b<.3){a=b;fa=fb;b*=2;fb=f(b)}if(fb<0)return 9;for(let i=0;i<7;i++){const m=(a*fb-b*fa)/(fb-fa),v=f(m);if(v<0){a=m;fa=v}else{b=m;fb=v}}return (a+b)/2},
 smoke:[1.02,.90,.45],say:'The hood, the trunk lid, the nose, the tail and the front fenders can tear off. The wing goes with the trunk lid. The doors and the rear sides rip, but they stay on.',
 zones:[
  {k:'hood',n:'Hood',off:1,hp:30,at:[1.42,.80,0],face:[0,1,0],fly:[1.7,3.2,0],parts:()=>[pieces.Hood],skin:()=>byName('Hood',/^(Hood_T\d|Stripe_Hood)$/),hit:m=>m.name==='Hood_T1',also:()=>['Shell_Hood_L','Shell_Hood_R','Wheel_Well_FL','Wheel_Well_FR'].map(inBody),ajar:[0,0,.030],keep:(c,r)=>c.x>.80-r*.7&&c.x<1.56+r*.7&&Math.abs(c.z)<.27+r*.7||hoodOut(V(c.x,0,Math.abs(c.z)))>-r*.80,look:[.42,.98]},
  {k:'lid',n:'Trunk lid',off:1,hp:26,at:[-1.86,.985,0],face:[0,1,0],fly:[-1.7,3,0],parts:()=>[pieces.TrunkLid],hit:m=>m.name==='TrunkLid_Skin',also:()=>byName('TrunkLid',/^TrunkLid_(Inner|Panel)$/),ajar:[0,0,-.055],keep:(c,r)=>c.x<-1.96+r*.7&&Math.abs(Math.abs(c.z)-.43)<.07+r*.7||trunkOut(V(c.x,0,Math.abs(c.z)))>-r*.80||c.x>P.trunk-r*.80,look:[PI-.45,.98]},
  {k:'bumpF',n:'Nose',off:1,hp:34,at:[2.20,.48,0],face:[1,0,0],fly:[2.2,1.8,0],parts:()=>[pieces.Front_Stock,...parts.front.slice(1).flat(),...frontLamps.slice(1)],skin:()=>[pieces.Front_Stock],hit:m=>m.name==='Front_Skin',sag:[[1.95,.55,-.88],[0,.026,-.010]],look:[.34,1.36]},
  {k:'bumpR',n:'Tail',off:1,hp:30,at:[-2.28,.62,0],face:[-1,0,0],fly:[-2.2,1.8,0],parts:()=>[pieces.Bumper_Rear],up:[-1,0,0],hit:m=>m.name==='Bumper_Rear_Skin',sag:[[-2.05,.62,-.88],[.012,-.024,.008]],keep:(c,r)=>P.lamp.some(([z,y])=>Math.hypot(Math.abs(c.z)-z,c.y-y)<P.lampR+r*.62)||Math.abs(c.z)<.24&&c.y<.74&&c.y>.48,look:[PI-.34,1.34]},
  ...[-1,1].flatMap(s=>{const t=s<0?'L':'R',w=s<0?'driver’s':'partner’s',W=w[0].toUpperCase()+w.slice(1),side=re=>m=>re.test(m.name);return [
   {k:'fen'+t,n:W+' fender',off:1,hp:26,at:[1.30,.62,s*.90],face:[0,0,s],fly:[0,2.6,s*2.1],parts:()=>[pieces['Fender_F'+t]],hit:side(/_Skin$/),also:()=>[inBody('Fender_Back_'+t+'2'),inBody('Shell_Fender_'+t)],look:[s*.78,1.28]},
   {k:'dF'+t,n:W+' door',hp:30,at:[0,.60,s*.93],face:[0,0,s],parts:()=>[pieces['Door_F'+t]],hit:side(/_Skin$/),also:()=>[inBody('Shell_Door_'+t),inBody('Cockpit_Wall_'+t)],ajar:s<0?[0,s*.060,0]:null,look:[s*1.42,1.30]},
   {k:'q'+t,n:'Rear, '+w+' side',hp:30,at:[-1.62,.72,s*.95],face:[0,0,s],parts:()=>[pieces['Quarter_R'+t]],hit:side(/_Skin$/),also:()=>[inBody('Shell_Hip_'+t),inBody('Shell_Tail_'+t),inBody('Wheel_Well_R'+t)],look:[s*2.24,1.26]}]})],
 glass:[{k:'ws',n:'Windshield',hp:26,of:()=>glass.ws,star:[.60,.50,1.10],look:[.50,1.12]}],
 // zones this car does not have send their hits here. It has no other glass: those hits do nothing
 instead:{dRL:'qL',dRR:'qR',roof:'lid'},
 wreck:{hood:2,bumpF:2,fenL:1,dFL:1,dFR:1,qR:1,lid:1},wreckGlass:{ws:2}};
// called at the end of applyDamage(): the glow of lamps that left goes with them
function damageMore(){}
