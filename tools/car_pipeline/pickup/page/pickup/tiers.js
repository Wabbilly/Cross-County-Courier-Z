// The pickup's upgrades. Same slots, same names and the same four looks as the first car (LOOK in kit.js). Only the places they bolt to are the pickup's own.
// One slot trades places: the first car's Roof is the pickup's Gun ring. The gun swings over this roof, so nothing may stand on it, and the gunner sits outside.
const parts={ring:[],front:[],plate:[],win:[],engine:[],tank:[]};
const PARTN={
 ring:['Stock bare ring','T1 · Rusted plates and barbed wire, one small can','T2 · Welded tub and tube cage, two small cans','T3 · Riveted armor, spikes and a slatted shield, one jerry can','T4 · Composite tub, ballistic glass and light bar, two jerry cans'],
 mg:MGN,
 front:['Stock chrome bumper','T1 · Rusted I-beam and ram bars','T2 · Fabricated push bar','T3 · Spiked plow','T4 · Machined ram'],
 plate:['Stock bare doors','T1 · Rusted plates with cross braces','T2 · Welded steel plates','T3 · Riveted armor panels','T4 · Composite armor'],
 win:['Stock bare glass','T1 · Chain-link over the windows','T2 · Mesh guards','T3 · Slatted shutters','T4 · Ballistic glass'],
 headgun:NGN,rocket:RKN,warhead:RKH,
 engine:['T1 · Tired 383','T2 · Rebuilt 440','T3 · Tri-carb 440','T4 · Supercharged big block'],
 tank:['Stock tank','Bigger tank with racing cap','Fuel cell'],rim:RIMS};
// plates are rusted from a picture that repeats every metre: move it so the repeat never falls across a plate
function nudge(m){m.geometry=m.geometry.clone();const u=m.geometry.attributes.uv,b=[1e9,1e9];for(let i=0;i<u.count;i++){b[0]=Math.min(b[0],u.getX(i));b[1]=Math.min(b[1],u.getY(i))}const d=R()*.35;for(let i=0;i<u.count;i++)u.setXY(i,u.getX(i)-b[0]+d,u.getY(i)-b[1]+d*.6);return m}

/* ---------- 1. gun ring. The tub is bolted to the truck; the shield and the cage turn with the gunner ---------- */
const AP=.660,HL=AP*Math.tan(PI/8),SX=P.gunR+.315,SL=.105;      // an eight-sided tub: middle to a flat side, half a side. SX: how far ahead of the middle the shield stands. SL: half the slot in it, wide enough for the carry handle on the T2 gun
const wall=i=>{const a=i*PI/4,c=Math.cos(a),s=Math.sin(a);return {n:V(c,0,s),ry:PI/2-a,at:(u,y,o)=>V(P.ring+c*(AP+o)-s*u,y,s*(AP+o)+c*u)}};
const corner=(i,r,y)=>V(P.ring+Math.cos(i*PI/4+PI/8)*r,y,Math.sin(i*PI/4+PI/8)*r);
const side8=(g,i,w,h,t,m,u,y,o,tilt)=>{const W=wall(i),c=W.at(u,y,o);return nudge(rbox(w,h,t,m,c.x,c.y,c.z,g,0,W.ry,tilt||0,.004))};
// a flat upright plate from (x0,z0) to (x1,z1): its outline is given as [how far along 0..1, height]; at() finds a point on its outer face
function upright(g,x0,z0,x1,z1,pts,t,m){const L=Math.hypot(x1-x0,z1-z0),q=add(new T.Mesh(crease(exg(shp(pts.map(([k,y])=>[k*L,y])),t,Math.min(.002,t*.2)),30),m),g);q.position.set(x0,0,z0);q.rotation.y=Math.atan2(z0-z1,x1-x0);if(m.map&&m!==GM[4])nudge(q);
 let nx=(z1-z0)/L,nz=-(x1-x0)/L;if(nx*(x0+x1)+nz*(z0+z1)<0){nx=-nx;nz=-nz}q.at=(k,y,o)=>V(lerp(x0,x1,k)+nx*(t/2+o),y,lerp(z0,z1,k)+nz*(t/2+o));q.n=V(nx,0,nz);q.ry=Math.atan2(nx,nz);return q}
