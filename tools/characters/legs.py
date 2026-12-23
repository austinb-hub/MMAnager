"""Shapes of the fighter's legs, feet and shorts, in the resting pose. muscle.py uses them; nothing here reads or writes a model.
Looked up from Jason in GTA VI: a broad kneecap under full thighs, a heavy calf that ends high and a narrow ankle, and plain gym shorts
that hang from a gathered waist in a few big folds."""
import numpy as np
from headtex import nz
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
bow=lambda a,b:(a-b+180)%360-180
# the toes of the left foot, big one first: where each lies across the foot, how far it reaches, half the size of its nail, how far back its knuckle is
TOES=np.array([(.1750,.2300,.0080,.0085,.021),(.1965,.2300,.0050,.0058,.019),(.2130,.2225,.0047,.0053,.018),(.2272,.2125,.0044,.0049,.017),(.2420,.2000,.0040,.0043,.015)])
FOOT=nz(np.array([.0686,0,.9976]))
def leg(p,HEAD):
    """t runs from the knee, 0, to the ankle, 1, and is negative on the thigh. Angles go round the leg: 0 the shin, 90 outside, 180 the calf, 270 inside"""
    p=p.copy();e,h=HEAD['shin_l'],HEAD['foot_l'];ax=nz(h-e);L=np.linalg.norm(h-e);front=nz(np.array([0,0,1.])-ax*ax[2]);lat=np.cross(ax,front);lat=lat*np.sign(lat[0])
    for g in(1,-1):
        m=np.array([g,1,1]);q=p*m;d=q-e;t=d@ax/L;x,y=d@front,d@lat;k=np.nonzero((q[:,0]>.005)&(q[:,1]<.78)&(q[:,1]>.06)&(t<.99)&(np.hypot(x,y)<.15))[0];T,x,y=t[k],x[k],y[k]
        s_=np.linspace(-.55,1,40);mid=[]
        for c in s_:
            n=np.abs(T-c)<.04;a=np.degrees(np.arctan2(y[n],x[n]+.02))//30;mid.append(np.mean([[x[n][a==b].mean(),y[n][a==b].mean()] for b in np.unique(a)],0) if n.sum()>8 else mid[-1] if mid else [0,-.012])
        mid=np.array(mid)
        for _ in range(8):mid[1:-1]=(mid[:-2]+2*mid[1:-1]+mid[2:])/4
        cx,cy=[np.interp(T,s_,mid[:,i]) for i in(0,1)];X,Y=x-cx,y-cy;R=np.hypot(X,Y);A=np.degrees(np.arctan2(Y,X));I=lambda *z:np.interp(T,*zip(*z))
        deep=I((-.55,90),(-.35,90),(-.22,85),(-.10,72),(0,62),(.08,60),(.18,62),(.28,61),(.40,54),(.50,47),(.60,42),(.70,38),(.82,36),(1,39));wide=I((-.55,85),(-.35,86),(-.22,80),(-.10,65),(0,56),(.08,55),(.18,59),(.28,59),(.40,51),(.50,43),(.60,37),(.70,32),(.82,30),(1,32))
        r=1/np.sqrt((np.cos(np.radians(A))/deep)**2+(np.sin(np.radians(A))/wide)**2)
        def lobe(at,half,*high):return I(*high)*np.clip(1-(bow(A,I(*at) if isinstance(at,list) else at)/half)**2,0,1)**1.4
        # thigh: the drop on the inside above the knee, the outside, the middle, the tendons behind
        r+=lobe([(-.5,-32),(-.15,-42),(-.04,-52)],40,(-.52,2),(-.36,4),(-.20,9.5),(-.11,10),(-.045,2),(0,0))+lobe(48,40,(-.52,3),(-.30,7),(-.18,6),(-.08,0))+lobe(4,30,(-.52,4),(-.32,4),(-.20,1),(-.13,0))
        r+=lobe(143,28,(-.52,3),(-.2,4),(-.03,3.5),(.05,0))+lobe(217,30,(-.52,3),(-.2,4),(-.02,4),(.06,0))-lobe(95,20,(-.4,0),(-.2,2),(-.05,2),(.02,0))-lobe(180,26,(-.14,0),(-.02,4),(.06,2),(.1,0))
        # calf: the inner head is the lower and bigger one
        r+=lobe([(0,205),(.2,218),(.45,222)],50,(0,0),(.08,7),(.20,17),(.33,16.5),(.405,7),(.47,0))+lobe([(0,158),(.3,143)],44,(0,0),(.07,6),(.17,15),(.27,13.5),(.34,4.5),(.41,0))-lobe(181,17,(.06,0),(.20,4),(.36,4),(.46,0))
        r+=lobe(116,28,(.25,0),(.42,3.5),(.6,2.5),(.72,0))+lobe(246,26,(.3,0),(.46,4),(.62,2.5),(.75,0))+lobe([(.05,38),(.5,24),(.8,-2)],28,(.04,0),(.16,7.5),(.35,6),(.6,2.5),(.8,1),(.9,0))+lobe(84,20,(.08,0),(.2,3),(.45,2.5),(.7,0))-lobe(62,11,(.1,0),(.2,2.5),(.45,2),(.65,0))
        r+=lobe(-5,13,(.12,0),(.25,2),(.6,1.6),(.78,0))-lobe(314,30,(.1,0),(.25,2.5),(.6,2.5),(.8,1.5),(.9,0))+lobe(180,30,(.55,0),(.72,4),(.9,5),(1,5))-lobe(142,34,(.62,0),(.8,1.8),(.93,1.2),(1,0))-lobe(218,34,(.62,0),(.8,1.8),(.93,1.2),(1,0))
        # bones: kneecap with the band under it, the ends of thigh and shin bone, the head of the calf bone
        bone=lambda at,a0,mm,size:mm*np.exp(-(((T-at)*L)**2+(np.radians(bow(A,a0))*.058)**2)/(size*.001)**2)
        r+=bone(-.040,0,12,25)-bone(-.120,0,4,17)+bone(.115,1,4,14)+lobe(0,16,(0,0),(.04,2.5),(.09,2.5),(.13,0))-bone(.030,34,5,15)-bone(.030,326,5,15)-bone(-.05,46,4,14)-bone(-.05,314,4,14)+bone(0,276,3.5,24)+bone(0,88,3,22)+bone(.075,112,3.5,14)
        R1=R+(r/1000-R)*.92*S3(-.55,-.44,T)*S3(.97,.80,T)*(1-S3(.72,.84,T)*S3(.010,.022,R-r/1000));f_=np.where(R>1e-5,R1/np.maximum(R,1e-5),1);q[k]=e+np.outer(T*L,ax)+np.outer(cx+X*f_,front)+np.outer(cy+Y*f_,lat);p=q*m
    return p
