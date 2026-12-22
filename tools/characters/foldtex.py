import numpy as np,cv2
N=1024;r=np.random.default_rng(4)
def noise(ax,ay,seed,p=1.7):
    g=np.random.default_rng(seed);fx=np.fft.fftfreq(N)*N;fy=np.fft.fftfreq(N)*N;X,Y=np.meshgrid(fx,fy);k=np.sqrt((X/ax)**2+(Y/ay)**2);A=np.exp(-k**2)*(k>0);s=np.fft.ifft2(np.fft.fft2(g.normal(size=(N,N)))*A).real;return s/s.std()
def rot(ax,ay,deg,seed):
    g=np.random.default_rng(seed);fx=np.fft.fftfreq(N)*N;X,Y=np.meshgrid(fx,fx);c,s=np.cos(np.radians(deg)),np.sin(np.radians(deg));U=X*c+Y*s;V=-X*s+Y*c;A=np.exp(-((U/ax)**2+(V/ay)**2));z=np.fft.ifft2(np.fft.fft2(g.normal(size=(N,N)))*A).real;return z/z.std()
def ridge(z):return 1-np.minimum(np.abs(z),1.6)/1.6
m=np.clip(noise(3,3,9)*.5+.5,0,1)
h=1.0*ridge(rot(6,1.6,12,1))**1.5*m+.9*ridge(rot(6.5,1.8,-22,2))**1.6*(1-m)+.35*ridge(rot(14,4,6,3))**2+.18*ridge(rot(26,8,-10,5))**2+.10*noise(9,9,7)
h=cv2.GaussianBlur(np.tile(h.astype(np.float32),(3,3)),(0,0),3.2)[N:2*N,N:2*N];h=(h-h.min())/(h.max()-h.min())
dx=(np.roll(h,-1,1)-np.roll(h,1,1))/2;dy=(np.roll(h,-1,0)-np.roll(h,1,0))/2;s=34;n=np.stack([-dx*s,dy*s,np.ones_like(h)],2);n/=np.linalg.norm(n,axis=2,keepdims=True)
o=np.stack([n[...,0]*.5+.5,n[...,1]*.5+.5,h],2);cv2.imwrite('tex/folds_n.png',np.uint8(np.clip(o*255,0,255))[...,::-1])