const dots=(q,l)=>l.map(([k,y])=>{const p=q.at(k,y,.002);return [p.x,p.y,p.z,0,q.ry,0]});
const arms=(g,s,m)=>{const a=V(.535,1.828,s*.378);rod(a,V(SX-.008,1.925,s*.350),.012,m,g,8);rod(a,V(SX-.008,2.105,s*.365),.012,m,g,8);rod(V(.40,1.828,s*.519),V(SX-.008,2.105,s*.375),.010,m,g,8)};   // what carries the shield: arms from the rail, well outside the ammo boxes, which swing down as the gun does
class RingCoil extends T.Curve{constructor(r,y,c,n){super();Object.assign(this,{r,y,c,n})}getPoint(t,o){const a=t*PI*2,b=t*this.n*PI*2,r=this.r+Math.cos(b)*this.c;return (o||new T.Vector3()).set(P.ring+Math.cos(a)*r,this.y+Math.sin(b)*this.c,Math.sin(a)*r)}}
// gas cans ride on a shelf on the back of the tub, below the rim, where the gun still swings over them
function shelf(g,y,w,m,o){const x=P.ring-AP-o;rbox(.20,.012,w,m,x-.10,y,0,g,0,0,0,.004);sides(s=>bar(V(x-.01,y-.13,s*(w/2-.04)),V(x-.17,y-.006,s*(w/2-.04)),.022,.010,m,g,V(0,0,1)));rbox(.010,.035,w,m,x-.195,y+.016,0,g,0,0,0,.003);return x-.10}
function standJerry(g,x,y,z,id){const w=sub(g);w.position.set(x,y,z);w.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(V(0,1,0),V(-1,0,0),V(0,0,1)));jerry(w,0,0,0,0,id)}
const rimPts=[[.612,1.810],[.712,1.810],[.712,1.834],[.688,1.846],[.627,1.846],[.612,1.834],[.612,1.810]];
{
 parts.ring.push([sub(body,'Ring_Stock')]);
 // T1 Scavenged: whatever sheet was lying about, no two alike, braced with scrap bar. Barbed wire where hands would grab
 let g=sub(body,'Ring_T1'),q=sub(turret,'Ring_T1_Turn'),L=LOOK[1],w=[],b=[];
 {const top=[1.79,1.73,1.82,1.76,1.80,1.71,1.81,1.75],tl=[.03,-.05,.03,.06,-.03,.05,-.04,.04];
  for(let i=0;i<8;i++){const h=top[i]-1.285,W=wall(i),u=HL-.05;side8(g,i,HL*2+(i%2?-.03:.04),h,.013,i%3===1?L.beam:L.sheet,0,1.285+h/2,i%2?0:.007,tl[i]);
   if(i%2===0)[1,-1].forEach((d,k)=>bar(W.at(d*u,1.335,.021+k*.006),W.at(-d*u,top[i]-.05,.021+k*.006),.042,.010,L.beam,g,W.n));
   for(const [x,y] of [[-u+.01,1.32],[u-.01,1.32],[-u+.01,top[i]-.03],[u-.01,top[i]-.03]]){const p=W.at(x,y,i%2?.010:.017);b.push([p.x,p.y,p.z,0,W.ry,0])}
   weld(W.at(HL,1.31,.012),W.at(HL,1.42,.012),w);weld(W.at(-HL,top[i]-.13,.012),W.at(-HL,top[i]-.03,.012),w);
   bar(corner(i-1,.712,1.826),corner(i,.712,1.826),.052,.026,L.beam,g,V(0,1,0));rod(corner(i,.716,1.70),corner(i,.768,1.890),.009,L.beam,g,8);rod(corner(i,.706,1.29),corner(i,.706,1.82),.014,L.beam,g,8)}
  add(new T.Mesh(new T.TubeGeometry(new RingCoil(.766,1.860,.034,50),50*14,.0036,4,true),L.beam),g).name='Ring_Wire';
  inst(w,BEAD,M.weld,g);inst(b,BOLT,L.fast,g);smallCan(g,shelf(g,1.44,.34,L.beam,.02),1.516,0,PI/2,'T1')}
 {const a=upright(q,SX,-.075,SX,-.415,[[0,1.905],[.92,1.89],[1,2.10],[.94,2.215],[.05,2.18]],.012,L.sheet),c=upright(q,SX+.004,SL,SX+.004,.385,[[0,1.92],[1,1.90],[.96,2.13],[.10,2.165]],.012,L.beam),z=[];
  bar(a.at(.10,1.94,.007),a.at(.90,2.16,.007),.036,.009,L.beam,q,a.n);bar(a.at(.90,1.93,.011),a.at(.12,2.14,.011),.036,.009,L.beam,q,a.n);inst([...dots(a,[[.08,1.93],[.92,1.92],[.90,2.18]]),...dots(c,[[.12,1.95],[.90,1.93],[.88,2.11],[.18,2.13]])],BOLT,L.fast,q);
  weld(a.at(.08,1.955,.010),a.at(.16,1.98,.010),z);weld(a.at(.82,2.13,.010),a.at(.92,2.155,.010),z);inst(z,BEAD,M.weld,q);sides(s=>arms(q,s,L.beam))}
 parts.ring.push([g,q]);
 // T2 Garage-built: eight clean plates with one weld up each corner, and a black tube cage round the gunner
 g=sub(body,'Ring_T2');q=sub(turret,'Ring_T2_Turn');L=LOOK[2];w=[];const z2=[];
 for(let i=0;i<8;i++){side8(g,i,HL*2+.004,.525,.014,L.sheet,0,1.550,0);side8(g,i,HL*2+.010,.045,.012,L.beam,0,1.310,.011);const a=corner(i,AP/Math.cos(PI/8)+.007,1.335);for(let y=a.y;y<1.808;y+=.0065)w.push([a.x+(R()-.5)*.004,y,a.z+(R()-.5)*.004])}
 inst(w,BEAD,M.weld,g);
 ringY(rimPts,M.dsteelD,g).position.x=P.ring;inst(Array.from({length:32},(_,i)=>{const a=i/32*PI*2;return [P.ring+Math.cos(a)*.694,1.844,Math.sin(a)*.694,PI/2]}),BOLT,L.fast,g);
 {const x=shelf(g,1.44,.62,L.beam,.012);[-.15,.15].forEach(z=>smallCan(g,x,1.516,z,PI/2,'T2_'+(z<0?'L':'R')))}
 {tube([V(-.36,1.83,-.547),V(-.395,2.08,-.515),V(-.42,2.33,-.40),V(-.425,2.43,-.20),V(-.425,2.44,0),V(-.425,2.43,.20),V(-.42,2.33,.40),V(-.395,2.08,.515),V(-.36,1.83,.547)],.021,L.pipe,q,false,80);
  sides(s=>{tube([V(-.408,2.20,s*.468),V(0,2.225,s*.500),V(.50,2.215,s*.470),V(SX-.005,2.19,s*.405)],.017,L.pipe,q);tube([V(.47,2.216,s*.472),V(.475,2.02,s*.468),V(.462,1.83,s*.464)],.017,L.pipe,q);rod(V(-.425,2.405,s*.26),V(-.595,1.83,s*.272),.017,L.pipe,q);
   const c=upright(q,SX,s*SL,SX,s*.420,[[0,1.895],[.86,1.895],[1,1.97],[1,2.12],[.88,2.195],[0,2.195]],.012,L.sheet);weld(c.at(.02,1.90,.002),c.at(.02,2.19,.002),z2);arms(q,s,L.pipe);
   const F=[V(SX,2.20,s*.102),V(SX,2.40,s*.102),V(SX,2.40,s*.340),V(SX,2.20,s*.405)];F.forEach((p,i)=>rod(p,F[(i+1)%4],.0085,L.pipe,q,8));
   const m=new T.BufferGeometry();m.setAttribute('position',new T.Float32BufferAttribute(F.flatMap(p=>[p.x,p.y,p.z]),3));m.setAttribute('uv',new T.Float32BufferAttribute(F.flatMap(p=>[p.z,p.y]),2));m.setIndex([0,1,2,0,2,3]);m.computeVertexNormals();add(new T.Mesh(m,GM[2]),q)})}
 inst(z2,BEAD,M.weld,q);
 parts.ring.push([g,q]);
 // T3 Convoy: olive plate in two layers, rows of rivets, spikes round the rim, louvres to look through and a plate at his back
 g=sub(body,'Ring_T3');q=sub(turret,'Ring_T3_Turn');L=LOOK[3];b=[];
 {const cone=new T.ConeGeometry(.026,.155,10).rotateX(PI/2),sp=[];
  for(let i=0;i<8;i++){const W=wall(i),u=HL-.028,put=(x,y,o)=>{const p=W.at(x,y,o);b.push([p.x,p.y,p.z])};side8(g,i,HL*2+.006,.545,.018,L.sheet,0,1.540,0);side8(g,i,HL*2-.05,.215,.016,L.sheet,0,1.385,.016);
   for(let k=0;k<=5;k++)put(lerp(-u,u,k/5),1.792-.05,.010);for(const s of [-u,u])for(const y of [1.53,1.60,1.67])put(s,y,.010);for(let k=0;k<=4;k++){put(lerp(-u+.03,u-.03,k/4),1.305,.025);put(lerp(-u+.03,u-.03,k/4),1.465,.025)}
   if(i){side8(g,i,HL*2-.02,.036,.014,L.beam,0,1.788,.015);for(const x of i===4?[-.235,.235]:[-.15,.15]){const p=W.at(x,1.792,.095);sp.push([p.x,p.y,p.z,0,W.ry,0])}}}
  inst(sp,cone,M.steel,g);inst(b,RIV,L.fast,g);ringY(rimPts,M.dsteelD,g).position.x=P.ring;standJerry(g,shelf(g,1.305,.40,L.beam,.026),1.545,0,'T3')}
 {const r=[],rv=(p,ks,ys)=>ys.forEach(y=>ks.forEach(k=>r.push(dots(p,[[k,y]])[0])));
  sides(s=>{const f=upright(q,SX,s*SL,SX,s*.430,[[0,1.89],[1,1.89],[1,2.175],[0,2.175]],.016,L.sheet);rv(f,[.08,.29,.5,.71,.92],[1.915,2.150]);rv(f,[.08,.92],[1.99,2.07]);
   const a=upright(q,SX,s*.430,.44,s*.610,[[0,1.89],[1,1.89],[1,2.20],[0,2.175]],.014,L.sheet);rv(a,[.07,.28,.5,.72,.93],[1.915,2.152]);const c=upright(q,.44,s*.610,-.06,s*.640,[[0,1.89],[.96,1.89],[1,1.94],[.86,2.12],[0,2.20]],.014,L.sheet);rv(c,[.07,.28,.5,.72],[1.915]);rv(c,[.07],[2.0,2.1,2.165]);rv(c,[.4,.76],[2.115]);
   for(const z of [SL+.011,.418])bar(V(SX,2.165,s*z),V(SX,2.435,s*z),.022,.014,L.beam,q,V(1,0,0));bar(V(SX,2.435,s*SL),V(SX,2.435,s*.430),.022,.016,L.beam,q,V(1,0,0));for(let k=0;k<4;k++)rbox(.056,.008,.310,L.sheet,SX,2.218+k*.056,s*.262,q,0,0,.16,.003);   // tipped down to the front: edge-on to the gunner, broad from outside
   bar(V(SX,2.43,s*.425),V(.44,2.195,s*.608),.018,.012,L.beam,q,V(0,1,0));arms(q,s,L.beam);rod(V(.44,1.90,s*.600),V(.41,1.826,s*.511),.012,L.beam,q,8);rod(V(-.03,1.92,s*.632),V(-.02,1.826,s*.655),.012,L.beam,q,8)});
  const k=upright(q,-.500,-.36,-.500,.36,[[0,1.875],[1,1.875],[1,2.16],[.84,2.285],[.16,2.285],[0,2.16]],.016,L.sheet);rv(k,[.05,.2,.35,.5,.65,.8,.95],[1.90]);rv(k,[.05,.95],[2.0,2.1]);rv(k,[.2,.35,.5,.65,.8],[2.255]);sides(s=>rod(V(-.505,1.92,s*.30),V(-.575,1.826,s*.313),.013,L.beam,q,8));inst(r,RIV,L.fast,q)}
 parts.ring.push([g,q]);
 // T4 Modern: composite tub with the red stripe, ballistic glass all round so he can see and be seen, lights that point where the gun points
 g=sub(body,'Ring_T4');q=sub(turret,'Ring_T4_Turn');L=LOOK[4];b=[];const aluD=M.alu.clone();aluD.side=T.DoubleSide;
 for(let i=0;i<8;i++){const W=wall(i);side8(g,i,HL*2-.004,.545,.022,L.sheet,0,1.540,0);side8(g,i,HL*2-.07,.026,.006,M.acc,0,1.445,.0125);bar(corner(i,.724,1.268),corner(i,.724,1.812),.050,.010,L.beam,g,V(Math.cos(i*PI/4+PI/8),0,Math.sin(i*PI/4+PI/8)));
  for(const [x,y] of [[-.205,1.305],[.205,1.305],[-.205,1.775],[.205,1.775]]){const p=W.at(x,y,.014);b.push([p.x,p.y,p.z,0,W.ry,0])}}
 ringY(rimPts,M.dsteelD,g).position.x=P.ring;ringY([[.712,1.812],[.724,1.812],[.724,1.836],[.712,1.836]],aluD,g).position.x=P.ring;inst(b,BOLT,L.fast,g);
 {const x=shelf(g,1.305,.74,L.beam,.012);[-.185,.185].forEach(z=>standJerry(g,x,1.545,z,'T4_'+(z<0?'L':'R')))}
 {const r=[],post=(x,z,y0,y1)=>rbox(.026,y1-y0,.026,L.beam,x,(y0+y1)/2,z,q,0,0,0,.005),glassP=(x0,z0,x1,z1,pts)=>{const m=upright(q,x0,z0,x1,z1,pts,.026,GM[4]);m.renderOrder=3;m.castShadow=false};
  sides(s=>{const f=upright(q,SX,s*SL,SX,s*.420,[[0,1.885],[1,1.885],[1,2.000],[0,2.000]],.020,L.sheet);r.push(...dots(f,[[.10,1.905],[.90,1.905]]));const st=(p,a,c)=>{const A=p.at(a,1.955,.002),B=p.at(c,1.955,.002);bar(A,B,.022,.005,M.acc,q,p.n)};st(f,.06,.96);glassP(SX,s*(SL+.010),SX,s*.415,[[0,2.0],[1,2.0],[1,2.405],[0,2.405]]);
   const a=upright(q,SX,s*.420,.44,s*.605,[[0,1.885],[1,1.885],[1,2.000],[0,2.000]],.020,L.sheet);st(a,.04,.98);r.push(...dots(a,[[.08,1.905],[.92,1.905]]));glassP(SX,s*.420,.44,s*.605,[[.03,2.0],[.97,2.0],[.97,2.36],[.03,2.405]]);
   const c=upright(q,.44,s*.605,-.10,s*.640,[[0,1.885],[.97,1.885],[1,1.93],[1,2.000],[0,2.000]],.020,L.sheet);st(c,.02,.96);r.push(...dots(c,[[.08,1.905],[.90,1.905]]));glassP(.44,s*.605,-.10,s*.640,[[.03,2.0],[.97,2.0],[.97,2.24],[.03,2.36]]);
   post(SX,s*(SL+.004),1.99,2.415);post(SX,s*.420,1.99,2.415);post(.44,s*.605,1.99,2.372);post(-.10,s*.640,1.99,2.250);bar(V(SX,2.415,s*(SL-.008)),V(SX,2.415,s*.430),.028,.018,L.beam,q,V(1,0,0));bar(V(SX,2.412,s*.420),V(.44,2.368,s*.605),.028,.014,L.beam,q,V(0,1,0));bar(V(.44,2.368,s*.605),V(-.10,2.246,s*.640),.028,.014,L.beam,q,V(0,1,0));
   rbox(.060,.052,.310,M.satin,SX+.008,2.452,s*.258,q,0,0,0,.012);for(let k=0;k<3;k++)rbox(.008,.030,.078,M.lens,SX+.040,2.452,s*(.165+k*.093),q,0,0,0,.004);
   arms(q,s,L.beam);rod(V(.44,1.90,s*.597),V(.41,1.826,s*.511),.013,L.beam,q,8);rod(V(-.07,1.92,s*.632),V(-.06,1.826,s*.652),.013,L.beam,q,8)});
  const k=upright(q,-.500,-.34,-.500,.34,[[0,1.875],[1,1.875],[1,2.14],[.86,2.255],[.14,2.255],[0,2.14]],.022,L.sheet);bar(k.at(.03,1.965,.002),k.at(.97,1.965,.002),.026,.005,M.acc,q,k.n);r.push(...dots(k,[[.07,1.905],[.93,1.905],[.07,2.12],[.93,2.12]]));sides(s=>rod(V(-.505,1.92,s*.29),V(-.58,1.826,s*.304),.013,L.beam,q,8));inst(r,BOLT,L.fast,q)}
 parts.ring.push([g,q]);
}

