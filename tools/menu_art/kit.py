import bpy, math, random, sys
from mathutils import Vector
def reset(w,h,S=3,samples=96,world=.35):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.cycles.device='CPU'
    sc.render.resolution_x=int(w*S); sc.render.resolution_y=int(h*S); sc.render.film_transparent=True; sc.view_settings.view_transform='Standard'; sc.render.image_settings.color_mode='RGBA'
    wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; nt=wd.node_tree; nt.nodes.clear()
    o=nt.nodes.new('ShaderNodeOutputWorld'); bg=nt.nodes.new('ShaderNodeBackground'); tc=nt.nodes.new('ShaderNodeTexCoord'); ns=nt.nodes.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=2.2
    cr=nt.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position=.38; cr.color_ramp.elements[0].color=(.05,.045,.04,1); cr.color_ramp.elements[1].position=.7; cr.color_ramp.elements[1].color=(1,.86,.68,1)
    nt.links.new(tc.outputs['Generated'],ns.inputs['Vector']); nt.links.new(ns.outputs['Fac'] if 'Fac' in ns.outputs else ns.outputs[0],cr.inputs[0]); nt.links.new(cr.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=world; nt.links.new(bg.outputs[0],o.inputs[0])
    # units: 1 blender unit = 100 pt. x right, y up, camera looks down -z
    c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=max(w,h)/100; co=bpy.data.objects.new('c',c); sc.collection.objects.link(co); co.location=(w/200,-h/200,10); sc.camera=co
    def area(loc,at,size,e,col):
        l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=size; l.color=col; ob=bpy.data.objects.new('l',l); sc.collection.objects.link(ob); ob.location=loc; ob.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    m=Vector((w/200,-h/200,0)); k=max(w,h)/390
    area(m+Vector((-1.6*k,3.6*k,4.2*k)),m,1.1*k,330*k*k,(1,.90,.76)); area(m+Vector((3.5*k,-1.5*k,3.4*k)),m,2.4*k,46*k*k,(.62,.76,1))
    return sc
class M:
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.m.use_nodes=True; s.t=s.m.node_tree; s.t.nodes.clear(); s.out=s.n('ShaderNodeOutputMaterial'); s.p=s.n('ShaderNodeBsdfPrincipled'); s.l(s.p.outputs[0],s.out.inputs[0]); s.tc=s.n('ShaderNodeTexCoord')
    def n(s,t,**k):
        x=s.t.nodes.new(t)
        for a,b in k.items(): setattr(x,a,b)
        return x
    def l(s,a,b): s.t.links.new(a,b)
    def noise(s,scale,detail=6,rough=.6,stretch=None,seed=0):
        x=s.n('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=scale; x.inputs['Detail'].default_value=detail; x.inputs['Roughness'].default_value=rough
        mp=s.n('ShaderNodeMapping'); mp.inputs['Location'].default_value=(seed*3.1,seed*1.7,seed*.9)
        if stretch: mp.inputs['Scale'].default_value=stretch
        s.l(s.tc.outputs['Object'],mp.inputs[0]); s.l(mp.outputs[0],x.inputs['Vector']); return x.outputs[0]
    def ramp(s,v,a,b,ca=(0,0,0,1),cb=(1,1,1,1)):
        if a>b: a,b,ca,cb=b,a,cb,ca
        r=s.n('ShaderNodeValToRGB'); e=r.color_ramp.elements; e[0].position=a; e[0].color=ca; e[1].position=b; e[1].color=cb; s.l(v,r.inputs[0]); return r.outputs[0]
    def math(s,op,a,b=None):
        x=s.n('ShaderNodeMath',operation=op)
        for i,v in enumerate((a,b)):
            if v is None: continue
            if isinstance(v,(int,float)): x.inputs[i].default_value=v
            else: s.l(v,x.inputs[i])
        return x.outputs[0]
    def mix(s,f,a,b):
        x=s.n('ShaderNodeMix',data_type='RGBA')
        for i,v in ((0,f),(6,a),(7,b)):
            if isinstance(v,(int,float)): x.inputs[i].default_value=v
            elif isinstance(v,tuple): x.inputs[i].default_value=v
            else: s.l(v,x.inputs[i])
        return x.outputs[2]
    def edge(s,rad=.03):      # 1 on worn edges
        b=s.n('ShaderNodeBevel'); b.samples=6; b.inputs['Radius'].default_value=rad; g=s.n('ShaderNodeNewGeometry'); d=s.n('ShaderNodeVectorMath',operation='DOT_PRODUCT'); s.l(b.outputs[0],d.inputs[0]); s.l(g.outputs['Normal'],d.inputs[1]); return s.ramp(s.math('SUBTRACT',1.0,d.outputs['Value']),.0,.035)
    def ao(s,dist=.12):
        a=s.n('ShaderNodeAmbientOcclusion'); a.samples=6; a.inputs['Distance'].default_value=dist; return s.math('SUBTRACT',1.0,a.outputs['AO'])
    def bump(s,h,strength=.2,dist=.01):
        b=s.n('ShaderNodeBump'); b.inputs['Strength'].default_value=strength; b.inputs['Distance'].default_value=dist; s.l(h,b.inputs['Height']); s.l(b.outputs[0],s.p.inputs['Normal'])
C=lambda h:tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in (0,2,4))+(1,)
METAL=1.0
def steel(name='steel',col='8d9190',rust=.0,rough=.42,brushed=True,seed=1):
    m=M(name); big=m.noise(1.1,4,.6,seed=seed); fine=m.noise(3.2,8,.7,(1,26,1) if brushed else None,seed+1); sm=m.noise(2.2,5,.65,seed=seed+2)
    base=m.mix(m.ramp(big,.3,.75),C(col),tuple(c*.62 for c in C(col)[:3])+(1,)); scr=m.ramp(m.noise(9,3,.5,(.5,40,1),seed+3),.70,.74); base=m.mix(m.math('MULTIPLY',scr,.35),base,(.85,.86,.86,1))
    gr=m.math('MULTIPLY',m.ramp(m.ao(.10),.12,.75),.85); base=m.mix(gr,base,(.035,.024,.017,1))
    met=METAL; r=m.math('ADD',m.math('MULTIPLY',sm,.34),rough-.14); r=m.math('ADD',r,m.math('MULTIPLY',fine,.10))
    if rust:
        rn=m.noise(2.6,9,.72,seed=seed+5); e=m.math('MULTIPLY',m.ao(.16),.35); mask=m.ramp(m.math('ADD',rn,m.math('ADD',e,rust*.2-.1)),.56,.64); rc=m.mix(m.ramp(m.noise(14,8,.7,seed=seed+6),.35,.65),C('4a2110'),C('a3582a')); base=m.mix(mask,base,rc)
        met=m.math('MULTIPLY',m.math('SUBTRACT',1.0,mask),METAL); r=m.math('MAXIMUM',r,m.math('MULTIPLY',mask,.9))
    m.l(base,m.p.inputs['Base Color']); 
    if rust: m.l(met,m.p.inputs['Metallic'])
    else: m.p.inputs['Metallic'].default_value=METAL
    m.l(r,m.p.inputs['Roughness']); m.bump(m.math('ADD',fine,m.math('MULTIPLY',big,1.5)),.10,.02); return m.m
def enamel(name,col,wear=.5,rough=.34,seed=3,under='6d6a66',er=.035):
    m=M(name); base=m.mix(m.ramp(m.noise(1.3,5,.6,seed=seed),.3,.75),C(col),tuple(c*.6 for c in C(col)[:3])+(1,))
    dirt=m.ramp(m.noise(1.9,8,.7,(1,.45,1),seed+1),.52,.78); base=m.mix(m.math('MULTIPLY',dirt,.38),base,(.06,.04,.028,1)); base=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.14),.10,.8),.9),base,(.02,.013,.01,1))
    n=m.noise(7,9,.72,seed=seed+2); e=m.edge(er); mask=m.ramp(m.math('ADD',m.math('MULTIPLY',e,.62*wear+.16),m.math('MULTIPLY',n,.62)),.60,.64)
    chips=m.ramp(m.noise(3.4,11,.8,seed=seed+4),.655+.05*(1-wear),.665+.05*(1-wear)); mask=m.math('MAXIMUM',mask,chips)
    rc=m.mix(m.ramp(m.noise(16,6,.7,seed=seed+7),.4,.62),C(under),C('5a2c16')); col2=m.mix(mask,base,rc); m.l(col2,m.p.inputs['Base Color'])
    m.l(m.math('MULTIPLY',mask,.55*METAL),m.p.inputs['Metallic']); m.l(m.math('ADD',m.math('MULTIPLY',m.noise(3,6,.7,seed=seed+9),.35),rough-.12),m.p.inputs['Roughness']); m.p.inputs['Coat Weight'].default_value=.25; m.p.inputs['Coat Roughness'].default_value=.22
    m.bump(m.math('SUBTRACT',m.math('MULTIPLY',m.noise(30,2,.5,seed=seed+8),.10),mask),.35,.012); return m.m
