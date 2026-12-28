// Shared vehicle kit, lifted from the first car's garage page (Dev Tool, garage.html). Everything here is about HOW things are built
// (paint, rust, bolts, wheels, hands, guns), nothing about the shape of one vehicle. A new vehicle is one more file next to this one.
// Vehicle space, metres: x forward, y up, z toward the passenger side. The ground is y 0.
const T=THREE,PI=Math.PI,V=(x,y,z)=>new T.Vector3(x,y,z);
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v)),lerp=(a,b,t)=>a+(b-a)*t,ease=t=>t*t*(3-2*t);
const scene=new T.Scene(),car=new T.Group(),body=new T.Group();car.name='Vehicle';body.name='Body';car.add(body);scene.add(car);
/* ---------- textures ---------- */
let _sd=84;const R=()=>{_sd=(_sd*16807)%2147483647;return (_sd-1)/2147483646}; // its own dice, so the same wear lands in the same place every time
function cvs(w,h,draw,lin){const c=document.createElement('canvas');c.width=w;c.height=h;draw(c.getContext('2d'),w,h);const t=new T.CanvasTexture(c);t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=8;if(!lin)t.encoding=T.sRGBEncoding;return t}
function blot(g,w,h,col,n,r,a){for(let i=0;i<n;i++){g.globalAlpha=a*(.25+.75*R());g.fillStyle=col;g.beginPath();g.ellipse(R()*w,R()*h,1+R()*r,1+R()*r*.6,R()*3,0,7);g.fill()}g.globalAlpha=1}
const rustT=cvs(512,512,(g,w,h)=>{g.fillStyle='#5e2c16';g.fillRect(0,0,w,h);blot(g,w,h,'#8a4120',600,22,.55);blot(g,w,h,'#2f150a',500,10,.6);blot(g,w,h,'#b0602c',400,5,.5);blot(g,w,h,'#4a4038',120,18,.35)});
const prustT=cvs(512,512,(g,w,h)=>{const gr=g.createLinearGradient(0,0,0,h);gr.addColorStop(0,'#7b8186');gr.addColorStop(1,'#5f5a55');g.fillStyle=gr;g.fillRect(0,0,w,h);
 for(let i=0;i<500;i++){g.globalAlpha=.08;g.fillStyle=R()<.5?'#fff':'#000';g.fillRect(R()*w,R()*h,R()*60,1)}
 blot(g,w,h,'#6e3417',160,34,.75);blot(g,w,h,'#9b4d22',260,12,.6);blot(g,w,h,'#2e1a10',140,6,.7);
 g.globalAlpha=.6;g.fillStyle='#5b2a14';for(let i=0;i<30;i++){const x=R()*w;g.fillRect(x,R()*h*.4,2+R()*3,h*(.2+R()*.5))}g.globalAlpha=1});
const brushT=cvs(256,256,(g,w,h)=>{g.fillStyle='#8e959b';g.fillRect(0,0,w,h);for(let i=0;i<1400;i++){g.globalAlpha=.06+R()*.08;g.fillStyle=R()<.5?'#c9cfd4':'#4d5257';g.fillRect(R()*w,R()*h,20+R()*120,1)}g.globalAlpha=1;blot(g,w,h,'#5a5048',30,10,.25)});
const oliveT=cvs(512,512,(g,w,h)=>{g.fillStyle='#4e5444';g.fillRect(0,0,w,h);blot(g,w,h,'#596050',300,30,.35);blot(g,w,h,'#3a3f33',200,20,.3);blot(g,w,h,'#8e9182',220,4,.8);blot(g,w,h,'#6b3a1e',60,5,.7);
 const gr=g.createLinearGradient(0,h*.6,0,h);gr.addColorStop(0,'rgba(40,30,20,0)');gr.addColorStop(1,'rgba(40,30,20,.45)');g.fillStyle=gr;g.fillRect(0,0,w,h)});
const compT=cvs(256,256,(g,w,h)=>{g.fillStyle='#25282b';g.fillRect(0,0,w,h);for(let i=0;i<3000;i++){g.fillStyle=R()<.5?'#2c3034':'#202326';g.fillRect(R()*w,R()*h,2,2)}});
const floorT=cvs(1024,1024,(g,w,h)=>{g.fillStyle='#1f2022';g.fillRect(0,0,w,h);blot(g,w,h,'#0e0d0c',14,90,.5);blot(g,w,h,'#2e2a24',60,70,.3);blot(g,w,h,'#303235',260,60,.18);blot(g,w,h,'#222325',260,50,.2);blot(g,w,h,'#1b1c1d',90,24,.25);
 for(let i=0;i<9000;i++){g.fillStyle=R()<.5?'#38393c':'#1d1e20';g.fillRect(R()*w,R()*h,1.5,1.5)}g.fillStyle='#161718';g.fillRect(0,0,w,4);g.fillRect(0,0,4,h)});
const grilleT=cvs(128,128,(g,w,h)=>{g.fillStyle='#050505';g.fillRect(0,0,w,h);g.fillStyle='#3a3c3e';for(let y=0;y<h;y+=16)g.fillRect(0,y,w,4);g.fillStyle='#202224';for(let x=0;x<w;x+=32)g.fillRect(x,0,3,h)});
const jacketT=cvs(128,128,(g,w,h)=>{g.fillStyle='#fff';g.fillRect(0,0,w,h);g.globalCompositeOperation='destination-out';for(let y=0;y<4;y++)for(let x=0;x<4;x++){g.beginPath();g.arc(x*32+16+(y%2)*16,y*32+16,9,0,7);g.fill()}});
function tireT(off){return cvs(1024,128,(g,w,h)=>{g.fillStyle='#7a7a7a';g.fillRect(0,0,w,h);const a=h*.3,b=h*.7;g.fillStyle='#a8a8a8';g.fillRect(0,a,w,b-a);g.fillStyle='#1a1a1a';
 if(!off){g.fillRect(0,h*.43,w,5);g.fillRect(0,h*.55,w,5);for(let i=0;i<96;i++){const x=i*w/96;g.fillRect(x,a,3,h*.12);g.fillRect(x+5,h*.6,3,h*.1);g.fillRect(x+2,h*.47,2,h*.08)}}
 else{for(let i=0;i<48;i++){const x=i*w/48;g.fillRect(x,a-8,6,b-a+16);g.fillRect(x+(i%2?10:0),h*.49,w/48-10,6)}}
 g.fillStyle='#909090';g.fillRect(0,h*.14,w,3);g.fillRect(0,h*.84,w,3)},true)}
const treadSt=tireT(0),treadOff=tireT(1);
// The paint map depends on the vehicle's size, so its length, height and wheel arches are arguments (on the first car they were fixed numbers).
const makeGrime=o=>{const U=x=>(x+o.len/2)/o.len,VV=y=>y/o.high;return cvs(2048,512,(g,w,h)=>{g.fillStyle='#fff';g.fillRect(0,0,w,h);
 const Y=v=>h*(1-v),PX=w/o.len;
 for(let i=0;i<9000;i++){g.globalAlpha=.07+R()*.1;g.fillStyle=R()<.7?'#cfc6b6':'#a89e8e';g.fillRect(R()*w,R()*h,1+R()*1.5,1+R()*1.5)}
 let gr=g.createLinearGradient(0,Y(VV(o.low+.45)),0,Y(VV(o.low)));gr.addColorStop(0,'rgba(128,112,92,0)');gr.addColorStop(.55,'rgba(118,100,80,.34)');gr.addColorStop(1,'rgba(92,76,60,.7)');g.globalAlpha=1;g.fillStyle=gr;g.fillRect(0,Y(VV(o.low+.45)),w,Y(VV(o.low))-Y(VV(o.low+.45)));
 gr=g.createLinearGradient(0,Y(1),0,Y(.68));gr.addColorStop(0,'rgba(200,188,168,.4)');gr.addColorStop(1,'rgba(200,188,168,0)');g.fillStyle=gr;g.fillRect(0,Y(1),w,Y(.68)-Y(1));
 for(const cx of o.axles.map(U))for(let i=0;i<1700;i++){const a=PI*(.04+R()*.92),rr=(o.arch+Math.pow(R(),2)*.3)*PX;g.globalAlpha=.12+R()*.28;g.fillStyle=R()<.6?'#8a7458':'#9c8668';g.fillRect(cx+Math.cos(a)*rr*(R()<.5?1:1.2),Y(VV(o.axleY+Math.sin(a)*rr/PX)),1+R()*2,1+R()*2)}
 const rust=(x,y,r)=>{for(let i=0;i<6;i++){g.globalAlpha=.5+R()*.35;g.fillStyle=R()<.5?'#4a2814':'#5c3018';g.beginPath();g.ellipse(x+(R()-.5)*r,y+(R()-.5)*r*.6,r*(.18+R()*.3),r*(.12+R()*.22),R()*3,0,7);g.fill()}
  for(let i=0;i<70;i++){const a=R()*7,d=Math.pow(R(),.6)*r*1.6;g.globalAlpha=.25+R()*.45;g.fillStyle=R()<.5?'#8a4a22':'#a3602c';g.fillRect(x+Math.cos(a)*d,y+Math.sin(a)*d*.7,1+R()*1.8,1+R()*1.8)}
  const gg=g.createLinearGradient(0,y,0,y+r*3);gg.addColorStop(0,'rgba(110,60,28,.3)');gg.addColorStop(1,'rgba(110,60,28,0)');g.globalAlpha=1;g.fillStyle=gg;g.fillRect(x-r*.12,y,r*.24,r*3)};
 for(const c of o.axles)for(let i=0;i<9;i++){const a=PI*(.08+R()*.84);rust(U(c)+Math.cos(a)*o.arch*PX,Y(VV(o.axleY+Math.sin(a)*o.arch)),4+R()*6)}
 for(let i=0;i<24;i++)rust(R()*w,Y(VV(o.low+.05+R()*.09)),3+R()*5);
 for(let i=0;i<36;i++){const x=R()*w,y0=Y(VV(o.belt)),L=40+R()*90;gr=g.createLinearGradient(0,y0,0,y0+L);gr.addColorStop(0,'rgba(90,78,64,.1)');gr.addColorStop(1,'rgba(90,78,64,0)');g.fillStyle=gr;g.fillRect(x,y0,1+R()*2,L)}
 g.globalAlpha=1})};
const grimeT=makeGrime(SIZE);   // SIZE comes from the vehicle's own file, loaded before this one
const pitT=cvs(256,256,(g,w,h)=>{g.fillStyle='#fff';g.fillRect(0,0,w,h);for(let i=0;i<1800;i++){g.globalAlpha=.2+R()*.35;g.fillStyle=R()<.75?'#9a9080':'#6a4a30';g.fillRect(R()*w,R()*h,1,1)}blot(g,w,h,'#cbc5bb',40,14,.22);blot(g,w,h,'#7a5a3a',10,2,.4);g.globalAlpha=1});
const woodT=cvs(256,256,(g,w,h)=>{g.fillStyle='#8a6a42';g.fillRect(0,0,w,h);for(let i=0;i<260;i++){g.globalAlpha=.08+R()*.15;g.fillStyle=R()<.5?'#5a4428':'#a8885a';g.fillRect(0,R()*h,w,1+R()*2)}g.globalAlpha=.8;g.fillStyle='#3a2a18';for(let y=0;y<h;y+=64)g.fillRect(0,y,w,3);blot(g,w,h,'#4a3820',20,6,.4);g.globalAlpha=1});
const plateT=cvs(256,128,(g,w,h)=>{g.fillStyle='#d4ceb4';g.fillRect(0,0,w,h);g.strokeStyle='#2a3550';g.lineWidth=6;g.strokeRect(5,5,w-10,h-10);g.fillStyle='#2a3550';g.font='bold 58px Arial';g.textAlign='center';g.textBaseline='middle';g.fillText('RRZ 69',w/2,h/2+10);g.font='bold 18px Arial';g.fillText('WASTELAND',w/2,22);blot(g,w,h,'#7a4a22',40,8,.5);blot(g,w,h,'#5a5040',30,14,.2)});
const burlapT=cvs(128,128,(g,w,h)=>{g.fillStyle='#9a8460';g.fillRect(0,0,w,h);g.globalAlpha=.35;for(let i=0;i<w;i+=4){g.fillStyle='#6a5638';g.fillRect(i,0,1,h);g.fillRect(0,i,w,1)}g.globalAlpha=1;blot(g,w,h,'#5a4a30',30,8,.25)});
const dirtGlassT=cvs(256,256,(g,w,h)=>{g.fillStyle='#fff';g.fillRect(0,0,w,h);const gr=g.createLinearGradient(0,0,0,h);gr.addColorStop(0,'rgba(150,135,110,.0)');gr.addColorStop(1,'rgba(150,135,110,.55)');g.fillStyle=gr;g.fillRect(0,0,w,h);blot(g,w,h,'#a89a82',400,6,.35)});

