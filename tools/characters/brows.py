"""Paints the eyebrows into the blue channel of head_h.png, low and nearly straight, and writes the softened
relief that lights the face (head_soft.png). muscle.py makes the one for the body. Run after the maps in assets/characters are rebuilt."""
import numpy as np
from PIL import Image,ImageFilter
from scipy.ndimage import distance_transform_edt,gaussian_filter
from headtex import texels,CHAR
S=2048;ok,X,_,_,_=texels(S);x,y,w=np.abs(X[:,0]),X[:,1],X[:,2]
bx=[.0125,.020,.030,.040,.049,.0575];by=[1.6728,1.6738,1.6752,1.6758,1.6742,1.6700];bt=[.0040,.0046,.0044,.0038,.0028,.0012]
bx=[.0125,.020,.030,.040,.049,.0585];by=[1.6740,1.6751,1.6768,1.6777,1.6762,1.6712];bt=[.0038,.0044,.0043,.0037,.0028,.0012]
def noise(u,v,seed):
    r=np.random.default_rng(seed).random((64,64));i,j=np.floor(u).astype(int),np.floor(v).astype(int);f,g=u-i,v-j;f,g=f*f*(3-2*f),g*g*(3-2*g);a=lambda p,q:r[(i+p)%64,(j+q)%64];return (a(0,0)*(1-f)+a(1,0)*f)*(1-g)+(a(0,1)*(1-f)+a(1,1)*f)*g
f=(w>.10)&(y>1.660)&(y<1.697)&(x<.068);u,v=x[f],y[f];cy,t=np.interp(u,bx,by),np.interp(u,bx,bt);k=(v-cy)/t;along=(u-.0125)/.046
# dense in the middle, thin at both edges, and it begins gradually by the nose
body=np.clip(1-np.abs(k)**2.2/1.6,0,1)*np.clip((u-.0095)/.0085,0,1)**.8*np.clip((.0615-u)/.007,0,1)
# hairs lie up and outward by the nose, along the brow further out. They show as soft streaks, not as lines
lean=np.radians(np.interp(along,[0,.15,.4,.75,1],[70,48,24,4,-20])-k*9);s_=np.where(X[f,0]>0,0,40);c_,d_=np.cos(lean),np.sin(lean);len_,wide=u*c_+v*d_,-u*d_+v*c_
streak=.6*noise(len_/.0042+s_,wide/.00062,3)+.4*noise(len_/.0030+s_,wide/.00034+9,4);brow=np.zeros(len(X));brow[f]=np.clip(body*(.62+.75*streak)-.10*(1-body),0,1)
im=np.zeros((S,S,3));im[ok,2]=brow;im[...,2]=gaussian_filter(im[...,2],1.4)
i=distance_transform_edt(~ok,return_distances=False,return_indices=True);im=im[i[0],i[1]];Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save(CHAR+'head_h.png',optimize=True)
Image.open(CHAR+'head_n.png').convert('RGB').filter(ImageFilter.GaussianBlur(9)).resize((512,512),Image.LANCZOS).save(CHAR+'head_soft.png',optimize=True)
