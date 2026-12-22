"""Pose description -> world matrices for every bone of the new skeleton."""
import numpy as np
from rigdef import *
TURN=np.array([[0,0,-1],[0,1,0],[1,0,0]],float) # pose space faces +x, right hand on +z; model faces +z, left hand on +x
V=lambda *a:np.array(a,float)
def slerp(A,B_,t):
    d=Ro.from_matrix(A.T@B_).as_rotvec();return A@Ro.from_rotvec(d*t).as_matrix()
def swing(a,b):
    a=nm(a);b=nm(b);c=np.cross(a,b);s=np.linalg.norm(c);k=a@b
    if s<1e-8:return np.eye(3)
    return Ro.from_rotvec(c/s*np.arctan2(s,k)).as_matrix()
def ik(a,b,l1,l2,pole,soft=.997):
    d=b-a;L=np.linalg.norm(d);mx=(l1+l2)*soft
    if L>mx:b=a+d*(mx/L);L=mx
    L=max(L,abs(l1-l2)*1.02+.02);n=nm(b-a);x=(l1*l1-l2*l2+L*L)/(2*L);h=np.sqrt(max(l1*l1-x*x,0));q=nm(pole-n*(pole@n));return a+n*x+q*h,b,q
# what the joints can do, in degrees from the way the body was modelled
LIM=dict(hand=(-128,45),hip=(-42,52),foot_yaw=(-34,42),foot_tip=(-55,44),foot_roll=(-26,26))
def soft(a,lo,hi,m=8.):
    """a limit that is eased into over the last m degrees"""
    f=lambda x,h:x if x<h-m else h-m*np.exp(-(x-(h-m))/m)
    return f(a,hi) if a>(lo+hi)/2 else -f(-a,-lo)
def about(R):
    """turn about the bone, and the rest of the rotation"""
    q=Ro.from_matrix(R).as_quat();n=np.hypot(q[1],q[3]);
    if n<1e-6:return 0.,Ro.from_matrix(R).as_rotvec()
    a=2*np.arctan2(q[1],q[3]);a=(a+np.pi)%(2*np.pi)-np.pi;return np.degrees(a),np.degrees((Ro.from_quat(q)*Ro.from_rotvec([0,a,0]).inv()).as_rotvec())
def ankle(FT,shin,foot0,shin0,sg):
    """keeps a foot where an ankle can put it"""
    B=foot0.T@shin0;t,v=about(shin.T@FT@B);t=sg*soft(sg*t,*LIM['foot_yaw']);v=np.array([soft(v[0],*LIM['foot_tip']),np.clip(v[1],-20,20),sg*soft(sg*v[2],*LIM['foot_roll'])])
    return shin@Ro.from_rotvec(np.radians(v)).as_matrix()@Ro.from_rotvec([0,np.radians(t),0]).as_matrix()@B.T
