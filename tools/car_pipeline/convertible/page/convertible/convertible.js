// The convertible: panels, lights, glass, cockpit, trunk, hitch. The surface the panels are cut from is hull.js. Everything it is built WITH is pickup/kit.js.
// Vehicle space, metres: x forward, y up, z toward the passenger side, ground at y 0. Headings: 0 = front, 90 = passenger side, 180 = rear.
// Rule kept from the first car: whatever moves or can come off is its own named node, pivoted where the real hinge is.

/* ---------- 1. the numbers ---------- */
const P={nose:2.462,tail:-2.460,fa:SIZE.axles[0],ra:SIZE.axles[1],half:1.014,floor:.245,sill:.222,skirt:.292,belt:.885,header:1.288,
 door:[.655,-.690],cutF:1.900,cutR:-2.020,pit:-.955,trunk:-1.430,          // panel lines along the car: door, front and rear bumper covers, back of the cockpit, front of the trunk lid
 seat:[-.420,.475,-.385],stand:[-.570,.395],plate:.262,                    // the driver's hips; where his partner stands and turns; the floor plate under his boots
 lamp:[[.505,.772],[.745,.772]],lampR:.084,                                 // the two round lights on each side: how far out, how high; how big
 ball:[-2.745,.37],
 rocket:{tip:2.385,top:.278,long:.96,wide:.25}};                           // room for the rockets every vehicle can have: nothing lower than .30 over the middle half metre, from the muzzles back                                  // the tow ball, same height as on the other two; where the rocket launcher will hang (hinge, reach)
const STANCES=[['Lowered',{f:.335,r:.350,w:0,b:-.050}],['Stock',{f:.355,r:.372,w:0,b:0}],['Lifted',{f:.388,r:.402,w:.02,b:.115}]];
const G=.0028;                                                             // half a panel gap

/* ---------- 2. cutting panels out of the surface ---------- */
M.paint2.side=T.DoubleSide;const SKIN=M.paintD,SKIN2=M.paint2;
Object.assign(M,{tail2:cl(new T.MeshPhysicalMaterial({color:0x8a1a12,emissive:0xd01c10,emissiveIntensity:.55,roughness:.3,clearcoat:.4})),tailO:cl(new T.MeshPhysicalMaterial({color:0x8a1a12,emissive:0xd01c10,emissiveIntensity:.55,roughness:.3,clearcoat:.4})),alloy:cl(std({map:pitT,color:0x9a9da0,metalness:.75,roughness:.42,side:T.DoubleSide})),lensS:cl(new T.MeshPhysicalMaterial({color:0x7d7f7c,roughness:.16,metalness:.35,clearcoat:.6})),tape:cl(std({color:0x8d9092,roughness:.55,metalness:.15,side:T.DoubleSide})),matte:cl(std({color:0x101011,roughness:.98,envMapIntensity:.25,side:T.DoubleSide})),leatherB:cl(std({color:0x1b1a1a,roughness:.72})),rubber:cl(std({color:0x121212,roughness:.9}))});
// amber glass with upright flutes pressed into it: the blinkers. It has a material of its own, so it can flash
M.bulb=cl(new T.MeshPhysicalMaterial({color:0xc9cfd2,roughness:.10,metalness:.25,clearcoat:.8,emissive:0xfff0d4,emissiveIntensity:.10}));M.cover=new T.MeshPhysicalMaterial({map:dirtGlassT,color:0xaeb6ba,roughness:.12,metalness:0,transparent:true,opacity:.20,side:T.DoubleSide,depthWrite:false,clearcoat:.5});M.blink=cl(new T.MeshPhysicalMaterial({color:0xc25206,emissive:0xff1c00,emissiveIntensity:.05,roughness:.34,clearcoat:.35,side:T.DoubleSide}));const fluted=(z,k)=>-.0160+.0021*Math.cos(z/.0104*2*PI)*smooth(0,.16,k)*(1-smooth(.84,1,k));            // k: 0 to 1 across the lens, the flutes run out before its edge
const STRIPE=cl(std({map:grimeT,color:0x17181a,roughness:.7,side:T.DoubleSide}));
// where f crosses zero between a (minus) and b (plus)
function cross0(f,a,b){let fa=f(a),fb=f(b),side=0;for(let i=0;i<30;i++){let m=(a*fb-b*fa)/(fb-fa);if(!(m>Math.min(a,b)&&m<Math.max(a,b)))m=(a+b)/2;const v=f(m);if(Math.abs(v)<2e-7||Math.abs(b-a)<1e-6)return m;if(v<0){a=m;fa=v;if(side<0)fb/=2;side=-1}else{b=m;fb=v;if(side>0)fa/=2;side=1}}return (a+b)/2}
// one cut through the car as a row of points on the metal. ray(a) gives a point on it for an angle a; inside(p) is plus while the point belongs to the panel.
// The points crowd together where the metal turns, so edges and creases stay crisp.
function cutRow(ray,a0,a1,inside,n){const S=44,ok=a=>inside(ray(a));let i0=-1,i1=-1,was=null;const A=[];for(let i=0;i<=S;i++){const a=lerp(a0,a1,i/S);A.push(a);const v=ok(a)>0;if(v&&i0<0)i0=i;if(v)i1=i;else if(i0>=0)break}if(i0<0)return null;for(let i=A.length;i<=S;i++)A.push(lerp(a0,a1,i/S));
 const s=i0?cross0(ok,A[i0-1],A[i0]):A[0],e=i1<S?cross0(ok,A[i1+1],A[i1]):A[S],K=64,q=[],m=[0];for(let i=0;i<=K;i++){const p=ray(lerp(s,e,i/K));p.n=hullN(p);q.push(p);if(i)m.push(m[i-1]+p.distanceTo(q[i-1])+.11*Math.acos(clamp(p.n.dot(q[i-1].n),-1,1)))}
 const out=[];let k=0;for(let j=0;j<=n;j++){const w=m[K]*j/n;while(k<K-1&&m[k+1]<w)k++;out.push(ray(lerp(s,e,(k+clamp((w-m[k])/((m[k+1]-m[k])||1),0,1))/K)))}return out}
// a cut straight across at one place along the car (xf may lean: x for a height y), from low on the side, over the shoulder, to the middle
const across=xf=>a=>{const c=Math.cos(a),s=Math.sin(a),f=r=>{const y=.5+r*s;return hull(xf(y),y,r*c)},r=cross0(f,0,1.6),y=.5+r*s;return V(xf(y),y,r*c)};
// a cut standing on the middle line at x0, turned by f: 0 looks straight ahead (or straight back, dir -1), 90 degrees to the side
const fan=(x0,y0,f,dir)=>a=>{const c=Math.cos(a),dx=dir*c*Math.cos(f),dy=Math.sin(a),dz=c*Math.sin(f),r=shoot(x0,y0,0,dx,dy,dz,1.6);return V(x0+dx*r,y0+dy*r,dz*r)};
// places along the car between a and b, close together where the wheel openings turn
function stops(a,b,step,more){const s=[a,b,...(more||[])],n=Math.round((b-a)/step);for(let i=1;i<n;i++)s.push(lerp(a,b,i/n));for(const c of [P.fa,P.ra]){for(let k=0;k<=22;k++)s.push(c+WR*Math.cos(k/22*PI)*.99995);s.push(c-WR-3e-4,c+WR+3e-4)}
 const o=[];for(const x of s.filter(x=>x>=a-1e-9&&x<=b+1e-9).sort((p,q)=>p-q))if(!o.length||x-o[o.length-1]>1.5e-4)o.push(x);return o}
