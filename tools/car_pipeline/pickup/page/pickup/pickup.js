// The pickup: its shape, its gun ring, its front seat and its hitch. Everything it is built WITH is in kit.js.
// Vehicle space, metres: x forward, y up, z toward the passenger side, ground at y 0. Headings: 0 = front, 90 = passenger side, 180 = rear.
// Rule kept from the first car: whatever moves or can come off is its own named node, pivoted where the real hinge is.

/* ---------- 1. the numbers ---------- */
const P={nose:2.34,cowl:.98,door:[.965,-.170],cab:-.53,bed:[-.59,-2.38],fa:SIZE.axles[0],ra:SIZE.axles[1],half:.88,sill:.56,split:.80,belt:1.17,rail:1.18,floor:.80,roof:1.82,
 ring:-1.42,gunR:.62,gunY:2.075,          // the ring's middle, how far ahead of it the gun pivots, and how high
 ball:[-2.72,.37]};                        // the tow ball. Same height as on the first car, so trailers sit level; the game's trailers need the new distance
const STANCES=[['Lowered',{r:.355,w:.25,b:-.06}],['Stock',{r:.385,w:.27,b:0}],['Lifted',{r:.445,w:.31,b:.13}]];

/* ---------- 2. one function for the side of the body: everything on the side hangs off it ---------- */
const arch=(x,c)=>{const d=Math.abs(x-c),a=.51;return d<a?.385+.515*Math.pow(1-Math.pow(d/a,2.5),1/2.5):0};
const archY=x=>Math.max(arch(x,P.fa),arch(x,P.ra));
const lowY=x=>Math.max(P.sill,archY(x));
function sideSurf(x,y){let w=P.half;if(y<.74)w-=((.74-y)/.2)**2*.035;if(y>.99)w-=((y-.99)/.2)**2*.035;w+=.009*Math.exp(-(((y-.955)/.03)**2));if(x>1.95)w-=.05*((x-1.95)/.39)**2;return w}
const topY=(x,z)=>{const e=1.170-.034*(x-P.cowl);return e+.026*(1-Math.min(1,(z/.85)**2))-(x>2.18?.045*((x-2.18)/.16)**2:0)};
// sample points along the body, closer together where the wheel arches turn
function xsFor(a,b){const s=new Set([a,b]);for(let x=Math.min(a,b);x<Math.max(a,b);x+=.05)s.add(+x.toFixed(4));for(const c of [P.fa,P.ra])for(const d of [0,.1,.2,.28,.35,.40,.44,.465,.48,.492,.500,.506,.5095,.5102])for(const q of [c-d,c+d])if(q>Math.min(a,b)&&q<Math.max(a,b))s.add(+q.toFixed(4));return [...s].sort((p,q)=>p-q)}
// a panel swept along x: sec(x) gives its outline as [z,y] points, the same number at every x: up the outside, in over the top, down the inside. s -1 mirrors it.
function sweep(xs,sec,s,mat,p,name){const A=xs.map(x=>sec(x).map(q=>V(x,q[1],s*q[0]))),pos=[],n=A[0].length,q=oq(pos),c=V(0,0,0);
 for(let i=0;i<A.length-1;i++)for(let j=0;j<n-1;j++){const a=A[i][j],b=A[i+1][j],g=A[i][j+1],h=A[i+1][j+1],ty=g.y-a.y+h.y-b.y,tz=(g.z-a.z+h.z-b.z)*s;if(Math.abs(ty)+Math.abs(tz)<1e-7)continue;q(a,b,g,h,c.set(0,-tz,ty*s))}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));const m=add(new T.Mesh(crease(g,38),mat),p);if(name)m.name=name;return m}
const lin=(a,b,n)=>Array.from({length:n+1},(_,i)=>lerp(a,b,i/n));
// outline of a side panel from yb up to yt, rounded over the shoulder and in to zin; for the bed it goes on down the inside to 'down'
function outline(yb,yt,r,zin,down){return x=>{const b=Math.min(yb(x),yt-r-.001),o=lin(b,yt-r,9).map(y=>[sideSurf(x,y),y]),z0=sideSurf(x,yt-r);for(let i=1;i<=6;i++){const a=i/6*PI/2;o.push([z0-r+Math.cos(a)*r,yt-r+Math.sin(a)*r])}
 o.push([lerp(z0-r,zin,.5),yt],[zin,yt]);if(down)o.push([zin,lerp(yt,down,.5)],[zin,down]);return o}}
const lower=x=>lin(Math.min(lowY(x),P.split),P.split,5).map(y=>[sideSurf(x,y),y]);

