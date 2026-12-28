// The convertible's upgrades. Same slots, names, prices and four looks as the first car (LOOK in pickup/kit.js). Only the places they bolt to are this car's own.
// Three slots trade places, because the shape asks for it: Roof is a Roll cage behind the seats, Machine gun is the rifle in his partner's hands (rifles.js), and there is a Wing on the trunk lid that no other vehicle has.
// He stands and turns with a rifle. Nothing behind him may be higher than 1.25 m (1.13 m towards the passenger door), or his elbows hit it. Behind the driver it may be 1.43 m: he lifts the barrel over the driver anyway.
const parts={cage:[null],front:[null],plate:[null],win:[null],wing:[null],engine:[],tank:[]};
const PARTN={
 cage:['Stock, no cage','T1 · Rusty hoop and barbed wire, one small can','T2 · Black tube cage, two small cans','T3 · Cage with armor plate and spikes, one jerry can','T4 · Composite roll bar and lights, two jerry cans'],
 gun:RIFLES.map(r=>r.name),
 front:['Stock nose','T1 · Rusted I-beam and ram bars','T2 · Fabricated push bar','T3 · Spiked plow','T4 · Machined ram'],
 plate:['Stock bare doors','T1 · Rusted plates with cross braces','T2 · Welded steel plates','T3 · Riveted armor panels','T4 · Composite armor'],
 win:['Stock bare glass','T1 · Chain-link over the windows','T2 · Mesh guards','T3 · Slatted shutters','T4 · Ballistic glass'],
 wing:['No wing','T1 · Road sign on scrap struts','T2 · Brushed steel wing','T3 · Riveted plate wing with spikes','T4 · Twin-blade composite wing'],
 headgun:NGN,rocket:RKN,warhead:RKH,
 engine:['T1 · Tired 383','T2 · Rebuilt 440','T3 · Tri-carb 440','T4 · Supercharged big block'],
 tank:['Stock tank','Bigger tank with racing cap','Fuel cell'],rim:['Worn alloys','Five-spoke mags','Beadlocks']};

/* ---------- 0. tools ---------- */
// a bent pipe: straight runs with a round bend of radius b at every corner
function pipe(pts,r,mat,g,b=.07,k=10){const P0=[pts[0].clone()];for(let i=1;i<pts.length-1;i++){const p=pts[i],u=pts[i-1].clone().sub(p),w=pts[i+1].clone().sub(p),d=Math.min(b,u.length()*.48,w.length()*.48);u.setLength(d).add(p);w.setLength(d).add(p);for(let j=0;j<=6;j++){const t=j/6,q=u.clone().multiplyScalar((1-t)**2).addScaledVector(p,2*t*(1-t)).addScaledVector(w,t*t);P0.push(q)}}P0.push(pts[pts.length-1].clone());
 const c=new T.CatmullRomCurve3(P0,false,'centripetal'),m=add(new T.Mesh(new T.TubeGeometry(c,Math.max(24,P0.length*3),r,k,false),mat),g);for(const [a,q] of [[P0[0],P0[1]],[P0[P0.length-1],P0[P0.length-2]]]){const e=mesh(new T.CircleGeometry(r,k),mat,g,a.x,a.y,a.z);e.quaternion.setFromUnitVectors(V(0,0,1),a.clone().sub(q).normalize())}return m}
// a flat strip along a line of points, w wide and t thick, cut to an angle at every corner so there are no gaps. N0 = which way its face looks: one direction for all of it, or one for each point. Give the first point again at the end to close it
function lath(P0,N0,w,t,mat,g){const n=P0.length,loop=P0[0].distanceTo(P0[n-1])<1e-5,A=P0.map((p,i)=>{const a=i?P0[i-1]:loop?P0[n-2]:null,b=i<n-1?P0[i+1]:loop?P0[1]:null,u=a&&p.clone().sub(a).normalize(),v=b&&b.clone().sub(p).normalize(),d=(u&&v?u.clone().add(v):(u||v).clone()).normalize(),f=(Array.isArray(N0)?N0[i]:N0).clone(),e=f.clone().cross(d).normalize(),k=u&&v?1/Math.max(.45,Math.sqrt((1+u.dot(v))/2)):1;f.copy(d).cross(e).normalize();if(f.dot(Array.isArray(N0)?N0[i]:N0)<0)f.negate();const E=e.multiplyScalar(w/2*k),F=f.multiplyScalar(t/2);return {c:p,r:[p.clone().add(E).add(F),p.clone().sub(E).add(F),p.clone().sub(E).sub(F),p.clone().add(E).sub(F)]}});
 const pos=[],q=oq(pos);for(let i=0;i<n-1;i++){const a=A[i],b=A[i+1],m=a.c.clone().add(b.c).multiplyScalar(.5);for(let j=0;j<4;j++){const k=(j+1)%4,o=a.r[j].clone().add(b.r[k]).add(a.r[k]).add(b.r[j]).multiplyScalar(.25).sub(m);q(a.r[j],b.r[j],a.r[k],b.r[k],o)}}if(!loop)for(const [i,j] of [[0,1],[n-1,n-2]])q(A[i].r[0],A[i].r[1],A[i].r[3],A[i].r[2],A[i].c.clone().sub(A[j].c));
 const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(pos,3));const uv=[];for(let i=0;i<pos.length;i+=3)uv.push((pos[i]+pos[i+2])*2,pos[i+1]*2);h.setAttribute('uv',new T.Float32BufferAttribute(uv,2));return add(new T.Mesh(crease(h,32),mat),g)}
// rivets, bolts and weld beads that stand up from the metal: a list of [place, direction]
function studs(list,geo,mat,g){if(!list.length)return;const im=new T.InstancedMesh(geo,mat,list.length),q=new T.Quaternion(),o=new T.Matrix4(),one=V(1,1,1);list.forEach(([p,n],i)=>im.setMatrixAt(i,o.compose(p,q.setFromUnitVectors(V(0,0,1),n),one)));im.castShadow=true;g.add(im);return im}
// plates are rusted from a picture that repeats every metre: move it so the repeat never falls across a plate
function nudge(m){m.geometry=m.geometry.clone();const u=m.geometry.attributes.uv,b=[1e9,1e9];for(let i=0;i<u.count;i++){b[0]=Math.min(b[0],u.getX(i));b[1]=Math.min(b[1],u.getY(i))}const d=R()*.35;for(let i=0;i<u.count;i++)u.setXY(i,u.getX(i)-b[0]+d,u.getY(i)-b[1]+d*.6);return m}
// a flat outline drawn as seen from behind (along = to the passenger side, height), t thick along the car
const upright=(o,t,mat,x,g,bev)=>{const q=new T.Group();q.rotation.y=-PI/2;q.position.x=x;g.add(q);return ext(o,t,mat,0,bev===undefined?.003:bev,q)};
const top3=(x,z,o)=>V(x,topY(x,z)+(o||0),z);                                // a place on top of the metal

