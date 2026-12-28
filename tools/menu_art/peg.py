import sys; sys.path.insert(0,'/home/claude/w/bl')
from kit import *
import time; T=time.time()
from mathutils import Matrix
which=sys.argv[1:]
if not which or 'peg' in which:
    W,H=390,214; reset(W,H,3,72,.45)
    m=M('pb'); b=m.mix(m.ramp(m.noise(1.2,8,.65),.3,.7),C('8d683d'),C('5b4025')); b=m.mix(m.math('MULTIPLY',m.ramp(m.noise(2.2,10,.75,seed=4),.55,.7),.6),b,C('2d1d10')); b=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.16),.1,.85),.75),b,C('0d0805')); m.l(b,m.p.inputs['Base Color']); m.p.inputs['Roughness'].default_value=.6; m.bump(m.noise(22,5,.6),.12,.01)
    pb=box(-20,-20,430,260,-.08,0,m.m,0); cut=[]
    # holes: dark dimples with a lip
    hm=flat('hole','050403',.95,.1); lm=flat('hlip','6b4c2b',.6,.2)
    for j in range(-1,12):
        for i in range(-1,21): x,y=7+i*19.8,8+j*19.8; cyl(x,y,3.1,-.001,.0022,lm,0,None,18); cyl(x,y,2.5,-.0005,.0032,hm,0,None,18)
    had=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/home/claude/cross-county-courier-z/assets/cars/muscle/road_runner_z.glb'); bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o not in had]; objs=[o for o in new if o.type=='MESH']
    def anc(o,n):
        while o:
            if o.name.split('.')[0]==n: return True
            o=o.parent
        return False
    hook=steel('hook','a4a8a5',.2,.3,False,3); ink=M('ink'); k=ink.n('ShaderNodeBsdfTransparent'); mx=ink.n('ShaderNodeMixShader'); ink.l(ink.ramp(ink.noise(5,9,.75),.60,.72),mx.inputs[0]); ink.p.inputs['Base Color'].default_value=(.014,.011,.009,1); ink.p.inputs['Roughness'].default_value=.8; ink.l(ink.p.outputs[0],mx.inputs[1]); ink.l(k.outputs[0],mx.inputs[2]); ink.l(mx.outputs[0],ink.out.inputs[0])
    keep=[]
    for nm,cx,cy_,s,solid in (('Front_Stock',67,40,.50,1),('Front_T1',195,42,.50,1),('Front_T2',323,44,.50,1),('Front_T3',131,140,.50,0),('Front_T4',259,140,.50,0)):
        g=[o for o in objs if anc(o,nm)]; pts=[o.matrix_world@Vector(c) for o in g for c in o.bound_box]; lo=Vector([min(p[i] for p in pts) for i in range(3)]); hi=Vector([max(p[i] for p in pts) for i in range(3)]); mid=(lo+hi)/2
        # glTF came in as Blender axes: x forward, -y = gun side, z up
        sc_=s if hi.y-lo.y<2.05 else s*2.05/(hi.y-lo.y)
        B=Matrix.Translation((cx/100,-cy_/100,0))@Matrix(((0,1,0,0),(0,0,1,0),(1,0,0,0),(0,0,0,1)))
        tilt=Matrix.Rotation(math.radians(-20 if solid else 0),4,'Y')@Matrix.Rotation(math.radians(24 if solid else 0),4,'X')
        A=Matrix.Translation((cx/100,-cy_/100,0))@tilt@Matrix.Translation((-cx/100,cy_/100,0))@B@Matrix.Scale(sc_,4)@Matrix.Translation(-mid)
        for o in g:
            n=o.copy(); n.data=o.data.copy(); bpy.context.scene.collection.objects.link(n); n.parent=None; n.hide_render=False
            if solid: n.matrix_world=Matrix.Translation((0,0,.17+(hi.x-lo.x)*sc_*.5))@A@o.matrix_world
            else:
                n.matrix_world=Matrix.Translation((0,0,.006))@Matrix.Diagonal((1,1,.002,1))@A@o.matrix_world; n.data.materials.clear(); n.data.materials.append(ink.m)
            keep.append(n)
        if solid:
            hy=cy_-(hi.z-lo.z)*sc_*50*.9-4
            for dx in (-26,26):
                bpy.ops.mesh.primitive_cylinder_add(radius=.014,depth=.34,location=((cx+dx)/100,-hy/100,.16)); bpy.context.object.data.materials.append(hook)
                dome(cx+dx,hy,2.4,.33,hook,1)
    for o in new: bpy.data.objects.remove(o)
    render('peg'); print('peg',time.time()-T,flush=True)
if not which or 'chalk' in which:
    W,H=358,470; reset(W,H,2,64,.35); wd=wood('fr','7d5127',3,(9,1.2,9)); wh=wood('fr2','7d5127',4,(1.2,9,9))
    m=M('slate'); a=m.mix(m.ramp(m.noise(1.0,6,.6),.3,.72),C('27302d'),C('171d1b')); sw=m.ramp(m.noise(.9,7,.7,(1,3.2,1),5),.42,.75); a=m.mix(m.math('MULTIPLY',sw,.17),a,C('8d958f')); a=m.mix(m.math('MULTIPLY',m.ramp(m.noise(2.2,9,.8,(.6,5,1),8),.60,.70),.09),a,C('c9cec8')); a=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.2),.1,.8),.8),a,C('070908')); m.l(a,m.p.inputs['Base Color']); m.p.inputs['Roughness'].default_value=.72; m.bump(m.noise(40,4,.6),.1,.006)
    box(6,6,346,458,-.06,0,m.m,0); box(1,1,356,13,0,.13,wh,.02); box(1,456,356,13,0,.13,wh,.02); box(1,1,13,468,0,.12,wd,.02); box(344,1,13,468,0,.12,wd,.02)
    ch=flat('ch','e8e6dc',.9,.1,5); ob=cyl(290,457,3.2,.13,.42,ch); ob.rotation_euler=(0,math.pi/2,.06); ob.location=(2.9,-4.53,.17); render('chalkboard'); print('chalk',time.time()-T)
if not which or 'bits' in which:
    for nm,rr_,mt in (('nail',8,lambda:steel('na','c3c7c4',.0,.26,False,3)),('nail_dull',6,lambda:steel('nb','5a4a3e',2.2,.6,False,7))):
        reset(24,24,6,64,.6); dome(12,12,rr_,0,mt(),.5); render(nm)
    reset(40,40,6,64,.6); cyl(20,20,17,0,.06,steel('bc','b9bdba',.1,.3,False,4),.02); cyl(20,20,13.5,.055,.066,enamel('bi','141617',.2,.4,seed=3),0); render('stop'); reset(40,40,6,64,.6); cyl(20,20,17,0,.06,steel('bc','b9bdba',.1,.3,False,4),.02); cyl(20,20,13.5,.055,.066,enamel('bi','d99a10',.2,.35,seed=3),0); render('stop_next')
    import subprocess