// rows of points into a sheet of metal. s -1 puts it on the driver's side. hem: which edges fold in (a first row, z last row, 0 first point, 1 last point), so every gap has a rounded edge.
function skin(rows,s,mat,p,name,o){o=o||{};const pos=[],nor=[],idx=[],N=rows.map(r=>r.map(o.n||hullN)),put=(q,n)=>{pos.push(q.x,q.y,s*q.z);nor.push(n.x,n.y,s*n.z);return pos.length/3-1},v=(i,k)=>pos[i*3+k];
 const far=o.hole&&(i=>o.hole(v(i,0),v(i,1),s*v(i,2))),cut=(a,b,da,db)=>{const t=da/(da-db),k=i=>lerp(v(a,i),v(b,i),t),n=V(0,0,0).fromArray([0,1,2].map(i=>lerp(nor[a*3+i],nor[b*3+i],t))).normalize();pos.push(k(0),k(1),k(2));nor.push(n.x,n.y,n.z);return pos.length/3-1};
 const tri=(a,b,c)=>{if(far){const d=[far(a),far(b),far(c)],m=d.filter(x=>x<0).length;if(m===3)return;if(m){const q=[a,b,c],k=d.findIndex(x=>m===1?x<0:x>=0),A=q[k],B=q[(k+1)%3],C=q[(k+2)%3],dA=d[k],dB=d[(k+1)%3],dC=d[(k+2)%3],e=cut(A,B,dA,dB),f=cut(A,C,dA,dC);if(m===2)face(A,e,f);else{face(e,B,C);face(e,C,f)}return}}face(a,b,c)};
 const face=(a,b,c)=>{const ux=v(b,0)-v(a,0),uy=v(b,1)-v(a,1),uz=v(b,2)-v(a,2),wx=v(c,0)-v(a,0),wy=v(c,1)-v(a,1),wz=v(c,2)-v(a,2),x=uy*wz-uz*wy,y=uz*wx-ux*wz,z=ux*wy-uy*wx;if(x*x+y*y+z*z<1e-16)return;
  let d=0;for(const i of [a,b,c])d+=x*nor[i*3]+y*nor[i*3+1]+z*nor[i*3+2];d<0?idx.push(a,c,b):idx.push(a,b,c)};
 const strip=(A,B)=>{for(let j=0;j<A.length-1;j++){tri(A[j],B[j],A[j+1]);tri(B[j],B[j+1],A[j+1])}},I=rows.map((r,i)=>r.map((q,j)=>put(q,N[i][j]))),R=rows.length,C=rows[0].length;
 for(let i=0;i<R-1;i++)for(let j=0;j<C-1;j++){if(o.skip&&o.skip(rows[i][j],rows[i+1][j],rows[i][j+1],rows[i+1][j+1],i,j))continue;tri(I[i][j],I[i+1][j],I[i][j+1]);tri(I[i+1][j],I[i+1][j+1],I[i][j+1])}
 const deep=o.deep||.013,c=.0026,fold=(pts,nr,back)=>{const L=[[],[],[],[]];pts.forEach((q,k)=>{const n=nr[k],e=q.clone().sub(back(k));e.addScaledVector(n,-e.dot(n));if(e.lengthSq()<1e-12)e.set(0,-1,0);e.normalize();const m=n.clone().add(e).normalize();
   L[0].push(put(q,n));L[1].push(put(q.clone().addScaledVector(e,c*.7).addScaledVector(n,-c*.3),m));L[2].push(put(q.clone().addScaledVector(e,c).addScaledVector(n,-c),e));L[3].push(put(q.clone().addScaledVector(e,c).addScaledVector(n,-deep),e))});for(let i=0;i<3;i++)strip(L[i],L[i+1])};
 for(const h of o.hem||''){if(h==='a')fold(rows[0],N[0],k=>rows[1][k]);if(h==='z')fold(rows[R-1],N[R-1],k=>rows[R-2][k]);if(h==='0')fold(rows.map(r=>r[0]),N.map(r=>r[0]),k=>rows[k][1]);if(h==='1')fold(rows.map(r=>r[C-1]),N.map(r=>r[C-1]),k=>rows[k][C-2])}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('normal',new T.Float32BufferAttribute(nor,3));g.setIndex(idx);const m=add(new T.Mesh(g,mat),p);if(name)m.name=name;return m}
// both halves of something that crosses the middle
const mirror=rows=>[...rows.slice(1).reverse().map(r=>r.map(q=>V(q.x,q.y,-q.z))),...rows];
// a sheet laid out as a picture seen from above: f(u,w) gives [x,z] for u and w from 0 to 1. lift: how far off the metal
const lay=(nu,nw,f,lift)=>Array.from({length:nu+1},(_,i)=>Array.from({length:nw+1},(_,j)=>{const [x,z]=f(i/nu,j/nw),q=V(x,topY(x,z),z);return lift?q.addScaledVector(hullN(q),lift):q}));

/* ---------- 3. where the panels end ---------- */
const doorF=y=>P.door[0]-.050*(y-.55),doorR=y=>P.door[1]-.045*(y-.60)+.120*smooth(.52,.24,y);                       // the door's edges lean, and the back one sweeps forward at the bottom
const rim=x=>wide(x)-.152;                                                                                          // the inner edge of the door top
const hoodZ=curve([[.50,.716],[.80,.702],[1.10,.682],[1.40,.648],[1.70,.572],[1.92,.500],[2.14,.452]]),hoodF=z=>2.128-.060*(z/.45)**2,hoodR=z=>.775-.165*(z/.70)**2;
const hoodOut=q=>Math.max(q.z-hoodZ(q.x),q.x-hoodF(q.z),hoodR(q.z)-q.x);                                            // plus = off the hood
const lineZ=curve([[-2.5,.622],[-2.0,.632],[-1.43,.642],[-.96,.668]]),trunkR=z=>-2.285+.045*(z/.6)**2,trunkOut=q=>Math.max(q.z-lineZ(q.x),trunkR(q.z)-q.x);
const quarterZ=x=>lerp(lineZ(x),rim(x),smooth(-.990,-.870,x));
const chinY=x=>lerp(.285,.268,smooth(1.9,2.3,x)),chin=(x,z)=>chinY(x)+.036*(1-smooth(.255,.335,z)),notch=z=>1-smooth(.052,.105,z),tailLow=z=>lerp(.385,.310,smooth(.42,.80,z))+.085*notch(z);     // the bottom of the bumper covers. The rear one is notched for the hitch

// the window of the fixed headlights, laid out as seen from ahead, above and outside. eyeAt goes from that picture to the metal, eyeOut back (minus = inside the window)
const NOSE={pop:[],fixed:[]},EYE=(()=>{const d=V(.46,.75,.47).normalize(),back=V(-1,0,0).addScaledVector(d,d.x).normalize(),side=d.clone().cross(back).normalize();if(side.z<0)side.negate();const o=V(1.93,.52,.66);return {d,back,side,o}})();
const eyeUV=(x,y,z)=>{const q=V(x,y,Math.abs(z)).sub(EYE.o);return [q.dot(EYE.side),q.dot(EYE.back)]};
const eyeAt=(u,v,lift)=>{const {o,side,back,d}=EYE,x=o.x+side.x*u+back.x*v,y=o.y+side.y*u+back.y*v,z=o.z+side.z*u+back.z*v,r=shoot(x,y,z,d.x,d.y,d.z,.9),q=V(x+d.x*r,y+d.y*r,z+d.z*r);return lift?q.addScaledVector(hullN(q),lift):q};
const eyeLine=(()=>{const k=[[2.232,.548],[2.168,.690],[2.050,.782],[1.890,.822],[1.690,.826],[1.800,.752],[1.930,.660],[2.080,.560],[2.180,.520]].map(([x,z])=>{const [u,v]=eyeUV(x,topY(x,z),z);return V(u,v,0)});return new T.CatmullRomCurve3(k,true,'centripetal').getSpacedPoints(96).slice(0,96).map(q=>[q.x,q.y])})();
const eyeD=(u,v)=>{let d=1e9,ins=false;for(let i=0,j=eyeLine.length-1;i<eyeLine.length;j=i++){const [ax,ay]=eyeLine[j],[bx,by]=eyeLine[i],ex=bx-ax,ey=by-ay,t=clamp(((u-ax)*ex+(v-ay)*ey)/(ex*ex+ey*ey),0,1);d=Math.min(d,Math.hypot(u-ax-ex*t,v-ay-ey*t));if((ay>v)!==(by>v)&&u<(bx-ax)*(v-ay)/(by-ay)+ax)ins=!ins}return ins?-d:d},eyeOut=(x,y,z)=>eyeD(...eyeUV(x,y,z));