/* ---------- 1. roll cage: a hoop behind the driver's head, a low one behind his partner, and the gas cans on a rack behind them ---------- */
const HX=-1.030;                                                            // where the hoops stand
// the rack: two rails and slats over the deck, level, so the cans do not lie on the paint
function rack(g,m,x0,x1,z0,z1,y){for(const z of [z0,z1])bar(V(x0,y,z),V(x1,y,z),.022,.012,m,g,V(0,1,0));const n=Math.max(2,Math.round(Math.abs(z1-z0)/.12));for(let i=0;i<=3;i++){const x=lerp(x0,x1,i/3);bar(V(x,y,z0),V(x,y,z1),.022,.010,m,g,V(0,1,0))}for(const x of [x0,x1])for(const z of [z0,z1]){const h=topY(x,z);rod(V(x,h-.004,z),V(x,y,z),.008,m,g,8);cyl(.019,.021,.007,m,x,h+.002,z,g,null,14)}return n}
class Coil extends T.Curve{constructor(p,c,n){super();this.p=p;this.c=c;this.n=n}getPoint(t,o){const q=this.p.getPoint(t),d=this.p.getTangent(t),u=d.clone().cross(V(0,1,0)).normalize(),w=d.clone().cross(u).normalize(),a=t*this.n*PI*2;return (o||V(0,0,0)).copy(q).addScaledVector(u,Math.cos(a)*this.c).addScaledVector(w,Math.sin(a)*this.c)}}
{
 // T1 Scavenged: a length of old water pipe bent into a hoop, two scraps across it, a rusty sheet at his partner's back and barbed wire where hands would grab
 let g=sub(body,'Cage_T1'),L=LOOK[1],w=[],b=[];
 {const A=[top3(-1.115,-.075,-.02),V(-1.060,1.190,-.105),V(-1.020,1.392,-.285),V(-1.022,1.404,-.500),V(-1.060,1.215,-.668),top3(-1.115,-.715,-.02)];pipe(A,.0225,L.pipe,g,.09);for(const [q,s] of [[A[0],1],[A[5],-1]])cyl(.045,.047,.010,L.beam,q.x,topY(q.x,q.z)+.004,q.z,g,null,18);
  bar(V(-1.050,1.075,-.690),V(-1.028,1.335,-.225),.034,.010,L.beam,g,V(1,0,0));bar(V(-1.040,1.330,-.585),V(-1.050,1.090,-.095),.030,.009,M.prust,g,V(1,0,0));
  // the low side: a pipe on two uneven posts, a sheet with a cross on it
  const Q=[top3(-1.110,.735,-.02),V(-1.075,1.070,.720),V(-1.050,1.168,.560),V(-1.045,1.190,.080),V(-1.060,1.115,-.095)];pipe(Q,.0185,L.pipe,g,.06);cyl(.040,.042,.009,L.beam,Q[0].x,topY(Q[0].x,Q[0].z)+.004,Q[0].z,g,null,16);
  const p=nudge(upright([[.040,.985],[.600,.968],[.612,1.128],[.052,1.150]],.010,L.sheet,-1.072,g,.002));p.rotation.z=.018;bar(V(-1.080,.990,.075),V(-1.080,1.130,.575),.030,.009,L.beam,g,V(1,0,0));bar(V(-1.086,1.125,.085),V(-1.086,.985,.560),.028,.009,L.beam,g,V(1,0,0));
  for(const [y,z] of [[1.000,.070],[1.125,.080],[.985,.580],[1.108,.585]])b.push([V(-1.082,y,z),V(-1,0,0)]);for(const [a,c] of [[V(-1.058,1.160,.20),V(-1.058,1.158,.27)],[V(-1.058,1.158,.42),V(-1.058,1.155,.50)],[V(-1.046,1.115,-.118),V(-1.046,1.115,-.060)],[V(-1.046,1.10,-.665),V(-1.046,1.12,-.620)]])weld(a,c,w);
  const cv=new T.CatmullRomCurve3([V(-1.075,1.060,.722),V(-1.050,1.168,.560),V(-1.045,1.192,.30),V(-1.045,1.190,.080),V(-1.058,1.120,-.080)],false,'catmullrom',.4);add(new T.Mesh(new T.TubeGeometry(new Coil(cv,.040,26),26*16,.0032,4,false),L.beam),g);
  const cv2=new T.CatmullRomCurve3([V(-1.050,1.245,-.640),V(-1.022,1.404,-.500),V(-1.020,1.396,-.300)],false,'catmullrom',.4);add(new T.Mesh(new T.TubeGeometry(new Coil(cv2,.036,11),11*16,.0032,4,false),L.beam),g);
  rack(g,L.beam,-1.150,-1.390,-.545,-.215,1.045);smallCan(g,-1.270,1.121,-.380,PI/2);bar(V(-1.270,1.050,-.560),V(-1.270,1.050,-.200),.030,.005,M.canvas,g,V(0,1,0));
  inst(w.map(q=>[q[0],q[1],q[2]]),BEAD,M.weld,g);studs(b,BOLT,L.fast,g)}
 parts.cage.push(bake(g,body));
 // T2 Garage-built: one black tube bent into both hoops, braced back to the deck, neat welds, mesh behind both heads, a pad where the driver's head would meet it
 g=sub(body,'Cage_T2');L=LOOK[2];w=[];b=[];
 const HOOP=[top3(-1.105,.735,-.02),V(-1.070,1.085,.715),V(-1.040,1.222,.545),V(-1.034,1.236,.300),V(-1.034,1.228,.060),V(-1.034,1.236,-.110),V(-1.020,1.392,-.275),V(-1.020,1.412,-.420),V(-1.026,1.372,-.560),V(-1.070,1.090,-.715),top3(-1.105,-.735,-.02)];
 {pipe(HOOP,.0215,L.pipe,g,.085);for(const q of [HOOP[0],HOOP[10]])cyl(.046,.048,.010,L.beam,q.x,topY(q.x,q.z)+.004,q.z,g,null,24);
  const lo=V(-1.076,1.055,.716),lo2=V(-1.076,1.055,-.716);rod(lo,lo2,.0170,L.pipe,g,14);rod(V(-1.060,1.070,-.690),V(-1.030,1.330,-.215),.0150,L.pipe,g,12);
  for(const [z,y] of [[.520,1.222],[.030,1.228],[-.300,1.392],[-.545,1.375]]){const e=top3(-1.402,z*.96,0);rod(V(-1.036,y,z),e,.0150,L.pipe,g,12);cyl(.034,.036,.008,L.beam,e.x,e.y+.003,e.z,g,null,20);for(let i=0;i<10;i++){const a=i/10*PI*2;w.push([e.x+Math.cos(a)*.0165,e.y+.008,e.z+Math.sin(a)*.0165])}}
  for(const q of [lo,lo2])for(let i=0;i<9;i++){const a=i/9*PI*2;w.push([q.x+Math.cos(a)*.0175,q.y+Math.sin(a)*.0175,q.z-Math.sign(q.z)*.018])}
  tube([V(-1.0195,1.402,-.330),V(-1.0195,1.4125,-.420),V(-1.0225,1.392,-.510)],.031,M.black,g,false,20);
  for(const o of [[[.690,1.060],[.700,1.095],[.540,1.215],[.300,1.230],[.055,1.222],[.030,1.060]],[[-.690,1.060],[-.705,1.100],[-.560,1.365],[-.420,1.402],[-.280,1.385],[-.115,1.232],[-.030,1.215],[-.010,1.060]]]){const m=upright(o,.0012,GM[2],-1.052,g,0);m.material=GM[2]}
  rack(g,L.pipe,-1.135,-1.395,-.300,.300,1.050);[-.150,.150].forEach(z=>smallCan(g,-1.265,1.126,z,PI/2));for(const z of [-.150,.150])bar(V(-1.265,1.055,z-.17),V(-1.265,1.055,z+.17),.028,.004,M.canvas,g,V(0,1,0));inst(w,BEAD,M.weld,g)}
 parts.cage.push(bake(g,body));
 // T3 Convoy: the same bends in heavier tube with olive plate behind it in two layers, rows of rivets, and spikes that point back at whoever climbs on
 g=sub(body,'Cage_T3');L=LOOK[3];b=[];
 {pipe(HOOP,.0240,L.pipe,g,.085);for(const q of [HOOP[0],HOOP[10]])rbox(.10,.012,.10,L.beam,q.x,topY(q.x,q.z)+.005,q.z,g,0,0,0,.004);
  upright([[.705,.975],[.715,1.090],[.545,1.212],[.035,1.222],[.030,.990]],.014,L.sheet,-1.066,g,.002);upright([[-.705,.975],[-.715,1.095],[-.565,1.360],[-.420,1.400],[-.280,1.380],[-.100,1.220],[-.015,1.222],[-.010,.990]],.014,L.sheet,-1.062,g,.002);
  upright([[.650,.990],[.655,1.075],[.070,1.085],[.065,1.000]],.014,L.sheet,-1.080,g,.002);upright([[-.650,.990],[-.655,1.120],[-.065,1.130],[-.060,1.000]],.014,L.sheet,-1.078,g,.002);
  for(let i=0;i<=6;i++){const k=i/6;b.push([V(-1.0885,1.0720+.008*k,lerp(.630,.092,k)),V(-1,0,0)],[V(-1.0885,1.004+.008*k,lerp(.628,.090,k)),V(-1,0,0)],[V(-1.0865,1.106+.006*k,lerp(-.632,-.088,k)),V(-1,0,0)],[V(-1.0865,1.004+.008*k,lerp(-.628,-.086,k)),V(-1,0,0)])}
  for(const [z,y] of [[.52,1.196],[.40,1.200],[.28,1.202],[.16,1.204],[.055,1.204],[-.13,1.215],[-.215,1.290],[-.300,1.362],[-.420,1.380],[-.535,1.345],[-.600,1.265],[-.655,1.165]])b.push([V(-1.0745,y,z),V(-1,0,0)]);
  // slits to look back through
  for(const z of [-.500,-.340])rbox(.020,.018,.120,M.gap,-1.0640,1.250,z,g,0,0,0,.002);
  const cone=new T.ConeGeometry(.024,.135,10).rotateX(PI/2),sp=[];for(const [y,z] of [[1.150,.560],[1.155,.360],[1.158,.160],[1.300,-.250],[1.330,-.430],[1.225,-.590]])sp.push([V(-1.135,y,z),V(-.94,.34,0).normalize()]);studs(sp,cone,M.steel,g);
  for(const [z,y] of [[.520,1.215],[-.030,1.222],[-.520,1.380]]){const e=top3(-1.402,z*.98,0);rod(V(-1.040,y,z),e,.0175,L.pipe,g,12);rbox(.075,.010,.075,L.beam,e.x,e.y+.004,e.z,g,0,0,0,.003)}
  rack(g,L.beam,-1.120,-1.410,-.375,.005,1.052);const j=jerry(g,-1.266,1.140,-.185,PI/2);j.scale.set(.92,.92,.84);
  studs(b,RIV,L.fast,g)}
 parts.cage.push(bake(g,body));
 // T4 Modern: one composite roll bar with two windows in it, aluminium along its edge, one red stripe, a light bar over the driver and a padded rail at his partner's back
 g=sub(body,'Cage_T4');L=LOOK[4];b=[];
 {const dk=(z,h)=>[z,topY(-1.045,z)+h],o=[dk(.770,-.012),[.742,1.092],[.655,1.190],[.545,1.238],[.060,1.246],[-.085,1.252],[-.180,1.318],[-.275,1.408],[-.345,1.426],[-.500,1.426],[-.578,1.402],[-.655,1.262],[-.742,1.092],dk(-.770,-.012)],
   under=[dk(-.690,-.014),[-.664,1.075],[-.562,1.318],[-.482,1.362],[-.345,1.362],[-.290,1.337],[-.130,1.184],[-.062,1.176],dk(-.052,-.050),dk(.052,-.050),[.062,1.180],[.520,1.176],[.606,1.132],[.662,1.062],dk(.690,-.014)];
  const q=new T.Group();q.rotation.y=-PI/2;q.position.x=-1.054;g.add(q);ext(shp([...o,...under]),.084,L.sheet,0,.006,q,{bevelSegments:3});
  const E=(pts,x,r,m)=>tube(pts.map(([z,y])=>V(x,y,z)),r,m,g,false,90),edge=o.map(([z,y])=>[z*1.004,y+.0035]);E(edge,-1.0995,.0052,L.beam);E(edge,-1.0090,.0052,L.beam);
  lath(o.slice(1,13).map(([z,y])=>V(-1.1035,y-.026,z*.985)),V(-1,0,0),.016,.004,M.acc,g);
  sides(s=>{rbox(.150,.014,.105,L.beam,-1.056,topY(-1.05,s*.752)+.004,s*.752,g,s*.10,0,0,.004);for(const x of [-1.108,-1.004])b.push([V(x,topY(-1.05,s*.752)+.014,s*.752),V(0,1,0)])});
  for(const [z,y] of [[.695,1.115],[.560,1.205],[.300,1.214],[.060,1.216],[-.210,1.300],[-.400,1.392],[-.600,1.300],[-.695,1.115]])b.push([V(-1.1025,y,z),V(-1,0,0)]);
  // glass in the driver's window, a light bar over his head that shines ahead, two red lamps that show behind
  {const m=upright([...under.slice(1,8).map(([z,y])=>[z*.99-.002,y-.002]),...stops(-.054,-.688,.06).map(z=>dk(z,.004))],.010,GM[4],-1.054,g,0);m.renderOrder=3;m.castShadow=false}
  rbox(.052,.040,.290,M.satin,-1.012,1.442,-.422,g,0,0,0,.010);for(let i=0;i<4;i++)rbox(.008,.024,.058,M.lens,-.984,1.442,-.422+(i-1.5)*.066,g,0,0,0,.004);for(const z of [.300,-.422])rbox(.010,.018,.150,M.tail,-1.105,z>0?1.222:1.404,z,g,0,0,0,.003);
  tube([V(-1.050,1.236,.560),V(-1.050,1.246,.300),V(-1.050,1.246,.050)],.0125,M.leatherB,g,false,24);
  rack(g,L.beam,-1.130,-1.412,-.400,.400,1.052);for(const z of [-.200,.200]){const j=jerry(g,-1.268,1.140,z,PI/2);j.scale.set(.92,.92,.84)}for(const z of [-.200,.200])rbox(.300,.006,.030,M.acc,-1.268,1.217,z,g,0,0,0,.002);
  studs(b,BOLT,L.fast,g)}
 parts.cage.push(bake(g,body));
}

