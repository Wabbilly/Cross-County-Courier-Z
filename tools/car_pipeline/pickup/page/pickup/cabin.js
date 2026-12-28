// The cab from inside: what only the driver sees. Loaded after under.js. Every node is called Cabin_* and is drawn from his seat only, here (the Driver view) and in the game (scripts/run_cabin.gd, which turns
// the needles, swings what hangs from the mirror, wipes the glass and puts a real picture into the mirrors). What it has to find is listed at the end. The seat, the wheel and the plain dash are in pickup.js.
// The first car has round chrome dials and wood. This one is a work truck from fifteen years later: square gauges under a hood, hard plastic, two levers, a radio to talk to the depots.
const cabin=sub(body,'Cabin_Detail'),CB=[cabin],CBN={};          // CB: every top node of it, because some ride on the door, the glass or the wheel
const cabOn=(n,p)=>{const g=sub(p||cabin,n);if(p)CB.push(g);return g};
const CEYE=[.12,1.495,-SIDE],CLOOK=-12.5;                          // his eye, and how far down he looks: the same two numbers as in the game's file (scripts/cars/pickup.gd, cams.Driver)
const CWS={p:[[.940,1.192,-.762],[.940,1.192,.762],[.548,1.712,.664],[.548,1.712,-.664]],n:V(.52,.392,0).normalize()};
const wsP=(u,v,o)=>{const a=CWS.p,q=V(...a[0]).lerp(V(...a[1]),u).lerp(V(...a[3]).lerp(V(...a[2]),u),v);return q.addScaledVector(CWS.n,o||0)};      // a spot on the windshield: u from his side across, v up
{
 Object.assign(M,{cabPad:cl(std({color:0x2b2927,roughness:.86})),cabDark:cl(std({color:0x141312,roughness:.9})),cabPlas:cl(std({color:0x4a443b,roughness:.78})),cabTan:cl(std({color:0x75634a,roughness:.88})),cabSeam:cl(std({color:0x8c7c62,roughness:.9})),
  cabTape:cl(std({color:0x8c8c86,roughness:.6,metalness:.2})),cabPaper:cl(std({color:0xc8b98e,roughness:.95})),cabCloth:cl(std({color:0x8d8068,roughness:.95})),
  cabLit:cl(std({color:0x5c3408,emissive:0xe08a1e,emissiveIntensity:.8,roughness:.5})),cabNeedle:cl(std({color:0xff6a2a,emissive:0xe04410,emissiveIntensity:.8,roughness:.6})),cabDay:cl(std({color:0xffffff,emissive:0xfff4dc,emissiveIntensity:1})),
  cabMirror:cl(std({color:0x9fb0bc,roughness:.15,metalness:.2}))});
 const flat=(p,w,h,mat,x,y,z,rx,ry,rz)=>mesh(new T.PlaneGeometry(w,h),mat,p,x,y,z,rx,ry,rz);
 // ---------- 1. the dash: one long slab, squared off, split by the sun
 ext([[.945,1.180],[.945,1.200],[.80,1.213],[.690,1.211],[.668,1.196],[.670,1.150],[.700,1.150]],1.46,M.cabPad,0,.004,cabin);
 for(const [x,z,l,a] of [[.80,-.05,.17,.4],[.74,-.66,.10,-.5],[.86,.16,.13,-.7]])rbox(.004,.002,l,M.cabSeam,x,1.2155,z,cabin,0,a,0,.0005);
 for(let i=0;i<6;i++)rbox(.007,.004,.48,M.cabDark,.868+i*.012,1.2085-i*.0012,-SIDE,cabin,0,0,0,.001);                                  // where the warm air comes out
 rbox(.020,.130,1.46,M.cabPlas,.684,1.086,0,cabin,0,0,-.10,.006);rbox(.006,.006,1.46,M.alu,.674,1.146,0,cabin,0,0,0,.001);              // the panel under it, with a bright line along its top
 // ---------- 2. the gauges: six squares under a hood, tilted at him, read through the upper half of the wheel
 const CT=.36,CG=sub(cabin,'Cabin_Cluster');CG.position.set(.655,1.250,-SIDE);CG.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(V(0,0,1),V(Math.sin(CT),Math.cos(CT),0),V(-Math.cos(CT),Math.sin(CT),0)));
 ext([[.815,1.200],[.745,1.350],[.606,1.372],[.594,1.366],[.596,1.354],[.728,1.332],[.782,1.200]],.505,M.cabPad,-SIDE,.004,cabin);
 sides(s=>ext([[.780,1.190],[.735,1.345],[.612,1.362],[.628,1.200],[.660,1.165]],.016,M.cabPad,-SIDE+s*.246,.003,cabin));
 rbox(.478,.176,.020,M.cabDark,0,0,-.014,CG,0,0,0,.006);
 const DIAL=[['speed',0,0,12,2,'MPH',10],['tach',1,0,8,1,'RPM x1000',5.5],['fuel',2,0,4,2,'FUEL',0],['temp',3,0,4,2,'TEMP',3],['oil',0,1,4,2,'OIL',0],['nos',1,1,5,1,'N2O',0],['ammo',2,1,6,2,'ROUNDS',0]];      // [column, row, name, marks, one number for every so many, red from]
 const faceT=cvs(1024,512,(g,w,h)=>{g.fillStyle='#0a0a0a';g.fillRect(0,0,w,h);DIAL.forEach(([k,cx,cy,n,st,lab,red])=>{const x=cx*256+128,y=cy*256+128,big=cy===0&&cx<2,a0=big?135:150,a1=big?270:240,P=(d,r)=>[x+Math.cos(d*PI/180)*r,y+Math.sin(d*PI/180)*r],INK='#ffd080';
   // a square with cut corners in a pale frame
   const sq=(r,c)=>{const e=r*.16;g.beginPath();g.moveTo(x-r+e,y-r);g.lineTo(x+r-e,y-r);g.lineTo(x+r,y-r+e);g.lineTo(x+r,y+r-e);g.lineTo(x+r-e,y+r);g.lineTo(x-r+e,y+r);g.lineTo(x-r,y+r-e);g.lineTo(x-r,y-r+e);g.closePath();g.fillStyle=c;g.fill()};
   if(k==='ammo'){g.fillStyle='#8a8d8c';g.beginPath();g.arc(x,y,127,0,7);g.fill();g.fillStyle='#121212';g.beginPath();g.arc(x,y,117,0,7);g.fill()}else{sq(127,'#8a8d8c');sq(119,'#121212')}
   g.textAlign='center';g.textBaseline='middle';g.lineCap='butt';const R1=k==='ammo'?108:112;
   const lo=red?a0+a1*red/n:a0,hi=red?a0+a1:a0+a1*.18;if(red||k==='fuel'||k==='oil'||k==='ammo'){g.strokeStyle='#e8402a';g.lineWidth=13;g.beginPath();g.arc(x,y,R1-9,lo*PI/180,hi*PI/180);g.stroke()}
   g.strokeStyle=INK;const m=big?2:4;for(let i=0;i<=n*m;i++){const M1=i%m===0,d=a0+a1*i/(n*m),p=P(d,R1),q=P(d,M1?R1-25:R1-13);g.lineWidth=M1?8:3;g.beginPath();g.moveTo(...p);g.lineTo(...q);g.stroke()}
   g.fillStyle=INK;g.font='bold '+(big?31:36)+'px "Arial Narrow",Arial';if(big)for(let i=0;i<=n;i+=st){const p=P(a0+a1*i/n,66);g.fillText(k==='speed'?i*10:i,...p)}
   else{const A={fuel:['E','F'],temp:['C','H'],oil:['0','80'],nos:['0','15'],ammo:['0','FULL']}[k],p=P(a0+8,64),q=P(a0+a1-8,62);g.fillText(A[0],...p);g.font='bold '+(k==='ammo'?26:36)+'px "Arial Narrow",Arial';g.fillText(A[1],...q)}
   g.font='bold '+(big?20:27)+'px "Arial Narrow",Arial';g.fillStyle='#efe7d2';g.fillText(lab,x,y+(big?84:88));
   for(let i=0;i<70;i++){g.globalAlpha=.09;g.fillStyle=R()<.5?'#8a7a5a':'#000';g.fillRect(x-120+R()*240,y-120+R()*240,1+R()*6,1+R()*3)}g.globalAlpha=1})});
 M.cabFace=std({map:faceT,roughness:.7});
 function dial(k,lx,ly,r,p,z){const d=DIAL.find(q=>q[0]===k),g=new T.PlaneGeometry(r*2,r*2),u=g.attributes.uv;for(let i=0;i<u.count;i++)u.setXY(i,(d[1]+u.getX(i))/4,(1-d[2]+u.getY(i))/2);z=z||0;
  mesh(g,M.cabFace,p,lx,ly,z);const n=sub(p,'Cabin_Needle_'+k);n.position.set(lx,ly,z+.0035);flat(n,r*.075,r*1.02,M.cabNeedle,0,r*.34,0);cyl(r*.13,r*.13,.005,M.black,lx,ly,z+.0045,p,'z',8);CBN[k]=n;return n}
 dial('speed',-.151,.004,.0720,CG);dial('tach',.151,.004,.0720,CG);dial('fuel',-.0365,.0400,.0345,CG);dial('temp',.0365,.0400,.0345,CG);dial('oil',-.0365,-.0325,.0345,CG);dial('nos',.0365,-.0325,.0345,CG);
 [[-.228,.077],[.228,.077],[-.228,-.077],[.228,-.077]].forEach(([x,y])=>cyl(.0042,.0042,.004,M.steel,x,y,-.003,CG,'z',6));[-.012,.012].forEach(x=>rbox(.010,.005,.003,M.cabLit,x,-.077,-.003,CG,0,0,0,.001));
 // the rounds counter was bolted on later: a pod on the dash, turned to him
 {const q=sub(cabin,'Cabin_AmmoDial'),at=V(.715,1.262,-.066),z=V(...CEYE).sub(at).normalize(),x=V(0,1,0).cross(z).normalize();q.position.copy(at);q.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(x,z.clone().cross(x),z));
  cyl(.0385,.034,.050,M.satin,0,0,-.027,q,'z',18);dial('ammo',0,0,.0345,q);mesh(new T.TorusGeometry(.0362,.0034,5,18),M.alu,q,0,0,.0005);rod(V(0,-.034,-.030),V(0,-.062,-.034),.0062,M.satin,q,8);rbox(.050,.006,.034,M.satin,0,-.063,-.034,q,0,0,0,.002)}
 // ---------- 3. under the gauges: the key, the switches for what was added, the heater; on the tunnel the radio and two levers
 cyl(.0125,.0125,.010,M.steel,.668,1.112,-.205,cabin,'x',12);rbox(.022,.020,.004,M.brass,.654,1.108,-.205,cabin,.2,0,0,.001);rbox(.002,.034,.020,M.acc,.650,1.080,-.203,cabin,.12,0,0,.0008);
 rbox(.006,.040,.150,M.cabDark,.6655,1.112,-.560,cabin,0,0,-.10,.002);[-.615,-.580,-.545,-.510].forEach((z,i)=>{rod(V(.662,1.112,z),V(.644,1.112+(i%2?-.010:.011),z),.0034,M.steel,cabin,6);if(i<2)rbox(.020,.024,.020,M.acc,.655,1.119,z,cabin,0,0,.55,.003)});rbox(.0024,.010,.135,M.cabTape,.6612,1.087,-.560,cabin,0,0,-.10,.0006);
 rbox(.006,.060,.115,M.cabDark,.6655,1.108,-.105,cabin,0,0,-.10,.002);[1.124,1.108,1.092].forEach((y,i)=>{rbox(.0024,.003,.095,M.cabSeam,.6618,y,-.105,cabin,0,0,-.1,.0004);rbox(.008,.010,.007,M.cabTape,.658,y,-.135+i*.024,cabin,0,0,-.1,.0015)});
 {const g=sub(cabin);g.position.set(.612,1.030,-.040);g.rotation.y=.16;rbox(.120,.046,.158,M.satin,0,0,0,g,0,0,0,.005);rbox(.004,.036,.146,M.black,-.061,0,0,g,0,0,0,.001);rbox(.003,.014,.044,M.cabLit,-.063,.006,-.036,g,0,0,0,.0006);[.006,.030,.054].forEach((z,i)=>cyl(i?.0072:.0098,i?.0072:.0098,.012,M.alu,-.067,-.002,z,g,'x',10));
  rbox(.030,.052,.040,M.black,-.074,-.052,-.052,g,.1,0,.25,.008);tube([V(-.066,-.078,-.050),V(-.080,-.128,-.030),V(-.060,-.150,.010),V(-.066,-.098,.044),V(-.062,-.020,.066)],.0042,M.black,g,false,22)}      // the depot radio, its microphone and the cord
 tube([V(.500,.905,-.075),V(.462,1.010,-.080),V(.418,1.085,-.105),V(.402,1.128,-.118)],.0085,M.satin,cabin,false,12);mesh(new T.SphereGeometry(.0215,12,9),M.black,cabin,.399,1.142,-.121);rbox(.020,.0014,.020,M.cabSeam,.3985,1.1636,-.121,cabin,0,.4,0,.0004);
 tube([V(.420,.905,-.020),V(.392,.985,-.030),V(.372,1.020,-.040)],.0070,M.satin,cabin,false,8);mesh(new T.SphereGeometry(.0165,10,8),M.acc,cabin,.369,1.032,-.043);lathe([[.050,0],[.038,.030],[.014,.060]],M.cabDark,cabin,12).rotation.x=0;
 {const b=cabin.children[cabin.children.length-1];b.rotation.set(-PI/2,0,0);b.position.set(.492,.905,-.075)}
 // ---------- 4. the wheel: a flat pad on two low spokes, and tape where the rim wore through
 {const W=cabOn('Cabin_WheelTrim',steerW);rbox(.132,.074,.022,M.cabPad,0,-.028,.013,W,0,0,0,.009);rbox(.140,.082,.012,M.cabDark,0,-.028,.004,W,0,0,0,.005);
  sides(s=>{bar(V(s*.052,-.044,.002),V(s*.138,-.088,.002),.034,.010,M.satin,W,V(0,0,1));bar(V(s*.066,-.050,.0075),V(s*.126,-.0805,.0075),.012,.002,M.alu,W,V(0,0,1))});
  for(const y of [-.038,-.020])sides(s=>bar(V(s*.021,y-.010,.0248),V(0,y+.004,.0248),.0075,.002,M.acc,W,V(0,0,1)));                                                                    // two chevrons: straight on
  for(const [a,l,n] of [[1.02,.42,7],[2.72,.30,5]])for(let i=0;i<n;i++){const b=a+i/n*l;cyl(.0166,.0166,.0126,i%2?M.cabTape:M.cabDark,Math.cos(b)*.165,Math.sin(b)*.165,0,W,null,9).rotation.z=b}
  for(let i=0;i<26;i++){const a=i/26*PI*2;if(a>.95&&a<1.5||a>2.65&&a<3.1)continue;cyl(.0156,.0156,.0030,M.black,Math.cos(a)*.165,Math.sin(a)*.165,0,W,null,8).rotation.z=a}}
 {const c=sub(cabin,'Cabin_Column');c.position.set(.618,1.178,-SIDE);c.rotation.z=-.49;cyl(.040,.044,.170,M.cabPlas,0,0,0,c,'x',12);rod(V(-.050,.006,-.036),V(-.078,.026,-.150),.0048,M.satin,c,6);rbox(.013,.013,.034,M.black,-.080,.028,-.160,c,0,.2,0,.003);rod(V(-.040,-.010,.036),V(-.056,-.004,.110),.0042,M.satin,c,6)}
 // ---------- 5. round the windshield: pillars, a header, a visor each, cloth overhead, the mirror
 sides(s=>{bar(V(.930,1.190,s*.752),V(.520,1.706,s*.662),.058,.026,M.cabPlas,cabin,V(0,0,s));for(const t of [.16,.52,.86]){const q=V(.930,1.190,s*.738).lerp(V(.520,1.706,s*.648),t);cyl(.0055,.0055,.005,M.steel,q.x,q.y,q.z,cabin,'z',7)}});
 rbox(.075,.034,1.34,M.cabPlas,.520,1.708,0,cabin,0,0,.35,.008);rbox(.98,.010,1.33,M.cabCloth,.035,1.727,0,cabin,0,0,.010,.003);for(const x of [.27,-.04])rbox(.010,.007,1.31,M.cabPlas,x,1.7215,0,cabin,0,0,0,.002);
 [[-.345,-.14],[.345,.02]].forEach(([z,a])=>{rbox(.165,.016,.40,M.cabTan,.402,1.700+a*.06,z,cabin,0,0,a-.05,.006);rod(V(.482,1.706,z-.20),V(.482,1.706,z+.20),.004,M.steel,cabin,6)});
 rbox(.075,.0016,.110,M.cabPaper,.392,1.6835,-.300,cabin,0,.08,-.19,.0004);rbox(.170,.0050,.012,M.acc,.402,1.6840,-.400,cabin,0,0,-.19,.001);                                              // a job slip under a rubber band
 {const L=CLOOK*PI/180,D=[.150,.0300,.0640],g=cabOn('Cabin_Mirror',cabin);CB.pop();g.position.set(CEYE[0]+D[0]*Math.cos(L)-D[2]*Math.sin(L),CEYE[1]+D[0]*Math.sin(L)+D[2]*Math.cos(L),CEYE[2]+D[1]);      // in the game it keeps its place in his view when his head moves
  const q=sub(g);q.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(V(0,0,1),V(-Math.sin(L),Math.cos(L),0),V(-Math.cos(L),-Math.sin(L),0)));q.rotateX(.06);
  rbox(.0975,.0300,.0090,M.cabPlas,0,0,-.0055,q,0,0,0,.0030);sides(s=>rbox(.0022,.0300,.0098,M.satin,s*.0476,0,-.0055,q,0,0,0,.0008));const gl=flat(q,.0915,.0239,M.cabMirror,0,0,-.0004);gl.name='Cabin_Mirror_Glass';
  rod(V(.004,.0150,-.006),V(.006,.190,.020),.0014,M.satin,q,6);
  const c=piece('Cabin_Charm',V(-.002,-.0135,.0385),g);delete pieces.Cabin_Charm;                                                                                                       // a brass case and a lucky horseshoe on a string
  rod(V(-.002,-.0135,.0385),V(-.002,-.0215,.0385),.00025,M.cabPaper,c,4);const h=mesh(new T.TorusGeometry(.0040,.0009,4,10,PI*1.45),M.steel,c,-.002,-.0258,.0385,0,PI/2,0);h.rotation.set(0,PI/2,0);h.rotateZ(PI*.775+PI);rod(V(-.0024,-.0135,.0396),V(-.0024,-.0190,.0415),.00022,M.cabPaper,c,4);cyl(.0010,.0011,.0068,M.brass,-.0024,-.0222,.0418,c,null,7)}
 // ---------- 6. his door from inside, and the glass in its mirror
 {const D=pieces.Door_FL.children[0],g=cabOn('Cabin_DoorTrim',D);rbox(1.05,.022,.060,M.cabPlas,.39,1.182,-.748,g,0,0,0,.006);rbox(.21,.090,.003,M.cabPaper,.62,1.060,-.7405,g,0,0,.06,.0006);[[.525,1.098],[.715,1.108],[.525,1.016],[.715,1.026]].forEach(([x,y])=>cyl(.005,.005,.004,M.steel,x,y,-.738,g,'z',6));
  rbox(.012,.012,.120,M.black,.86,1.215,-.752,g,0,0,-.4,.003);const m=flat(cabOn('Cabin_DoorMirror',D),.166,.108,M.cabMirror,.7595,1.300,-1.012,0,-PI/2+.12,0);m.name='Cabin_DoorMirror_Glass'}
 // ---------- 7. what he looks through: grime the wipers have cut, stars round the holes, splinters left in the frame, slats when the shutters are on
 const gq=(p,n,off,mat,q)=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p.flatMap(c=>[c[0]+n.x*off,c[1]+n.y*off,c[2]+n.z*off]),3));g.setAttribute('uv',new T.Float32BufferAttribute([0,0,1,0,1,1,0,1],2));g.setIndex([0,1,2,0,2,3]);g.computeVertexNormals();const m=new T.Mesh(g,mat);q.add(m);return m};
 const gT=cvs(1024,512,(g,w,h)=>{g.clearRect(0,0,w,h);const f=(c,a)=>{g.globalAlpha=a;g.fillStyle=c};f('#a39478',.17);g.fillRect(0,0,w,h);for(let i=0;i<850;i++){f(R()<.6?'#b0a184':'#5a4c38',.05+R()*.15);const x=R()*w,y=R()*h;g.beginPath();g.ellipse(x,y,1+R()*9,1+R()*5,R()*3,0,7);g.fill()}
   for(let i=0;i<22;i++){f('#8c7c60',.1);g.fillRect(R()*w,0,2+R()*5,h*(.2+R()*.6))}
   const e=g.createLinearGradient(0,0,0,h);e.addColorStop(0,'rgba(120,104,78,.5)');e.addColorStop(.16,'rgba(120,104,78,0)');e.addColorStop(.86,'rgba(120,104,78,0)');e.addColorStop(1,'rgba(110,94,70,.6)');g.globalAlpha=1;g.fillStyle=e;g.fillRect(0,0,w,h);
   // each wiper turns about its own foot: .119 and .526 of the way across, .54 m long, on glass 1.524 by .651 m
   const PV=[.119,.526],arc=(u,fn)=>{g.save();g.translate(u*w,h);g.scale(1,(h/.651)/(w/1.524));fn(.545/1.524*w);g.restore()};
   g.globalCompositeOperation='destination-out';PV.forEach(u=>arc(u,r=>{g.globalAlpha=.88;g.beginPath();g.moveTo(0,0);g.arc(0,0,r,-PI*.48,-.02);g.closePath();g.fill()}));g.globalCompositeOperation='source-over';
   PV.forEach(u=>arc(u,r=>{g.strokeStyle='#8f7f62';g.globalAlpha=.5;g.lineWidth=5;g.beginPath();g.arc(0,0,r,-PI*.48,-.02);g.stroke();for(let i=0;i<9;i++){g.globalAlpha=.1;g.lineWidth=1+R()*2;g.beginPath();g.arc(0,0,r*(.2+R()*.78),-PI*.48,-.02);g.stroke()}}));g.globalAlpha=1});
 M.cabGlass=new T.MeshBasicMaterial({map:gT,transparent:true,depthWrite:false,side:T.DoubleSide});M.cabStar=new T.MeshBasicMaterial({color:0xe8ece6,transparent:true,opacity:.75,side:T.DoubleSide,depthWrite:false});M.cabShard=new T.MeshBasicMaterial({color:0xb9c6c2,transparent:true,opacity:.5,side:T.DoubleSide,depthWrite:false});
 const DW=[[-.122,1.200],[.815,1.200],[.495,1.648],[-.122,1.668]].map(([x,y])=>[x,y,-(inZ(y)-.012)]),dn=V(0,.24,-1).normalize();
 gq(CWS.p,CWS.n,-.005,M.cabGlass,sub(cabin,'Cabin_Glass_ws'));gq(DW,dn,-.006,M.cabGlass,cabOn('Cabin_Glass_df',glass.L));
 const tri=(L,mat,p)=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(L.flatMap(q=>[q.x,q.y,q.z]),3));g.computeVertexNormals();const m=new T.Mesh(g,mat);p.add(m);return m},gw=1.45,gh=.651;
 const star=(u,v,r,L)=>{const N=12,c=.0075;for(let i=0;i<N;i++){const a=i/N*PI*2+R()*.3,l=r*(.5+R()*.9),P=(d,t)=>wsP(u+Math.cos(t)*d/gw,v+Math.sin(t)*d/gh,-.007);L.push(P(c,a-.16),P(c,a+.16),P(l,a));const b=a+PI*2/N;L.push(P(c,a),P(c,b),P(c*1.7,(a+b)/2))}};
 [[[.40,.50,.045],[.14,.24,.05]],[[.30,.70,.04],[.47,.22,.05],[.18,.54,.045],[.78,.42,.05]]].forEach((L,i)=>{const g=sub(cabin,'Cabin_Holes_'+(i+1)),T3=[];L.forEach(q=>star(...q,T3));tri(T3,M.cabStar,g);
   (i?[[.20,1.7205,-.16],[.02,1.7190,-.52]]:[[.12,1.7200,-.30]]).forEach(q=>{const m=mesh(new T.CircleGeometry(.007,8),M.cabDay,g,...q);m.rotation.x=PI/2})});                               // daylight through the roof
 {const L=[],ln=(a,b,w)=>{const d=b.clone().sub(a),q=d.clone().cross(CWS.n).normalize().multiplyScalar(w/2);L.push(a.clone().add(q),b.clone().add(q),a.clone().sub(q),b.clone().add(q),b.clone().sub(q),a.clone().sub(q))},cu=.34,cv=.36,P=(d,t)=>wsP(clamp(cu+Math.cos(t)*d/gw,.005,.995),clamp(cv+Math.sin(t)*d/gh,.01,.99),-.006);
  for(let i=0;i<13;i++){let a=i/13*PI*2+R()*.3,d=.01,q=P(d,a);const far=.16+R()*.40;while(d<far){const d2=d+.035+R()*.05;a+=(R()-.5)*.22;const q2=P(d2,a);ln(q,q2,.0026*(1-d/far*.7));if(R()<.3)ln(q2,P(d2+.05+R()*.06,a+(R()<.5?.5:-.5)),.0012);q=q2;d=d2}}
  for(const r of [.035,.07,.125])for(let i=0;i<11;i++)if(R()<.75)ln(P(r*(.9+R()*.2),i/11*PI*2),P(r*(.9+R()*.2),(i+1)/11*PI*2),.0013);tri(L,M.cabStar,sub(cabin,'Cabin_Crack_ws'))}
 {const L=[],edge=(a,b,k,inw,O)=>{for(let i=0;i<k;i++){const p=a.clone().lerp(b,i/k),q=a.clone().lerp(b,(i+1)/k),m=p.clone().lerp(q,.2+R()*.6).addScaledVector(inw,.012+Math.pow(R(),2)*.10);O.push(p,q,m)}},A=wsP(0,0,-.006),B=wsP(1,0,-.006),C=wsP(1,1,-.006),D=wsP(0,1,-.006);
  edge(A,B,24,D.clone().sub(A).normalize(),L);edge(B,C,10,V(0,0,-1),L);edge(D,C,22,A.clone().sub(D).normalize(),L);edge(A,D,10,V(0,0,1),L);tri(L,M.cabShard,sub(cabin,'Cabin_Shards_ws'));
  const L2=[],d=DW.map(q=>V(...q).addScaledVector(dn,-.006));edge(d[0],d[1],15,V(0,1,0),L2);edge(d[0],d[3],9,V(1,0,0),L2);tri(L2,M.cabShard,cabOn('Cabin_Shards_df',glass.L))}
 {const g=sub(cabin,'Cabin_Louvres');for(let i=0;i<7;i++){const v=.08+i*.140,a=wsP(0,v,.030),b=wsP(1,v,.030);mesh(new T.BoxGeometry(.046,.004,Math.abs(b.z-a.z)),M.olive,g,(a.x+b.x)/2,(a.y+b.y)/2,0,0,0,-.02)}}
}
// both doors have a card on the inside: it shows when one stands open, so it is part of the door and not of the cockpit
sides(s=>{const D=pieces[s<0?'Door_FL':'Door_FR'].children[0],z=s*.7455,bx=(w,h,d,m,x,y,q)=>mesh(new T.BoxGeometry(w,h,d),m,D,x,y,z+s*q);bx(1.075,.500,.010,M.cabTan,.395,.915,.003);bx(1.02,.070,.006,M.cabPlas,.395,.715,-.004);for(let i=0;i<4;i++)bx(.92,.004,.004,M.cabPlas,.395,.985+i*.040,-.003);
 bx(.36,.042,.060,M.cabPlas,.30,.925,-.030);bx(.10,.030,.008,M.satin,.70,1.085,-.006);bx(.080,.011,.010,M.alu,.695,1.087,-.014);if(s>0){cyl(.018,.018,.012,M.satin,.38,1.010,z-s*.010,D,'z',8);bx(.012,.080,.008,M.alu,.38,.972,-.021);cyl(.010,.010,.026,M.black,.38,.930,z-s*.034,D,'z',6)}
 cyl(.066,.066,.008,M.cabDark,.77,.835,z-s*.004,D,'z',12)});
