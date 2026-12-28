// The convertible, part two: glass, cockpit, what is underneath, the wheels, and the place where his partner stands.

/* ---------- 1. windshield: curved glass in a black frame, nothing above it ---------- */
const glassAt=(s,t)=>{const zb=.768*s,xb=.668-.185*s*s-.030*s**4,yb=topY(xb,zb)+.002,zt=.580*s,xt=-.040-.090*s*s,yt=P.header-.012-.022*s*s,k=.024*4*t*(1-t);return V(lerp(xb,xt,t)+k*.40,lerp(yb,yt,t)+k*.92,lerp(zb,zt,t))};
const glass={};
{const W=grp();W.name='Windshield';const nu=28,nt=10,pos=[],uv=[],ix=[];for(let i=0;i<=nu;i++)for(let j=0;j<=nt;j++){const q=glassAt(i/nu*2-1,j/nt);pos.push(q.x,q.y,q.z);uv.push(i/nu,j/nt)}for(let i=0;i<nu;i++)for(let j=0;j<nt;j++){const a=i*(nt+1)+j,b=a+nt+1;ix.push(a,b,a+1,b,b+1,a+1)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(ix);g.computeVertexNormals();const m=glass.ws=new T.Mesh(g,M.glass);m.renderOrder=2;m.name='Glass_ws';W.add(m);
 // frame: two pillars and a header, flat bars that follow the glass
 const rail=(pts,w,t,out,mat,name)=>{const n=pts.length,L=[[],[],[],[]],nr=[];pts.forEach((q,i)=>{const d=pts[Math.min(n-1,i+1)].clone().sub(pts[Math.max(0,i-1)]).normalize(),o=out(q,i).clone();o.addScaledVector(d,-o.dot(d)).normalize();const u=d.clone().cross(o).normalize();[[-1,-1],[1,-1],[1,1],[-1,1]].forEach(([a,b],k)=>L[k].push(q.clone().addScaledVector(u,a*w/2).addScaledVector(o,b*t/2)))});
  const P0=[],q4=oq(P0),c=V(0,0,0);for(let i=0;i<n-1;i++)for(let k=0;k<4;k++){const a=L[k][i],b=L[k][i+1],e=L[(k+1)%4][i],f=L[(k+1)%4][i+1];c.copy(a).add(e).multiplyScalar(.5).sub(pts[i]);q4(a,b,e,f,c)}for(const i of [0,n-1]){c.copy(pts[i]).sub(pts[i?n-2:1]);q4(L[0][i],L[1][i],L[3][i],L[2][i],c)}
  const h=new T.BufferGeometry();h.setAttribute('position',new T.Float32BufferAttribute(P0,3));const r=add(new T.Mesh(crease(h,30),mat),W);r.name=name;return r};
 sides(s=>rail(Array.from({length:12},(_,i)=>glassAt(s,lerp(-.045,1.0,i/11))),.052,.030,()=>V(.35,.5,s*.8),M.satin,'Pillar_A_'+(s<0?'L':'R')));
 rail(Array.from({length:25},(_,i)=>{const q=glassAt(lerp(-1.02,1.02,i/24),1);return q.add(V(-.006,.004,0))}),.052,.034,()=>V(.42,.9,0),M.satin,'Header');
 sides(s=>{const q=glassAt(s*.985,.992),g=new T.Group();g.position.copy(q).add(V(-.004,.004,0));g.rotation.set(s*.42,-s*.30,-.42);W.add(g);rbox(.064,.036,.066,M.satin,0,-.001,0,g,0,0,0,.012);cyl(.007,.007,.006,M.steel,0,.018,0,g,null,8)});
 ribbon(Array.from({length:25},(_,i)=>{const u=i/24*2-1,a=glassAt(u,0),b=glassAt(u,.055);return [a.add(V(.004,.004,0)),b.add(V(.004,.004,0))]}),M.black,W);
 // mirror on the glass, wipers, and the black panel they park on
 rbox(.030,.055,.215,M.satin,-.018,1.232,0,W,0,0,-.12,.012);rbox(.004,.043,.200,M.chrome,-.035,1.231,0,W,0,0,-.12,.002);rod(V(.005,1.262,0),V(-.010,1.245,0),.007,M.satin,W);
 const cw=[];for(let i=0;i<=30;i++){const u=i/15-1,z=.745*u,a=hoodR(z)-.012,b=.668-.185*u*u-.030*u**4;cw.push([V(a,topY(a,z)-.014,z),V(b-.004,topY(b,z)-.005,z)])}ribbon(cw,M.matte,body).name='Cowl';sides(s=>{const l=[];for(let i=0;i<=12;i++){const x=lerp(P.door[0]+.004,.395,i/12),a=Math.max(.52,.768*Math.sqrt(clamp((.668-x)/.200,0,1))-.02),b=rim(x)-.004;l.push([V(x,topY(x,a)-.004,s*a),V(x,topY(x,b)-.004,s*b)])}ribbon(l,M.matte,body).name='Cowl_Corner'});
 [[-.56,.02,'L'],[.06,.62,'R']].forEach(([a,b,n])=>{const f=(z,o)=>{const u=z/.768,x=.705-.185*u*u;return V(x,topY(x,z)+o,z)},w=piece('Wiper_'+n,f(a,0)),g=z=>{const q=glassAt(z/.768,.075);return q.add(V(.010,.014,0))};bar(f(a,.004),g(lerp(a,b,.55)),.014,.008,M.satin,w,V(.4,.9,0));tube([g(lerp(a,b,.10)),g(lerp(a,b,.55)),g(b)],.006,M.black,w);cyl(.012,.014,.020,M.black,f(a,0).x,f(a,.004).y,a,w,null,12)})}

/* ---------- 2. cockpit: the driver's side is a sports car, the other side has been gutted for his partner ---------- */
let steerW;const DX=P.seat[0],DZ=P.seat[2];
{const y0=P.floor,C=grp();C.name='Cockpit';
 rbox(1.62,.020,1.60,M.interior,-.145,y0-.010,.02,C,0,0,0,.004);rbox(.020,.655,1.40,M.interior,P.pit-.004,.5525,0,C,0,0,0,.004).name='Bulkhead';
 sides(s=>{rbox(1.60,.46,.020,M.interior,-.145,.47,s>0?.808:-.735,C,0,0,0,.004).name='Cockpit_Wall_'+(s<0?'L':'R')});rbox(.020,.60,1.52,M.interior,.650,.540,0,C,0,0,0,.004).name='Firewall';                                                                     // sills
 // dash: a soft top that tucks under the glass, and the panel below it
 const prof=[[.640,.862],[.52,.872],[.36,.890],[.265,.893],[.225,.876],[.214,.835],[.236,.735],[.300,.655],[.420,.560],[.60,.52]],rows=Array.from({length:21},(_,i)=>{const z=(i/20*2-1)*.735;return new T.CatmullRomCurve3(prof.map(q=>V(q[0]-.10*(z/.735)**2*(q[1]>.8?1:.5),q[1],z)),false,'catmullrom',.35).getPoints(30)});
 const pd=[],q4=oq(pd);for(let i=0;i<20;i++)for(let j=0;j<30;j++)q4(rows[i][j],rows[i+1][j],rows[i][j+1],rows[i+1][j+1],V(-.3,rows[i][j].y>.8?1:.1,0));const dg=new T.BufferGeometry();dg.setAttribute('position',new T.Float32BufferAttribute(pd,3));add(new T.Mesh(crease(dg,50),M.vinyl),C).name='Dash';
 // the driver's gauges, in a binnacle of their own
 {const g=new T.Group();g.name='Gauges';g.position.set(.150,.846,DZ);g.rotation.z=-.10;C.add(g);const q=(a,b,y0,r)=>{const h=new T.Shape();h.moveTo(-a,y0+r);h.lineTo(-a,0);h.absellipse(0,0,a,b,PI,0,true);h.lineTo(a,y0+r);h.quadraticCurveTo(a,y0,a-r,y0);h.lineTo(-a+r,y0);h.quadraticCurveTo(-a,y0,-a,y0+r);return h},o=q(.198,.094,-.062,.022);o.holes.push(q(.184,.081,-.049,.016));
  const e=new T.ExtrudeGeometry(o,{depth:.19,bevelEnabled:true,bevelThickness:.004,bevelSize:.004,bevelSegments:2,curveSegments:28});e.rotateY(PI/2);mesh(crease(e,35),M.leatherB,g,0,0,0);const f=new T.ShapeGeometry(q(.186,.083,-.051,.016),28);f.rotateY(-PI/2);mesh(f,M.black,g,.042,0,0);
  [[-.092,.010,.052],[.028,.010,.052],[.130,-.006,.034],[-.030,-.034,.013]].forEach(([z,y,r],i)=>{const c=new T.Mesh(new T.CircleGeometry(r,32),M.gauge);c.rotation.y=-PI/2;c.position.set(.0405,y,z);g.add(c);const h=mesh(new T.TorusGeometry(r,.0032,8,32),M.chrome,g,.040,y,z);h.rotation.y=PI/2;const k=[.5,-.7,.2,1][i];bar(V(.038,y,z),V(.038,y+r*.70*Math.cos(k),z+r*.70*Math.sin(k)),.0045,.002,M.acc,g,V(1,0,0))})}
 // steering column and wheel
 {const c=V(-.050,.806,DZ),k=24*PI/180;rod(V(.24,.735,DZ),c,.020,M.satin,C);steerW=new T.Group();steerW.name='Steering_Wheel';steerW.position.copy(c);C.add(steerW);mesh(new T.TorusGeometry(.165,.0150,10,44),M.leatherB,steerW);
  steerW.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(V(0,0,1),V(Math.sin(k),Math.cos(k),0),V(-Math.cos(k),Math.sin(k),0)));for(const a of [0,PI,-PI/2]){const m=rbox(.120,.030,.010,M.alloy,Math.cos(a)*.090,Math.sin(a)*.090,-.006,steerW,0,0,a,.003)}cyl(.048,.054,.026,M.leatherB,0,0,0,steerW,'z',24)}
 // console with a gear stick, kept narrow on his partner's side, and the driver's bucket seat, low and laid back
 rbox(1.10,.225,.140,M.vinyl,-.340,y0+.118,-.034,C,0,0,0,.030);rbox(.34,.050,.122,M.satin,-.060,.482,-.034,C,0,0,.05,.014);cyl(.028,.043,.035,M.leatherB,-.080,.515,-.028,C,null,18);rod(V(-.080,.52,-.028),V(-.110,.625,-.028),.008,M.steel,C);mesh(new T.SphereGeometry(.027,18,14),M.black,C,-.112,.642,-.028).name='Shifter';
 {const g=new T.Group();g.name='Seat_Driver';g.position.set(DX,0,DZ);C.add(g);const sh=(pts,w,b,z,m)=>ext(pts,w,m||M.leatherB,z||0,b,g);
  sh([[-.155,.262],[.275,.268],[.325,.325],[.318,.386],[.285,.404],[.10,.356],[-.08,.350],[-.155,.380]],.330,.018);sides(s=>sh([[-.155,.262],[.270,.266],[.332,.335],[.300,.428],[.14,.446],[-.10,.440]],.046,.020,s*.205));
  sh([[-.120,.345],[-.158,.470],[-.305,.920],[-.340,1.010],[-.375,1.045],[-.415,1.030],[-.420,.970],[-.268,.440],[-.225,.340]],.270,.024);sides(s=>sh([[-.105,.400],[-.112,.500],[-.215,.800],[-.280,.920],[-.355,.940],[-.375,.890],[-.245,.430]],.050,.020,s*.190));
  sides(s=>rbox(.012,.100,.014,M.chrome,-.388,1.070,s*.060,g,0,0,.24,.003));sh([[-.352,1.082],[-.370,1.200],[-.398,1.224],[-.432,1.208],[-.428,1.080]],.190,.020);rbox(.42,.050,.40,M.satin,.060,.268,0,g,0,0,0,.010)}
 // his partner's side: bare floor, the bolts the seat came off, and an ammunition crate full of spare magazines where a passenger's feet would go
 for(const [x,z] of [[-.90,.17],[-.90,.63],[-.17,.12],[-.17,.70]])cyl(.014,.014,.012,M.steel,x,y0+.006,z,C,null,8);
 {const g=new T.Group();g.name='Magazine_Crate';g.position.set(.055,y0,.405);g.rotation.y=.05;C.add(g);const L=.27,W=.48,H=.165,t=.014;for(const x of [-L/2,L/2])for(let i=0;i<2;i++)rbox(t,H/2-.004,W,M.wood,x,H*(.25+.5*i),0,g,0,0,0,.003);for(const z of [-W/2,W/2])for(let i=0;i<2;i++)rbox(L,H/2-.004,t,M.wood,0,H*(.25+.5*i),z,g,0,0,0,.003);rbox(L,.012,W,M.woodD,0,.008,0,g,0,0,0,.002);sides(s=>sides(q=>rbox(.024,H+.004,.024,M.woodD,s*(L/2-.014),H/2,q*(W/2-.014),g,0,0,0,.003)));sides(s=>rbox(L+.020,.010,.030,M.satin,0,H*.55,s*W*.28,g,0,0,0,.002));
  for(let i=0;i<8;i++){const m=curvedMag(g,.205,i%3===1?M.rfMetal:M.prust,true);m.position.set(-.070+.010*Math.sin(i*2.1),.034,-.195+i*.055);m.rotation.set(.05*Math.sin(i*3.7),PI,PI*.0+.10*Math.sin(i*1.3));m.scale.y=-1}}}