/* ---------- 2. front end, headlight guns and rockets: the first car's own parts on this nose ---------- */
{const m=sub(body,'Front_Mount');m.position.set(-.365,.15,0);m.scale.z=.93;parts.front=frontEnds(m);parts.front[0]=pieces.Front_Stock;
 const n=sub(body,'Nose_Mount');n.position.set(-.335,.183,0);noseGuns(n)}
// Snug under whatever front end is on: RKLOW is the lowest edge of each over the launcher, and the tubes' tops hang 1.5 cm under it, as on the first car. They stay in front of the axle, so they are .25 m shorter.
const RKLOW=[.5425,.525,.54,.399,.411],rockets=rocketMount(body,{tip:2.47,top:0,long:.71,plate:-.20,lip:-.02,tilt:0,up:.09});

/* ---------- 3. body plating: hugs the side of the truck; plates on a door ride with the door ---------- */
{const PAN=s=>[['D',.940,-.145,x=>.655,x=>1.062],['C',-.200,-.512,x=>.655,x=>1.095],['B',-.612,-.905,x=>Math.max(.655,archY(x)+.075),x=>s<0?.965:1.115],['B',-1.838,-2.350,x=>Math.max(.655,archY(x)+.075),x=>1.115]];
 const hosts=n=>{const d={};sides(s=>{const t=s<0?'L':'R';d['D'+t]=sub(pieces['Door_F'+t].children[0],n+'_DoorF'+t);d['C'+t]=sub(body,n+'_Cab'+t);d['B'+t]=sub(pieces['Bed_Side_'+t].children[0],n+'_Bed'+t);d['F'+t]=sub(pieces['Fender_F'+t].children[0],n+'_FenderF'+t)});return d};
 const pin=(x,y,s,o)=>[x,y,s*(sideSurf(x,y)+o)],put=(m,h,l)=>m.set(h,[...(m.get(h)||[]),...l]),all=(m,geo,mat)=>m.forEach((l,h)=>inst(l,geo,mat,h));
 parts.plate.push([]);
 let H=hosts('Plate_T1'),L=LOOK[1],A=new Map(),B=new Map();
 sides(s=>{const t=s<0?'L':'R';[['D',.905,-.095,.665,1.050,.030,.015],['C',-.225,-.495,.690,1.070,-.05,-.02],['B',-.625,-.835,.690,s<0?.945:1.080,.04,.02],['B',-1.930,-2.325,.700,1.085,.035,.02]].forEach(([k,a,b,y0,y1,r,ry])=>{const h=H[k+t],cx=(a+b)/2,cy=(y0+y1)/2,z=sideSurf(cx,cy)+.026;
   nudge(rbox(Math.abs(a-b),y1-y0,.014,L.sheet,cx,cy,s*z,h,0,ry*s,r,.004));const e=Math.min(.05,Math.abs(a-b)*.2);[[a-e,b+e,.012],[b+e,a-e,.016]].forEach(([p,q,o])=>bar(V(p,y0+.05,s*(z+o)),V(q,y1-.05,s*(z+o)),.042,.010,L.beam,h,V(0,0,s)));
   put(B,h,[[a-.03,y0+.03],[b+.03,y0+.03],[a-.03,y1-.03],[b+.03,y1-.03]].map(([x,y])=>[x,y,s*(z+.009),0,0,0]));const w=[];weld(V(a-.07,y0+.035,s*(z+.019)),V(a-.025,y0+.065,s*(z+.019)),w);weld(V(b+.07,y1-.035,s*(z+.019)),V(b+.025,y1-.065,s*(z+.019)),w);put(A,h,w)})});
 all(A,BEAD,M.weld);all(B,BOLT,L.fast);parts.plate.push(Object.values(H));
 H=hosts('Plate_T2');L=LOOK[2];A=new Map();
 sides(s=>{const t=s<0?'L':'R';PAN(s).forEach(([k,a,b,yb,yt])=>{const h=H[k+t],l=[];sideShell(a,b,yb,yt,s,.010,.012,L.sheet,h,3);[a,b].forEach(x=>{for(let y=yb(x)+.01;y<=yt(x)-.01;y+=.007)l.push(pin(x+(x===a?-.004:.004),y,s,.012))});put(A,h,l)});sideShell(.93,-.51,.532,.602,s,.010,.010,L.sheet,H['C'+t],3)});
 all(A,BEAD,M.weld);parts.plate.push(Object.values(H));
 H=hosts('Plate_T3');L=LOOK[3];B=new Map();
 const riv=(h,a,b,yb,yt,s,o)=>{const l=[],n=Math.max(2,Math.round(Math.abs(b-a)/.1));for(let i=0;i<=n;i++){const x=lerp(a,b,i/n);l.push(pin(x,yb(x)+.03,s,o),pin(x,yt(x)-.03,s,o))}for(let y=yb(a)+.12;y<yt(a)-.06;y+=.09)l.push(pin(a,y,s,o),pin(b,y,s,o));put(B,h,l)};
 sides(s=>{const t=s<0?'L':'R';PAN(s).forEach(([k,a,b,yb,yt])=>{sideShell(a,b,yb,yt,s,.010,.020,L.sheet,H[k+t],1.5);riv(H[k+t],a-.03,b+.03,yb,yt,s,.012)});
  const f0=x=>Math.max(.93,archY(x)+.075),f1=x=>topY(x,.85)-.062;sideShell(2.24,1.02,f0,f1,s,.010,.018,L.sheet,H['F'+t],1.5);riv(H['F'+t],2.21,1.05,x=>f0(x)-.008,x=>f1(x)+.008,s,.012);
  const y1=s<0?1.115:1.115;sideShell(-.955,-1.80,x=>archY(x)+.075,y1,s,.010,.018,L.sheet,H['B'+t],1.5);riv(H['B'+t],-.985,-1.77,x=>archY(x)+.067,x=>y1+.008,s,.012)});
 all(B,RIV,L.fast);parts.plate.push(Object.values(H));
 H=hosts('Plate_T4');L=LOOK[4];B=new Map();
 sides(s=>{const t=s<0?'L':'R';PAN(s).forEach(([k,a,b,yb,yt])=>{const h=H[k+t],sb=x=>Math.max(.80,yb(x)+.05);sideShell(a,b,yb,yt,s,.012,.022,L.sheet,h,2);sideShell(a-.012,b+.012,sb,x=>sb(x)+.025,s,.0155,.004,M.acc,h);put(B,h,[[a,yb(a),-1,1],[b,yb(b),1,1],[a,yt(a),-1,-1],[b,yt(b),1,-1]].map(([x,y,i,j])=>pin(x+i*.03,y+j*.03,s,.014)))})});
 all(B,BOLT,L.fast);parts.plate.push(Object.values(H));
}

