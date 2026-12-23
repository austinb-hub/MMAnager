"""Paints the eyebrows hair by hair into the blue channel of head_h.png, low and nearly straight, and writes the softened
relief that lights the face (head_soft.png). muscle.py makes the one for the body. Run after the maps in assets/characters are rebuilt."""
import numpy as np
from PIL import Image,ImageFilter
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
from headtex import texels,CHAR
S=2048;ok,X,_,_,_=texels(S);rng=np.random.default_rng(4);x,y,w=np.abs(X[:,0]),X[:,1],X[:,2]
bx=[.0125,.020,.030,.040,.049,.0575];by=[1.6728,1.6738,1.6752,1.6758,1.6742,1.6700];bt=[.0040,.0046,.0044,.0038,.0028,.0012]
P=[];
for k in range(620):
    u=rng.beta(1.05,1.25)*.045+.0125;v=rng.normal()*.42;t=np.interp(u,bx,bt);cx,cy=u,np.interp(u,bx,by)+v*t;f=(u-.0125)/.045
    a=np.radians(np.interp(f,[0,.12,.35,.7,1],[82,58,30,5,-22])+rng.normal()*9-v*10);L=.0055*rng.uniform(.7,1.25)*(1-.35*f);tt=np.linspace(0,1,16)[:,None];d=np.array([np.cos(a),np.sin(a)]);p=np.array([cx,cy])+d*L*(tt-.35)+np.array([d[1],-d[0]])*L*.12*tt**2;P.append(np.c_[p,np.full(16,rng.uniform(.65,1)),1-tt[:,0]*.7])
P=np.concatenate(P);f=(w>.10)&(y>1.660)&(y<1.697)&(x<.066);brow=np.zeros(len(X))
for side in(1,-1):
    m=f&(X[:,0]*side>0);dd,i=cKDTree(P[:,:2]).query(np.c_[x[m]+(0 if side>0 else .0006),y[m]],k=4);h=(P[i,2]*np.clip(1.35-dd/(.00024*(.5+.5*P[i,3])),0,1)).max(1)
    u=np.clip(x[m],.0125,.0575);cy,t=np.interp(u,bx,by),np.interp(u,bx,bt);base=np.clip(1-(np.hypot((y[m]-cy)/(t*1.35),np.maximum(np.maximum(.0125-x[m],x[m]-.0575),0)/.003))**2,0,1);brow[m]=np.maximum(.75*h,.80*base**.7)
im=np.zeros((S,S,3));im[ok,2]=brow
i=distance_transform_edt(~ok,return_distances=False,return_indices=True);im=im[i[0],i[1]];Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save(CHAR+'head_h.png',optimize=True)
Image.open(CHAR+'head_n.png').convert('RGB').filter(ImageFilter.GaussianBlur(9)).resize((512,512),Image.LANCZOS).save(CHAR+'head_soft.png',optimize=True)