/* ---------- 2. body plating: front fender, door and hip. Plates on a door ride with the door ---------- */
const gapR=.050,archE=(x,m)=>Math.max(...[P.fa,P.ra].map(c=>{const d=Math.abs(x-c);return d<WR+m?WY+Math.sqrt((WR+m)**2-d*d):0}));      // the edge of the wheel openings, m further out
// armor does not follow the hollow in the door, it spans it: at every place along the car the plate is pulled tight over the high points between the heights lo and hi, and over the ones a hand ahead and behind
const span=(lo,hi)=>{const C=new Map(),col=x=>{const k=Math.round(x*400);let h=C.get(k);if(h)return h;h=[];x=k/400;for(let i=0;i<=44;i++){const y=lerp(lo,hi,i/44),z=Math.max(...[-.045,-.030,-.015,0,.015,.030,.045].map(d=>sideSurf(x+d,y)));while(h.length>1){const a=h[h.length-2],b=h[h.length-1];if((b[1]-a[1])*(y-a[0])<=(z-a[1])*(b[0]-a[0]))h.pop();else break}h.push([y,z])}C.set(k,h);return h},
 z=(x,y)=>{const h=col(x);let i=0;while(i<h.length-2&&y>h[i+1][0])i++;const a=h[i],b=h[i+1];return lerp(a[1],b[1],(y-a[0])/(b[0]-a[0]))},n=(x,y)=>V(-(z(x+.012,y)-z(x-.012,y))/.024,-(z(x,y+.012)-z(x,y-.012))/.024,1).normalize();return {z,n}};
const OVER={F:span(.300,.795),D:span(.300,.865),Q:span(.370,.915)};let on3=OVER.D;                                                       // front fender, door, hip; on3 = the one being built
const onSide=(x,y,s,o)=>{const n=on3.n(x,y),q=V(x,y,on3.z(x,y)).addScaledVector(n,o);q.z*=s;n.z*=s;return [q,n]};                          // a place on that plate and the way it faces there
// a plate from x0 back to x1, between the heights yb and yt, off = how far its face stands out
function hug(x0,x1,yb,yt,s,off,thick,mat,g,uvs){yb=fnv(yb);yt=fnv(yt);const xs=stops(x1,x0,.045).reverse(),ny=14,A=[],B=[];for(const x of xs){const a=[],b=[],y0=yb(x),y1=yt(x);if(y1-y0<.012)continue;for(let j=0;j<=ny;j++){const y=lerp(y0,y1,j/ny),q=V(x,y,on3.z(x,y)),n=on3.n(x,y);a.push(V(q.x+n.x*off,q.y+n.y*off,s*(q.z+n.z*off)));b.push(V(q.x+n.x*(off-thick),q.y+n.y*(off-thick),s*(q.z+n.z*(off-thick))))}A.push(a);B.push(b)}
 const pos=[],q=oq(pos),N=A.length;for(let i=0;i<N-1;i++){for(let j=0;j<ny;j++)q(A[i][j],A[i+1][j],A[i][j+1],A[i+1][j+1],V(0,.05,s));q(A[i][0],B[i][0],A[i+1][0],B[i+1][0],V(0,-1,0));q(A[i][ny],A[i+1][ny],B[i][ny],B[i+1][ny],V(0,1,0))}for(const [i,d] of [[0,1],[N-1,-1]])for(let j=0;j<ny;j++)q(A[i][j],A[i][j+1],B[i][j],B[i][j+1],V(d,0,0));
 const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(pos,3));const u=[],k=uvs||.75;for(let i=0;i<pos.length;i+=3)u.push((pos[i]-x1)*k+.01,(pos[i+1]-.28)*k+.01);                                    // 1.3 m of picture, started at the plate's own edge: it never repeats across a plate
 h.setAttribute('uv',new T.Float32BufferAttribute(u,2));return add(new T.Mesh(crease(h,42),mat),g)}