/* ---------- 4. window guards: a pane of the tier's pattern a hand's width off the glass, in a frame. On a door it rides with the door ---------- */
{const side=s=>[[.815,1.200],[.495,1.648],[-.122,1.668],[-.122,1.200]].map(([x,y])=>V(x,y,s*(inZ(y)+.004)));
 const W=[['ws',[V(.940,1.192,-.762),V(.940,1.192,.762),V(.548,1.712,.664),V(.548,1.712,-.664)],body,0,V(.8,.6,0)],['rw',[V(-.522,1.212,.610),V(-.522,1.212,-.610),V(-.464,1.652,-.575),V(-.464,1.652,.575)],body,0,V(-1,.1,0)],['df',side(-1),pieces.Door_FL.children[0],1,V(0,.2,-1)],['dp',side(1),pieces.Door_FR.children[0],1,V(0,.2,1)]];
 parts.win.push([]);
 for(let t=1;t<=4;t++){const out=[];for(const [k,c,host,sd,face] of W){const g=sub(host,`Win_T${t}_${k}`),n=c[1].clone().sub(c[0]).cross(c[3].clone().sub(c[0])).normalize();if(n.dot(face)<0)n.negate();const q=c.map(p=>p.clone().addScaledVector(n,t===4?.018:.024)),m=new T.BufferGeometry();
   m.setAttribute('position',new T.Float32BufferAttribute(q.flatMap(p=>[p.x,p.y,p.z]),3));m.setAttribute('uv',new T.Float32BufferAttribute(q.flatMap(p=>sd?[p.x,p.y]:[p.z,p.y*1.15]),2));m.setIndex([0,1,2,0,2,3]);m.computeVertexNormals();const o=new T.Mesh(m,GM[t]);o.renderOrder=t===4?3:1;g.add(o);o.castShadow=t<4;
   if(t<4)q.forEach((p,i)=>{const r=q[(i+1)%4];if(p.distanceTo(r)>.02)bar(p.clone().addScaledVector(n,.003),r.clone().addScaledVector(n,.003),.024,.009,[0,M.rust,M.dsteel,M.olive][t],g,n)});out.push(g)}parts.win.push(out)}
}

