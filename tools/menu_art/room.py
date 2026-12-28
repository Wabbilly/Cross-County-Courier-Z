# The depot garage: modelled and lit in Blender, light baked into one texture per side, exported for Godot (unlit, no lamps to pay for).
# Game axes: x right (gun side), y up, z back; the car points to -z. Here in Blender: X = x, Y = -z, Z = y.
import sys; sys.path.insert(0,'/home/claude/w/bl')
from kit import *
import kit; kit.METAL=0.0
import time
T0=time.time(); MODE=sys.argv[1]; random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.max_bounces=6; sc.view_settings.view_transform='Standard'
N,S_,W_,E_=5.2,7.6,5.4,5.4      # wall distances: north (the door), south, west (the bench), east
G={k:[] for k in 'fnsweo'}      # which side a piece belongs to, so the game can hide the side the camera looks through
def bx(g,x,y,z,sx,sy,sz,mat,rot=0,bev=.012,seg=2):      # centre in game axes
    me=bpy.data.meshes.new('b'); ob=bpy.data.objects.new('b',me); sc.collection.objects.link(ob); a,b,c=sx/2,sz/2,sy/2
    v=[(i*a,j*b,k*c) for k in (-1,1) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]; me.from_pydata(v,[],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]); ob.location=(x,-z,y); ob.rotation_euler.z=math.radians(rot); fin(ob,mat,bev,seg); G[g].append(ob); return ob
def cy(g,x,y,z,r,h,mat,axis='y',r2=None,sides=24,bev=.008):
    bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=r,radius2=r if r2 is None else r2,depth=h,location=(x,-z,y),rotation={'y':(0,0,0),'x':(0,math.pi/2,0),'z':(math.pi/2,0,0)}[axis]); ob=bpy.context.object; fin(ob,mat,bev,2); G[g].append(ob); return ob
def to(g,x,y,z,R,r,mat,axis='y',tilt=(0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=32,minor_segments=12,major_radius=R,minor_radius=r,location=(x,-z,y),rotation={'y':(math.radians(tilt[0]),math.radians(tilt[1]),0),'x':(0,math.pi/2,0),'z':(math.pi/2,0,0)}[axis]); ob=bpy.context.object; ob.data.materials.append(mat); [setattr(p,'use_smooth',True) for p in ob.data.polygons]; G[g].append(ob); return ob
def wallmat():      # painted block: bone over bottle green, peeling, water stains, soot near the floor
    m=M('wall'); sep=m.n('ShaderNodeSeparateXYZ'); gp=m.n('ShaderNodeNewGeometry'); m.l(gp.outputs['Position'],sep.inputs[0]); z=sep.outputs['Z']
    br=m.n('ShaderNodeTexBrick'); br.inputs['Scale'].default_value=1; br.inputs['Brick Width'].default_value=.42; br.inputs['Row Height'].default_value=.21; br.inputs['Mortar Size'].default_value=.011; br.inputs['Mortar Smooth'].default_value=.6; br.offset=.5
    cm=m.n('ShaderNodeCombineXYZ'); m.l(m.math('ADD',sep.outputs['X'],sep.outputs['Y']),cm.inputs[0]); m.l(z,cm.inputs[1]); m.l(cm.outputs[0],br.inputs['Vector']); mort=br.outputs['Fac']
    low=m.ramp(z,.2000,.2001); zz=m.math('DIVIDE',z,7.0); low=m.ramp(m.math('ADD',zz,m.math('MULTIPLY',m.noise(3,4,.5),.004)),.2285,.2300)
    a=m.mix(low,C('3f5a4c'),C('a59a7e')); a=m.mix(m.ramp(m.noise(1.1,7,.65,seed=2),.35,.7),a,m.mix(low,C('2a3d34'),C('7d7159')))
    peel=m.ramp(m.noise(2.1,12,.76,seed=4),.555,.57); a=m.mix(peel,a,m.mix(m.ramp(m.noise(12,5,.6),.4,.6),C('6f675a'),C('8a7c68')))
    drip=m.ramp(m.noise(1.5,7,.6,(3.2,3.2,.28),6),.55,.8); a=m.mix(m.math('MULTIPLY',drip,.85),a,C('3a2113'))
    a=m.mix(m.math('MULTIPLY',m.ramp(m.math('ADD',zz,m.math('MULTIPLY',m.noise(2,5,.6),.06)),.16,.02),.85),a,C('15120e')); a=m.mix(m.math('MULTIPLY',mort,.45),a,C('2a251d')); a=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.35),.15,.85),.7),a,C('0e0b08'))
    m.l(a,m.p.inputs['Base Color']); m.p.inputs['Roughness'].default_value=.78; m.bump(m.math('SUBTRACT',m.math('MULTIPLY',m.noise(20,4,.6),.2),m.math('ADD',mort,m.math('MULTIPLY',peel,.3))),.5,.02); return m.m