// a flat sheet laid against the side at (x,y), turned by r, as close as its corners let it
function sheet(x,y,w,h,r,t,mat,g,s,gap){const n=hullN(V(x,y,sideSurf(x,y))),U=V(1,0,0).addScaledVector(n,-n.x).normalize(),W=n.clone().cross(U).normalize();if(W.y<0)W.negate();const c=Math.cos(r),q=Math.sin(r),u=U.clone().multiplyScalar(c).addScaledVector(W,q),v=W.clone().multiplyScalar(c).addScaledVector(U,-q),o=V(x,y,sideSurf(x,y)),at=(a,b,d)=>o.clone().addScaledVector(u,a).addScaledVector(v,b).addScaledVector(n,d);let d=.004;
 for(let i=-4;i<=4;i++)for(let j=-4;j<=4;j++){let k=0;while(k<40){const p=at(i/8*w,j/8*h,d);if(hull(p.x,p.y,p.z)>.003)break;d+=.004;k++}}
 const m=new T.Group(),z=n.clone();const X=u.clone(),Y=v.clone();if(s<0){X.z*=-1;Y.z*=-1;z.z*=-1;X.negate()}m.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(X,Y,z));const p=at(0,0,d+t/2+(gap||0));m.position.set(p.x,p.y,s*p.z);g.add(m);nudge(rbox(w,h,t,mat,0,0,0,m,0,0,0,.003));return m}
{const hosts=n=>{const d={};sides(s=>{const t=s<0?'L':'R';d['F'+t]=sub(pieces['Fender_F'+t].children[0],n+'_FenderF'+t);d['D'+t]=sub(pieces['Door_F'+t].children[0],n+'_DoorF'+t);d['Q'+t]=sub(pieces['Quarter_R'+t].children[0],n+'_Hip'+t)});return d},done=H=>parts.plate.push(Object.values(H).map(g=>bake(g,g.parent)));
 // where they go: in front of the door, the door, the hip right over the rear wheel
 const lowQ=x=>Math.max(x<P.ra-WR?.385:.320,archE(x,.045)),PAN=[['F',.990,.680,x=>Math.max(.320,archE(x,.045)),x=>.782],['D',.622,-.662,x=>.322,x=>.852],['Q',-.722,-1.985,lowQ,x=>lerp(.862,.905,smooth(-.75,-1.10,x))-.030*smooth(-1.70,-1.98,x)]];
 let H=hosts('Plate_T1'),L=LOOK[1];
 sides(s=>{const t=s<0?'L':'R';[['D',.300,.585,.610,.440,.020,L.sheet],['D',-.355,.600,.560,.470,-.030,s<0?L.beam:L.sheet],['Q',-.880,.600,.300,.430,.035,L.sheet],['F',.835,.565,.270,.390,-.030,s<0?L.sheet:L.beam]].forEach(([k,x,y,w,h,r,m])=>{const g=sheet(x,y,w,h,r,.011,m,H[k+t],s,0),e=.055,z=.0055,W=[],B=[];
   for(const d of [1,-1]){bar(V(-w/2+e,-d*(h/2-e),z+.004+(d>0?0:.006)),V(w/2-e,d*(h/2-e),z+.004+(d>0?0:.006)),.036,.009,m===L.beam?M.prust:L.beam,g,V(0,0,1))}
   for(const [i,j] of [[-1,-1],[1,-1],[-1,1],[1,1]]){B.push([V(i*(w/2-.026),j*(h/2-.026),z+.003),V(0,0,1)]);weld(V(i*(w/2-e-.01),j*(h/2-e+.012),z+.012),V(i*(w/2-e+.022),j*(h/2-e-.008),z+.012),W)}inst(W,BEAD,M.weld,g);studs(B,BOLT,L.fast,g)})});done(H);
 // T2: clean steel cut to the shape, one neat weld all along both ends, the gills cut out again
 H=hosts('Plate_T2');L=LOOK[2];
 sides(s=>{const t=s<0?'L':'R';PAN.forEach(([k,a,b,yb,yt])=>{on3=OVER[k];const g=H[k+t],W=[];hug(a,b,yb,yt,s,.011,.012,L.sheet,g);for(const x of [a-.006,b+.006])for(let y=yb(x)+.012;y<yt(x)-.010;y+=.0075){const [p]=onSide(x,y,s,.013);W.push([p.x,p.y,p.z])}if(k==='F')for(let i=0;i<3;i++)hug(.900-i*.066,.866-i*.066,x=>.470,x=>.700,s,.0135,.004,M.gap,g);if(k==='D')hug(.560,-.600,x=>foldY(x)-.012,x=>foldY(x)+.012,s,.0165,.007,L.beam,g);inst(W,BEAD,M.weld,g)})});done(H);
 // T3: olive plate, a second layer over the lower half, rows of rivets
 H=hosts('Plate_T3');L=LOOK[3];
 sides(s=>{const t=s<0?'L':'R';PAN.forEach(([k,a,b,yb,yt])=>{on3=OVER[k];const g=H[k+t],B=[],put=(x,y,o)=>B.push(onSide(x,y,s,o));hug(a,b,yb,yt,s,.013,.016,L.sheet,g);const n=Math.max(3,Math.round((a-b)/.105));for(let i=0;i<=n;i++){const x=lerp(a-.026,b+.026,i/n);put(x,yt(x)-.026,.014);if(yt(x)-yb(x)>.12)put(x,yb(x)+.026,k==='F'||yb(x)>.5?.014:.029)}
   if(k!=='F'){const y2=x=>Math.max(yb(x)+.02,.575);hug(k==='D'?a-.020:-.742,k==='D'?b+.020:-1.022,x=>yb(x)+.004,y2,s,.029,.016,L.sheet,g);const c=k==='D'?a-.046:-.768,e=k==='D'?b+.046:-1.000,m=k==='D'?11:3;for(let i=0;i<=m;i++)put(lerp(c,e,i/m),.550,.029)}else for(let i=0;i<4;i++){const y=.420+i*.075;hug(.935,.735,x=>y,x=>y+.034,s,.026,.014,L.beam,g)}
   studs(B,RIV,L.fast,g)})});done(H);
 // T4: flush composite, a red stripe under the crease that runs through all three, aluminium bolts in the corners and an edge along the bottom
 H=hosts('Plate_T4');L=LOOK[4];
 sides(s=>{const t=s<0?'L':'R';PAN.forEach(([k,a,b,yb,yt])=>{on3=OVER[k];const g=H[k+t],B=[],put=(x,y)=>B.push(onSide(x,y,s,.017));hug(a,b,yb,yt,s,.016,.020,L.sheet,g);const sy=x=>Math.max(foldY(x)-.050,yb(x)+.020);hug(a-.010,b+.010,x=>sy(x),x=>Math.min(sy(x)+.022,yt(x)-.008),s,.0195,.005,M.acc,g);
   for(const [x,y] of [[a-.030,yb(a-.03)+.030],[b+.030,yb(b+.03)+.030],[a-.030,yt(a-.03)-.030],[b+.030,yt(b+.03)-.030]])put(x,y);if(k==='D'){put(0,yt(0)-.030);put(0,yb(0)+.030);hug(a-.012,b+.012,x=>yb(x)-.004,x=>yb(x)+.014,s,.0215,.010,L.beam,g)}studs(B,BOLT,L.fast,g)})});done(H)}

// the door's own handle would stick out through the plates: they get a grab handle instead
const knobs=[];sides(s=>{const t=s<0?'L':'R',D=pieces['Door_F'+t].children[0];D.children.forEach(o=>{if(o.isMesh&&Math.abs(o.position.x+.50)<.002&&Math.abs(o.position.y-.66)<.02)knobs.push(o)});on3=OVER.D;
 for(let i=1;i<5;i++){const g=sub(D,'Plate_T'+i+'_Grab'+t),L=LOOK[i],o=[0,.030,.018,.022,.022][i],P2=(x,y,h)=>onSide(x,y,s,h)[0],y=.650;if(i===1)pipe([P2(-.560,y-.014,o-.02),P2(-.548,y,o+.030),P2(-.440,y+.010,o+.032),P2(-.425,y+.006,o-.02)],.0075,L.pipe,g,.02);else if(i===4){const n=onSide(-.50,y,s,0)[1];bar(P2(-.565,y,o+.022),P2(-.435,y,o+.022),.020,.009,L.beam,g,n);for(const x of [-.555,-.445])rod(P2(x,y,o-.012),P2(x,y,o+.020),.006,L.beam,g,10)}
  else{rod(P2(-.565,y,o+.028),P2(-.435,y,o+.028),.0085,i===2?L.pipe:L.beam,g,12);for(const x of [-.555,-.445])rod(P2(x,y,o-.010),P2(x,y,o+.028),.0075,i===2?L.pipe:L.beam,g,10)}parts.plate[i].push(bake(g,D))}});

