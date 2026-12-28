// Engines, radiators and springs: what shows once a hood, a fender or a nose is gone. Shared by every vehicle, like kit.js.
// The engine is the first car's own (garage.html, engineCore), drawn in the first car's numbers: crank at (1.55, .62, 0), fan belt at x 1.94, top of the intake .98.
// A vehicle hangs it where it belongs with engines(mount, x, y, scale). What sticks out of the hood (shaker, blower) is the vehicle's own and stands on it.
const EM=[cl(std({map:rustT,color:0xc08a5a,roughness:.85,metalness:.2})),cl(std({color:0xb5591c,roughness:.5,metalness:.25})),cl(std({color:0xb5591c,roughness:.5,metalness:.25})),M.satin];
function engineCore(g,tier){const blk=EM[tier],vc=[EM[0],EM[1],M.chrome,M.alu][tier],wire=[M.black,M.acc,M.acc,M.black][tier],hd=[EM[0],EM[1],M.alu,M.alu][tier],ex=[M.rust,M.dsteel,M.chrome,M.satin][tier];
 const CR=V(1.55,.62,0),th=.62,ax=s=>V(0,Math.cos(th),s*Math.sin(th)),pp=s=>V(0,-Math.sin(th),s*Math.cos(th)),at=(s,d,o,x)=>CR.clone().setX(x==null?1.55:x).addScaledVector(ax(s),d).addScaledVector(pp(s),o||0);
 rbox(.56,.12,.3,M.dsteel,1.55,.5,0,g,0,0,0,.02);rbox(.62,.22,.36,blk,1.55,.67,0,g,0,0,0,.02);
 sides(s=>{let c=at(s,.17);rbox(.6,.17,.17,blk,1.55,c.y,c.z,g,s*th,0,0,.015);c=at(s,.28);rbox(.6,.06,.18,hd,1.55,c.y,c.z,g,s*th,0,0,.012);
  c=at(s,.335);rbox(.58,.055,.15,vc,1.55,c.y,c.z,g,s*th,0,0,.022);c=at(s,.366,.04);inst([-.24,-.08,.08,.24].map(x=>[1.55+x,c.y,c.z,s*th,0,0]),BOLT,M.steel,g);
  const px=[1.34,1.48,1.62,1.76];
  if(tier<2){c=at(s,.25,.11);rbox(.56,.06,.06,ex,1.55,c.y-.02,c.z+s*.03,g,s*th*.5,0,0,.02);px.forEach(x=>{const q=at(s,.25,.11,x);rbox(.05,.05,.05,ex,x,q.y,q.z,g,s*th,0,0,.01)});
   tube([V(1.45,c.y-.04,c.z+s*.05),V(1.4,.52,s*.33),V(1.25,.34,s*.32),V(1.0,.3,s*.3)],.024,ex,g)}
  else{px.forEach((x,i)=>{const q=at(s,.25,.11,x);tube([q,q.clone().add(V(0,-.03,s*.06)),V(x*.6+1.5*.4,.6,s*.335),V(1.5+(i-1.5)*.012,.5,s*.34)],.016,ex,g)});
   cyl(.03,.03,.08,ex,1.5,.47,s*.34,g,null,14);tube([V(1.5,.44,s*.34),V(1.4,.34,s*.33),V(1.0,.3,s*.3)],.026,ex,g)}
  px.forEach(x=>{const q=at(s,.3,.095,x+.07);cyl(.009,.009,.035,M.black,q.x,q.y,q.z,g,'z',8).rotation.x=s*(th-PI/2);
   tube([V(1.23,.985,0),V(1.27,1.0,s*.08),V(x+.07,.985,s*.19),V(x+.07,.93,s*.285),q.clone().add(pp(s).multiplyScalar(.02))],.0045,wire,g,false,24)})});
 cyl(.03,.03,.07,M.satin,1.23,.95,0,g,null,12);cyl(.05,.05,.04,M.black,1.23,.99,0,g,null,14);rbox(.04,.27,.22,blk,1.875,.66,0,g,0,0,0,.015);
 cyl(.085,.085,.03,M.satin,1.915,.56,0,g,'x',24);cyl(.05,.05,.07,blk,1.9,.78,0,g,'x',16);cyl(.065,.065,.025,M.satin,1.935,.78,0,g,'x',22);
 cyl(.06,.06,.14,M.alu,1.86,.86,-.24,g,'x',18);cyl(.045,.045,.025,M.satin,1.935,.86,-.24,g,'x',18);cyl(.05,.05,.1,M.dsteel,1.87,.82,.24,g,'x',16);cyl(.05,.05,.025,M.satin,1.935,.82,.24,g,'x',18);
 tube([V(1.94,.475,0),V(1.94,.56,-.088),V(1.94,.86,-.287),V(1.94,.907,-.24),V(1.94,.847,0),V(1.94,.872,.24),V(1.94,.82,.292),V(1.94,.56,.088)],.008,M.black,g,true,80);
 cyl(.05,.05,.18,M.dsteel,1.32,.52,-.22,g,'x',14);cyl(.04,.04,.1,M.acc,1.7,.53,.22,g,null,14);rod(V(1.7,.66,.19),V(1.74,.97,.28),.005,M.steel,g);mesh(new T.TorusGeometry(.016,.004,6,14),M.acc,g,1.745,.985,.285,0,0,0);
 sides(s=>{rbox(.08,.07,.1,M.black,1.62,.58,s*.25,g,0,0,0,.015);rbox(.06,.16,.05,M.dsteel,1.62,.47,s*.37,g,0,0,0,.008)});cyl(.15,.18,.26,blk,1.11,.62,0,g,'x',24);
 // intake: an air cleaner on the first two, bare throats for the shaker on the third, a flat plate for the blower on the fourth
 if(tier===0){rbox(.5,.06,.22,EM[0],1.55,.95,0,g,0,0,0,.015);cyl(.17,.17,.06,M.dsteel,1.55,.955,0,g,null,28);rbox(.16,.05,.08,M.dsteel,1.78,.95,0,g,0,0,0,.015)}
 if(tier===1){rbox(.5,.06,.22,M.alu,1.55,.95,0,g,0,0,0,.015);cyl(.18,.18,.065,M.chrome,1.55,.957,0,g,null,32);cyl(.02,.02,.02,M.chrome,1.55,.995,0,g,null,10)}
 if(tier===2){rbox(.5,.06,.22,M.alu,1.55,.95,0,g,0,0,0,.015);[1.38,1.55,1.72].forEach(x=>cyl(.045,.045,.05,M.alu,x,.985,0,g,null,16))}
 if(tier===3)rbox(.58,.06,.38,M.alu,1.45,.965,0,g,0,0,0,.015)}
