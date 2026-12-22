"""Clips from motion capture and from keyed poses, all in the same pose description."""
import sys,numpy as np
from scipy.ndimage import gaussian_filter1d as gf
from bvh import load,OFF
from scipy.interpolate import CubicSpline
from solve import *
KP=['pel','h0','h1','ft0','ft1'];KD=['pf','pu','cf','cu','hf','hu','hp0','hp1','hup0','hup1','kp0','kp1','fd0','fd1','fu0','fu1'];KS=['toe0','toe1']
_c={}
_ref={}
def standing(name):
    """how the performer's joints sit when he just stands: lets any capture skeleton be read the same way"""
    k=name.split('_')[0]
    if k not in _ref:
        n,par,P,R,f=clip_({'Male2':'Male2_A1_Stand','Male1':'Male1_A1_Stand','Female1':'Female1_A01_Stand'}[k]);I={a:i for i,a in enumerate(n)};m=slice(5,40);p=P[m].mean(0);r={a:Ro.from_matrix(R[m,I[a]]).mean().as_matrix() for a in I}
        s=(p[I['LeftUpLeg']]-p[I['RightUpLeg']]+p[I['LeftArm']]-p[I['RightArm']])*[1,0,1];s=unit(s);F=np.stack([s,[0,1,0],np.cross(s,[0,1,0])],1);o={a:r[a].T@F for a in('Hips','Spine1','Head')}
        for sd,g in(('Left',1),('Right',-1)):o[sd+'Hand']=r[sd+'Hand'].T@(g*s);o[sd+'pitch']=np.arcsin(unit(p[I[sd+'ToeBase']]-p[I[sd+'Foot']])[1])
        _ref[k]=o
    return _ref[k]
def clip_(n):
    if n not in _c:_c[n]=load(n)
    return _c[n]
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def mocap(sv,name,t0,t1,fps=60,speed=1.,face_at=None,mirror=False,face='body',sm=1.5):
    """reads a stretch of motion capture. face_at: time whose heading becomes straight ahead. returns times and pose arrays, hips over the origin"""
    n,par,P,R,f=clip_(name);I={a:i for i,a in enumerate(n)};T=(t1-t0)/speed;m=int(round(T*fps));tt=np.linspace(0,T,m+1);src=(t0+tt*speed)*f;i0=np.clip(src.astype(int),0,len(P)-2);w=np.clip(src-i0,0,1)
    P=gf(P,sm*f/120,axis=0) if sm else P;lo,hi=max(0,int(src[0])-4),min(len(P),int(src[-1])+6);tb=np.arange(lo,hi);acc=name[0].isalpha()
    X=(lambda k:CubicSpline(tb,P[lo:hi,I[k]])(np.minimum(src,hi-1))) if f<100 else (lambda k:P[i0,I[k]]*(1-w)[:,None]+P[i0+1,I[k]]*w[:,None])
    def Q(k):
        a,b=R[i0,I[k]],R[i0+1,I[k]];d=Ro.from_matrix(np.einsum('nji,njk->nik',a,b)).as_rotvec();return a@Ro.from_rotvec(d*w[:,None]).as_matrix()
    j=int(round(((face_at if face_at is not None else t0)-t0)/speed*fps));j=min(max(j,0),m)
    side=(X('LeftArm')-X('RightArm')+1.2*(X('LeftUpLeg')-X('RightUpLeg')))[j]
    fw=np.cross(side,[0,1,0])*[1,0,1]
    if face=='hands':fw=((X('LeftHand')+X('RightHand'))/2-X('Hips'))[j]*[1,0,1]
    if isinstance(face,(int,float)):a=np.radians(face);fw=unit(fw);fw=fw*np.cos(a)+np.cross([0,1,0],fw)*np.sin(a)
    fw=unit(fw);rt=np.cross(fw,[0,1,0]);B_=np.stack([fw,[0,1,0],rt]);L=lambda a:a@B_.T
    leg=np.linalg.norm(P[0,I['LeftLeg']]-P[0,I['LeftUpLeg']])+np.linalg.norm(P[0,I['LeftFoot']]-P[0,I['LeftLeg']]);arm=np.linalg.norm(P[0,I['LeftForeArm']]-P[0,I['LeftArm']])+np.linalg.norm(P[0,I['LeftHand']]-P[0,I['LeftForeArm']]);k=sv.leg/leg;ka=sv.arm/arm
    gy=np.percentile(np.minimum(P[:,I['LeftFoot'],1],P[:,I['RightFoot'],1]),4);O=(X('LeftUpLeg')+X('RightUpLeg'))/2;o0=O[0]*[1,0,1]+[0,gy,0]
    pos=lambda a:L(a-o0)*k+[0,.074,0];p={};sr=lambda M:np.stack([gf(M[:,:,c],1.2,axis=0) for c in range(3)],2) if len(M)>4 else M
    HR,CR,NR=sr(Q('Hips')),sr(Q('Spine1')),sr(Q('Head'))
    if acc:so=standing(name);HR,CR,NR=HR@so['Hips'],CR@so['Spine1'],NR@so['Head']
    p['pel']=pos(O)+L(HR[:,:,1])*.035;p['pf'],p['pu']=L(HR[:,:,2]),L(HR[:,:,1]);p['cf'],p['cu']=L(CR[:,:,2]),L(CR[:,:,1]);p['hf'],p['hu']=L(NR[:,:,2]),L(NR[:,:,1])
    for i,s in((0,'Right'),(1,'Left')):
        sh,el,ha=X(s+'Arm'),X(s+'ForeArm'),X(s+'Hand');p[f'_h{i}']=L(ha-sh)*ka;ax=unit(ha-sh);q=el-sh;q=q-ax*np.einsum('ij,ij->i',q,ax)[:,None];ln=np.linalg.norm(q,axis=1);prev=None;q=L(q)
        for a in range(len(q)):
            if ln[a]<.025 and prev is not None:q[a]=prev
            prev=q[a]
        p[f'hp{i}']=unit(q);hh,kn,an,to=X(s+'UpLeg'),X(s+'Leg'),X(s+'Foot'),X(s+'ToeBase');p[f'ft{i}']=pos(an);ax=unit(an-hh);q=kn-hh;q=q-ax*np.einsum('ij,ij->i',q,ax)[:,None];ln=np.linalg.norm(q,axis=1);fd=L(to-an);fr_=L(Q(s+'Foot')[:,:,2]);q=L(q)
        h_=np.clip(ln/.05,0,1)[:,None];q=unit(unit(q)*h_+unit(fr_*[1,.2,1])*(1-h_));p[f'kp{i}']=q
        rest=so[s+'pitch'] if acc else -.42
        F=unit(fd);pit=np.arcsin(np.clip(F[:,1],-1,1))-rest;up_=np.zeros_like(F)+[0,1,0];hz=F*[1,0,1];low=(p[f'ft{i}'][:,1]<.30)
        # planted foot: flat direction plus heel lift. raised foot: full direction
        z=unit(fd);x=unit(np.cross(unit(kn-an)@B_.T if False else L(kn-an),z));y=np.cross(z,x);c,s_=np.cos(-rest),np.sin(-rest);zz=z*c+y*s_;yy=y*c-z*s_
        b=np.clip((p[f'ft{i}'][:,1]-.16)/.14,0,1)[:,None];p[f'fd{i}']=unit(unit(hz)*(1-b)+zz*b);p[f'fu{i}']=unit(up_*(1-b)+yy*b);p[f'toe{i}']=np.clip(np.tan(np.clip(-pit,-.2,1.1)),-.15,1.2)[:,None]*(1-b)
        p[f'hup{i}']=L(sr(Q(s+'Hand'))@so[s+'Hand']) if acc else np.zeros_like(F)+(V(.75,.35,.5) if i==0 else V(.75,.35,-.5))
    q0=[{a:b[t] for a,b in p.items() if a[0]!='_' } for t in range(m+1)];h=np.zeros((2,m+1,3))
    for t in range(m+1):
        d=dict(q0[t]);d['h0']=d['h1']=d['pel'];a,b=sv.shoulders(d);h[0,t],h[1,t]=a+p['_h0'][t],b+p['_h1'][t]
    p['h0'],p['h1']=h;del p['_h0'],p['_h1']
    if mirror:p=mir(p)
    return tt,p
