// What shows on the pickup when a panel is gone, and its damage table. Loaded after tiers.js. How damage works is damage.js, the same for every vehicle.
const UNDER={},under=(n,o)=>{const g=sub(body,n);g.visible=false;UNDER[n]={g,by:o};return g};      // each group shows while one of the zones in "by" is off the truck
/* ---------- 1. engine bay: hood or a front fender ---------- */
{const B=under('Engine_Bay',['hood','fenL','fenR']);
 rbox(.014,.56,1.31,M.primer,1.004,.845,0,B,0,0,0,.004);rbox(.030,.030,1.31,M.primer,1.014,1.110,0,B,0,0,0,.006);
 // inner fenders: a wall with the wheel hump cut out of it, and the flange the fender is bolted to
 sides(s=>{const a0=Math.acos(.4695/.525),o=[[1.0,.62]];for(let i=0;i<=20;i++){const a=PI-a0-(PI-2*a0)*i/20;o.push([1.55+Math.cos(a)*.525,.385+Math.sin(a)*.525])}o.push([2.262,.62],[2.262,1.104],[1.0,1.128]);ext(shp(o),.010,M.primer,s*.654,0,B);
  bar(V(1.005,1.130,s*.678),V(2.262,1.106,s*.678),.052,.010,M.primer,B,V(0,1,0));inst([1.09,1.32,1.55,1.78,2.01,2.20].map(x=>[x,1.137-(x-1)*.019,s*.690,PI/2]),BOLT,M.steel,B);
  for(const x of [1.12,2.10])rbox(.10,.10,.006,M.gap,x,.98,s*.6595,B,0,0,0,.02);                                        // two holes in the wall
  tube([V(2.22,1.055,s*.58),V(1.65,1.082,s*.610),V(1.03,1.075,s*.58)],.009,M.black,B)});
 // what the radiator hangs in
 rbox(.034,.050,1.36,M.primer,2.250,1.080,0,B,0,0,0,.008);rbox(.034,.060,1.36,M.primer,2.250,.622,0,B,0,0,0,.008);sides(s=>rbox(.030,.44,.115,M.primer,2.250,.850,s*.600,B,0,0,0,.006));
 radiator(B,2.200,.850,1.00,.42,0,1);rod(V(1.90,.905,0),V(2.15,.850,0),.016,M.dsteel,B);
 booster(B,1.010,.985,-.44);battery(B,2.045,.905,-.505);washer(B,2.055,.895,.525);sides(s=>rbox(.26,.016,.07,M.dsteel,2.05,.800,s*.622,B,0,0,0,.004));
 tube([V(2.19,1.035,.28),V(2.05,1.075,.20),V(1.86,1.080,.05)],.021,M.black,B);tube([V(2.18,.690,-.32),V(2.02,.700,-.24),V(1.88,.780,-.08)],.021,M.black,B);
 tube([V(1.98,1.015,-.47),V(1.86,.99,-.45),V(1.52,.86,-.42),V(1.30,.74,-.30)],.010,M.acc,B);tube([V(2.11,1.015,-.47),V(1.95,1.02,-.32),V(1.84,.94,-.16)],.010,M.black,B);
 [-.04,.04].forEach(z=>tube([V(1.86,.90,z+.05),V(1.58,.86,z+.27),V(1.20,.94,z+.30),V(1.01,.99,z+.28)],.012,M.black,B))}
/* ---------- 2. behind each front fender ---------- */
sides(s=>{const t=s<0?'L':'R',B=under('Under_Fender_F'+t,['fen'+t]);rbox(.056,.60,.150,M.primer,.948,.855,s*.765,B,0,0,0,.010);for(const y of [.700,1.040]){rbox(.060,.052,.020,M.dsteel,.952,y,s*.846,B,0,0,0,.004);cyl(.010,.010,.066,M.steel,.968,y,s*.856,B,null,10)}
 coilover(B,V(1.64,.42,s*.556),V(1.61,.90,s*.556),.036,6);rod(V(1.44,.42,s*.560),V(1.41,.88,s*.560),.018,M.satin,B,10);tube([V(1.30,.62,s*.52),V(1.36,.56,s*.56),V(1.46,.46,s*.585)],.008,M.black,B)});