// all four, one mesh per paint each, hidden until something is open: Engine_T1 to Engine_T4
function engines(mount,x,y,k){return [0,1,2,3].map(t=>{const g=sub(mount,'Engine_T'+(t+1));g.position.set(x,y,0);g.scale.setScalar(k||1);engineCore(g,t);const o=bake(g,mount);o.visible=false;return o})}
// radiator: a core between two tanks, a frame, one big fan or two small ones behind it. x, y = the middle, w = across, h = high, lean = how far its top tips back
function radiator(g,x,y,w,h,lean,fans){const q=sub(g);q.position.set(x,y,0);q.rotation.z=lean||0;rbox(.045,h-.07,w-.07,M.grille,0,0,0,q,0,0,0,.004);sides(s=>{rbox(.060,h,.045,M.satin,0,0,s*(w/2-.022),q,0,0,0,.010);rbox(.064,.040,w,M.satin,0,s*(h/2-.018),0,q,0,0,0,.010)});
 for(let i=1;i<6;i++)rbox(.047,h-.08,.004,M.dsteel,0,0,lerp(-w/2,w/2,i/6),q,0,0,0,.001);cyl(.026,.026,.016,M.alu,0,h/2+.006,w*.30,q,null,16);
 const r=fans===2?Math.min(h*.40,w*.21):Math.min(h*.46,w*.40);for(const z of fans===2?[-w*.24,w*.24]:[0]){cyl(r+.012,r+.012,.040,M.blackD,-.050,0,z,q,'x',30,true);cyl(.034,.034,.036,M.satin,-.046,0,z,q,'x',18);for(let i=0;i<6;i++){const a=i/6*PI*2,b=rbox(.006,r*.86,.046,M.satin,-.050,Math.cos(a)*r*.50,z+Math.sin(a)*r*.50,q,a,0,0,.002);b.rotation.order='XYZ';b.rotateY(.45)}
  for(const a of [.6,2.7,4.8])bar(V(-.034,0,z),V(-.034,Math.cos(a)*r,z+Math.sin(a)*r),.014,.006,M.satin,q,V(1,0,0))}return q}
