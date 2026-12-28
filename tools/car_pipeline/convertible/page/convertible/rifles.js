// His rifles. One per tier, each in its own space: x forward along the barrel, y up, z to the right, 0 = the middle of the barrel at the back of the receiver.
// Every rifle says where the hands go, where the butt, the muzzle and the sights are, where cases fly out, and carries its magazine as a part of its own.
// hang = how far the magazine and his front elbow reach below the barrel, grab = where his hand takes the magazine, gh and gp = how the front hand lies when it is not the plain cradle from below.
Object.assign(M,{rfWood:cl(std({map:woodT,color:0xc08a58,roughness:.70})),rfMetal:cl(std({map:pitT,color:0x4a4b4c,metalness:.55,roughness:.58})),rfTape:cl(std({map:burlapT,color:0xb9b39c,roughness:.95})),belt:cl(std({map:burlapT,color:0x3a3c40,roughness:.9,side:T.DoubleSide}))});
const RIFLES=[];
// a curved magazine: a strip bent forward, with ribs pressed into its sides and a floor plate. plain = without the ribs, for the spares in the crate
function curvedMag(p,len,mat,plain){const g=new T.Group();g.name='Magazine';p.add(g);const n=plain?7:14,c=[],w=.0295;let x=0,y=.020;for(let i=0;i<=n;i++){const a=(3+44*(i/n)**1.15)*PI/180,k=len/n;c.push([x,y,a]);x+=Math.sin(a)*k;y-=Math.cos(a)*k}
 const at=(i,o,z)=>V(c[i][0]+Math.cos(c[i][2])*o,c[i][1]+Math.sin(c[i][2])*o,z),out=[...c.map((_,i)=>at(i,-w,0)),...c.map((_,i)=>at(n-i,w,0))].map(q=>[q.x,q.y]);ext(out,.0205,mat,0,.0022,g,plain?{bevelSegments:1}:0);
 if(!plain)sides(s=>{for(const o of [-.017,-.0035,.010])tube(c.slice(3,n).map((_,i)=>at(i+3,o,s*.0122)),.0019,mat,g,false,18);tube(c.map((_,i)=>at(i,w-.004,s*.0112)),.0024,mat,g,false,18)});
 const e=c[n],q=rbox(.064,.007,.027,mat,at(n,0,0).x,at(n,0,0).y,0,g,0,0,e[2],.002);q.translateY(-.003);return g}