/* ---------- 3. underneath: floor, axles, the hitch. The middle of the nose is left empty for a rocket launcher ---------- */
{rbox(3.18,.022,1.02,M.gap,-.310,.222,0,body,0,0,0,.004).name='Underbody';sides(s=>rbox(1.90,.022,.36,M.gap,-.035,.224,s*.66,body,0,0,0,.004));sides(s=>rbox(.86,.022,.22,M.gap,1.79,.300,s*.40,body,0,0,0,.004));rbox(.98,.018,.62,M.gap,1.83,.345,0,body,0,0,0,.004);rbox(.62,.12,.40,M.dsteel,1.04,.285,0,body,0,0,0,.03);
 sides(s=>{tube([V(.95,.215,.10*s),V(.60,.190,.12*s),V(-.95,.190,.14*s),V(-1.5,.255,.17*s),V(-2.05,.33,.23*s),V(-2.32,.322,.23*s)],.024,M.rust,body);rbox(.32,.11,.40,M.rust,-2.10,.310,s*.36,body,0,0,0,.05)});
 const H=grp();H.name='TowHitch';rbox(.07,.07,.92,M.satin,-2.20,.420,0,H,0,0,0,.012);sides(s=>bar(V(-2.20,.42,s*.40),V(-1.92,.36,s*.40),.05,.012,M.satin,H,V(0,0,1)));rbox(.36,.075,.075,M.satin,-2.36,.420,0,H,0,0,0,.010);rbox(.010,.052,.052,M.black,-2.541,.420,0,H,0,0,0,.004);
 rbox(.15,.05,.05,M.brushed,-2.605,.420,0,H,0,0,0,.008);rbox(.045,.18,.07,M.brushed,-2.680,.367,0,H,0,0,0,.010);rbox(.13,.026,.09,M.brushed,-2.725,.300,0,H,0,0,0,.008);cyl(.014,.016,.04,M.chrome,P.ball[0],.33,0,H,null,14);mesh(new T.SphereGeometry(.028,24,16),M.chrome,H,P.ball[0],P.ball[1],0).name='TowBall';
 cyl(.007,.007,.13,M.chrome,-2.50,.420,0,H,'z',10);sides(s=>mesh(new T.TorusGeometry(.018,.005,8,18),M.dsteel,H,-2.52,.372,s*.06,PI/2,0,0))}

