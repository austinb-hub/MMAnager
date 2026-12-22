"""Puts the whole move set together."""
import os,pickle,hashlib
from mat import *;from react import *;from refs import *
KEEP=['sit','ice','kneel_talk','kneel_treat','rest']
class Full(FC):
    def build(s,only=None):
        super().build();D=s.done;R=s.sv.R
        for n in KEEP:
            a=moves.A[n];tt,p=s.keyed(n,30);p=s.overlap(tt,p,a['loop']);D[n]=(tt,p,dict(loop=bool(a['loop']),hit=a['hit']))
        s.combo();s.run()
        Walk(s).build()
        for n,src,a,b in(('sit','111_28',4.0,5.4),):pass
        s.shell();lab=Lab(s.sv,R);reactions(s,lab);knockouts(s,lab);soft_things(s,lab);s.risers();matwork(s,Duo(s.sv,R));s.done_with_him()
        for n in D:calm(s.sv,D[n])
        return D
    def crew(s):
        """the few clips the people in clothes need"""
        s.stance();D=s.done
        for n in('kneel_talk','kneel_treat'):
            a=moves.A[n];tt,p=s.keyed(n,30);p=s.overlap(tt,p,a['loop']);D[n]=(tt,p,dict(loop=True,hit=None))
        Walk(s).build()
        for n in D:calm(s.sv,D[n])
        return D
    def shell(s):
        """tight guard: forearms up, chin down, knees soft. physics adds the jolt"""
        S=s.S;N=38;tt=np.arange(N)/60;p={k:np.repeat(np.atleast_1d(S[k])[None],N,0) for k in KP+KD+KS};w=np.where(tt<.12,SM(tt/.12),1-SM((tt-.30)/.26))[:,None]
        p['pel']=p['pel']+w*[-.045,-.055,0];p['cu']=unit(p['cu']+w*[.13,0,0]);p['cf']=unit(p['cf']*(1-.4*w)+w*[.4,-.05,.0]);p=s.cover(tt,norm(p),w) or p;s.done['block']=(tt,norm(p),dict(loop=False,hit=None))
    def risers(s):
        """back up after a knockdown"""
        D=s.done;S=s.S;F_=lambda n:frame_(D[n][1],-1);e=F_('ko_flash');o=e['pel']*[1,0,1]
        A=lambda p,**k:P_(p,**k);x,z=o[0],o[2];h=e['cu']*[1,0,1];h=h/np.linalg.norm(h) # which way his head lies
        r=np.array([-h[2],0,h[0]]);L=lambda a,b,c:o+h*a+np.array([0,b,0])+r*c   # along the body, up, to one side
        sit_=A(e,pel=L(0,.13,0),pf=-h+[0,.5,0],pu=np.array([0,1,0])+h*.45,cf=-h+[0,.1,0],cu=np.array([0,1,0])+h*.15,hf=-h+[0,-.4,0],hu=np.array([0,1,0])-h*.3,h0=L(.34,.09,-.24),h1=L(-.30,.45,.20),hp0=h+[0,.3,0],hp1=r,hup0=[0,1,0],ft0=L(-.42,.075,-.18),ft1=L(-.46,.075,.20),kp0=[0,1,0],kp1=[0,1,0],fd0=-h,fd1=-h,fu0=[0,1,0],fu1=[0,1,0],toe0=[0.],toe1=[0.])
        kn=A(S,pel=(S['pel']+o*1.)*.5*[1,0,1]+[0,.50,0],pu=(.35,1,0),cu=(.85,1,.05),cf=(1,-.8,0),hf=(1,-.55,0),hu=(.4,1,0),h0=S['ft1']*.6+o*.4+[.16,.0,.30],h1=S['ft1']+[.05,.52,-.02],hup0=(0,1,0),ft0=S['ft0']*.7+o*.3+[-.05,.04,0],toe0=[.95],kp0=(1,-.7,.2),ft1=S['ft1'],kp1=(.7,1,-.1))
        kn['h0'][1]=.09;up_=A(S,pel=S['pel']+[-.03,-.17,.03],cu=(.60,1,.10),hf=(1,-.4,.1),h0=S['h0']+[.05,-.38,.06],h1=S['h1']+[.0,-.42,.0]);wb=A(S,pel=S['pel']+[-.05,-.05,-.05],cu=(.22,1,-.12),hu=(.2,1,-.2),h0=S['h0']+[0,-.12,0],h1=S['h1']+[0,-.10,0])
        tt,p=interp([(0,e),(.16,e),(.62,sit_),(.80,sit_),(1.28,kn),(1.45,kn),(1.95,up_),(2.35,wb),(2.7,S)]);D['get_up']=(tt,ease_to(tt,p,e,S,.05,.2),dict(loop=False,hit=None))
        e=F_('ko_body');k2=A(kn,h0=S['h0']+[.10,-.50,.03],h1=S['ft1']+[.05,.52,-.02]);tt,p=interp([(0,e),(.35,wobA(e)),(.95,k2),(1.15,k2),(1.65,up_),(2.05,wb),(2.4,S)]);D['get_up_body']=(tt,ease_to(tt,p,e,S,.05,.2),dict(loop=False,hit=None))
    def done_with_him(s):
        """the winner gets off the man below and stands over him. root: where he ends up"""
        D=s.done;F_=lambda n:frame_(D[n][1],-1);E=1.02;q=lambda **k:P_({a:np.atleast_1d(np.asarray(b,float)) for a,b in moves.std.items()},**k)
        astride=q(pel=(1.22,.60,0),pu=(.45,1,0),cf=(1,-.6,0),cu=(.85,1,0),hf=(1,-.5,0),hu=(.4,1,0),h0=(1.50,.46,.22),h1=(1.50,.46,-.22),ft0=(1.10,.10,.40),ft1=(1.20,.09,-.40),kp0=(1,.1,.6),kp1=(1,.1,-.6),toe0=[.4],toe1=[.2])
        rise=q(pel=(1.10,.84,0),pu=(.2,1,0),cu=(.35,1,0),cf=(1,-.3,0),hf=(1,-.45,0),h0=(1.22,.86,.28),h1=(1.22,.86,-.28),ft0=(1.0,.085,.36),ft1=(1.08,.075,-.36))
        end=q(pel=(E,.93,0),ft0=(E-.04,.072,.30),ft1=(E+.05,.072,-.30),h0=(E+.07,.89,.28),h1=(E+.07,.89,-.28),cu=(.02,1,0))
        for n,src,pre in(('mount_up','mount_top_idle',[]),('rnc_up','rnc_top',[(.40,P_(RIDE1,h0=g(.40,.50,.30),h1=g(.40,.50,-.30)))]),('triangle_up','triangle_top',[(.40,P_(TOP,cu=(.8,1,0)))])):
            o=pre[-1][0] if pre else 0.;e=F_(src);tt,p=interp([(0,e)]+pre+[(o+.45,astride),(o+.95,rise),(o+1.35,end),(o+1.5,end)]);D[n]=(tt,ease_to(tt,p,e,None,.05),dict(loop=False,hit=None,root=(E,0.)))
        X,Z=1.62,-.86;e=F_('armbar_top')
        sit_=P_(SITB,pel=g(.44,.15,-.42),ft0=g(.28,.10,-.02),ft1=g(.66,.10,-.02),cu=(0,1,-.15),h0=g(.30,.45,-.20),h1=g(.60,.45,-.20),fd0=(0,-.1,1),fd1=(0,-.1,1),fu0=(0,1,.1),fu1=(0,1,.1))
        kn=q(pel=(X+.06,.50,Z+.06),pf=(.75,0,.8),pu=(.2,1,.1),cf=(.8,-.4,.6),cu=(.45,1,.1),hf=(.8,-.5,.5),h0=(X+.36,.60,Z+.42),h1=(X+.42,.56,Z-.02),ft0=(X-.30,.12,Z-.12),toe0=[.9],ft1=(X+.34,.08,Z+.10),kp0=(1,-.7,.5),kp1=(1,.8,.3),fd0=(1,0,.6),fd1=(1,0,.4))
        up_=q(pel=(X+.05,.82,Z),pu=(.2,1,0),cu=(.40,1,0),cf=(1,-.3,.2),h0=(X+.20,.86,Z+.28),h1=(X+.20,.84,Z-.24),ft0=(X-.10,.09,Z+.16),ft1=(X+.20,.075,Z-.12))
        en=q(pel=(X,.94,Z),ft0=(X,.072,Z+.15),ft1=(X+.05,.072,Z-.14),h0=(X+.07,.88,Z+.26),h1=(X+.07,.88,Z-.26))
        tt,p=interp([(0,e),(.45,sit_),(.95,kn),(1.40,up_),(1.8,en),(1.95,en)]);D['armbar_up']=(tt,ease_to(tt,p,e,None,.05),dict(loop=False,hit=None,root=(X,Z)))
