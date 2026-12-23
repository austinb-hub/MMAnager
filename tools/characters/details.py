"""Wrinkles, pores and single brow hairs. Writes face_0..3.png, four sets of wrinkles for the part of the head texture that is
the face (rg slope, b how deep, a brow hairs; skin.gdshader has the same window), and pores.png, a tile of bare skin
(rg slope, b how deep). How much of them shows is a matter of age: Actor.wear. Drawn on the resting face laid flat: s round the head, y up, in metres."""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,gaussian_filter,map_coordinates
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree
from headtex import texels,CHAR
PX=.00008;S0,S1,Y0,Y1=-.115,.115,1.555,1.765;W,H=int((S1-S0)/PX),int((Y1-Y0)/PX)
WINDOW=(.31,.225,.55)      # left, top and size of the face in the texture of the head
def smooth(pts,n=400):
    p=np.array(pts,float);t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];return CubicSpline(t/t[-1],p)(np.linspace(0,1,n))
def groove(pts,depth,width,ends=(.25,.35),shake=.00025):
    """one fold: a groove that swells and thins, with the skin a little pushed up beside it"""
    c=smooth(pts);n=len(c);k=np.linspace(0,1,n);w=gaussian_filter(R.normal(size=n),n/14);c[:,1]+=shake*w/(abs(w).max()+1e-9)
    v=np.clip(k/ends[0],0,1)**.7*np.clip((1-k)/ends[1],0,1)**.7;g=gaussian_filter(R.normal(size=n),n/18);v*=1+.35*g/(abs(g).max()+1e-9)
    m=width*5;x0,x1=int((c[:,0].min()-m-S0)/PX),int((c[:,0].max()+m-S0)/PX);y0,y1=int((c[:,1].min()-m-Y0)/PX),int((c[:,1].max()+m-Y0)/PX);x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,W),min(y1,H)
    X,Y=np.meshgrid(S0+(np.arange(x0,x1)+.5)*PX,Y0+(np.arange(y0,y1)+.5)*PX);d,i=cKDTree(c).query(np.stack([X,Y],-1),workers=-1);q=v[i];r=d/(width*(.6+.4*q))
    high[y0:y1,x0:x1]+=depth*q*(-np.exp(-r*r)+.38*np.exp(-(r-2.1)**2/1.1));deep[y0:y1,x0:x1]=np.maximum(deep[y0:y1,x0:x1],q*np.exp(-r*r*1.6)*min(depth/.00028,1))