def flat(name,col,rough=.8,var=.35,scale=3,seed=0,metal=0,bump=.15):
    m=M(name); n=m.noise(scale,8,.65,seed=seed); b=m.mix(m.ramp(n,.3,.72),C(col),tuple(c*(1-var) for c in C(col)[:3])+(1,)); b=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.12),.1,.8),.8),b,(.012,.009,.007,1)); m.l(b,m.p.inputs['Base Color']); m.p.inputs['Roughness'].default_value=rough; m.p.inputs['Metallic'].default_value=metal; m.bump(m.noise(scale*9,5,.6,seed=seed+1),bump,.01); return m.m
def wood(name,col='8a5a30',seed=0,ax=(1,14,14)):
    m=M(name); n=m.noise(1.6,9,.62,ax,seed); f=m.noise(6,5,.6,(1,22,22),seed+1); b=m.mix(m.ramp(n,.32,.68),C(col),tuple(c*.32 for c in C(col)[:3])+(1,)); b=m.mix(m.math('MULTIPLY',m.ramp(f,.5,.7),.4),b,tuple(c*.25 for c in C(col)[:3])+(1,)); b=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.12),.1,.8),.85),b,(.012,.008,.005,1)); m.l(b,m.p.inputs['Base Color']); m.p.inputs['Roughness'].default_value=.62; m.bump(f,.3,.012); return m.m
