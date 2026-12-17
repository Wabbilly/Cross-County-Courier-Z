# Writes assets/ui/map_paper.webp: a seamless sheet of old paper (grey, 0.5 = untouched) laid over the printed map.
import numpy as np, cv2, sys
N=1024; r=np.random.default_rng(4)
def noise(beta,ax=1.0,ay=1.0):      # periodic noise with a 1/f^beta falloff, so it tiles
    fy=np.fft.fftfreq(N)[:,None]*ay; fx=np.fft.fftfreq(N)[None,:]*ax; f=np.sqrt(fx*fx+fy*fy); f[0,0]=1
    z=np.fft.ifft2(np.fft.fft2(r.standard_normal((N,N)))/f**beta).real; return (z-z.mean())/z.std()
p=.030*noise(.35)+.020*noise(.5,1,5)+.020*noise(.5,5,1)+.050*noise(1.7); spots=noise(1.1); p-=.10*np.clip(spots-2.6,0,1)
cv2.imwrite(sys.argv[1],np.clip((.5+p)*255,0,255).astype('uint8'),[cv2.IMWRITE_WEBP_QUALITY,90])