// T1: an old 7.62 out of a barn. Wood stock and front, curved magazine, rust, tape round the stock and a sling cut from a seat belt
{const g=new T.Group(),X=(a,b,r0,r1,m,y,z,seg)=>cyl(r0,r1,b-a,m,(a+b)/2,y||0,z||0,g,'x',seg||14),pr=M.prust,mt=M.rfMetal,wd=M.rfWood;g.name='Rifle_T1';
 // receiver, top cover with pressed ribs, the open slot with the bolt in it
 ext([[-.002,-.036],[.070,-.040],[.248,-.040],[.262,-.027],[.262,.009],[-.002,.009]],.0265,mt,0,.0022,g);
 {const q=X(.000,.212,.0165,.0165,pr,.0095,0,20);q.scale.set(1,1.38,1);for(let i=0;i<6;i++){const r=X(.034+i*.027,.044+i*.027,.0174,.0174,pr,.0095,0,20);r.scale.set(1,1.38,1)}}
 rbox(.066,.015,.004,M.gap,.158,.0045,.0152,g,0,0,0,.001);X(.128,.176,.0062,.0062,M.steel,.0045,.0135,10);rod(V(.180,.005,.014),V(.183,.010,.040),.0042,M.steel,g,10);mesh(new T.SphereGeometry(.0056,10,8),M.steel,g,.183,.010,.0405);
 rbox(.092,.0085,.0026,mt,.112,-.0065,.0168,g,0,0,.055,.001);cyl(.0062,.0062,.004,mt,.066,-.010,.0170,g,'z',12);                                                              // the long safety lever
 inst([[.012,-.026,.0156],[.030,-.012,.0156],[.206,-.028,.0156],[.236,-.026,.0156],[.246,-.004,.0156],[.012,-.026,-.0156],[.030,-.012,-.0156],[.206,-.028,-.0156],[.236,-.026,-.0156],[.246,-.004,-.0156]],new T.SphereGeometry(.0030,8,6),M.steel,g);
 // sights: a sliding leaf at the back, a post between two ears at the front, both 6 cm over the barrel
 ext([[.222,.022],[.274,.018],[.274,.036],[.262,.042],[.226,.038]],.0200,mt,0,.002,g);rbox(.056,.0036,.0125,mt,.244,.0465,0,g,0,0,-.13,.001);sides(s=>rbox(.0040,.0150,.0052,mt,.2165,.0555,s*.0050,g,0,0,0,.001));rbox(.004,.0085,.0125,mt,.2165,.0500,0,g,0,0,0,.001);
 X(.566,.606,.0128,.0128,mt,0,0,16);ext([[.568,.010],[.604,.010],[.594,.046],[.578,.046]],.0085,mt,0,.0015,g);sides(s=>{const e=rbox(.013,.026,.0028,mt,.586,.0585,s*.0088,g,s*.22,0,0,.001)});rod(V(.586,.044,0),V(.586,.0615,0),.0017,mt,g,8);
 // barrel, gas tube, gas block, cleaning rod, muzzle nut
 X(.255,.645,.0088,.0076,mt);X(.400,.474,.0092,.0092,mt,.0265);ext([[.458,.004],[.496,-.0095],[.506,-.0095],[.506,.012],[.484,.0385],[.458,.0385]],.0180,mt,0,.002,g);rod(V(.43,-.0165,0),V(.632,-.0165,0),.0026,M.steel,g,8);X(.632,.655,.0108,.0108,mt,0,0,14);X(.6545,.6555,.0062,.0062,M.gap);
 // the wooden front: a fat lower half with a finger groove, a round upper half over the gas tube, steel caps
 ext([[.264,-.029],[.276,-.036],[.330,-.040],[.388,-.0385],[.424,-.030],[.426,.005],[.264,.007]],.0270,wd,0,.0085,g);sides(s=>rbox(.120,.0042,.003,M.woodD,.342,-.010,s*.0222,g,0,0,0,.001));
 {const u=X(.282,.402,.0188,.0178,wd,.0240,0,20);u.scale.set(1,.98,1.02)}for(const x of [.268,.424])rbox(.010,.046,.042,mt,x,-.013,0,g,0,0,0,.004);X(.276,.286,.0196,.0196,mt,.0240,0,18);X(.398,.406,.0190,.0190,mt,.0240,0,18);
 // trigger, its guard, the grip
 tube([V(.150,-.040,0),V(.149,-.060,0),V(.136,-.072,0),V(.104,-.0735,0),V(.078,-.070,0),V(.070,-.054,0),V(.070,-.038,0)],.0022,mt,g,false,30);tube([V(.106,-.040,0),V(.110,-.050,0),V(.104,-.061,0)],.0026,mt,g,false,12);
 ext([[.032,-.036],[.068,-.036],[.063,-.056],[.047,-.104],[.040,-.128],[.030,-.136],[.000,-.131],[-.006,-.122],[.010,-.090],[.024,-.060]],.0140,wd,0,.0085,g);
 // the stock, split once and put back together with tape
 ext([[.004,.004],[.004,-.034],[-.028,-.036],[-.060,-.046],[-.214,-.124],[-.222,-.121],[-.224,-.013],[-.120,-.004]],.0190,wd,0,.0085,g);rbox(.0055,.114,.0385,mt,-.2275,-.0670,0,g,0,0,0,.003);
 ext([[-.030,.0062],[-.036,-.0405],[-.060,-.0510],[-.120,-.0815],[-.116,.0008]],.0225,M.rfTape,0,.0095,g);for(const [x,h,y] of [[-.044,.050,-.0195],[-.062,.057,-.0235],[-.081,.066,-.0285],[-.100,.075,-.0335]])rbox(.0030,h,.0428,M.rfTape,x,y,0,g,0,0,-.30,.0012);rbox(.100,.012,.004,pr,-.078,-.020,-.0225,g,0,0,-.10,.001);inst([[-.036,-.0165,-.0246],[-.118,-.0245,-.0246]],new T.SphereGeometry(.0040,8,6),M.steel,g);
 // the sling: seat belt, buckle and all, hanging loose under the stock
 {const l=[],a=new T.CatmullRomCurve3([V(-.196,-.112,-.012),V(-.170,-.185,-.022),V(-.095,-.215,-.026),V(-.030,-.160,-.026),V(-.006,-.050,-.018)]);for(let i=0;i<=20;i++){const q=a.getPoint(i/20),t=a.getTangent(i/20),e=V(-t.y,t.x,0).normalize().multiplyScalar(.0105);l.push([q.clone().add(e),q.clone().sub(e)])}const r=ribbon(l,M.belt,g);r.castShadow=true;rbox(.026,.030,.0045,M.chrome,-.150,-.200,-.0245,g,0,0,.55,.003);rod(V(-.196,-.112,-.016),V(-.196,-.112,.004),.0025,M.steel,g,8)}
 const mag=curvedMag(g,.215,pr);mag.position.set(.186,-.050,0);
 RIFLES.push({name:'T1 · Salvaged 7.62',g,mag,rounds:30,butt:[-.229,-.066],muzzle:.656,sight:.0605,grip:[.031,-.084],gripDir:[.925,-.38],guard:[.345,-.0145],rate:.100,eject:[.165,.010,.022],hang:.245,grab:[.052,-.112,0]})}
