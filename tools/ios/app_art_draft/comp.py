import sys;sys.path.insert(0,'/tmp/art')
from paint import *
PAL[14]=['4a3a46','a8949a','ecd9c0','fffaf0']
OUT='140b12'
MODE=''
def night(img,k=.30,tone='10142a'):      # the dark look: the same picture, its background turned down
    if not MODE:return img
    g=img.mean(2,keepdims=True);return (img*.75+g*.25)*k+hx(tone)*.35
def zlayer(cx,cy,h,rot,fill,line,sx=1.05,join=cairo.LINE_JOIN_ROUND,drip=(),drop=None):
    s,c=canvas();c.set_line_join(join)
    if drop:glyph(c,'Z',(cx+drop[0])*S,(cy+drop[1])*S,h*S,rot,sx);c.set_source_rgb(*rgb(OUT));c.set_line_width(line*S);c.stroke_preserve();c.fill()
    glyph(c,'Z',cx*S,cy*S,h*S,rot,sx);c.set_source_rgb(*rgb(OUT));c.set_line_width(line*S);c.stroke()
    for w,col in ((line*.5*S,OUT),(0,fill)):
        for x,y,l,r in drip:
            c.set_source_rgb(*rgb(col));c.set_line_cap(cairo.LINE_CAP_ROUND);c.set_line_width((r*2)*S+w*1.3);c.move_to(x*S,y*S);c.line_to(x*S,(y+l)*S);c.stroke()
    glyph(c,'Z',cx*S,cy*S,h*S,rot,sx);c.set_source_rgb(*rgb(fill));c.fill()
    return arr(s)
def zed(n,M,fill='8fae5a',dark='56703a',ring=12,rot=0):      # a zombie, flat, two tones and an outline
    a=load(n,'beauty');m=a[...,3]>.5;b=a[...,:3].max(2);lit=smooth((b>.30)&m,3)[...,None]
    t=hx(dark)*(1-lit)+hx(fill)*lit;o=smooth(fat(m,ring),3);mm=smooth(m,2)[...,None];L=np.dstack([(t*mm+hx(OUT)*(1-mm))*o[...,None],o])
    return cv2.warpAffine(L,M,(S,S))