/* ---------- materials ---------- */
const std=o=>new T.MeshStandardMaterial(o);
const M={
 paint:new T.MeshPhysicalMaterial({map:grimeT,color:0x2d6aa3,metalness:.12,roughness:.62,clearcoat:.18,clearcoatRoughness:.55}),
 chrome:std({map:pitT,color:0xb4b5b1,metalness:.9,roughness:.32}),
 chromeD:std({map:pitT,color:0xa9aaa6,metalness:.9,roughness:.34,side:T.DoubleSide}),
 alu:std({color:0x9a9e9f,metalness:.75,roughness:.48}),
 black:std({color:0x0b0c0d,metalness:.2,roughness:.55}),
 blackD:std({color:0x0e0f10,metalness:.4,roughness:.5,side:T.DoubleSide}),
 satin:std({color:0x191a1b,metalness:.35,roughness:.66}),
 liner:std({color:0x080808,roughness:.95,side:T.DoubleSide}),
 interior:std({color:0x1d1916,roughness:.92}),
 vinyl:std({color:0x2a2420,roughness:.8}),
 glass:new T.MeshPhysicalMaterial({map:dirtGlassT,color:0x3a3d38,roughness:.22,metalness:0,transparent:true,opacity:.72,side:T.DoubleSide,depthWrite:false,envMapIntensity:.7}),
 tireSt:std({color:0x161616,roughness:.86,bumpMap:treadSt,bumpScale:.025,side:T.DoubleSide}),
 tireOff:std({color:0x161616,roughness:.9,bumpMap:treadOff,bumpScale:.04,side:T.DoubleSide}),
 steel:std({color:0x7d8287,metalness:.6,roughness:.55}),
 brushed:std({map:brushT,metalness:.55,roughness:.58}),
 dsteel:std({color:0x3a3c3e,metalness:.55,roughness:.62}),
 dsteelD:std({color:0x2e3032,metalness:.5,roughness:.62,side:T.DoubleSide}),
 gun:std({color:0x26282a,metalness:.5,roughness:.6}),
 brass:std({color:0x9a7a3a,metalness:.8,roughness:.45}),
 rust:std({map:rustT,bumpMap:rustT,bumpScale:.004,metalness:.2,roughness:.92}),
 prust:std({map:prustT,bumpMap:prustT,bumpScale:.003,metalness:.45,roughness:.72}),
 weld:std({color:0x3c2d22,metalness:.5,roughness:.8}),
 olive:std({map:oliveT,bumpMap:oliveT,bumpScale:.002,metalness:.25,roughness:.78}),
 comp:std({map:compT,metalness:.1,roughness:.75}),
 tail:new T.MeshPhysicalMaterial({map:dirtGlassT,color:0x5a0d0a,emissive:0x8a120a,emissiveIntensity:.35,roughness:.35,clearcoat:.3}),
 amber:new T.MeshPhysicalMaterial({color:0x7a4a10,emissive:0x5a2800,emissiveIntensity:.3,roughness:.35,clearcoat:.3}),
 lens:std({color:0xdddddd,emissive:0xfff0d4,emissiveIntensity:1.1}),
 acc:std({color:0xd2302a,metalness:.2,roughness:.55}),
 jacket:std({color:0x2b2e31,roughness:.85}),
 jacketR:std({color:0x8e2b22,roughness:.8}),
 helmet:std({color:0x2a2c2a,roughness:.75}),
 visor:std({color:0x0a0b0b,roughness:.3,metalness:.4}),
 skin:std({color:0x8a6a55,roughness:.7}),
 grille:std({map:grilleT,metalness:.5,roughness:.5}),
 stripe:std({map:grimeT,color:0x111111,roughness:.7}),
 whiteD:std({map:grimeT,color:0xdedbd2,roughness:.7,side:T.DoubleSide}),
 stripeD:std({map:grimeT,color:0x111111,roughness:.7,side:T.DoubleSide}),
 white:std({map:grimeT,color:0xdedbd2,roughness:.7}),
 red:std({color:0x550000,emissive:0xff1a1a,emissiveIntensity:1.2}),
 blue:std({color:0x000044,emissive:0x2a5cff,emissiveIntensity:1.2}),
 gauge:std({color:0x0a0a0a,emissive:0x203040,emissiveIntensity:.6}),
 burlap:std({map:burlapT,roughness:.95}),shirt:std({color:0x5f574a,roughness:.9}),denim:std({color:0x2e3a4e,roughness:.85}),rope:std({color:0x8f7a55,roughness:.9}),
 canRed:std({map:pitT,color:0xa13a22,roughness:.7}),jerry:std({map:oliveT,color:0xa0a890,metalness:.3,roughness:.65}),wood:std({map:woodT,roughness:.85}),woodD:std({map:woodT,color:0x8a7a62,roughness:.85}),
 canvas:std({map:burlapT,color:0x8a8c6a,roughness:.95}),plate:std({map:plateT,roughness:.6,metalness:.3})};
for(const m of Object.values(M)){m.color.convertSRGBToLinear()}
const meshT=cvs(64,64,(g,s)=>{g.fillStyle='#9fa5a9';g.fillRect(0,0,s,7);g.fillRect(0,0,7,s)});meshT.repeat.set(1/.035,1/.035);
const jacketM=std({map:jacketT,alphaTest:.5,side:T.DoubleSide,color:0x2a2d30,metalness:.7,roughness:.4});jacketT.repeat.set(3,6);
/* ---------- geometry helpers ---------- */
function crease(g,deg){if(g.index)g=g.toNonIndexed();const p=g.attributes.position,n=p.count,fn=new Float32Array(n*3),a=V(0,0,0),b=V(0,0,0),c=V(0,0,0);
 for(let i=0;i<n;i+=3){a.fromBufferAttribute(p,i);b.fromBufferAttribute(p,i+1);c.fromBufferAttribute(p,i+2);b.sub(a);c.sub(a);b.cross(c).normalize();for(let j=0;j<3;j++){fn[(i+j)*3]=b.x;fn[(i+j)*3+1]=b.y;fn[(i+j)*3+2]=b.z}}
 const map=new Map();for(let i=0;i<n;i++){const k=Math.round(p.getX(i)*2e3)+','+Math.round(p.getY(i)*2e3)+','+Math.round(p.getZ(i)*2e3);let l=map.get(k);if(!l)map.set(k,l=[]);l.push(i)}
 const out=new Float32Array(n*3),ct=Math.cos(deg*PI/180);
 for(const l of map.values())for(const i of l){let x=0,y=0,z=0;for(const j of l){if(fn[i*3]*fn[j*3]+fn[i*3+1]*fn[j*3+1]+fn[i*3+2]*fn[j*3+2]>=ct){x+=fn[j*3];y+=fn[j*3+1];z+=fn[j*3+2]}}const L=Math.hypot(x,y,z)||1;out[i*3]=x/L;out[i*3+1]=y/L;out[i*3+2]=z/L}
 g.setAttribute('normal',new T.BufferAttribute(out,3));return g}
function add(m,p){m.castShadow=true;m.receiveShadow=true;(p||body).add(m);return m}
function mesh(geo,mat,p,x,y,z,rx,ry,rz){const m=add(new T.Mesh(geo,mat),p);m.position.set(x||0,y||0,z||0);m.rotation.set(rx||0,ry||0,rz||0);return m}
function shp(pts){const s=new T.Shape();pts.forEach((q,i)=>i?s.lineTo(q[0],q[1]):s.moveTo(q[0],q[1]));return s}
function rrect(w,h,r){r=Math.min(r,w/2-1e-4,h/2-1e-4);const s=new T.Shape(),x=-w/2,y=-h/2;s.moveTo(x+r,y);s.lineTo(x+w-r,y);s.quadraticCurveTo(x+w,y,x+w,y+r);s.lineTo(x+w,y+h-r);s.quadraticCurveTo(x+w,y+h,x+w-r,y+h);s.lineTo(x+r,y+h);s.quadraticCurveTo(x,y+h,x,y+h-r);s.lineTo(x,y+r);s.quadraticCurveTo(x,y,x+r,y);return s}
function exg(s,depth,bev,o){const g=new T.ExtrudeGeometry(s.curves?s:shp(s),Object.assign({depth,bevelEnabled:bev>0,bevelThickness:bev,bevelSize:bev,bevelSegments:3,curveSegments:16},o||{}));g.translate(0,0,-depth/2);return g}
function ext(s,depth,mat,z,bev,p,o){const g=crease(exg(s,depth,bev||0,o),40);g.translate(0,0,z||0);return add(new T.Mesh(g,mat),p)}
const rcache=new Map();
function rbox(w,h,d,mat,x,y,z,p,rx,ry,rz,r){const b=Math.min(d*.45,r===undefined?Math.min(w,h,d)*.3:r,.03),key=[w,h,d,b].join();let g=rcache.get(key);
 if(!g){g=crease(exg(rrect(w-2*b,h-2*b,b*.6),Math.max(1e-4,d-2*b),b,{bevelSegments:2,curveSegments:3}),45);rcache.set(key,g)}return mesh(g,mat,p,x,y,z,rx,ry,rz)}
function rod(a,b,r,mat,p,seg){const d=b.clone().sub(a),L=d.length();const m=add(new T.Mesh(new T.CylinderGeometry(r,r,L,seg||12),mat),p);m.position.copy(a).add(b).multiplyScalar(.5);m.quaternion.setFromUnitVectors(V(0,1,0),d.normalize());return m}
function bar(a,b,w,t,mat,p,nrm){const d=b.clone().sub(a),L=d.length();const m=rbox(w,L,t,mat,0,0,0,p,0,0,0,Math.min(w,t)*.4);m.position.copy(a).add(b).multiplyScalar(.5);
 const yv=d.normalize(),zv=nrm.clone().sub(yv.clone().multiplyScalar(nrm.dot(yv))).normalize(),xv=new T.Vector3().crossVectors(yv,zv);m.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(xv,yv,zv));return m}