/* ---------- 3. window guards: over the windshield (it stops short of the top bar, where his partner's hand rests), a full one on the driver's door, and a low one on his partner's side, set out on the door so he can lean and duck behind it ---------- */
{const side={L:[[.330,.905],[.070,1.222],[-.560,1.205],[-.640,.900]],R:[[.330,.905],[.228,1.024],[-.550,1.024],[-.640,.900]]};
 for(let t=1;t<=4;t++){const fm=[0,M.rust,M.dsteel,M.olive,M.alu][t],off=t===4?.022:.026,out=[],W=sub(body,'Win_T'+t+'_ws'),nu=22,nv=8,lo=.075,hi=.865,sm=.955,at=(i,j)=>{const s=lerp(-sm,sm,i/nu),k=lerp(lo,hi,j/nv),q=glassAt(s,k),n=glassAt(s+.01,k).sub(glassAt(s-.01,k)).cross(glassAt(s,k+.01).sub(glassAt(s,k-.01))).normalize();if(n.x<0)n.negate();return [q.addScaledVector(n,off),n]};
  {const g=Array.from({length:nu+1},(_,i)=>Array.from({length:nv+1},(_,j)=>at(i,j))),pos=[],nor=[],uv=[],ix=[];const len=[0];for(let j=1;j<=nv;j++)len.push(len[j-1]+g[nu/2][j][0].distanceTo(g[nu/2][j-1][0]));g.forEach((r,i)=>r.forEach(([q,n],j)=>{pos.push(q.x,q.y,q.z);nor.push(n.x,n.y,n.z);uv.push(q.z,len[j])}));for(let i=0;i<nu;i++)for(let j=0;j<nv;j++){const a=i*(nv+1)+j,b=a+nv+1;ix.push(a,b,a+1,b,b+1,a+1)}
   const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(pos,3));h.setAttribute('normal',new T.Float32BufferAttribute(nor,3));h.setAttribute('uv',new T.Float32BufferAttribute(uv,2));h.setIndex(ix);const m=new T.Mesh(h,GM[t]);m.castShadow=t<4;m.renderOrder=t===4?3:1;W.add(m);
   const run=(l,w)=>lath(l.map(([q,n])=>q.clone().addScaledVector(n,.003)),l.map(e=>e[1]),w,.010,fm,W);run([...g.map(r=>r[0]),...g[nu].slice(1),...g.map(r=>r[nv]).reverse().slice(1),...g[0].slice(0,nv).reverse()],.024);if(t===1||t===3)run(g[nu/2],.020);
   const B=[];for(const i of [0,nu/2,nu])for(const j of [0,nv])B.push([g[i][j][0].clone().addScaledVector(g[i][j][1],.008),g[i][j][1]]);studs(B,t===3?RIV:BOLT,LOOK[t].fast,W);sides(s=>{const [q,n]=at(s<0?1:nu-1,0);bar(q.clone(),q.clone().add(V(.055,-.050,0)),.030,.010,fm,W,V(.6,.6,0))})}
  out.push(bake(W,body));
  sides(s=>{const k=s<0?'L':'R',host=pieces['Door_F'+k].children[0],G=sub(host,'Win_T'+t+'_d'+k),z=s<0?(x,y)=>rim(x)-.020-Math.max(0,y-.885)*.14:(x,y)=>rim(x)+.072-Math.max(0,y-.885)*.08,c=side[k].map(([x,y])=>V(x,y,s*z(x,y))),n=V(0,.14,s).normalize(),pos=[],uv=[],nx=10,ix=[];for(let i=0;i<=nx;i++)for(let j=0;j<=1;j++){const a=c[0].clone().lerp(c[3],i/nx),b=c[1].clone().lerp(c[2],i/nx),q=j?b:a;q.z=s*z(q.x,q.y);pos.push(q.x,q.y,q.z);uv.push(q.x,q.y)}for(let i=0;i<nx;i++)ix.push(i*2,i*2+2,i*2+1,i*2+2,i*2+3,i*2+1);
   const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(pos,3));h.setAttribute('uv',new T.Float32BufferAttribute(uv,2));h.setIndex(ix);h.computeVertexNormals();const m=new T.Mesh(h,GM[t]);m.castShadow=t<4;m.renderOrder=t===4?3:1;G.add(m);
   const P0=(i,j)=>V(pos[(i*2+j)*3],pos[(i*2+j)*3+1],pos[(i*2+j)*3+2]);{const l=[];for(let i=0;i<=nx;i++)l.push(P0(i,0));for(let i=nx;i>=0;i--)l.push(P0(i,1));l.push(P0(0,0));lath(l,n,.022,.010,fm,G)}if(t===1)bar(P0(0,0).lerp(P0(0,1),.1),P0(nx,1),.018,.008,M.rust,G,n);if(t===4)lath(Array.from({length:nx+1},(_,i)=>P0(i,0).lerp(P0(i,1),.16)),n,.014,.012,M.acc,G);
   for(const x of [.22,-.14,-.52]){const y=s<0?topY(x,rim(x))-.055:topY(x,z(x,.885))-.008;bar(V(x,y,s<0?s*(rim(x)-.024):s*z(x,y)),V(x,y+(s<0?.130:.085),s*z(x,y+.10)),.028,.008,fm,G,V(0,0,s));if(s>0)rbox(.050,.008,.044,fm,x,y+.010,s*z(x,y),G,0,0,0,.002)}const B=[];for(const i of [0,3,7,nx])for(const j of [0,1])B.push([P0(i,j).addScaledVector(n,.007),n]);studs(B,t===3?RIV:BOLT,LOOK[t].fast,G);out.push(bake(G,host))});
  parts.win.push(out)}
}

/* ---------- 4. front end: the first car's own four, squeezed to this low nose and bent back round it ---------- */
const NOSEBOW=.235,bendN=z=>-NOSEBOW*(z/.75)**2,slopeN=z=>-2*NOSEBOW*z/.5625;
{const m=sub(body,'Front_Mount');m.position.set(0,.099,0);m.scale.set(1,.78,.93);frontEnds(m).forEach((g,i)=>{if(!g)return;g.position.x=[0,-.312,-.245,-.300,-.262][i];parts.front.push(bake(g,body,bendN,slopeN))});body.remove(m)}
// all of them hide the blinkers of the pop-up nose, which sit in its grille. So each brings a pair of its own, in its own style, that shows with that nose and flashes with the rest. (The fixed headlights carry theirs inside, in plain sight.)
const frontLamps=[null];
{const rc=new T.Raycaster();body.updateMatrixWorld(true);const face=(g,y,z)=>{rc.set(V(3.4,y,z).applyMatrix4(body.matrixWorld),V(-1,0,0));const h=rc.intersectObject(g,true)[0];return h?body.worldToLocal(h.point.clone()):V(2.4,y,z)};
 [[.448,.702],[.462,.652],[.520,.664],[.552,.640]].forEach(([y,z],i)=>{const t=i+1,L=LOOK[t],G=sub(body,'Front_T'+t+'_Blinkers'),a=face(parts.front[t],y,z),n=face(parts.front[t],y+.016,z).sub(a).cross(face(parts.front[t],y,z+.016).sub(a)).normalize();if(n.x<0)n.negate();
  sides(s=>{const q=sub(G),N=V(n.x,n.y,s*n.z);q.position.set(a.x,a.y,s*a.z);q.quaternion.setFromUnitVectors(V(1,0,0),N);
   if(t===1){cyl(.031,.034,.012,M.rust,.002,0,0,q,'x',20);cyl(.022,.026,.014,M.blink,.013,0,0,q,'x',20);bar(V(.018,-.034,0),V(.018,.034,0),.006,.003,M.prust,q,V(1,0,0))}
   if(t===2){rbox(.012,.044,.088,M.black,.002,0,0,q,0,0,0,.004);rbox(.010,.028,.070,M.blink,.008,0,0,q,0,0,0,.003)}
   if(t===3){cyl(.035,.037,.014,L.beam,.003,0,0,q,'x',22);cyl(.024,.028,.016,M.blink,.014,0,0,q,'x',22);for(const k of [-.010,.010])rbox(.004,.066,.005,M.dsteel,.025,0,k,q,0,0,0,.001)}
   if(t===4){rbox(.008,.026,.142,L.beam,.001,0,0,q,0,0,0,.003);rbox(.008,.013,.128,M.blink,.005,0,0,q,0,0,0,.002)}
   const m=new T.Sprite(new T.SpriteMaterial({map:HALO[0].material.map,color:0xff6a10,transparent:true,opacity:0,blending:T.AdditiveBlending,depthWrite:false,fog:false,toneMapped:false}));m.position.set(a.x,a.y,s*a.z).addScaledVector(N,.11);m.scale.set(.40,.40,1);m.visible=false;m.name='Halo';m.userData={nose:1,front:t};body.add(m);HALO.push(m)});
  frontLamps.push(G)})}