Object.assign(M,{rfBlack:cl(std({map:pitT,color:0x2b2d30,metalness:.45,roughness:.52})),rfPoly:cl(std({color:0x1b1c1e,roughness:.78})),rfOlive:cl(std({map:oliveT,color:0xc9cdb8,metalness:.2,roughness:.75})),rfDark:cl(std({map:compT,color:0xb4b8bd,metalness:.25,roughness:.62})),rfLens:cl(new T.MeshPhysicalMaterial({color:0x7a2418,transparent:true,opacity:.35,roughness:.08,metalness:.1,side:T.DoubleSide,depthWrite:false}))});
const tubeX=g=>(a,b,r0,r1,m,y,z,seg)=>cyl(r0,r1,b-a,m,(a+b)/2,y||0,z||0,g,'x',seg||14),holed=(o,h)=>{const s=shp(o);s.holes.push(new T.Path(h.map(q=>new T.Vector2(q[0],q[1]))));return s};
// T2: a carbine put right in somebody's garage. Round ribbed front, carry handle, sliding stock, and two clean magazines taped back to back
{const g=new T.Group(),X=tubeX(g),bk=M.rfBlack,po=M.rfPoly,mt=M.dsteel;g.name='Rifle_T2';
 // the two halves of the receiver, the well for the magazine, the rail on top
 ext([[-.006,-.013],[.194,-.013],[.200,.000],[.200,.018],[.192,.0265],[.002,.0265],[-.006,.020]],.0350,bk,0,.0028,g);ext([[-.012,-.011],[.172,-.011],[.174,-.050],[.104,-.052],[.040,-.052],[.006,-.046],[-.012,-.030]],.0250,bk,0,.0022,g);
 ext([[.106,-.030],[.170,-.030],[.176,-.082],[.108,-.086]],.0330,bk,0,.0026,g);rbox(.198,.0055,.0190,bk,.099,.0300,0,g,0,0,0,.001);inst(Array.from({length:13},(_,i)=>[.012+i*.0148,.0340,0]),new T.BoxGeometry(.0078,.0045,.0212),bk,g);
 // right side: the open port with the bolt in it, its cover hanging down, the button behind it, the wedge that throws cases clear. Then levers and pins
 rbox(.062,.0165,.003,M.gap,.112,.0060,.0186,g,0,0,0,.001);X(.084,.141,.0068,.0068,M.chrome,.0060,.0150,12);rbox(.060,.0026,.015,bk,.112,-.0080,.0240,g,.45,0,0,.001);rod(V(.030,.008,.012),V(.014,.008,.036),.0062,bk,g,12);rbox(.017,.015,.013,bk,.066,.010,.0205,g,0,.55,0,.003);
 cyl(.0055,.0055,.004,mt,.030,-.027,.0150,g,'z',12);rbox(.021,.0045,.003,mt,.038,-.0305,.0172,g,0,0,-.45,.001);cyl(.0062,.0062,.004,mt,.098,-.037,.0150,g,'z',14);sides(s=>inst([[.162,-.021,s*.0152],[.004,-.022,s*.0152],[.058,-.031,s*.0152],[.080,-.031,s*.0152]],new T.CylinderGeometry(.0036,.0036,.003,10).rotateX(PI/2),M.steel,g));
 rbox(.018,.007,.042,bk,-.010,.0225,0,g,0,0,0,.002);
 // the tube at the back and the stock that slides on it
 X(-.190,-.006,.0146,.0146,bk,.0010,0,20);X(-.024,-.011,.0186,.0186,mt,.001,0,18);
 ext(holed([[-.086,.0205],[-.250,.0225],[-.258,.016],[-.258,-.102],[-.244,-.108],[-.226,-.100],[-.112,-.034],[-.088,-.0225]],[[-.128,-.0225],[-.232,-.0225],[-.236,-.082]]),.0270,po,0,.0045,g);rbox(.009,.128,.0350,M.rubber||M.black,-.2625,-.0410,0,g,0,0,0,.003);sides(s=>rbox(.120,.010,.004,po,-.168,.0035,s*.0186,g,0,0,0,.001));rbox(.030,.008,.016,mt,-.108,-.0300,0,g,0,0,-.52,.002);
 // round front: ring, ribbed grip with a row of holes along the top, cap
 X(.199,.216,.0305,.0275,mt,0,0,24);{const h=X(.216,.374,.0272,.0245,po,.0005,0,26);h.scale.y=1.10}for(let i=0;i<9;i++){const r=X(.226+i*.0165,.2335+i*.0165,.0292-i*.00030,.0290-i*.00030,po,.0005,0,26);r.scale.y=1.10}inst(Array.from({length:7},(_,i)=>[.2365+i*.0165,.0275,0]),new T.CylinderGeometry(.0040,.0040,.006,10),M.gap,g);X(.374,.380,.0215,.0205,mt,0,0,20);
 // barrel with its step, the front sight tower, flash hider with slots
 X(.380,.470,.0094,.0092,mt);X(.470,.502,.0072,.0072,mt);X(.502,.558,.0092,.0092,mt);ext([[.386,-.0145],[.428,-.0145],[.428,.006],[.413,.057],[.408,.0665],[.396,.0665],[.392,.050],[.386,.010]],.0125,mt,0,.0020,g);sides(s=>rbox(.012,.020,.0028,mt,.402,.0630,s*.0060,g,s*-.12,0,0,.001));rod(V(.4035,.058,0),V(.4035,.0655,0),.0016,mt,g,8);rbox(.030,.008,.011,mt,.412,-.0165,0,g,0,0,0,.002);
 X(.556,.592,.0112,.0112,mt,0,0,16);inst(Array.from({length:5},(_,i)=>{const a=(i-2)*.72+PI/2;return [.5755,Math.sin(a)*.0106,Math.cos(a)*.0106,PI/2-a]}),new T.BoxGeometry(.022,.0030,.0036),M.gap,g);X(.5915,.5925,.0062,.0062,M.gap);
 // carry handle with the back sight in it
 ext(holed([[.020,.0355],[.178,.0355],[.178,.0465],[.163,.0520],[.155,.0640],[.162,.0735],[.162,.0800],[.036,.0820],[.020,.0775]],[[.050,.0465],[.141,.0465],[.133,.0650],[.055,.0665]]),.0150,bk,0,.0024,g);sides(s=>rbox(.024,.017,.0040,bk,.031,.0800,s*.0092,g,0,0,0,.001));cyl(.0080,.0080,.0050,mt,.031,.0720,.0125,g,'z',18);cyl(.0085,.0085,.006,mt,.150,.0400,-.0130,g,'z',16);
 // grip, trigger, guard
 ext([[.036,-.048],[.006,-.046],[-.022,-.134],[-.017,-.142],[.014,-.147],[.021,-.139],[.039,-.082],[.046,-.055]],.0170,po,0,.0070,g);tube([V(.104,-.050,0),V(.102,-.070,0),V(.094,-.0765,0),V(.060,-.0765,0),V(.048,-.066,0)],.0024,bk,g,false,24);tube([V(.079,-.050,0),V(.084,-.060,0),V(.078,-.070,0)],.0024,mt,g,false,10);
 // two magazines, the second one upside down beside the first, held together with two turns of tape
 const mag=new T.Group();mag.name='Magazine';g.add(mag);const one=(p,m)=>{const n=12,L=.186,c=[],w=.0290;let x=0,y=.026;for(let i=0;i<=n;i++){const a=(3+17*(i/n)**1.6)*PI/180,k=L/n;c.push([x,y,a]);x+=Math.sin(a)*k;y-=Math.cos(a)*k}const at=(i,o)=>[c[i][0]+Math.cos(c[i][2])*o,c[i][1]+Math.sin(c[i][2])*o];
   ext([...c.map((_,i)=>at(i,-w)),...c.map((_,i)=>at(n-i,w))],.0190,m,0,.0020,p);sides(s=>{for(const o of [-.013,.007])tube(c.slice(2,n).map((_,i)=>V(...at(i+2,o),s*.0112)),.0016,m,p,false,16)});const q=rbox(.063,.006,.0250,M.rfPoly,...at(n,0),0,p,0,0,c[n][2],.002);q.translateY(-.002)};
  one(mag,M.brushed);const b=new T.Group();b.position.set(.014,-.200,-.0245);b.rotation.z=PI-.06;b.rotation.y=PI;mag.add(b);one(b,M.brushed);for(const [y,x] of [[-.075,.012],[-.112,.019]])rbox(.080,.026,.0500,M.tape,x+.004,y,-.0122,mag,0,0,.13,.004);
 mag.position.set(.139,-.058,0);
 RIFLES.push({name:'T2 · Rebuilt carbine',g,mag,rounds:50,butt:[-.262,-.061],muzzle:.592,sight:.0665,grip:[.014,-.094],gripDir:[.935,-.355],guard:[.300,-.0100],rate:.085,eject:[.112,.010,.022],hang:.262,grab:[.046,-.104,-.012]})}