/* ---------- 4. wheels. Its own worn five-spoke alloys stand in for the first car's stock steelies; the two you can buy are the kit's ---------- */
function alloyWheel(r,w){const g=wheel(r,w,0,false),rr=r*.66,fz=w/2*.80;g.children.slice(1).forEach(o=>g.remove(o));   // the kit's tire, with this car's own rim in it
 lathe([[r*.60,-w*.43],[rr,-w*.40],[rr-.012,-w*.20],[rr-.014,fz-.030],[rr+.002,fz-.006],[rr+.006,fz+.004],[rr-.004,fz+.008],[rr-.014,fz-.002],[rr-.020,fz-.020]],M.alloy,g,56);cyl(rr-.030,rr-.030,.006,M.gap,0,0,fz-.115,g,'z',40);
 const sp=crease(exg(new T.Shape(shp([[-.040,.030],[-.034,rr*.40],[-.050,rr*.72],[-.066,rr-.012],[-.034,rr-.010],[-.018,rr*.74],[0,rr*.55],[.018,rr*.74],[.034,rr-.010],[.066,rr-.012],[.050,rr*.72],[.034,rr*.40],[.040,.030]]).getPoints()),.020,.005,{bevelSegments:2}),38),a=sp.attributes.position;for(let i=0;i<a.count;i++)a.setZ(i,a.getZ(i)-.020*(1-(a.getY(i)/rr)**2));
 for(let i=0;i<5;i++)mesh(sp,M.alloy,g,0,0,fz-.018,0,0,i/5*PI*2);lathe([[.066,fz-.050],[.062,fz-.022],[.046,fz-.014],[.001,fz-.012]],M.alloy,g,30);cyl(.026,.026,.006,M.satin,0,0,fz-.011,g,'z',24);
 inst(Array.from({length:5},(_,i)=>{const k=i/5*PI*2+PI/5+PI/2;return [Math.cos(k)*.052,Math.sin(k)*.052,fz-.018]}),new T.CylinderGeometry(.010,.010,.016,6).rotateX(PI/2),M.chrome,g);cyl(rr*.62,rr*.62,.018,M.dsteel,0,0,fz-.090,g,'z',36);return g}
