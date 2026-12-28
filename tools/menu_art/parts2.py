# Every part with a model, cut out on its own under the same lamp: one grid render, split into sprites with a soft shadow.
import sys; sys.path.insert(0,'/home/claude/w/bl')
from kit import *
import time; T0=time.time()
from mathutils import Matrix
CW,CH=118,76
side=(0,1,.12); front=(1,0,.15); q=(.75,.55,.45); top=(.35,.35,1)
L=[('handgun_1',['Driver_Handgun'],(1,0,.12)),('handgun_1b',['Driver_Handgun'],(-.2,0.3,1)),('tank_1',['Fuel_BigTank'],(-.35,1,.25))]
COLS=3; ROWS=-(-len(L)//COLS); reset(CW*COLS,CH*ROWS,3,64,.6)
had=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/home/claude/cross-county-courier-z/assets/cars/muscle/road_runner_z.glb'); bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o not in had]; objs=[o for o in new if o.type=='MESH']
base=lambda o:o.name.split('.')[0]
def anc(o,n):
    while o:
        if base(o)==n: return True
        o=o.parent
    return False
miss=[]
for k,(nm,nodes,view) in enumerate(L):
    cx,cy_=(k%COLS+.5)*CW,(k//COLS+.5)*CH; g=[]
    for n in nodes:
        if n=='Wheel_FL_TIRE': g+=[o for o in objs if base(o) in('Wheel_FL',) or (o.parent and base(o.parent)=='Wheel_FL' and not base(o).startswith('Rim'))]
        elif n=='Roof': g+=[o for o in objs if base(o)=='Roof']
        else: g+=[o for o in objs if anc(o,n)]
    g=list(dict.fromkeys(g))
    g=[o for o in g if not any(x in base(o) for x in ('Flash',))]
    if nm=='tank_1': g=[o for o in g if 'Quarter' not in base(o)]
    if not g: miss.append(nm); continue
    z=Vector(view).normalized(); x=Vector((0,0,1)).cross(z).normalized(); y=z.cross(x); R=Matrix((x,y,z)).to_4x4()
    pts=[R@(o.matrix_world@v.co) for o in g for v in o.data.vertices]; lo=Vector([min(p[i] for p in pts) for i in range(3)]); hi=Vector([max(p[i] for p in pts) for i in range(3)]); mid=(lo+hi)/2
    s=min((CW-10)/100/(hi.x-lo.x),(CH-12)/100/(hi.y-lo.y)); A=Matrix.Translation((cx/100,-cy_/100,.6))@Matrix.Scale(s,4)@Matrix.Translation(-mid)@R
    for o in g:
        n=o.copy(); n.data=o.data.copy(); bpy.context.scene.collection.objects.link(n); n.parent=None; n.hide_render=False; n.matrix_world=A@o.matrix_world
for o in new: bpy.data.objects.remove(o)
print('missing',miss,len(L)); render('parts_grid2')
import json; json.dump([l[0] for l in L],open('out/parts_grid2.json','w')); print('parts',time.time()-T0,flush=True)