// T3: the first one's big brother off an army truck. Olive paint worn to the steel, a long heavy barrel with folded legs, a deep-bellied stock and a round drum
{const g=new T.Group(),X=tubeX(g),ol=M.rfOlive,mt=M.gun,st=M.dsteel;g.name='Rifle_T3';
 ext([[-.002,-.037],[.070,-.041],[.250,-.041],[.270,-.030],[.270,.010],[-.002,.010]],.0290,mt,0,.0024,g);rbox(.052,.050,.0395,mt,.252,-.014,0,g,0,0,0,.005);
 {const q=X(.000,.214,.0178,.0178,ol,.0100,0,22);q.scale.set(1,1.34,1);for(let i=0;i<6;i++){const r=X(.032+i*.027,.044+i*.027,.0188,.0188,ol,.0100,0,22);r.scale.set(1,1.34,1)}}
 rbox(.068,.015,.004,M.gap,.158,.0045,.0166,g,0,0,0,.001);X(.128,.178,.0064,.0064,M.chrome,.0045,.0150,12);rod(V(.180,.005,.015),V(.184,.010,.044),.0046,M.steel,g,10);mesh(new T.SphereGeometry(.0062,10,8),M.steel,g,.184,.010,.0445);rbox(.092,.0085,.0028,st,.112,-.0065,.0184,g,0,0,.055,.001);cyl(.0062,.0062,.004,st,.066,-.010,.0186,g,'z',12);
 sides(s=>inst([[.012,-.027],[.030,-.012],[.206,-.029],[.238,-.031],[.262,-.026],[.262,-.002],[.238,.004]].map(([x,y])=>[x,y,s*(x>.23?.0202:.0170)]),new T.SphereGeometry(.0034,8,6),M.steel,g));
 // sights
 ext([[.222,.022],[.276,.018],[.276,.038],[.262,.044],[.226,.040]],.0210,mt,0,.002,g);rbox(.058,.0038,.0135,mt,.246,.0485,0,g,0,0,-.13,.001);sides(s=>rbox(.0042,.0150,.0056,mt,.2165,.0575,s*.0054,g,0,0,0,.001));rbox(.004,.0085,.0135,mt,.2165,.0520,0,g,0,0,0,.001);
 X(.690,.724,.0165,.0165,mt,0,0,18);ext([[.692,.012],[.722,.012],[.713,.047],[.700,.047]],.0090,mt,0,.0015,g);sides(s=>rbox(.013,.026,.0030,mt,.7065,.0595,s*.0092,g,s*.22,0,0,.001));rod(V(.7065,.045,0),V(.7065,.0625,0),.0018,mt,g,8);
 // heavy barrel, gas tube and block, muzzle brake with two ports
 X(.268,.560,.0132,.0122,st,0,0,18);X(.560,.752,.0118,.0112,st,0,0,18);X(.440,.516,.0098,.0098,mt,.0285);ext([[.500,.004],[.542,-.0125],[.552,-.0125],[.552,.014],[.528,.0405],[.500,.0405]],.0210,mt,0,.002,g);X(.748,.792,.0178,.0178,mt,0,0,20);for(const x of [.760,.775])rbox(.0070,.0200,.0380,M.gap,x,.0010,0,g,0,0,0,.001);X(.7915,.7925,.0070,.0070,M.gap);
 // the front: longer and fatter than the first one's, olive, with a finger groove and three vents
 ext([[.272,-.030],[.286,-.038],[.350,-.043],[.420,-.041],[.462,-.031],[.464,.005],[.272,.007]],.0300,ol,0,.0085,g);sides(s=>{rbox(.140,.0045,.003,M.gap,.365,-.010,s*.0236,g,0,0,0,.001);for(const x of [.322,.365,.408])rbox(.022,.0070,.004,M.gap,x,-.027,s*.0232,g,0,0,0,.002)});{const u=X(.290,.440,.0198,.0186,ol,.0252,0,22);u.scale.set(1,.98,1.02)}for(const x of [.277,.462])rbox(.011,.049,.046,mt,x,-.014,0,g,0,0,0,.004);
 // two legs folded back along the barrel, with their feet
 X(.632,.660,.0170,.0170,mt,-.001,0,18);rbox(.026,.018,.034,mt,.646,-.0185,0,g,0,0,0,.004);sides(s=>{rod(V(.644,-.0225,s*.0120),V(.476,-.0290,s*.0165),.0048,st,g,10);rod(V(.560,-.0258,s*.0143),V(.476,-.0290,s*.0165),.0062,mt,g,10);const f=rbox(.030,.0055,.013,mt,.466,-.0300,s*.0168,g,0,0,.12,.002)});
 // trigger, guard, grip, and the stock with the deep belly his front hand can also hold
 tube([V(.150,-.041,0),V(.149,-.062,0),V(.136,-.074,0),V(.104,-.0755,0),V(.078,-.072,0),V(.070,-.055,0),V(.070,-.039,0)],.0024,mt,g,false,30);tube([V(.106,-.041,0),V(.110,-.052,0),V(.104,-.063,0)],.0027,mt,g,false,12);
 ext([[.032,-.037],[.068,-.037],[.063,-.057],[.047,-.105],[.040,-.129],[.030,-.137],[.000,-.132],[-.006,-.123],[.010,-.091],[.024,-.061]],.0150,M.rfPoly,0,.0085,g);
 ext([[.004,.005],[.004,-.036],[-.030,-.041],[-.078,-.050],[-.112,-.074],[-.134,-.112],[-.166,-.134],[-.236,-.139],[-.246,-.132],[-.248,-.010],[-.120,-.002]],.0210,ol,0,.0085,g);rbox(.0060,.130,.0405,mt,-.2520,-.0740,0,g,0,0,0,.003);sides(s=>rbox(.060,.012,.0025,M.steel,-.190,-.060,s*.0190,g,0,0,0,.002));
 inst([[-.020,-.012,.0196],[-.020,-.012,-.0196],[.390,-.036,.0236],[.390,-.036,-.0236]],new T.SphereGeometry(.0040,8,6),M.steel,g);
 // the drum: a neck into the well, a flat round box with pressed rings, a wind-up key on its face
 const mag=new T.Group();mag.name='Magazine';g.add(mag);ext([[-.028,.020],[.028,.018],[.040,-.050],[-.022,-.054]],.0210,mt,0,.0024,mag);{const d=new T.Group();d.position.set(.020,-.120,0);mag.add(d);lathe([[.001,-.0330],[.026,-.0335],[.030,-.0310],[.074,-.0310],[.084,-.0270],[.0905,-.0180],[.0915,0],[.0905,.0180],[.084,.0270],[.074,.0310],[.030,.0310],[.026,.0335],[.001,.0330]],ol,d,48);
  sides(s=>{for(const r of [.046,.066])mesh(new T.TorusGeometry(r,.0022,6,44),ol,d,0,0,s*.0310);for(let i=0;i<6;i++){const a=i/6*PI*2+.3;const b=rbox(.034,.0050,.0030,ol,Math.cos(a)*.052,Math.sin(a)*.052,s*.0312,d,0,0,a,.001)}});cyl(.0135,.0150,.0070,mt,0,0,-.0370,d,'z',20);rbox(.040,.0080,.0060,M.steel,0,0,-.0420,d,0,0,.6,.002);mesh(new T.TorusGeometry(.0915,.0030,8,48),mt,d,0,0,0)}
 mag.position.set(.186,-.050,0);
 RIFLES.push({name:'T3 · Heavy barrel and drum',g,mag,rounds:70,butt:[-.255,-.064],muzzle:.792,sight:.0625,grip:[.031,-.085],gripDir:[.925,-.38],guard:[.352,-.0165],rate:.100,eject:[.165,.010,.024],hang:.268,grab:[.088,-.118,-.006]})}