def mir(p):
    q={}
    for a,b in p.items():
        c=a[:-1]+{'0':'1','1':'0'}[a[-1]] if a[-1] in'01' else a;q[c]=b*np.array([1,1,-1.]) if b.shape[-1]==3 else b
    return q
def norm(p):
    for a in KD:
        if a in p:p[a]=unit(p[a])
    return p
SM=lambda x:np.clip(x,0,1)**2*(3-2*np.clip(x,0,1))
def fix_feet(tt,p,thr=.35,hmax=.17):
    """hold planted feet still"""
    f=1/(tt[1]-tt[0])
    for i in'01':
        a=p['ft'+i];v=np.linalg.norm(np.gradient(a,axis=0),axis=1)*f;on=(v<thr)&(a[:,1]<hmax)
        k=0
        while k<len(on):
            if on[k]:
                e=k
                while e+1<len(on) and on[e+1]:e+=1
                if e-k>=2:
                    m=a[k:e+1].mean(0);hz=a[k:e+1].copy();hz[:]=[m[0],0,m[2]];hz[:,1]=np.maximum(a[k:e+1,1],.068);d=hz-a[k:e+1];r=max(2,int(.05*f));a[k:e+1]=hz
                    for q in range(1,r+1):
                        w=1-SM(q/(r+1))
                        if k-q>=0 and not on[k-q]:a[k-q]+=d[0]*w
                        if e+q<len(a) and not on[e+q]:a[e+q]+=d[-1]*w
                k=e+1
            else:k+=1
        a[:,1]=np.maximum(a[:,1],.066)
    return p
def frame_(p,i):return {a:b[i].copy() for a,b in p.items()}
def ease_to(tt,p,A=None,Z=None,tin=.12,tout=.2):
    """bend the ends of a clip onto given poses"""
    T=tt[-1]
    for a in p:
        x=p[a].copy();o=x.copy()
        if A is not None:w=1-SM(tt/tin);o+=(np.asarray(A[a]).reshape(-1)-x[0])*w[:,None]
        if Z is not None:w=SM((tt-(T-tout))/tout);o+=(np.asarray(Z[a]).reshape(-1)-x[-1])*w[:,None]
        p[a]=o
    return norm(p)
def bump(tt,c,a,b):
    """0..1..0 centred on c, rising over a, falling over b"""
    return np.where(tt<c,SM((tt-(c-a))/a),SM(((c+b)-tt)/b))
