import sys; sys.path.insert(0,'/home/claude/w/bl')
src=open('/home/claude/w/bl/peg.py').read(); a=src.index("    W,H=390,214"); b=src.index("    had=set(bpy.data.objects)")
from kit import *
import textwrap; exec(textwrap.dedent(src[a:b]).replace('W,H=390,214; reset(W,H,3,72,.45)','W,H=475,238; reset(W,H,2,48,.45)').replace('430,260','540,300').replace('range(-1,12)','range(-1,14)').replace('range(-1,21)','range(-1,26)')); render('pegboard'); print('pegboard ok')
