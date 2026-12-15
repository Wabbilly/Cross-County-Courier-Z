#!/usr/bin/env python3
"""Clipping check for the Car tab's crew: plays every clip at its default settings in headless Chrome and measures how far the two
leads' bodies go into the seats, the steering wheel and column, the dash, the shifter and the gun, and past the roof, doors and floor.

    python3 clipcheck.py path/to/garage.html [--data crew_seated.json] [--out report.json] [--fps 15] [--only steer,idle] [--gear]

Without --data the page builds its simple stand-in crew, which is how the Dec 14 baseline was measured.
--gear checks with the driving gloves and sunglasses fitted (gloved hands are a little thicker).
Each hand holds several shapes (closed and open, bare and gloved); only the one showing on a frame is checked on that frame.

How: each obstacle is turned into a 2.5 mm voxel solid in its own node's space (so the wheel can spin and the gun can swing);
every vertex of every crew piece is looked up in those solids on every sampled frame. Depth = distance to the solid's surface.
"""
import sys, os, json, base64, numpy as np
from scipy import ndimage
import common
SRC = sys.argv[1]; FPS = int(sys.argv[sys.argv.index('--fps') + 1]) if '--fps' in sys.argv else 15
OUT = sys.argv[sys.argv.index('--out') + 1] if '--out' in sys.argv else None
ONLY = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
DATA = sys.argv[sys.argv.index('--data') + 1] if '--data' in sys.argv else None
H = .0025

