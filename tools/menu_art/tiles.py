# Seamless steel for the map: the same three metals as maps.py without roads, plus the dark enamel of the sea.
import sys; sys.path.insert(0,'/home/claude/w/bl')
import re; src=open('/home/claude/w/bl/maps.py').read()
from kit import *
import time; TT=time.time()
exec(src[src.index('def rustmat'):src.index('vb=box_')].replace('a,g=grooves(m,a); ','g=0.0; '))
for nm,mat in (('tile_rust',rustmat),('tile_dull',dullmat),('tile_pol',polmat),('tile_sea',lambda:enamel('sea','15191b',.6,.45,seed=31,under='3a3d3e'))):
    if len(sys.argv)>1 and nm not in sys.argv: continue
    reset(440,440,2.4,36,.5); box(-60,-60,560,560,-.2,0,mat(),0); render(nm); print(nm,time.time()-TT,flush=True)