// after blinkPose(): of the pop-up nose's glows only the pair you can see is lit
const haloPick=()=>{for(const m of HALO){const n=m.userData.nose;if(n===1&&((m.userData.front||0)!==state.front||state.d_bumpF===2)||n===undefined&&state.d_bumpR===2)m.visible=false}};      // nor one whose lamp was torn off
/* ---------- headlight guns: the lamps are sealed under glass, so each gun sits in a blister on the nose, just inside its lamp ---------- */
const NOSE_GUN={x:2.215,z:.362,k:.86},podN=sub(body,'Nose_Mount');
{const {x,z,k}=NOSE_GUN,y=topY(x,z)+.074;podN.scale.setScalar(k);podN.position.set(x-2.712*k,y-NGY*k,0);noseGuns(podN);sides(s=>{const o=NG[s<0?'L':'R'].n;o.position.z=s*z/k;o.userData.base.z=s*z/k;o.children[0].position.z=-s*NGZ;});
 const g=sub(body,'Nose_Pods'),X=[x-.004,x-.05,x-.13,x-.21,x-.29,x-.36],W=[.070,.072,.074,.072,.064,.044],top=[y+.066,y+.068,y+.062,y+.044,y+.022,-1];
 sides(s=>{const rows=X.map((a,i)=>{const w=W[i],h=i===5?topY(a,z)+.002:Math.max(top[i],topY(a,z)+.004),l=[];for(let j=0;j<=16;j++){const f=j/16*PI,cx=-Math.cos(f),sy=Math.sin(f),q=Math.sign(cx)*Math.abs(cx)**.45,r=sy**.45,zz=z+q*w,b=topY(a,zz)-.010;l.push(V(a,lerp(b,h,r),zz))}return l});
  const pos=[],q4=oq(pos);for(let i=0;i<rows.length-1;i++)for(let j=0;j<16;j++){const c=rows[i][j].clone().add(rows[i+1][j+1]).multiplyScalar(.5).sub(V((X[i]+X[i+1])/2,y-.04,z));const f=v=>V(v.x,v.y,s*v.z);c.z*=s;q4(f(rows[i][j]),f(rows[i+1][j]),f(rows[i][j+1]),f(rows[i+1][j+1]),c)}const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(pos,3));h.setAttribute('uv',new T.Float32BufferAttribute(new Float32Array(pos.length/3*2),2));add(new T.Mesh(crease(h,40),SKIN),g).name='Pod_'+(s<0?'L':'R')})}
const pods=body.getObjectByName('Nose_Pods');

/* ---------- 5. rockets: the first car's launchers, in the room that was left for them under the chin ---------- */
const rockets=rocketMount(body,{tip:P.rocket.tip,top:P.rocket.top,long:P.rocket.long,plate:-.20,lip:-.012,tilt:-.32,up:.06});

/* ---------- 6. engine: what each one does to the hood. Same four as the first car, a size smaller so they do not hide the road. The scoop is part of the hood; the shaker and the blower stand on the engine and come through it, so they stay when the hood is gone ---------- */
const ENG=engines(body,.035,-.010,.80);             // the engines themselves, behind the front axle: hidden until the hood is open (under.js)
{const H=pieces.Hood.children[0],x0=1.215,th=Math.atan2(topY(1.42,0)-topY(1.00,0),.42),frame=(p,n)=>{const g=sub(p,n),q=sub(g);q.position.set(x0,topY(x0,0),0);q.rotation.z=th;return [g,q]},trims=[];
 for(let t=1;t<=4;t++)trims.push(frame(H,'Hood_T'+t+'_Trim'));
 {const [,q]=trims[1];ext(shp([[-.330,-.020],[.250,-.030],[.262,.030],[.235,.070],[.120,.078],[-.120,.040]]),.400,SKIN,0,.020,q);rbox(.012,.044,.330,M.black,.268,.022,0,q,0,0,-.10,.005);for(const z of [-.08,.08])rbox(.030,.040,.010,M.satin,.262,.022,z,q,0,0,0,.002)}
 const trim=(q,a,b,w)=>{sides(s=>bar(V(a,.011,s*w),V(b,.011,s*w),.022,.011,M.black,q,V(0,1,0)));for(const x of [a,b])bar(V(x,.011,-w),V(x,.011,w),.022,.011,M.black,q,V(0,1,0))};trim(trims[2][1],-.330,.315,.245);trim(trims[3][1],-.300,.300,.200);
 const [g3,q3]=frame(body,'Engine_T3_Top');ext(shp([[-.280,.010],[.255,.010],[.262,.108],[.225,.124],[-.210,.062]]),.400,M.satin,0,.018,q3);sides(s=>rbox(.012,.062,.145,M.chrome,.272,.066,s*.095,q3,0,0,0,.004));for(const z of [-.12,0,.12])cyl(.013,.013,.016,M.chrome,-.02,.106,z,q3,null,12);rbox(.420,.010,.018,M.chrome,-.010,.094,0,q3,0,0,.135,.003);rbox(.52,.050,.38,M.satin,-.010,-.012,0,q3,0,0,0,.012);
 const [g4,q4]=frame(body,'Engine_T4_Top');{const e=sub(q4);e.rotation.z=-th*.75;rbox(.410,.150,.245,M.alu,-.020,.090,0,e,0,0,0,.022);for(let i=0;i<7;i++)rbox(.010,.160,.255,M.chrome,-.185+i*.055,.090,0,e,0,0,0,.004);cyl(.064,.064,.040,M.chrome,.205,.105,0,e,'x',28);cyl(.026,.026,.050,M.dsteel,.212,.105,0,e,'x',16);bar(V(.222,.105,.036),V(.262,-.070,.036),.060,.014,M.black,e,V(0,0,1));rbox(.270,.082,.200,M.chrome,-.030,.205,0,e,0,0,0,.016);for(const x of [-.090,.030])rbox(.084,.012,.142,M.black,x,.248,0,e,0,0,0,.004);rbox(.012,.040,.150,M.black,.108,.212,0,e,0,0,0,.004);sides(s=>rod(V(-.150,.150,s*.112),V(-.150,.245,s*.060),.006,M.steel,e,8));rbox(.400,.090,.220,M.alu,-.020,-.022,0,e,0,0,0,.012)}
 const top=[null,null,bake(g3,body),bake(g4,body)];
 trims.forEach(([g],t)=>parts.engine.push([bake(g,H),H.children.find(o=>o.name==='Hood_T'+(t+1)),top[t]].filter(Boolean)))}

/* ---------- 7. gas tank: a racing cap where the flap was; the fuel cell stands against the front wall of the trunk ---------- */
{const Q=pieces.Quarter_RL.children[0],c=[-1.235,-.800],q=V(c[0],topY(c[0],.800),c[1]),n=hullN(q),cap=(g,m,r)=>{const o=sub(g);o.position.copy(q);o.quaternion.setFromUnitVectors(V(0,0,1),n);lathe([[r*1.28,-.006],[r*1.28,.004],[r*1.20,.010],[r*1.02,.011]],M.alu,o,40);inst(Array.from({length:8},(_,i)=>{const a=i/8*PI*2+.2;return [Math.cos(a)*r*1.14,Math.sin(a)*r*1.14,.0125]}),new T.CylinderGeometry(.0042,.0042,.005,6).rotateX(PI/2),M.steel,o);lathe([[r,.004],[r,.024],[r*.93,.030],[.001,.032]],m,o,40);rbox(r*1.5,.016,.012,m===M.chromeD?M.alu:M.chrome,0,0,.036,o,0,0,.6,.004);cyl(.007,.007,.036,M.steel,-r*1.02,0,.018,o,'x',10)};
 parts.tank.push(Q.children.find(o=>o.name==='Fuel_Stock'));let g=sub(Q,'Fuel_BigTank');cap(g,M.chromeD,.052);parts.tank.push(bake(g,Q));
 g=sub(Q,'Fuel_Cell_Cap');cap(g,M.mgRed,.046);const a=bake(g,Q);g=sub(body,'Fuel_Cell');{const x=-1.545,y=TRUNK.floor+.178;rbox(.140,.330,.900,M.alu,x,y,0,g,0,0,0,.014);for(const z of [-.30,0,.30])rbox(.148,.338,.026,M.brushed,x,y,z,g,0,0,0,.004);cyl(.046,.046,.014,M.dsteel,x,y+.168,-.150,g,null,20);cyl(.030,.030,.016,M.mgRed,x,y+.180,-.150,g,null,18);rbox(.004,.070,.150,M.acc,x-.072,y+.040,.150,g,0,0,0,.001);tube([V(x,y+.190,-.300),V(x+.010,y+.235,-.420),V(x+.080,y+.200,-.545),V(x+.200,y+.190,-.585)],.013,M.steel,g,false,30)}parts.tank.push([a,bake(g,body)])}