/* ---------- 3. body ---------- */
const HOLES=[null,null,[1.17,1.94,.285],[1.10,1.84,.225]];           // where the shaker and the blower come through the hood: from x, to x, half as wide
M.paint2.side=T.DoubleSide;const SKIN=M.paintD;           // panels are single sheets, so they are drawn from both sides
const STRIPE=['#d8a03a','#c9602a','#7e2a22'].map(c=>cl(std({map:grimeT,color:c,roughness:.7,side:T.DoubleSide}))),stripes=[];
{
 sides(s=>{const t=s<0?'L':'R';
  // front fender, bolted on: its top follows the hood
  const F=piece('Fender_F'+t,V(1.55,.8,s*.84)),fx=xsFor(P.cowl,P.nose);
  sweep(fx,x=>outline(q=>Math.max(P.split,lowY(q)),topY(x,.85),.045,.672)(x).map(([z,y],i,a)=>i>=a.length-2?[z,topY(x,z)]:[z,y]),s,SKIN,F,'Fender_F'+t+'_Skin');
  sweep(fx,lower,s,M.paint2,F);
  // door, hinged at its front edge. The window frame rides on it.
  const D=piece('Door_F'+t,V(P.door[0],.9,s*.87)),dx=xsFor(P.door[1],P.door[0]),low=x=>lin(.625,P.split,5).map(y=>[sideSurf(x,y),y]);
  sweep(dx,outline(()=>P.split,P.belt,.035,.765),s,SKIN,D,'Door_F'+t+'_Skin');sweep(dx,low,s,M.paint2,D);
  // the corner of the cab, and the rocker under the door
  sweep(xsFor(P.cab,P.door[1]-.01),outline(()=>P.split,P.belt,.035,.765),s,SKIN,body,'Cab_Corner_'+t);sweep(xsFor(P.cab,P.door[1]-.01),low,s,M.paint2,body);
  sweep(xsFor(P.cab,P.cowl),x=>[[.70,.51],...lin(.52,.615,3).map(y=>[sideSurf(x,y),y]),[.81,.62]],s,M.paint2,body,'Rocker_'+t);
  // bed side: outside, over the rail and down the inside to the floor
  const B=piece('Bed_Side_'+t,V(P.ra,.8,s*.84)),bx=xsFor(P.bed[1],P.bed[0]);
  sweep(bx,outline(x=>Math.max(P.split,lowY(x)),P.rail,.03,.765,P.floor),s,SKIN,B,'Bed_Side_'+t+'_Skin');sweep(bx,lower,s,M.paint2,B);
  rbox(1.77,.014,.075,M.satin,-1.485,P.rail+.006,s*.808,B,0,0,0,.004);                 // rubber cap on the rail
  rbox(.92,.15,.16,SKIN,P.ra,P.floor+.07,s*.69,body,0,0,0,.03);                        // wheel tub inside the bed
  // three faded stripes along the crease, each cut where the panels are
  [[F,P.nose-.05,P.cowl+.006],[D,P.door[0]-.004,P.door[1]+.004],[body,P.door[1]-.014,P.cab+.004],[B,P.bed[0]-.006,P.bed[1]+.03]].forEach(([p,a,b])=>STRIPE.forEach((m,i)=>{const y=.945-i*.040,z=q=>Math.max(y-.034,archY(q)+.045);stripes.push(sweep(xsFor(b,a),x=>{const y0=Math.min(z(x),y);return [[sideSurf(x,y0)+.0016,y0],[sideSurf(x,y)+.0016,y]]},s,m,p))}));
  // flares and wheel wells. FB: the outer half of the well and the dark sheet behind the fender, only there while the fender is
  const FB=sub(body,'Fender_Back_'+t);
  for(const c of [P.fa,P.ra]){const rim=[];for(let i=0;i<=44;i++){const a=PI*i/44,y=.385+.515*Math.pow(Math.abs(Math.sin(a)),.8),x=c+.51*Math.sign(Math.cos(a))*Math.pow(Math.abs(Math.cos(a)),.8);if(y>P.sill-.02)rim.push([x,y])}
   const pos=[],q=oq(pos),at=(i,k,o)=>{const [x,y]=rim[i],dx=x-c,dy=y-.40,L=Math.hypot(dx,dy);return V(x+dx/L*k,y+dy/L*k,s*(sideSurf(x+dx/L*k,Math.min(1.15,y+dy/L*k))+o))},nr=(i,z)=>V(rim[i][0]-c,rim[i][1]-.40,z*s);
   for(let i=0;i<rim.length-1;i++){q(at(i,.065,.003),at(i+1,.065,.003),at(i,.042,.045),at(i+1,.042,.045),nr(i,1));q(at(i,.042,.045),at(i+1,.042,.045),at(i,-.006,.052),at(i+1,-.006,.052),V(0,0,s));q(at(i,-.006,.052),at(i+1,-.006,.052),at(i,-.012,-.03),at(i+1,-.012,-.03),nr(i,0).multiplyScalar(-1))}
   const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));add(new T.Mesh(crease(g,40),M.satin),c>0?F:B).name='Flare_'+(c>0?'F':'R')+t;
   const well=(z,w,p)=>{const g=new T.CylinderGeometry(.525,.525,w,36,1,true,PI/2,PI);g.rotateX(PI/2);mesh(g,M.liner,p,c,.385,s*z)};if(c>0){well(.585,.18,body);well(.765,.18,FB)}else well(.675,.36,body);mesh(new T.CircleGeometry(.54,30,0,PI),M.liner,body,c,.385,s*.50)}
  // dark sheets behind the panels, so no gap looks through the truck
  mesh(new T.PlaneGeometry(1.48,.58),M.liner,body,.22,.87,s*.755);mesh(new T.PlaneGeometry(1.30,.34),M.liner,FB,1.64,.89,s*.668);
  if(s<0){const z=sideSurf(-.80,1.07);const f=new T.Group();f.name='Fuel_Stock';B.add(f);rbox(.15,.15,.006,SKIN,-.80,1.055,-(z+.003),f,0,0,0,.003);cyl(.011,.011,.012,M.chrome,-.75,1.055,-(z+.007),f,'z',10)}   // fuel door
 });
 // hood: hinged at the cowl, a raised panel down the middle
 const H=piece('Hood',V(P.cowl+.02,1.185,0)),up=V(0,1,0),hy=(x,z)=>topY(x,z)+.015*ease(clamp((.40-Math.abs(z))/.06,0,1))*ease(clamp((2.26-x)/.10,0,1))*ease(clamp((x-1.03)/.08,0,1));
 HOLES.forEach((o,t)=>{const pos=[],q=oq(pos),pt=(x,z)=>V(x,hy(x,z),z),cut=(a,b,n,more)=>{const l=lin(a,b,n);for(const m of more){let k=0;l.forEach((v,i)=>{if(Math.abs(v-m)<Math.abs(l[k]-m))k=i});l[k]=m}return l},xs=cut(P.cowl+.022,P.nose-.012,30,o?[o[0],o[1]]:[]),zs=cut(-.664,.664,36,o?[-o[2],o[2]]:[]);
  for(let i=0;i<30;i++)for(let j=0;j<36;j++){const x=(xs[i]+xs[i+1])/2,z=(zs[j]+zs[j+1])/2;if(o&&x>o[0]&&x<o[1]&&Math.abs(z)<o[2])continue;q(pt(xs[i],zs[j]),pt(xs[i+1],zs[j]),pt(xs[i],zs[j+1]),pt(xs[i+1],zs[j+1]),up)}
  const hg=new T.BufferGeometry();hg.setAttribute('position',new T.Float32BufferAttribute(pos,3));const m=add(new T.Mesh(crease(hg,30),SKIN),H);m.name='Hood_T'+(t+1);m.visible=!t});
 sides(s=>ribbon(lin(P.cowl+.02,P.nose,24).map(x=>[V(x,topY(x,.668)+.0014,s*.6635),V(x,topY(x,.668)+.0014,s*.6725)]),M.gap,body));
 rbox(.075,.02,1.52,M.black,P.cowl-.016,1.182,0,body,0,0,.05,.006);rbox(1.30,.02,1.30,M.liner,1.64,1.05,0).name='Hood_Dark';
 // nose: small, flat and upright. One lamp a side in a dark opening with a painted bar across it, amber at the corners
 const N=piece('Nose',V(2.32,.9,0));
 rbox(.05,.075,1.60,SKIN,2.325,1.075,0,N,0,0,0,.022);rbox(.045,.235,1.60,M.paint2,2.32,.683,0,N,0,0,0,.02);sides(s=>rbox(.05,.30,.075,SKIN,2.322,.92,s*.785,N,0,0,0,.018));
 rbox(.03,.25,1.50,M.black,2.330,.920,0,N,0,0,0,.004);
 const NB=sub(N,'Nose_Bars'),NL=sub(N,'Nose_Lamp');for(let i=0;i<5;i++)rbox(.016,.012,.84,M.satin,2.350,.825+i*.046,0,NB,0,0,0,.004);rbox(.022,.040,.84,SKIN,2.357,.917,0,NB,0,0,0,.008);sides(s=>rbox(.022,.235,.020,SKIN,2.352,.920,s*.425,N,0,0,0,.006));
 sides(s=>{rbox(.026,.185,.255,M.chrome,2.348,.925,s*.575,N,0,0,0,.012);rbox(.02,.135,.198,M.lensD,2.362,.925,s*.575,s>0?NL:N,0,0,0,.018);rbox(.004,.11,.17,M.lens,2.358,.925,s*.575,s>0?NL:N);
  rbox(.02,.185,.052,M.amber,2.350,.925,s*.735,N,0,0,0,.008);rbox(.075,.045,.012,M.amber,2.16,.86,s*(sideSurf(2.16,.86)+.004),pieces['Fender_F'+(s<0?'L':'R')].children[0],0,0,0,.004)});
 // front bumper: a plain steel channel, black ends, tow hooks
 const FB=piece('Front_Stock',V(2.42,.62,0));rbox(.075,.145,1.56,M.chrome,2.445,.615,0,FB,0,0,0,.028);sides(s=>{rbox(.22,.15,.055,M.black,2.375,.615,s*.815,FB,0,s*.30,0,.022);rbox(.028,.17,.06,M.black,2.487,.618,s*.34,FB,0,0,0,.012);
  mesh(new T.TorusGeometry(.032,.011,8,18,PI*1.5),M.acc,FB,2.49,.535,s*.55,0,0,PI*.75);rbox(.30,.08,.05,M.satin,2.27,.55,s*.38,FB,0,0,0,.01)});
 // tail: gate with a stencil, tall lamps, step bumper
 const G=P.bed[1],TG=piece('Tailgate',V(G-.01,P.floor,0));rbox(.04,.365,1.42,SKIN,G-.013,.985,0,TG,0,0,0,.012);rbox(.012,.225,1.22,SKIN,G-.036,.975,0,TG,0,0,0,.005);rbox(.02,.028,.15,M.chrome,G-.045,1.125,0,TG,0,0,0,.008);
 const st=cvs(1024,160,(g,w,h)=>{g.clearRect(0,0,w,h);g.fillStyle='#e9e2d0';g.textAlign='center';g.textBaseline='middle';g.font='600 112px Oswald, Impact, sans-serif';g.fillText('CROSS  COUNTRY',w/2,h/2+6);g.globalCompositeOperation='destination-out';for(let i=0;i<420;i++){g.globalAlpha=.3+R()*.6;g.beginPath();g.arc(R()*w,R()*h,R()*3.2,0,7);g.fill()}g.globalAlpha=1;for(let i=1;i<14;i++)g.fillRect(w*(.105+i*.0605),0,4,h)});
 mesh(new T.PlaneGeometry(1.12,.175),std({map:st,transparent:true,roughness:.9,polygonOffset:true,polygonOffsetFactor:-2}),TG,G-.0428,.965,0,0,-PI/2,0).castShadow=false;
 rbox(.035,.235,1.66,M.paint2,G-.002,.680,0,body,0,0,0,.012);
 sides(s=>{const L=s<0?'L':'R';rbox(.04,.365,.125,SKIN,G-.002,.985,s*.785,body,0,0,0,.012);rbox(.02,.27,.095,M.black,G-.024,.985,s*.785,body,0,0,0,.006).name='Lamp_Rear_'+L;rbox(.018,.165,.078,M.tail,G-.031,1.032,s*.785,body,0,0,0,.006);rbox(.018,.068,.078,M.lensD,G-.031,.900,s*.785,body,0,0,0,.006)});
 const RB=piece('Bumper_Rear',V(-2.46,.6,0));rbox(.14,.12,1.60,M.chrome,-2.465,.600,0,RB,0,0,0,.022);rbox(.115,.008,1.48,M.black,-2.465,.663,0,RB,0,0,0,.003);sides(s=>rbox(.26,.075,.05,M.satin,-2.30,.56,s*.38,RB,0,0,0,.01));
 const pl=cvs(256,128,(g,w,h)=>{g.fillStyle='#d4ceb4';g.fillRect(0,0,w,h);g.strokeStyle='#6a2a1c';g.lineWidth=6;g.strokeRect(5,5,w-10,h-10);g.fillStyle='#6a2a1c';g.font='bold 60px Arial';g.textAlign='center';g.textBaseline='middle';g.fillText('CCZ 84',w/2,h/2+8);blot(g,w,h,'#7a4a22',40,8,.5);blot(g,w,h,'#5a5040',30,14,.2);g.globalAlpha=1}),pm=std({map:pl,roughness:.6,metalness:.3});
 mesh(new T.PlaneGeometry(.27,.135),pm,RB,-2.539,.600,.46,0,-PI/2,0);mesh(new T.PlaneGeometry(.27,.135),pm,FB,2.490,.605,0,0,PI/2,0);
 // bed floor with ribs, bulkhead behind the cab
 rbox(1.80,.03,1.53,SKIN,-1.485,P.floor-.012,0,body,0,0,0,.004);for(let i=-5;i<=5;i++)rbox(1.76,.014,.05,M.dsteel,-1.485,P.floor+.008,i*.125,body,0,0,0,.004);
 rbox(.03,.375,1.55,SKIN,P.bed[0]-.012,.990,0,body,0,0,0,.008);
}
/* ---------- 4. cab above the belt: leans in toward the roof ---------- */
const inZ=y=>lerp(.795,.682,clamp((y-P.belt)/.55,0,1));
function lean(pts,holes,thick,s,mat,p,off){const sh=shp(pts);(holes||[]).forEach(h=>sh.holes.push(new T.Path(h.map(q=>new T.Vector2(q[0],q[1])))));const g=exg(sh,thick,0),a=g.attributes.position;for(let i=0;i<a.count;i++)a.setZ(i,s*(inZ(a.getY(i))+(off||0))+a.getZ(i));return add(new T.Mesh(crease(g,35),mat),p)}
const glass={};
{
 const hole=[[.815,1.200],[.495,1.648],[-.122,1.668],[-.122,1.200]];
 sides(s=>{const t=s<0?'L':'R',D=pieces['Door_F'+t].children[0];
  lean([[.905,P.belt],[.516,1.692],[-.162,1.714],[-.162,P.belt]],[hole],.034,s,SKIN,D,-.006).name='Window_Frame_'+t;
  const gl=lean(hole,null,.006,s,M.glass,D,-.012);gl.name='Glass_'+(s<0?'df':'dp');gl.renderOrder=2;glass[t]=gl;
  rbox(1.04,.016,.02,M.black,.39,P.belt+.010,s*.785,D,0,0,0,.004);
  rbox(.14,.032,.026,M.black,-.060,1.095,s*(sideSurf(0,1.095)+.014),D,0,0,0,.012);cyl(.012,.012,.014,M.chrome,-.10,1.045,s*(sideSurf(0,1.045)+.004),D,'z',12);
  const mz=s*1.015;rod(V(.80,1.19,s*.80),V(.79,1.255,mz-s*.06),.013,M.satin,D);rbox(.05,.135,.195,M.satin,.79,1.300,mz,D,0,s*.12,0,.018);rbox(.006,.110,.168,M.chrome,.763,1.300,mz-s*.003,D,0,s*.12,0,.003);
  bar(V(.952,1.155,s*.785),V(.534,1.724,s*.690),.056,.056,SKIN,body,V(0,0,s)).name='Pillar_A_'+t;
  lean([[-.194,P.belt-.004],[-.194,1.738],[-.452,1.738],[-.526,P.belt-.004]],null,.046,s,SKIN,body,-.012).name='Pillar_C_'+t;
  rod(V(.556,1.722,s*.712),V(-.452,1.735,s*.712),.009,M.chrome)});
 const g=exg(new T.Shape(shp([[.555,1.722],[.518,1.754],[.10,1.768],[-.38,1.764],[-.452,1.724]]).getSpacedPoints(60)),1.33,.032,{steps:16,bevelSegments:5}),a=g.attributes.position;
 for(let i=0;i<a.count;i++){const z=a.getZ(i),y=a.getY(i);a.setY(i,y+.017*(1-Math.min(1,(z/.70)**2))*clamp((y-1.72)/.05,0,1)-.012*Math.max(0,(Math.abs(z)-.58)/.12)**2)}add(new T.Mesh(crease(g,42),SKIN),body).name='Roof';
 const quad=(c,mat,name)=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(c.flat(),3));g.setAttribute('uv',new T.Float32BufferAttribute([0,0,1,0,1,1,0,1],2));g.setIndex([0,1,2,0,2,3]);g.computeVertexNormals();const m=new T.Mesh(g,mat);m.renderOrder=2;m.name=name;body.add(m);return m};
 const ws=[[.940,1.192,-.762],[.940,1.192,.762],[.548,1.712,.664],[.548,1.712,-.664]],rw=[[-.522,1.212,.610],[-.522,1.212,-.610],[-.464,1.652,-.575],[-.464,1.652,.575]];
 glass.ws=quad(ws,M.glass,'Glass_ws');glass.rw=quad(rw,M.glass,'Glass_rw');for(const c of [ws,rw])c.forEach((q,i)=>rod(V(...q),V(...c[(i+1)%4]),.012,M.black,body,8));
 rbox(.035,.38,1.56,SKIN,P.cab+.012,.985,0,body,0,0,0,.008);bar(V(-.525,1.186,-.77),V(-.525,1.186,.77),.05,.035,SKIN,body,V(1,0,0));bar(V(-.460,1.698,-.69),V(-.460,1.698,.69),.09,.035,SKIN,body,V(1,0,0));sides(s=>bar(V(-.523,1.18,s*.69),V(-.460,1.72,s*.628),.13,.035,SKIN,body,V(1,0,0)));
 [[-.58,-.04],[.04,.58]].forEach(([z0,z1],i)=>{const w=piece('Wiper_'+'LR'[i],V(.945,1.200,z0));bar(V(.950,1.198,z0),V(.928,1.226,z1),.012,.008,M.satin,w,V(.6,.8,0));bar(V(.942,1.204,z0+.13),V(.924,1.228,z1),.02,.004,M.black,w,V(.6,.8,0))});
 rod(V(.94,1.175,.81),V(.82,1.90,.83),.0028,M.chrome);cyl(.012,.014,.03,M.chrome,.94,1.185,.81,body,null,10);
 // roll bar behind the cab, with two lamps. It stays under the roof line: the gun swings over it
 const RK=piece('Roll_Bar',V(-.67,P.rail,0));tube([V(-.67,P.floor,-.70),V(-.67,1.45,-.70),V(-.67,1.68,-.66),V(-.67,1.74,-.54),V(-.67,1.74,.54),V(-.67,1.68,.66),V(-.67,1.45,.70),V(-.67,P.floor,.70)],.030,M.satin,RK,false,90);
 sides(s=>{rod(V(-.67,1.62,s*.68),V(-1.02,P.floor+.02,s*.72),.022,M.satin,RK);cyl(.064,.048,.055,M.satin,-.615,1.655,s*.40,RK,'x',22);cyl(.055,.055,.012,M.lensD,-.584,1.655,s*.40,RK,'x',22)});
}
/* ---------- 5. inside the cab ---------- */
const UP=.24,DX=.02,SIDE=.36;               // where the borrowed crew sits against the first car: higher, a touch forward, closer together
let steerW;
{
 rbox(1.44,.03,1.50,M.interior,.22,.895,0);rbox(.22,.18,1.48,M.satin,.82,1.095,0,body,0,0,0,.05);rbox(.03,.09,.42,M.black,.710,1.115,-SIDE,body,0,0,-.25,.01);[-.10,0,.10].forEach(z=>cyl(.036,.036,.012,M.gauge,.694,1.120,z-SIDE,body,'x',20));
 rbox(.48,.12,1.36,M.vinyl,.03,.970,0,body,0,0,0,.04).name='Seat_Bench';rbox(.11,.48,1.36,M.vinyl,-.215,1.245,0,body,0,0,.12,.04);for(const z of [-.34,0,.34])rbox(.40,.012,.012,M.black,.04,1.033,z,body,0,0,0,.003);
 rod(V(.74,1.06,-SIDE),V(.5+DX,.99+UP,-SIDE),.017,M.satin);
 steerW=mesh(new T.TorusGeometry(.165,.014,10,36),M.satin,body,.5+DX,.99+UP,-SIDE);steerW.name='Steering_Wheel';const k=28*PI/180;steerW.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(V(0,0,1),V(Math.sin(k),Math.cos(k),0),V(-Math.cos(k),Math.sin(k),0)));
 steerW.add(new T.Mesh(new T.BoxGeometry(.31,.022,.012),M.satin),new T.Mesh(new T.CylinderGeometry(.04,.04,.02,16).rotateX(PI/2),M.satin));
}
/* ---------- 6. underneath: frame, axles, exhaust, and the hitch ---------- */
{
 sides(s=>{rbox(4.5,.12,.055,M.satin,-.05,.49,s*.38,body,0,0,0,.01);for(const x of [P.ra,P.fa])bar(V(x+.55,.455,s*.47),V(x-.55,.455,s*.47),.05,.02,M.dsteel,body,V(0,0,1));rbox(.012,.26,.24,M.black,P.ra-.58,.38,s*.74,body,0,0,0,.004)});
 for(const x of [1.05,.15,-.65,-2.05])rbox(.08,.085,.76,M.satin,x,.49,0,body,0,0,0,.01);for(const x of [1.937,2.159])rbox(.06,.05,.76,M.satin,x,.575,0,body,0,0,0,.01);rbox(.68,.23,.26,M.dsteel,.25,.44,-.55,body,0,0,0,.04);rbox(.60,.30,.48,M.dsteel,1.34,.60,0,body,0,0,0,.05);
 tube([V(1.05,.45,.28),V(.15,.43,.30),V(-.8,.43,.30),V(-1.35,.57,.31),V(-1.92,.45,.54),V(-2.2,.42,.70),V(-2.30,.40,.865)],.027,M.rust,body);cyl(.068,.068,.50,M.rust,-.32,.43,.30,body,'x',18);
 const H=grp();H.name='TowHitch';rbox(.07,.07,.84,M.satin,-2.14,.42,0,H,0,0,0,.012);rbox(.42,.075,.075,M.satin,-2.34,.42,0,H,0,0,0,.01);rbox(.01,.052,.052,M.black,-2.551,.42,0,H,0,0,0,.004);
 rbox(.15,.05,.05,M.brushed,-2.585,.42,0,H,0,0,0,.008);rbox(.045,.18,.07,M.brushed,-2.655,.367,0,H,0,0,0,.01);rbox(.13,.026,.09,M.brushed,-2.70,.300,0,H,0,0,0,.008);cyl(.014,.016,.04,M.chrome,P.ball[0],.33,0,H,null,14);mesh(new T.SphereGeometry(.028,24,16),M.chrome,H,P.ball[0],P.ball[1],0).name='TowBall';
 cyl(.007,.007,.13,M.chrome,-2.47,.42,0,H,'z',10);sides(s=>mesh(new T.TorusGeometry(.018,.005,8,18),M.dsteel,H,-2.53,.375,s*.06,PI/2,0,0));
}
let wheelsG=null;
function buildWheels(){if(wheelsG)car.remove(wheelsG);wheelsG=new T.Group();wheelsG.name='Wheels';car.add(wheelsG);const st=STANCES[state.stance][1];
 for(const x of [P.fa,P.ra]){sides(s=>{const w=wheel(st.r,st.w,state.rim,true);w.name='Wheel_'+(x>0?'F':'R')+(s<0?'L':'R');w.position.set(x,st.r,s*.735);if(s<0)w.rotation.y=PI;w.rotation.z=x*.7+s;wheelsG.add(w)});
  cyl(.040,.040,1.3,M.satin,x,st.r,0,wheelsG,'z',14);mesh(new T.SphereGeometry(.12,18,12),M.satin,wheelsG,x,st.r,x>0?-.20:0).scale.set(1,1,.8);rod(V(x+(x>0?-.1:.1),st.r+.02,0),V(.1,.45,0),.028,M.dsteel,wheelsG)}
 body.position.y=st.b}

