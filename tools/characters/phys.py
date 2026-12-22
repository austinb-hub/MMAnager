"""Reactions worked out with physics (MuJoCo): a jointed body holds a pose with muscle, takes a blow, and gives way."""
import mujoco,numpy as np
from solve import *
SEGS=['hips','spine','chest','neck','head','uarm_r','farm_r','uarm_l','farm_l','thigh_r','shin_r','foot_r','thigh_l','shin_l','foot_l']
PAR=dict(hips=None,spine='hips',chest='spine',neck='chest',head='neck',uarm_r='chest',farm_r='uarm_r',uarm_l='chest',farm_l='uarm_l',thigh_r='hips',shin_r='thigh_r',foot_r='shin_r',thigh_l='hips',shin_l='thigh_l',foot_l='shin_l')
MASS_=dict(hips=12,spine=10,chest=20,neck=1.8,head=5.2,uarm=2.4,farm=2.3,thigh=9.5,shin=3.6,foot=1.1)
REP=dict(uarm_r='uarm2_r',uarm_l='uarm2_l',thigh_r='thigh2_r',thigh_l='thigh2_l') # full-twist bones of the game skeleton
def quat(R):q=Ro.from_matrix(R).as_quat();return np.array([q[3],q[0],q[1],q[2]])
class Body:
    """tag lets two bodies share a scene"""
    def __init__(s,rest,tag=''):
        s.R=rest;s.tag=tag;s.o={b:rest[BI[b],:3,3] for b in SEGS};s.f={b:rest[BI[b],:3,:3] for b in SEGS}
    def xml(s):
        o,f=s.o,s.f;t=s.tag
        def loc(b,p):return f[b].T@(np.array(p)-o[b])
        cap=lambda b,a,c,r,**k:f'<geom type="capsule" fromto="{" ".join("%.4f"%x for x in np.r_[a,c])}" size="{r}" mass="{MASS_[b.split("_")[0]]}"/>'
        G={'hips':cap('hips',(-.075,.02,-.01),(.075,.02,-.01),.115),'spine':cap('spine',(-.055,.06,.01),(.055,.06,.01),.105),
         'chest':f'<geom type="capsule" fromto="-.085 .10 .005 .085 .10 .005" size=".115" mass="13"/><geom type="capsule" fromto="-.125 .225 .015 .125 .225 .015" size=".07" mass="7"/>',
         'neck':cap('neck',(0,.0,.0),(0,.05,.005),.055),'head':cap('head',(0,.07,.025),(0,.115,.03),.088)}
        for k in'rl':
            e=loc('uarm_'+k,s.R[BI['farm_'+k],:3,3]);h=loc('farm_'+k,s.R[BI['hand_'+k],:3,3]);G['uarm_'+k]=cap('uarm',e*.12,e*.95,.047);G['farm_'+k]=f'<geom type="capsule" fromto="{" ".join("%.4f"%x for x in np.r_[h*.1,h*.95])}" size=".038" mass="1.5"/><geom type="sphere" pos="{" ".join("%.4f"%x for x in h*1.28)}" size=".052" mass=".9"/>'
            kn=loc('thigh_'+k,s.R[BI['shin_'+k],:3,3]);an=loc('shin_'+k,s.R[BI['foot_'+k],:3,3]);G['thigh_'+k]=cap('thigh',kn*.12,kn*.93,.073);G['shin_'+k]=cap('shin',an*.06,an*.93,.050);G['foot_'+k]='<geom type="capsule" fromto="-.02 -.045 -.03 -.02 -.050 .15" size=".026" mass=".6"/><geom type="capsule" fromto=".025 -.045 -.03 .025 -.050 .13" size=".026" mass=".5"/>'
        D=dict(hips=0,spine=36,chest=28,neck=2.6,head=1.7,uarm=4.2,farm=1.9,thigh=24,shin=10,foot=3)
        def node(b):
            p=PAR[b];k=b.split('_')[0]
            if p is None:pos=o[b];q=quat(f[b])
            else:pos=loc(p,o[b]);q=quat(f[p].T@f[b])
            j=f'<freejoint name="{t}{b}"/>' if p is None else (f'<joint name="{t}{b}" type="hinge" axis="1 0 0" range="{"-3 150" if k=="farm" else "-150 3"}" limited="true" damping="{D[k]}" armature=".02"/>' if k in('farm','shin') else f'<joint name="{t}{b}" type="ball" damping="{D[k]}" armature=".02" limited="true" range="0 {dict(spine=38,chest=32,neck=42,head=40,uarm=165,thigh=125,foot=45)[k]}"/>')
            return f'<body name="{t}{b}" gravcomp="1" pos="{" ".join("%.5f"%x for x in pos)}" quat="{" ".join("%.6f"%x for x in q)}">{j}{G[b]}'+''.join(node(c) for c in SEGS if PAR[c]==b)+'</body>'
        return node('hips')