function battery(g,x,y,z){rbox(.25,.19,.17,M.black,x,y,z,g,0,0,0,.02);cyl(.012,.012,.02,M.acc,x-.07,y+.105,z+.04,g,null,10);cyl(.012,.012,.02,M.steel,x+.07,y+.105,z+.04,g,null,10);rbox(.30,.02,.21,M.dsteel,x,y-.105,z,g,0,0,0,.004);rbox(.020,.012,.20,M.dsteel,x,y+.101,z,g,0,0,0,.003)}
const washer=(g,x,y,z)=>{rbox(.15,.17,.13,M.white,x,y,z,g,0,0,0,.03);cyl(.024,.024,.018,M.black,x+.02,y+.092,z,g,null,14)};
// brake booster and master cylinder, bolted to the firewall at x
const booster=(g,x,y,z,k=1)=>{cyl(.115*k,.115*k,.075*k,M.satin,x+.045*k,y,z,g,'x',26);cyl(.075*k,.100*k,.030*k,M.satin,x+.095*k,y,z,g,'x',24);rbox(.14*k,.045*k,.055*k,M.alu,x+.17*k,y+.01*k,z,g,0,0,0,.008);rbox(.10*k,.045*k,.050*k,M.black,x+.17*k,y+.052*k,z,g,0,0,0,.010)};
// a spring round a damper, from a up to b
function coilover(g,a,b,r,n){const d=b.clone().sub(a),L=d.length(),u=d.clone().normalize(),w=u.clone().cross(V(1,0,0)).normalize(),e=u.clone().cross(w),l=[];rod(a,b,r*.36,M.satin,g,12);for(let i=0;i<=n*12;i++){const t=i/(n*12),q=t*n*PI*2;l.push(a.clone().addScaledVector(d,lerp(.22,.86,t)).addScaledVector(w,Math.cos(q)*r).addScaledVector(e,Math.sin(q)*r))}add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(l),n*18,r*.16,6,false),M.rust),g);for(const t of [.20,.88])cyl(r*1.18,r*1.18,.010,M.dsteel,0,0,0,g,null,18).position.copy(a).addScaledVector(d,t)}
// a flat bar along a bent line: h high, t thick, its broad side facing along the car
function flatBar(pts,h,t,mat,g,n=30){const p=new T.CatmullRomCurve3(pts,false,'catmullrom',.4).getPoints(n),pos=[],q=oq(pos),R4=p.map(o=>[[1,1],[1,-1],[-1,-1],[-1,1]].map(([a,b])=>V(o.x+a*t/2,o.y+b*h/2,o.z)));for(let i=0;i<n;i++)[V(1,0,0),V(0,-1,0),V(-1,0,0),V(0,1,0)].forEach((d,k)=>q(R4[i][k],R4[i+1][k],R4[i][(k+1)%4],R4[i+1][(k+1)%4],d));for(const [i,s] of [[0,-1],[n,1]])q(R4[i][0],R4[i][1],R4[i][3],R4[i][2],V(0,0,s*Math.sign(p[n].z-p[0].z)));const o=new T.BufferGeometry();o.setAttribute('position',new T.Float32BufferAttribute(pos,3));o.setAttribute('uv',new T.Float32BufferAttribute(new Float32Array(pos.length/3*2),2));return add(new T.Mesh(crease(o,40),mat),g)}