/* ---------- 4. body ---------- */
sides(s=>{const t=s<0?'L':'R',F=piece('Fender_F'+t,V(1.55,.7,s*.90)),D=piece('Door_F'+t,V(P.door[0]-.01,.60,s*.90)),Q=piece('Quarter_R'+t,V(-1.75,.75,s*.92));
 if(s>0){                                                                 // worked out once, used on both sides
  const low=q=>q.y-Math.max(q.x>P.fa+WR?chinY(q.x):P.skirt+G,archY(q.x)),fr=(y0,x0,edge,w)=>X=>across(y=>X+(edge(y)-edge(y0))*(1-smooth(0,w,Math.abs(X-x0))));
  const fx=stops(P.door[0]+G,P.cutF-G,.045,[VENT-.012,VENT-.004,VENT+.002,VENT+.006,VENT+.010,VENT+.016]),fc=fr(.55,P.door[0]+G,doorF,.24);
  skin.F=fx.map(X=>cutRow(fc(X),-.42,PI/2,q=>Math.min(low(q),hoodOut(q)-G),40));
  const dx=stops(P.door[1]+G,P.door[0]-G,.040),da=fr(.60,P.door[1]+G,doorR,.34),db=fr(.55,P.door[0]-G,doorF,.24);
  skin.D=dx.map(X=>cutRow((X<0?da:db)(X),-.42,PI/2,q=>Math.min(q.y-P.skirt-G,q.z-rim(q.x)),46));
  const qx=stops(P.cutR+G,P.door[1]-G,.045,[-.99,-.96,-.93,-.90,-.87]),qc=fr(.60,P.door[1]-G,doorR,.34);
  skin.Q=qx.map(X=>cutRow(qc(X),-.42,PI/2,q=>Math.min(q.y-Math.max(q.x<P.ra-WR?.312:P.skirt+G,archY(q.x)),q.z-quarterZ(q.x)-G),36));
  skin.K=stops(P.ra+WR+.002,P.fa-WR-.002,.06).map(X=>cutRow(across(()=>X),-.42,.3,q=>Math.min(q.y-P.sill,P.skirt-G-q.y),6))}
 NOSE.pop.push(skin(skin.F,s,SKIN,F,'Fender_F'+t+'_Skin_Pop',{hem:'az01',deep:.024}));NOSE.fixed.push(skin(skin.F,s,SKIN,F,'Fender_F'+t+'_Skin',{hem:'az01',deep:.024,hole:(x,y,z)=>x>1.5&&y>.3?eyeOut(x,y,z):1}));skin(skin.D,s,SKIN,D,'Door_F'+t+'_Skin',{hem:'az0'});skin(skin.Q,s,SKIN,Q,'Quarter_R'+t+'_Skin',{hem:'az01',deep:.024});
 skin(skin.K,s,SKIN2,body,'Rocker_'+t,{hem:'az01',deep:.10});
 // inside of the door: over the top edge and down, with a pull and a speaker
 const card=skin.D.map(r=>{const q=r[r.length-1];return [[0,0],[.007,-.004],[.013,-.016],[.017,-.045],[.018,-.12],[.020,-.23],[.020,-.36]].map(([a,b])=>V(q.x,q.y+b,q.z-a))});skin(card,s,M.interior,D,'Door_Card_'+t,{n:q=>V(0,q.y>.86?.7:.05,-1).normalize()});
 rbox(.62,.040,.030,M.vinyl,.02,.745,s*(rim(0)-.030),D,0,0,0,.012);rbox(.15,.024,.036,M.satin,.14,.785,s*(rim(0)-.036),D,0,0,0,.010);cyl(.070,.070,.012,M.black,.36,.55,s*(rim(.3)-.026),D,'z',24);
 ribbon(skin.D.map(r=>{const q=r[r.length-1],n=r[r.length-4];return [V(q.x,q.y+.0022,s*(q.z+.002)),V(n.x,n.y+.0022,s*n.z)]}),M.black,D).name='Window_Seal_'+t;                                                                      // the rubber the side glass drops into
 // handle: a finger slot under the crease. Mirror on a short arm
 {const y=.655,x=-.50,z=sideSurf(x,y);rbox(.155,.052,.006,M.black,x,y,s*(z+.0005),D,0,-s*.03,0,.012);rbox(.135,.020,.010,SKIN,x,y+.013,s*(z+.003),D,-s*.25,-s*.03,0,.005)}
 {const z0=rim(.42)+.150,g=new T.SphereGeometry(1,32,22),a=g.attributes.position;for(let i=0;i<a.count;i++){const x=a.getX(i),k=x<0?.30:1;a.setXYZ(i,x*.098*k,a.getY(i)*.047*(1-.22*Math.max(0,x)),a.getZ(i)*.098*(1-.20*Math.max(0,x)))}
  const m=mesh(crease(g,50),SKIN,D,.425,.962,s*z0,0,s*.20,0);m.name='Mirror_'+t;const l=mesh(new T.CircleGeometry(1,30),M.chrome,D,.3935,.962,s*(z0-.006),0,-PI/2+s*.20,0);l.scale.set(.080,.036,1);bar(V(.445,.880,s*(rim(.45)+.045)),V(.430,.945,s*(z0-.055)),.050,.018,M.satin,D,V(0,.4,s))}
 {const w=skin.Q.map(r=>r[r.length-1]).filter(q=>q.x>-.985);skin(w.map(q=>[[0,0],[.006,-.006],[.010,-.030],[.012,-.20],[.012,-.42]].map(([a,b])=>V(q.x,q.y+b,q.z-a))),s,M.interior,body,'Cockpit_Side_'+t,{n:q=>V(.2,.05,-1).normalize()})}
 // three slanted gills in the hollow behind the wheel, and a dark back to them
 for(let i=0;i<3;i++){const x=VENT-.028-i*.052,y0=covLow(x)+.045,y1=covTop(x)-.030;bar(V(x-.020,y0,s*(sideSurf(x-.02,y0)+.010)),V(x+.022,y1,s*(sideSurf(x+.022,y1)+.010)),.030,.010,M.black,F,V(.55,0,s))}
 // wheel wells
 for(const c of [P.fa,P.ra]){const l=[],k=[];for(let i=0;i<=44;i++){const a=lerp(-.33,PI+.33,i/44),x=c+Math.cos(a)*(WR+.006),y=WY+Math.sin(a)*(WR+.006),z=c>0?.70:.50;l.push([V(x,y,s*(sideSurf(x,Math.max(.24,y))-.022)),V(x,y,s*z)]);k.push([V(x,y,s*z),V(x,y,s*.50)])}ribbon(l,M.liner,body).name=c>0?'Fender_Back_'+t+'2':'Wheel_Well_R'+t;if(c>0)ribbon(k,M.liner,body).name='Wheel_Well_F'+t;mesh(new T.CircleGeometry(WR+.010,40,-.33,PI+.66),M.liner,body,c,WY,s*.505)}
});
// hood, hinged at the windshield. HOLES: where the shaker and the blower come through it: from x, to x, half as wide
const HOLES=[null,null,[.881,1.534,.252],[.911,1.519,.207]];
{const H=piece('Hood',V(.70,.885,0)),pt=(u,w)=>{let z=w*.6,x=1;for(let i=0;i<6;i++){x=lerp(hoodR(z)+G,hoodF(z)-G,u);z=w*(hoodZ(x)-G)}return [x,z]};const rows=mirror(lay(26,40,(w,u)=>pt(u,w)));HOLES.forEach((o,t)=>{skin(rows,1,SKIN,H,'Hood_T'+(t+1),o?{hem:'az01',hole:(x,y,z)=>Math.max(Math.abs(x-(o[0]+o[1])/2)-(o[1]-o[0])/2,Math.abs(z)-o[2])}:{hem:'az01'}).visible=!t})}
// front bumper cover: everything ahead of the hood and the fenders, with one wide low mouth
const MOUTH={w:.705,flat:.510,top:.476,low:.348},mouthU=z=>lerp(MOUTH.top,MOUTH.low+.012,smooth(MOUTH.flat,MOUTH.w,z)),mouthL=z=>lerp(MOUTH.low,MOUTH.low+.012,smooth(MOUTH.flat,MOUTH.w,z));
{const B=piece('Front_Stock',V(2.2,.5,0)),rows=[],fs=[];for(let i=0;i<=30;i++)fs.push(i/30*PI/2);for(let i=1;i<14;i++)fs.push(lerp(.62,1.24,i/14));fs.sort((a,b)=>a-b);
 const Y0=.44,NX=P.cutF+G;let end=-1;
 for(const f of fs){const ray=fan(NX,Y0,f,1),top=cutRow(ray,1.45,0,q=>Math.min(hoodOut(q)-G,1),4)[0],at=y=>{const a=cross0(a=>ray(a).y-y,-1.1,1.2);return ray(a)},eTop=Math.atan2(top.y-Y0,Math.hypot(top.x-NX,top.z)),zu=at(MOUTH.top).z,zl=at(MOUTH.low).z;
  const yU=mouthU(zu),yL=Math.min(yU,mouthL(zl)),eU=cross0(a=>ray(a).y-yU,-1.1,1.2),eL=cross0(a=>ray(a).y-yL,-1.1,1.2),eB=cross0(a=>{const q=ray(a);return q.y-chin(q.x,q.z)},-1.2,.2),row=[];
  const part=(a,b,n)=>{const r=cutRow(ray,a,b,()=>1,n);if(row.length)r.shift();row.push(...r)};part(eTop,eU,26);part(eU,eL,3);part(eL,eB,8);row.open=yU-yL>.0015;rows.push(row)}
 const all=mirror(rows),n0=rows.length-1,open=i=>rows[Math.abs(i-n0)].open;all.forEach((r,i)=>r.open=open(i));
 const mouth=(a,b,c,d,i,j)=>j>=26&&j<29&&(all[i].open||all[i+1].open);NOSE.pop.push(skin(all,1,SKIN,B,'Front_Skin_Pop',{hem:'az01',deep:.03,skip:mouth}));NOSE.fixed.push(skin(all,1,SKIN,B,'Front_Skin',{hem:'az01',deep:.03,skip:mouth,hole:(x,y,z)=>y>.3?eyeOut(x,y,z):1}));
 // the lip of the mouth, its mesh, and a dark box behind
 const M1=all.filter(r=>r.open),lip=[...M1.map(r=>r[26]),...M1.slice().reverse().map(r=>r[29])];lip.push(lip[0]);const lipRow=[0,.012,.055].map(d=>lip.map(q=>V(q.x-d-(d?.002:0),q.y+(.400-q.y)*Math.min(.10,d*1.6),q.z*(1-d*.10))));
 skin(lipRow,1,SKIN2,B,'Front_Mouth',{n:q=>V(-.12,.400-q.y,Math.abs(q.z)>.50?-Math.sign(q.z)*.06:0).normalize()});
 const gr=ribbon(M1.map(r=>[r[26],r[29]].map(q=>V(q.x-.050,q.y,q.z*.995))),M.grille,B),u=[],a=gr.geometry.attributes.position;for(let i=0;i<a.count;i++)u.push(a.getZ(i)*9,a.getY(i)*9);gr.geometry.setAttribute('uv',new T.Float32BufferAttribute(u,2));M.grille.side=T.DoubleSide;gr.name='Front_Grille';
 // a round driving lamp near each end of it, and a splitter under it
 sides(s=>{const z=s*.425,y=.399,x=P.cutF+shoot(P.cutF,y,Math.abs(z),1,0,0,.8)-.052,g=new T.Group();g.position.set(x,y,z);g.rotation.y=-s*.30;g.name='Driving_Lamp_'+(s<0?'L':'R');B.add(g);cyl(.054,.046,.06,M.black,-.028,0,0,g,'x',28);const f=new T.Group();f.rotation.y=PI/2;g.add(f);lathe([[.050,-.004],[.047,.004],[.030,.010],[.001,.012]],M.lensS,f,30);lathe([[.050,-.010],[.0565,-.002],[.0560,.008],[.0500,.011],[.0470,.004]],M.chromeD,f,34);cyl(.016,.016,.004,M.chrome,0,0,.0115,f,'z',18)});
 const lipB=all.map(r=>r[r.length-1]);skin([lipB.map(q=>V(q.x+.010,q.y-.001,q.z*1.006)),lipB.map(q=>V(q.x+.014,q.y-.009,q.z*1.008)),lipB.map(q=>V(q.x-.050,q.y-.012,q.z*.97))],1,M.satin,B,'Front_Splitter',{n:q=>V(.3,-1,0).normalize()});
 // blinkers of the pop-up nose: they are the outer ends of the mouth, set into it behind clear glass. (The fixed headlights carry theirs inside, see below.)
 sides(s=>{const sheet=(z0,z1,g,d,n)=>Array.from({length:n+1},(_,i)=>{const z=lerp(z0,z1,i/n),a=mouthU(z)-g,b=mouthL(z)+g;return Array.from({length:13},(_,j)=>{const y=lerp(Math.max(a,b+.001),b,j/12),q=V(P.cutF+shoot(P.cutF,y,z,1,0,0,.8),y,z);return q.addScaledVector(hullN(q),d.call?d(z,j/12):d)})}),
  I=sub(B,'Signal_F'+(s<0?'L':'R')+'_Pop');NOSE.pop.push(I);skin(sheet(.504,.655,.0060,fluted,110),s,M.blink,I,'Lens',{hem:'az01',deep:.020}).geometry.computeVertexNormals();
  const c=skin(sheet(.499,.668,.0015,-.0040,24),s,M.cover,I,'Glass');c.renderOrder=3;c.castShadow=false;const e=sheet(.4965,.4985,.0005,-.0030,1),t=e[0][0],u=e[0][12];bar(V(t.x-.018,t.y,s*t.z),V(u.x-.018,u.y,s*u.z),.034,.0045,M.satin,I,V(0,0,1))})}
