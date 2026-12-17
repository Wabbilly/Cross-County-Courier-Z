import sys; sys.path.insert(0,'/home/claude/w/bl'); sys.path.insert(0,'/home/claude/w')
from kit import *
import time; TT=time.time()
import geo; R=geo.R; P=geo.P; land=geo.land
X0,Y0,K=184,151,390/328; S=3; W,H=390,470; OY=120      # the map shows screen y 120 to 590
tx=lambda p:((p[0]-X0)*K,(p[1]-Y0)*K-OY)
from PIL import Image as PI, ImageDraw, ImageFilter
q=4; im=PI.new('L',(W*q,H*q),0); d=ImageDraw.Draw(im)
for r in R: d.line([tuple(v*q for v in tx(P(r['a']))),tuple(v*q for v in tx(P(r['b'])))],fill=255,width=int(3.4*q),joint='curve')
im.filter(ImageFilter.GaussianBlur(1.6)).save('out/m_roads.png')
im=PI.new('L',(W*q,H*q),0); d=ImageDraw.Draw(im)
for b in geo.M['borders']:
    pts=[tuple(v*q for v in tx(p)) for p in b]
    for i in range(len(pts)-1):
        (ax,ay),(bx_,by)=pts[i],pts[i+1]; L=math.hypot(bx_-ax,by-ay); n=max(1,int(L/(7*q)))
        for k in range(n):
            t=(k+.5)/n; x,y=ax+(bx_-ax)*t,ay+(by-ay)*t; d.ellipse([x-3.4,y-3.4,x+3.4,y+3.4],fill=255)
im.filter(ImageFilter.GaussianBlur(1)).save('out/m_borders.png')
def grooves(m,base):      # engraved roads and punched state lines, from the masks above
    tc=m.n('ShaderNodeNewGeometry'); mp=m.n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(100/W,100/H,1); mp.inputs['Location'].default_value=(0,1,0); m.l(tc.outputs['Position'],mp.inputs[0]); o=[]
    for f in ('m_roads','m_borders'):
        t=m.n('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/home/claude/w/bl/out/{f}.png'); t.image.colorspace_settings.name='Non-Color'; t.extension='CLIP'; m.l(mp.outputs[0],t.inputs[0]); o.append(t.outputs[0])
    g=m.math('MAXIMUM',o[0],m.math('MULTIPLY',o[1],.8)); return m.mix(m.math('MULTIPLY',g,.93),base,(.008,.006,.005,1)),g
def rustmat():
    m=M('rust'); a=m.mix(m.ramp(m.noise(1.1,10,.68,seed=2),.34,.66),C('4b2614'),C('7d4322')); a=m.mix(m.ramp(m.noise(4.2,11,.75,seed=5),.46,.62),a,C('2e160c')); a=m.mix(m.math('MULTIPLY',m.ramp(m.noise(11,9,.78,seed=7),.54,.66),.8),a,C('a8622f'))
    pa=m.ramp(m.noise(1.7,12,.8,seed=11),.60,.625); a=m.mix(pa,a,m.mix(m.ramp(m.noise(8,5,.6,seed=3),.3,.7),C('5d625c'),C('434741'))); a=m.mix(m.math('MULTIPLY',m.ramp(m.ao(.10),.1,.8),.8),a,C('0d0705'))
    a,g=grooves(m,a); m.l(a,m.p.inputs['Base Color']); m.l(m.math('SUBTRACT',.92,m.math('MULTIPLY',pa,.35)),m.p.inputs['Roughness'])
    h=m.math('ADD',m.math('MULTIPLY',m.noise(13,12,.8,seed=7),.5),m.math('MULTIPLY',pa,.35)); m.bump(m.math('SUBTRACT',h,m.math('MULTIPLY',g,1.3)),.8,.022); return m.m
def polmat():
    m=M('pol'); fine=m.noise(3,9,.72,(1,30,1),3); a=m.mix(m.ramp(m.noise(1.3,6,.62,seed=4),.3,.72),C('b9bdb9'),C('868b89')); a=m.mix(m.math('MULTIPLY',m.ramp(m.noise(2.6,11,.75,seed=8),.60,.67),.75),a,C('7a4424')); a,g=grooves(m,a); m.l(a,m.p.inputs['Base Color'])
    m.l(m.math('SUBTRACT',1.0,m.math('MULTIPLY',g,.9)),m.p.inputs['Metallic']); m.l(m.math('ADD',m.math('MULTIPLY',fine,.16),.24),m.p.inputs['Roughness']); m.bump(m.math('SUBTRACT',m.math('MULTIPLY',fine,.35),m.math('MULTIPLY',g,1.4)),.45,.02); return m.m
def dullmat():
    m=M('dull'); fine=m.noise(3,9,.72,(1,30,1),3); a=m.mix(m.ramp(m.noise(1.3,7,.65,seed=4),.3,.72),C('6d716f'),C('4a4e4d')); a=m.mix(m.ramp(m.noise(2.6,11,.75,seed=8),.55,.60),a,C('66391f')); a,g=grooves(m,a); m.l(a,m.p.inputs['Base Color']); m.p.inputs['Metallic'].default_value=.6; m.l(m.math('ADD',m.math('MULTIPLY',fine,.2),.42),m.p.inputs['Roughness']); m.bump(m.math('SUBTRACT',m.math('MULTIPLY',fine,.35),m.math('MULTIPLY',g,1.4)),.45,.02); return m.m
vb=box_=None
from shapely.geometry import box as sbox
clip=land.intersection(sbox(X0-14,Y0+OY/K-14,X0+342,Y0+(OY+H)/K+14)).simplify(.5)
geoms=[g for g in (clip.geoms if hasattr(clip,'geoms') else [clip]) if g.area>8]
for nm,mat in (('mapA_rust',rustmat),('mapA_dull',dullmat),('mapA_pol',polmat)):
    if len(sys.argv)>1 and nm not in sys.argv: continue
    reset(W,H,2,56,.4); box(-30,-30,W+60,H+60,-.2,-.13,enamel('sea','15191b',.6,.45,seed=31,under='3a3d3e'),0)
    mm=mat()
    for g in geoms: prism([tx(p) for p in list(g.exterior.coords)[:-1]],-.10,.0,mm,.012)
    render(nm); print(nm,time.time()-TT,flush=True)