def wobA(p):
    q=dict(p);q['pel']=q['pel']+[0,.03,0];q['cu']=unit(q['cu']+[-.1,.2,0]);return q
def calm(sv,clip):
    """no joint may flip over: elbows and knees keep pointing the way they point when the limb is bent, wrists and ankles turn through their own range"""
    tt,p,m=clip;N=len(tt);mode='wrap' if m['loop'] else 'nearest';T=TURN.T;f=lambda x,s_:gf(x,s_,axis=0,mode=mode)
    def go(s_,sf):
        Ms=[sv(frame_(p,i)) for i in range(N)]
        for i,k in((0,'r'),(1,'l')):
            for a,b,c,up,key,front in(('uarm_','farm_','hand_','chest','hp',-1),('thigh_','shin_','foot_','hips','kp',1)):
                Q,W=[],[]
                for M in Ms:
                    A,B,C=(M[BI[x+k],:3,3] for x in(a,b,c));ax=nm(C-A);q=B-A;q=q-ax*(q@ax);h=np.linalg.norm(q);P=M[BI[up],:3,:3];Q.append(P.T@(nm(q) if h>.012 else front*M[BI[{'uarm_':'uarm2_','thigh_':'thigh2_'}[a]+k],:3,2]));W.append(min(1.,h/.12)**2+.004)
                Q,W=np.array(Q),np.array(W)[:,None];q=nm(f(Q*W,s_)/f(W,s_));p[f'{key}{i}']=np.array([T@Ms[j][BI[up],:3,:3]@q[j] for j in range(N)])
        Ms=[sv(frame_(p,i)) for i in range(N)]
        for i,k in((0,'r'),(1,'l')):
            B_=sv.r['farm_'+k].T@sv.r['hand_'+k];tw=np.radians([about(M[BI['farm_'+k],:3,:3].T@M[BI['hand_'+k],:3,:3]@B_.T)[0] for M in Ms]);sg=1 if k=='l' else -1;mid=np.radians(-42);tw=mid+(sg*tw-mid+np.pi)%(2*np.pi)-np.pi;tw=f(tw,s_)*sg
            p[f'hup{i}']=np.array([T@(Ms[j][BI['farm_'+k],:3,:3]@Ro.from_rotvec([0,tw[j],0]).as_matrix()@B_)[:,2] for j in range(N)])
            F,U=[],[]
            for j,M in enumerate(Ms):
                R=M[BI['foot_'+k],:3,:3];t=float(p[f'toe{i}'][j][0]);c=1/np.sqrt(1+t*t);y,z=R[:,1],R[:,2];F.append(T@(c*(z+t*y)));U.append(T@(c*(y-t*z)))
            p[f'fd{i}'],p[f'fu{i}']=nm(f(np.array(F),sf)),nm(f(np.array(U),sf))
    go(3.,2.2);go(1.5,1.2)
def groundpass(C,sh):
    from people import BF,W0,BI
    u=np.unique(BF);G=lambda *b:u[W0[u][:,[BI[x] for x in b]].sum(1)>.5][::3]
    C.ground(sh.v,W0,{'f0':(G('foot_r','toes_r'),'ft0'),'f1':(G('foot_l','toes_l'),'ft1'),'h0':(G('hand_r'),'h0'),'h1':(G('hand_l'),'h1'),'l':(G('thigh_l','thigh2_l','shin_l','thigh_r','thigh2_r','shin_r','hips','spine','chest','head'),'pel')},np.linalg.inv(sh.R))
