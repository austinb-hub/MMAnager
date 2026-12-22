"""The ground game: mount, shots from the top, takedown and stuffed shot, and three submissions with the tap and with the escape."""
from pairs import *
g=G_
def pose(base,**k):
    """positions given from the hips of the man below"""
    return P_(base,**{a:(g(*b) if a in KP else b) for a,b in k.items()})
# ---- back control, both chest down
PRONE=pose(BOT,pel=(.02,.13,0),pf=(0,-1,0),pu=(1,.02,0),cf=(.15,-1,0),cu=(1,.16,0),hf=(.75,-.65,0),hu=(.65,.75,0),h0=(.70,.07,.33),h1=(.66,.07,-.33),hp0=(-.3,.2,1),hp1=(-.3,.2,-1),hup0=(0,1,0),hup1=(0,1,0),
 ft0=(-.84,.09,.20),ft1=(-.84,.09,-.20),kp0=(.05,-1,.35),kp1=(.05,-1,-.35),fd0=(-1,-.1,.1),fd1=(-1,-.1,-.1),fu0=(0,-1,0),fu1=(0,-1,0))
SIDE=pose(BOT,pel=(.02,.22,.02),pf=(0,.10,1),pu=(1,.05,0),cf=(0,.0,1),cu=(1,.12,0),hf=(.1,-.2,1),hu=(1,.3,0),h0=(.42,.34,.34),h1=(.58,.08,.30),hp0=(-.5,.8,.5),hp1=(-.5,-.5,.5),hup0=(.2,.6,.6),hup1=(0,1,0),
 ft0=(-.36,.22,.16),ft1=(-.40,.09,.10),kp0=(.4,.3,1),kp1=(.4,-.1,1),fd0=(-.3,-.6,.6),fd1=(-.6,-.1,.6),fu0=(.2,.8,.4),fu1=(.2,.8,-.3))
TURTLE=pose(PRONE,pel=(-.10,.42,0),pf=(.2,-1,0),pu=(1,.05,0),cf=(-.10,-1,0),cu=(1,-.12,0),hf=(.8,-.8,0),hu=(.9,.4,0),h0=(.46,.07,.20),h1=(.46,.07,-.20),hp0=(-1,.3,.5),hp1=(-1,.3,-.5),ft0=(-.48,.09,.17),ft1=(-.48,.09,-.17),kp0=(1,-.8,.2),kp1=(1,-.8,-.2))
RIDE0=pose(TOP,pel=(.04,.62,0),pf=(1,-.35,0),pu=(.35,1,0),cf=(1,-.6,0),cu=(.6,1,0),h0=(.40,.62,.24),h1=(.44,.58,-.22),ft0=(-.16,.085,.36),ft1=(-.16,.085,-.36),kp0=(1,.05,.65),kp1=(1,.05,-.65),toe0=[.5],toe1=[.5],fd0=(1,0,.1),fd1=(1,0,-.1),fu0=(0,1,0),fu1=(0,1,0))
RIDE1=pose(TOP,pel=(-.20,.66,0),pf=(.65,-.8,0),pu=(.8,.65,0),cf=(.4,-1,0),cu=(1,.30,0),hf=(.7,-.8,-.1),hu=(.8,.7,0),h0=(.46,.42,.28),h1=(.42,.44,-.28),hp0=(-.4,.2,1),hp1=(-.4,.2,-1),ft0=(-.46,.12,.30),ft1=(-.46,.12,-.30),kp0=(1,-.1,.8),kp1=(1,-.1,-.8))
RNC=pose(TOP,pel=(-.10,.335,0),pf=(.02,-1,0),pu=(1,.06,0),cf=(.10,-1,.06),cu=(1,.16,-.05),hf=(.75,-.62,.35),hu=(.62,.78,-.35),h0=(.70,.30,-.17),h1=(.70,.42,-.03),hp0=(.9,-.25,.75),hp1=(.35,.35,-1),hup0=(.5,.3,-.5),hup1=(.1,.9,-.3),
 ft0=(-.60,.15,.24),ft1=(-.60,.15,-.24),kp0=(.55,-.55,1),kp1=(.55,-.55,-1),fd0=(-.9,-.1,-.4),fd1=(-.9,-.1,.4),fu0=(.0,-.8,.5),fu1=(.0,-.8,-.5))