def floormat():      # sealed concrete, oil, tire marks, cracks
    m=M('floor'); a=m.mix(m.ramp(m.noise(.55,9,.66),.3,.7),C('6b655b'),C('464139')); a=m.mix(m.math('MULTIPLY',m.ramp(m.noise(6,8,.7,seed=3),.4,.7),.35),a,C('8c8475'))
    oil=m.ramp(m.noise(.8,5,.55,seed=9),.60,.68); a=m.mix(m.math('MULTIPLY',oil,.85),a,C('14110e'))
    vo=m.n('ShaderNodeTexVoronoi',feature='DISTANCE_TO_EDGE'); vo.inputs['Scale'].default_value=.42; mx=m.n('ShaderNodeMix',data_type='VECTOR'); mx.inputs[0].default_value=.16; m.l(m.tc.outputs['Object'],mx.inputs[4]); nn=m.n('ShaderNodeTexNoise'); nn.inputs['Scale'].default_value=2.5; nn.inputs['Detail'].default_value=8; m.l(m.tc.outputs['Object'],nn.inputs['Vector']); m.l(nn.outputs['Color'],mx.inputs[5]); m.l(mx.outputs[1],vo.inputs['Vector'])
    cr=m.ramp(vo.outputs['Distance'],.010,.0); cr=m.math('MULTIPLY',cr,m.ramp(m.noise(.7,2,.5,seed=12),.5,.55)); a=m.mix(cr,a,C('0c0a08')); a=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.5),.15,.9),.6),a,C('0c0a08'))
    m.l(a,m.p.inputs['Base Color']); r=m.math('SUBTRACT',.62,m.math('MULTIPLY',oil,.40)); m.l(r,m.p.inputs['Roughness']); m.bump(m.math('SUBTRACT',m.math('MULTIPLY',m.noise(9,8,.7),.3),cr),.3,.02); return m.m
wall=wallmat(); floor=floormat(); ST=steel('st','6f7371',.5,.45,False); BL=flat('black','1b1a18',.6,.3,4); WD=wood('wd','7a5230',2,(1.2,9,9)); WC=wood('wc','9a7444',7,(9,1.2,9)); RE=enamel('re','8b1c11',.7,seed=2); GR=enamel('gr','2c4a3c',.7,seed=6); YE=enamel('ye','b98a1c',.8,seed=7); BU=enamel('bu','24425c',.7,seed=8); RU=steel('ru','6b4a34',4,.7,False,9); RB=flat('rb','141312',.75,.25,5,bump=.3); CARD=flat('cardb','7c6242',.9,.3,3); GRN=flat('olive','4a4e30',.8,.35,3); TAN=flat('tan','8a7a56',.85,.3,3)
RIB=enamel('rib','77746a',.9,.5,seed=13,under='6a4630')
# shell
bx('f',0,-.05,(S_-N)/2,E_+W_,.1,N+S_,floor,0,0)
bx('n',0,3.1,-N-.1,E_+W_,6.2,.2,wall,0,0); bx('s',0,3.1,S_+.1,E_+W_,6.2,.2,wall,0,0); bx('w',-W_-.1,3.1,(S_-N)/2,.2,6.2,N+S_,wall,0,0); bx('e',E_+.1,3.1,(S_-N)/2,.2,6.2,N+S_,wall,0,0)
bx('o',0,6.1,(S_-N)/2,E_+W_,.08,N+S_,RIB,0,0)
for i in range(44): bx('o',-W_+.12+i*.25,6.04,(S_-N)/2,.07,.05,N+S_,RIB,0,.01,1)
for z in (-3.6,-.9,1.8,4.5):
    bx('o',0,5.05,z,E_+W_,.14,.1,RU); bx('o',0,5.85,z,E_+W_,.1,.1,RU)
    for i in range(14): bx('o',-W_+.4+i*.78,5.45,z,.05,.92,.05,RU,0,.006,1).rotation_euler.y=math.radians(40 if i%2 else -40)