def scene(bodies,dt=.001,fr=1.1,self_col=True,wrap=()):
    ex=''.join(f'<exclude body1="{x}" body2="{y}"/>' for x,y in wrap)
    for b in bodies:
        t=b.tag;P=[(x,PAR[x]) for x in SEGS if PAR[x]]+[('head','chest'),('uarm_r','spine'),('uarm_l','spine'),('neck','uarm_r'),('neck','uarm_l'),('chest','hips'),('thigh_r','spine'),('thigh_l','spine'),('thigh_r','thigh_l')];ex+=''.join(f'<exclude body1="{t}{x}" body2="{t}{y}"/>' for x,y in P)
    X=f'''<mujoco><compiler angle="degree" autolimits="true"/><option timestep="{dt}" integrator="implicitfast" gravity="0 -9.81 0" iterations="30"/><default><geom friction="{fr} .02 .002" solref=".012 1" solimp=".88 .97 .004"/></default>
    <worldbody><geom name="floor" type="plane" size="9 9 .1" euler="-90 0 0" friction="{fr} .02 .002" solref=".02 1"/>{"".join(b.xml() for b in bodies)}</worldbody><contact>{ex}</contact></mujoco>'''
    m=mujoco.MjModel.from_xml_string(X);return m,mujoco.MjData(m)
GAIN=dict(hips=0,spine=1300,chest=1000,neck=95,head=60,uarm=170,farm=95,thigh=1000,shin=750,foot=160)
class Player:
    """drives one body toward poses"""
    def __init__(s,m,d,body):
        s.m,s.d,s.b=m,d,body;s.dd=m.dof_damping.copy();t=body.tag;s.bid={b:m.body(t+b).id for b in SEGS};s.jid={b:m.joint(t+b).id for b in SEGS};s.qa={b:m.jnt_qposadr[s.jid[b]] for b in SEGS};s.va={b:m.jnt_dofadr[s.jid[b]] for b in SEGS}
        s.rl={b:(body.f[PAR[b]].T@body.f[b] if PAR[b] else None) for b in SEGS} # joint frames sit in the bind pose
    def targets(s,M):
        """bone matrices of a solved game pose -> joint targets"""
        W={b:M[BI[REP.get(b,b)],:3,:3] for b in SEGS};q={}
        for b in SEGS:
            p=PAR[b]
            if p is None:q[b]=(M[BI['hips'],:3,3].copy(),W[b]);continue
            L=s.rl[b].T@(W[p].T@W[b])
            if b[:4] in('farm','shin'):q[b]=Ro.from_matrix(L).as_rotvec()[0]
            else:q[b]=L
        for k in'rl':q['hand_'+k]=W['farm_'+k].T@M[BI['hand_'+k],:3,:3] # the wrist is not simulated: it keeps to the pose
        return q
    def set(s,q):
        s._q=q
        for b in SEGS:
            a=s.qa[b]
            if PAR[b] is None:s.d.qpos[a:a+3]=q[b][0];s.d.qpos[a+3:a+7]=quat(q[b][1])
            elif np.isscalar(q[b]):s.d.qpos[a]=q[b]
            else:s.d.qpos[a:a+4]=quat(q[b])
    def drive(s,q,qd,tone,root=0.,root_rot=0.):
        s._q=q
        d=s.d
        for b in SEGS:
            v=s.va[b];a=s.qa[b];tb=tone.get(b.split('_')[0],1.);nv=6 if PAR[b] is None else (1 if np.isscalar(q[b]) else 3);s.m.dof_damping[v:v+nv]=s.dd[v:v+nv]*(.30+.70*min(1.,tb));s.m.body_gravcomp[s.bid[b]]=root if PAR[b] is None else min(1.,tone.get(b.split('_')[0],1.))*.95
            if PAR[b] is None:
                d.qfrc_applied[v:v+6]=0
                if root:
                    e=q[b][0]-d.qpos[a:a+3];d.qfrc_applied[v:v+3]=root*(5200*e-560*(d.qvel[v:v+3]-qd))
                if root_rot:
                    R=Ro.from_quat(d.qpos[a+3:a+7][[1,2,3,0]]).as_matrix();e=Ro.from_matrix(R.T@q[b][1]).as_rotvec();d.qfrc_applied[v+3:v+6]=root_rot*(900*e-70*d.qvel[v+3:v+6])
                continue
            k=GAIN[b.split('_')[0]]*tone.get(b.split('_')[0],1.)
            if np.isscalar(q[b]):d.qfrc_applied[v]=k*(q[b]-d.qpos[a])
            else:
                R=Ro.from_quat(d.qpos[a:a+4][[1,2,3,0]]).as_matrix();d.qfrc_applied[v:v+3]=k*Ro.from_matrix(R.T@q[b]).as_rotvec()
    def pose(s):
        """back to the pose description used everywhere else"""
        X=lambda b:s.d.xpos[s.bid[b]].copy();RM=lambda b:s.d.xmat[s.bid[b]].reshape(3,3).copy();I=TURN.T;p={};H,C,N=RM('hips'),RM('chest'),RM('head')
        p['pel']=I@(X('hips')+H[:,1]*.035);p['pf'],p['pu']=I@H[:,2],I@H[:,1];p['cf'],p['cu']=I@C[:,2],I@C[:,1];p['hf'],p['hu']=I@N[:,2],I@N[:,1]
        for i,k in((0,'r'),(1,'l')):
            sh,el=X('uarm_'+k),X('farm_'+k);F=RM('farm_'+k);wr=el+F[:,1]*np.linalg.norm(s.b.R[BI['hand_'+k],:3,3]-s.b.R[BI['farm_'+k],:3,3]);p[f'h{i}']=I@wr;ax=nm(wr-sh);q=el-sh;q=q-ax*(q@ax);p[f'hp{i}']=I@(nm(q) if np.linalg.norm(q)>.02 else -F[:,2])
            hp,kn,an=X('thigh_'+k),X('shin_'+k),X('foot_'+k);p[f'ft{i}']=I@an;ax=nm(an-hp);q=kn-hp;q=q-ax*(q@ax);T=RM('thigh_'+k);p[f'kp{i}']=I@(nm(q) if np.linalg.norm(q)>.02 else T[:,2]);O=RM('foot_'+k);p[f'fd{i}'],p[f'fu{i}']=I@O[:,2],I@O[:,1];p[f'toe{i}']=np.zeros(1);p[f'hup{i}']=I@(F@s._q['hand_'+k])[:,2]
        return p