/* ---------- 8. the wing. It stands on the trunk lid and opens with it. Behind him it takes away the closest metre or so, no more ---------- */
// the blade's cross-section, nose up front: c long, t thick, a = how far it is tipped down at the front so the air presses the car down
function foil(c,t,a,cam){const U=[],D=[],n=14;for(let i=0;i<=n;i++){const x=(1-Math.cos(i/n*PI))/2,h=t*(1.485*Math.sqrt(x)-.63*x-1.758*x*x+1.4215*x**3-.5075*x**4),m=-cam*4*x*(1-x);U.push([x,m+h]);D.push([x,m-h])}const P0=[...U,...D.slice(1,-1).reverse()],s=Math.sin(a),k=Math.cos(a);return P0.map(([x,y])=>{const X=(.5-x)*c,Y=y*c;return [X*k-Y*s*-1,Y*k-X*s]})}
const signT=cvs(1536,320,(g,w,h)=>{g.fillStyle='#dedacb';g.fillRect(0,0,w,h);g.strokeStyle='#1b1b1a';g.lineWidth=11;const r=34;g.beginPath();g.moveTo(16+r,16);g.arcTo(w-16,16,w-16,h-16,r);g.arcTo(w-16,h-16,16,h-16,r);g.arcTo(16,h-16,16,16,r);g.arcTo(16,16,w-16,16,r);g.stroke();
 g.fillStyle='#1b1b1a';g.textAlign='center';g.textBaseline='middle';g.font='600 118px Oswald, "Arial Narrow", sans-serif';g.fillText('SLOWER TRAFFIC KEEP RIGHT',w/2,h/2+6,w-120);blot(g,w,h,'#b9b19a',60,30,.22);blot(g,w,h,'#7a4420',26,16,.55);blot(g,w,h,'#4a2814',40,6,.7);
 for(const [x,y,q] of [[262,82,13],[905,236,12],[1330,96,14],[1190,250,11]]){g.fillStyle='#6b3a1c';g.beginPath();g.arc(x,y,q*1.9,0,7);g.fill();g.fillStyle='#8d8a80';g.beginPath();g.arc(x,y,q*1.35,0,7);g.fill();g.fillStyle='#0c0b0a';g.beginPath();g.arc(x,y,q,0,7);g.fill()}
 for(const [x,l] of [[262,120],[905,70],[1330,150],[60,180],[1480,150]]){const q=g.createLinearGradient(0,90,0,90+l);q.addColorStop(0,'rgba(110,56,24,.45)');q.addColorStop(1,'rgba(110,56,24,0)');g.fillStyle=q;g.fillRect(x-7,90,14,l)}});
{const X=-2.215,foot=(x,z)=>topY(x,z),blade=(o,w,m,x,y,g,b)=>{const q=ext(shp(o),w,m,0,b===undefined?.002:b,g);q.position.set(x,y,0);return q};
 // T1 Scavenged: a road sign off the shoulder, face up, on one bent pipe and one piece of angle iron. Not quite level
 let g=sub(lid,'Wing_T1'),L=LOOK[1],w=[],b=[];
 {const y=1.205,S=sub(g);S.position.set(X-.010,y,.012);S.rotation.set(.030,0,.105);const wd=1.500,ch=.300;rbox(ch,.0050,wd,L.sheet,0,0,0,S,0,0,0,.002);const f=new T.PlaneGeometry(wd-.006,ch-.006);f.rotateX(-PI/2);f.rotateY(-PI/2);mesh(f,cl(std({map:signT,roughness:.62,metalness:.15})),S,0,.0036,0);
  const c=rbox(.110,.0045,.085,L.sheet,-.128,.010,wd/2-.036,S,.55,0,.30,.002);for(const x of [-.085,.085])rbox(.030,.018,wd-.24,L.beam,x,-.0115,0,S,0,0,0,.003);S.updateWorldMatrix(true,false);for(const [x,z] of [[-.085,.42],[.085,.42],[-.085,-.42],[.085,-.42],[.085,0]])b.push([S.localToWorld(V(x,.005,z)),V(0,1,0)]);
  const p=[top3(-2.110,.430,-.01),V(-2.125,1.110,.440),V(-2.165,1.190,.438)];pipe(p,.0165,L.pipe,g,.05);pipe([top3(-2.215,.415,-.01),V(-2.255,1.100,.425),V(-2.290,1.180,.430)],.0150,L.pipe,g,.05);bar(V(-2.120,1.040,.436),V(-2.245,1.085,.424),.022,.007,L.beam,g,V(0,0,1));
  bar(top3(-2.090,-.425,-.01),V(-2.130,1.215,-.420),.044,.007,L.beam,g,V(0,0,1));bar(top3(-2.090,-.4445,-.01),V(-2.130,1.215,-.4395),.007,.040,L.beam,g,V(0,0,1));bar(top3(-2.235,-.425,-.01),V(-2.290,1.195,-.420),.036,.007,L.beam,g,V(0,0,1));bar(V(-2.105,1.150,-.415),V(-2.262,1.055,-.417),.026,.007,M.prust,g,V(0,0,1));
  rod(top3(-2.150,.05,-.005),V(-2.190,1.190,-.300),.0035,M.steel,g,6);rod(top3(-2.150,.05,-.005),V(-2.190,1.190,.320),.0035,M.steel,g,6);
  for(const [x,z] of [[-2.110,.430],[-2.215,.415],[-2.090,-.430],[-2.235,-.425]]){const h=foot(x,z);rbox(.064,.007,.064,L.beam,x,h+.003,z,g,0,.2,0,.002);b.push([V(x+.022,h+.009,z+.020),V(0,1,0)],[V(x-.022,h+.009,z-.020),V(0,1,0)]);for(let i=0;i<7;i++){const a=i/7*PI*2;w.push([x+Math.cos(a)*.020,h+.010,z+Math.sin(a)*.020])}}
  g.updateMatrixWorld(true);const iv=new T.Matrix4().copy(g.matrixWorld).invert();b.forEach(e=>{if(e[0].y>1.15)e[0].applyMatrix4(iv)});inst(w,BEAD,M.weld,g);studs(b,BOLT,L.fast,g)}
 parts.wing.push(bake(g,lid));
 // T2 Garage-built: a clean brushed blade on two cut uprights with holes in them, flat end plates, a black tube between the feet
 const strut=(x,z,h,m,t,o,g)=>{const S=shp(o);const y0=foot(x,z)-.006;(o.holes||[]).forEach(([a,c,r])=>S.holes.push(new T.Path().absarc(a,c,r,0,PI*2,true)));const q=ext(S,t,m,z,.0015,g);q.position.set(x,y0,0);return q};
 g=sub(lid,'Wing_T2');L=LOOK[2];w=[];b=[];
 {const y=1.262;blade(foil(.265,.105,.105,.030),1.560,L.sheet,X-.030,y,g,.0015);sides(s=>{const o=[[.075,-.004],[-.105,-.004],[-.125,.030],[-.108,y-foot(-2.17,.43)-.020],[.058,y-foot(-2.17,.43)+.004],[.030,.120]];o.holes=[[-.034,.060,.028],[-.034,.128,.022],[-.034,.186,.016]];strut(-2.170,s*.430,0,L.sheet,.010,o,g);rbox(.215,.008,.070,L.beam,-2.185,foot(-2.185,.43)+.003,s*.430,g,0,0,Math.atan2(foot(-2.09,.43)-foot(-2.28,.43),.19),.002);for(const x of [-2.10,-2.27])for(const d of [-.022,.022])b.push([V(x,foot(x,.43)+.008,s*(.430+d)),V(0,1,0)]);for(let i=0;i<=22;i++){const x=lerp(-2.095,-2.275,i/22);w.push([x,foot(x,.43)+.010,s*(.430+.0075)])}
   const e=ext(shp([[.150,-.070],[-.165,-.075],[-.175,.055],[-.120,.082],[.110,.050]]),.006,L.sheet,s*.784,.0012,g);e.position.set(X-.030,y,0);for(const q of [[.070,.004],[-.070,-.012]])b.push([V(X-.030+q[0],y+q[1],s*.7885),V(0,0,s)])});
  rod(V(-2.165,1.060,-.430),V(-2.165,1.060,.430),.0125,L.pipe,g,14);inst(w,BEAD,M.weld,g);studs(b,BOLT,L.fast,g)}
 parts.wing.push(bake(g,lid));
 // T3 Convoy: olive plate in two layers with rivets, thick uprights, spiked end plates and louvres under the blade
 g=sub(lid,'Wing_T3');L=LOOK[3];b=[];
 {const y=1.232,a=.12,P0=sub(g);P0.position.set(X-.025,y,0);P0.rotation.z=a;rbox(.290,.018,1.560,L.sheet,0,0,0,P0,0,0,0,.004);rbox(.170,.016,1.480,L.sheet,.034,.015,0,P0,0,0,0,.004);rbox(.030,.034,1.560,L.beam,-.142,.006,0,P0,0,0,.35,.005);for(let k=0;k<3;k++)rbox(.060,.006,.700,L.beam,.075-k*.075,-.034,0,P0,0,0,-.55,.002);
  const r=[];for(let i=0;i<=12;i++){const z=lerp(-.700,.700,i/12);r.push([V(.105,.024,z),V(0,1,0)],[V(-.036,.024,z),V(0,1,0)])}for(let i=0;i<=8;i++)r.push([V(-.110,.010,lerp(-.740,.740,i/8)),V(0,1,0)]);studs(r,RIV,L.fast,P0);
  sides(s=>{const e=ext(shp([[.165,-.110],[-.150,-.110],[-.205,.010],[-.170,.095],[.080,.072],[.165,.020]]),.012,L.sheet,s*.790,.002,g);e.position.set(X-.025,y,0);for(const q of [[.120,-.080],[-.120,-.080],[-.150,.060],[.070,.045]])b.push([V(X-.025+q[0],y+q[1],s*.798),V(0,0,s)]);
   const cone=new T.ConeGeometry(.022,.120,10).rotateX(PI/2);studs([[.085,-.030],[-.030,-.020],[-.130,-.010]].map(([x,h])=>[V(X-.025+x,y+h,s*.852),V(-.18,.16,s).normalize()]),cone,M.steel,g);studs([.250,.550].map(z=>[V(X-.225,y+.032,s*z),V(-.93,.30,0).normalize()]),cone,M.steel,g);
   for(const x of [-2.125,-2.250])bar(V(x+.02,foot(x,.42)-.004,s*.420),V(x-.015,y-.010,s*.445),.062,.016,L.beam,g,V(0,0,1));bar(V(-2.105,foot(-2.1,.42)+.03,s*.424),V(-2.262,y-.050,s*.440),.040,.012,L.beam,g,V(0,0,1));rbox(.230,.012,.100,L.beam,-2.185,foot(-2.185,.42)+.004,s*.420,g,0,0,Math.atan2(foot(-2.09,.42)-foot(-2.28,.42),.19),.003);for(const x of [-2.095,-2.275])for(const d of [-.034,.034])b.push([V(x,foot(x,.42)+.012,s*(.420+d)),V(0,1,0)])});studs(b,RIV,L.fast,g)}
 parts.wing.push(bake(g,lid));
 // T4 Modern: a composite blade with a second one behind it, hung from above on two aluminium necks, tall end plates with the red stripe, a brake light along the back
 g=sub(lid,'Wing_T4');L=LOOK[4];b=[];
 {const y=1.256,x=X-.015;blade(foil(.250,.100,.085,.034),1.640,L.sheet,x,y,g,.0015);blade(foil(.105,.095,.42,.030),1.640,L.sheet,x-.182,y+.062,g,.001);sides(s=>{const h=foot(-2.10,.40),e0=y-h,o=[[.075,-.004],[.060,.070],[.049,.170],[.046,e0-.010],[.030,e0+.050],[-.012,e0+.080],[-.075,e0+.084],[-.140,e0+.070],[-.168,e0+.030],[-.172,e0-.004],[-.088,e0-.006],[-.082,e0+.030],[-.034,e0+.044],[-.002,e0+.022],[.006,e0-.020],[.002,.170],[-.022,.070],[-.045,-.004]];const q=ext(shp(o),.011,L.beam,s*.400,.0018,g);q.position.set(-2.075,h-.002,0);
   rbox(.190,.010,.080,L.beam,-2.075,foot(-2.075,.40)+.003,s*.400,g,0,0,Math.atan2(foot(-2.0,.40)-foot(-2.15,.40),.15),.003);for(const a of [-2.005,-2.145])for(const d of [-.026,.026])b.push([V(a,foot(a,.40)+.010,s*(.400+d)),V(0,1,0)]);for(const [a,c] of [[-2.180,.052],[-2.222,.030]])b.push([V(a,y+c,s*.4075),V(0,0,s)]);
   const e=ext(shp([[.150,-.105],[-.190,-.115],[-.252,-.060],[-.252,.104],[-.220,.124],[.055,.062],[.150,.006]]),.010,L.sheet,s*.826,.002,g);e.position.set(x,y,0);const st=[[.140,-.012],[.045,.036],[-.230,.092]];sides(k=>lath(st.map(([a,c])=>V(x+a,y+c,s*.826+k*.0068)),V(0,0,k),.017,.003,M.acc,g));bar(V(x+.148,y-.106,s*.826),V(x-.190,y-.116,s*.826),.016,.010,L.beam,g,V(0,1,0));for(const q of [[.080,-.060],[-.120,-.070],[-.215,-.020]])b.push([V(x+q[0],y+q[1],s*.8335),V(0,0,s)])});
  rbox(.010,.013,.700,M.tail2,x-.2325,y+.0845,0,g,0,0,-.42,.003);studs(b,BOLT,L.fast,g)}
 parts.wing.push(bake(g,lid));
}