# bay lines
LN=flat('line','a8822c',.85,.5,2.2)
for x in (-2.0,2.0): bx('f',x,.002,.6,.09,.006,7.6,LN,0,0)
# north: roll-up door, frame, sign board
dx=0.0; bx('n',dx,1.75,-N+.02,4.0,3.5,.04,BL,0,0)
for i in range(23): bx('n',dx,.10+i*.152,-N+.09,3.96,.135,.05,RIB,0,.03,3)
bx('n',dx,.06,-N+.13,4.0,.12,.07,RB)
for s in (-1,1): bx('n',dx+s*2.1,1.85,-N+.1,.2,3.7,.2,ST); [bx('n',dx+s*2.1,.25+k*.34,-N+.21,.21,.15,.02,YE if k%2 else BL,0,0) for k in range(4)]
bx('n',dx,3.78,-N+.22,4.5,.42,.46,ST); bx('n',dx,4.50,-N+.09,3.9,.92,.07,ST); bx('n',dx,4.50,-N+.13,3.78,.80,.03,BU,0,.004)
for s in (-1.3,0,1.3): cy('n',dx+s,5.14,-N+.45,.09,.16,GR,'y',.16); bx('n',dx+s,5.2,-N+.25,.03,.03,.45,ST)
bx('n',3.4,1.45,-N+.1,.42,.6,.16,ST); bx('n',3.4,3.4,-N+.06,.04,3.4,.04,ST); bx('n',3.4,1.5,-N+.2,.12,.16,.06,RE)      # breaker box
# west: the bench, pegboard, tool chest, jars, vise, lamp
z0=.4; bx('w',-W_+.42,.93,z0,.84,.09,3.4,WD); [bx('w',-W_+.42,.45,z0+k,.78,.88,.09,ST) for k in (-1.62,0,1.62)]; bx('w',-W_+.42,.28,z0,.74,.05,3.2,ST)
PG=M('pg'); gp=PG.n('ShaderNodeNewGeometry'); sp=PG.n('ShaderNodeSeparateXYZ'); PG.l(gp.outputs['Position'],sp.inputs[0]); fr=lambda v:PG.math('SUBTRACT',PG.math('FRACT',PG.math('MULTIPLY',v,12.0)),.5); u,v=fr(sp.outputs['Y']),fr(sp.outputs['Z']); d=PG.math('SQRT',PG.math('ADD',PG.math('MULTIPLY',u,u),PG.math('MULTIPLY',v,v))); hole=PG.ramp(d,.17,.15)
b=PG.mix(PG.ramp(PG.noise(1.4,6,.6),.3,.7),C('8a6236'),C('5c3f22')); b=PG.mix(hole,b,C('0a0705')); PG.l(b,PG.p.inputs['Base Color']); PG.p.inputs['Roughness'].default_value=.75
bx('w',-W_+.05,2.05,z0,.04,1.75,3.4,PG.m,0,.004); px=-W_+.10
for i in range(7):      # wrenches, biggest to smallest
    h=.62-.055*i; zz=z0-1.5+i*.19; bx('w',px,2.75-h/2,zz,.02,h,.045,ST); to('w',px,2.75,zz,.045,.016,ST,'x'); to('w',px,2.75-h,zz,.04,.015,ST,'x')
