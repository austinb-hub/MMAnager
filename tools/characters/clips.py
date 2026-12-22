"""Every clip in the game: motion capture where it exists, keyed poses for the rest, all bent onto the same stance."""
from motion import *
import moves
from moves import S,P,mv,V as VV
FPS=30
CURL=dict(ice=.6,ko_back=.45,ko_front=.45,rest=.35,sit=.5,takedown_att=.6,takedown_def=.7,sprawl_att=.6,choke_top=.85,choke_bottom=.5,dejected=.45,run=.7,get_up=.6,mount_bottom_idle=.7)
S_=lambda p:{a:np.atleast_1d(np.asarray(b,float)).reshape(-1) for a,b in p.items()}
class Clips:
    def __init__(s,sv):
        s.sv=sv;s.S=norm({a:b[None] for a,b in S_(S).items()});s.S={a:b[0] for a,b in s.S.items()};s.done={};M=sv(s.S);s.gl=[];C=M[BI['chest']]
        for i,k in((0,'r'),(1,'l')):s.gl.append(TURN@s.S[f'h{i}']-M[BI['head'],:3,3])
    def guard(s,p,i,w,off=(0,0,0)):
        """lift hand i to the guard where w is 1"""
        n=len(p['pel']);w=np.broadcast_to(w,(n,))
        for t in range(n):
            C=s.sv({a:b[t] for a,b in p.items()},fast=True)[BI['head'],:3,3];g=TURN.T@(C+s.gl[i])+off;p[f'h{i}'][t]=p[f'h{i}'][t]*(1-w[t])+g*w[t]
            for q in('hp','hup'):p[f'{q}{i}'][t]=p[f'{q}{i}'][t]*(1-w[t])+s.S[f'{q}{i}']*w[t]
        return norm(p)
    def aim(s,tt,p,k,t,to,a=.07,b=.10):
        """make limb k pass through a point at time t"""
        i=np.argmin(np.abs(tt-t));d=np.array(to,float)-p[k][i];p[k]=p[k]+d*bump(tt,t,a,b)[:,None];return p
    def recentre(s,p,at=0):
        o=p['pel'][at]*[1,0,1]-s.S['pel']*[1,0,1]
        for a in KP:p[a]=p[a]-o
        return p
    def set_dir(s,tt,p,k,v,t,a=.08,b=.12):
        w=bump(tt,t,a,b)[:,None];p[k]=p[k]*(1-w)+np.array(v,float)*w;return norm(p)
    def keyed(s,name,fps=FPS):
        tt,o=moves.sample(name,fps);return tt,{a:np.asarray(b,float).reshape(len(tt),-1) for a,b in o.items()}
    def overlap(s,tt,p,loop):
        """head leads, hands and chest arrive a touch later"""
        if tt[-1]<.35:return p
        f=1/(tt[1]-tt[0])
        def sh(x,d):
            if loop:T=tt[-1];return np.stack([np.interp((tt-d)%T,tt,x[:,c]) for c in range(x.shape[1])],1)
            r=SM(np.minimum(tt,tt[-1]-tt)/.12);return np.stack([np.interp(tt-d*r,tt,x[:,c]) for c in range(x.shape[1])],1)
        for a in('cf','cu'):p[a]=sh(p[a],.012)
        for a in('hf','hu'):p[a]=sh(p[a],.03)
        return norm(p)
    def combo(s):
        D=s.done;seq=[('jab',.0,.34),('cross',.02,.42),('hook',.05,None)];T=[];O=None;off=0;hits=[]
        for n,a,b in seq:
            tt,p,inf=D[n];m=(tt>=a)&(tt<=(b or 9));q={k:x[m] for k,x in p.items()};t=tt[m]-a
            hits.append(round((0 if O is None else (len(O['pel'])-6)/60)+inf['hit']-a,3))
            if O is None:O=q;T=t
            else:
                r=6;w=SM(np.arange(1,r+1)/(r+1))[:,None]
                for k in O:O[k]=np.concatenate([O[k][:-r],O[k][-r:]*(1-w)+q[k][:r]*w,q[k][r:]])
        n=len(O['pel']);tt=np.arange(n)/60;pad=24;e=s.S
        for k in O:O[k]=np.concatenate([O[k],np.repeat(np.asarray(e[k]).reshape(1,-1),pad,0)])
        tt=np.arange(n+pad)/60;O['pel'][-pad:,1]-=.03*np.sin(np.linspace(0,np.pi,pad));O=ease_to(tt,norm(O),s.S,s.S,.08,.10);D['bag_combo']=(tt,O,dict(loop=True,hit=None,hits=hits));print('combo',hits,tt[-1])
    def run(s):
        n,par,P_,R,f=clip_('16_35');I={a:i for i,a in enumerate(n)};z=gf(P_[:,I['LeftFoot'],1]-P_[:,I['RightFoot'],1],3);up=np.nonzero((z[:-1]<0)&(z[1:]>=0))[0]/f
        if len(up)<2:a,b=.1,.1+.72
        else:a,b=up[0],up[1]
        tt,p=mocap(s.sv,'16_35',a,b,60,1.0,sm=2);u=(tt/tt[-1])[:,None];mean=p['pel'].mean(0);drift=(p['pel'][-1]-p['pel'][0])*[1,0,1]
        for k in KP:p[k]=p[k]-u*drift
        for k in p:p[k]=p[k]-u*(p[k][-1]-p[k][0])
        c=p['pel'].mean(0)*[1,0,1]
        for k in KP:p[k]=p[k]-c
        for i in(0,1):p[f'hup{i}']=p[f'hup{i}']*0+(V(.2,.4,.9) if i==0 else V(.2,.4,-.9))
        s.done['run']=(tt,norm(p),dict(loop=True,hit=None));print('run cycle %.2f'%(b-a),'speed %.1f'%(np.linalg.norm(drift)/(b-a)))
    def ground(s,V0_,W_,groups,IB):
        """nothing goes through the floor: lift feet, hands or the whole body by what is missing"""
        from scipy.ndimage import maximum_filter1d
        for n,(tt,p,m) in s.done.items():
            for it in range(3):
                d={k:np.zeros(len(tt)) for k in groups}
                for i in range(len(tt)):
                    A=s.sv(frame_(p,i))@IB
                    for k,(ix,_) in groups.items():d[k][i]=max(0,-.001-float(lbs(V0_[ix],W_[ix],A)[:,1].min()))
                if max(x.max() for x in d.values())<.004:break
                f=1/(tt[1]-tt[0]);sm=lambda x:gf(maximum_filter1d(x,3),.03*f) if x.max()>.002 else x*0
                for k,(_,ch) in groups.items():p[ch]=p[ch]+np.array([0,1,0])*sm(d[k])[:,None]
    def sample(s,n,curl=.92):
        tt,p,m=s.done[n];curl=CURL.get(n,curl) if curl>.5 else curl;Ms=[s.sv(frame_(p,i),curl=(curl,curl)) for i in range(len(tt))];return tt,Ms
