"""Shapes of the fighter's toes and shorts, in the resting pose. muscle.py uses them; nothing here reads or writes a model.
The legs themselves are skin wrapped onto the sculpt (athlete_legs.npz), see under() in muscle.py. The shorts are plain gym shorts
after Jason in GTA VI: they hang from a gathered waist in a few big folds."""
import numpy as np
from headtex import nz
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
# the toes of the left foot, big one first: where each lies across the foot, how far it reaches, half the size of its nail, how far back its knuckle is
TOES=np.array([(.1750,.2300,.0080,.0085,.021),(.1965,.2300,.0050,.0058,.019),(.2130,.2225,.0047,.0053,.018),(.2272,.2125,.0044,.0049,.017),(.2420,.2000,.0040,.0043,.015)])
FOOT=nz(np.array([.0686,0,.9976]))
def foot(p,n):
    """moves the skin of a left foot along its normals n: the tendons that fan out to the toes, their knuckles, a big toe that is one. Returns that, and for the skin shader: metres to the nearest toe knuckle, top or sole, nail, how much of a foot it is"""
    s=p@FOOT;q=p.copy();on=S3(.115,.075,p[:,1]);top=S3(-.05,.55,n[:,1])
    spot=lambda c,mm,r:mm*.001*np.exp(-((p-np.array(c))**2).sum(1)/(r*.001)**2)
    o=spot((.157,.030,.150),2,16)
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