def foot(p,n):
    """moves the skin of a left foot along its normals n: ankle bones, the tendons that fan out to the toes, their knuckles, a big toe that is one. Returns that, and for the skin shader: metres to the nearest toe knuckle, top or sole, nail, how much of a foot it is"""
    s=p@FOOT;q=p.copy();on=S3(.115,.075,p[:,1]);top=S3(-.05,.55,n[:,1])
    spot=lambda c,mm,r:mm*.001*np.exp(-((p-np.array(c))**2).sum(1)/(r*.001)**2)
    o=spot((.234,.074,.006),3.5,17)+spot((.166,.086,.022),4,18)-spot((.236,.056,-.012),1.5,14)-spot((.168,.062,.002),1.5,15)+spot((.157,.030,.150),2.5,16)+spot((.158,.045,.085),2,16)
    root=np.array([.196,.105,.045]);near=np.full(len(p),.05);nail=np.zeros(len(p));toe=np.abs((p[:,0]-(s-.21)*.0686)[:,None]-TOES[:,0]).argmin(1)
    for i,(x,tip,w,l,back) in enumerate(TOES):
        mine=toe==i;ends=np.array([x,.030,tip-.052-.004*i]);d=ends-root;L=np.linalg.norm(d[[0,2]]);u=d[[0,2]]/L;v=p[:,[0,2]]-root[[0,2]];a=v@u;c=np.abs(v[:,0]*u[1]-v[:,1]*u[0])
        o+=top*.0016*S3(.012+.012*i,.04+.018*i,a)*S3(L+.012,L-.012,a)*np.exp(-(c/.0042)**2)*(1.25 if i==0 else 1)
        o+=top*.0013*np.exp(-((p[:,0]-ends[0])**2+(s-ends[2])**2)/.0075**2)                                   # where the toe begins
        kn=s-(tip-back);r=np.abs(kn);near=np.where(mine&(r<near),r,near);o+=mine*top*.0011*np.exp(-(r/.0055)**2)
        nail=np.maximum(nail,mine*S3(1.14,.88,((np.abs(p[:,0]-x-(s-.21)*.0686)/w)**2.6+(np.abs(s-(tip-l*1.25))/l)**2.6)**(1/2.6))*S3(.25,.55,n[:,1]))
    q=q+n*(o*on)[:,None]+n*(-.0006*S3(.2,.8,nail)*(nail<.8))[:,None]
    big=S3(.168,.186,s)*S3(.1885,.1835,p[:,0]);c=np.array([.1765,.0145]);q[:,0]+=(p[:,0]-c[0])*.30*big-.0028*big;q[:,1]+=np.maximum(p[:,1]-.004,0)*.16*big
    web=S3(.150,.180,s)[:]*on;near=.05+(near-.05)*web
    return q,near,np.where(n[:,1]>0,1,-1)*S3(0,.35,np.abs(n[:,1])),nail,on