/* ---------- 9. what stands up from the car, seen from above: how high each tier is at every place, two centimetres apart. He lifts the barrel over it ---------- */
const TOPS={},TX=-2.70,TZ=-1.10,TS=.02,TNX=260,TNZ=110;
function tops(slot,t){const k=slot+t;if(TOPS[k])return TOPS[k];const G=new Float32Array(TNX*TNZ),a=V(0,0,0),b=V(0,0,0),c=V(0,0,0);body.updateMatrixWorld(true);const inv=new T.Matrix4().copy(body.matrixWorld).invert(),mx=new T.Matrix4(),put=(x,y,z)=>{const i=Math.floor((x-TX)/TS),j=Math.floor((z-TZ)/TS);if(i>=0&&j>=0&&i<TNX&&j<TNZ&&y>G[i*TNZ+j])G[i*TNZ+j]=y};
 [].concat(parts[slot][t]||[]).filter(g=>!/^Hood_T\d$/.test(g.name)).forEach(g=>g.traverse(m=>{if(!m.isMesh)return;mx.multiplyMatrices(inv,m.matrixWorld);const p=m.geometry.attributes.position;for(let i=0;i<p.count;i+=3){a.fromBufferAttribute(p,i).applyMatrix4(mx);b.fromBufferAttribute(p,i+1).applyMatrix4(mx);c.fromBufferAttribute(p,i+2).applyMatrix4(mx);const n=Math.min(90,Math.ceil(Math.max(Math.hypot(a.x-b.x,a.z-b.z),Math.hypot(a.x-c.x,a.z-c.z),Math.hypot(b.x-c.x,b.z-c.z))/(TS*.9))+1);for(let u=0;u<=n;u++)for(let v=0;v<=n-u;v++){const q=u/n,r=v/n,s=1-q-r;put(a.x*s+b.x*q+c.x*r,a.y*s+b.y*q+c.y*r,a.z*s+b.z*q+c.z*r)}}}));return TOPS[k]=G}
const tallAt=(x,z)=>{const i=Math.floor((x-TX)/TS),j=Math.floor((z-TZ)/TS);if(i<0||j<0||i>=TNX||j>=TNZ)return 0;let h=0;for(const s of ['cage','win','wing','engine'])if(state[s]&&!(s==='wing'&&state.d_lid===2)){const y=tops(s,state[s])[i*TNZ+j];if(y>h)h=y}return h};

const lampsD=['L','R'].map(t=>body.getObjectByName('Driving_Lamp_'+t));
function fit(s){for(const k in parts)parts[k].forEach((l,i)=>[].concat(l||[]).forEach(o=>o.visible=i===s[k]));lampsD.forEach(o=>o.visible=!s.front);frontLamps.forEach((g,i)=>{if(g)g.visible=i===s.front&&s.nose===1});knobs.forEach(o=>o.visible=!s.plate);podN.visible=pods.visible=s.headgun>0;noseShow();rockets.fit(s.rocket,s.warhead)}
