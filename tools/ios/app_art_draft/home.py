import sys;sys.path.insert(0,'/tmp/art')
import cv2,math,numpy as np,cairocffi as cairo
from fontTools.ttLib import TTFont
W=1320;IC=192
def sq(c,x,y,s,n=5.0):
    pts=[]
    for i in range(200):
        t=2*math.pi*i/200;ct,st=math.cos(t),math.sin(t);pts.append((x+s/2+s/2*math.copysign(abs(ct)**(2/n),ct),y+s/2+s/2*math.copysign(abs(st)**(2/n),st)))
    c.move_to(*pts[0]);[c.line_to(*p) for p in pts[1:]];c.close_path()
rgb=lambda h:tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
APPS=[('Tidewell','2fa8c9','wave'),('Loaf','e9a23b','loaf'),('Notch','f4f1ea','bars'),('Fernly','3f9d5a','leaf'),('Orbit','2b2f6b','ring'),('Pocket Fox','e8663c','tri'),('Dayglass','ffffff','dots'),('Tally','222831','plus'),('Lull','8d7be0','moon'),('Bricko','d9485f','grid'),('Harbor','1f6f8b','ring')]
def glyph(c,k,x,y,s,col):
    c.set_source_rgb(*col);u=s/10;c.set_line_width(u*1.1);c.set_line_cap(1);cx,cy=x+s/2,y+s/2
    if k=='wave':
        for j in(-1.5,.2,1.9):
            c.move_to(cx-3*u,cy+j*u);c.curve_to(cx-1.5*u,cy+(j-1.6)*u,cx+1.5*u,cy+(j+1.6)*u,cx+3*u,cy+j*u);c.stroke()
    elif k=='loaf':c.arc(cx,cy+.8*u,3*u,math.pi,0);c.line_to(cx+3*u,cy+2.4*u);c.line_to(cx-3*u,cy+2.4*u);c.close_path();c.fill()
    elif k=='bars':
        for i,h in enumerate((2,4,3)):c.rectangle(cx+(-2.6+2*i)*u,cy+(2.2-h)*u,1.2*u,h*u);c.fill()
    elif k=='leaf':c.move_to(cx-2.5*u,cy+2.5*u);c.curve_to(cx-3*u,cy-2*u,cx+1*u,cy-3*u,cx+2.8*u,cy-2.8*u);c.curve_to(cx+3*u,cy+1*u,cx+1*u,cy+3*u,cx-2.5*u,cy+2.5*u);c.fill()
    elif k=='ring':c.arc(cx,cy,2.5*u,0,7);c.stroke();c.arc(cx+2.2*u,cy-1.6*u,.9*u,0,7);c.fill()
    elif k=='tri':c.move_to(cx-3*u,cy-2.4*u);c.line_to(cx,cy+2.8*u);c.line_to(cx+3*u,cy-2.4*u);c.line_to(cx,cy-.8*u);c.close_path();c.fill()
    elif k=='dots':
        for i in range(8):c.arc(cx+2.5*u*math.cos(i*.785),cy+2.5*u*math.sin(i*.785),.6*u,0,7);c.fill()
    elif k=='plus':c.move_to(cx-2.4*u,cy);c.line_to(cx+2.4*u,cy);c.move_to(cx,cy-2.4*u);c.line_to(cx,cy+2.4*u);c.stroke()
    elif k=='moon':c.arc(cx,cy,2.8*u,.6,5.0);c.curve_to(cx-1.2*u,cy-1*u,cx-.6*u,cy+1.6*u,cx+2.3*u,cy+1.6*u);c.fill()
    elif k=='grid':
        for i in(-1,1):
            for j in(-1,1):c.rectangle(cx+i*1.5*u-1.15*u,cy+j*1.5*u-1.15*u,2.3*u,2.3*u);c.fill()
