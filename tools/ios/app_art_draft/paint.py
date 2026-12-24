import cv2, math, numpy as np, cairocffi as cairo
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
S=2048; ART='/tmp/art/'
ROOT='/home/claude/cross-county-courier-z/'
hx=lambda h:np.array([int(h[i:i+2],16) for i in (4,2,0)],np.float32)/255   # BGR
rgb=lambda h:tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
# ---- cairo helpers
def canvas(alpha=True):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S);c=cairo.Context(s);c.set_antialias(cairo.ANTIALIAS_BEST);return s,c
def arr(s):
    a=np.frombuffer(s.get_data(),np.uint8).reshape(S,S,4).astype(np.float32)/255;return a.copy()   # premultiplied bgra
def over(dst,src):  # premult src over opaque BGR dst
    return src[...,:3]+dst*(1-src[...,3:])
_f=TTFont(ROOT+'assets/fonts/saira-stencil-one-latin-400-normal.woff')
def glyph(c,ch,cx,cy,h,rot=0,sx=1.0,skew=0):
    gs=_f.getGlyphSet();p=DecomposingRecordingPen(gs);gs[_f.getBestCmap()[ord(ch)]].draw(p)
    pts=[q for op,a in p.value for q in a];xs=[q[0] for q in pts];ys=[q[1] for q in pts]
    x0,x1,y0,y1=min(xs),max(xs),min(ys),max(ys);k=h/(y1-y0)
    c.save();c.translate(cx,cy);c.rotate(math.radians(rot));c.transform(cairo.Matrix(1,0,skew,1,0,0));c.scale(k*sx,-k);c.translate(-(x0+x1)/2,-(y0+y1)/2)
    cur=(0,0)
    for op,a in p.value:
        if op=='moveTo':c.move_to(*a[0]);cur=a[0]
        elif op=='lineTo':c.line_to(*a[0]);cur=a[0]
        elif op=='curveTo':c.curve_to(*a[0],*a[1],*a[2]);cur=a[2]
        elif op=='qCurveTo':
            q=list(a);
            for i in range(len(q)-1):
                e=q[i+1] if i==len(q)-2 else ((q[i][0]+q[i+1][0])/2,(q[i][1]+q[i+1][1])/2);m=q[i]
                c.curve_to(cur[0]+2/3*(m[0]-cur[0]),cur[1]+2/3*(m[1]-cur[1]),e[0]+2/3*(m[0]-e[0]),e[1]+2/3*(m[1]-e[1]),*e);cur=e
        elif op=='closePath':c.close_path()
    c.restore()
def drips(c,cx,cy,list_,col):
    c.set_source_rgb(*rgb(col));c.set_line_cap(cairo.LINE_CAP_ROUND)
    for x,y,l,w in list_:
        c.set_line_width(w);c.move_to(x,y);c.line_to(x,y+l);c.stroke();c.arc(x,y+l,w*.62,0,7);c.fill()
def vgrad(stops):
    ys=[s[0]*S for s in stops];cols=np.array([hx(s[1]) for s in stops]);y=np.arange(S)
    g=np.stack([np.interp(y,ys,cols[:,i]) for i in range(3)],1).astype(np.float32);return np.repeat(g[:,None],S,1)
def blur(a,s):
    q=4 if s>12 else 1;b=cv2.resize(a,(S//q,S//q),interpolation=cv2.INTER_AREA) if q>1 else a
    b=cv2.GaussianBlur(b,(0,0),s/q);return cv2.resize(b,(S,S),interpolation=cv2.INTER_LINEAR) if q>1 else b
yy,xx=np.mgrid[0:S,0:S].astype(np.float32)
def disc(x,y,r,soft=2):return np.clip((r-np.hypot(xx-x*S,yy-y*S))/soft+.5,0,1)
# ---- the renders
def load(n,p):return cv2.imread(f'{ART}{n}_{p}.png',-1).astype(np.float32)/255
def warp(a,M,inter=cv2.INTER_LINEAR):return cv2.warpAffine(a,M,(S,S),flags=inter|cv2.WARP_INVERSE_MAP*0)
def place(scale,dx,dy,rot=0,flip=False):
    M=cv2.getRotationMatrix2D((S/2,S/2),rot,scale);M[0,2]+=dx*S;M[1,2]+=dy*S
    if flip:M=M@np.vstack([np.array([[-1,0,S],[0,1,0]],float),[0,0,1]])
    return M
def passes(n):
    d={p:load(n,p) for p in "beauty key rim flat id normal depth".split()}
    d['kind']=np.rint(d['id'][...,2]*255/16).astype(np.int32)*(d['id'][...,3]>.5)
    # the aerial is a hair: take it off
    m=(d['kind']>0).astype(np.uint8);o=cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((9,9),np.uint8));o=cv2.dilate(o,np.ones((5,5),np.uint8))&m
    d['kind']*=o;d['mask']=o.astype(np.float32);d['beauty'][...,3]*=cv2.dilate(o,np.ones((3,3),np.uint8))
    N=d['normal'][...,2::-1]*2-1;d['N']=N/np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-3)
    d['z']=d['depth'][...,1]*16
    return d
