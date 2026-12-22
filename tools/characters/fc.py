"""The standing half of the fight, built from Ohio State's martial arts captures (one trained fighter, one stance)."""
from clips import *
import clips as _cl
def rotY(p,a):
    c,s=np.cos(a),np.sin(a);R=np.array([[c,0,s],[0,1,0],[-s,0,c]]);return {k:(v@R.T if v.shape[-1]==3 else v) for k,v in p.items()}
def yaw_of(v):return np.arctan2(v[2],v[0])
def shift(p,o):
    for a in KP:p[a]=p[a]+o
    return p
def cut(tt,p,a,b):
    m=(tt>=a-1e-6)&(tt<=b+1e-6);return tt[m]-tt[m][0],{k:v[m].copy() for k,v in p.items()}
def join(parts,f=60,over=.08):
    """string clips together with a short blend"""
    O=None;r=max(2,int(over*f))
    for tt,p in parts:
        if O is None:O={k:v.copy() for k,v in p.items()};continue
        w=SM(np.arange(1,r+1)/(r+1))[:,None]
        for k in O:O[k]=np.concatenate([O[k][:-r],O[k][-r:]*(1-w)+p[k][:r]*w,p[k][r:]])
    n=len(O['pel']);return np.arange(n)/f,norm(O)
class FC(Clips):
    def take(s,src,t0,t1,speed=1.,mirror=False,aim=None,yaw=0.,sm=1.2,origin=None):
        """aim: (limb, time) whose reach points at the opponent. otherwise his gaze does"""
        N=src if src[:4] in('Male','Fema') else 'Male2_'+src;tt,p=mocap(s.sv,N,t0,t1,60,speed,sm=sm)
        if mirror:p=mir(p)
        if aim:
            i=int(round((aim[1]-t0)/speed*60));sh=p['pel'][i];d=p[aim[0]][i]-sh;g=p['hf'][0];a=yaw_of(d)*.75+yaw_of(g)*.25
        else:a=yaw_of(p['hf'][:4].mean(0))
        p=rotY(p,a+np.radians(yaw));return tt,p
    def place(s,p,at=0):
        # feet decide where he stands
        c=(p['ft0'][at]+p['ft1'][at])/2;c0=(s.S['ft0']+s.S['ft1'])/2;return shift(p,(c0-c)*[1,0,1])
    def guard_up(s,tt,p,up=.075,back=.03,keep=1.):
        for i,sg in((0,1),(1,-1)):
            for t in range(len(tt)):
                sh=s.sv.shoulders({k:v[t] for k,v in p.items()})[i];L=np.linalg.norm(p[f'h{i}'][t]-sh)/s.sv.arm;w=(1-SM((L-.62)/.25))*SM((p[f'h{i}'][t][1]-p['pel'][t][1]-.12)/.16);p[f'h{i}'][t]+=w*np.array([-back,up,-sg*.015])*keep
        return p
    def stance(s):
        P_=[]
        for src,t,aim in(('E1_JabLeft',.75,('h1',1.18)),('E4_CrossRight',.35,('h0',.70)),('E16_BodyJabLeft',.35,('h1',.73)),('G15_RoundhouseBodyRight',.2,('ft0',.60))):
            t1=aim[1]+.1;tt,p=s.take(src,t,t1,aim=aim);c=(p['ft0'][0]+p['ft1'][0])/2;shift(p,-c*[1,0,1]);P_.append(frame_(p,0))
        q={k:np.mean([a[k] for a in P_],0) for k in P_[0]};
        for k in KD:q[k]=unit(q[k])
        o=np.array([-.03,0,.02])
        for k in KP:q[k]=q[k]+o
        q['ft0'][1]=max(q['ft0'][1],.085);q['ft1'][1]=.072;q['pel'][1]-=.015;q['cu']=unit(q['cu']+[.07,0,0]);q['hu']=unit(q['hu']+[.10,0,0]);q['hf']=unit(q['hf']+[0,-.10,0])
        s.S=q;sh=s.sv.shoulders(q)
        for i,sg in((0,1),(1,-1)):q[f'h{i}']=q[f'h{i}']+np.array([-.03,.075,-sg*.015])
        M=s.sv(q);s.gl=[TURN@q[f'h{i}']-M[BI['head'],:3,3] for i in(0,1)]
        return q
    def hit(s,name,src,t0,th,t1,limb,to,speed=1.05,mirror=False,tin=.10,tout=.24,yaw=0.,extra=None,a=.09,b=.12,aim=True,lead=None,guard=1.,back=1.4):
        tt,p=s.take(src,t0,t1,speed,mirror,aim=(limb,th) if aim else None,yaw=yaw);t=(th-t0)/speed;tt,p=s.faster(tt,p,t+.05,back);s.place(p);p=fix_feet(tt,p,.30);s.guard_up(tt,p,keep=guard)
        d=(p['pel'][-1]-p['pel'][0])*[1,0,1];T=tt[-1];w=SM((tt-t)/(T-t))[:,None]
        for k in KP:p[k]=p[k]-w*d
        if extra:p=extra(tt,p,t) or p
        p=ease_to(tt,norm(p),s.S,s.S,tin,tout)
        if to is not None:s.aim(tt,p,limb,t,to,a,b)
        s.done[name]=(tt,norm(p),dict(loop=False,hit=round(t,3)));return p
    def faster(s,tt,p,t,k):
        """he demonstrates and holds; a fighter gets back to his guard. everything after t runs k times quicker"""
        T=tt[-1];n=int(round((t+(T-t)/k)*60));new=np.arange(n+1)/60;src=np.where(new<t,new,t+(new-t)*k);e=np.clip((new-t)/.08,0,1);src=np.where(new<t,new,t+(new-t)*(1+(k-1)*e*.5)*(e<1)+((new-t)*k-(k-1)*.04)*(e>=1));src=np.minimum(src,T)
        return new,{a:CubicSpline(tt,b,axis=0)(src) for a,b in p.items()}
    def move(s,name,src,t0,t1,speed=1.,mirror=False,tin=.15,tout=.2,yaw=0.,hold=None,extra=None,**m):
        tt,p=s.take(src,t0,t1,speed,mirror,yaw=yaw);s.place(p);p=fix_feet(tt,p,.30);s.guard_up(tt,p);d=(p['pel'][-1]-p['pel'][0])*[1,0,1];w=SM(tt/tt[-1])[:,None]
        for k in KP:p[k]=p[k]-w*d
        if extra:p=extra(tt,p) or p
        p=ease_to(tt,norm(p),s.S,s.S,tin,tout);s.done[name]=(tt,p,dict(loop=False,hit=None,**m))
    def cycle(s,name,src,t0,t1,speed=1.,base=None,gain=1.,travel=None,yaw=None,mirror=False,guard=True):
        """a stretch that repeats. travel: measured root movement is taken out and written down"""
        tt,p=s.take(src,t0,t1,speed,mirror)
        if travel is not None:
            d=p['pel'][-1]-p['pel'][0];p=rotY(p,yaw_of(d)-np.radians(travel))
        s.place(p);p=fix_feet(tt,p,.30)
        if guard:s.guard_up(tt,p)
        d=(p['pel'][-1]-p['pel'][0])*[1,0,1];u=(tt/tt[-1])[:,None]
        for k in KP:p[k]=p[k]-u*d
        for k in p:p[k]=p[k]-(u-.5)*(p[k][-1]-p[k][0])
        c=(np.concatenate([p['ft0'],p['ft1']]).mean(0)-(s.S['ft0']+s.S['ft1'])/2)*[1,0,1];shift(p,-c)
        if base is not None:
            for k in p:
                m=p[k].mean(0);p[k]=base[k]+(p[k]-m)*gain
        s.done[name]=(tt,norm(p),dict(loop=True,hit=None,root=(round(float(d[0]),3),round(float(d[2]),3))));return d
    # ------------------------------------------------------------ the list
    def build(s):
        S=s.stance();D=s.done
        # everything that is still posed by hand starts and ends in the same stance
        for k in moves.S:moves.S[k]=S[k] if S[k].shape[0]>1 else float(S[k][0])
        s.cycle('idle','E8_Bounce',4.17,5.77,1.,S,1.);s.cycle('idle_calm','D9_WarmUpToReadyToWarmUp',6.30,7.40,.62,S,1.)
        tired=dict(S);tired['cu']=unit(S['cu']+[.16,0,0]);tired['hu']=unit(S['hu']+[.12,0,.03]);tired['pel']=S['pel']+[-.02,-.03,0];tired['h0']=S['h0']+[.03,-.12,.03];tired['h1']=S['h1']+[.0,-.13,-.02]
        s.cycle('idle_tired','E8_Bounce',4.17,5.77,.62,tired,1.25)
        hurt=dict(S);hurt['cu']=unit(S['cu']+[.13,0,.07]);hurt['hu']=unit(S['hu']+[.20,0,.10]);hurt['hf']=unit(S['hf']+[0,-.2,0]);hurt['pel']=S['pel']+[-.05,-.06,.02];hurt['h0']=S['h0']+[.02,-.01,-.03];hurt['h1']=S['h1']+[-.10,.05,.03]
        s.cycle('idle_hurt','E8_Bounce',3.10,4.67,.8,hurt,1.5)
        s.cycle('step_fwd','E3_Advance',.97,1.97,1.55,travel=0.);s.cycle('step_back','E5_Retreat',2.23,3.23,1.55,travel=180.)
        s.cycle('dash_fwd','E4_QuickAdvance',1.10,1.53,1.,travel=0.);s.cycle('dash_back','E6_QuickRetreat',3.20,3.60,1.,travel=180.)
        for n,a in(('step_left','E9_SideStepLeft'),('step_right','E10_SideStepRight')):s.side(n,a)
        up=(0,1,0)
        s.hit('jab','E1_JabLeft',.97,1.18,1.50,'h1',(.80,1.50,-.02),1.0,tout=.20)
        s.hit('cross','E4_CrossRight',.47,.71,1.32,'h0',(.93,1.50,-.02),1.05,tout=.28)
        s.hit('hook','E6_HookRight',.79,1.075,1.66,'h1',(.60,1.52,.02),1.1,mirror=True,tout=.30,a=.10)
        s.hit('uppercut','E7_UppercutLeft',.55,.865,1.50,'h0',(.60,1.47,-.01),1.1,mirror=True,tout=.30,a=.10)
        s.hit('body_cross','E14_BodyCrossRight',.76,1.02,1.62,'h0',(.95,1.17,-.02),1.05,tout=.28)
        s.hit('body_hook','E10_BodyHookRight',.40,.70,1.32,'h1',(.60,1.17,.04),1.08,mirror=True,tout=.28,a=.10)
        s.hit('elbow','E4_CrossRight',.47,.70,1.32,'h0',None,1.05,tout=.28,extra=s.elbow)
        s.hit('head_kick','G9_RoundhouseRightT2',.52,.845,1.60,'ft0',(.86,1.60,.0),1.05,tout=.30,a=.12,b=.12)
        s.hit('body_kick','G15_RoundhouseBodyRight',.27,.585,1.36,'ft0',(.98,1.16,.0),1.05,tout=.30,a=.12,b=.12)
        s.hit('low_kick','G15_RoundhouseBodyRight',.27,.565,1.36,'ft0',(.84,.50,.02),1.15,tout=.30,extra=s.low,a=.10,b=.12)
        s.hit('front_kick','G17_PushKickLeft',2.16,2.84,3.36,'ft1',(1.12,1.05,.0),1.35,tout=.30,a=.15,b=.12)
        s.knee2()
        s.move('block','E17_BlockMiddleHigh',.36,1.42,1.75,tout=.22,extra=s.cover);s.move('block_body','E15_BlockLeftMiddle',.35,1.35,1.6,tout=.22)
        s.move('slip','E19_DodgeLeft',.55,1.62,1.75,tout=.22);s.move('slip_r','E20_DodgeRight',.58,1.75,1.75,tout=.22);s.move('duck','E22_DuckRight',.36,1.30,1.45,mirror=True,tout=.24)
        s.check();return D
    def side(s,n,a):
        tt,p=s.take(a,.2,1.75,1.45);d=p['pel'][-1]-p['pel'][0];s.place(p);p=fix_feet(tt,p,.3);s.guard_up(tt,p);d=d*[1,0,1];w=SM((tt-.12)/(tt[-1]-.35))[:,None]
        for k in KP:p[k]=p[k]-w*d
        s.done[n]=(tt,ease_to(tt,norm(p),s.S,s.S,.17,.18),dict(loop=False,hit=None,root=(round(float(d[0]),3),round(float(d[2]),3))))
    def elbow(s,tt,p,t):
        w=bump(tt,t,.13,.16)[:,None];q=dict(h0=(.34,1.40,-.14),hp0=(1,.02,.55),hup0=(.3,.9,.4))
        for k,v in q.items():p[k]=p[k]*(1-w)+np.array(v)*w
        p['pel']=p['pel']+w*[.08,-.01,0]
    def low(s,tt,p,t):
        y=p['ft0'][:,1];p['ft0'][:,1]=np.where(y>.2,.2+(y-.2)*.36,y);w=bump(tt,t,.2,.3)[:,None]
        for q in('cu','pu'):p[q]=unit(p[q]*[.6,1,.6])
        p['pel']=p['pel']+w*[.02,-.07,0];p['kp0']=unit(p['kp0']+w*[.3,.35,-.2])
    def knee2(s):
        tt,p=mocap(s.sv,'135_04',2.74,3.03,60,1.12);p=rotY(p,yaw_of(p['hf'][:4].mean(0)));s.place(p);n=len(tt);hold=4;k=range(n-1,-1,-1);p={a:np.concatenate([b,np.repeat(b[-1:],hold,0),b[k][1:]]) for a,b in p.items()};tt=np.arange(2*n+hold-1)/60;t=tt[n+1]
        dr=(p['pel']-p['pel'][0])*[1,0,1]*.85
        for a in KP:p[a]=p[a]-dr
        p['ft1']=np.repeat(s.S['ft1'][None],len(tt),0);w=bump(tt,t,.15,.17)[:,None];g=bump(tt,t,.26,.24)[:,None];q=dict(ft0=(.26,.70,.03),fd0=(.2,-1,0),fu0=(1,.2,0),kp0=(1,1.2,.0),cu=(-.20,1,.02),pu=(-.34,1,0),pf=(1,.3,-.05),cf=(1,.12,.1))
        for i in(0,1):s.guard_blend(p,i,1.)
        for a,v in q.items():p[a]=p[a]*(1-w)+np.array(v,float)*w
        for a,v in dict(h0=(.44,1.40,.13),h1=(.48,1.42,-.13),hp0=(-.2,-.6,.8),hp1=(-.2,-.6,-.8)).items():p[a]=p[a]*(1-g)+np.array(v,float)*g
        p['pel']=p['pel']+w*[.16,.03,-.01];p=ease_to(tt,norm(p),s.S,s.S,.08,.14);s.done['knee']=(tt,p,dict(loop=False,hit=round(float(t),3)))
    def guard_blend(s,p,i,w):s.guard(p,i,w)
    def cover(s,tt,p,w=None):
        if w is None:w=np.where(tt<.13,SM(tt/.13),1-SM((tt-.30)/.24))[:,None]
        for i,z in((0,.075),(1,-.075)):
            g=s.sv.R[BI['head'],:3,3]
            for t in range(len(tt)):
                H=TURN.T@s.sv({a:b[t] for a,b in p.items()},fast=True)[BI['head'],:3,3];p[f'h{i}'][t]=p[f'h{i}'][t]*(1-w[t])+(H+[.115,.115,z])*w[t]
            p[f'hp{i}']=p[f'hp{i}']*(1-w)+np.array([.55,-1,.35*(1 if i==0 else -1)])*w
        p['hu']=p['hu']+w*[.12,0,0]
    def check(s):
        tt,p=s.take('G17_PushKickLeft',2.12,2.46,1.45);s.place(p);p=fix_feet(tt,p,.3);s.guard_up(tt,p);n=len(tt);k=range(n-1,-1,-1);p={a:np.concatenate([b,np.repeat(b[-1:],5,0),b[k][1:]]) for a,b in p.items()};tt=np.arange(2*n+4)/60;w=bump(tt,tt[n+2],.2,.2)[:,None]
        p['kp1']=p['kp1']*(1-w)+np.array([.8,.7,-.55])*w;p['ft1']=p['ft1']+w*[-.05,-.06,-.02];p=ease_to(tt,norm(p),s.S,s.S,.06,.10);s.done['check']=(tt,p,dict(loop=False,hit=None))