SETUP = r"""()=>{const I=__int,T=I.T,R=__rrz,body=I.body,car=R.car;window.requestAnimationFrame=()=>0;
 const b64=a=>{const u=new Uint8Array(a.buffer,a.byteOffset,a.byteLength);let s='';for(let i=0;i<u.length;i+=32768)s+=String.fromCharCode.apply(null,u.subarray(i,i+32768));return btoa(s)};
 R.startClip('none');R.state.deployed=false;R.apply();for(let i=0;i<40;i++)R.frame(.05,true);car.updateMatrixWorld(true);
 const crewSet=new Set();[I.driver,I.gunner,I.captive,I.armed].forEach(p=>{p.P.traverse(o=>crewSet.add(o));p.A.traverse(o=>crewSet.add(o))});
 const under=(o,n)=>{for(let p=o;p;p=p.parent)if(p===n)return true;return false};
 const N=n=>car.getObjectByName(n),G={};const add=(k,ref,m)=>{(G[k]||(G[k]={ref,ms:[]})).ms.push(m)};
 const isM=(m,k)=>m.material===I.M[k];
 body.children.forEach(c=>{if(!c.isMesh||c.name||c.isInstancedMesh)return;const b=new T.Box3().setFromObject(c),ce=body.worldToLocal(b.getCenter(new T.Vector3()));
  if(isM(c,'vinyl')&&c.geometry.type==='ExtrudeGeometry'){add(ce.x<-.6?'back seat':'driver seat',body,c)}
  else if(isM(c,'satin')&&c.geometry.type==='ExtrudeGeometry'&&Math.abs(ce.x-.76)<.03)add('dash',body,c)
  else if(isM(c,'satin')&&c.geometry.type==='CylinderGeometry'&&Math.abs(ce.x-.59)<.03&&Math.abs(ce.z+.4)<.03)add('steering column',body,c)});
 const gs=N('Seat_Gunner_Track');gs.traverse(o=>{if(o.isMesh&&!crewSet.has(o)&&!o.isInstancedMesh)add('gunner seat',gs,o)});
 const sw=N('Steering_Wheel');sw.traverse(o=>{if(o.isMesh)add('steering wheel',sw,o)});
 const sh=N('Shifter');sh.traverse(o=>{if(o.isMesh)add('shifter',sh,o)});
 const ca=N('Gun_Carriage'),ya=N('Gun_Yaw'),pi=N('Gun_Pitch'),fc=N('Gun_FeedCover'),ch=N('Gun_ChargeHandle'),fx=N('FX_BarrelGlow'),rl=N('Gun_Rail');
 ca.traverse(o=>{if(!o.isMesh||o.isInstancedMesh||!o.visible||under(o,fx)||o.material.blending===T.AdditiveBlending||o.material.transparent)return;
  if(under(o,fc))add('gun feed cover',fc,o);else if(under(o,ch))add('gun charge handle',ch,o);else if(under(o,pi))add('gun',pi,o);else if(under(o,ya))add('gun mount',ya,o);else add('gun carriage',ca,o)});
 rl.traverse(o=>{if(o.isMesh&&!o.isInstancedMesh)add('gun rail',body,o)});
 const nodes=[],obs=[];const nid=n=>{let i=nodes.indexOf(n);if(i<0){i=nodes.length;nodes.push(n)}return i};
 const v=new T.Vector3(),m4=new T.Matrix4();
 for(const k in G){const g=G[k],inv=new T.Matrix4().copy(g.ref.matrixWorld).invert(),meshes=[];
  g.ms.forEach(m=>{const ge=m.geometry.index?m.geometry.toNonIndexed():m.geometry,P=ge.attributes.position,out=new Float32Array(P.count*3);m4.multiplyMatrices(inv,m.matrixWorld);
   for(let i=0;i<P.count;i++){v.fromBufferAttribute(P,i).applyMatrix4(m4);out[i*3]=v.x;out[i*3+1]=v.y;out[i*3+2]=v.z}meshes.push(b64(out))});
  obs.push({name:k,node:nid(g.ref),meshes})}
 const crew=[],cm=[];[['driver',I.driver],['gunner',I.gunner]].forEach(([who,p])=>{const one=(pc,m)=>{if(m&&m.isMesh){crew.push({who,pc,node:nid(m),verts:b64(m.geometry.attributes.position.array)});cm.push(m)}};
  const all=(root,stop)=>{const L=[];(function w(o){if(o===stop)return;if(o.isMesh&&o.visible)L.push(o);o.children.forEach(w)})(root);return L};
  all(p.P,p.U).forEach(m=>one('legs',m));all(p.I,p.H).forEach(m=>one('torso',m));all(p.H).forEach(m=>one('head',m));
  p.arms.forEach(a=>{const s=a.s<0?'left ':'right ';one(s+'upper arm',a.up);one(s+'forearm',a.lo);(a.hand.isMesh?[a.hand]:a.hand.children).forEach(m=>one(s+'hand',m))})});   // a hand is a mesh, or a node holding several hand shapes of which one shows at a time
 window.__cc={nodes,b64,cm};
 return {obs,crew,clips:R.CLIPS.map(c=>({id:c.id,g:c.g,n:c.n})),nn:nodes.length,baked:R.crewBaked}}"""

RUN = r"""a=>{const I=__int,T=I.T,R=__rrz,body=I.body,C=__cc,id=a[0],fps=a[1];let L=8;
 const keepSpd=R.state.aspd,keepAp=R.state.ap&&R.state.ap[id];R.state.aspd=1;if(R.state.ap)delete R.state.ap[id];
 try{const s=R.sample(id,1);if(s&&s.seconds)L=s.seconds}catch(e){}
 R.startClip(id);R.pause(false);const sub=Math.round(60/fps),nf=Math.ceil(L*fps)+1,out=new Float32Array(nf*C.nodes.length*12),vis=new Uint8Array(nf*C.cm.length),inv=new T.Matrix4(),m=new T.Matrix4();
 for(let f=0;f<nf;f++){if(f)for(let k=0;k<sub;k++)R.frame(1/60,true);else R.frame(0,true);R.car.updateMatrixWorld(true);inv.copy(body.matrixWorld).invert();
  C.cm.forEach((n,j)=>{vis[f*C.cm.length+j]=n.visible?1:0});C.nodes.forEach((n,j)=>{m.multiplyMatrices(inv,n.matrixWorld);const e=m.elements,o=(f*C.nodes.length+j)*12;for(let c=0;c<4;c++)for(let r=0;r<3;r++)out[o+c*3+r]=e[c*4+r]})}
 R.startClip('none');R.state.aspd=keepSpd;if(keepAp)R.state.ap[id]=keepAp;for(let i=0;i<30;i++)R.frame(.05,true);
 return {L,nf,data:C.b64(out),vis:C.b64(vis)}}"""

