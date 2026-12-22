"""What each blow does to the man it lands on. x: away from the attacker is -x, his left is -z."""
from fc import *;from phys import *
HD=(0,.09,.10);SIDE_L=(.08,.09,.03);SIDE_R=(-.08,.09,.03);CHIN=(0,.0,.10) # points on the head: his left is +x in body space
RIB_L=(.12,.02,.04);RIB_R=(-.12,.02,.04);BELLY=(0,.06,.12)
# name: footwork, how much of it, blow, softness, drop of the hips
H=dict(
 hit_jab=('dash_back',.22,('head',HD,(-14,3,2)),.42,.015),
 hit_cross=('dash_back',.55,('head',HD,(-19,2,6)),.32,.04),
 hit_hook=('step_right',.6,('head',SIDE_R,(-6,1,-19)),.32,.05),
 hit_uppercut=('dash_back',.45,('head',CHIN,(-10,17,2)),.30,.01),
 hit_head_kick=('step_left',.9,('head',SIDE_L,(-5,-2,25)),.22,.10),
 hit_body=('dash_back',.35,('spine',BELLY,(-52,4,6)),.45,.10),
 hit_body_side=('step_right',.35,('spine',RIB_R,(-14,0,-46)),.45,.09),
 hit_body_kick=('step_left',.7,('spine',RIB_L,(-12,2,62)),.40,.08),
 hit_push=('dash_back',1.,('spine',BELLY,(-85,6,0)),.40,.05),
)
def tonef(soft,rec=.38,arm=.45):
    def f(t):
        a=soft+(1-soft)*SM(np.clip((t-.10)/rec,0,1));b=.5+.5*a;return dict(neck=a,head=a,spine=b*.85,chest=b*.85,uarm=arm+(1-arm)*a,farm=arm+(1-arm)*a,root=.55+.45*a,turn=.4+.6*a)
    return f
def reactions(C,lab):
    D=C.done
    for n,(foot,amt,blow,soft,dip) in H.items():
        T=.66 if n=='hit_jab' else (.95 if n in('hit_head_kick','hit_push') else .80);N=int(T*60)+1;tt=np.arange(N)/60;tf,pf,mf=D[foot];src=np.minimum(tt*(1.15 if 'dash' in foot else 1.25),tf[-1]);p={k:CubicSpline(tf,v,axis=0)(src) for k,v in pf.items()};S=C.S
        w=SM(tt/.10)[:,None]*SM((T-tt)/.22)[:,None]*(1 if amt else 0)
        for k in p:p[k]=S[k]+(p[k]-S[k])*w*min(1,amt*1.6) if amt else np.repeat(S[k][None],N,0)
        g=np.exp(-((tt-.20)/.13)**2)[:,None];p['pel']=p['pel']-g*[0,dip,0];p=norm(p)
        if n in('hit_body','hit_body_side','hit_body_kick'):
            c=bump(tt,.26,.18,.42)[:,None];p['cu']=unit(p['cu']+c*[.42,0,dict(hit_body=0,hit_body_side=.22,hit_body_kick=-.22)[n]]);p['hu']=unit(p['hu']+c*[.35,0,0]);i=1 if n!='hit_body_side' else 0
            for k,z in((0,.10),(1,-.10)):p[f'h{k}']=p[f'h{k}']+c*(np.array([.0,-.17 if (k==i or n=='hit_body') else -.03,0]))
        if n in('hit_cross','hit_hook','hit_uppercut','hit_head_kick'):
            c=bump(tt,.42,.22,.36)[:,None];p['hu']=unit(p['hu']+c*[.22,0,0])
            for k,z in((0,.085),(1,-.085)):p[f'h{k}']=p[f'h{k}']*(1-.55*c)+(np.array([.10,1.50,z])+[0,-.06,0])*.55*c
        t2,q=lab.stand((tt,p),blow,tonef(soft,arm=.9 if n=='hit_jab' else .45));e=SM((tt-(T-.24))/.24)[:,None]
        for k in q:q[k]=q[k]*(1-e)+S[k]*e
        D[n]=(tt,norm(q),dict(loop=False,hit=None))