for(const t of ['L','R'])UNDER['Fender_Back_'+t]={g:body.getObjectByName('Fender_Back_'+t),by:['fen'+t],not:true};
/* ---------- 3. behind the bumpers and the tailgate ---------- */
const studs2=(l,g)=>inst(l.flatMap(([x,y,z])=>[[x,y,z+.010],[x,y,z-.010]]),BOLT,M.steel,g);
{const B=under('Under_Front',['bumpF']);rbox(.060,.090,1.12,M.satin,2.188,.552,0,B,0,0,0,.010);
 // what the bumper hung on: one stub is straight, the other one was bent before it let go
 for(const [s,dy,dz,L] of [[1,.010,.010,.135],[-1,-.050,-.055,.105]]){rbox(.012,.120,.105,M.satin,2.226,.552,s*.38,B,0,0,0,.004);bar(V(2.215,.552,s*.38),V(2.300,.552,s*.38),.082,.013,M.dsteel,B,V(0,0,1));bar(V(2.294,.552,s*.38),V(2.294+L,.552+dy,s*.38+dz),.078,.012,M.dsteel,B,V(0,0,1));const n=V(0,0,1);studs2([[2.330,.570+dy*.3,s*.38+dz*.3],[2.330,.535+dy*.3,s*.38+dz*.3]],B)}}
{const B=under('Under_Rear',['bumpR']);for(const [s,dy,L] of [[1,-.040,.085],[-1,.006,.110]]){rbox(.012,.130,.100,M.satin,-2.306,.505,s*.38,B,0,0,0,.004);bar(V(-2.300,.545,s*.38),V(-2.300-L,.545+dy,s*.385),.070,.012,M.dsteel,B,V(0,0,1));studs2([[-2.352,.560+dy*.5,s*.383],[-2.352,.530+dy*.5,s*.383]],B)}}
{const B=under('Under_Tail',['lid']),x=P.bed[1]-.014,link=new T.TorusGeometry(.0125,.0036,6,12);sides(s=>{cyl(.013,.013,.060,M.steel,x,.822,s*.706,B,'z',12);rbox(.034,.060,.012,M.dsteel,x,.826,s*.722,B,0,0,0,.004);cyl(.009,.009,.034,M.steel,x,1.115,s*.712,B,'z',10)});
 // the chains it hung on. One tore off short
 inst(Array.from({length:14},(_,i)=>[x-.006+.004*Math.sin(i*1.9),1.090-i*.0195,.702+.005*Math.sin(i*1.3),0,i%2?PI/2:0,.08*Math.sin(i)]),link,M.steel,B);inst(Array.from({length:4},(_,i)=>[x-.004,1.090-i*.0195,-.702,0,i%2?PI/2:0,0]),link,M.steel,B)}
/* ---------- 4. the grille and the lamp behind a bumper that was torn off: beaten in ---------- */
{const N=pieces.Nose.children[0],B=sub(N,'Nose_Beaten');B.visible=false;UNDER.Nose_Beaten={g:B,by:['bumpF']};for(const n of ['Nose_Bars','Nose_Lamp'])UNDER[n]={g:N.children.find(o=>o.name===n),by:['bumpF'],not:true};
 const bent=(y,l,m,w=.013)=>flatBar(l.map(([z,dx,dy])=>V(2.353+dx,y+dy,z)),w,.012,m,B);
 bent(.825,[[-.42,0,0],[-.10,-.004,-.004],[.20,-.012,-.014],[.42,0,0]],M.dsteel);bent(.871,[[-.42,0,0],[-.05,-.012,.004],[.14,-.016,-.022],[.30,-.004,-.034]],M.dsteel);bent(.963,[[-.42,0,0],[-.16,.006,.010],[.02,.022,.034]],M.dsteel);bent(1.009,[[-.42,0,0],[0,-.006,-.006],[.42,0,0]],M.dsteel);
 bent(.917,[[-.42,.007,0],[-.12,.002,-.006],[.10,-.010,-.022],[.26,.006,-.058],[.36,.030,-.105]],SKIN,.034);
 // the lamp: an empty bowl, a few teeth of glass left in the rim
 rbox(.004,.135,.198,M.black,2.3625,.925,.575,B,0,0,0,.002);const tooth=(o)=>{const g=new T.Shape(shp(o).getPoints());const m=mesh(new T.ShapeGeometry(g),M.lensD,B,2.3655,.925,.575,0,PI/2,0);m.material=M.lensT||(M.lensT=(q=>{q.side=T.DoubleSide;return q})(M.lensD.clone()))};
 tooth([[-.099,.067],[-.040,.067],[-.072,.030],[-.099,-.012]]);tooth([[.099,-.067],[.030,-.067],[.052,-.034],[.099,.005]]);tooth([[.099,.067],[.099,.040],[.060,.067]]);tooth([[-.099,-.067],[-.060,-.067],[-.099,-.046]])}