let wheelsG=null;const TRACK=[.822,.838];
function buildWheels(){if(wheelsG)car.remove(wheelsG);wheelsG=new T.Group();wheelsG.name='Wheels';car.add(wheelsG);const st=STANCES[state.stance][1];
 [P.fa,P.ra].forEach((x,k)=>{const r=k?st.r:st.f,w=(k?.305:.262)+st.w;sides(s=>{const q=state.rim?wheel(r,w,state.rim,state.rim===2):alloyWheel(r,w);q.name='Wheel_'+(k?'R':'F')+(s<0?'L':'R');q.position.set(x,r,s*(TRACK[k]-.003));if(s<0)q.rotation.y=PI;q.rotation.z=x*.7+s;wheelsG.add(q)});if(k)cyl(.030,.030,1.3,M.satin,x,r,0,wheelsG,'z',14);else sides(s=>cyl(.026,.026,.36,M.satin,x,r,s*.50,wheelsG,'z',14));if(k)rbox(.24,.20,.22,M.satin,x,r,0,wheelsG,0,0,0,.05)});body.position.y=st.b}

/* ---------- 5. where his partner stands: a round steel plate that turns under his boots, and rings for his safety belt. No cage, no shield: what protects him is an upgrade ---------- */
const turret=new T.Group();turret.name='Partner_Turn';turret.position.set(P.stand[0],0,P.stand[1]);body.add(turret);
{const B=grp(),[ax,az]=P.stand,r=.285,y=P.plate;B.name='Turn_Base';cyl(r+.006,r+.010,.009,M.dsteel,ax,P.floor+.0045,az,B,null,48);
 cyl(r,r,.0075,M.dsteel,0,y-.00375,0,turret,null,48);for(let i=-3;i<=3;i++)rbox(2*Math.sqrt((r-.020)**2-(i*.074)**2),.004,.011,M.satin,0,y+.0012,i*.074,turret,0,0,0,.0015);inst(Array.from({length:10},(_,i)=>{const a=(i+.5)/10*PI*2;return [Math.cos(a)*(r-.014),y+.002,Math.sin(a)*(r-.014),PI/2]}),new T.CylinderGeometry(.007,.007,.006,6).rotateX(PI/2),M.steel,turret);
 for(const a of [2.55,-2.45])mesh(new T.TorusGeometry(.019,.0045,8,20),M.steel,turret,Math.cos(a)*(r-.050),y+.016,Math.sin(a)*(r-.050),0,-a,0)}

