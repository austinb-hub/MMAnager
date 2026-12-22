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
    def delta(s,base,name,t0,t1,speed=1.,amt=1.,fps=FPS,only=None,hands=1.,feet=0.):
        """the liveliness of a mocap stretch, laid over a chosen pose; closes into a loop"""
        tt,p=mocap(s.sv,name,t0,t1,fps,speed,sm=3)
        if (p['ft1'][:,0]-p['ft0'][:,0]).mean()<0:p=mir(p)
        u=(tt/tt[-1])[:,None];b=S_(base);o={}
        for a in p:
            x=p[a]-u*(p[a][-1]-p[a][0]);x=x-x.mean(0);k=amt*(hands if a[0]=='h' and a[1] in'01pu' and a not in('hu',) else (feet if a[:2] in('ft','to','fd','fu') else 1.))
            o[a]=b[a]+x*k
        return tt,norm(o)
    def keyed(s,name,fps=FPS):
        tt,o=moves.sample(name,fps);return tt,{a:np.asarray(b,float).reshape(len(tt),-1) for a,b in o.items()}
    # ------------------------------------------------------------ strikes
    def strike(s,name,src,t0,t1,th,speed,hand,to,guard_w=1.,face=None,mirror=False,tin=.10,tout=.22,hup=(0,1,0),pole=None,post=None,wind=.16,rec=.16,feet=True,turn='body',pely=0.,plant=0.):
        tt,p=mocap(s.sv,src,t0,t1,60,speed,face_at=face if face is not None else t0,mirror=mirror,face=turn);t=(th-t0)/speed;p=s.recentre(p,0);p['pel']=p['pel']+[0,pely,0]
        if plant:
            tv=(p['pel']-s.S['pel'])*[1,0,1]*plant
            for a in('pel','h0','h1'):p[a]=p[a]-tv
            for a in('ft0','ft1'):p[a]=p[a]*(1-plant)+s.S[a]*plant
            for a in('fd0','fd1','kp0','kp1','fu0','fu1'):p[a]=unit(p[a]*(1-plant)+s.S[a]*plant)
        p=fix_feet(tt,p) if feet else p
        o=1-hand;s.guard(p,o,guard_w,(-.13,.0,.05) if o==1 else (-.02,.0,-.02));w=1-bump(tt,t,wind,rec);s.guard(p,hand,w*.9);p=ease_to(tt,p,s.S,s.S,tin,tout)
        # the face stays on the target
        for q,v in(('hf',s.S['hf']),('hu',s.S['hu'])):p[q]=p[q]*.35+np.array(v)*.65
        p=norm(p);s.aim(tt,p,f'h{hand}',t,to)
        if hup is not None:s.set_dir(tt,p,f'hup{hand}',hup,t)
        if pole is not None:s.set_dir(tt,p,f'hp{hand}',pole,t)
        if post:post(tt,p,t)
        s.done[name]=(tt,p,dict(loop=False,hit=round(t,3)))
    def kick(s,name,src,t0,t1,th,speed,to,face,h=1.,lean=1.,tout=.42,foot=0,tail=.36,mirror=False,post=None,turn='body'):
        tt,p=mocap(s.sv,src,t0,t1,60,speed,face_at=face,mirror=mirror,face=turn);p=s.recentre(p,0);t=(th-t0)/speed;fz=f'ft{foot}';o=f'ft{1-foot}'
        # after the kick the leg comes back behind him instead of stepping through
        n=int(tail*60);add=np.arange(1,n+1)/60+tt[-1];tt=np.r_[tt,add];p={a:np.concatenate([b,np.repeat(b[-1:],n,0)]) for a,b in p.items()}
        y=p[fz][:,1];p[fz][:,1]=np.where(y>.25,.25+(y-.25)*h,y)
        for q in('cu','pu'):p[q]=unit(p[q]*[lean,1,lean])
        for i in(0,1):s.guard(p,i,.75 if i==foot else 1.,(-.12,-.01,.04) if i==1 else (0,-.02,0))
        T=tt[-1];sup=p[o].copy();p=ease_to(tt,p,s.S,s.S,.14,tout+.0)
        # arc the returning foot off the floor
        ret=np.clip((tt-(T-tout))/tout,0,1);p[fz][:,1]+=.10*np.sin(np.pi*ret)*(ret>0)
        k=np.clip((tt-(T-.24))/.24,0,1);p[o][:,1]+=.03*np.sin(np.pi*k)
        for q,v in(('hf',s.S['hf']),('hu',s.S['hu'])):p[q]=p[q]*.4+np.array(v)*.6
        p=norm(p);s.aim(tt,p,fz,t,to,.10,.12)
        if post:post(tt,p,t)
        s.done[name]=(tt,p,dict(loop=False,hit=round(t,3)))
    def build(s):
        D=s.done
        def loop(n,r):D[n]=(*r,dict(loop=True,hit=None))
        loop('idle',s.delta(S,'14_02',39.60,40.70,1.0,.85,hands=.75));T=moves.tired;loop('idle_tired',s.delta(T,'14_02',39.60,40.70,.55,1.25,hands=1.0));loop('idle_hurt',s.delta(moves.hurt,'13_17',26.15,27.15,.72,1.0,hands=.8))
        s.strike('jab','14_01',17.58,18.02,17.82,1.18,1,(.74,1.515,-.03),face=17.82,pole=(-.1,-.8,-.7),tout=.20)
        s.strike('cross','14_01',17.86,18.50,18.09,1.12,0,(.81,1.515,-.03),face=17.86,pole=(-.1,-.65,.8),tout=.26)
        s.strike('hook','14_02',37.0,37.58,37.315,1.12,1,(.50,1.52,.0),face=36.95,mirror=True,hup=(.4,.9,.15),pole=(.25,.10,-1),wind=.14,rec=.18,tout=.24)
        s.strike('uppercut','17_10',17.80,18.46,18.085,1.10,0,(.50,1.47,.0),face=18.2,hup=(.95,.1,0),pole=(-.3,-1,.35),wind=.20,rec=.18,tout=.26,plant=.85)
        s.strike('body_cross','14_01',17.86,18.50,18.09,1.05,0,(.78,1.13,-.02),face=17.86,pole=(-.1,-.65,.8),tout=.28,post=lambda tt,p,t:s.dip(tt,p,t,-.13,.42))
        s.kick('head_kick','135_07',.52,1.36,.985,1.10,(.78,1.60,-.02),.40,1.,.9)
        s.kick('body_kick','135_07',.54,1.33,.975,1.16,(.84,1.12,-.02),.40,.72,.72,tail=.30,tout=.38)
        s.kick('low_kick','135_07',.58,1.24,.955,1.30,(.80,.50,-.02),.40,.24,.45,tail=.24,tout=.34,post=lambda tt,p,t:s.dip(tt,p,t,-.05,.10))
        s.kick('front_kick','135_04',2.78,3.40,3.125,1.12,(.97,1.06,.0),2.75,.92,.8,tail=.32,tout=.40)
        for n in moves.A:
            if n in D:continue
            a=moves.A[n];tt,p=s.keyed(n,60 if a['hit'] and not a['loop'] and a['keys'][-1][0]<1.0 else FPS);p=s.overlap(tt,p,a['loop']);D[n]=(tt,p,dict(loop=bool(a['loop']),hit=a['hit'],root=a.get('root')))
        s.combo();s.run();s.life()
        return D
    def dip(s,tt,p,t,dy,lean):
        w=bump(tt,t,.16,.22)[:,None];p['pel']=p['pel']+w*[0,dy,0];p['cu']=unit(p['cu']+w*[lean,0,0]);o=1
        for i in(0,1):
            if i!=0:p[f'h{i}']=p[f'h{i}']+w*[lean*.35,dy-.06,0]
        return p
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
    def life(s):
        """small living movement on the standing and sitting loops"""
        D=s.done;std=moves.std
        def loop(n,r):D[n]=(*r,dict(loop=True,hit=None))
        loop('stand',s.delta(std,'111_28',4.0,7.6,1.,.9,hands=.8));loop('dejected',s.delta(moves.dj,'111_28',8.0,11.4,1.,1.,hands=.8));loop('ref_idle',s.delta(moves.rf,'14_02',39.60,40.70,.6,.7,hands=.7))
        for n,src,a,b,k in(('mount_top_idle','14_02',39.6,40.7,.5),('mount_bottom_idle','14_02',39.6,40.7,.5),('sit','111_28',4.0,5.4,.9),('kneel_talk','111_28',5.0,6.8,.8)):
            tt,p,m=D[n];sp=(b-a)/tt[-1];t2,q=s.delta({x:np.zeros(3) if x[:3]!='toe' else 0. for x in p},src,a,b,sp,1.,fps=1/(tt[1]-tt[0]))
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