RNC2=pose(RNC,pel=(-.12,.33,0),cu=(1,.30,-.05),cf=(.24,-1,.06),h0=(.68,.38,-.17),h1=(.68,.49,-.03))
CHOKED=pose(PRONE,cu=(1,.30,0),cf=(.30,-1,0),hf=(1,-.10,.05),hu=(.0,1,.05),h1=(.60,.30,.08),hp1=(.2,-.7,-1),h0=(.72,.07,.36),ft0=(-.84,.09,.17),ft1=(-.84,.09,-.17))
# ---- armbar on his right arm
HIGH=pose(TOP,pel=(.26,.40,-.02),cu=(.35,1,-.05),h0=(.44,.66,.0),h1=(.48,.60,-.12),ft0=(-.06,.085,.29),ft1=(-.06,.085,-.29))
SPIN=pose(TOP,pel=(.40,.40,-.20),pf=(.55,0,1),pu=(.1,1,-.05),cf=(.55,-.5,1),cu=(.25,1,.15),hf=(.3,-.8,.6),hu=(.3,1,.2),h0=(.40,.60,.06),h1=(.52,.58,.0),hp0=(-1,-.4,.2),hp1=(1,-.4,.1),hup0=(.2,.7,.5),hup1=(-.2,.7,.5),
 ft0=(.10,.10,.10),ft1=(.86,.44,-.02),kp0=(-.5,.9,.6),kp1=(.4,1,.4),fd0=(.1,0,1),fd1=(.3,-.2,1),fu0=(0,1,0),fu1=(0,1,0))
SITB=pose(SPIN,pel=(.44,.20,-.30),pf=(0,.35,1),pu=(0,1,-.45),cf=(0,.05,1),cu=(0,1,-.35),hf=(0,-.4,1),hu=(0,1,.1),h0=(.42,.52,-.34),h1=(.50,.55,-.38),hp0=(-1,-.4,-.2),hp1=(1,-.4,-.2),ft0=(.22,.30,.28),ft1=(.80,.24,.30),kp0=(-.25,1,.1),kp1=(.25,1,.1),fd0=(0,.2,1),fd1=(0,.2,1))
BAR=pose(SITB,pel=(.44,.15,-.36),pf=(0,1,.10),pu=(0,.06,-1),cf=(0,1,.12),cu=(0,.12,-1),hf=(0,.9,.6),hu=(0,.6,-1),h0=(.42,.46,-.66),h1=(.50,.48,-.70),hp0=(-1,-.1,-.6),hp1=(1,-.1,-.6),hup0=(-.6,.6,0),hup1=(.6,.6,0),ft0=(.24,.12,.36),ft1=(.74,.11,.36),kp0=(-.12,1,.2),kp1=(.12,1,.2),fd0=(-.1,.9,.5),fd1=(.1,.9,.5),fu0=(0,.5,-.9),fu1=(0,.5,-.9))
BAR2=pose(BAR,pel=(.44,.27,-.38),pu=(0,-.25,-1),pf=(0,1,-.25),h0=(.42,.44,-.74),h1=(.50,.45,-.78),hf=(0,1,.3),hu=(0,.3,-1))
ARM0=pose(BOT,h0=(.46,.62,-.04),hp0=(0,-.6,-1),h1=(.40,.40,.16))
ARM1=pose(BOT,h0=(.46,.56,-.30),hp0=(-1,.1,.2),h1=(.44,.40,.12),hf=(.0,1,.35),hu=(1,.1,0))
ARM2=pose(BOT,h0=(.46,.47,-.64),hp0=(-1,-.2,0),h1=(.42,.34,.14),hf=(.1,1,.3),hu=(1,.05,0),cf=(-.04,1,-.12),ft0=(-.50,.075,-.18),ft1=(-.46,.075,.24))
ARM3=pose(ARM2,h0=(.46,.50,-.70),pel=(.02,.17,.02),cf=(-.1,1,-.3),hf=(.25,.8,.7),hu=(1,-.2,.1))
# ---- arm triangle, finishing off to the side
HUG=pose(TOP,pel=(.02,.34,-.06),pf=(.5,-1,0),pu=(1,.35,.05),cf=(.3,-1,0),cu=(1,.18,.05),hf=(.5,-1,.2),hu=(1,.3,0),h0=(.74,.16,.04),h1=(.76,.18,-.20),hp0=(.0,-.1,1),hp1=(.0,-.1,-1),hup0=(.2,.5,.6),hup1=(.2,.6,-.5),ft0=(-.34,.10,.32),ft1=(-.38,.10,-.38))
TRI=pose(HUG,pel=(.0,.31,-.05),pf=(.1,-1,0),pu=(1,.12,.03),cf=(.12,-1,.05),cu=(1,.02,.02),hf=(.45,-.8,.55),hu=(1,.1,.1),h0=(.80,.13,-.02),h1=(.82,.15,-.20),hp0=(.1,.0,1),hp1=(-.1,.3,-1),ft0=(-.40,.11,.44),ft1=(-.40,.11,-.48),kp0=(.7,-.5,.8),kp1=(.7,-.5,-.8))
TRI2=pose(TRI,pel=(.05,.29,-.05),cu=(1,-.06,.02),h0=(.80,.11,-.04),h1=(.78,.12,-.20),ft0=(-.44,.11,.50),ft1=(-.44,.11,-.54))
NECK0=pose(BOT,h0=(.62,.44,-.10),hp0=(.3,.2,-1),h1=(.34,.42,.20),hf=(-.1,1,.3))
NECK1=pose(BOT,h0=(.76,.34,-.02),hp0=(.5,.6,-1),hup0=(.6,.5,-.4),h1=(.30,.40,.10),hp1=(-.6,.0,1),hf=(.0,1,.45),hu=(1,.05,0),pel=(.0,.10,.02))
def tap(p,hand,down,up,t0,n=3,dt=.20):
    """slap, slap, slap"""
    r=[]
    for i in range(n):r+=[(t0+i*dt,P_(p,**{f'h{hand}':g(*up)})),(t0+i*dt+dt*.42,P_(p,**{f'h{hand}':g(*down)}))]
    return r