function tube(pts,r,mat,p,closed,seg){const c=new T.CatmullRomCurve3(pts,closed,'catmullrom',.2);return add(new T.Mesh(new T.TubeGeometry(c,seg||Math.max(16,pts.length*14),r,10,closed),mat),p)}
function cyl(r1,r2,h,mat,x,y,z,p,axis,seg,open){const g=new T.CylinderGeometry(r1,r2,h,seg||20,1,!!open);if(axis==='x')g.rotateZ(PI/2);if(axis==='z')g.rotateX(PI/2);return mesh(g,mat,p,x,y,z)}
function lathe(pts,mat,p,seg){const g=new T.LatheGeometry(pts.map(q=>new T.Vector2(Math.max(q[0],1e-3),q[1])),seg||40);g.rotateX(PI/2);return add(new T.Mesh(g,mat),p)}
function inst(list,geo,mat,p){if(!list.length)return;const im=new T.InstancedMesh(geo,mat,list.length),o=new T.Object3D();list.forEach((q,i)=>{o.position.set(q[0],q[1],q[2]);o.rotation.set(q[3]||0,q[4]||0,q[5]||0);o.updateMatrix();im.setMatrixAt(i,o.matrix)});im.castShadow=true;(p||body).add(im);return im}
const BEAD=new T.SphereGeometry(.006,6,4),RIV=new T.SphereGeometry(.0095,8,5),BOLT=new T.CylinderGeometry(.011,.011,.012,6).rotateX(PI/2);
function weld(a,b,out,z){const n=Math.ceil(a.distanceTo(b)/.007);for(let i=0;i<=n;i++){const q=a.clone().lerp(b,i/n);out.push([q.x+(R()-.5)*.003,q.y+(R()-.5)*.003,q.z])}}
function grp(){const g=new T.Group();body.add(g);return g}
const sides=f=>[1,-1].forEach(f);
function capsule(a,b,r,mat,p){const d=b.clone().sub(a),L=d.length(),pts=[];for(let i=0;i<=6;i++){const t=-PI/2+i/12*PI;pts.push(new T.Vector2(Math.cos(t)*r+1e-3,Math.sin(t)*r-L/2))}for(let i=6;i<=12;i++){const t=-PI/2+i/12*PI;pts.push(new T.Vector2(Math.cos(t)*r+1e-3,Math.sin(t)*r+L/2))}
 const m=add(new T.Mesh(new T.LatheGeometry(pts,14),mat),p);m.position.copy(a).add(b).multiplyScalar(.5);m.quaternion.setFromUnitVectors(V(0,1,0),d.normalize());return m}

const cl=m=>{m.color.convertSRGBToLinear();return m};
Object.assign(M,{paintD:M.paint.clone(),paint2:M.paint.clone(),gap:cl(std({color:0x060606,roughness:.95,side:T.DoubleSide})),primer:cl(std({map:pitT,color:0x57554d,roughness:.90,metalness:.08,side:T.DoubleSide})),lensD:cl(new T.MeshPhysicalMaterial({map:dirtGlassT,color:0xd9d6c8,roughness:.2,emissive:0x221e14,clearcoat:.4}))});M.paintD.side=T.DoubleSide;
const pieces={};
// a moving part: a pivot node at the real hinge or track, with its meshes in a child offset back to car space
function piece(name,pivot,parent){const g=new T.Group();g.name=name;g.position.copy(pivot);g.userData.base=pivot.clone();(parent||body).add(g);const inner=new T.Group();inner.name=name+'_Mesh';inner.position.copy(pivot).multiplyScalar(-1);g.add(inner);pieces[name]=g;return inner}
function ribbon(pairs,mat,p){const pos=[];for(let i=0;i<pairs.length-1;i++){const [a,b]=pairs[i],[c,d]=pairs[i+1];pos.push(a.x,a.y,a.z,c.x,c.y,c.z,b.x,b.y,b.z,b.x,b.y,b.z,c.x,c.y,c.z,d.x,d.y,d.z)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.computeVertexNormals();const m=new T.Mesh(g,mat);m.receiveShadow=true;(p||body).add(m);return m}
// every mesh under a group into one mesh per paint, so a part costs a handful of draws instead of fifty. bend(z) pushes each point back along the car (long pieces are cut up first, so they really curve); slope is how steeply bend changes there
function bake(g,home,bend,slope){g.updateMatrixWorld(true);home.updateMatrixWorld(true);const inv=new T.Matrix4().copy(home.matrixWorld).invert(),bins=new Map(),p=V(0,0,0),n=V(0,0,0),A=new T.Matrix4(),B=new T.Matrix4(),N3=new T.Matrix3();
 const put=(geo,m,mx)=>{const k=m.material.uuid+m.renderOrder+(m.castShadow?1:0);let b=bins.get(k);if(!b)bins.set(k,b={m,T:[]});N3.getNormalMatrix(mx);const a=geo.attributes,ix=geo.index,c=ix?ix.count:a.position.count;let t=[];
  for(let i=0;i<c;i++){const j=ix?ix.getX(i):i;p.fromBufferAttribute(a.position,j).applyMatrix4(mx);n.fromBufferAttribute(a.normal,j).applyMatrix3(N3).normalize();t.push([p.x,p.y,p.z,n.x,n.y,n.z,a.uv?a.uv.getX(j):0,a.uv?a.uv.getY(j):0]);if(t.length===3){b.T.push(t);t=[]}}};
 g.traverse(m=>{if(!m.isMesh)return;A.multiplyMatrices(inv,m.matrixWorld);if(m.isInstancedMesh)for(let i=0;i<m.count;i++){m.getMatrixAt(i,B);put(m.geometry,m,new T.Matrix4().multiplyMatrices(A,B))}else put(m.geometry,m,A)});
 const out=new T.Group();out.name=g.name;home.add(out);if(g.parent)g.parent.remove(g);
 for(const {m,T:tri} of bins.values()){let list=tri;if(bend){list=[];const cut=t=>{let k=-1,far=.09;for(let i=0;i<3;i++){const d=Math.abs(t[i][2]-t[(i+1)%3][2]);if(d>far){far=d;k=i}}if(k<0){list.push(t);return}const a=t[k],b=t[(k+1)%3],c=t[(k+2)%3],h=a.map((v,i)=>(v+b[i])/2);cut([a,h,c]);cut([h,b,c])};tri.forEach(cut)}
  const P0=new Float32Array(list.length*9),N0=new Float32Array(list.length*9),U=new Float32Array(list.length*6);list.forEach((t,i)=>t.forEach((q,j)=>{let [x,y,z,a,b,c]=q;if(bend){x+=bend(z);c-=slope(z)*a;const l=Math.hypot(a,b,c)||1;a/=l;b/=l;c/=l}P0.set([x,y,z],i*9+j*3);N0.set([a,b,c],i*9+j*3);U.set([q[6],q[7]],i*6+j*2)}));
  const h=new T.BufferGeometry();h.setAttribute('position',new T.BufferAttribute(P0,3));h.setAttribute('normal',new T.BufferAttribute(N0,3));h.setAttribute('uv',new T.BufferAttribute(U,2));const o=new T.Mesh(h,m.material);o.castShadow=m.castShadow;o.receiveShadow=true;o.renderOrder=m.renderOrder;o.name=g.name+'_'+(out.children.length+1);out.add(o)}
 return out}
const lineP=(a,b,n)=>Array.from({length:n+1},(_,i)=>[lerp(a[0],b[0],i/n),lerp(a[1],b[1],i/n)]);
function along(path,w,fn){const out=[];for(let i=0;i<path.length;i++){const j=Math.min(i+1,path.length-1),k=Math.max(i-1,0),da=path[j][0]-path[k][0],db=path[j][1]-path[k][1],L=Math.hypot(da,db)||1,na=-db/L*w/2,nb=da/L*w/2;
 out.push([fn(path[i][0]+na,path[i][1]+nb),fn(path[i][0]-na,path[i][1]-nb)])}return out}
// quad writer that turns each face to point along 'dir', so thin panels light correctly from both sides
const _e1=V(0,0,0),_e2=V(0,0,0);
const oq=pos=>(a,b,c,d,dir)=>{_e1.subVectors(b,a);_e2.subVectors(c,a);if(_e1.cross(_e2).dot(dir)<0){const t=b;b=c;c=t}pos.push(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,b.x,b.y,b.z,d.x,d.y,d.z,c.x,c.y,c.z)};
/* ---------- crew: seated bodies, two-bone arms, hands ---------- */
let CREWD=null,CREWM=null;
const _bi=new T.Matrix4();
Object.assign(M,{leather:cl(new T.MeshPhysicalMaterial({color:0x18191b,roughness:.48,clearcoat:.2,clearcoatRoughness:.6})),tee:cl(std({color:0xe2ddd2,roughness:.85})),boot:cl(std({color:0x1d1712,roughness:.6})),
 turtle:cl(std({color:0xa65a2c,roughness:.85})),suede:cl(std({color:0x6b4b31,roughness:.95})),slacks:cl(std({color:0x4b3b2d,roughness:.85})),
 skinL:cl(std({color:0xc89e7c,roughness:.62})),skinD:cl(std({color:0x5c3b29,roughness:.55})),skinM:cl(std({color:0x9a6e50,roughness:.6})),
 hairG:cl(std({color:0x22170f,roughness:.32})),hairA:cl(std({color:0x15100b,roughness:.95})),eye:cl(std({color:0x0e0e0e,roughness:.25})),
 beanie:cl(std({color:0x3a4030,roughness:.95})),coat:cl(std({color:0x4e4a3a,roughness:.9}))});
// a seated person: legs and upper body are fixed, arms are posed each frame by reaching for their targets
// The leads (o.name found in data/crew_seated.json) get their baked pieces on the same nodes: body and legs in P, torso in I, head in H, three pieces per arm.
function setCrew(J){CREWD=J;CREWM=J&&CREWD.materials.map(m=>{const o={name:'crew_'+(m.name||'plain'),color:new T.Color().fromArray(m.color),roughness:m.rough,metalness:m.metal,side:m.side,vertexColors:m.vc};
 if(m.tex>=0&&CREWD.images[m.tex]){const d=CREWD.textures[m.tex],t=new T.Texture(CREWD.images[m.tex]);t.wrapS=t.wrapT=T.RepeatWrapping;t.repeat.set(d.rep[0],d.rep[1]);t.anisotropy=8;if(d.srgb)t.encoding=T.sRGBEncoding;t.needsUpdate=true;o.map=t}
 if(m.glow){o.emissive=o.color;o.emissiveIntensity=.8}return new T.MeshStandardMaterial(o)})}
function crewMesh(d,p){const b=CREWD.buf,o=CREWD.base,nv=d.nv,q=new Uint16Array(b.slice(o+d.pos,o+d.pos+nv*6)),n8=new Int8Array(b,o+d.nor,nv*3),u=new Uint16Array(b.slice(o+d.uv,o+d.uv+nv*4)),Pa=new Float32Array(nv*3),Na=new Float32Array(nv*3),Ua=new Float32Array(nv*2);
 for(let i=0;i<nv;i++){for(let k=0;k<3;k++){Pa[i*3+k]=d.pmin[k]+q[i*3+k]/65535*d.pext[k];Na[i*3+k]=n8[i*3+k]/127}Ua[i*2]=d.uvmin[0]+u[i*2]/65535*d.uvext[0];Ua[i*2+1]=d.uvmin[1]+u[i*2+1]/65535*d.uvext[1]}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(Pa,3));g.setAttribute('normal',new T.BufferAttribute(Na,3));g.setAttribute('uv',new T.BufferAttribute(Ua,2));
 if(d.col!=null){const c8=new Uint8Array(b,o+d.col,nv*3),C=new Float32Array(nv*3);for(let i=0;i<nv*3;i++)C[i]=c8[i]/127.5;g.setAttribute('color',new T.BufferAttribute(C,3))}
 g.setIndex(new T.BufferAttribute(new Uint16Array(b.slice(o+d.idx,o+d.idx+d.ni*2)),1));d.groups.forEach(q=>g.addGroup(q[0],q[1],q[2]));
 const m=add(new T.Mesh(g,CREWM),p);if(d.L)m.userData.L=d.L;return m}
// a hand is a node (laid along the hand like the capsule it replaces) holding four meshes, of which one shows: the hand closed in a grip or open, each bare or gloved
function crewHand(bk,t,A,nm){const g=new T.Group(),u=g.userData;A.add(g);u.L=bk[t+'_Hand'].L;
 const one=(k,pc,n)=>{if(!bk[pc])return;const m=u[k]=crewMesh(bk[pc],g);m.name=nm+'_'+t+'_Hand_'+n;m.visible=k==='bare'};
 one('bare',t+'_Hand','Bare');one('open',t+'_Open','Bare_Open');one('glove',t+'_Glove','Gloved');one('gloveOpen',t+'_GloveOpen','Gloved_Open');if(nm==='Crew_Driver')[u.glove,u.gloveOpen].forEach(m=>m&&tightenStrap(m.geometry));return g}