// deck behind the seats, one piece with two humps and a tongue that runs down between the seats
{const D=grp();D.name='Deck';const rows=mirror(lay(28,20,(w,u)=>{const x=lerp(P.trunk+G,P.pit,u);return [x,w*(quarterZ(x)-G)]}));skin(rows,1,SKIN,D,'Deck_Skin',{hem:'az0'});
 // its front edge rolls over and down; towards the corners the roll shrinks to the thin lip the rest of the opening has. Dark trim hangs below it
 const edge=rows.map(r=>r[r.length-1]),far=z=>.0035+.0265*(1-smooth(.46,.66,Math.abs(z))),near=z=>edge.reduce((b,k)=>Math.abs(k.z-z)<Math.abs(b.z-z)?k:b,edge[0]),roll=[0,.35,.7,1.05,1.4,1.57].map(a=>edge.map(q=>V(q.x+Math.sin(a)*far(q.z),q.y-(1-Math.cos(a))*far(q.z),q.z)));
 skin(roll.concat([edge.map(q=>V(q.x+far(q.z),q.y-far(q.z)*2,q.z))]),1,SKIN,D,'Deck_Edge',{n:q=>{const a=clamp((q.x-near(q.z).x)/far(q.z),0,1);return V(a,Math.sqrt(Math.max(0,1-a*a))+.02,0).normalize()}});
 skin([1.6,20].map((k,i)=>edge.map(q=>V(q.x+far(q.z)-.0015,q.y-(i?.17:far(q.z)*k),q.z))),1,M.interior,D,'Deck_Trim',{n:()=>V(1,0,0)});
 const w=.088,y0=topY(P.pit,0),pts=[[P.pit+.020,y0-.014],[P.pit+.0325,y0-.040],[-.905,.880],[-.848,.780],[-.832,.680],[-.800,.605],[-.730,.585]],c=new T.CatmullRomCurve3(pts.map(q=>V(q[0],q[1],0)),false,'catmullrom',.4),tn=Array.from({length:19},(_,i)=>Array.from({length:13},(_,j)=>{const k=j/12*2-1,q=c.getPoint(i/18),t=c.getTangent(i/18),n=V(-t.y,t.x,0);if(n.x<0)n.negate();q.addScaledVector(n,.018*(1-k**4)-.012);q.z=k*w;q.k=n.clone().addScaledVector(V(0,0,1),k**5*.9).normalize();return q}));skin(tn,1,SKIN,D,'Deck_Tongue',{n:q=>q.k})}