def wob(p,x=0,y=0,z=0,**k):
    q=shift_(p,x,y,z,hands=False)
    for a,d in k.items():q[a]=q[a]+np.array(d,float)
    return q

class Mat:
    def __init__(s,C,d):s.C=C;s.d=d;s.D=C.done
    def put(s,na,nb,tt,a,b,A0=None,A1=None,B0=None,B1=None,tin=.10,tout=.16,loop=False,hit=None,**m):
        """write the pair down, each man in his own frame"""
        b=other(b)
        if A0 is not None or A1 is not None:a=ease_to(tt,a,A0,A1,tin,tout)
        if B0 is not None or B1 is not None:b=ease_to(tt,b,B0,B1,tin,tout)
        s.D[na]=(tt,a,dict(loop=loop,hit=hit,**m));s.D[nb]=(tt,b,dict(loop=loop,hit=hit,**m))
    def build(s):
        d=s.d;S=s.C.S;So=other(S) # So: the other man's stance in the shared frame
        lazy=lambda **k:(lambda t:k)
        # the settled mount everything on the ground starts from
        tt,a,b=d.run([(0,TOP),(.8,TOP)],[(0,BOT),(.8,BOT)]);s.T=T=frame_(a,-1);s.B=B=frame_(b,-1);Bo=other(B)
        for k in('toe0','toe1'):T[k]=TOP[k];B[k]=BOT[k]
        Bo=other(B)
        T1=wob(T,.03,-.02,.05,cu=(.16,0,.13),h0=(.03,-.03,.02),h1=(-.02,.05,-.02));T2=wob(T,-.02,.03,-.06,cu=(-.08,0,-.15),h1=(.03,-.03,.0),h0=(-.03,.05,0))
        B1=wob(B,.0,.10,.05,cf=(0,0,.45),hf=(-.1,0,.6),h0=(.04,.05,.05),ft0=(.05,0,0));B2=wob(B,.01,.06,-.05,cf=(0,0,-.4),hf=(.05,0,-.6),h1=(.05,.04,-.05),ft1=(.06,0,0))
        tt,a,b=d.run([(0,T),(.55,T1),(1.05,T),(1.6,T2),(2.2,T)],[(0,B),(.45,B1),(.95,B),(1.5,B2),(2.2,B)],loop=True)
        off=lambda p,q:{k:p[k]-(p[k][0]-q[k]) for k in p}
        s.put('mount_top_idle','mount_bottom_idle',tt,norm(off(a,T)),norm(off(b,B)),loop=True)
        s.shots(T,B,Bo);s.takedown(T,B,Bo,So);s.subs(T,B,Bo);s.up(T,B,Bo,So);s.moments()
    def shots(s,T,B,Bo):
        d=s.d
        for n,h,sg in(('mount_punch_r',0,1),('mount_punch_l',1,-1)):
            o=1-h;w=dict(T);w.update(pel=T['pel']+[.0,.05,0],cu=unit(T['cu']+[-.22,0,sg*.10]),cf=unit(T['cf']+[.1,.35,sg*.75]),hf=T['hf']);w[f'h{h}']=g(.16,.98,sg*.34);w[f'hp{h}']=VV(-.8,.25,sg*.9);w[f'hup{h}']=VV(.3,.8,sg*.5);w[f'h{o}']=g(.42,.50,-sg*.13)
            c=dict(T);c.update(pel=T['pel']+[.05,-.02,0],cu=unit(np.array([1.05,1,-sg*.10])),cf=unit(np.array([.75,-.95,-sg*.75])));c[f'h{h}']=g(.67,.27,sg*.02);c[f'hp{h}']=VV(-.35,.6,sg*1.);c[f'hup{h}']=VV(.5,.5,-sg*.35);c[f'h{o}']=g(.30,.52,-sg*.20)
            j=dict(c);j[f'h{h}']=c[f'h{h}']+[.0,.10,sg*.05]
            tt,a,b=d.run([(0,T),(.20,w),(.34,c),(.39,c),(.52,j),(.80,T)],[(0,B),(.80,B)]);s.D[n]=(tt,ease_to(tt,a,T,T,.06,.16),dict(loop=False,hit=.34))
        w=dict(T);w.update(cu=unit(T['cu']+[-.05,0,.05]),cf=unit(T['cf']+[0,.2,.7]),h0=g(.30,.80,.30),hp0=VV(-.2,.9,.9));c=dict(T);c.update(pel=T['pel']+[.06,-.04,0],cu=unit(np.array([1.3,1,-.12])),cf=unit(np.array([.7,-1,-.8])),h0=g(.52,.46,-.18),hp0=VV(.9,-.35,.55),hup0=VV(.3,.8,.1),h1=g(.34,.48,-.2))
        tt,a,b=d.run([(0,T),(.20,w),(.34,c),(.40,c),(.78,T)],[(0,B),(.78,B)]);s.D['mount_elbow']=(tt,ease_to(tt,a,T,T,.06,.16),dict(loop=False,hit=.34))
        cv=dict(B);cv.update(h0=g(.66,.36,-.07),h1=g(.66,.36,.07),hp0=VV(-.7,.5,-.8),hp1=VV(-.7,.5,.8),hf=unit(np.array([-.55,1,.15])));cv2_=wob(cv,0,.05,.02)
        tt,a,b=d.run([(0,T),(.8,T)],[(0,B),(.13,cv),(.35,cv2_),(.5,cv),(.8,B)]);s.D['mount_bottom_cover']=(tt,ease_to(tt,other(b),Bo,Bo,.05,.18),dict(loop=False,hit=None))
        for n,J in(('mount_bottom_hit',(2,-7,11)),('mount_bottom_hit_l',(2,-7,-11))):
            soft=lambda t:dict(neck=.35+.65*float(SM_((t-.1)/.3)),head=.35+.65*float(SM_((t-.1)/.3)),uarm=.6,farm=.6)
            sg=1 if J[2]>0 else -1;hz=dict(B);hz.update(hf=unit(np.array([-.1,.8,-sg*.8])),h0=B['h0']+[.10,-.06,0],h1=B['h1']+[.10,-.06,0],cf=unit(B['cf']+[0,0,-sg*.2]))
            hz['hf']=unit(np.array([-.1,.8,sg*.8]));tt,a,b=d.run([(0,T),(.7,T)],[(0,B),(.10,hz),(.26,hz),(.7,B)],tb=soft,blows=[('b','head',(0,.10,.09),J,.0)]);s.D[n]=(tt,ease_to(tt,other(b),Bo,Bo,.02,.2),dict(loop=False,hit=None))
        # out cold underneath
        lim=dict(B);lim.update(h0=g(.62,.06,-.52),h1=g(.30,.06,.46),hp0=VV(-.6,.1,-1),hp1=VV(-.6,.1,1),hf=unit(np.array([0,.6,.8])),hu=VV(1,.1,0),ft1=g(-.66,.075,.30),kp1=VV(.1,1,.9))
        limp=lambda t:{k:max(.10,1-float(SM_(t/.25))) for k in('neck','head','uarm','farm','shin','spine','chest','thigh')}
        tt,a,b=d.run([(0,T),(1.6,T)],[(0,B),(.4,lim),(1.6,lim)],tb=limp,blows=[('b','head',(0,.10,.09),(3,-8,14),.0)]);s.D['mount_bottom_out']=(tt,ease_to(tt,other(b),Bo,None,.02,.2),dict(loop=False,hit=None))
    def takedown(s,T,B,Bo,So):
        d=s.d;S=s.C.S;D=s.D
        dip=P_(S,pel=S['pel']+[.10,-.16,0],cu=(.55,1,.02),h0=(.42,1.08,.16),h1=(.46,1.06,-.16),hf=(1,.05,0),hu=(-.05,1,0),ft1=S['ft1']+[.12,0,0])
        shot=P_(S,pel=(.50,.50,-.05),pf=(1,-.1,.1),pu=(.40,1,0),cf=(1,-.45,0),cu=(1,.95,-.22),hf=(1,.15,-.1),hu=(-.1,1,-.30),h0=(1.12,.62,.20),h1=(1.12,.62,-.20),hp0=(-.3,-.1,1),hp1=(-.3,-.1,-1),hup0=(.4,.2,.9),hup1=(.4,.2,-.9),ft1=(.72,.072,-.14),ft0=(-.02,.13,.17),kp0=(1,-.6,.15),kp1=(.9,1,-.15),toe0=[.95],fd0=(1,0,.1),fd1=(1,0,-.1))
        lift=P_(shot,pel=(.80,.62,-.10),pu=(.55,1,-.05),cu=(1,.80,-.22),cf=(.8,-.85,0),h0=(1.18,.76,.16),h1=(1.18,.76,-.16),ft0=(.62,.10,.20),ft1=(.72,.10,-.16),toe0=[.5],toe1=[.3],kp0=(1,.3,.25),kp1=(1,.4,-.25))
        drive=P_(lift,pel=(1.10,.56,-.08),pu=(.75,1,0),cu=(1,.55,-.12),cf=(.8,-.9,0),h0=(1.48,.50,.18),h1=(1.48,.50,-.18),ft0=(.70,.12,.24),ft1=(1.0,.10,-.26),toe0=[.9],toe1=[.4],hf=(1,-.4,-.2))
        land=P_(drive,pel=(1.32,.44,0),pu=(.8,.8,0),cu=(1,.45,-.05),cf=(.45,-1,0),h0=(1.62,.30,.30),h1=(1.62,.30,-.30),ft0=(1.05,.10,.30),ft1=(1.05,.10,-.30),kp0=(1,-.5,.6),kp1=(1,-.5,-.6),fd0=(-.6,-.8,0),fd1=(-.6,-.8,0),fu0=(.8,-.6,0),fu1=(.8,-.6,0),toe0=[.0],toe1=[.0])
        s2=P_(So,pel=So['pel']+[.10,-.05,0],cu=(-.35,1,0),hf=(-1,-.7,0),h0=(.72,1.02,-.20),h1=(.72,1.02,.20),hup0=(-.3,.9,-.3),hup1=(-.3,.9,.3),hp0=(.6,-.6,-.7),hp1=(.6,-.6,.7))
        s3=P_(s2,pel=(1.34,.98,0),pf=(-1,.40,0),pu=(.45,1,0),cf=(-1,.25,0),cu=(.10,1,0),hf=(-1,-.2,0),hu=(-.2,1,0),h0=(1.0,1.16,-.24),h1=(1.0,1.16,.24),ft0=(.86,.46,-.30),ft1=(.82,.50,.30),kp0=(-.8,1,-.5),kp1=(-.8,1,.5),fd0=(-.8,-.5,-.2),fd1=(-.8,-.5,.2),toe0=[0.],toe1=[0.])
        s4=P_(s3,pel=(1.42,.52,0),pf=(-.7,1,0),pu=(1,.55,0),cf=(-.55,1,0),cu=(1,.75,0),hf=(-1,.8,0),hu=(.7,1,0),h0=(1.42,.95,-.40),h1=(1.42,.95,.40),hp0=(.4,-.6,-1),hp1=(.4,-.6,1),ft0=(.92,.62,-.36),ft1=(.90,.64,.36))
        s5=P_(B,pel=(1.42,.12,0),h0=(1.55,.42,-.48),h1=(1.55,.42,.48),ft0=(.90,.42,-.36),ft1=(.92,.40,.36),hf=(-.6,1,.1),hu=(1,.6,0),kp0=(-.2,1,-.5),kp1=(-.2,1,.5))
        ta=lambda t:{};tb=lambda t:dict(uarm=.6,farm=.6,neck=.6,head=.6,thigh=.6,shin=.5,spine=.7) if .55<t<1.25 else {}
        tt,a,b=d.run([(0,S),(.20,dip),(.46,shot),(.78,lift),(1.02,drive),(1.18,land),(1.62,T),(1.7,T)],[(0,So),(.30,So),(.52,s2),(.80,s3),(1.02,s4),(1.16,s5),(1.55,B),(1.7,B)],ta,tb,grips=[('a',0,'thigh_l',(0,.20,-.06),.44,1.14,.8),('a',1,'thigh_r',(0,.20,-.06),.44,1.14,.8)])
        s.put('takedown_att','takedown_def',tt,a,b,S,T,S,Bo,.12,.2,hit=1.14);
        # stuffed: hips back, weight on his shoulders
        low=P_(shot,pel=(.36,.36,0),pu=(.95,.55,0),pf=(.5,-1,0),cu=(1,.02,0),cf=(.1,-1,0),hf=(.9,-.6,-.2),hu=(.7,.9,0),h0=(.86,.18,.24),h1=(.92,.40,-.22),ft0=(-.24,.12,.17),ft1=(-.06,.11,-.20),toe1=[.95],kp0=(1,-.7,.1),kp1=(1,-.7,-.1))
        sp=P_(So,pel=(1.66,.42,0),pf=(-.35,-1,0),pu=(-1,.40,0),cf=(-.25,-1,0),cu=(-1,.26,0),hf=(-1,-.5,0),hu=(-.4,1,0),h0=(.80,.30,-.28),h1=(.76,.32,.28),hp0=(.2,.1,-1),hp1=(.2,.1,1),hup0=(-.3,.7,-.6),hup1=(-.3,.7,.6),ft0=(2.42,.12,-.30),ft1=(2.40,.12,.34),toe0=[1.],toe1=[1.],kp0=(-.2,-1,-.25),kp1=(-.2,-1,.25),fd0=(-1,0,-.1),fd1=(-1,0,.1))
        sp2=P_(sp,pel=(1.58,.38,.03),cu=(-1,.18,0))
        sp0=P_(So,pel=(1.46,.74,0),pf=(-1,-.5,0),pu=(-.5,1,0),cf=(-.8,-1,0),cu=(-1,.75,0),hf=(-1,-.5,0),h0=(.80,.86,-.24),h1=(.78,.86,.24),ft0=(2.10,.26,-.26),ft1=(2.0,.30,.26),toe0=[1.],toe1=[1.],kp0=(-1,-.2,-.2),kp1=(-1,-.2,.2))
        circ=P_(So,pel=(1.38,.66,.0),cu=(-.75,1,0),ft0=(1.80,.11,-.22),ft1=(1.05,.075,.16),toe0=[.7],h0=(.70,.82,-.22),h1=(.66,.86,.2))
        kn=P_(S,pel=(-.02,.52,0),pf=(1,0,.2),cu=(.32,1,0),h0=(.30,1.02,.15),h1=(.45,1.02,-.16),ft0=(-.34,.13,.17),toe0=[.95],kp0=(1,-.7,.15),ft1=(.36,.072,-.15),kp1=(.7,1,-.1))
        tt,a,b=d.run([(0,S),(.20,dip),(.42,P_(shot,pel=(.40,.48,-.08))),(.60,low),(1.0,wob(low,.02,-.02,0)),(1.28,kn),(1.65,S),(1.75,S)],[(0,So),(.18,So),(.40,sp0),(.60,sp),(.78,sp2),(.98,sp),(1.26,circ),(1.62,So),(1.75,So)],ta=lambda t:dict(spine=.4,chest=.4,neck=.4,head=.4,uarm=.6,farm=.6) if .4<t<1.1 else {},tb=lambda t:dict(root=1.6,turn=1.5) if .18<t<1.1 else {})
        s.put('sprawl_att','sprawl_def',tt,a,b,S,S,S,S,.12,.2,hit=.5)
    def subs(s,T,B,Bo):
        d=s.d
        # rear naked choke: he turns to get away and gives up his back
        a0=[(0,T),(.28,RIDE0),(.55,RIDE0),(.85,RIDE1),(1.15,RNC),(1.55,RNC),(1.85,RNC2)];b0=[(0,B),(.14,wob(B,0,.09,.02)),(.42,SIDE),(.80,TURTLE),(1.05,PRONE),(1.35,PRONE),(1.75,CHOKED)]
        gr=[('a',0,'chest',(.13,.25,.05),1.0,9,1),('a',1,'head',(.03,.12,-.09),1.35,9,.8),('b',1,'farm_r',(0,.10,0),1.5,9,.0)]
        A=a0+[(2.2,wob(RNC2,.01,-.01,.03)),(2.6,RNC2),(3.0,wob(RNC2,0,.0,-.03)),(3.6,RNC2)];Bk=b0+[(2.05,wob(CHOKED,0,.02,.04,cf=(0,0,.2))),(2.35,wob(CHOKED,0,0,-.03,cf=(0,0,-.15)))]+tap(CHOKED,0,(.80,.065,.34),(.74,.30,.34),2.6)+[(3.6,CHOKED)]
        W=[('a_'+x,'b_'+y) for x in('uarm_r','farm_r','farm_l','uarm_l') for y in('head','neck','chest','uarm_r','uarm_l','farm_l')]+[('a_'+x+k,'b_'+y+m) for x in('shin_','foot_') for y in('thigh_','shin_','foot_') for k in'rl' for m in'rl']+[('a_head','b_head')];d=Duo(s.d.sv,s.d.rest,W)
        tt,a,b=d.run(A,Bk,tb=lambda t:dict(neck=.6,head=.6,uarm=.8) if t>1.4 else {},grips=gr);s.put('rnc_top','rnc_bottom',tt,a,b,T,None,Bo,None,hit=2.68)
        gr=[('a',0,'chest',(.15,.27,.06),1.0,2.1,1),('a',1,'head',(0,.13,-.10),1.35,2.0,.8)]
        A=a0+[(2.1,RNC),(2.4,RIDE1),(2.7,RIDE0),(2.95,RIDE0),(3.3,T),(3.4,T)];Bk=b0+[(2.05,wob(CHOKED,0,.03,.04,cf=(0,0,.35))),(2.4,TURTLE),(2.75,SIDE),(3.15,B),(3.4,B)]
        tt,a,b=d.run(A,Bk,grips=gr);s.put('rnc_top_esc','rnc_bottom_esc',tt,a,b,T,T,Bo,Bo)
        # armbar
        d=s.d
        a0=[(0,T),(.35,HIGH),(.62,HIGH),(.92,SPIN),(1.22,SITB),(1.55,BAR)];b0=[(0,B),(.35,ARM0),(.62,ARM0),(.92,ARM0),(1.22,ARM1),(1.55,ARM2)]
        gr=[('a',0,'farm_r',(0,.22,.04),.3,9,1),('a',1,'farm_r',(0,.22,-.04),.3,9,1)]
        A=a0+[(1.85,BAR),(2.15,BAR2),(2.45,wob(BAR2,0,-.02,0)),(2.8,BAR2),(3.6,BAR2)];Bk=b0+[(1.8,wob(ARM2,.02,.05,.05)),(2.1,ARM3),(2.35,wob(ARM3,-.02,.05,.03))]+tap(ARM3,1,(.34,.065,.50),(.36,.30,.42),2.6)+[(3.6,ARM3)]
        tt,a,b=d.run(A,Bk,tb=lambda t:dict(uarm=.7,farm=.55) if t>.4 else {},grips=gr);s.put('armbar_top','armbar_bottom',tt,a,b,T,None,Bo,None,hit=2.68)
        gr=[('a',0,'farm_r',(0,.22,.04),.3,2.1,1),('a',1,'farm_r',(0,.22,-.04),.3,2.0,1)]
        A=a0+[(1.95,BAR),(2.25,SITB),(2.6,SPIN),(2.95,HIGH),(3.3,T),(3.4,T)];Bk=b0+[(1.85,wob(ARM2,.02,.06,-.05)),(2.1,ARM1),(2.45,wob(ARM0,0,.03,0)),(3.1,B),(3.4,B)]
        tt,a,b=d.run(A,Bk,tb=lambda t:dict(uarm=.8,farm=.8) if .4<t<2 else {},grips=gr);s.put('armbar_top_esc','armbar_bottom_esc',tt,a,b,T,T,Bo,Bo)
        # arm triangle
        a0=[(0,T),(.40,HUG),(.75,HUG),(1.25,TRI),(1.6,TRI2)];b0=[(0,B),(.22,NECK0),(.45,NECK1),(1.6,NECK1)];gr=[('a',0,'neck',(-.06,.02,-.07),.5,9,.6),('a',1,'head',(-.05,.08,-.11),.6,9,.6)]
        A=a0+[(2.0,wob(TRI2,.02,-.01,.02)),(2.5,TRI2),(3.0,wob(TRI2,.02,-.01,.02)),(3.6,TRI2)];nk=P_(NECK1,ft0=g(-.40,.075,-.18),ft1=g(-.50,.075,.24));Bk=b0+[(1.9,wob(nk,0,.09,.03)),(2.2,nk),(2.4,wob(nk,0,.05,.0))]+tap(nk,1,(.26,.065,.44),(.26,.32,.36),2.6)+[(3.6,nk)]
        tt,a,b=d.run(A,Bk,tb=lambda t:dict(neck=.7,head=.7),grips=gr);s.put('triangle_top','triangle_bottom',tt,a,b,T,None,Bo,None,hit=2.68)
        gr=[('a',0,'neck',(-.06,.02,-.07),.5,2.0,.6),('a',1,'head',(-.05,.08,-.11),.6,2.0,.6)]
        A=a0+[(2.0,TRI),(2.45,HUG),(2.95,T),(3.3,T)];Bk=b0+[(1.85,wob(nk,0,.12,.05)),(2.15,NECK0),(2.7,B),(3.3,B)]
        tt,a,b=d.run(A,Bk,grips=gr);s.put('triangle_top_esc','triangle_bottom_esc',tt,a,b,T,T,Bo,Bo)
    def moments(s):
        for n,k in(('mount_punch_r','h0'),('mount_punch_l','h1'),('mount_elbow','h0')):
            tt,p,m=s.D[n];y=p[k][:,1]+(0 if k!='h0' or 'elbow' not in n else 0);w=(tt>.25)&(tt<.6);m['hit']=round(float(tt[w][np.nonzero(y[w]<y[w].min()+.05)[0][0]]),3);print(n,m['hit'])
    def up(s,T,B,Bo,So):
        """the man below makes room, gets his feet under him and both stand"""
        d=s.d;S=s.C.S
        pushd=P_(TOP,pel=g(-.24,.60,0),cu=(.10,1,0),h0=g(.10,.90,.22),h1=g(.16,.92,-.20),ft0=g(-.52,.10,.25),ft1=g(-.42,.10,-.25),kp0=(1,-.2,.4),kp1=(1,.3,-.4),toe0=[.8],toe1=[.6],fd0=(1,0,0),fd1=(1,0,0),fu0=(0,1,0),fu1=(0,1,0))
        rise=P_(S,pel=(.62,.78,0),cu=(.25,1,0),ft0=(.36,.11,.20),ft1=(.86,.075,-.16),h0=(.86,1.16,.14),h1=(1.02,1.16,-.14),toe0=[.5]);back_=P_(S,**{k:S[k]+[.26,0,0] for k in KP});back_['ft1']=back_['ft1']+[0,.05,0]
        shr=P_(BOT,pel=g(.10,.20,.02),pf=(-.5,1,.2),pu=(1,.55,.0),cf=(-.8,1,.1),cu=(1,.95,0),hf=(-1,.3,0),hu=(.2,1,0),h0=g(.62,.10,-.36),hp0=(.8,.4,-1),hup0=(-.2,1,0),h1=g(-.06,.62,.14),ft0=g(-.40,.075,-.22),ft1=g(-.28,.075,.22))
        tech=P_(shr,pel=g(.26,.42,-.02),pf=(-1,.2,.2),pu=(.25,1,0),cf=(-1,.05,.1),cu=(-.25,1,-.2),h0=g(.62,.08,-.34),h1=g(-.02,.98,.14),ft0=g(.28,.10,-.10),ft1=g(-.16,.075,.18),kp0=(-.8,.2,-1),kp1=(-1,1,.2),fd0=(-1,0,-.3),toe0=[.7])
        stn=P_(So,pel=g(.12,.76,0),cu=(-.42,1,0),h0=g(-.10,1.12,-.14),h1=g(-.24,1.12,.14),ft0=g(.42,.10,-.2),ft1=g(-.12,.075,.15))
        Q=lambda p,x:P_(p,**{k:p[k]+[x,0,0] for k in KP})
        tt,a,b=d.run([(0,T),(.40,pushd),(.85,rise),(1.25,back_),(1.7,S),(1.8,S)],[(0,B),(.18,wob(B,0,.10,.0)),(.48,shr),(.92,tech),(1.32,stn),(1.7,So),(1.8,So)])
        s.put('standup_top','standup_bottom',tt,a,b,T,S,Bo,S)
def matwork(C,d):
    m=Mat(C,d);m.build();return m