def out(p):
    """away from the middle of the leg he has it on, or from his own middle higher up"""
    k=S3(.93,.80,p[:,1])*S3(.0,.06,np.abs(p[:,0]));d=np.c_[p[:,0]-np.sign(p[:,0])*.112*k,p[:,2]*0,p[:,2]+.002];return nz(d)
hem=lambda p:.69+.018*S3(.13,.20,np.abs(p[:,0]))
def shorts(p,n,soft):
    """soft(points, how many times, where): smooths the cloth. Takes the old noise out and bridges the cleft. n: normals. Returns the cloth and which points are the inside of a hem"""
    y=p[:,1];inside=((n*out(p)).sum(1)<.1)&(y<.75);free=S3(.003,.030,y-hem(p))*S3(1.012,.990,y)*~inside;q=soft(p,40,free);q=soft(q,160,free*np.exp(-(p[:,0]/.050)**2)*S3(.80,.86,y)*np.where(p[:,2]<0,1,.75))
    return q+out(p)*(.006*S3(.0,.06,np.abs(p[:,0]))*S3(.90,.74,y))[:,None],inside
def folds(rest):
    """how far the cloth stands out, in metres"""
    y=rest[:,1];x=rest[:,0];ax=np.abs(x);s=np.sign(x);ang=np.arctan2(x-s*.112,rest[:,2]+.002);low=S3(.90,.71,y)
    # the legs hang in a few wide waves that open toward the hem
    h=.0046*low*S3(.02,.05,ax)*(np.sin(ang*3+s*.6+(y-.8)*4)+.5*np.sin(ang*5+1.3*s-(y-.8)*7))
    # pulled from the crotch to the hip, and across the seat
    for i,(a,l) in enumerate(((.50,.12),(.95,.15),(1.45,.13))):
        for z,sg in((1,1.),(-1,.8)):
            o=np.array([.022,.815+.012*i]);v=np.c_[ax-o[0],y-o[1]];u=np.array([np.cos(a*.8),np.sin(a*.8)]);t=v@u;w=v[:,0]*u[1]-v[:,1]*u[0]-.10*t*t*(1+.3*s);h=h+sg*.0036*S3(0,.03,t)*S3(l+.05,l*.4,t)*np.exp(-(w/(.009+.060*np.clip(t,0,1)))**2)*S3(.0,.05,rest[:,2]*z)
    return h