def box(x,y,w,h,z0,z1,mat,bev=.02,seg=3):      # pt on screen; z in units
    me=bpy.data.meshes.new('b'); ob=bpy.data.objects.new('b',me); bpy.context.scene.collection.objects.link(ob)
    X,Y,W,H=x/100,-y/100,w/100,h/100; v=[(X+a*W,Y-b*H,z) for z in (z0,z1) for a,b in ((0,0),(1,0),(1,1),(0,1))]
    me.from_pydata(v,[],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]); me.update(); fin(ob,mat,bev,seg); return ob
def fin(ob,mat,bev,seg=3):
    import bmesh
    bm=bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    if bev: 
        md=ob.modifiers.new('bv','BEVEL'); md.width=bev; md.segments=seg; md.limit_method='ANGLE'
    ob.data.materials.append(mat)
    for p in ob.data.polygons: p.use_smooth=True
    ob.data.set_sharp_from_angle(angle=math.radians(40)) if hasattr(ob.data,'set_sharp_from_angle') else None
def prism(pts,z0,z1,mat,bev=.012,holes=()):      # extruded outline in pt, with round holes (x,y,r)
    cu=bpy.data.curves.new('c','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=(z1-z0)/2; cu.bevel_depth=bev; cu.bevel_resolution=2
    def sp(ps):
        s=cu.splines.new('POLY'); s.points.add(len(ps)-1); s.use_cyclic_u=True
        for i,(x,y) in enumerate(ps): s.points[i].co=(x/100,-y/100,0,1)
    sp(pts)
    for hx,hy,r in holes: sp([(hx+r*math.cos(a/28*math.tau),hy+r*math.sin(a/28*math.tau)) for a in range(28)])
    ob=bpy.data.objects.new('p',cu); ob.location.z=(z0+z1)/2; bpy.context.scene.collection.objects.link(ob); cu.materials.append(mat); return ob
def cyl(x,y,r,z0,z1,mat,bev=.01,r2=None,sides=40):
    bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=r/100,radius2=(r2 if r2 is not None else r)/100,depth=z1-z0,location=(x/100,-y/100,(z0+z1)/2)); ob=bpy.context.object; fin(ob,mat,bev); return ob
def dome(x,y,r,z,mat,fl=.55):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=r/100,location=(x/100,-y/100,z)); ob=bpy.context.object; ob.scale.z=fl; ob.data.materials.append(mat)
    for p in ob.data.polygons: p.use_smooth=True
    return ob
def rr(x,y,w,h,r,n=6):
    o=[]
    for cx,cy,a in ((x+w-r,y+r,-90),(x+w-r,y+h-r,0),(x+r,y+h-r,90),(x+r,y+r,180)): o+=[(cx+r*math.cos(math.radians(a+90*i/n)),cy+r*math.sin(math.radians(a+90*i/n))) for i in range(n+1)]
    return o
def render(name):
    bpy.context.scene.render.filepath=f'/home/claude/w/bl/out/{name}.png'; bpy.ops.render.render(write_still=True)