def edges(d,crease=.55,step=.10):
    k=d['kind'].astype(np.float32);N=d['N'];z=d['z']
    def df(a,s=2):
        gx=np.zeros(a.shape,np.float32);gx[:,s:]=np.abs(a[:,s:]-a[:,:-s]);gy=np.zeros(a.shape,np.float32);gy[s:]=np.abs(a[s:]-a[:-s]);return np.maximum(gx,gy)
    k=np.where(k==4,3,k) if False else k
    e=(df(k)>.5)|(df(z)>step)|((df(N).max(2)>crease)&(d['kind']!=11))
    e=e.astype(np.uint8)
    # drop specks
    n,l,st,_=cv2.connectedComponentsWithStats(e,connectivity=8);keep=st[:,4]>150;keep[0]=False
    return keep[l].astype(np.uint8)
def smooth(m,s=3.0):  # a mask with clean drawn edges
    b=cv2.GaussianBlur(m.astype(np.float32),(0,0),s);return np.clip((b-.5)*s*1.6+.5,0,1)
def fat(m,r):return cv2.dilate(m.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1)))
PAL={1:['123058','1f63a8','3390dc','9fdcfa'],2:['3a2430','a9643c','ffd796','fffaf0'],3:['120d14','120d14','1d1620','1d1620'],4:['ffd46a','ffeaa6','fffbe6','ffffff'],
5:['a04a10','e88a1c','ffb43c','ffd070'],6:['7a1410','c8321f','e8503a','ff8a70'],7:['b8a88a','efe3c4','fff6dc','ffffff'],8:['101a2c','16243c','16243c','2a4466'],
9:['140d12','281a20','4a3030','6a4640'],10:['0d090d','1c1418','2c2226','4a3c40'],11:['0d090d','241c22','4a4048','a89a94'],12:['0b080b','171114','2a2024','3c3034'],15:['0f1830','152040','1b2a50','2c4274'],13:['2a1810','6a3820','a05a34','d08a58']}
def toon(d,L1=(-.45,.65,.6),L2=(.8,.35,-.45),cuts=(.18,.62,.93),pal=PAL,shadow=True,smooth_s=3.0,lens=True):
    N=d['N'];l=np.array(L1,np.float32);l/=np.linalg.norm(l);r=np.array(L2,np.float32);r/=np.linalg.norm(r)
    lam=N@l;sh=(d['key'][...,1]>.25) if shadow else np.ones((S,S),bool)
    out=np.zeros((S,S,3),np.float32)
    for k,p in pal.items():
        m=d['kind']==k
        if not m.any():continue
        if k==2: v=N[...,1]*.5+.5+.12*lam          # chrome mirrors sky over ground
        else: v=np.where(sh,lam,np.minimum(lam,cuts[0]-.02+.0*lam)) if k==1 else lam
        cs=(.36,.52,.86) if k==2 else cuts
        col=np.broadcast_to(hx(p[0]),(S,S,3)).copy()
        for i,c in enumerate(cs):
            t=smooth((v>c)&m,smooth_s) if k in(1,2) else ((v>c)&m).astype(np.float32)
            col=col*(1-t[...,None])+hx(p[i+1])*t[...,None]
        out=np.where(m[...,None],col,out)
    for k in (11,13):      # their own colours, in four steps of light
        m=d['kind']==k;f=d['flat'][...,:3];st=np.select([lam>.93,lam>.62,lam>.1],[1.2,1.08,.92],.66)[...,None].astype(np.float32)
        q=np.floor(np.clip(f,0,1)*6+.5)/6 if k==11 else cv2.medianBlur((np.clip(f,0,1)*255).astype(np.uint8),41).astype(np.float32)/255*1.05;q=np.maximum(q,.13);out=np.where(m[...,None],np.clip(q*st,0,1),out)
    # grille bars and the vertex colours of the engine come from the car itself
    g=d['kind']==3;b=d['flat'][...,:3].mean(2);out[g]=np.where((b[g]>.22)[:,None],hx('6a5a60'),hx('120d14'))
    if lens:
        cs,_=cv2.findContours((d['kind']==4).astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE)
        for q in cs:
            if len(q)>60:
                e=cv2.fitEllipse(q);e=(e[0],(e[1][0]*1.04,e[1][1]*1.04),e[2]);t=np.zeros((S,S),np.uint8);cv2.ellipse(t,e,255,-1,cv2.LINE_AA);t=(t/255.)[...,None].astype(np.float32);out=out*(1-t)+hx('ffe9a4')*t
                e=((e[0][0]-e[1][0]*.06,e[0][1]-e[1][1]*.08),(e[1][0]*.62,e[1][1]*.62),e[2]);t=np.zeros((S,S),np.uint8);cv2.ellipse(t,e,255,-1,cv2.LINE_AA);t=(t/255.)[...,None].astype(np.float32);out=out*(1-t)+hx('fffdf0')*t
    return out
def shrink(img,n=1024):return cv2.resize(np.clip(img,0,1),(n,n),interpolation=cv2.INTER_AREA)
def save(n,img):cv2.imwrite(f'{ART}icon_{n}.png',(shrink(img)*255+.5).astype(np.uint8))
def zombie(n):
    a=load(n,'beauty');return a
def put(dst,src,M,tint=None,amt=1.0):
    s=src.copy();s[...,:3]*=s[...,3:]
    s=cv2.warpAffine(s,M,(S,S),flags=cv2.INTER_AREA)
    if tint is not None:s[...,:3]=s[...,:3]*(1-amt)+hx(tint)*s[...,3:]*amt
    return over(dst,s)
