"""The referee, the corner and everybody who just walks around the cage."""
from fc import *
from moves import std,P
def best_loop(sv,name,lo,hi,Ta,Tb,f=30):
    """the stretch whose end matches its start best"""
    tt,p=mocap(sv,name,lo,hi,f,sm=1.5);X=np.concatenate([p[k]-(p['pel']*[1,0,1] if k!='pel' else p['pel']*[1,0,1]) for k in('pel','ft0','ft1','h0','h1')],1);Y=np.gradient(X,axis=0)*4;X=np.concatenate([X,Y],1);b=(9,0,0)
    for i in range(len(X)):
        for j in range(i+int(Ta*f),min(len(X),i+int(Tb*f)+1)):
            e=np.linalg.norm(X[i]-X[j])
            if e<b[0]:b=(e,lo+i/f,lo+j/f)
    return b
class Walk:
    def __init__(s,C):s.C=C;s.sv=C.sv;s.D=C.done
    def cycle(s,name,src,lo,hi,Ta,Tb,travel,upper=None,speed=1.,amt=1.):
        e,a,b=best_loop(s.sv,src,lo,hi,Ta,Tb);tt,p=mocap(s.sv,src,a,b,60,speed,sm=1.5);d=(p['pel'][-1]-p['pel'][0])*[1,0,1];p=rotY(p,yaw_of(d)-np.radians(travel));p=fix_feet(tt,p,.35);d=(p['pel'][-1]-p['pel'][0])*[1,0,1];u=(tt/tt[-1])[:,None]
        for k in KP:p[k]=p[k]-u*d
        for k in p:p[k]=p[k]-(u-.5)*(p[k][-1]-p[k][0])
        c=p['pel'].mean(0)*[1,0,1];shift(p,-c)
        if upper:upper(tt,p)
        s.D[name]=(tt,norm(p),dict(loop=True,hit=None,root=(round(float(d[0]),3),round(float(d[2]),3))));print(name,'%.2f..%.2f err %.2f travel %.2f %.2f in %.2fs'%(a,b,e,d[0],d[2],tt[-1]))
    def oneshot(s,name,src,a,b,speed,travel,upper=None):
        tt,p=mocap(s.sv,src,a,b,60,speed,sm=1.5)
        if upper:upper(tt,p);d=(p['pel'][-1]-p['pel'][0])*[1,0,1];p=rotY(p,yaw_of(d)-np.radians(travel));p=fix_feet(tt,p,.35);d=(p['pel'][-1]-p['pel'][0])*[1,0,1];w=SM(tt/tt[-1])[:,None]
        for k in KP:p[k]=p[k]-w*d
        shift(p,-(p['pel'][0]*[1,0,1]));p=ease_to(tt,norm(p),s.rf,s.rf,.12,.2);s.D[name]=(tt,p,dict(loop=False,hit=None,root=(round(float(d[0]),3),round(float(d[2]),3))))
    def sway(s,name,base,src,a,b,speed=1.,amt=1.,feet=0.):
        tt,p=mocap(s.sv,src,a,b,30,speed,sm=3);u=(tt/tt[-1])[:,None];o={};B={k:np.atleast_1d(np.asarray(v,float)) for k,v in base.items()}
        for k in p:
            x=p[k]-u*(p[k][-1]-p[k][0]);x=x-x.mean(0);o[k]=B[k]+x*(amt if k[:2] not in('ft','to','fd','fu') else feet)
        s.D[name]=(tt,norm(o),dict(loop=True,hit=None))
    def keyed(s,name,keys,**m):
        from pairs import interp
        ks=[(t,{k:np.atleast_1d(np.asarray(v,float)) for k,v in p.items()}) for t,p in keys];tt,p=interp(ks);s.D[name]=(tt,p,dict(loop=False,hit=None,**m))
    def build(s):
        # ready: knees soft, weight forward, hands loose in front of him
        rf=P(std,pel=(-.03,.875,0),pu=(.12,1,0),cu=(.26,1,0),cf=(1,-.2,0),hf=(1,-.08,0),hu=(.05,1,0),h0=(.27,.98,.21),h1=(.27,.98,-.21),hp0=(-1,-.35,.45),hp1=(-1,-.35,-.45),hup0=(.25,.75,.6),hup1=(.25,.75,-.6),ft0=(-.17,.075,.20),ft1=(.13,.072,-.20),fd0=(1,0,.35),fd1=(1,0,-.2),kp0=(1,0,.3),kp1=(1,0,-.2))
        s.rf={k:np.atleast_1d(np.asarray(v,float)) for k,v in rf.items()}
        s.sway('ref_idle',rf,'Male2_A2_Sway',1.2,6.6,1.15,.8)
        low=P(rf,pel=(-.17,.66,0),pu=(.55,1,0),cu=(1,.86,0),cf=(.8,-.95,0),hf=(1,-.45,0),hu=(.4,1,0),h0=(.16,.60,.27),h1=(.21,.60,-.27),hp0=(-.6,.1,1),hp1=(-.6,.1,-1),hup0=(.6,.8,.2),hup1=(.6,.8,-.2),ft0=(-.14,.075,.27),ft1=(.08,.072,-.27),kp0=(1,.2,.35),kp1=(1,.2,-.35))
        s.sway('ref_low',low,'Male2_A2_Sway',1.2,6.6,1.0,.55)
        def ready(tt,p):
            w=.55
            for i,z in((0,.21),(1,-.21)):p[f'h{i}']=p[f'h{i}']*(1-w)+np.array([.24,1.0,z])*w
            p['cu']=unit(p['cu']+[.07,0,0])
        s.cycle('walk','Male1_B3_Walk',.1,6.0,.9,1.35,0.);s.cycle('ref_walk','Male1_B3_Walk',.1,6.0,.9,1.35,0.,ready,1.1);s.cycle('ref_back','Male1_B6_WalkBackwards',.3,8.,.9,1.6,180.,ready,1.15)
        s.cycle('ref_run','Male1_C05_WalkToRun',1.0,2.63,.55,.85,0.,None)
        s.oneshot('ref_side_l','Male1_B22_SideStepLeft',1.95,3.45,1.25,-90.,ready);tt,p,m=s.D['ref_side_l'];s.D['ref_side_r']=(tt,ease_to(tt,mir({k:v.copy() for k,v in p.items()}),s.rf,s.rf,.12,.2),dict(loop=False,hit=None,root=(m['root'][0],-m['root'][1])))
        # step in, wave it off
        r2=P(rf,cu=(.10,1,0),pel=(.0,.90,0));Xc=P(r2,h0=(.40,1.50,-.10),h1=(.44,1.44,.10),hp0=(-.1,-.5,1),hp1=(-.1,-.5,-1),hup0=(.2,1,.2),hup1=(.2,1,-.2),cu=(.18,1,0));O_=P(r2,h0=(.12,1.60,.60),h1=(.12,1.60,-.60),hp0=(-.2,-.8,.5),hp1=(-.2,-.8,-.5),hup0=(-.3,.6,-.6),hup1=(-.3,.6,.6),cu=(.0,1,0),pel=(-.01,.905,0));Xh=P(Xc,h0=(.38,1.62,-.08),h1=(.40,1.56,.12))
        s.keyed('ref_stop',[(0,rf),(.26,Xc),(.52,O_),(.78,Xh),(1.04,O_),(1.30,Xc),(1.58,O_),(2.0,rf)])
        # both hands out, chop: fight
        pt=P(rf,h0=(.12,1.62,.24),hp0=(-.6,-.5,.7),hup0=(-.4,.6,.6),cu=(.10,1,.0),h1=(.24,1.02,-.24));ch=P(rf,h0=(.62,1.05,.08),hp0=(-.2,-.8,.7),hup0=(.1,.3,1),cu=(.36,1,0),pel=(.03,.86,0),cf=(1,-.2,-.25))
        s.keyed('ref_go',[(0,rf),(.42,pt),(.60,pt),(.80,ch),(1.02,ch),(1.6,rf)])
        up=P(std,h0=(.10,1.93,.30),hp0=(-.2,-.3,1),hup0=(-1,0,.2),cu=(.0,1,-.04),hf=(1,.05,.1));s.keyed('ref_raise',[(0,std),(.55,P(up,h0=(.22,1.35,.40))),(1.0,up),(1.5,wobble(up,.01)),(2.4,up),(3.2,up)])
        up1=P(std,h1=(.08,1.96,-.32),hp1=(-.2,-.3,-1),hup1=(-1,0,-.2),cu=(-.02,1,.05),cf=(1,.08,0),hf=(1,.18,0));s.keyed('raised',[(0,std),(.55,P(up1,h1=(.22,1.35,-.42))),(1.0,up1),(1.5,wobble(up1,.01)),(2.4,up1),(3.2,up1)])
        for a,b in(('ref_raise','ref_raise_l'),('raised','raised_r')):tt,p,m=s.D[a];s.D[b]=(tt,mir({k:v.copy() for k,v in p.items()}),dict(m))
        # standing about, winning, losing
        s.sway('stand',P(std,ft0=(-.03,.072,.15),ft1=(.05,.072,-.13)),'Male1_A2_Sway',.4,7.6,1.,.9)
        dj=P(std,cu=(.24,1,0),pu=(.05,1,0),hf=(1,-.75,.1),hu=(.7,1,.05),h0=(.10,.90,.25),h1=(.12,.90,-.25),pel=(-.02,.925,0));s.sway('dejected',dj,'Male2_A2_Sway',.4,6.6,.9,.6)
        def arms(tt,p):
            T=tt[-1]
            for i,z in((0,.30),(1,-.30)):
                w=np.sin(2*np.pi*tt/T*2+(0 if i else .5))[:,None];p[f'h{i}']=np.repeat(np.array([[.04,1.92,z]]),len(tt),0)+w*[.03,.07,0]+(p['pel']-p['pel'].mean(0))*.6;p[f'hp{i}']=np.repeat(np.array([[-.25,-.2,np.sign(z)]]),len(tt),0);p[f'hup{i}']=np.repeat(np.array([[-1,0,np.sign(z)*.3]]),len(tt),0)
            p['cu']=unit(p['cu']+[-.10,0,0]);p['hf']=unit(p['hf']+[0,.25,0]);p['cf']=unit(p['cf']+[0,.1,0])
        s.cycle('win_walk','Male1_B3_Walk',.1,6.0,.9,1.35,0.,arms,1.05)
        c0=P(std,h0=(.04,1.94,.30),h1=(.04,1.94,-.30),hp0=(-.25,-.2,1),hp1=(-.25,-.2,-1),hup0=(-1,0,.3),hup1=(-1,0,-.3),cu=(-.09,1,0),cf=(1,.1,0),hf=(1,.28,0),ft0=(-.05,.08,.19),ft1=(.07,.072,-.19))
        from pairs import interp
        A=lambda p:{k:np.atleast_1d(np.asarray(v,float)) for k,v in p.items()};dn=P(c0,pel=(0,.87,0),h0=(.16,1.62,.36),h1=(.16,1.62,-.36),cu=(.04,1,0));hi=P(c0,pel=(0,1.0,0),ft0=(-.05,.17,.19),ft1=(.07,.16,-.19),toe0=.7,toe1=.7,h0=(.02,2.04,.27),h1=(.02,2.04,-.27))
        tt,p=interp([(0,A(c0)),(.22,A(dn)),(.42,A(hi)),(.60,A(dn)),(.80,A(hi)),(.98,A(dn)),(1.3,A(c0)),(1.9,A(P(c0,cu=(-.12,1,.04),h0=(.02,1.97,.34)))),(2.5,A(P(c0,cu=(-.12,1,-.04)))),(3.0,A(c0))],loop=True);s.D['celebrate']=(tt,p,dict(loop=True,hit=None))
        s.D['ref_walk'][2]['loop']=True
def wobble(p,d):
    q=dict(p);q['pel']=np.asarray(p['pel'])+[0,-d,0];return q