j=lambda a:R.normal()*a
def wrinkles(kind):
    # forehead: long lines that break and overlap
    rows=[[(1.6985,.036,.00020),(1.7075,.043,.00028),(1.7170,.041,.00025),(1.7255,.030,.00015)],[(1.7020,.034,.00022),(1.7130,.044,.00030)],[(1.6970,.026,.00014),(1.7045,.040,.00024),(1.7125,.045,.00026),(1.7200,.040,.00022),(1.7270,.026,.00013)],[(1.7000,.045,.00026),(1.7100,.030,.00018),(1.7195,.043,.00026)]][kind]
    arch=[1.,.35,1.5,-.5][kind];cut=[.0,.012,-.010,.004][kind]
    for y,l,d in rows:
        for a,b in((-l,cut+.004+j(.004)),(cut-.003+j(.004),l+j(.003))):
            q=np.linspace(a,b,6);groove([(s,y+arch*(.0022*np.cos(s/.013)-1.4*s*s)+j(.0004)) for s in q],d*R.uniform(.7,1.15),.00075)
        if R.random()<.7:q0=j(.02);groove([(q0+t,y+.0045+j(.0003)) for t in np.linspace(0,.016,4)],d*.35,.0005)
    feet=[((38,.012,.00012),(24,.018,.00020),(10,.021,.00024),(-5,.020,.00022),(-20,.021,.00020),(-34,.017,.00014),(-46,.012,.00009)),
        ((18,.014,.00016),(-4,.022,.00026),(-24,.020,.00022)),((30,.013,.00012),(14,.017,.00018),(0,.015,.00016),(-14,.021,.00024),(-30,.024,.00022),(-46,.018,.00014)),((24,.020,.00020),(6,.016,.00016),(-12,.024,.00026),(-32,.015,.00014))][kind]
    for e in(-1,1):
        # frown, between the brows
        k=1+.35*e*[.2,1,-.6,.8][kind]
        groove([(e*.0062,1.6705),(e*.0070+j(.0003),1.6770),(e*.0060,1.6850),(e*.0068,1.6925-.004*(1-k))],.00026*k,.0008)
        if kind in(0,2):groove([(e*.0030,1.6735),(e*.0032,1.6790),(e*.0026,1.6850)],.00009,.0005)
        # crow's feet
        for a,l,d in feet:
            a=np.radians(a+j(3));l*=1+j(.12);b=(e*(.0495+.0025*np.cos(a)),1.6640+.007*np.sin(a));bend=-.10*np.sign(a)*l
            groove([(b[0]+e*l*t*np.cos(a),b[1]+l*t*np.sin(a)+bend*t*t) for t in np.linspace(0,1,5)],d,.0006,(.18,.6))
            if R.random()<.6:a+=.14;groove([(b[0]+e*l*(.35+.5*t)*np.cos(a),b[1]+l*(.35+.5*t)*np.sin(a)) for t in np.linspace(0,1,4)],d*.4,.0004)
        # under the eye: the bag, and finer folds inside it
        bag=[.00026,.00016,.00020,.00030][kind]
        groove([(e*.0190,1.6610),(e*.0240,1.6545),(e*.0325,1.6512),(e*.0410,1.6535),(e*.0465,1.6580)],bag,.0010)
        for o,d in((.0028,.00013),(.0050,.00010),(-.0032,.00011))[:[3,1,2,2][kind]]:
            groove([(e*(.0225+j(.001)),1.6560+o*.8),(e*.0290,1.6523+o),(e*.0360,1.6520+o),(e*(.0430+j(.001)),1.6555+o)],d,.0005)
        # upper lid
        groove([(e*.0225,1.6712),(e*.0290,1.6738),(e*.0365,1.6738),(e*.0435,1.6705)],.00010,.0005)
        # from the wing of the nose round the corner of the mouth, and down from the corner
        o=j(.0006);m=[1,1.15,.8,1.05][kind]*(1+j(.06))
        groove([(e*.0168,1.6405),(e*(.0212+o),1.6350),(e*(.0262+o),1.6255),(e*(.0300+o),1.6140),(e*(.0320+o),1.6040),(e*.0318,1.5970)],.00052*m,.0021,(.10,.60),.0004)
        groove([(e*.0290,1.5930),(e*.0312,1.5870),(e*.0310,1.5800)],.00018*m,.0009)
    # lips, and the fold over the chin
    for s in np.arange(-.0205,.0206,.0011)+R.normal(size=38)*.0004:
        for y,l in((1.5985,.0036),(1.5905,-.0044)):groove([(s*1.02+j(.0002),y+l*.9*(1-(s/.027)**2)),(s+j(.0002),y+l*.3),(s*.99,y-l*.45)],.00006*R.uniform(.15,1),.00032*R.uniform(.7,1.3),(.35,.35),.0002)
    groove([(-.013,1.5775),(0,1.5795+j(.0005)),(.013,1.5775)],.00016,.0012)
# single brow hairs: up by the nose, along the brow further out
bx=[.0125,.020,.030,.040,.049,.0585];by=[1.6740,1.6751,1.6768,1.6777,1.6762,1.6712];bt=[.0038,.0044,.0043,.0037,.0028,.0012]
def brows():
    hair=np.zeros((H,W))
    for e in(-1,1):
        for _ in range(760):
            u=R.uniform(.0100,.0600);k=np.clip(R.normal()*.55,-1.15,1.05);al=(u-.0125)/.046
            if R.random()>np.clip((u-.006)/.008,.15,1):continue
            a=np.radians(np.interp(al,[0,.15,.4,.75,1],[74,50,25,5,-18])-k*20+j(8));l=np.interp(al,[0,.3,.8,1],[.0055,.0075,.0065,.0045])*R.uniform(.65,1.1);x,y=u-.3*l*np.cos(a),np.interp(u,bx,by)+k*np.interp(u,bx,bt)-.3*l*np.sin(a);t=np.linspace(0,1,int(l/PX*2));da=a-np.radians(22)*t*(1 if k>-.2 else -.6)
            px,py=x+np.cumsum(np.cos(da))*l/len(t),y+np.cumsum(np.sin(da))*l/len(t);g=.00014*(1-t*.75);on=np.clip(R.uniform(.7,1),0,1)
            cx,cy=(e*px-S0)/PX,(py-Y0)/PX
            for dx in range(-2,3):
                for dy in range(-2,3):
                    ix,iy=np.round(cx).astype(int)+dx,np.round(cy).astype(int)+dy;d=np.hypot(ix+.5-cx-.5,iy+.5-cy-.5)*PX;np.maximum.at(hair,(iy,ix),on*np.clip(1.4-d/g,0,1))
    # none on the lid: it stretches when the eye shuts, and hairs there run down it like paint
    x=np.abs(S0+(np.arange(W)+.5)*PX);y=Y0+(np.arange(H)+.5)*PX;return hair*np.clip((y[:,None]-(np.interp(x,bx,by)-1.25*np.interp(x,bx,bt)))/.0008,0,1)