for i in range(4): zz=z0+.05+i*.26; bx('w',px,2.36,zz,.035,.44,.04,WC); bx('w',px,2.60,zz,.07,.09,.21,ST)
for i in range(5): zz=z0-1.45+i*.17; bx('w',px,1.83,zz,.03,.17,.04,RE if i%2 else YE); bx('w',px,1.64,zz,.014,.22,.014,ST)
to('w',px+.02,1.85,z0+.15,.22,.028,RB,'x'); to('w',px+.05,1.83,z0+.18,.19,.026,RB,'x'); bx('w',px,1.9,z0+.75,.02,.36,.16,ST); bx('w',px,2.14,z0+.75,.04,.16,.07,WC); to('w',px,2.35,z0+1.35,.2,.02,ST,'x')
bx('w',-W_+.42,1.18,z0-1.15,.46,.40,.74,RE); [bx('w',-W_+.66,1.06+k*.12,z0-1.15,.02,.10,.68,RE) for k in range(3)]; [bx('w',-W_+.68,1.06+k*.12,z0-1.15,.03,.02,.3,ST) for k in range(3)]
bx('w',-W_+.5,1.06,z0+.15,.3,.16,.16,BU); bx('w',-W_+.6,1.17,z0+.15,.34,.10,.12,BU); cy('w',-W_+.8,1.12,z0+.15,.018,.3,ST,'z')
for i in range(7): cy('w',-W_+.2,1.07+.02*(i%3),z0+.55+i*.15,.055,.18+.04*(i%3),[TAN,GRN,YE,CARD,RE,BU,GR][i])
bx('w',-W_+.42,.50,z0-.8,.6,.36,.9,GRN); bx('w',-W_+.42,.46,z0+.75,.55,.30,.8,WC); bx('w',-W_+.42,.74,z0+.65,.45,.22,.5,CARD)
cy('w',-W_+.55,2.95,z0,.26,.2,GR,'y',.08); bx('w',-W_+.28,3.05,z0,.55,.03,.03,ST)
# west, further back: rolling chest and hoist with an engine
bx('w',-W_+.5,.72,3.2,.62,1.2,1.0,RE); [bx('w',-W_+.82,.32+k*.2,3.2,.03,.17,.92,RE) for k in range(5)]; [bx('w',-W_+.85,.35+k*.2,3.2,.03,.025,.5,ST) for k in range(5)]; [cy('w',-W_+.3+a,.07,3.2+b_,.07,.05,RB,'x') for a in (0,.4) for b_ in (-.4,.4)]
for i in range(5): to('w',-W_+.62,.14+i*.235,5.2,.25,.115,RB,'y',(random.uniform(-3,3),random.uniform(-3,3)))
for i in range(3): to('w',-W_+1.35,.14+i*.235,5.75,.25,.115,RB)
for a,b_,m in ((-W_+.45,-2.6,BU),(-W_+.45,-3.35,RU),(-W_+1.12,-3.2,GRN)): cy('w',a,.46,b_,.30,.9,m,'y',None,32); [to('w',a,y,b_,.302,.014,m) for y in (.30,.62,.9)]
# south: racking with stock, crates
for y in (.12,1.0,1.9,2.8): bx('s',-.6,y,S_-.4,6.6,.06,.62,ST)
for x in (-3.85,-1.65,.55,2.65): [bx('s',x,1.5,S_-.4+d_,.07,3.0,.07,ST) for d_ in (-.28,.28)]
for lvl,y in enumerate((.15,1.03,1.93,2.83)):
    x=-3.6
    while x<2.2:
        w=random.uniform(.34,.75); h=random.uniform(.28,.66); bx('s',x+w/2,y+h/2,S_-.4+random.uniform(-.05,.04),w,h,random.uniform(.36,.5),random.choice([CARD,CARD,TAN,WC,GRN,RE,BU,GR]),random.uniform(-5,5)); x+=w+random.uniform(.03,.22)