/* ---------- 7. the gun ring as it comes: a frame across the bed, a track, and a round floor that turns with the seat, the gunner and the gun.
   No walls and no shield. Everything that protects him is an upgrade (tiers.js) ---------- */
const SEATY=.995,GX=-.15;                  // the gunner's body against the first car: this much higher, and this far behind the middle of the ring
const turret=new T.Group();turret.name='Gun_Yaw';turret.position.set(P.ring,0,0);body.add(turret);
yaw.name='Gun_Mount';yaw.position.set(P.gunR,P.gunY,0);turret.add(yaw);
const ringY=(pts,mat,p,seg)=>add(new T.Mesh(new T.LatheGeometry(pts.map(q=>new T.Vector2(q[0],q[1])),seg||64),mat),p);
{
 const B=piece('Ring_Base',V(P.ring,P.rail,0));
 for(const d of [-.48,.48]){rbox(.085,.07,1.68,M.dsteel,P.ring+d,1.225,0,B,0,0,0,.01);sides(s=>{rbox(.15,.02,.09,M.dsteel,P.ring+d,1.197,s*.80,B,0,0,0,.004);inst([[P.ring+d-.052,1.208,s*.80,PI/2],[P.ring+d+.052,1.208,s*.80,PI/2]],BOLT,M.steel,B);bar(V(P.ring+d,1.20,s*.52),V(P.ring+d*.92,P.floor+.02,s*.46),.05,.05,M.dsteel,B,V(1,0,0))})}
 ringY([[.60,1.258],[.700,1.258],[.700,1.302],[.60,1.302],[.60,1.258]],M.dsteelD,B).position.x=P.ring;
 inst(Array.from({length:24},(_,i)=>{const a=i/24*PI*2;return [P.ring+Math.cos(a)*.684,1.302,Math.sin(a)*.684,PI/2]}),BOLT,M.steel,B);
 // turning part: a hoop on the track, struts up to a round floor, and a thin rail at hip height that carries the gun
 const Q=turret,box=(w,h,d,m,x,y,z,rx,ry,rz,r)=>rbox(w,h,d,m,x,y,z,Q,rx,ry,rz,r),gy=P.gunY,on=(a,r,y)=>V(Math.cos(a)*r,y,Math.sin(a)*r),hoop=(r,t,y,m)=>mesh(new T.TorusGeometry(r,t,10,64),m,Q,0,y,0,PI/2,0,0);
 ringY([[.612,1.304],[.668,1.304],[.668,1.328],[.612,1.328],[.612,1.304]],M.dsteelD,Q);
 for(let i=0;i<8;i++){const a=i*PI/4+PI/8;rod(on(a,.64,1.32),on(a,.545,1.634),.013,M.dsteel,Q,8)}
 cyl(.575,.575,.02,M.dsteel,0,1.640,0,Q,null,48);hoop(.575,.012,1.640,M.satin);for(let i=-3;i<=3;i++)rbox(2*Math.sqrt(.545**2-(i*.155)**2),.006,.022,M.satin,0,1.652,i*.155,Q,0,0,0,.002);
 hoop(.655,.016,1.826,M.satin).name='Ring_Rail';for(const a of [.36,-.36,1.35,-1.35,2.45,-2.45])rod(on(a,.565,1.645),on(a,.655,1.826),.012,M.satin,Q,8);
 cyl(.035,.045,.10,M.dsteel,GX-.03,1.69,0,Q,null,18);
 box(.38,.075,.40,M.vinyl,GX-.03,1.747,0,0,0,0,.03).name='Seat_Gunner';box(.07,.32,.36,M.vinyl,GX-.255,1.94,0,0,0,.10,.03);sides(s=>rod(V(GX-.15,1.715,s*.14),V(GX-.28,2.035,s*.14),.010,M.dsteel,Q));
 box(.18,.03,.26,M.dsteel,P.gunR,1.864,0,0,0,0,.008);sides(s=>{rod(V(.49,1.65,s*.09),V(P.gunR+.01,1.855,s*.09),.014,M.dsteel,Q,8);box(.055,.20,.014,M.dsteel,P.gunR-.028,1.97,s*.076,0,0,0,.004);cyl(.022,.022,.014,M.steel,P.gunR-.02,gy-.055,s*.088,Q,'z',14)});
 // what fills the bed, and the reason no crate goes there: ammunition for the ring, and a spare
 const C=grp();C.name='Bed_Ammo';const crate=(x,z,ry,h)=>{const g=new T.Group();g.position.set(x,P.floor+.016,z);g.rotation.y=ry;C.add(g);h=h||.20;rbox(.32,h,.18,M.olive,0,h/2,0,g,0,0,0,.010);rbox(.33,.02,.19,M.dsteel,0,h-.03,0,g,0,0,0,.004);rbox(.05,.03,.014,M.steel,0,h-.05,.098,g,0,0,0,.003)};
 crate(-2.24,-.52,PI/2+.04);crate(-2.02,-.55,PI/2-.05);crate(-2.12,-.55,PI/2+.08,.38);crate(-.86,-.30,.05);crate(-.86,.30,-.04);
 const sp=wheel(.36,.24,0,true);sp.name='Spare';sp.position.set(-2.00,P.floor+.15,.36);sp.rotation.x=-PI/2;C.add(sp);
}
/* ---------- 8. paint: every painted piece takes its dust, mud and rust from its place on the truck, not from its own shape. Runs last, after the upgrades ---------- */
function paintMap(){body.updateMatrixWorld(true);const v=V(0,0,0),on=new Set([M.paint,M.paintD,M.paint2,...STRIPE]);body.traverse(o=>{if(!o.isMesh||!on.has(o.material))return;if(o.geometry.index||[...rcache.values()].includes(o.geometry))o.geometry=o.geometry.clone();const a=o.geometry.attributes.position,u=new Float32Array(a.count*2);
 for(let i=0;i<a.count;i++){v.fromBufferAttribute(a,i).applyMatrix4(o.matrixWorld);u[i*2]=(v.x+v.z*.4+SIZE.len/2)/SIZE.len;u[i*2+1]=v.y/SIZE.high}o.geometry.setAttribute('uv',new T.BufferAttribute(u,2))})}