function tightenStrap(g){const P=g.attributes.position,I=g.index.array,key={},id=[],par=[],f=x=>{while(par[x]!==x)x=par[x]=par[par[x]];return x};
 for(let i=0;i<P.count;i++){const k=[P.getX(i),P.getY(i),P.getZ(i)].map(v=>v.toFixed(5)).join();if(key[k]==null){key[k]=par.length;par.push(par.length)}id.push(key[k])}
 for(let i=0;i<I.length;i+=3){const a=f(id[I[i]]);par[f(id[I[i+1]])]=a;par[f(id[I[i+2]])]=f(a)}
 const C={};id.forEach((v,i)=>{const r=f(v);(C[r]=C[r]||[]).push(i)});const L=Object.values(C).sort((a,b)=>a.length-b.length)[0],mid=k=>{const v=L.map(i=>P.array[i*3+k]);return(Math.min(...v)+Math.max(...v))/2},cx=mid(0),cz=mid(2);
 for(const i of L){P.array[i*3]=cx+(P.array[i*3]-cx)*.5;P.array[i*3+2]=cz+(P.array[i*3+2]-cz)*.7}}
// which of a hand's meshes shows: the grip only while the hand is on something it holds (a.on), gloved when the driving gloves are fitted
function handShape(a){const u=a.hand.userData;if(!u.bare)return;const gl=!!(u.glove&&false),on=!!a.on||!u.open;
 u.bare.visible=!gl&&on;if(u.open)u.open.visible=!gl&&!on;if(u.glove)u.glove.visible=gl&&(on||!u.gloveOpen);if(u.gloveOpen)u.gloveOpen.visible=gl&&!on}
function person(parent,x,z,o){const P=new T.Group();P.name=o.name;P.position.set(x,0,z);parent.add(P);const bk=CREWD&&CREWD.people[o.name];
 if(bk)crewMesh(bk.P,P);else{rbox(.27,.13,.36,o.pants,-.1,.835,0,P,0,0,0,.05);
 sides(s=>{capsule(V(-.07,.83,s*.095),V(.29,.85,s*.11),.066,o.pants,P);capsule(V(.29,.85,s*.11),V(.35,.72,s*.12),.052,o.pants,P);rbox(.15,.06,.09,M.boot,.4,.7,s*.12,P,0,0,0,.025)})}
 const U=new T.Group();U.position.set(-.1,.84,0);P.add(U);const I=new T.Group();I.position.set(.1,-.84,0);U.add(I);
 if(bk)crewMesh(bk.U,I);else{capsule(V(-.12,.9,0),V(-.085,1.03,0),.13,o.top,I).scale.set(.84,1,1.24);
 if(o.chest){const t=mesh(new T.SphereGeometry(.06,16,12),o.chest,I,-.014,.985,0);t.scale.set(.42,1.4,.8);t.rotation.z=-.12}
 if(o.collar)cyl(.052,.055,.05,o.collar,-.065,1.1,0,I,null,16);
 sides(s=>mesh(new T.SphereGeometry(.058,14,10),o.top,I,-.075,1.055,s*.17));
 cyl(.04,.043,.08,o.skin,-.065,1.105,0,I,null,14)}
 const H=new T.Group();H.position.set(-.05,o.hy||1.18,0);H.rotation.z=o.tilt||0;I.add(H);
 let shades=null;if(bk){crewMesh(bk.H,H);if(bk.Shades){shades=crewMesh(bk.Shades,H);shades.name=o.name+'_Sunglasses';shades.visible=false}}else{if(o.hair!=='sack'){mesh(new T.SphereGeometry(.088,24,18),o.skin,H).scale.set(.95,1.1,.88);mesh(new T.ConeGeometry(.016,.04,10).rotateZ(-PI/2),o.skin,H,.093,-.012,0);
  sides(s=>{mesh(new T.SphereGeometry(.02,10,8),o.skin,H,-.005,-.005,s*.078).scale.set(.6,1.2,.5);mesh(new T.SphereGeometry(.0085,8,6),M.eye,H,.075,.018,s*.03);rbox(.012,.008,.036,o.hairM||M.hairG,.081,.038,s*.032,H,0,0,-.15,.003)})}
 if(o.hair==='greaser'){{const c=mesh(new T.SphereGeometry(.097,24,16,0,PI*2,0,PI*.56),o.hairM,H,-.018,.006,0);c.scale.set(1.08,1.12,1.04);c.rotation.z=.62}
  mesh(new T.SphereGeometry(.058,18,12),o.hairM,H,.038,.088,0).scale.set(1.25,.55,1.35);capsule(V(-.07,.03,0),V(-.08,-.09,0),.064,o.hairM,H).scale.set(1,1,1.25);
  sides(s=>rbox(.03,.05,.012,o.hairM,.022,-.02,s*.081,H,0,0,0,.004))}
 if(o.hair==='afro'){mesh(new T.SphereGeometry(.118,24,18),o.hairM,H,-.046,.03,0).scale.set(1,.95,1.08);sides(s=>rbox(.025,.05,.012,o.hairM,.02,-.025,s*.082,H,0,0,0,.004));rbox(.012,.012,.05,o.hairM,.085,-.035,0,H,0,0,0,.004)}
 if(o.hair==='sack'){mesh(new T.SphereGeometry(.105,18,14),M.burlap,H,0,.005,0).scale.set(1,1.12,1);mesh(new T.TorusGeometry(.055,.012,6,16),M.rope,H,-.01,-.085,0,PI/2,0,0)}
 if(o.hair==='beanie'){mesh(new T.SphereGeometry(.097,20,14,0,PI*2,0,PI*.52),M.beanie,H,-.006,.02,0).scale.set(1.05,1.08,1.02);cyl(.098,.1,.03,M.beanie,-.006,.025,0,H,null,20)}}
 const A=new T.Group();A.name=o.name+'_Arms';body.add(A);
 const mk=(L,r,m)=>{const c=capsule(V(0,-L/2,0),V(0,L/2,0),r,m,A);c.userData.L=L;return c};
 const arms=[-1,1].map(s=>{const t=bk&&'Arm'+(s<0?'L':'R');return {s,sh:V(-.075,1.05,s*.17),up:bk?crewMesh(bk[t+'_Up'],A):mk(.3,.047,o.top),lo:bk?crewMesh(bk[t+'_Lo'],A):mk(.28,.04,o.sleeve||o.top),hand:bk?crewHand(bk,t,A,o.name):mk(.06,.032,o.skin),pn:V(1,0,0),on:true,tgt:V(0,0,0),pole:V(0,-1,0),wrist:V(0,0,0),el:V(0,0,0),tip:V(0,0,0),hd:V(1,0,0),hdw:V(1,0,0)}});
 return {P,U,I,H,A,arms,shades}}
const _w=V(0,0,0),_sh=V(0,0,0),_rd=V(0,0,0),_rp=V(0,0,0),_UP=V(0,1,0);
function seg(m,a,b){m.position.copy(a).add(b).multiplyScalar(.5);_w.subVectors(b,a);const L=_w.length()||1e-3;m.quaternion.setFromUnitVectors(_UP,_w.multiplyScalar(1/L));m.scale.set(1,L/m.userData.L,1)}
// two-bone reach: shoulder to wrist target, elbow bent toward the pole, hand pointing along a.hd. No allocations.
function reach(p,a){_sh.copy(a.sh).applyMatrix4(p.I.matrixWorld).applyMatrix4(_bi);const l1=.3,l2=.28;_rd.subVectors(a.tgt,_sh);a.short=Math.max(0,_rd.length()-(l1+l2-.003));const L=clamp(_rd.length(),.06,l1+l2-.003);_rd.normalize();
 const x=(l1*l1-l2*l2+L*L)/(2*L),h=Math.sqrt(Math.max(0,l1*l1-x*x));_rp.copy(a.pole).addScaledVector(_rd,-a.pole.dot(_rd));if(_rp.lengthSq()<1e-6)_rp.set(.01,-1,.01).addScaledVector(_rd,_rd.y);_rp.normalize();
 a.el.copy(_sh).addScaledVector(_rd,x).addScaledVector(_rp,h);a.wrist.copy(_sh).addScaledVector(_rd,L);seg(a.up,_sh,a.el);seg(a.lo,a.el,a.wrist);
 if(a.hd.lengthSq()>1e-4)a.hdw.copy(a.hd).normalize();else a.hdw.subVectors(a.wrist,a.el).normalize();a.tip.copy(a.wrist).addScaledVector(a.hdw,.075);
 // the hand: its length along hdw, its palm facing pn (the side of the hand that closes on what it holds)
 _hx.copy(a.pn).addScaledVector(a.hdw,-a.pn.dot(a.hdw));if(_hx.lengthSq()<1e-6)palmDef(a.hdw,_hx);_hx.normalize();_hz.crossVectors(_hx,a.hdw);
 a.hand.position.copy(a.wrist).add(a.tip).multiplyScalar(.5);a.hand.quaternion.setFromRotationMatrix(_hm.makeBasis(_hx,a.hdw,_hz));a.hand.scale.set(1,.075/a.hand.userData.L,1);if(a.short>.06)a.on=false;handShape(a)}   // a hand that falls well short of what it reaches for stays open
const _hx=V(1,0,0),_hz=V(0,0,1),_hm=new T.Matrix4(),_hq=new T.Quaternion(),_hd=V(0,1,0);
// with nothing said about the palm, a hand turns the shortest way from pointing straight up (what the simple capsule hands always did)
function palmDef(dir,out){_hd.copy(dir);if(_hd.lengthSq()<1e-8)return out.set(1,0,0);return out.set(1,0,0).applyQuaternion(_hq.setFromUnitVectors(_UP,_hd.normalize()))}
const pistolFlashes=[];
function pistol(p){const g=new T.Group();p.add(g);
 rbox(.17,.034,.028,M.gun,.03,.028,0,g,0,0,0,.006);rbox(.15,.022,.026,M.satin,.025,.003,0,g,0,0,0,.005);rbox(.045,.1,.03,M.satin,-.035,-.04,0,g,0,0,.28,.008);
 const f=new T.Mesh(new T.ConeGeometry(.035,.12,8).rotateZ(-PI/2),new T.MeshBasicMaterial({color:0xffd27a,transparent:true,opacity:.9,blending:T.AdditiveBlending,depthWrite:false,fog:false}));f.position.set(.18,.028,0);f.visible=false;g.add(f);pistolFlashes.push(f);return g}
function crewLoad(done){let fin=false;const end=d=>{if(!fin){fin=true;done(d)}};setTimeout(()=>end(null),12000);
 const x=new XMLHttpRequest();x.open('GET','data/crew_seated.json');x.onerror=()=>end(null);
 x.onload=()=>{try{const J=JSON.parse(x.responseText);if(!J||J.kind!=='ccz-seated-crew')return end(null);
   const s=atob(J.blob),u=new Uint8Array(s.length);for(let i=0;i<s.length;i++)u[i]=s.charCodeAt(i);J.buf=u.buffer;J.base=0;J.blob=null;
   Promise.all(J.textures.map(t=>new Promise(res=>{const im=new Image();im.onload=()=>res(im);im.onerror=()=>res(null);im.src=t.uri}))).then(ims=>{J.images=ims;end(J)})}catch(e){end(null)}};
 x.send()}