for x,y,r in ((3.7,.4,8),(4.55,.4,-6),(4.05,1.2,14)): bx('s',x,y,S_-.75,.8,.78,.78,WC,r); [bx('s',x,y+k,S_-.75,.84,.09,.82,WD,r) for k in (-.3,.3)]
# east: windows high up, gas pump, posters
for z in (-2.6,.4,3.4):
    bx('e',E_-.02,3.6,z,.06,1.5,2.2,ST); gl=M('glass'); gl.p.inputs['Base Color'].default_value=(.02,.03,.045,1); gl.p.inputs['Emission Color'].default_value=(.20,.30,.46,1); gl.p.inputs['Emission Strength'].default_value=.45; bx('e',E_-.05,3.6,z,.05,1.36,2.06,gl.m,0,0); [bx('e',E_-.09,3.6,z+k,.04,1.4,.04,ST) for k in (-.5,0,.5)]; bx('e',E_-.09,3.6,z,.04,.04,2.1,ST)
bx('e',E_-.45,.85,-3.9,.55,1.6,.7,RE); bx('e',E_-.74,1.2,-3.9,.03,.5,.5,TAN); cy('e',E_-.45,1.85,-3.9,.22,.14,TAN,'x')
bx('e',E_-.3,.45,1.4,.5,.9,1.6,WC,2); bx('e',E_-.3,1.15,1.1,.45,.5,.7,CARD,-4); bx('e',E_-.35,.35,3.6,.6,.7,.9,GRN,5)
# hanging lamps over the bay
for x,z in ((0,-1.2),(0,2.6)): cy('o',x,4.95,z,.012,1.9,BL); cy('o',x,4.02,z,.40,.26,GR,'y',.09,36); BB=M('bulb'); BB.p.inputs['Emission Color'].default_value=(1,.74,.42,1); BB.p.inputs['Emission Strength'].default_value=9; cy('o',x,3.89,z,.17,.03,BB.m,'y',None,24,0)
def area(x,y,z,tx,ty,tz,size,e,col,kind='AREA',ang=None):
    l=bpy.data.lights.new('l',kind); l.energy=e; l.color=col
    if kind=='AREA': l.size=size
    else: l.shadow_soft_size=size; l.spot_size=math.radians(ang); l.spot_blend=.6
    o=bpy.data.objects.new('l',l); sc.collection.objects.link(o); o.location=(x,-z,y); o.rotation_euler=(Vector((tx,-tz,ty))-Vector((x,-z,y))).to_track_quat('-Z','Y').to_euler()
warm=(1,.73,.44)
for z in (-1.2,2.6): area(0,3.86,z,0,0,z,.22,1500,warm,'SPOT',150)
area(-W_+.6,2.83,z0,-W_+.45,.9,z0,.14,330,(1,.78,.5),'SPOT',135)
for s in (-1.3,0,1.3): area(dx+s,5.04,-N+.45,dx+s,4.3,-N+.15,.06,130,warm,'SPOT',125)
for z in (-2.6,.4,3.4): area(E_-.15,3.6,z,0,1.2,z+.3,1.5,120,(.50,.68,1))
area(0,5.7,1.2,0,0,1.2,6.0,105,(1,.80,.58)); area(3.5,4.6,6.5,-2,1,-2,2.5,95,(1,.82,.62))
wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; wd.node_tree.nodes['Background'].inputs[0].default_value=(.10,.085,.07,1) if 'Background' in wd.node_tree.nodes else None; wd.node_tree.nodes['Background'].inputs[1].default_value=.55
# the car itself, only to throw its shadow
if MODE!='nocar':
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/home/claude/cross-county-courier-z/assets/cars/muscle/road_runner_z.glb'); new=[o for o in bpy.data.objects if o not in before]
    import json; hid=set(json.load(open('/home/claude/cross-county-courier-z/assets/cars/muscle/car_rig.json'))['hidden'])
    def is_h(o):
        while o:
            if o.name.split('.')[0] in hid: return True
            o=o.parent
        return False
    for o in new:
        if o.type=='MESH' and is_h(o): o.hide_render=True
    rt=[o for o in new if o.parent is None]
    piv=bpy.data.objects.new('piv',None); sc.collection.objects.link(piv)
    for o in rt: o.parent=piv
    piv.rotation_euler.z=math.radians(90)      # car +x forward -> game -z = blender +Y
    piv.location.z=0.0