F=dict( # knockouts: blow, speed he already has, muscle left, seconds it takes to go, how hard the knees fold
 ko_cross=(('head',HD,(-24,2,5)),(-.75,0,.1),.05,.12,.055,.05,.35,.12),
 ko_hook=(('head',SIDE_R,(-7,2,-25)),(-.25,0,-.2),.04,.09,.075,.05,.35,.12),
 ko_uppercut=(('head',CHIN,(-12,24,2)),(-.8,.25,0),.05,.12,.03,.045,.15,.08),
 ko_head_kick=(('head',SIDE_L,(-8,-3,34)),(-.3,0,.35),.04,.07,.035,.05,.0,.04),
 ko_body=(('spine',BELLY,(-55,4,8)),(-.35,0,0),.40,.30,.16,.13,.8,.70),
 ko_flash=(('head',HD,(-14,0,8)),(-.10,0,0),.05,.18,.10,.07,.7,.25),
)
def knockouts(C,lab):
    q0=lab.pl.targets(C.sv(C.S));S=C.S
    sag=dict(S);sag.update(pel=S['pel']-[.05,.42,0],cu=unit(S['cu']+[.10,0,0]),h0=np.array([.06,.70,.32]),h1=np.array([.14,.70,-.32]),toe0=np.array([.9]),toe1=np.array([.5]));qk=lab.pl.targets(C.sv(sag))
    ex=dict(S);ex['pf']=S['pf'];ex['pu']=unit(S['pu']+[-.12,0,0]);qx=lab.pl.targets(C.sv(ex))

    cur=dict(S);cur.update(cu=unit(np.array([.85,1,.05])),hu=unit(np.array([.9,1,.1])),pel=S['pel']-[.02,.50,0],h0=np.array([.12,.62,.06]),h1=np.array([.13,.58,-.04]),hp0=np.array([-.3,-.4,1.]),hp1=np.array([-.3,-.4,-1.]),toe0=np.array([1.]),toe1=np.array([.8]),ft0=S['ft0']+[-.05,.03,0],ft1=S['ft1']+[-.30,.03,0]);qc=lab.pl.targets(C.sv(cur))
    for n,(blow,vel,left,go,fold,hip,hold,back) in F.items():
        def tone(t):
            a=1-SM(np.clip(t/go,0,1));k=SM(np.clip((t-.02)/.14,0,1));late=1-SM(np.clip((t-.62)/.45,0,1));l=fold*k*(.25+.75*late)+(1-k)*.5
            if n=='ko_body':return dict(spine=.5*late+.12,chest=.5*late+.12,neck=.5,head=.5,uarm=.7,farm=.7,thigh=hip*k*late+(1-k)*.6+.03,shin=l,foot=.5,turn=1.-.9*SM(np.clip((t-.62)/.5,0,1)))
            st=.30*late+.06
            return dict(spine=max(a*.7,st),chest=max(a*.7,st),neck=max(a*.5,.22*late+.08),head=max(a*.5,.22*late+.08),uarm=max(a,.20*late+.03),farm=max(a,.22*late+.04),thigh=max((1-k)*.4,hip*late+.015),shin=l,foot=max((1-k)*.5,.12),turn=hold*(1-SM(np.clip((t-back)/.25,0,1))))
        q1=qk
        if n=='ko_body':q1=dict(qc);R=Ro.from_rotvec(np.radians(24)*q0['hips'][1][:,0]).as_matrix();q1['hips']=(q0['hips'][0],R@q0['hips'][1])
        tt,p=lab.fall(q0,vel,blow,tone,q1=q1,T=2.0);C.done[n]=(tt,norm(p),dict(loop=False,hit=None))

def soft_things(C,lab):
    """a low kick taken, and shots that land on the guard"""
    D=C.done;S=C.S;N=43;tt=np.arange(N)/60;p={k:np.repeat(np.atleast_1d(S[k])[None],N,0) for k in KP+KD+KS};w=bump(tt,.13,.11,.38)[:,None];q=bump(tt,.17,.15,.40)[:,None]
    p['ft1']=p['ft1']+w*[-.09,.11,.19];p['fd1']=unit(p['fd1']+w*[0,-.2,.35]);p['kp1']=unit(p['kp1']+w*[0,0,.7]);p['pel']=p['pel']+q*[-.03,-.10,-.03];p['cu']=unit(p['cu']+q*[.24,0,-.24]);p['pu']=unit(p['pu']+q*[.08,0,-.10]);p['h1']=p['h1']+q*[.03,-.16,-.02];p['hu']=unit(p['hu']+q*[.12,0,-.05])
    t2,r=lab.stand((tt,norm(p)),('spine',(.05,-.05,.05),(2,0,12)),tonef(.7));e=SM((tt-(tt[-1]-.2))/.2)[:,None];D['hit_leg']=(tt,norm({k:r[k]*(1-e)+S[k]*e for k in r}),dict(loop=False,hit=None))
    for n,b,pt,J,soft in(('block','chest',(0,.2,.12),(-34,2,10),.6),('block_body','spine',(-.05,.05,.1),(-26,0,-10),.6)):
        tt,p,m=D[n];lab.stand_t0=.17;t2,r=lab.stand((tt,p),(b,pt,J),tonef(soft,arm=.9),t0=.17);e=SM((tt-(tt[-1]-.2))/.2)[:,None];D[n]=(tt,norm({k:r[k]*(1-e)+S[k]*e for k in r}),dict(loop=False,hit=.17))
