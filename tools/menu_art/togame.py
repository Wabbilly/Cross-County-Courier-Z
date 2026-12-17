# Puts the menu art into the game: cut-outs, skins, seamless map metals.
import json,os,numpy as np,cv2
from PIL import Image, ImageOps
G='/home/claude/cross-county-courier-z/assets/ui/'; O='bl/out/'
for k,f in {'hdr':'header','rail':'rail','on':'hold_on','off':'hold_off','btn':'btn','plate':'plate','spot':'spot','tagA':'tagA','tagC':'tagC','drawer':'drawer','chalkb':'chalkboard','pegboard':'pegboard','stop':'stop','stopn':'stop_next','nail':'nail','naild':'nail_dull'}.items():
    i=Image.open(O+f+'.png')
    if k in('nail','naild'): i=i.crop(i.split()[3].point(lambda v:255 if v>20 else 0).getbbox())
    if k in('rail','pegboard'): i=i.convert('RGB')
    if k in('btn','plate','on','off','spot'): i=i.crop(i.split()[3].point(lambda v:255 if v>20 else 0).getbbox())
    i.save(G+k+'.webp',quality=90,method=6)
ImageOps.mirror(Image.open(O+'tagA.png')).save(G+'tagD.webp',quality=90,method=6)
CW,CH=354,228
def cut(grid,cols,name,k,out):
    g=Image.open(O+grid+'.png'); c=g.crop((k%cols*CW,k//cols*CH,(k%cols+1)*CW,(k//cols+1)*CH)); b=c.split()[3].point(lambda v:255 if v>8 else 0).getbbox()
    c=c.crop(b); c.thumbnail((330,200),Image.LANCZOS); c.save(G+'parts/'+out+'.webp',quality=88,method=6)
L=json.load(open(O+'parts_grid.json'))
for k,n in enumerate(L): cut('parts_grid',6,n,k,n)
cut('parts_grid2',3,'',2,'tank_1'); cut('parts_grid2',3,'',1,'handgun_1')
def seamless(n,S=1024,ov=160):
    a=cv2.imread(O+n+'.png')[:,:,:3].astype('float32')[8:-8,8:-8]; low=cv2.GaussianBlur(a,(0,0),130); a=a*(low.mean((0,1))/np.maximum(low,1)); a=a[:S+ov-0 if a.shape[0]>=S+ov else a.shape[0],:]
    h,w=a.shape[:2]; s=min(h,w)-ov; a=a[:s+ov,:s+ov]; t=np.linspace(0,1,ov)[:,None,None]; t=t*t*(3-2*t)
    r=a[:s].copy(); r[:ov]=a[:ov]*t+a[s:s+ov]*(1-t); t=t.transpose(1,0,2); q=r[:,:s].copy(); q[:,:ov]=r[:,:ov]*t+r[:,s:s+ov]*(1-t)
    q=np.clip(cv2.resize(q,(S//2 if n=='tile_sea' else S,)*2,interpolation=cv2.INTER_AREA),0,255).astype('uint8'); cv2.imwrite(G+'map_'+n[5:]+'.webp',q,[cv2.IMWRITE_WEBP_QUALITY,88]); print(n,s,q.mean((0,1)))
for n in('tile_rust','tile_dull','tile_pol','tile_sea'): seamless(n)
# ---- calmer faces (Billy, Dec 16: hard to read against the backgrounds): the middle of anything that carries words is
# flattened and lit up; rust and scratches stay along the edges
def calm(n,px,keep,gain,edge=9,target=None):
    i=cv2.imread(G+n+'.webp',cv2.IMREAD_UNCHANGED).astype('float32'); a=i[:,:,3] if i.shape[2]==4 else np.full(i.shape[:2],255,'float32'); c=i[:,:,:3]
    m=cv2.copyMakeBorder((a>200).astype('uint8'),1,1,1,1,cv2.BORDER_CONSTANT,value=0); d=cv2.distanceTransform(m,cv2.DIST_L2,5)[1:-1,1:-1]; w=np.clip((d-edge*px*.5)/(edge*px),0,1)[:,:,None]; w=w*w*(3-2*w)
    inner=c[d>edge*px]; mean=np.median(inner,0); t=np.array(target,'float32') if target else mean*gain
    out=c*(1-w)*(1+.25*(gain-1)) + w*(t+(c-mean)*keep)
    i[:,:,:3]=np.clip(out,0,255); cv2.imwrite(G+n+'.webp',i.astype('uint8'),[cv2.IMWRITE_WEBP_QUALITY,90]); print(n,mean,t)
L=(170,177,178)
calm('plate',3,.26,1.4,6,L); calm('hdr',3,.26,1.4,8,L)
for n in('tagA','tagC','tagD'): calm(n,4,.17,1.4,8,(184,192,195))
calm('btn',3,.22,1.12,7); calm('off',4,.2,.55,5,(44,48,50)); calm('spot',4,.3,.8,6,(34,34,34)); calm('on',4,.3,1.05,6); calm('chalkb',2,.35,.85,24)

d=cv2.imread(G+'drawer.webp').astype('float32'); y=np.arange(d.shape[0])[:,None,None]/2.0; w=np.clip((y-9)/10,0,1); d=d*(1-w)+w*((19,21,24)+(d-d.mean((0,1)))*.10); cv2.imwrite(G+'drawer.webp',np.clip(d,0,255).astype('uint8'),[cv2.IMWRITE_WEBP_QUALITY,92])
def dim(n,keep,gain):
    i=cv2.imread(G+n+'.webp').astype('float32'); m=i.mean((0,1)); cv2.imwrite(G+n+'.webp',np.clip(m*gain+(i-m)*keep,0,255).astype('uint8'),[cv2.IMWRITE_WEBP_QUALITY,90])
dim('map_rust',.34,.66); dim('map_dull',.45,.95); dim('map_pol',.5,1.12); dim('pegboard',.6,.62)