// trunk lid, hinged at its front edge
const lid=piece('TrunkLid',V(P.trunk,.985,0));skin(mirror(lay(24,22,(w,u)=>{let z=w*.6,x=0;for(let i=0;i<5;i++){x=lerp(trunkR(z)+G,P.trunk-G,u);z=w*(lineZ(x)-G)}return [x,z]})),1,SKIN,lid,'TrunkLid_Skin',{hem:'az01'});
// rear bumper cover: the hollow with two round lights on each side
const tailAt=(y,z)=>-1.9-shoot(-1.9,y,Math.abs(z),-1,0,0,.8);               // where the tail is, for a height and a distance out
// a slim red marker lies in each rear corner. markAt: along it and up from its middle, onto the metal
const MARK={f:1.300,y:.520,L:.040,r:.0125},markP=(f,y)=>{const r=shoot(P.cutR,y,0,-Math.cos(f),0,Math.sin(f),1.4);return V(P.cutR-Math.cos(f)*r,y,Math.sin(f)*r)};MARK.k=markP(MARK.f+.01,MARK.y).distanceTo(markP(MARK.f-.01,MARK.y))/.02;
const markAt=(a,b,h)=>{const q=markP(MARK.f+a/MARK.k,MARK.y+b);return q.addScaledVector(hullN(q),h)};
{const B=piece('Bumper_Rear',V(-2.3,.6,0)),rows=[],Y0=.64,NX=P.cutR-G,fs=[];for(let i=0;i<=46;i++)fs.push(i/46*PI/2);fs.push(.085,.10,.115,.13,.15,.17,.19,.21,.235);fs.sort((a,b)=>a-b);
 for(const f of fs){const ray=fan(NX,Y0,f,-1),r=cutRow(ray,1.45,-1.05,q=>Math.min(trunkOut(q)-G,q.y-tailLow(q.z)),46);
  rows.push(r)}
 skin(mirror(rows),1,SKIN,B,'Bumper_Rear_Skin',{hem:'az01',deep:.03,hole:(x,y,z)=>x<-2.2?Math.min(...P.lamp.map(([lz,ly])=>Math.hypot(Math.abs(z)-lz,y-ly)))-P.lampR:1});
 // each light: a dark ring let into the body, a deep red bowl, and a brighter ring of bulbs inside it
 sides(s=>P.lamp.forEach(([z,y],i)=>{const g=sub(B,'Lamp_Rear_'+(s<0?'L':'R')+(i+1)),q=V(tailAt(y,z),y,z),n=hullN(q);g.position.set(q.x-i*.0035,y+i*.0015,s*z);g.quaternion.setFromUnitVectors(V(0,0,1),V(n.x,n.y,s*n.z));const R0=P.lampR;
  lathe([[R0+.0110,-.016],[R0+.0100,.0060],[R0+.0050,.0095],[R0-.0030,.0070],[R0-.0075,-.006],[R0-.0085,-.036]],M.satin,g,64);
  lathe([[R0-.0085,-.018],[R0-.020,-.0115],[R0-.045,-.0075],[.001,-.0060]],M.tail,g,48);lathe([[R0-.0205,-.0085],[R0-.0230,-.0062],[R0-.0320,-.0050],[R0-.0345,-.0066]],i?M.tailO:M.tail2,g,48);cyl(.020,.020,.004,i?M.tailO:M.lensD,0,0,-.0050,g,'z',24)}));
 sides(s=>{const half=(a,g)=>Math.sqrt(Math.max(1e-7,(MARK.r-g)**2-Math.max(0,Math.abs(a)-MARK.L)**2)),rows=(g,n,d)=>Array.from({length:n+1},(_,i)=>{const e=MARK.L+MARK.r-g-.0002,a=lerp(-e,e,i/n);return Array.from({length:9},(_,j)=>markAt(a,half(a,g)*(1-j/4),d.call?d(a,j/8):d))});
  skin(rows(.0022,96,(a,k)=>.0016+.0010*Math.cos(a/.0060*2*PI)*Math.sin(k*PI)),s,M.tail,B,'Marker_R'+(s<0?'L':'R'),{hem:'az01',deep:.006}).geometry.computeVertexNormals();
  const l=[];for(let i=0;i<=60;i++){const t=i/60*2*PI,c=Math.cos(t),q=markAt(Math.sign(c)*Math.min(1,Math.abs(c)*8)*MARK.L+c*MARK.r,Math.sin(t)*MARK.r,.0004);q.z*=s;l.push(q)}tube(l.slice(0,60),.0022,M.rubber,B,true,120).name='Marker_Seal'});
 // under the cover: a dark panel, four round tailpipes, the plate, the high brake light in the lip
 const V0=[];for(let i=-14;i<=14;i++){const z=i/14*.70,k=Math.abs(z)/.70,x=-2.330+.12*k**3;V0.push([V(x+.03*k**4,lerp(.228,.285,k**4),z),V(x-.020,tailLow(Math.abs(z))+.04,z)])}ribbon(V0,M.gap,B);sides(s=>[.170,.290].forEach(z=>{lathe([[.040,-.12],[.047,-.10],[.047,.028],[.044,.034],[.040,.028],[.038,-.10]],M.chromeD,body,30).position.set(0,0,0);const p=body.children[body.children.length-1];p.position.set(-2.415,.322,s*z);cyl(.034,.034,.10,M.rust,-2.300,.322,s*z,body,'x',16);p.rotation.y=-PI/2;p.name='Tailpipe';mesh(new T.CircleGeometry(.039,24),M.gap,body,-2.36,.322,s*z,0,-PI/2,0)}));
 const pt=cvs(256,128,(g,w,h)=>{g.fillStyle='#d4ceb4';g.fillRect(0,0,w,h);g.strokeStyle='#7a5a10';g.lineWidth=6;g.strokeRect(5,5,w-10,h-10);g.fillStyle='#33383c';g.font='bold 60px Arial';g.textAlign='center';g.textBaseline='middle';g.fillText('CCZ 02',w/2,h/2+10);g.font='bold 18px Arial';g.fillText('WASTELAND',w/2,22);blot(g,w,h,'#7a4a22',34,7,.45);blot(g,w,h,'#5a5040',30,14,.2);g.globalAlpha=1}),pm=std({map:pt,roughness:.6,metalness:.3});
 {const y=.612,q=V(tailAt(y,0),y,0),n=hullN(q),g=new T.Group();g.position.copy(q).addScaledVector(n,.007);g.rotation.z=Math.atan2(n.y,-n.x)*-1;B.add(g);rbox(.012,.158,.296,M.black,0,0,0,g,0,0,0,.006);mesh(new T.PlaneGeometry(.27,.135),pm,g,-.0066,0,0,0,-PI/2,0).name='Plate_Rear'}
 {const y=.958,l=[];for(let i=-10;i<=10;i++){const z=i/10*.20,x=tailAt(y,z);l.push([V(x-.0012,y+.009,z),V(tailAt(y-.012,z)-.0012,y-.009,z)])}ribbon(l,M.tail,B).name='Lamp_High'}}