def voxelize(meshes):
    """meshes: list of (n,3,3) triangle arrays in one space -> origin, boolean solid, depth (m)."""
    allv = np.concatenate([m.reshape(-1, 3) for m in meshes]); lo = allv.min(0) - 4 * H; hi = allv.max(0) + 4 * H
    n = np.ceil((hi - lo) / H).astype(int); solid = np.zeros(n, bool); note = []
    for tris in meshes:
        key = np.round(tris.reshape(-1, 3) * 1e5).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); t = inv.reshape(-1, 3)
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); _, cnt = np.unique(e, axis=0, return_counts=True)
        if len(t) and (cnt == 2).all():        # closed: fill by counting crossings along x for each (y, z) column
            part = np.zeros(n, bool)
            for A, B, C in tris:
                y0, z0 = (np.minimum(np.minimum(A, B), C)[1:] - lo[1:]) / H - .5; y1, z1 = (np.maximum(np.maximum(A, B), C)[1:] - lo[1:]) / H - .5
                iy = np.arange(max(0, int(np.ceil(y0))), min(n[1], int(np.floor(y1)) + 1)); iz = np.arange(max(0, int(np.ceil(z0))), min(n[2], int(np.floor(z1)) + 1))
                if not len(iy) or not len(iz): continue
                Y, Z = np.meshgrid(lo[1] + (iy + .5) * H + 1.3e-6, lo[2] + (iz + .5) * H + 0.7e-6, indexing='ij')
                d = (B[1] - A[1]) * (C[2] - A[2]) - (C[1] - A[1]) * (B[2] - A[2])
                if abs(d) < 1e-14: continue
                u = ((Y - A[1]) * (C[2] - A[2]) - (C[1] - A[1]) * (Z - A[2])) / d; v = ((B[1] - A[1]) * (Z - A[2]) - (Y - A[1]) * (B[2] - A[2])) / d
                hit = (u >= 0) & (v >= 0) & (u + v <= 1)
                if not hit.any(): continue
                X = A[0] + u * (B[0] - A[0]) + v * (C[0] - A[0]); ix = np.clip(np.ceil((X - lo[0]) / H - .5).astype(int), 0, n[0])
                for a, b in zip(*np.nonzero(hit)): part[ix[a, b]:, iy[a], iz[b]] ^= True
            solid |= part
        else:                                  # open sheet or tube: just its surface, one voxel thick
            note.append(len(tris))
            for A, B, C in tris:
                k = int(max(np.linalg.norm(B - A), np.linalg.norm(C - A), np.linalg.norm(C - B)) / (H * .5)) + 2
                a, b = np.meshgrid(np.linspace(0, 1, k), np.linspace(0, 1, k)); m = a + b <= 1; a, b = a[m], b[m]
                P = A + a[:, None] * (B - A) + b[:, None] * (C - A); i = np.floor((P - lo) / H).astype(int)
                ok = ((i >= 0) & (i < n)).all(1); solid[i[ok, 0], i[ok, 1], i[ok, 2]] = True
    return lo, solid, ndimage.distance_transform_edt(solid) * H, note

