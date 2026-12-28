# Every part with a model, cut out on its own under the same lamp: one grid render, split into sprites with a soft shadow.
import sys; sys.path.insert(0,'/home/claude/w/bl')
from kit import *
import time; T0=time.time()
from mathutils import Matrix
CW,CH=118,76
side=(0,1,.12); front=(1,0,.15); q=(.75,.55,.45); top=(.35,.35,1)
L=[('front_0',['Front_Stock'],front),*[('front_%d'%i,['Front_T%d'%i],front) for i in range(1,5)],
 ('plate_0',['Door_FL_Skin','Door_RL_Skin'],side),*[('plate_%d'%i,['Plate_T%d_DoorFL'%i,'Plate_T%d_DoorRL'%i],side) for i in range(1,5)],
 ('win_0',['Glass_df','Glass_dr'],side),*[('win_%d'%i,['Win_T%d_%d'%(i,k) for k in (4,5,6,7)],side) for i in range(1,4)],('win_4',['Win_T4_2','Win_T4_3'],side),
 ('roof_0',['Roof'],(.5,.35,.8)),*[('roof_%d'%i,['Roof_T%d'%i],(.5,.6,.55)) for i in range(1,5)],
 *[('engine_%d'%(i-1),['Engine_T%d'%i],(.8,.5,.6)) for i in range(1,5)],
 *[('wheels_%d'%i,['Rim%d_FL'%i,'Wheel_FL_TIRE'],(0.25,1,.05)) for i in range(3)],
 *[('tank_%d'%i,[n,n+'_QuarterRL'],(-.35,1,.2)) for i,n in enumerate(('Fuel_Stock','Fuel_BigTank','Fuel_Cell'))],
 ('handgun_1',['Driver_Handgun'],(0.05,1,.1)),('gloves_1',['Crew_Driver_ArmL_Hand_Gloved_Open'],(.6,.6,.6)),('shades_1',['Crew_Gunner_Sunglasses'],(1,.35,.2))]
COLS=6; ROWS=-(-len(L)//COLS); reset(CW*COLS,CH*ROWS,3,64,.6)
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
    if not g: miss.append(nm); continue
    z=Vector(view).normalized(); x=Vector((0,0,1)).cross(z).normalized(); y=z.cross(x); R=Matrix((x,y,z)).to_4x4()
    pts=[R@(o.matrix_world@v.co) for o in g for v in o.data.vertices]; lo=Vector([min(p[i] for p in pts) for i in range(3)]); hi=Vector([max(p[i] for p in pts) for i in range(3)]); mid=(lo+hi)/2
    s=min((CW-10)/100/(hi.x-lo.x),(CH-12)/100/(hi.y-lo.y)); A=Matrix.Translation((cx/100,-cy_/100,.6))@Matrix.Scale(s,4)@Matrix.Translation(-mid)@R
    for o in g:
        n=o.copy(); n.data=o.data.copy(); bpy.context.scene.collection.objects.link(n); n.parent=None; n.hide_render=False; n.matrix_world=A@o.matrix_world
for o in new: bpy.data.objects.remove(o)
print('missing',miss,len(L)); render('parts_grid')
import json; json.dump([l[0] for l in L],open('out/parts_grid.json','w')); print('parts',time.time()-T0,flush=True)