// the dark shell behind the gaps, so nothing looks through the car. Each panel that can come off has its own piece of it; a dented door or hip pushes the piece behind it in too
{const shell=(x0,x1,more,n,where,name)=>{const rows=stops(x0,x1,.08).map(X=>{const r=cutRow(across(()=>X),-.42,PI/2,q=>Math.min(q.y-Math.max(P.skirt-.03,archY(q.x)),more?more(q):1),n);return r&&r.map(q=>{q.addScaledVector(hullN(q),-.034);if(q.y<.80)q.z=Math.min(q.z,wide(q.x)-.112);return q})}).filter(Boolean);sides(s=>{const t=s<0?'L':'R';skin(rows,s,M.gap,where(t),'Shell_'+name+'_'+t)})},on=n=>t=>pieces[n+(n==='Fender_F'?t:'')].children[0],dark=grp();dark.name='Hood_Dark';
 shell(.60,2.10,q=>.030-hoodOut(q),14,()=>dark,'Hood');shell(.60,P.cutF,q=>hoodOut(q)+.030,12,on('Fender_F'),'Fender');shell(P.cutF,2.16,q=>hoodOut(q)+.030,12,on('Front_Stock'),'Nose');
 shell(-1.02,.60,q=>q.z-rim(q.x)-.012,12,()=>body,'Door');shell(-1.45,-.985,null,18,()=>body,'Hip');shell(P.cutR,-1.43,q=>q.z-lineZ(q.x)-.012,12,()=>body,'Tail');shell(-2.24,P.cutR,q=>q.z-lineZ(q.x)-.012,12,on('Bumper_Rear'),'Corner')}
// pop-up headlights: a flap in the nose on each side, hinged at the back. Two round lamps sit on a wedge under it, out of sight until it lifts
const POP={},POPA=36*PI/180;let popK=[0,0];
sides(s=>{const t=s<0?'L':'R',B=pieces.Front_Stock.children[0],x0=1.938,zi=x=>hoodZ(x)+.030,plan=(u,w,g)=>{let z=.6,x=2;for(let i=0;i<5;i++){z=zi(x)+g+w*(.235-2*g);x=lerp(x0+g,2.172-.50*(z-.482)-g,u)}return [x,z]};
 const zc=zi(x0)+.1175,yc=topY(x0,zc);NOSE.pop.push(skin(lay(18,18,(u,w)=>plan(u,w,-.0024),.0022),s,M.gap,B,'Headlamp_Hole_'+t));
 const I=piece('Headlamp_'+t,V(x0,yc-.006,s*zc));POP[t]=pieces['Headlamp_'+t];NOSE.pop.push(POP[t]);skin(lay(18,18,(u,w)=>plan(u,w,.0024),.0050),s,SKIN,I,'Headlamp_'+t+'_Flap',{hem:'az01',deep:.014});
 // the wedge is drawn as it stands when it is up, then folded down with the flap
 const w=new T.Group();w.rotation.z=-POPA;POP[t].add(w);POP[t].userData.lamps=w;const [xf,zf]=plan(1,.5,0),L=(xf-x0-.012)*Math.cos(POPA-.30),h=L*Math.tan(POPA-.30)-.004,d=-L*.33,W=.206,q=(...p)=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p.flat(),3));g.computeVertexNormals();const m=add(new T.Mesh(g,M.blackD),w);return m};
 for(const k of [-1,1])q([0,-.004,k*W/2],[L,h,k*W/2-s*(k===s?.010:0)],[L,d,k*W/2-s*(k===s?.010:0)]);rbox(.012,h-d,W,M.black,L-.004,(h+d)/2,0,w,0,0,0,.004);
 for(const k of [-1,1]){const g=new T.Group();g.position.set(L+.002,(h+d)/2+.004,k*.051);g.rotation.y=PI/2;w.add(g);lathe([[.0470,-.006],[.0490,.004],[.0465,.009],[.0415,.005],[.0400,-.004]],M.chromeD,g,34);lathe([[.0415,.001],[.0300,.0075],[.001,.0095]],M.bulb,g,28)}});
function popPose(){['L','R'].forEach((t,i)=>{const k=clamp(popK[i],0,1),w=POP[t].userData.lamps;POP[t].rotation.z=POPA*ease(k);w.visible=k>.04;w.scale.setScalar(lerp(.80,1,smooth(0,.7,k)))})}
popPose();
// the blinkers: 0 = off, 1 = lit. In the back the outer round light flashes with them
const BLINK=[M.blink.emissiveIntensity,M.tailO.emissiveIntensity],HALO=[],BEAM=[];
{const t=cvs(64,64,(c,w)=>{const g=c.createRadialGradient(w/2,w/2,0,w/2,w/2,w/2);g.addColorStop(0,'rgba(255,255,255,.95)');g.addColorStop(.25,'rgba(255,255,255,.34)');g.addColorStop(1,'rgba(255,255,255,0)');c.fillStyle=g;c.fillRect(0,0,w,w)}),halo=(q,s,c,r,list)=>{const m=new T.Sprite(new T.SpriteMaterial({map:t,color:c,transparent:true,opacity:0,blending:T.AdditiveBlending,depthWrite:false,fog:false,toneMapped:false})),n=hullN(q);m.position.set(q.x+n.x*.05,q.y+n.y*.05,s*(q.z+n.z*.05));m.scale.set(r,r,1);m.visible=false;m.name='Halo';body.add(m);(list||HALO).push(m);return m};
 sides(s=>{const z=.565,y=.41,f=V(P.cutF+shoot(P.cutF,y,z,1,0,0,.8),y,z);halo(f,s,0xff6a10,.46).userData.nose=1;const e=V(1.80,topY(1.80,.795),.795);halo(e,s,0xff6a10,.40).userData.nose=0;const [lz,ly]=P.lamp[1];halo(V(tailAt(ly,lz),ly,lz),s,0xff2a18,.50);
  for(const [x,z,up,n] of [[2.128,.612,0,0],[1.985,.722,0,0],[2.075,.622,.105,1]]){const m=halo(V(x,topY(x,z),z),s,0xfff0d0,n?.62:.50,BEAM);m.position.y+=up;if(up)m.position.x+=.07;m.userData.nose=n}})}