class Lab:
    """one fighter in the lab"""
    def __init__(s,sv,rest):
        s.sv=sv;s.body=Body(rest);s.m,s.d=scene([s.body]);s.pl=Player(s.m,s.d,s.body)
    def reset(s,q):mujoco.mj_resetData(s.m,s.d);s.pl.set(q);mujoco.mj_forward(s.m,s.d)
    def push(s,b,point,J,dur=.018,t0=0.):
        """a blow: impulse J (Ns, pose space) on a body at a point given in its own frame"""
        s.blow=(s.pl.bid[b],np.array(point,float),TURN@np.array(J,float)/dur,dur,t0)
    def blowforce(s,t):
        s.d.xfrc_applied[:]=0
        if s.blow and s.blow[4]<=t<s.blow[4]+s.blow[3]:
            i,p,F,_,_=s.blow;x=s.d.xpos[i]+s.d.xmat[i].reshape(3,3)@p;c=s.d.xipos[i];s.d.xfrc_applied[i,:3]=F;s.d.xfrc_applied[i,3:]=np.cross(x-c,F)
    def stand(s,ref,hit,tone,T=None,legs=True,lag=.05,fps=60,t0=0.):
        """ref: (times, poses) he is trying to do. the upper body gives, the feet keep to the footwork"""
        tt,p=ref;N=len(tt);Q=[s.pl.targets(s.sv({k:v[i] for k,v in p.items()})) for i in range(N)];s.reset(Q[0]);s.blow=None;s.push(*hit,t0=t0);out=[];dt=s.m.opt.timestep;sub=int(round(1/fps/dt))
        for i in range(N):
            r=s.pl.pose()
            for k in('ft0','ft1','fd0','fd1','fu0','fu1','toe0','toe1','kp0','kp1'):r[k]=p[k][i].copy()
            out.append(r);j=min(i+1,N-1);v=(Q[j][ 'hips'][0]-Q[i]['hips'][0])*fps
            for u in range(sub):
                t=(i+u/sub)/fps;s.blowforce(t);s.pl.drive(Q[j],v,tone(t-t0) if t>=t0 else {},root=tone(t-t0).get('root',1.) if t>=t0 else 1.,root_rot=tone(t-t0).get('turn',1.) if t>=t0 else 1.);mujoco.mj_step(s.m,s.d)
        return tt,{k:np.stack([o[k] for o in out]) for k in out[0]}
    def fall(s,q0,vel,hit,tone,q1=None,T=1.7,fps=60):
        """knocked out: muscle goes, the floor does the rest"""
        s.reset(q0);s.blow=None;s.push(*hit);a=s.pl.va['hips'];s.d.qvel[a:a+3]=TURN@np.array(vel,float);out=[];sub=int(round(1/fps/s.m.opt.timestep))
        for i in range(int(T*fps)+1):
            out.append(s.pl.pose())
            for u in range(sub):t=(i+u/sub)/fps;s.blowforce(t);k=tone(t);s.pl.drive(blendq(q0,q1 or q0,float(SM_((t-.04)/.42))) if u%8==0 or not u else s.pl._q,np.zeros(3),k,root=k.get('root',0.),root_rot=k.get('turn',0.));mujoco.mj_step(s.m,s.d)
        return np.arange(len(out))/fps,{k:np.stack([o[k] for o in out]) for k in out[0]}

SM_=lambda x:min(max(x,0),1)**2*(3-2*min(max(x,0),1))
def blendq(a,b,w):
    q={}
    for k in a:
        if isinstance(a[k],tuple):q[k]=b[k]
        elif np.isscalar(a[k]):q[k]=a[k]*(1-w)+b[k]*w
        elif k[:5]in('thigh','foot_','hand_'):q[k]=slerp(a[k],b[k],w)
        else:q[k]=b[k]
    return q