/* ---------- the four machine guns: they hang on whatever yaw and pitch pivots the vehicle gives them ---------- */
const yaw=new T.Group(),pitch=new T.Group();yaw.name='Gun_Yaw';pitch.name='Gun_Pitch';yaw.add(pitch);
// FOUR MACHINE GUNS, one a tier, on the same carriage, pivots, grips, charging handle and cover hinge. Gun_T1..T4 hang on Gun_Pitch, their covers Gun_T1_Cover.. on Gun_FeedCover.
// Tops stay under y .09 so nothing stands between the gunner's eye and what he aims at. MGTIP = each muzzle ahead of the pivot; the game has the same numbers (CarRig.MG_TIP).
sides(s=>capsule(V(-.24,-.045,s*.042),V(-.29,.055,s*.042),.014,M.black,pitch));rod(V(-.23,0,-.045),V(-.23,0,.045),.009,M.dsteel,pitch);
rbox(.06,.035,.11,M.dsteel,-.02,-.07,0,pitch,0,0,0,.01);
const feedCover=new T.Group();feedCover.name='Gun_FeedCover';feedCover.position.set(.13,.058,0);pitch.add(feedCover);
const MGN=['T1 · Salvaged .30','T2 · Rebuilt .30','T3 · Heavy-barrel .50','T4 · Twin-feed .50'],MGTIP=[.8,.88,1.06,.96],MGHOT=[[.54,.85],[.54,1],[.64,1.25],[.6,1.15]],MGD=['Dug out of a scrapyard: pitted receiver with a patch welded on, a barrel sleeved in water pipe and hose clamps, rounds in a wooden crate.','The same caliber put right: clean receiver, a full perforated barrel jacket, flash hider, carry handle and a proper olive ammo can.','Much bigger: a long bare barrel with cooling fins, recoil tubes under it, a two-chamber muzzle brake and a large steel ammo box.','The best one: a square vented shroud, a ported brake and a feed from both sides, with an ammo box on each.'];
const MG=[],beltFeed=[];Object.assign(M,{mgTan:cl(std({color:0xa88a5c,metalness:.25,roughness:.7})),mgBand:cl(std({color:0xc8921e,metalness:.25,roughness:.7})),mgDark:cl(std({color:0x17181a,metalness:.25,roughness:.7})),mgRed:cl(std({color:0xb82a22,metalness:.25,roughness:.7}))});
{const pat=(P,n)=>{const g=new T.Group();g.name=n;P.add(g);return g},X=(g,a,b,r0,r1,m,y,z,seg)=>cyl(r0,r1,b-a,m,(a+b)/2,y||0,z||0,g,'x',seg||12),bolt=(g,l)=>inst(l,BOLT,M.steel,g),box=(w,h,d,m,x,y,z,g)=>mesh(new T.BoxGeometry(w,h,d),m,g,x,y,z);
 // the belt from a box on side s into the feed: n rounds in an arc from [z0,y0] to [z1,y1]
 const belt=(g,i,x,s,z0,y0,z1,y1,n,r,L,up)=>{const l=[];for(let k=0;k<n;k++){const t=k/(n-1);l.push([x,lerp(y0,y1,t)+Math.sin(t*PI)*up,s*lerp(z0,z1,t),0,0,PI/2])}(beltFeed[i]=beltFeed[i]||[]).push(inst(l,new T.CylinderGeometry(r*.55,r,L,7),M.brass,g))};
 let g,c;
 // T1: salvaged
 g=pat(pitch,'Gun_T1');c=pat(feedCover,'Gun_T1_Cover');MG.push([g,c]);
 ext([[-.21,-.045],[.17,-.045],[.21,-.02],[.21,.04],[-.16,.045],[-.21,.028]],.066,M.prust,0,.005,g);
 rbox(.13,.06,.006,M.prust,.07,-.002,.04,g,0,0,.09);bolt(g,[[.02,.018,.044,PI/2],[.12,.026,.044,PI/2],[.022,-.026,.044,PI/2],[.122,-.018,.044,PI/2]]);
 X(g,.19,.8,.0125,.0125,M.steel);X(g,.2,.37,.026,.026,M.prust,0,0,12);X(g,.39,.6,.0235,.0235,M.prust,0,0,12);
 for(const x of [.215,.355,.405,.585]){X(g,x,x+.014,.029,.029,M.steel,0,0,10);rbox(.012,.018,.012,M.steel,x+.007,.034,0,g,0,0,0,.002)}
 X(g,.77,.8,.017,.017,M.gun,0,0,10);rod(V(.76,.01,0),V(.76,.05,0),.004,M.gun,g,6);
 for(const z of [.062,.158])rbox(.17,.096,.012,M.wood,.12,.014,z,g,0,0,0,.002);for(const x of [.041,.199])rbox(.012,.096,.09,M.wood,x,.014,.11,g,0,0,0,.002);rbox(.16,.012,.09,M.wood,.12,-.028,.11,g,0,0,0,.002);
 for(const x of [.07,.17])box(.02,.1,.112,M.steel,x,.013,.11,g);
 belt(g,0,.12,1,.115,.048,.03,.03,8,.0065,.055,.024);
 rbox(.27,.008,.06,M.prust,-.14,.002,0,c,0,0,.015,.002);box(.022,.012,.07,M.prust,-.2,.007,0,c);box(.022,.012,.07,M.prust,-.07,.009,0,c);rod(V(-.265,.012,-.02),V(-.265,.012,.02),.005,M.prust,c,6);
 // T2: rebuilt
 g=pat(pitch,'Gun_T2');c=pat(feedCover,'Gun_T2_Cover');MG.push([g,c]);
 ext([[-.22,-.05],[.19,-.05],[.22,-.025],[.22,.045],[-.17,.05],[-.22,.03]],.085,M.gun,0,.006,g);
 X(g,.19,.85,.016,.016,M.gun,0,0,14);mesh(new T.CylinderGeometry(.034,.034,.46,20,1,true).rotateZ(PI/2),jacketM,g,.43,0,0);
 X(g,.18,.205,.038,.038,M.gun,0,0,18);X(g,.65,.675,.038,.038,M.gun,0,0,18);X(g,.8,.88,.018,.03,M.gun,0,0,14);rbox(.012,.03,.006,M.gun,.662,.048,0,g,0,0,0,.002);
 rod(V(.27,.045,.034),V(.27,.02,.075),.006,M.gun,g,6);rod(V(.4,.045,.034),V(.4,.02,.075),.006,M.gun,g,6);rod(V(.25,.02,.075),V(.42,.02,.075),.011,M.gun,g,8);
 rbox(.18,.09,.1,M.olive,.127,.012,.107,g,0,0,0,.008);rbox(.19,.014,.11,M.olive,.127,.06,.107,g,0,0,0,.004);rbox(.05,.03,.01,M.steel,.127,.045,.162,g,0,0,0,.003);rbox(.008,.04,.05,M.steel,.22,.02,.107,g,0,0,0,.002);
 belt(g,1,.1,1,.09,.062,.04,.03,8,.0065,.055,.02);
 rbox(.3,.02,.07,M.gun,-.15,0,0,c,0,0,0,.008);rbox(.03,.04,.01,M.gun,-.28,.022,0,c,0,0,0,.004);rbox(.12,.006,.05,M.steel,-.12,.011,0,c,0,0,0,.002);
 // T3: heavy barrel
 g=pat(pitch,'Gun_T3');c=pat(feedCover,'Gun_T3_Cover');MG.push([g,c]);
 ext([[-.22,-.045],[.23,-.045],[.27,-.025],[.27,.05],[-.17,.055],[-.22,.034]],.112,M.gun,0,.006,g);rbox(.2,.05,.012,M.gun,.12,-.005,-.06,g,0,0,0,.004);
 X(g,.25,.34,.046,.04,M.gun,0,0,12);X(g,.32,.68,.026,.024,M.steel,0,0,10);X(g,.66,.97,.0205,.0185,M.steel,0,0,12);
 for(let i=0;i<7;i++)X(g,.365+i*.046,.379+i*.046,.039-.0008*i,.039-.0008*i,M.steel,0,0,10);
 for(const z of [-.034,.034]){X(g,.25,.56,.012,.012,M.gun,-.047,z,8);X(g,.55,.575,.016,.016,M.steel,-.047,z,8)}rbox(.03,.05,.1,M.gun,.5,-.036,0,g,0,0,0,.006);
 for(const x of [.97,1.024])box(.036,.056,.088,M.gun,x+.018,0,0,g);box(.09,.03,.05,M.gun,1.005,0,0,g);
 rbox(.24,.115,.16,M.mgDark,.155,.024,.148,g,0,0,0,.01);box(.248,.016,.168,M.gun,.155,.083,.148,g);box(.246,.03,.166,M.mgBand,.155,.0,.148,g);for(const x of [.075,.235])box(.018,.1,.012,M.gun,x,.024,.232,g);
 belt(g,2,.085,1,.125,.092,.052,.036,7,.0095,.088,.012);
 rbox(.33,.022,.094,M.gun,-.165,.002,0,c,0,0,0,.008);for(const x of [-.08,-.15,-.22])box(.014,.01,.096,M.steel,x,.014,0,c);rbox(.03,.03,.012,M.gun,-.3,.02,0,c,0,0,0,.004);
 X(g,-.262,-.215,.026,.03,M.steel,-.006,0,14);
 // T4: twin feed
 g=pat(pitch,'Gun_T4');c=pat(feedCover,'Gun_T4_Cover');MG.push([g,c]);
 ext([[-.22,-.05],[.2,-.05],[.23,-.035],[.23,.046],[-.18,.05],[-.22,.03]],.092,M.gun,0,.006,g);
 rbox(.46,.08,.08,M.mgTan,.44,0,0,g,0,0,0,.012);for(let i=0;i<5;i++){const x=.285+i*.078;box(.046,.03,.084,M.mgDark,x,.004,0,g);box(.046,.084,.03,M.mgDark,x,0,0,g)}
 rbox(.022,.088,.088,M.gun,.222,0,0,g,0,0,0,.006);box(.018,.086,.086,M.mgRed,.664,0,0,g);
 X(g,.66,.9,.0195,.0195,M.gun,0,0,12);X(g,.84,.96,.032,.032,M.gun,0,0,16);for(const x of [.858,.89,.922])box(.014,.018,.068,M.mgDark,x,.006,0,g);X(g,.945,.952,.0335,.0335,M.mgRed,0,0,14);
 sides(s=>{const w=s>0?.13:.075,z=s*(.063+w/2),h=.1,y=.028,x=.125,L=.18;rbox(L,h,w,M.mgTan,x,y,z,g,0,0,0,.012);box(L+.006,.014,w+.006,M.mgDark,x,y+h/2-.012,z,g);rbox(.03,.03,.008,M.mgRed,x,y+h/2-.03,z+s*(w/2+.003),g,0,0,0,.002);
  belt(g,3,.095,s,Math.abs(z)-.01,y+h/2+.002,.045,.036,5,.0095,.086,.012)});
 rbox(.33,.018,.076,M.mgTan,-.165,.0,0,c,0,0,0,.006);box(.3,.012,.026,M.mgDark,-.16,.013,0,c);for(const x of [-.06,-.11,-.16,-.21,-.26])box(.02,.006,.032,M.mgDark,x,.019,0,c);
}
function mgShow(){const t=state.mg|0;MG.forEach((l,i)=>l.forEach(o=>o.visible=i===t));flash.position.x=plight.position.x=MGTIP[t]+.12;const f=pitch.getObjectByName('FX_BarrelGlow');if(f){f.position.x=MGHOT[t][0];f.scale.set(MGTIP[t]/.88,MGHOT[t][1],MGHOT[t][1])}}
const flash=new T.Mesh(new T.ConeGeometry(.07,.26,8).rotateZ(-PI/2),new T.MeshBasicMaterial({color:0xffd27a,transparent:true,opacity:.9,blending:T.AdditiveBlending,depthWrite:false,fog:false}));
flash.position.x=MGTIP[0]+.12;flash.visible=false;pitch.add(flash);
const plight=new T.PointLight(0xffb060,0,5);plight.position.x=1.0;pitch.add(plight);
/* ---------- wheels ---------- */
const RIMS=['Steelies','Five-spoke mags','Beadlocks'];
function wheel(r,w,sty,off){const g=new T.Group(),rr=r*.6,hw=w/2,fz=hw*.72;
 lathe([[rr+.004,-hw*.86],[r-.07,-hw*.97],[r-.03,-hw],[r-.008,-hw*.9],[r,-hw*.68],[r,hw*.68],[r-.008,hw*.9],[r-.03,hw],[r-.07,hw*.97],[rr+.004,hw*.86]],off?M.tireOff:M.tireSt,g,64);
 const bm=sty===1?M.chromeD:sty===0?M.dsteelD:M.blackD;
 const bg=new T.CylinderGeometry(rr,rr,w*.86,32,1,true);bg.rotateX(PI/2);add(new T.Mesh(bg,M.dsteelD),g);
 if(sty===0){lathe([[rr*1.0,fz-.02],[rr*1.03,fz+.006],[rr*.95,fz+.01],[rr*.88,fz-.012],[rr*.62,fz-.034],[rr*.42,fz-.03],[rr*.36,fz-.012],[.001,fz-.01]],bm,g,40);
  lathe([[rr*.93,fz+.002],[rr*.96,fz+.012],[rr*.99,fz+.012],[rr*1.02,fz+.004]],M.chromeD,g,40);
  const hl=[];for(let i=0;i<8;i++){const a=i/8*PI*2;hl.push([Math.cos(a)*rr*.66,Math.sin(a)*rr*.66,fz-.03])}inst(hl,new T.CylinderGeometry(.028,.028,.03,14).rotateX(PI/2),M.black,g);
  lathe([[.085,fz-.012],[.08,fz+.012],[.06,fz+.03],[.001,fz+.036]],M.chromeD,g,32)}
 if(sty===1){lathe([[rr*1.0,fz-.02],[rr*1.03,fz+.008],[rr*.97,fz+.012],[rr*.9,fz-.03],[rr*.85,fz-.06],[.001,fz-.06]],bm,g,48);
  cyl(rr*.86,rr*.86,.005,M.satin,0,0,fz-.058,g,'z',40);
  const sp=crease(exg(shp([[-.032,0],[.032,0],[.022,rr*.62],[-.022,rr*.62]]),.03,.006),40);
  for(let i=0;i<5;i++){const a=i/5*PI*2,m=mesh(sp,M.chrome,g,Math.cos(a)*rr*.2,Math.sin(a)*rr*.2,fz-.035,0,0,a-PI/2)}
  lathe([[.075,fz-.05],[.07,fz-.01],[.05,fz+.008],[.001,fz+.012]],M.chromeD,g,32)}
 if(sty===2){lathe([[rr*1.0,fz-.02],[rr*1.0,fz+.004],[rr*.9,fz+.004],[rr*.86,fz-.02],[rr*.3,fz-.03],[.001,fz-.03]],bm,g,40);
  lathe([[rr*.8,fz+.002],[rr*.8,fz+.02],[rr*1.02,fz+.02],[rr*1.02,fz+.002]],M.satin,g,48);
  const bl=[];for(let i=0;i<20;i++){const a=i/20*PI*2;bl.push([Math.cos(a)*rr*.91,Math.sin(a)*rr*.91,fz+.026])}inst(bl,BOLT,M.alu,g);
  for(let i=0;i<8;i++){const a=i/8*PI*2;rbox(.03,rr*.5,.02,M.satin,Math.cos(a)*rr*.55,Math.sin(a)*rr*.55,fz-.02,g,0,0,a-PI/2,.006)}
  cyl(.065,.065,.04,M.satin,0,0,fz-.01,g,'z',24)}
 const lug=[];for(let i=0;i<5;i++){const a=i/5*PI*2+.3;lug.push([Math.cos(a)*.052,Math.sin(a)*.052,fz+(sty===0?.02:sty===1?.0:-.01)])}inst(lug,new T.CylinderGeometry(.011,.011,.02,6).rotateX(PI/2),M.chrome,g);
 return g}