function lightPose(k){M.bulb.emissiveIntensity=lerp(.10,1.7,k);for(const m of BEAM){m.visible=k>.02&&m.userData.nose===(state.nose|0);m.material.opacity=.60*k}}
function blinkPose(k){M.blink.emissiveIntensity=lerp(BLINK[0],.50,k);M.tailO.emissiveIntensity=lerp(BLINK[1],2.2,k);for(const m of HALO){const n=m.userData.nose;m.visible=k>.02&&(n===undefined||n===(state.nose|0));m.material.opacity=.46*k}}
// fixed headlights: a dark bowl behind the window, two round lamps in it, a clear cover flush with the metal and a rubber edge. The driver's cover is cracked and taped
M.crack=cl(std({color:0xdfe6e8,roughness:.6,side:T.DoubleSide}));
sides(s=>{const t0=s<0?'L':'R',t=t0,I=sub(body,'Headlamp_Fixed_'+t),n=eyeLine.length,c=eyeLine.reduce((a,q)=>[a[0]+q[0]/n,a[1]+q[1]/n],[0,0]),disc=(f,m,grow)=>f.map(r=>Array.from({length:n+1},(_,j)=>{const [u,v]=eyeLine[j%n],k=r*(grow||1),q=eyeAt(c[0]+(u-c[0])*k,c[1]+(v-c[1])*k);return q.addScaledVector(hullN(q),m(r))}));NOSE.fixed.push(I);
 skin(disc([.001,.25,.5,.7,.82,.90,.95,.98,1],r=>-.004-.118*(1-r**8),1.012),s,M.black,I,'Bowl').material=M.matte;
 // the pair of round lamps, just under the glass, tipped up with it
 [[2.128,.612,.053],[1.985,.722,.053]].forEach(([x,z,r])=>{const g=sub(I),q=V(x,topY(x,z),z),n=hullN(q),d=V(.74,.70,.10).lerp(n,.30).normalize(),tilt=Math.sqrt(1-Math.min(1,n.dot(d))**2);q.addScaledVector(n,-r*tilt-.012);g.position.set(q.x,q.y,s*q.z);g.quaternion.setFromUnitVectors(V(0,0,1),V(d.x,d.y,s*d.z));
  cyl(r*1.02,r*.70,.060,M.satin,0,0,-.034,g,'z',30);lathe([[r*.97,-.012],[r*1.10,-.005],[r*1.10,.002],[r*1.02,.006],[r*.90,.002],[r*.84,-.010]],M.chromeD,g,44);lathe([[r*.90,-.004],[r*.66,.003],[r*.34,.0065],[.001,.0075]],M.bulb,g,36);cyl(r*.40,r*.40,.003,M.lens,0,0,.0068,g,'z',26);lathe([[r*.50,.0040],[r*.47,.0085],[r*.41,.0085]],M.chromeD,g,30)});
 // the narrow tail of the window is the blinker: fluted amber under the same glass, with a dark step between it and the lamps
 {const uv=(x,z)=>eyeUV(x,topY(x,z),z),t=uv(1.690,.826),q=uv(1.985,.722),L=Math.hypot(q[0]-t[0],q[1]-t[1]),d=[(q[0]-t[0])/L,(q[1]-t[1])/L],row=(a,g,h)=>{const o=[t[0]+d[0]*a,t[1]+d[1]*a],end=k=>{let w=0;while(w<.12&&eyeD(o[0]-d[1]*k*(w+.001),o[1]+d[0]*k*(w+.001))<-g)w+=.001;return w*k},w0=end(-1),w1=end(1);return Array.from({length:13},(_,j)=>{const w=lerp(w0,w1,j/12);return eyeAt(o[0]-d[1]*w,o[1]+d[0]*w,h.call?h(a,j/12):h)})};
  skin(Array.from({length:111},(_,i)=>row(lerp(.020,.176,i/110),.0085,(a,k)=>fluted(a,k)+.003)),s,M.blink,I,'Signal_F'+t0,{hem:'az01',deep:.020}).geometry.computeVertexNormals();
  const e=row(.182,.004,-.014),f=row(.1835,.004,-.040);skin([e,f],s,M.satin,I,'Signal_Step',{n:()=>V(d[0],.3,d[1]).normalize()})}
 const cv=skin(disc([.001,.34,.67,.88,1],()=>.0012),s,M.cover,I,'Cover');cv.renderOrder=3;cv.castShadow=false;
 {const l=eyeLine.map(([u,v])=>{const q=eyeAt(u,v,.0012);q.z*=s;return q});tube(l,.0046,M.rubber,I,true,120).name='Cover_Seal'}
 if(s<0){const o=[c[0]+.012,c[1]-.050],at=(u,v,h)=>{const q=eyeAt(u,v,h);q.z*=s;return q},rim=(a,k)=>{let r=.01;while(r<.30){const u=o[0]+Math.cos(a)*r,v=o[1]+Math.sin(a)*r,q=eyeAt(u,v);if(eyeOut(q.x,q.y,q.z)>-.006)break;r+=.008}return r*k};
  for(let i=0;i<9;i++){const a=i/9*2*PI+.35*Math.sin(i*5.1),L=rim(a,[1,.62,1,.8,1,.55,1,1,.7][i]),l=[];for(let j=0;j<=8;j++){const r=.006+L*j/8,b=a+.10*Math.sin(j*1.7+i*2.3),w=.0011*(1-j/11);l.push([at(o[0]+Math.cos(b)*r-Math.sin(b)*w,o[1]+Math.sin(b)*r+Math.cos(b)*w,.0024),at(o[0]+Math.cos(b)*r+Math.sin(b)*w,o[1]+Math.sin(b)*r-Math.cos(b)*w,.0024)])}ribbon(l,M.crack,I).name='Crack'}
  for(const [v0,tl] of [[-.012,.16],[.062,-.10]]){const l=[];for(let j=0;j<=16;j++){const u=lerp(-.125,.150,j/16),v=c[1]+v0+tl*u;l.push([at(c[0]+u,v-.017,.0036),at(c[0]+u,v+.017,.0036)])}const m=ribbon(l,M.tape,I);m.castShadow=false;m.name='Tape'}}});
function noseStyle(i){NOSE.fixed.forEach(o=>o.visible=!i);NOSE.pop.forEach(o=>o.visible=!!i)}noseStyle(0);
// the filler flap behind the driver, and a short aerial
{const Q=pieces.Quarter_RL.children[0],g=new T.Group();g.name='Fuel_Stock';Q.add(g);const c=[-1.235,.800],disc=(r,l)=>Array.from({length:7},(_,i)=>Array.from({length:33},(_,j)=>{const a=j/32*2*PI,k=i/6*r,x=c[0]+Math.cos(a)*k,z=c[1]+Math.sin(a)*k*.92,q=V(x,topY(x,z),z);return q.addScaledVector(hullN(q),l)}));
 skin(disc(.0775,.0016),-1,M.gap,g,'Fuel_Gap');skin(disc(.0735,.0038),-1,SKIN,g,'Fuel_Flap',{hem:'z',deep:.004});
 const x=-1.86,z=.76,y=topY(x,z);cyl(.011,.016,.022,M.black,x,y+.008,z,pieces.Quarter_RR.children[0],null,14);rod(V(x,y+.015,z),V(x-.16,y+.60,z+.02),.0026,M.satin,pieces.Quarter_RR.children[0],6)}