/* ---------- 5. the damage table. A zone's key is the first car's key for the same place, so the game's table of hits fits: "lid" is the tailgate, "q" a side of the bed.
   off: bolted on, so it can tear off (the rest dents and rips). hp: how much damage takes it from new to torn, times the pickup's share of health. at: its middle. face: the way it looks. fly: how it leaves.
   ajar / sag: how it hangs once it is dented. keep: no dent here, in [x, x, z, z]. look: where the camera goes ---------- */
const DMG={health:.8,smoke:[1.55,1.20,.45],say:'The hood, the tailgate, the bumpers and the front fenders can tear off. The doors, the bed and the roof rip, but they stay on.',
 zones:[
  {k:'hood',n:'Hood',off:1,hp:30,at:[1.66,1.16,0],face:[0,1,0],fly:[1.7,3.2,0],parts:()=>[pieces.Hood],skin:()=>pieces.Hood.children[0].children.filter(o=>/^Hood_T\d$/.test(o.name)),hit:m=>m.name==='Hood_T1',ajar:[0,0,.035],keep:[[1.02,2.02,-.34,.34]],look:[.42,.92]},
  {k:'lid',n:'Tailgate',off:1,hp:26,at:[-2.41,.985,0],face:[-1,0,0],fly:[-1.7,3,0],parts:()=>[pieces.Tailgate],up:[-1,0,0],ajar:[0,0,.13],look:[PI-.40,1.22]},
  {k:'bumpF',n:'Front bumper',off:1,hp:34,at:[2.44,.60,0],face:[1,0,0],fly:[2.2,1.8,0],parts:()=>parts.front.flat(),skin:()=>[pieces.Front_Stock],sag:[[2.44,.6,-.8],[-.060,0,0]],look:[.40,1.34]},
  {k:'bumpR',n:'Rear bumper',off:1,hp:30,at:[-2.46,.60,0],face:[-1,0,0],fly:[-2.2,1.8,0],parts:()=>[pieces.Bumper_Rear],sag:[[-2.46,.6,-.8],[.055,0,0]],look:[PI-.40,1.34]},
  ...[-1,1].flatMap(s=>{const t=s<0?'L':'R',w=s<0?'driver’s':'passenger’s',W=w[0].toUpperCase()+w.slice(1);return [
   {k:'fen'+t,n:W+' fender',off:1,hp:26,at:[1.62,.88,s*.84],face:[0,0,s],fly:[0,2.6,s*2.1],parts:()=>[pieces['Fender_F'+t]],look:[s*.78,1.25]},
   {k:'dF'+t,n:W+' door',hp:30,at:[.40,.92,s*.87],face:[0,0,s],parts:()=>[pieces['Door_F'+t]],ajar:[0,s*.07,0],look:[s*1.40,1.25]},
   {k:'q'+t,n:'Bed, '+w+' side',hp:30,at:[-1.48,.95,s*.87],face:[0,0,s],parts:()=>[pieces['Bed_Side_'+t]],look:[s*2.20,1.22]}]}),
  {k:'roof',n:'Cab roof',hp:40,at:[.03,1.76,0],face:[0,1,0],parts:()=>[body.getObjectByName('Roof')],look:[.80,.80]}],
 glass:[{k:'ws',n:'Windshield',hp:26,of:()=>glass.ws},{k:'rw',n:'Rear window',hp:22,of:()=>glass.rw},{k:'dw',n:'Driver’s window',hp:18,of:()=>glass.L},{k:'gw',n:'Passenger’s window',hp:18,of:()=>glass.R}],
 // a zone the pickup does not have sends its hits here: it has no rear doors, so the bed takes them
 instead:{dRL:'qL',dRR:'qR'},
 wreck:{hood:2,bumpF:2,fenL:1,dFL:1,dFR:1,qR:1,lid:1},wreckGlass:{ws:2,dw:1,gw:1,rw:1}};