/* ---------- contact shadow, tracers ---------- */
const blobT=cvs(256,256,(c,w)=>{const r=c.createRadialGradient(w/2,w/2,0,w/2,w/2,w/2);r.addColorStop(0,'rgba(0,0,0,.95)');r.addColorStop(.55,'rgba(0,0,0,.6)');r.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=r;c.fillRect(0,0,w,w)});
const trc=[];{const tg=new T.BoxGeometry(.7,.02,.02),tm=new T.MeshBasicMaterial({color:0xffc070,transparent:true,blending:T.AdditiveBlending,depthWrite:false,fog:false});
 for(let i=0;i<14;i++){const m=new T.Mesh(tg,tm.clone());m.visible=false;scene.add(m);trc.push({m,v:new T.Vector3(),life:0,L:.4,k:1})}}
let ti=0;const tq=new T.Quaternion(),_tv=new T.Vector3();
function tracerAt(node,lx,ly,speed,k){const o=trc[ti++%trc.length];node.getWorldQuaternion(tq);_tv.set(lx,ly,0);node.localToWorld(_tv);o.m.position.copy(_tv);o.m.quaternion.copy(tq);o.v.set(1,0,0).applyQuaternion(tq).multiplyScalar(speed);o.life=o.L=.4;o.k=k;o.m.scale.set(k,k,k);o.m.material.opacity=1;o.m.visible=true}

/* ---------- the four looks. Every upgrade on every vehicle is made from one of these, so a T3 part looks like a T3 part wherever it is bolted ---------- */
const LOOK=[null,
 {n:'Scavenged',   sheet:M.prust,  beam:M.rust,  pipe:M.rust,  fast:M.rust, how:'rusty, a little crooked, cross braced, blobs of weld'},
 {n:'Garage-built',sheet:M.brushed,beam:M.dsteel,pipe:M.satin, fast:M.steel,how:'clean steel cut to shape, neat welds, black tube'},
 {n:'Convoy',      sheet:M.olive,  beam:M.dsteel,pipe:M.dsteel,fast:M.steel,how:'olive plate, rows of rivets, spikes and slats'},
 {n:'Modern',      sheet:M.comp,   beam:M.alu,   pipe:M.alu,   fast:M.alu,  how:'composite, one red stripe, aluminium bolts, ballistic glass'}];
const sub=(p,n)=>{const g=new T.Group();if(n)g.name=n;p.add(g);return g},named=(g,n)=>{g.name=n;return g};
const chainT=cvs(128,128,(g,s)=>{g.lineCap='round';g.strokeStyle='#bfc3c6';g.lineWidth=7;g.beginPath();g.moveTo(0,s/2);g.lineTo(s/2,0);g.lineTo(s,s/2);g.lineTo(s/2,s);g.closePath();g.stroke();g.strokeStyle='rgba(120,60,30,.5)';g.lineWidth=3;g.stroke()});chainT.repeat.set(1/.07,1/.07);
const slatT=cvs(64,64,(g,s)=>{const gr=g.createLinearGradient(0,0,0,s*.62);gr.addColorStop(0,'#7c826f');gr.addColorStop(1,'#3e4338');g.fillStyle=gr;g.fillRect(0,0,s,s*.62)});slatT.repeat.set(1,1/.075);
const GM=[null,
 std({map:chainT,alphaTest:.5,side:T.DoubleSide,metalness:.8,roughness:.5}),
 std({map:meshT,alphaTest:.5,side:T.DoubleSide,metalness:.8,roughness:.45}),
 std({map:slatT,alphaTest:.5,side:T.DoubleSide,metalness:.5,roughness:.55}),
 new T.MeshPhysicalMaterial({map:dirtGlassT,color:new T.Color(0x56695c).convertSRGBToLinear(),transparent:true,opacity:.42,roughness:.25,metalness:.1,side:T.DoubleSide,depthWrite:false,envMapIntensity:.6})];
// a panel that hugs the side of whatever vehicle is loaded: it asks that vehicle for sideSurf(x,y)
const fnv=f=>typeof f==='function'?f:()=>f;
function sideShell(x0,x1,yb,yt,s,off,thick,mat,p,uvs){yb=fnv(yb);yt=fnv(yt);const nx=Math.max(4,Math.round(Math.abs(x1-x0)/.04)),ny=10,A=[],B=[];
 for(let i=0;i<=nx;i++){const x=lerp(x0,x1,i/nx),y0=yb(x),y1=yt(x),ra=[],rb=[];for(let j=0;j<=ny;j++){const y=lerp(y0,y1,j/ny),z=sideSurf(x,y);ra.push(V(x,y,s*(z+off)));rb.push(V(x,y,s*(z+off-thick)))}A.push(ra);B.push(rb)}
 const pos=[],q=oq(pos);
 for(let i=0;i<nx;i++)for(let j=0;j<ny;j++)q(A[i][j],A[i+1][j],A[i][j+1],A[i+1][j+1],V(0,0,s));
 if(thick>0){for(let i=0;i<nx;i++){q(A[i][0],B[i][0],A[i+1][0],B[i+1][0],V(0,-1,0));q(A[i][ny],A[i+1][ny],B[i][ny],B[i+1][ny],V(0,1,0))}
  const dx=Math.sign(x0-x1);for(let j=0;j<ny;j++){q(A[0][j],A[0][j+1],B[0][j],B[0][j+1],V(dx,0,0));q(A[nx][j],B[nx][j],A[nx][j+1],B[nx][j+1],V(-dx,0,0))}}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 const uv=[],uf=typeof uvs==='function'?uvs:(x,y)=>[x*(uvs||2),y*(uvs||2)];for(let i=0;i<pos.length;i+=3)uv.push(...uf(pos[i],pos[i+1]));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));
 return add(new T.Mesh(crease(g,45),mat),p)}
function smallCan(p,x,y,z,ry,id){const c=new T.Group();c.name='GasCan_Small'+(id?'_'+id:'');c.position.set(x,y,z);c.rotation.y=ry||0;p.add(c);
 rbox(.28,.14,.2,M.canRed,0,0,0,c,0,0,0,.03);rbox(.12,.025,.03,M.canRed,-.02,.085,0,c,0,0,0,.01);sides(s=>rbox(.025,.04,.03,M.canRed,-.02+s*.055,.075,0,c,0,0,0,.008));
 cyl(.016,.016,.08,M.satin,.13,.095,0,c,null,10).rotation.z=-.7;cyl(.022,.022,.02,M.black,.105,.075,0,c,null,12);
 rbox(.025,.155,.215,M.black,.0,0,0,c,0,0,0,.005);return c}
function jerry(p,x,y,z,ry,id){const c=new T.Group();c.name='GasCan_Jerry'+(id?'_'+id:'');c.position.set(x,y,z);c.rotation.y=ry||0;p.add(c);
 rbox(.46,.16,.34,M.jerry,0,0,0,c,0,0,0,.025);[.6,-.6].forEach(a=>rbox(.42,.008,.03,M.jerry,0,.083,0,c,0,a,0,.004));
 [-.09,0,.09].forEach(zz=>rbox(.035,.04,.025,M.jerry,.245,.03,zz,c,0,0,0,.008));cyl(.026,.026,.04,M.jerry,.245,.04,.12,c,'x',14);
 [-.13,.13].forEach(xx=>rbox(.03,.17,.35,M.black,xx,0,0,c,0,0,0,.006));return c}