/* ---------- 5. the trunk: one load, between the rear wheels ---------- */
const TRUNK={floor:.520,x:[-1.462,-2.258],z:.590,load:-1.880,open:1.1},cargo=[null],struts=[];
{const U=grp();U.name='Trunk';const [x0,x1]=TRUNK.x,f=TRUNK.floor,zx=x=>Math.min(TRUNK.z,lineZ(x)-.036),top=(x,z)=>topY(x,z)-.020,row=n=>Array.from({length:n+1},(_,i)=>i/n);
 ribbon([[-.60],[.60]].map(([z])=>[V(x0,f,z),V(x1,f,z)]),M.interior,U).name='Trunk_Floor';M.interior.side=T.DoubleSide;
 sides(s=>ribbon(row(14).map(t=>{const x=lerp(x0,x1,t),z=zx(x);return [V(x,top(x,z),s*z),V(x,f,s*(z-.012))]}),M.interior,U));
 [x0,x1].forEach(x=>ribbon(row(14).map(t=>{const z=lerp(-1,1,t)*zx(x);return [V(x,top(x,Math.abs(z)),z),V(x,f,z)]}),M.interior,U));
 for(let i=-6;i<=6;i++)rbox(.74,.006,.016,M.rubber,(x0+x1)/2,f+.003,i*.072,U,0,0,0,.002);                                                       // ribbed mat
 // rubber seal round the opening, the lid's inner panel, its latch
 {const l=[],pt=(x,z)=>V(x,topY(x,Math.abs(z))-.013,z);for(const t of row(24))l.push(pt(lerp(P.trunk-.012,trunkR(.6)+.012,t),lineZ(lerp(P.trunk,-2.24,t))-.014));for(const t of row(20)){const z=lerp(.606,-.606,t);l.push(pt(trunkR(z)+.012,z))}for(const t of row(24)){const x=lerp(trunkR(.6)+.012,P.trunk-.012,t);l.push(pt(x,-lineZ(x)+.014))}for(const t of row(8))l.push(pt(P.trunk-.012,lerp(-.62,.62,t)));tube(l,.007,M.rubber,U,false,160).name='Trunk_Seal'}
 const inner=(g,d,m,n)=>skin(mirror(lay(12,12,(w,u)=>{let z=w*.6,x=0;for(let i=0;i<4;i++){x=lerp(trunkR(z)+g,P.trunk-g,u);z=w*(lineZ(x)-g)}return [x,z]},-d)),1,m,lid,n,{n:q=>hullN(V(q.x,q.y+d,q.z)).negate()});
 inner(.022,.012,M.interior,'TrunkLid_Inner');inner(.110,.026,M.gap,'TrunkLid_Panel');rbox(.05,.05,.07,M.satin,trunkR(0)+.045,topY(-2.24,0)-.040,0,lid,0,0,0,.008);
 rbox(.045,.045,.09,M.satin,x1+.018,topY(x1,0)-.060,0,U,0,0,0,.008);
 // two gas struts
 sides(s=>{const a=V(-2.000,.880,s*.556),b=V(-1.735,.945,s*.556),t=mesh(new T.CylinderGeometry(.0095,.0095,.235,12),M.black,U),r=mesh(new T.CylinderGeometry(.0045,.0045,1,10),M.chrome,U);mesh(new T.SphereGeometry(.013,12,10),M.satin,U,a.x,a.y,a.z);struts.push({a,b,t,r})});
 // what rides in it: the same crate and duffel bag the first car carries
 const x=TRUNK.load,g=sub(body,'Cargo_Trunk_Crate'),y=f+.158;rbox(.5,.3,.82,M.wood,x,y,0,g,0,0,0,.008);sides(s=>rbox(.52,.04,.03,M.woodD,x,y,s*.4,g,0,0,0,.006));[-.14,.14].forEach(z=>rbox(.51,.31,.02,M.woodD,x,y,z,g,0,0,0,.004));sides(s=>rbox(.06,.035,.02,M.steel,x,y+.105,s*.38,g,0,0,0,.006));
 sides(s=>{for(let i=0;i<4;i++)rbox(.012,.066,.80,M.wood,x+s*.254,y-.112+i*.075,0,g,0,0,0,.003)});sides(s=>rbox(.028,.012,.86,M.canvas,x+s*.13,y+.156,0,g,0,0,0,.003));cargo.push(g);
 const d=sub(body,'Cargo_Trunk_Duffel'),h=f+.122;capsule(V(x,h,-.43),V(x,h,.43),.14,M.canvas,d).scale.set(1.05,1,.85);[-.14,.14].forEach(z=>{mesh(new T.TorusGeometry(.128,.0085,8,28,PI),M.black,d,x,h+.062,z,0,PI/2,0).scale.set(.9,.62,1);const b=mesh(new T.TorusGeometry(.144,.010,8,36),M.black,d,x,h,z*1.55,0,PI/2,0);b.rotation.set(0,PI/2,0)});rod(V(x+.05,h+.117,-.36),V(x+.05,h+.117,.36),.005,M.steel,d,8);cargo.push(d)}
const _sa=V(0,0,0),_sb=V(0,0,0),_up=V(0,1,0);
function lidPose(k){const a=-TRUNK.open*ease(clamp(k,0,1)),c=Math.cos(a),q=Math.sin(a);pieces.TrunkLid.rotation.z=a;const o=pieces.TrunkLid.userData.base;
 for(const {a:A,b:B,t,r} of struts){const x=B.x-o.x,y=B.y-o.y;_sb.set(o.x+x*c-y*q,o.y+x*q+y*c,B.z);_sa.subVectors(_sb,A);const L=_sa.length();_sa.multiplyScalar(1/L);t.position.copy(A).addScaledVector(_sa,.1175);t.quaternion.setFromUnitVectors(_up,_sa);r.position.copy(A).add(_sb).multiplyScalar(.5);r.quaternion.copy(t.quaternion);r.scale.y=L}}
lidPose(0);

/* ---------- 6. a pair of racing stripes, painted on: each piece carries its own length of them ---------- */
const stripes=[];
{const zc=.168,zw=.078,on=(rows,p,s,n)=>{const m=skin(rows,s,STRIPE,p,n);m.receiveShadow=true;m.castShadow=false;stripes.push(m)},D=body.getObjectByName('Deck'),flat=(a,b,p,n,l)=>sides(s=>on(lay(8,40,(w,u)=>{const z=zc+(w*2-1)*zw;return [lerp(a(z),b(z),u),z]},l||.0016),p,s,n));
 flat(z=>hoodR(z)+G+.003,z=>hoodF(z)-G-.003,pieces.Hood.children[0],'Stripe_Hood');flat(()=>P.trunk+G+.003,()=>P.pit-.001,D,'Stripe_Deck');flat(z=>trunkR(z)+G+.003,()=>P.trunk-G-.003,lid,'Stripe_Trunk');
 const round=(x0,y0,dir,a0,a1,p,n)=>sides(s=>on(Array.from({length:9},(_,i)=>Array.from({length:33},(_,j)=>{const z=zc+(i/4-1)*zw,a=lerp(a0(z),a1(z),j/32),r=shoot(x0,y0,z,dir*Math.cos(a),Math.sin(a),0,1.2),q=V(x0+dir*Math.cos(a)*r,y0+Math.sin(a)*r,z);return q.addScaledVector(hullN(q),.0020)})),p,s,n));
 round(1.90,.40,1,z=>{const x=hoodF(z)+G+.003;return Math.atan2(topY(x,z)-.40,x-1.90)},z=>{const x=noseX(MOUTH.top)-.02;return Math.atan2(MOUTH.top+.004-.40,x-1.90)},pieces.Front_Stock.children[0],'Stripe_Front');
 round(-2.05,.62,-1,z=>{const x=trunkR(z)-G-.003;return Math.atan2(topY(x,z)-.62,-(x+2.05))},z=>-.62,pieces.Bumper_Rear.children[0],'Stripe_Rear');stripes.forEach(m=>m.visible=false)}