def A():
    d=passes('A')
    bg=vgrad([(0,'1d1733'),(.22,'4a2745'),(.40,'a5432f'),(.54,'f08a3a'),(.58,'ffc06a'),(1,'ffc06a')])
    sx,sy,sr=.52,.345,.335
    glow=np.exp(-(np.hypot(xx-sx*S,yy-sy*S)/(S*.42))**2)[...,None];bg=bg+(1-bg)*glow*hx('ff9a48')*.7
    sun=disc(sx,sy,sr*S,3)[...,None];t=np.clip((yy/S-(sy-sr))/(2*sr),0,1)[...,None]
    bg=bg*(1-sun)+(hx('fff0b8')*(1-t)+hx('ff9a3c')*t)*sun
    s,c=canvas();c.set_source_rgb(*rgb('5c2a34'));c.move_to(0,.66*S)
    for x,y in [(0,.52),(.07,.505),(.13,.52),(.19,.49),(.27,.49),(.31,.525),(.45,.535),(.6,.532),(.72,.52),(.78,.485),(.88,.48),(.92,.51),(1,.50)]:c.line_to(x*S,y*S)
    c.line_to(S,.66*S);c.fill()
    g=cairo.LinearGradient(0,.545*S,0,S);g.add_color_stop_rgb(0,*rgb('8a4a30'));g.add_color_stop_rgb(.35,*rgb('4a2a2a'));g.add_color_stop_rgb(1,*rgb('1c1018'))
    c.set_source(g);c.rectangle(0,.55*S,S,S);c.fill()
    g=cairo.LinearGradient(0,.55*S,0,S);g.add_color_stop_rgb(0,*rgb('7a4638'));g.add_color_stop_rgb(.4,*rgb('3a2a34'));g.add_color_stop_rgb(1,*rgb('191420'))
    c.set_source(g);c.move_to(.12*S,.55*S);c.line_to(.17*S,.55*S);c.line_to(1.6*S,S);c.line_to(-.1*S,S);c.fill()
    bg=over(bg,arr(s))
    sunny=(sun*.62) if MODE else 0;bg=night(bg)*(1-sunny)+bg*sunny*.9
    bg=over(bg,zlayer(.53,.275,.43,-5,'d2301c',.045))
    for n,k,x,y in [('Z7',.62,-.40,.045),('Z0',.66,.41,.06)]:
        bg=put(bg,load(n,'beauty'),place(k,x,y),'1d0f16',.94)
    M=place(1.10,-.005,.225)
    b=d['beauty'].copy();col,al=b[...,:3],b[...,3:];k=d['kind'];N=d['N']
    pl=k==7;col[pl]=hx('e9dcc0')*(.75+.25*N[pl][:,1:2])
    g=(k==8)|(k==15);col[g]=col[g]*.38+hx('16203c')*.5
    pm=k==1;lu=col[pm].mean(1,keepdims=True);col[pm]=col[pm]*.45+np.clip(lu*1.25,0,1)**1.15*hx('3f9df0')*1.15*.55
    col=np.clip((col-.42)*1.22+.45,0,1)
    fres=np.clip(1-N[...,2],0,1)**2*np.clip(N[...,1]+.1,0,1);col=col+fres[...,None]*hx('ffb060')*.40*((k!=4)&(k!=8)&(k!=15))[...,None]
    col[k==4]=np.maximum(col[k==4],hx('fff4d0'))
    car=np.dstack([np.clip(col,0,1),al])
    sil=cv2.warpAffine(d['mask'],M,(S,S));sh=blur(np.roll(sil,int(.035*S),0),26);sh=sh*np.clip((yy/S-.6)*5,0,1);bg=bg*(1-.85*sh[...,None])
    img=put(bg,car,M)
    lens=cv2.warpAffine((k==4).astype(np.float32),M,(S,S))
    gl=blur(lens,18)*1.0+blur(lens,55)*1.9;img=img+(1-img)*np.clip(gl,0,.92)[...,None]*hx('ffdf9a')
    v=np.clip((np.hypot(xx/S-.5,yy/S-.5)-.47)*1.1,0,.45)[...,None];return img*(1-v)