const dense=(s,n)=>new T.Shape(s.getSpacedPoints(n));
// FRONT END
function horns(g,xb,y,mat){sides(s=>{rbox(xb-2.5,.07,.06,mat||M.dsteel,(xb+2.5)/2,y,s*.42,g,0,0,0,.008);rbox(.012,.12,.11,mat||M.dsteel,xb-.006,y,s*.42,g,0,0,0,.003);inst([[xb-.014,y+.035,s*.4,0,PI/2,0],[xb-.014,y-.035,s*.44,0,PI/2,0]],BOLT,M.steel,g)})}
// the first car's own four front ends, hung on whatever mount the vehicle gives them (two frame horns, 0.84 m apart)
function frontEnds(mount){const out=[null];let g;
 g=named(sub(mount),'Front_T1');const ib=shp([[-.07,-.08],[.07,-.08],[.07,-.06],[.012,-.06],[.012,.06],[.07,.06],[.07,.08],[-.07,.08],[-.07,.06],[-.012,.06],[-.012,-.06],[-.07,-.06]]);
 horns(g,2.79,.44,M.rust);const im=ext(ib,1.86,M.rust,0,.003,g);im.position.set(2.86,.46,0);im.rotation.z=.04;
 tube([V(2.9,.46,.22),V(2.95,.62,.23),V(2.93,.86,.2)],.032,M.rust,g);tube([V(2.9,.46,-.24),V(2.96,.6,-.24),V(2.94,.85,-.21)],.032,M.rust,g);
 sides(s=>{tube([V(2.92,.8,s*.21),V(2.8,.62,s*.24),V(2.74,.5,s*.28)],.022,M.rust,g);tube([V(2.9,.46,s*.88),V(2.93,.62,s*.88),V(2.92,.85,s*.85)],.026,M.rust,g)});
 tube([V(2.93,.85,-.87),V(2.96,.86,0),V(2.93,.86,.87)],.028,M.rust,g);tube([V(2.95,.46,-.23),V(2.97,.65,0),V(2.94,.84,.21)],.022,M.rust,g);
 rbox(.012,.19,.46,M.prust,2.965,.555,.5,g,.05,0,.1,.004);
 {const w=[];weld(V(2.92,.53,.19),V(2.92,.53,.26),w);weld(V(2.92,.53,-.27),V(2.92,.53,-.2),w);weld(V(2.95,.83,.17),V(2.95,.83,.25),w);inst(w,BEAD,M.weld,g);inst([[2.98,.485,.3],[2.968,.625,.3],[2.98,.485,.7],[2.968,.625,.7]].map(q=>[...q,0,PI/2,0]),BOLT,M.rust,g)}
 out.push(g);
 g=named(sub(mount),'Front_T2');horns(g,2.73,.45);rbox(.12,.14,1.84,M.brushed,2.79,.47,0,g,0,0,0,.02);sides(s=>{tube([V(2.92,.95,s*.22),V(2.8,.92,s*.22),V(2.69,.87,s*.22)],.02,M.satin,g);rbox(.01,.06,.08,M.dsteel,2.685,.865,s*.22,g,0,0,0,.003)});
 sides(s=>{tube([V(2.85,.4,s*.34),V(2.93,.52,s*.27),V(2.95,.88,s*.25),V(2.92,.95,s*.22)],.032,M.satin,g);tube([V(2.85,.48,s*.62),V(2.92,.56,s*.66),V(2.8,.6,s*.88),V(2.6,.6,s*.95)],.03,M.satin,g)});
 tube([V(2.92,.95,-.22),V(2.93,.96,0),V(2.92,.95,.22)],.032,M.satin,g);sides(s=>tube([V(2.94,.875,s*.25),V(2.93,.872,s*.6),V(2.86,.8,s*.88),V(2.79,.55,s*.9)],.026,M.satin,g));
 tube([V(2.94,.58,-.62),V(2.96,.58,0),V(2.94,.58,.62)],.026,M.satin,g);tube([V(2.945,.74,-.25),V(2.96,.74,0),V(2.945,.74,.25)],.026,M.satin,g);
 {const w=[];sides(s=>{weld(V(2.86,.54,s*.25),V(2.86,.54,s*.33),w);weld(V(2.86,.54,s*.58),V(2.86,.54,s*.66),w)});inst(w,BEAD,M.weld,g)}out.push(g);
 g=named(sub(mount),'Front_T3');ext(dense(shp([[2.7,.26],[3.08,.3],[3.1,.33],[2.885,.64],[2.83,.63]]),40),1.94,M.olive,0,.012,g);ext(dense(shp([[2.86,.6],[2.93,.6],[2.79,.9],[2.74,.88]]),30),.46,M.olive,0,.012,g);sides(s=>bar(V(2.9,.62,s*.245),V(2.765,.9,s*.245),.05,.02,M.dsteel,g,V(0,0,1)));horns(g,2.72,.4);sides(s=>{bar(V(2.5,.33,s*.5),V(2.82,.33,s*.5),.07,.05,M.dsteel,g,V(0,0,1));cyl(.03,.03,.24,M.black,2.62,.42,s*.28,g,'x',12).rotation.z=PI/2-.45;rod(V(2.52,.37,s*.28),V(2.74,.5,s*.28),.012,M.chrome,g)});
 sides(s=>bar(V(2.75,.45,s*.6),V(2.95,.42,s*.6),.06,.02,M.dsteel,g,V(0,0,1)));
 const cone=new T.ConeGeometry(.034,.17,10).rotateZ(-PI/2+.55),cn=[];
 [.22,.5,.78].forEach((t,r)=>{for(let z=-.8;z<=.81;z+=.4){const top=t>.7&&Math.abs(z)>.2,k=top?.6:t;if(t>.7&&Math.abs(z)<.2||!top&&t<.7||top&&r===1)cn.push([lerp(3.09,2.78,k)+.05,lerp(.31,.81,k)+.03,z+(r===1?.2:0)])}});inst(cn,cone,M.steel,g);
 {const rv=[];for(let z=-.95;z<=.96;z+=.12){rv.push([3.045,.39,z],[2.915,.6,z])}inst(rv,RIV,M.steel,g)}out.push(g);
 g=named(sub(mount),'Front_T4');horns(g,2.73,.46);ext(dense(shp([[2.72,.28],[2.96,.31],[3.02,.39],[3.02,.54],[2.96,.61],[2.74,.63]]),40),1.76,M.comp,0,.02,g);
 rbox(.06,.04,1.9,M.alu,2.82,.645,0,g,0,0,0,.012);sides(s=>{rbox(.03,.06,.2,M.lens,3.035,.47,s*.5,g,0,0,0,.01);rbox(.06,.07,.24,M.satin,3.02,.47,s*.5,g,0,0,0,.015);mesh(new T.TorusGeometry(.03,.011,8,16),M.acc,g,3.05,.37,s*.3,0,PI/2,0)});
 out.push(g);
return out}
// HEADLIGHT GUNS: one at the inside edge of each pair of lamps. A door in the grille folds down and the barrel slides out.
// HeadlightGun_L/R = the whole gun on that side, _Cover = the door (hinge along its lower edge), _Slide = what runs out, HeadlightGun_T1_L.. = the tier's barrels
const NG={},NGX=2.7,NGY=.737,NGZ=SIZE.noseGunZ||.405,NGIN=-.31,NGTIP=[0,2.89,2.925,2.965,2.975],NGN=['None','T1 · Pipe guns','T2 · Jacketed .30s','T3 · Heavy .50s','T4 · Twin .50s'];
function noseGuns(mount){sides(s=>{const t=s<0?'L':'R',z=s*NGZ,I=piece('HeadlightGun_'+t,V(NGX,NGY,z),mount),o=NG[t]={n:pieces['HeadlightGun_'+t],t:[null]};
 [[0,.059,.016,.134],[0,-.059,.016,.134],[.059,0,.134,.016],[-.059,0,.134,.016]].forEach(([dz,dy,h,w])=>rbox(.03,h,w,M.dsteel,2.712,NGY+dy,z+dz,I,0,0,0,.004));
 rbox(.01,.112,.112,M.gap,2.704,NGY,z,I,0,0,0,.003);
 const c=piece('HeadlightGun_'+t+'_Cover',V(2.728,NGY-.053,z),I);o.c=pieces['HeadlightGun_'+t+'_Cover'];
 rbox(.008,.104,.104,M.satin,2.724,NGY,z,c,0,0,0,.003);[-.034,-.011,.012,.035].forEach(y=>rbox(.008,.008,.092,M.dsteel,2.729,NGY+y,z,c,0,0,0,.003));rod(V(2.728,NGY-.053,z-.05),V(2.728,NGY-.053,z+.05),.005,M.steel,c,8);
 const S=piece('HeadlightGun_'+t+'_Slide',V(NGX,NGY,z),I);o.s=pieces['HeadlightGun_'+t+'_Slide'];
 const tier=i=>{const g=new T.Group();g.name='HeadlightGun_T'+i+'_'+t;S.add(g);o.t.push(g);return g},B=(g,x0,x1,r,m,dz,seg)=>cyl(r,r,x1-x0,m,(x0+x1)/2,NGY,z+(dz||0),g,'x',seg||12);
 let g=tier(1);B(g,2.6,2.89,.0105,M.steel);B(g,2.6,2.79,.017,M.rust,0,10);B(g,2.775,2.795,.021,M.dsteel,0,10);                                             // a length of gas pipe with a collar
 g=tier(2);B(g,2.6,2.925,.011,M.gun);B(g,2.62,2.885,.023,M.dsteel,0,12);[2.76,2.8,2.84].forEach(x=>B(g,x,x+.012,.0245,M.black,0,12));B(g,2.885,2.9,.027,M.gun,0,12);  // jacket with cooling rings
 g=tier(3);B(g,2.6,2.965,.017,M.gun,0,14);B(g,2.6,2.8,.032,M.dsteel,0,14);B(g,2.8,2.815,.036,M.steel,0,14);B(g,2.905,2.965,.029,M.gun,0,14);[2.918,2.94].forEach(x=>rbox(.01,.06,.036,M.black,x,NGY,z,g,0,0,0,.002)); // heavy barrel, muzzle brake
 g=tier(4);[-.027,.027].forEach(d=>{B(g,2.6,2.975,.0155,M.gun,d,12);B(g,2.925,2.975,.0235,M.satin,d,12);B(g,2.962,2.968,.0245,M.acc,d,12)});rbox(.2,.066,.1,M.comp,2.72,NGY,z,g,0,0,0,.012);rbox(.02,.07,.104,M.alu,2.822,NGY,z,g,0,0,0,.006);     // twin barrels in one shroud
 const f=new T.Mesh(new T.ConeGeometry(.05,.2,8).rotateZ(-PI/2),new T.MeshBasicMaterial({color:0xffd27a,transparent:true,opacity:.9,blending:T.AdditiveBlending,depthWrite:false,fog:false}));
 f.name='Flash_HeadlightGun_'+t;f.position.set(3.06,NGY,z);f.visible=false;S.add(f);o.f=f})}