def screen(icon,wall,mode,H=1010,tint=None,name='Courier: Z',slot=5):
    s=cairo.ImageSurface(cairo.FORMAT_RGB24,W,H);c=cairo.Context(s)
    g=cairo.LinearGradient(0,0,W*.6,H)
    for i,h in enumerate(wall):g.add_color_stop_rgb(i/(len(wall)-1),*rgb(h))
    c.set_source(g);c.paint()
    dark=mode!='default' or sum(rgb(wall[0]))<1.4;tx=(1,1,1) if sum(rgb(wall[1]))<2.0 else (.1,.1,.12)
    gx=(W-4*IC)/5+8;x0=(W-4*IC-3*gx)/2
    c.select_font_face('Inter' ,0,0);c.set_font_size(35)
    ap=iter(APPS)
    for i in range(12):
        x=x0+(i%4)*(IC+gx);y=70+(i//4)*305
        if i==slot:
            im=cv2.resize(icon,(IC,IC),interpolation=cv2.INTER_AREA)
            if tint:
                t=np.array(rgb(tint)[::-1]);l=im.astype(np.float32)/255;im=(np.clip(l*t*1.05,0,1)*255).astype(np.uint8)
            b=np.dstack([im,np.full((IC,IC),255,np.uint8)]).copy();q=cairo.ImageSurface.create_for_data(bytearray(b.tobytes()),cairo.FORMAT_RGB24,IC,IC)
            c.save();sq(c,x,y,IC);c.clip();c.set_source_surface(q,x,y);c.paint();c.restore();n=name
        else:
            n,col,k=next(ap);r=rgb(col)
            if mode=='default':bgc,fg=r,((1,1,1) if sum(r)<2.2 else (.85,.32,.25))
            elif mode=='dark':bgc,fg=(.11,.11,.13),(tuple(min(1,v*1.15+.05) for v in r) if sum(r)>.9 else (.6,.65,.95))
            else:t=rgb(tint);bgc,fg=tuple(v*.12 for v in t),t
            sq(c,x,y,IC);c.set_source_rgb(*bgc);c.fill();glyph(c,k,x,y,IC,fg)
        c.set_source_rgb(*tx);e=c.text_extents(n);c.move_to(x+IC/2-e[2]/2-e[0],y+IC+48);c.show_text(n)
    return np.frombuffer(s.get_data(),np.uint8).reshape(H,W,4)[...,:3].copy()
LIGHT=['f6e7d8','dfe8f2','b9d3ea'];DARK=['12141c','1c2030','2a2338']
def label(img,t,h=70):
    s=cairo.ImageSurface(cairo.FORMAT_RGB24,img.shape[1],h);c=cairo.Context(s);c.set_source_rgb(.09,.09,.1);c.paint();c.set_source_rgb(.95,.95,.95);c.select_font_face('Inter',0,1);c.set_font_size(38);c.move_to(20,48);c.show_text(t)
    return np.vstack([np.frombuffer(s.get_data(),np.uint8).reshape(h,img.shape[1],4)[...,:3],img])
def sheet(n):
    r=lambda m='':cv2.imread(f'/tmp/art/icon_{n}{m}.png')
    a=[label(screen(r(),LIGHT,'default'),'Light wallpaper'),label(screen(r(),DARK,'default'),'Dark wallpaper'),label(screen(r('_dark'),DARK,'dark'),'Dark icons'),label(screen(r('_tinted'),DARK,'tint',tint='ffb060'),'Tinted icons')]
    gap=np.full((a[0].shape[0],20,3),23,np.uint8);g2=np.full((20,2*W+20,3),23,np.uint8)
    return np.vstack([np.hstack([a[0],gap,a[1]]),g2,np.hstack([a[2],gap,a[3]])])
if __name__=='__main__':
    names={'A':'Dusk run','B':'Poster','C':'Nose','D':'Z road'}
    ov=[]
    for n in 'ABCD':
        sh=sheet(n);H=sh.shape[0];big=cv2.imread(f'/tmp/art/icon_{n}.png');bar=np.full((H,1104,3),23,np.uint8);bar[110:1134,40:1064]=big
        sm=[(180,'Home'),(152,'iPad'),(120,'Search'),(87,'Settings'),(60,'60 px')];x=40
        for q,t in sm:
            bar[1240:1240+q,x:x+q]=cv2.resize(big,(q,q),interpolation=cv2.INTER_AREA);cv2.putText(bar,t,(x,1470),0,1.0,(230,230,230),2,cv2.LINE_AA);x+=q+70
        for i,m in enumerate(('_dark','_tinted')):bar[1560:2060,40+i*524:540+i*524]=cv2.resize(cv2.imread(f'/tmp/art/icon_{n}{m}.png'),(500,500),interpolation=cv2.INTER_AREA)
        bar[:70]=label(bar[:1],f'{n}. {names[n]}')[:70]
        cv2.imwrite(f'/tmp/art/icon-{n}-{names[n].replace(" ","-").lower()}.jpg',np.hstack([bar,sh]),[1,90])
        ov.append(label(cv2.resize(big,(900,900),interpolation=cv2.INTER_AREA),f'{n}. {names[n]}'))
    g=np.full((970,24,3),23,np.uint8);h=np.full((24,1824,3),23,np.uint8)
    cv2.imwrite('/tmp/art/icon-directions.jpg',np.vstack([np.hstack([ov[0],g,ov[1]]),h,np.hstack([ov[2],g,ov[3]])]),[1,92])