def toon_layer(d,M,thick=9,ring=26,ringcol=OUT,**kw):
    t=toon(d,**kw);e=fat(edges(d),thick//2);e=smooth(e,2.2)[...,None];t=t*(1-e)+hx(OUT)*e
    m=d['mask'];mm=smooth(m,2)[...,None];out=smooth(fat(m,ring),4);L=np.dstack([t*mm+hx(ringcol)*(1-mm),out]);L[...,:3]*=out[...,None]
    return cv2.warpAffine(L,M,(S,S),flags=cv2.INTER_LINEAR)
def B():
    d=passes('B')
    s,c=canvas();c.set_source_rgb(*rgb('d8371f'));c.paint();c.set_source_rgb(*rgb('f0672a'))
    for i in range(11):
        a=2*math.pi*i/11-.1;b=a+math.pi/11;c.move_to(.55*S,.62*S);c.line_to((.55+1.7*math.cos(a))*S,(.62+1.7*math.sin(a))*S);c.line_to((.55+1.7*math.cos(b))*S,(.62+1.7*math.sin(b))*S);c.close_path();c.fill()
    img=over(np.zeros((S,S,3),np.float32),arr(s))
    img=night(img,.26)
    img=over(img,zlayer(.55,.335,.56,-6,'ffe9bf',.05,sx=1.25,join=cairo.LINE_JOIN_MITER,drop=(.018,.018)))
    s,c=canvas();c.set_source_rgb(*rgb('2a1622'));c.move_to(0,.80*S);c.line_to(S,.74*S);c.line_to(S,S);c.line_to(0,S);c.fill();img=over(img,arr(s))
    img=over(img,toon_layer(d,place(1.07,.0,.21),7,22,L1=(-.42,.62,.66),shadow=False,cuts=(.12,.60,.955)))
    for n,k,x,y,r in [('Z7',1.6,-.36,.80,-10),('Z6',1.75,.20,.83,10)]: img=over(img,zed(n,place(k,x,y,r)))
    return img
def C():
    d=passes('C');img=vgrad([(0,'d8502c'),(.10,'ffa84a'),(.2,'ffd27a'),(1,'ffd27a')])
    img=night(img,.26);M=place(1.02,0,.045);k=d['kind']
    img=over(img,toon_layer(d,M,8,14,L1=(-.25,.75,.6),shadow=False))
    lens=cv2.warpAffine((k==4).astype(np.float32),M,(S,S));gl=np.clip(blur(lens,26)*.9+blur(lens,80)*1.5,0,.85)
    img=img+(1-img)*gl[...,None]*hx('ffd98a')
    for n,k,x,y,r in [('Z7',1.35,-.40,.76,-12),('Z6',1.6,.27,.80,14)]: img=over(img,zed(n,place(k,x,y,r)))
    return over(img,zlayer(.5,.625,.37,-6,'e0341d',.05,sx=1.12))
def D():
    d=passes('D');img=np.zeros((S,S,3),np.float32)+hx('e2602c')
    s,c=canvas();c.set_source_rgb(*rgb('cf4a24'))
    for x,y,r in [(.10,.50,.13),(.92,.50,.16)]:c.arc(x*S,y*S,r*S,0,7);c.fill()
    def road(w,col,dash=None,e=0):
        c.set_source_rgb(*rgb(col));c.set_line_width(w*S);c.set_line_join(cairo.LINE_JOIN_MITER);c.set_miter_limit(20);c.set_line_cap(cairo.LINE_CAP_BUTT);c.set_dash([v*S for v in dash] if dash else [])
        c.move_to((.09-e)*S,.195*S);c.line_to(.735*S,.195*S);c.line_to(.265*S,.805*S);c.line_to((.91+e)*S,.805*S);c.stroke()
    img=night(over(img,arr(s)),.22);s,c=canvas()
    road(.250,OUT,e=.024);road(.202,'ffe9bf');road(.166,'2c2434',e=-.018);road(.016,'ffb52e',(.055,.045),e=-.03)
    img=over(img,arr(s))
    M=place(.74,.035,.0,-7)
    # the headlights on the road
    s,c=canvas()
    g=cairo.RadialGradient(.27*S,.70*S,.02*S,.27*S,.70*S,.36*S);g.add_color_stop_rgba(0,1,.9,.6,.75);g.add_color_stop_rgba(1,1,.8,.4,0);c.set_source(g)
    c.move_to(.24*S,.58*S);c.line_to(.42*S,.72*S);c.line_to(.24*S,1.0*S);c.line_to(-.06*S,.80*S);c.fill();b=arr(s);img=over(img,cv2.GaussianBlur(b,(0,0),14))
    sil=cv2.warpAffine(fat(d['mask'],14).astype(np.float32),M,(S,S));sh=np.roll(sil,(int(.035*S),int(.03*S)),(0,1))[...,None];img=img*(1-.55*sh)
    for n,k,x,y,f in [('T0',.72,-.17,-.335,True)]: img=over(img,zed(n,place(k,x,y,0,f),'a9c768','5f7a3c',26))
    return over(img,toon_layer(d,M,9,24,L1=(-.3,.75,.55),shadow=False))
if __name__=='__main__':
    for n in sys.argv[1:]:
        MODE='';save(n,globals()[n]());MODE='dark';im=globals()[n]();save(n+'_dark',im)
        g=np.clip(im.max(2)*.6+im@np.array([.114,.587,.299],np.float32)*.55,0,1);g=np.clip((g-.10)*1.18,0,1);save(n+'_tinted',np.dstack([g]*3))