// k: 0 = shut, 1 = out. The door folds flat against the grille below the opening first, then the barrel runs out.
let noseK=0;function nosePose(k,kick){for(const t in NG){const o=NG[t];o.c.rotation.z=-PI*.97*ease(clamp(k/.5,0,1));const m=ease(clamp((k-.3)/.7,0,1));o.s.position.x=o.s.userData.base.x+NGIN*(1-m)-(kick||0);o.s.visible=m>.001;o.f.position.x=NGTIP[state.headgun||1]+.09}}
function noseShow(){for(const t in NG){const o=NG[t];o.n.visible=state.headgun>0;o.t.forEach((g,i)=>{if(g)g.visible=i===state.headgun})}}
// ROCKETS: the launcher bolted under the nose. The same four as on the first car, copied from the rockets chat as it stood on Dec 27 ("more snug, a little smaller").
// It is measured from its muzzles: x 0 = the muzzles, y 0 = the tops of the tubes, looking along +x. t = launcher 1 to 4, head = warhead 0 to 3 (it only colors the rocket's tip).
const RKN=['None','T1 · Stovepipe','T2 · Twin pipes','T3 · Big bore','T4 · Twin big bore'],RKH=['Black powder','Frag case','Thermite','Fuel-air'],RKR=[0,.0505,.048,.075,.0715],RKZ=[[],[0],[-.112,.112],[0],[-.13,.13]],RKTIP=['#343436','#6b6f35','#93301f','#bdb6a2'],RKBAND=['#7a766c','#b8921f','#c9bfa6','#35608f'];
// Where it hangs on the first car. long = muzzle to the back of the tubes: not under .66, a big rocket is .62. plate = the saddle plate, behind the muzzles; lip = the edge that plate is bolted to, from the tops; tilt = how that edge leans; up = how far the hangers reach above the tops.
const RKCAR={tip:2.86,top:.285,long:.96,plate:-.279,lip:-.035,tilt:-.32,up:.125};
const RKM=new T.MeshStandardMaterial({vertexColors:true,roughness:.7,metalness:0}),RKFIN=new T.MeshStandardMaterial({color:0x3c3a36,roughness:.7});RKFIN.color.convertSRGBToLinear();
// one mesh out of colored tubes, boxes and bolts, the way the game makes its own small parts (scripts/car_extras.gd)
function painted(){const P=[],N=[],C=[],c=new T.Color(),put=(p,n)=>{P.push(p.x,p.y,p.z);N.push(n.x,n.y,n.z);C.push(c.r,c.g,c.b)},o={
 tube(pts,r,col,k=10){c.set(col).convertSRGBToLinear();const n=pts.length,rows=pts.map((p,i)=>{const a=pts[Math.min(i+1,n-1)].clone().sub(pts[Math.max(i-1,0)]).normalize(),u=a.clone().cross(Math.abs(a.y)<.9?V(0,1,0):V(1,0,0)).normalize(),w=a.clone().cross(u).normalize(),q=r.length?r[i]:r;return Array.from({length:k},(_,j)=>{const m=u.clone().multiplyScalar(Math.cos(j/k*2*PI)).addScaledVector(w,Math.sin(j/k*2*PI));return [p.clone().addScaledVector(m,q),m]})});
  for(let i=0;i<n-1;i++)for(let j=0;j<k;j++){const l=(j+1)%k;for(const v of [rows[i][j],rows[i+1][l],rows[i+1][j],rows[i][j],rows[i][l],rows[i+1][l]])put(...v)}
  for(const [i,s] of [[0,-1],[n-1,1]]){const m=pts[Math.min(i+1,n-1)].clone().sub(pts[Math.max(i-1,0)]).normalize().multiplyScalar(s);for(let j=0;j<k;j++){const a=rows[i][j][0],b=rows[i][(j+1)%k][0];put(pts[i],m);put(s<0?b:a,m);put(s<0?a:b,m)}}return o},
 box(x,y,z,l,h,w,col){c.set(col).convertSRGBToLinear();const g=new T.BoxGeometry(l,h,w).toNonIndexed(),p=g.attributes.position,q=g.attributes.normal;for(let i=0;i<p.count;i++)put(V(p.getX(i)+x,p.getY(i)+y,p.getZ(i)+z),V(q.getX(i),q.getY(i),q.getZ(i)));return o},
 slab(at,l,h,w,col){c.set(col).convertSRGBToLinear();const g=new T.BoxGeometry(l,h,w).toNonIndexed(),p=g.attributes.position,q=g.attributes.normal,z=at(0,0,0);for(let i=0;i<p.count;i++)put(at(p.getX(i),p.getY(i),p.getZ(i)),at(q.getX(i),q.getY(i),q.getZ(i)).sub(z));return o},
 bolt(p,n,s=1){const e=d=>p.clone().addScaledVector(n,d*s);return o.tube([p,e(.003)],.0125*s,'#6d6a62',8).tube([e(.003),e(.011)],.0085*s,'#b3afa4',6)},
 done(){const g=new T.BufferGeometry();for(const [k,v] of [['position',P],['normal',N],['color',C]])g.setAttribute(k,new T.Float32BufferAttribute(v,3));const m=new T.Mesh(g,RKM);m.castShadow=m.receiveShadow=true;return m}};return o}
function launcher(t,head,o=RKCAR){const b=painted(),r=RKR[t],y=-r,Z=RKZ[t],k=o.long/.96,at=p=>p<-.25?p*k:p,skin=['','#6e4430','#535d40','#3b3e41','#8a7a5b'][t],dark=['','#3f281c','#353d2a','#232527','#5c4f3a'][t],L=(a,c,z,q,col,n)=>b.tube([V(a,y,z),V(c,y,z)],q,col,n||16);
 for(const z of Z){L(-o.long,0,z,r,skin);L(-.05,.004,z,r*1.13,dark);L(.004,.006,z,r*.94,'#0d0c0b');                                                                  // the tube, its muzzle ring, the bore
  const n=r*.8;b.tube([-.02,r*.35,r*.95,r*1.25].map(d=>V(d,y,z)),[n,n*.86,n*.42,n*.08],RKTIP[head],14);if(head)L(r*.2,r*.42,z,n*.93,RKBAND[head],14);                // the rocket's tip
  for(const p of t===1?[-.90,-.52,-.18]:[-.84,-.18]){const x=at(p);L(x,x+.03,z,r*1.14,t===1?'#77736a':dark);b.bolt(V(x+.015,y-r*1.14,z),V(0,-1,0))}                   // clamps
  if(t>=3){L(-.17,-.10,z,r*1.02,t===3?'#b58d22':'#8c2f20');b.tube([V(-o.long-.07,y,z),V(-o.long,y,z)],[r*1.25,r*1.05],dark,16)}}                                       // color band, breech
 const w=Math.max(...Z)+r+.01,sn=Math.sin(o.tilt),cs=Math.cos(o.tilt),pt=(u,v,z)=>V(o.plate+cs*u-sn*v,o.lip+.036+sn*u+cs*v,z);
 b.slab(pt,.014,.098,w*2+.07,'#4c4a46');for(const q of [-1,1])for(const h of [-.024,.030])b.bolt(pt(.007,h,q*(w+.018)),V(cs,sn,0));                                    // the saddle plate the tubes come out through
 for(const p of [-.72,-.42]){const x=at(p);b.box(x,y-r*1.06,0,.045,.01,w*2+.016,'#4c4a46');for(const q of [-1,1])b.box(x,(o.up-2*r)/2,q*(w+.003),.045,o.up+2*r,.01,'#4c4a46')}   // two hangers
 for(const q of [-1,1])b.box(at(-.54),y-.004,q*(w+.004),.5*k,.028,.012,'#57544e');if(t===4)b.box(at(-.59),y,0,.5*k,r*1.3,.08,'#6d5d42');if(t===2)b.box(at(-.59),y-.01,0,.44*k,.014,.16,'#4d5a38');const m=b.done();m.name='Rocket_T'+t;return m}
// a rocket on its own, in the air. Lies along +x with its middle at 0.
function rocketMesh(big,head){const b=painted(),r=big?.07:.044,l=big?.62:.56,L=(a,c,q,col)=>b.tube([V(a*l,0,0),V(c*l,0,0)],q,col,14);L(-.5,.24,r,['#5d5b54','#535d40','#6e3526','#97917f'][head]);b.tube([.24,.4,.52,.58].map(x=>V(x*l,0,0)),[r*1.12,r*.95,r*.45,r*.06],RKTIP[head],14);L(.1,.16,r*1.03,RKBAND[head]);b.tube([V(-l*.56,0,0),V(-l*.5,0,0)],[r*.62,r*.8],'#2a2826',12);
 const m=b.done();for(let i=0;i<4;i++){const f=new T.Mesh(new T.BoxGeometry(l*.17,r*1.5,.007),RKFIN);f.position.set(-l*.42,Math.cos(PI/4+i*PI/2)*r*1.6,Math.sin(PI/4+i*PI/2)*r*1.6);f.rotation.x=PI/4+i*PI/2;m.add(f)}return m}
// Bolt it on: rocketMount(body, where) with the numbers of RKCAR for this vehicle. fit() picks launcher and warhead, and takes other numbers when a front end hangs lower.
function rocketMount(parent,o){const g=named(sub(parent),'Rocket_Mount'),arm=named(sub(g),'Rocket_Arm'),made={};let on=null,kick=0;return {g,arm,
 fit(t,head,more){const q={...o,...more},key=[t,head,q.lip,q.up,q.long].join();g.position.set(q.tip,q.top,0);if(on)on.visible=false;on=t?(made[key]||(made[key]=arm.add(launcher(t,head,q)).children[arm.children.length-1])):null;if(on)on.visible=true},
 fired(){kick=1},step(dt){if(kick>0){kick=Math.max(0,kick-dt/.3);arm.position.x=-.045*kick*kick}},
 muzzles(t){arm.updateWorldMatrix(true,false);return RKZ[t].map(z=>V(0,-RKR[t],z).applyMatrix4(arm.matrixWorld))}}}
// what flies: rocketFire() sends one from every tube, rocketStep(dt) moves them, their smoke and the blast. Call it every frame.
const RKF=[],PUFF=[];let puffI=0,rkMade={};
{const t=cvs(64,64,(g,s)=>{const q=g.createRadialGradient(s/2,s/2,0,s/2,s/2,s/2);q.addColorStop(0,'rgba(255,255,255,1)');q.addColorStop(.45,'rgba(255,255,255,.5)');q.addColorStop(1,'rgba(255,255,255,0)');g.clearRect(0,0,s,s);g.fillStyle=q;g.fillRect(0,0,s,s)});
 for(let i=0;i<90;i++){const m=new T.Sprite(new T.SpriteMaterial({map:t,transparent:true,depthWrite:false,fog:false,toneMapped:false}));m.visible=false;scene.add(m);PUFF.push({m,t:0,life:0})}}
function puff(p,a,b,life,col,op,hot,v){const o=PUFF[puffI++%PUFF.length];o.m.position.copy(p);o.m.material.color.set(col);o.m.material.blending=hot?T.AdditiveBlending:T.NormalBlending;Object.assign(o,{a,b,life,op,t:0,v:v||null});o.m.scale.set(a,a,1);o.m.material.opacity=op;o.m.visible=true}
function rocketFire(mount,t,head){mount.fired();const big=t>2;for(const p of mount.muzzles(t)){const k=(big?10:0)+head,m=(rkMade[k]||(rkMade[k]=rocketMesh(big,head))).clone();m.position.copy(p);scene.add(m);RKF.push({m,x0:p.x,v:14,big,head,lap:0});puff(p,.3,big?1.5:1.0,.10,'#ffd9a0',1,true);for(let i=0;i<4;i++)puff(p.clone().add(V(-.1*i,(R()-.5)*.1,(R()-.5)*.2)),.2,.9,.8,'#8d8880',.45,false,V(-1-R()*2,.3,(R()-.5)*1.4))}}
function rocketStep(dt){for(let i=RKF.length-1;i>=0;i--){const f=RKF[i],p=f.m.position;f.v=Math.min(75,f.v+150*dt);p.x+=f.v*dt;f.m.rotation.x+=9*dt;puff(V(p.x-.35,p.y,p.z),f.big?.34:.24,.1,.07,'#ffb060',1,true);
  for(f.lap+=f.v*dt;f.lap>.55;f.lap-=.55)puff(V(p.x-.4-f.lap,p.y,p.z),f.big?.18:.13,f.big?.62:.45,.7,'#a29c92',.38,false,V(0,.25,0));
  if(p.x-f.x0>32){const w=(f.big?8:5)*[1,1.2,1.3,1.5][f.head];scene.remove(f.m);RKF.splice(i,1);puff(p.clone(),w*.5,w*1.2,.12,'#ffe2b0',.8,true);for(let n=0;n<9;n++)puff(V(p.x+(R()-.5)*w*.7,.6+R()*w*.45,p.z+(R()-.5)*w*.9),w*.22,w*(.45+R()*.35),.4+R()*.35,n%3?'#f0561a':'#ffa43c',.5,true,V(0,1.5,0));for(let n=0;n<8;n++)puff(V(p.x+(R()-.5)*w*.8,.5+R()*w*.5,p.z+(R()-.5)*w),w*.3,w*(.7+R()*.4),1.1+R()*.7,'#3a3632',.55,false,V(0,1.2,0))}}
 for(const o of PUFF)if(o.m.visible){o.t+=dt;const k=o.t/o.life;if(k>=1){o.m.visible=false;continue}const s=lerp(o.a,o.b,1-(1-k)*(1-k));o.m.scale.set(s,s,1);o.m.material.opacity=o.op*(1-k);if(o.v)o.m.position.addScaledVector(o.v,dt)}}
