import sys; sys.path.insert(0,'/home/claude/w/bl')
from kit import *
import time
T=time.time()
def screw(x,y,z,r=5.5,a=30):
    m=steel('scr','9a9c98',.1,.35,False,int(x+y)); dome(x,y,r,z,m,.45); b=box(x-r*.8,y-.8,r*1.6,1.6,z+.018,z+.034,flat('slot','0a0908',.9,.1),0); b.matrix_world=__import__('mathutils').Matrix.Translation((x/100,-y/100,0))@__import__('mathutils').Matrix.Rotation(math.radians(a),4,'Z')@__import__('mathutils').Matrix.Translation((-x/100,y/100,0))
which=sys.argv[1:]
def want(n): return not which or n in which
if want('header'):
    reset(390,134,3,64); st=steel('hd','8b8f8d',.35,.44,seed=11)
    box(-6,-30,402,158,-.1,.0,st,.03)
    # three gauge slots sunk into the plate: a dark well with a lip
    for i in range(3): box(24+i*119,108,106,12,-.0,.022,steel('lip','a5a8a4',0,.3,False,i),.01); box(26+i*119,110,102,8,.0,.0225,flat('well','0b0b0b',.9,.1),.0)
    for x,y,a in ((10,52,20),(380,52,70),(10,118,-35),(380,118,10)): screw(x,y,.0,4.6,a)
    render('header')
if want('rail'):
    reset(390,92,3,64); box(-8,6,406,120,-.12,.0,enamel('red','86190f',.8,seed=4),.035); box(-8,0,406,7,-.1,.03,steel('lip2','9da19e',.1,.34,seed=2),.012); render('rail')
for nm,cc,wr in (('hold_on','dccfa8',.9),('hold_off','5c5547',.9)):
    if want(nm): reset(90,48,4,64,.5); box(1,1,88,46,0,.04,steel('nk','a3a6a2' if nm=='hold_on' else '77797600'[:6],.1,.32,seed=6),.02); box(5.5,5.5,79,37,.02,.0415,flat('cd',cc,.9,.22,2.4,seed=3,bump=.05),.002); render(nm)
if want('btn'): reset(358,62,3,72,.5); box(2,2,354,58,-.1,.1,enamel('yel','e2a411',.8,.36,seed=9,under='57504a',er=.16),.06,5); render('btn')
if want('btn2'): reset(358,62,3,64,.5); box(2,2,354,58,-.1,.1,enamel('blk','2a2b2b',.8,.4,seed=19,under='8a8a86',er=.16),.06,5); render('btn2')
if want('plate'): reset(358,84,3,64); box(2,2,354,80,0,.04,steel('pl','8f9391',.3,.44,seed=21),.02); [screw(x,y,.04,4.4,a) for x,y,a in ((11,11,15),(347,11,80),(11,73,-20),(347,73,44))]; render('plate')
if want('spot'): reset(120,48,4,64,.5); box(1,1,118,46,0,.05,enamel('sp','1d1f1f',.9,.42,seed=25,under='8d8f8b'),.025); render('spot')
for k,(nm,ru,sd) in enumerate((('tagA',.45,5),('tagB',.75,8),('tagC',.55,14))):
    if want(nm):
        reset(114,236,4,64); w,h=114,236
        prism([(20,1),(94,1),(113,24),(113,235),(1,235),(1,24)],0,.035,steel('tg','a6aaa7',ru,.45,seed=sd),.012,[(57,17,7)]); tr=[(57+9.5*math.cos(a/30*math.tau),17+9.5*math.sin(a/30*math.tau)) for a in range(30)]
        prism(tr,.03,.05,steel('gr','b08a4a',0,.35,False),.008,[(57,17,6.6)]); render(nm)
if want('drawer'):
    reset(390,330,2,56); box(-20,-10,430,360,-.62,-.6,flat('ln','1a1917',.85,.3,4),0); rb=flat('rb','211f1c',.75,.35,4)
    for k in range(48): box(-20,3+k*7,430,3,-.6,-.57,rb,.006)
    box(-20,-6,430,12,-.6,.0,enamel('lip3','7c180f',.8,seed=33),.03); rod=steel('rod','a9aca8',.1,.25,False,3)
    bpy.ops.mesh.primitive_cylinder_add(radius=.028,depth=4.4,location=(1.95,-.40,-.12),rotation=(0,math.pi/2,0)); bpy.context.object.data.materials.append(rod); [setattr(p,'use_smooth',True) for p in bpy.context.object.data.polygons]
    render('drawer')
if want('flats'):
    reset(390,700,2,40); box(-20,-20,430,740,-.1,0,steel('mf','8f9492',.1,.44,seed=41),0); render('map_steel'); reset(390,700,2,40); box(-20,-20,430,740,-.1,0,steel('mr','6b4a34',4.0,.6,seed=44),0); render('map_rust')
print('T',time.time()-T)