/* ---------- 6. paint: every painted piece takes its dust, mud and rust from its place on the car, not from its own shape. Runs last ---------- */
// sides: straight on, so the rust sits round the wheel openings. Bumper covers: the picture runs on round the corner. Hood, deck and trunk: a little askew, so left and right differ.
function paintMap(){body.updateMatrixWorld(true);const v=V(0,0,0),on=new Set([M.paint,M.paintD,M.paint2,STRIPE]),kept=[...rcache.values()];body.traverse(o=>{if(!o.isMesh||!on.has(o.material))return;if(kept.includes(o.geometry))o.geometry=o.geometry.clone();
 const a=o.geometry.attributes.position,u=new Float32Array(a.count*2),k=/^(Front_|Headlamp)/.test(o.name)?1:/^Bumper_Rear/.test(o.name)?2:/^(Fender|Door|Quarter|Rocker)/.test(o.name)?0:3;
 for(let i=0;i<a.count;i++){v.fromBufferAttribute(a,i).applyMatrix4(o.matrixWorld);const w=.45*(.95-Math.abs(v.z)),x=k===1?v.x+w:k===2?v.x-w:k===3?v.x+v.z*.4:v.x;u[i*2]=(x+SIZE.len/2)/SIZE.len;u[i*2+1]=v.y/SIZE.high}o.geometry.setAttribute('uv',new T.BufferAttribute(u,2))})}