class Solver:
    def __init__(s,R):
        s.R=R;s.o={b:R[i,:3,3] for b,i in BI.items()};s.r={b:R[i,:3,:3] for b,i in BI.items()};s.L={b:np.linalg.inv(R[PA[i]])@R[i] if PA[i]>=0 else R[i] for b,i in BI.items()}
        d=lambda a,b:np.linalg.norm(s.o[a]-s.o[b]);s.up=d('uarm_l','farm_l');s.fo=d('farm_l','hand_l');s.th=d('thigh_l','shin_l');s.sh=d('shin_l','foot_l');s.arm=s.up+s.fo;s.leg=s.th+s.sh
        s.sho=(s.o['uarm_l']-s.o['chest']);s.hipw=s.o['thigh_l'][0];s.elr={}
        for k in'lr':
            s.elr[k]=nm(s.o['farm_'+k]-s.o['uarm_'+k])
    def shoulders(s,p):
        """rough shoulder positions in pose space for a pose (right, left), before the collar bones move"""
        M=s(dict(p),fast=True);return TURN.T@M[BI['uarm_r'],:3,3],TURN.T@M[BI['uarm_l'],:3,3]
    def __call__(s,p,fast=False,curl=(.9,.9),thumb=None,jaw=0.):
        q={k:(float(np.ravel(v)[0]) if k.startswith('toe') else TURN@np.asarray(v,float)) for k,v in p.items()};M=np.zeros((NB,4,4));M[:,3,3]=1
        def put(b,o,R):M[BI[b],:3,3]=o;M[BI[b],:3,:3]=R
        G=lambda b:M[BI[b]]
        def child(b,R=None):
            m=G(BN[PA[BI[b]]])@s.L[b];put(b,m[:3,3],m[:3,:3] if R is None else R);return m[:3,3]
        P=fr(q['pf'],q['pu']);C=fr(q['cf'],q['cu']);H=fr(q['hf'],q['hu']);hp=q['pel']-P[:,1]*.035
        # keep the planted legs reachable
        for i,k in((0,'r'),(1,'l')):
            h=hp+P@((s.o['thigh_'+k]-s.o['hips']));d=q[f'ft{i}']-h;L=np.linalg.norm(d);mx=s.leg*.992
            if L>mx and q[f'ft{i}'][1]<.2 and d[1]<0:
                hz=np.hypot(d[0],d[2])
                if hz<mx:hp=hp+V(0,min(0,-(np.sqrt(mx*mx-hz*hz)-(-d[1])))*-1 if False else (np.sqrt(mx*mx-hz*hz)+d[1]),0)
        put('hips',hp,P);child('spine',slerp(P,C,.30));child('spine2',slerp(P,C,.65));child('chest',C);child('neck',slerp(C,H,.42));child('head',H);child('jaw');child('eye_l');child('eye_r')
        for i,k in((0,'r'),(1,'l')):
            sg=1 if k=='l' else -1;clR=C@s.r['chest'].T@s.r['clav_'+k];child('clav_'+k,clR);sh=(G('clav_'+k)@s.L['uarm_'+k])[:3,3]
            if fast:put('uarm_'+k,sh,C);continue
            h=q[f'h{i}'];pole=q[f'hp{i}']
            dd=h-sh;LL=np.linalg.norm(dd) # a fist cannot go through its own shoulder
            if LL<.19:dd=dd+C[:,2]*(.19-LL)*1.6;h=sh+dd*max(1.,.165/np.linalg.norm(dd))
            e,_,_=ik(sh,h,s.up,s.fo,pole);ua=C.T@nm(e-sh);r0=s.r['chest'].T@V(sg*.45,-.85,.12);sw=swing(r0,ua);rv=Ro.from_matrix(sw).as_rotvec()
            # collar bone follows the arm: up when it lifts, forward when it reaches
            rch=np.clip((np.linalg.norm(h-sh)/s.arm-.72)/.28,0,1);el=np.clip(ua[1]+.35,0,1.2);fwd=np.clip(ua[2],-.4,1)
            add=Ro.from_euler('zy',[sg*(26*el),-sg*(17*rch*max(fwd,0)+6*fwd)],degrees=True).as_matrix();clR=C@add@s.r['chest'].T@s.r['clav_'+k];child('clav_'+k,clR);sh=(G('clav_'+k)@s.L['uarm_'+k])[:3,3]
            e,h,pq=ik(sh,h,s.up,s.fo,pole);U=fr(-pq,e-sh);F=fr(-pq,h-e);base=clR@s.L['uarm_'+k][:3,:3];S=swing(base[:,1],U[:,1])@base;put('uarm_'+k,sh,slerp(S,U,.45));put('uarm2_'+k,sh+(e-sh)*(s.L['uarm2_'+k][1,3]/s.up),U)
            put('farm_'+k,e,F);HR=fr(q[f'hup{i}'],h-e);Bh=s.r['hand_'+k].T@s.r['farm_'+k];tw,_=about(F.T@HR@Bh);HR=F@Ro.from_rotvec([0,np.radians(sg*soft(((sg*tw+42+180)%360)-180-42,*LIM['hand'])),0]).as_matrix()@Bh.T
            put('farm2_'+k,e+(h-e)*(s.L['farm2_'+k][1,3]/s.fo),slerp(F,HR,.55));put('hand_'+k,h,HR)
        if fast:return M
        for i,k in((0,'r'),(1,'l')):
            sg=1 if k=='l' else -1;o=(G('hips')@s.L['thigh_'+k])[:3,3];pol=q[f'kp{i}'];lb=P@s.L['thigh_'+k][:3,:3]
            for _ in range(2): # the knee points where the hip lets it
                kn,a,pq=ik(o,q[f'ft{i}'],s.th,s.sh,pol,.998);T=fr(pq,kn-o);Z=swing(lb[:,1],T[:,1])@lb;tw=np.degrees(np.arctan2(np.cross(Z[:,2],T[:,2])@T[:,1],Z[:,2]@T[:,2]));t2=sg*soft(sg*tw,*LIM['hip'])
                if abs(t2-tw)<.05:break
                pol=Ro.from_rotvec(T[:,1]*np.radians(t2-tw)).as_matrix()@pq
            T=fr(pq,kn-o);N=fr(pq,a-kn);base=P@s.L['thigh_'+k][:3,:3];S=swing(base[:,1],T[:,1])@base
            put('thigh_'+k,o,slerp(S,T,.5));put('thigh2_'+k,o+(kn-o)*(s.L['thigh2_'+k][1,3]/s.th),T);put('shin_'+k,kn,N);put('shin2_'+k,kn+(a-kn)*(s.L['shin2_'+k][1,3]/s.sh),N)
            up=nm(q[f'fu{i}']);fd=nm(q[f'fd{i}']);t=q[f'toe{i}'];z=nm(fd-up*t);y=nm(up+fd*t);x=nm(np.cross(y,z));z=np.cross(x,y);FT=ankle(np.stack([x,y,z],1),N,s.r['foot_'+k],s.r['shin_'+k],sg);put('foot_'+k,a,FT)
            child('toes_'+k,FT@Ro.from_euler('x',-np.arctan(np.clip(t,0,.9))*.9).as_matrix() if a[1]<.24 else FT)
        for i,k in((0,'r'),(1,'l')):
            c=q.get(f'cl{i}',curl[i]);loc=fingers(k,float(np.ravel(c)[0]) if not np.isscalar(c) else c,None if thumb is None else thumb)
            for f in('thumb','index','middle','ring','pinky'):
                for j in'123':b=f'{f}{j}_{k}';m=G(BN[PA[BI[b]]])@s.L[b];put(b,m[:3,3],m[:3,:3]@loc[b].as_matrix())
        return M
