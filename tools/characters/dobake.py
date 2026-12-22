import paths
import bake,time;from bake import *
A=lambda n:cv2.imread(paths.MPFB+'mpfb_%s.jpg'%n,0)
SZ=2048
uv=B.vt;aur=A('aureolae');ti=BT.ravel();vi=BF.ravel();px=np.int32(np.clip(uv[ti]*[2048,-2048]+[0,2048],0,2047));on=aur[px[:,1],px[:,0]]>128;p=v0[vi[on]];p=p[p[:,0]>0];bake.NIP=p.mean(0);print('nipple',bake.NIP)
c=J('l-hand');a,b=J('l-finger-2-1'),J('l-finger-5-1');n=np.cross(a-c,b-c);n/=np.linalg.norm(n);n*=-np.sign(n[1]);bake.PALM=n;print('palm',n)
for k,nm in(('NAILF','fingernails'),('NAILT','toenails')):setattr(bake,k,(cv2.GaussianBlur(A(nm),(0,0),1.2).astype(np.float32)/255).ravel())
bake.AO={k:cv2.resize(np.load(f'tex/ao_{k}.npy'),(SZ,SZ)) for k in('body','head')}
hf=head_faces(t2,T2@(T1@B.vt))
t=time.time();bake.make('body',~hf,(0,0,1,1),SZ,SZ,False);print(time.time()-t);bake.make('head',hf,(HU0,HV0,HU,HV),SZ,SZ,True);print(time.time()-t)
s=[cv2.resize(cv2.imread(f'tex/{n}.png'),(800,800),interpolation=cv2.INTER_AREA) for n in('body_n','body_d','head_n','head_d','head_h')];cv2.imwrite('sheet.jpg',np.hstack(s[:]),[1,88])
