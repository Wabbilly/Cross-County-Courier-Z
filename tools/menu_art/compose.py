import numpy as np, cv2, sys, os
enc=lambda x:np.where(x<=.0031308,12.92*x,1.055*np.power(np.maximum(x,1e-6),1/2.4)-.055)
for g in 'fnwseo':
    p=f'/home/claude/w/bl/bake_{g}.npz'
    if not os.path.exists(p): print('missing',g); continue
    z=np.load(p); col=z['col'][...,:3].astype('float32'); L=z['light'][...,:3].astype('float32'); E=z['emit'][...,:3].astype('float32')
    # smooth the light's grain, keeping shadow edges (work in log space)
    l=np.log1p(np.clip(L,0,30)); m=cv2.medianBlur(l,5); l=np.where(np.abs(l-m)>.06,m,l).astype('float32')
    for _ in range(2): l=cv2.bilateralFilter(l,9,.18,4)
    L=np.expm1(l); n=col.shape[0]; L=cv2.resize(L,(n,n),interpolation=cv2.INTER_CUBIC); E=cv2.resize(E,(n,n),interpolation=cv2.INTER_LINEAR)
    x=np.maximum(col*L,0)*float(sys.argv[1] if len(sys.argv)>1 else 1.0)+np.clip(E,0,3)*.45
    x=x/(1+np.maximum(x-.6,0)*.55)      # soft shoulder so lamps do not clip
    out=(np.clip(enc(x),0,1)*255+.5).astype('uint8'); cv2.imwrite(f'/home/claude/w/bl/tex_{g}.png',out[...,::-1]); cv2.imwrite(f'/home/claude/w/bl/tex_{g}.webp',out[...,::-1],[cv2.IMWRITE_WEBP_QUALITY,88]); print(g,out.shape,float(x.mean()),os.path.getsize(f'/home/claude/w/bl/tex_{g}.webp')//1024,'KB')