N=int(2048/WINDOW[2]);ok,X,XN,TT,BB=texels(N);s=.11*np.arctan2(X[:,0],X[:,2]-.04);u=[(X[:,1]-Y0)/PX-.5,(s-S0)/PX-.5]
at=lambda f:map_coordinates(f,u,order=1,cval=0)
rr=np.hypot(X[:,0],X[:,2]-.04);es=np.stack([(X[:,2]-.04)/rr,0*rr,-X[:,0]/rr],-1);ey=np.array([0,1.,0])
face=np.clip((X[:,2]-.055)/.03,0,1)*np.clip((X[:,1]-1.566)/.008,0,1);near=distance_transform_edt(~ok,return_distances=False,return_indices=True)
x0,y0=round(WINDOW[0]*N),round(WINDOW[1]*N)
for kind in range(4):
    R=np.random.default_rng(5+kind);high=np.zeros((H,W));deep=np.zeros((H,W));wrinkles(kind);hair=brows()
    # the slope on the flat drawing, turned into the slope along the texture's own two directions
    gy,gs=np.gradient(high,PX);gr=es*(at(gs)*.11/rr)[:,None]+ey*at(gy)[:,None];out=np.zeros((N,N,4));out[...,:2]=.5
    out[ok,0]=.5-.5*np.clip((gr*TT).sum(1)*face,-1,1);out[ok,1]=.5-.5*np.clip((gr*BB).sum(1)*face,-1,1);out[ok,2]=at(deep)*face;out[ok,3]=at(hair)*(X[:,2]>.09)
    Image.fromarray((out[near[0],near[1]][y0:y0+2048,x0:x0+2048]*255+.5).clip(0,255).astype(np.uint8)).save(CHAR+f'face_{kind}.png')
R=np.random.default_rng(5)
# bare skin, 24 mm of it: pores, joined by faint lines
M=1024;L=.024;n=520;p=R.random((n,2))
for _ in range(4):      # spread them out
    q=np.concatenate([p+o for o in[(a,b) for a in(-1,0,1) for b in(-1,0,1)]]);d,i=cKDTree(q).query(p,k=7);p=(p+.0022*((p[:,None]-q[i[:,1:]])/(d[:,1:,None]**2)*1e-3).sum(1).clip(-4,4))%1
q=np.concatenate([p+o for o in[(a,b) for a in(-1,0,1) for b in(-1,0,1)]]);size=np.tile(R.uniform(.4,1.15,n)**1.5,9)
g=(np.arange(M)+.5)/M;G=np.stack(np.meshgrid(g,g),-1);d,i=cKDTree(q).query(G,k=3,workers=-1);d*=L
r=.00017*(.6+.5*size[i[...,0]]);pit=np.exp(-(d[...,0]/r)**2)*size[i[...,0]];net=np.exp(-((d[...,1]-d[...,0])/.00010)**2)*.35
soft=gaussian_filter(R.normal(size=(M,M)),7,mode='wrap');soft/=soft.std();h=-.00005*pit-.000022*net+.000007*soft
h=gaussian_filter(h,1.2,mode='wrap');gy,gx=[(np.roll(h,-1,a)-np.roll(h,1,a))/(2*L/M) for a in(0,1)]
Image.fromarray((np.stack([.5-.5*gx.clip(-1,1),.5-.5*gy.clip(-1,1),np.clip(pit*.8+net*.5,0,1)],-1)*255+.5).astype(np.uint8)).save(CHAR+'pores.png')