// on: the Driver view is on. What the shutters, the glass and the wear show from his seat; the sheets that only make sense from outside go away meanwhile
function cabShow(on,s){for(const g of CB)g.visible=on;s=s||{};const q=(n,v)=>{const o=car.getObjectByName(n);if(o)o.visible=v},ws=s.g_ws|0,df=s.g_dw|0,w=s.wear|0;q('Cabin_Louvres',s.win===3);q('Cabin_Glass_ws',ws<2);q('Cabin_Crack_ws',ws===1);q('Cabin_Shards_ws',ws===2);
 q('Cabin_Glass_df',on&&df<2);q('Cabin_Shards_df',on&&df===2);q('Cabin_Holes_1',w>0&&ws<2);q('Cabin_Holes_2',w>1&&ws<2);if(on)for(const n of ['Glass_ws','Crack_ws','Win_T3_ws'])q(n,false)}
function cabNeedles(v){const S=(k,t,big)=>{if(CBN[k])CBN[k].rotation.z=-((big?-135:-120)+(big?270:240)*clamp(t,0,1))*PI/180};S('speed',v.speed,1);S('tach',v.tach,1);for(const k of ['fuel','temp','oil','nos','ammo'])S(k,v[k])}
cabNeedles({speed:.52,tach:.42,fuel:.8,temp:.45,oil:.6,nos:0,ammo:.9});
cabShow(false);
/* What the game looks for by name: Cabin_Detail, Cabin_Cluster, Cabin_WheelTrim, Cabin_Needle_ (speed, tach, fuel, temp, oil, nos, ammo), Cabin_Mirror with Cabin_Mirror_Glass and Cabin_Charm, Cabin_DoorMirror_Glass, Cabin_Glass_ws and
   _df, Cabin_Crack_ws, Cabin_Shards_ws and _df, Cabin_Holes_1 and _2, Cabin_Louvres, and Wiper_L and _R from pickup.js. A needle points straight up at half of its scale. */