// T4: a light machine gun straight out of a crate. Square vented front, rail with a glass sight, a grip for the front hand, and a belt out of a box under it. One red stripe
{const g=new T.Group(),X=tubeX(g),dk=M.rfDark,po=M.rfPoly,al=M.alu,mt=M.gun;g.name='Rifle_T4';
 ext([[-.006,-.041],[.060,-.047],[.300,-.047],[.312,-.034],[.312,.028],[.300,.035],[-.006,.034]],.0450,dk,0,.0032,g);ext([[.056,.033],[.262,.033],[.274,.040],[.270,.050],[.070,.0525],[.056,.045]],.0440,mt,0,.0030,g);sides(s=>{rbox(.250,.0075,.0020,M.acc,.150,-.0135,s*.0262,g,0,0,0,.0008);rbox(.250,.0025,.0022,al,.150,-.0215,s*.0260,g,0,0,0,.0008)});
 sides(s=>inst([[.010,-.028],[.010,.022],[.285,-.034],[.285,.018],[.060,-.034]].map(([x,y])=>[x,y,s*.0258]),new T.CylinderGeometry(.0042,.0042,.004,6).rotateX(PI/2),al,g));
 // open port and the cocking handle on the right, the tray the belt runs into on the left
 rbox(.056,.0180,.003,M.gap,.200,.0100,.0258,g,0,0,0,.001);X(.176,.222,.0074,.0074,M.chrome,.0100,.0215,12);rbox(.100,.0060,.004,M.gap,.110,.0130,.0258,g,0,0,0,.001);rod(V(.086,.013,.024),V(.086,.013,.046),.0050,mt,g,10);cyl(.0078,.0078,.020,po,.086,.013,.0530,g,'z',14);rbox(.074,.0060,.030,mt,.165,.0270,-.0340,g,-.30,0,0,.002);
 // rail over cover and front, teeth and all
 rbox(.440,.0060,.0195,mt,.290,.0560,0,g,0,0,0,.001);inst(Array.from({length:29},(_,i)=>[.078+i*.0149,.0605,0]),new T.BoxGeometry(.0080,.0045,.0215),mt,g);
 // stock: a tube, a strut, a cheek rest and a tall rubber plate
 X(-.236,-.004,.0135,.0135,al,.0080,0,20);ext([[-.236,.004],[-.236,-.088],[-.222,-.088],[-.030,-.022],[-.030,.004]],.0110,dk,0,.0024,g);rbox(.118,.0180,.0310,po,-.158,.0290,0,g,0,0,0,.007);ext([[-.236,.036],[-.250,.036],[-.254,-.096],[-.236,-.092]],.0300,po,0,.0030,g);rbox(.0100,.132,.0360,M.rubber||M.black,-.2585,-.0300,0,g,0,0,.02,.004);
 // front: a square shroud with slots on all sides, aluminium strips in them
 rbox(.196,.0600,.0540,dk,.410,.0000,0,g,0,0,0,.007);sides(s=>{for(let i=0;i<4;i++){rbox(.034,.0125,.0030,M.gap,.342+i*.045,.0080,s*.0268,g,0,0,0,.002);rbox(.034,.0125,.0030,M.gap,.342+i*.045,-.0135,s*.0268,g,0,0,0,.002)}rbox(.180,.0028,.0026,M.acc,.410,-.0030,s*.0272,g,0,0,0,.0008)});rbox(.010,.0630,.0570,al,.508,0,0,g,0,0,0,.003);
 // short heavy barrel with flutes, folding front sight, a big ported brake with the red ring
 X(.505,.664,.0135,.0128,mt,0,0,20);inst(Array.from({length:6},(_,i)=>{const a=i/6*PI*2+.3;return [.590,Math.sin(a)*.0124,Math.cos(a)*.0124,-a]}),new T.BoxGeometry(.110,.0036,.0030),M.gap,g);rbox(.028,.0360,.0250,mt,.534,-.0100,0,g,0,0,0,.004);X(.655,.716,.0190,.0190,mt,0,0,22);for(const x of [.672,.687,.702])rbox(.0070,.0220,.0400,M.gap,x,.0010,0,g,0,0,0,.001);X(.6575,.6625,.0200,.0200,M.mgRed,0,0,22);X(.7155,.7165,.0075,.0075,M.gap);
 // glass sight in a square hood, lit red
 rbox(.064,.0120,.0300,mt,.150,.0680,0,g,0,0,0,.003);sides(s=>rbox(.050,.0460,.0050,mt,.150,.0940,s*.0230,g,0,0,0,.002));rbox(.052,.0055,.0510,mt,.150,.1165,0,g,0,0,0,.002);{const q=new T.Mesh(new T.PlaneGeometry(.042,.040),M.rfLens);q.rotation.y=PI/2;q.position.set(.158,.0935,0);q.renderOrder=3;g.add(q);const d=new T.Mesh(new T.CircleGeometry(.0014,10),new T.MeshBasicMaterial({color:0xff3020,toneMapped:false,fog:false}));d.rotation.y=-PI/2;d.position.set(.1570,.0935,0);g.add(d)}cyl(.0060,.0060,.0070,al,.140,.0880,.0280,g,'z',14);
 // grips, trigger, guard
 ext([[.036,-.044],[.006,-.043],[-.022,-.132],[-.017,-.140],[.014,-.145],[.021,-.137],[.039,-.080],[.046,-.052]],.0180,po,0,.0070,g);tube([V(.100,-.046,0),V(.098,-.067,0),V(.090,-.0735,0),V(.060,-.0735,0),V(.048,-.063,0)],.0026,mt,g,false,24);tube([V(.077,-.046,0),V(.082,-.056,0),V(.076,-.066,0)],.0025,al,g,false,10);
 rbox(.044,.0100,.0280,mt,.362,-.0350,0,g,0,0,0,.003);ext([[.344,-.036],[.380,-.036],[.377,-.070],[.381,-.122],[.374,-.131],[.350,-.131],[.343,-.122],[.349,-.070]],.0140,po,0,.0075,g);
 // the box, with the belt climbing out of it and over into the tray
 const mag=new T.Group();mag.name='Magazine';g.add(mag);rbox(.146,.1080,.0800,po,.002,-.0640,-.0060,mag,0,0,0,.010);rbox(.152,.0140,.0860,mt,.002,-.0140,-.0060,mag,0,0,0,.004);sides(s=>{rbox(.110,.0090,.0024,M.acc,.002,-.0560,-.0060+s*.0405,mag,0,0,0,.001);for(const x of [-.045,.049])rbox(.0060,.0820,.0030,mt,x,-.0660,-.0060+s*.0404,mag,0,0,0,.001)});rbox(.020,.0240,.0070,al,.074,-.0220,-.0060,mag,0,0,0,.002);
 {const c=new T.CatmullRomCurve3([V(0,-.014,-.036),V(0,.010,-.056),V(0,.038,-.066),V(0,.062,-.060),V(0,.0745,-.042),V(0,.0760,-.026)]);for(let i=0;i<9;i++){const q=c.getPoint(i/8);cyl(.0052,.0052,.040,M.brass,q.x-.008,q.y,q.z,mag,'x',8);cyl(.0022,.0044,.018,M.rfCopper||(M.rfCopper=cl(std({color:0x8a4a28,metalness:.7,roughness:.45}))),q.x+.021,q.y,q.z,mag,'x',8).rotation.y=0;if(i<8){const p=c.getPoint((i+.5)/8);rbox(.012,.0040,.0085,mt,p.x-.010,p.y,p.z,mag,0,0,0,.001)}}}
 mag.position.set(.165,-.048,0);
 RIFLES.push({name:'T4 · Belt-fed light machine gun',g,mag,rounds:100,butt:[-.263,-.033],muzzle:.716,sight:.0935,grip:[.014,-.091],gripDir:[.935,-.355],guard:[.362,-.084],gh:[.93,-.24,.28],gp:[-.29,-.02,.957],rate:.080,eject:[.200,.010,.030],hang:.225,grab:[.082,-.070,-.006]})}
// how far each one sits from where the AK does, metres ahead, up, to his right: rest = upright in his right hand, tuck = under his arm while he changes the magazine. The long magazine and the drum have to pass over the windshield frame, and he has to be able to reach the drum
RIFLES.forEach((r,i)=>{r.rest=[[-.018,.030,0],[-.036,.060,0],[-.025,.073,0],[0,0,0]][i];r.tuck=[[0,0,0],[0,0,0],[-.028,.005,-.012],[-.006,0,-.004]][i]});
RIFLES.forEach((r,i)=>r.g.visible=!i);
