# Step 1 of the seated-crew bake: build each lead in people.html (headless) and dump its rest-pose mesh, materials and textures.
#   python3 extract.py path/to/people.html        -> raw/<character>[_gloves|_shades].npz, .json and textures
import json, base64, os, sys, numpy as np
import common
common.prep(sys.argv[1], 'people.html'); os.makedirs('raw', exist_ok=True)
s=common.Session('people.html','!!(window.__ccz&&window.__ccz.makeKind)',600,500)
JS=r"""(a)=>{const id=a[0],part=a[1],C=__ccz,T=C.T,o={kit:true,glasses:part==='shades',gloves:part==='gloves',gun:id==='seventies',drawn:false};
 if(part==='gloves')o.only=t=>t==='Hands';if(part==='shades')o.only=t=>t==='Sunglasses';const K=C.makeKind(id,o),G=K.geo;
 const b64=a=>{const u=new Uint8Array(a.buffer,a.byteOffset,a.byteLength);let s='';for(let i=0;i<u.length;i+=32768)s+=String.fromCharCode.apply(null,u.subarray(i,i+32768));return btoa(s)};
 const A=n=>G.attributes[n].array;const names=new Map();for(const k in C.M)names.set(C.M[k],k);
 const tex=new Map(),texOut=[];
 const mats=K.mats.map((m,i)=>{const g=G.groups.find(q=>q.materialIndex===i);let t=-1;if(m.map){if(!tex.has(m.map)){tex.set(m.map,texOut.length);const im=m.map.image;texOut.push({w:im.width,h:im.height,png:im.toDataURL('image/png'),rep:[m.map.repeat.x,m.map.repeat.y],enc:m.map.encoding})}t=tex.get(m.map)}
  return {name:names.get(m)||('m'+i),start:g.start,count:g.count,type:m.type,color:m.color.toArray(),rough:m.roughness==null?1:m.roughness,metal:m.metalness||0,side:m.side,vc:!!m.vertexColors,tex:t,emissive:m.emissive?m.emissive.toArray():[0,0,0],ei:m.emissiveIntensity||0,transparent:!!m.transparent,opacity:m.opacity,flat:!!m.flatShading}});
 const rest={};for(const k in K.rest)rest[k]=K.rest[k].toArray();
 return {id,sc:K.sc,tris:K.tris,rest,mats,tex:texOut,segs:C.SEGS,pos:b64(A('position')),nor:b64(A('normal')),uv:b64(A('uv')),col:b64(A('color')),seg:b64(A('seg')),si:b64(A('skinIndex')),sw:b64(A('skinWeight')),idx:b64(G.index.array),idx32:G.index.array.BYTES_PER_ELEMENT===4}}"""
# each lead whole with bare hands, then the two gear upgrades on their own (people.html tags gear pieces with Builder.tag)
for who,part in [(w,p) for w in ['greaser','seventies'] for p in ['','gloves','shades']]:
    r=s.ev(JS,[who,part]); who=who+('_'+part if part else '')
    d=lambda k,t:np.frombuffer(base64.b64decode(r[k]),t)
    arr=dict(pos=d('pos',np.float32).reshape(-1,3),nor=d('nor',np.float32).reshape(-1,3),uv=d('uv',np.float32).reshape(-1,2),col=d('col',np.float32).reshape(-1,3),seg=d('seg',np.uint8),
             si=d('si',np.uint16).reshape(-1,4),sw=d('sw',np.float32).reshape(-1,4),idx=d('idx',np.uint32 if r['idx32'] else np.uint16).astype(np.uint32).reshape(-1,3))
    np.savez(f'raw/{who}.npz',**arr)
    meta={k:r[k] for k in ['id','sc','tris','rest','mats','segs']}
    meta['tex']=[{k:t[k] for k in ['w','h','rep','enc']} for t in r['tex']]
    for i,t in enumerate(r['tex']): open(f'raw/{who}_tex{i}.png','wb').write(base64.b64decode(t['png'].split(',')[1]))
    json.dump(meta,open(f'raw/{who}.json','w'))
    print(who,r['tris'],'verts',len(arr['pos']),'mats',len(meta['mats']),'tex',[(t['w'],t['h'],t['rep']) for t in meta['tex']], 'segcount',np.bincount(arr['seg'],minlength=11).tolist())
print('page errors',s.errs[:5]); s.close()