def main():
    common.prep(SRC, 'garage.html', hook=True, data=DATA)
    if not DATA and os.path.exists(os.path.join(common.SITE, 'data', 'crew_seated.json')): os.remove(os.path.join(common.SITE, 'data', 'crew_seated.json'))
    s = common.Session('garage.html', 'window.__rrz')
    if '--gear' in sys.argv: s.ev("()=>{__rrz.state.gloves=1;__rrz.state.shades=1;__rrz.apply()}")      # check with the driving gloves and sunglasses on
    S = s.ev(SETUP); f32 = lambda b: np.frombuffer(base64.b64decode(b), np.float32)
    obs = []
    for o in S['obs']:
        lo, solid, depth, note = voxelize([f32(m).reshape(-1, 3, 3).astype(np.float64) for m in o['meshes']])
        obs.append(dict(name=o['name'], node=o['node'], lo=lo, depth=depth, n=np.array(depth.shape), tris=sum(len(f32(m)) // 9 for m in o['meshes']), open_tris=sum(note)))
    crew = [dict(who=c['who'], pc=c['pc'], node=c['node'], v=f32(c['verts']).reshape(-1, 3).astype(np.float64)) for c in S['crew']]
    print('baked crew:', S['baked'], '| obstacles:', ', '.join('%s (%d tris%s)' % (o['name'], o['tris'], ', %d open' % o['open_tris'] if o['open_tris'] else '') for o in obs))
    print('crew vertices tested per frame:', sum(len(c['v']) for c in crew))
    res = []; nn = S['nn']
    for clip in S['clips']:
        if ONLY and clip['id'] not in ONLY: continue
        r = s.ev(RUN, [clip['id'], FPS]); M = f32(r['data']).reshape(r['nf'], nn, 4, 3).astype(np.float64); VIS = np.frombuffer(base64.b64decode(r['vis']), np.uint8).reshape(r['nf'], len(crew))       # per node: three axis columns then the origin
        worst = {}; plane = {}
        for f in range(r['nf']):
            for ci, c in enumerate(crew):
                if not VIS[f, ci]: continue                # a hand shape or gear piece that is not showing on this frame
                Mc = M[f, c['node']]; P = c['v'] @ Mc[:3] + Mc[3]                       # body space
                key = (c['who'], c['pc'])
                pl = plane.setdefault(key, dict(top=-9., low=9., zmin=9., zmax=-9.)); pl['top'] = max(pl['top'], P[:, 1].max()); pl['low'] = min(pl['low'], P[:, 1].min()); pl['zmin'] = min(pl['zmin'], P[:, 2].min()); pl['zmax'] = max(pl['zmax'], P[:, 2].max())
                for o in obs:
                    Mo = M[f, o['node']]; Q = (P - Mo[3]) @ np.linalg.inv(Mo[:3])          # obstacle node space
                    i = np.floor((Q - o['lo']) / H).astype(int); ok = ((i >= 0) & (i < o['n'])).all(1)
                    if not ok.any(): continue
                    d = o['depth'][i[ok, 0], i[ok, 1], i[ok, 2]]; mx = d.max()
                    if mx <= 0: continue
                    w = worst.setdefault(key + (o['name'],), dict(mm=0., t=0., n=0, frames=0)); w['frames'] += 1
                    if mx * 1000 > w['mm']: w.update(mm=float(mx * 1000), t=f / FPS, n=int((d > .003).sum()))
        res.append(dict(id=clip['id'], group=clip['g'], name=clip['n'], seconds=r['L'], frames=r['nf'],
                        hits=[dict(who=k[0], piece=k[1], into=k[2], **v) for k, v in sorted(worst.items(), key=lambda kv: -kv[1]['mm'])],
                        extent={'%s %s' % k: v for k, v in plane.items()}))
        top = [h for h in res[-1]['hits'] if h['mm'] >= 3][:6]
        print('%-9s %5.1fs %4d frames | %s' % (clip['id'], r['L'], r['nf'], '; '.join('%s %s > %s %.0f mm @%.1fs' % (h['who'], h['piece'], h['into'], h['mm'], h['t']) for h in top) or 'nothing over 3 mm'))
    errs = s.errs; print('page errors:', errs[:5]); s.close()
    if OUT: json.dump(dict(fps=FPS, voxel_mm=H * 1000, clips=res, errors=errs), open(OUT, 'w'), indent=1)
main()