/* ---------- 5. engine: what each one does to the hood. Same four as the first car. The scoop is part of the hood; the shaker and the blower stand on the engine and come through it, so they stay when the hood is gone ---------- */
const ENG=engines(body,-.05,.13,1);                 // the engines themselves, under the hood: hidden until it is open (under.js)
{const H=pieces.Hood.children[0],hy=(x,z)=>topY(x,z)+.015,y0=.185,x0=-.05,on=t=>{const g=sub(body,'Engine_T'+t+'_Top');g.position.set(x0,y0,0);return g},top=[null,null,on(3),on(4)];
 for(let t=1;t<=4;t++)parts.engine.push([sub(H,'Hood_T'+t+'_Trim'),H.children.find(o=>o.name==='Hood_T'+t),top[t-1]].filter(Boolean));
 {const g=parts.engine[1][0],h=hy(1.55,0);ext(shp([[1.24,h-.020],[1.84,h-.028],[1.84,h+.066],[1.30,h+.008]]),.44,SKIN,0,.022,g);rbox(.012,.050,.36,M.black,1.866,h+.026,0,g,0,0,0,.005)}
 const trim=(t)=>{const [a,b,zw]=HOLES[t-1],g=parts.engine[t-1][0];sides(s=>bar(V(a,hy(a,zw)+.008,s*zw),V(b,hy(b,zw)+.008,s*zw),.025,.012,M.black,g,V(0,1,0)));[a,b].forEach(x=>bar(V(x,hy(x,0)+.008,-zw),V(x,hy(x,0)+.008,zw),.025,.012,M.black,g,V(0,1,0)))};
 {const g=top[2];ext(shp([[1.25,1.0],[1.95,1.0],[1.95,1.17],[1.32,1.06]]),.5,M.satin,0,.022,g);sides(s=>rbox(.012,.08,.18,M.chrome,1.985,1.12,s*.12,g,0,0,0,.004));rbox(.68,.012,.02,M.chrome,1.6,1.11,0,g,0,0,.17,.004);rbox(.70,.045,.50,M.satin,1.60,.972,0,g,0,0,0,.012);trim(3)}
 {const g=top[3];rbox(.5,.2,.3,M.alu,1.45,1.09,0,g,0,0,0,.03);for(let i=0;i<7;i++)rbox(.012,.21,.31,M.chrome,1.24+i*.07,1.09,0,g,0,0,0,.004);cyl(.08,.08,.05,M.chrome,1.72,1.11,0,g,'x',28);bar(V(1.74,1.11,.045),V(1.86,.86,.045),.08,.018,M.black,g,V(0,0,1));rbox(.32,.11,.24,M.chrome,1.45,1.245,0,g,0,0,0,.02);[1.38,1.52].forEach(x=>rbox(.1,.014,.17,M.black,x,1.303,0,g,0,0,0,.004));
  rbox(.50,.075,.27,M.alu,1.45,.965,0,g,0,0,0,.012);trim(4)}
}
/* ---------- 6. gas tank ---------- */
{const z=-(sideSurf(-.80,1.055)),B=pieces.Bed_Side_L.children[0];parts.tank.push(B.children.find(o=>o.name==='Fuel_Stock'));
 let g=sub(B,'Fuel_BigTank');cyl(.070,.070,.016,M.alu,-.80,1.055,z-.004,g,'z',28);cyl(.056,.056,.014,M.chrome,-.80,1.055,z-.016,g,'z',24);rbox(.03,.02,.02,M.alu,-.80,1.115,z-.016,g,0,0,0,.005);
 rbox(1.10,.26,.24,M.dsteel,.16,.415,-.665,g,0,0,0,.05);[-.20,.52].forEach(x=>rbox(.035,.272,.252,M.satin,x,.415,-.665,g,0,0,0,.05));parts.tank.push(g);
 g=sub(B,'Fuel_Cell');cyl(.045,.045,.016,M.alu,-.80,1.055,z-.004,g,'z',24);cyl(.035,.035,.012,M.chrome,-.80,1.055,z-.016,g,'z',20);rbox(.62,.27,.50,M.alu,P.ring,P.floor+.155,0,g,0,0,0,.02);[-.22,0,.22].forEach(x=>rbox(.02,.28,.51,M.brushed,P.ring+x,P.floor+.155,0,g,0,0,0,.004));tube([V(P.ring+.2,1.05,-.25),V(-1.05,1.02,-.45),V(-.82,1.05,-.80)],.014,M.satin,g);parts.tank.push(g)}

function fit(s){rockets.fit(s.rocket,s.warhead,{top:RKLOW[s.front]-.015,up:.575-RKLOW[s.front]});for(const k in parts)parts[k].forEach((l,i)=>[].concat(l).forEach(o=>{o.visible=i===s[k]}))}
paintMap();