print('objects',len(bpy.data.objects),'tris',sum(len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH'),time.time()-T0)
if MODE in('look','nocar'):
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); sc.camera=co; c.angle=math.radians(44); c.sensor_fit='HORIZONTAL'
    for nm,(x,y,z,tx_,ty_,tz_),hide in (('look1',(6.0,2.7,7.6,-.2,1.3,.2),'se'),('look2',(4.2,1.9,-6.6,-.2,1.2,0),'ne')):
        co.location=(x,-z,y); co.rotation_euler=(Vector((tx_,-tz_,ty_))-Vector((x,-z,y))).to_track_quat('-Z','Y').to_euler()
        for k in 'nsweo':
            for o in G[k]: o.visible_camera=k not in hide
        sc.render.resolution_x=300; sc.render.resolution_y=308; sc.cycles.samples=24; sc.cycles.use_denoising=True; render(nm); print(nm,time.time()-T0)

if MODE=='bake':
    import numpy as np
    sc.render.bake.margin=6; sc.render.bake.use_clear=True; sc.cycles.use_denoising=False
    SZ={'f':(2048,768),'n':(1536,640),'w':(2048,768),'s':(1536,512),'e':(1024,448),'o':(1024,448)}
    for g,(hi,lo) in SZ.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in G[g]:
            o.select_set(True); bpy.context.view_layer.objects.active=o
        bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); ob=bpy.context.object; ob.name='Room_'+{'f':'Floor','n':'North','s':'South','w':'West','e':'East','o':'Roof'}[g]
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)      # so object coordinates are the room's
        G[g]=[ob]
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.0025,area_weight=0.0,correct_aspect=True,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
        out={}
        for kind,size,spp in (('col',hi,4),('emit',lo,1),('light',lo,56)):
            im=bpy.data.images.new(g+kind,size,size,float_buffer=True); im.colorspace_settings.name='Linear Rec.709' if True else 'sRGB'
            for mt in ob.data.materials:
                nt=mt.node_tree; nd=nt.nodes.get('BAKE') or nt.nodes.new('ShaderNodeTexImage'); nd.name='BAKE'; nd.image=im; nt.nodes.active=nd; nd.select=True
            sc.cycles.samples=spp; b=sc.render.bake
            if kind=='col': b.use_pass_direct=False; b.use_pass_indirect=False; b.use_pass_color=True; bpy.ops.object.bake(type='DIFFUSE')
            elif kind=='emit': bpy.ops.object.bake(type='EMIT')
            else: b.use_pass_direct=True; b.use_pass_indirect=True; b.use_pass_color=False; bpy.ops.object.bake(type='DIFFUSE')
            a=np.empty(size*size*4,dtype=np.float32); im.pixels.foreach_get(a); out[kind]=a.reshape(size,size,4)[::-1,:,:].copy()
        np.savez('/home/claude/w/bl/bake_%s.npz'%g,**out); print('baked',g,time.time()-T0,flush=True)
        ob.data.materials.clear(); mt=bpy.data.materials.new('Baked_'+g); ob.data.materials.append(mt)
    bpy.ops.object.select_all(action='DESELECT')
    for g in G: G[g][0].select_set(True)
    bpy.ops.export_scene.gltf(filepath='/home/claude/w/bl/room.glb',use_selection=True,export_apply=True,export_yup=True); print('exported')

if MODE=='pano':      # what the car reflects
    for o in list(bpy.data.objects):
        if o.name=='piv' or (o.parent and True): o.hide_render=True
    c=bpy.data.cameras.new('c'); c.type='PANO'; c.panorama_type='EQUIRECTANGULAR'; co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); sc.camera=co; co.location=(0,0,1.3); co.rotation_euler=(math.pi/2,0,0)
    sc.render.resolution_x=1024; sc.render.resolution_y=512; sc.cycles.samples=32; sc.cycles.use_denoising=True; render('pano'); print('pano',time.time()-T0)
