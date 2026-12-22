"""Everything two bodies do on the mat. Rough key poses for both men in one shared frame, then physics lets them press, slide and give.
shared frame: the attacker stands at 0 facing +x, the other man at PAIR. after a takedown the man below lies with his hips at GX, head toward +x, his right side at -z."""
from fc import *;from phys import *
from scipy.interpolate import PchipInterpolator
D_=1.05;GX=1.40;FL=np.array([-1.,1,-1])
VV=lambda *a:np.array(a,float)
G_=lambda x,y,z:VV(GX+x,y,z)
def other(p):
    """shared frame <-> the second man's own frame"""
    return {k:(np.array(v,float) if k[:3]=='toe' else (np.asarray(v,float)*FL+([D_,0,0] if k in KP else 0))) for k,v in p.items()}
def P_(base,**k):
    d={a:np.array(b,float) for a,b in base.items()}
    for a,b in k.items():
        assert a in d,a
        d[a]=np.atleast_1d(np.array(b,float))
    return d
def shift_(p,x=0,y=0,z=0,hands=True,feet=False):
    q=dict(p)
    for a in KP:
        if a=='pel' or (hands and a[0]=='h') or (feet and a[0]=='f'):q[a]=q[a]+[x,y,z]
    return q
# ------------------------------------------------ the two mount poses
BOT=dict(pel=G_(0,.10,0),pf=(0,1,0),pu=(1,0,0),cf=(-.04,1,0),cu=(1,.05,0),hf=(-.35,1,0),hu=(1,.35,0),
 h0=G_(.42,.44,-.13),h1=G_(.40,.46,.13),hp0=(-.5,-.2,-1),hp1=(-.5,-.2,1),hup0=(.1,.6,-.7),hup1=(.1,.6,.7),
 ft0=G_(-.56,.075,-.20),ft1=G_(-.52,.075,.22),kp0=(.1,1,-.25),kp1=(.1,1,.25),fd0=(-1,0,-.15),fd1=(-1,0,.15),fu0=(0,1,0),fu1=(0,1,0),toe0=0.,toe1=0.)
BOT={k:np.atleast_1d(np.array(v,float)) for k,v in BOT.items()}
TOP=dict(pel=G_(.10,.385,0),pf=(1,-.1,0),pu=(.18,1,0),cf=(1,-.5,.05),cu=(.52,1,.03),hf=(.75,-.9,0),hu=(.75,.75,0),
 h0=G_(.40,.66,.17),h1=G_(.50,.50,-.13),hp0=(-.6,-.3,1),hp1=(-.6,-.2,-1),hup0=(.6,.4,.5),hup1=(.4,.8,-.4),
 ft0=G_(-.22,.085,.27),ft1=G_(-.22,.085,-.27),kp0=(1,-.35,.55),kp1=(1,-.35,-.55),fd0=(-.9,-.45,0),fd1=(-.9,-.45,0),fu0=(.45,-.9,0),fu1=(.45,-.9,0),toe0=0.,toe1=0.)
TOP={k:np.atleast_1d(np.array(v,float)) for k,v in TOP.items()}
def interp(keys,fps=60,loop=False):
    ts=np.array([k[0] for k in keys]);T=ts[-1];tt=np.arange(int(round(T*fps))+1)/fps;o={}
    for k in KP+KD+KS:
        v=np.array([np.atleast_1d(np.asarray(p[k],float)) for _,p in keys])
        if k in KD:v=unit(v)
        if len(ts)==1:o[k]=np.repeat(v,len(tt),0);continue
        if loop:tx=np.concatenate([ts[:-1]-T,ts,ts[1:]+T]);vx=np.concatenate([v[:-1],v,v[1:]]);f=PchipInterpolator(tx,vx)
        else:f=PchipInterpolator(ts,v)
        x=f(tt);w=.045*fps;o[k]=x if loop else gf(x,w*.6,axis=0,mode='nearest')
    return tt,norm(o)
RY=np.diag([-1.,1,-1])
class Duo:
    def __init__(s,sv,rest,wrap=()):
        """wrap: parts that hold each other, so they are not pushed apart"""
        s.sv=sv;s.rest=rest;s.a,s.b=Body(rest,'a_'),Body(rest,'b_');s.m,s.d=scene([s.a,s.b],fr=.9,wrap=wrap);s.pa,s.pb=Player(s.m,s.d,s.a),Player(s.m,s.d,s.b)
    def tb(s,p):
        q=s.pb.targets(s.sv(other(p)));q['hips']=(RY@q['hips'][0]+[0,0,D_],RY@q['hips'][1]);return q
    def run(s,ka,kb,ta=None,tb=None,grips=(),blows=(),loop=False,weight=.45,warm=.0,fps=60):
        """ka,kb: keys of both men in the shared frame. ta,tb: muscle over time. grips: (who holds, hand 0/1, bone of the other man, point on it, t0, t1, strength)"""
        s.sv.__class__
        tt,A=interp(ka,fps,loop);_,B=interp(kb,fps,loop);N=len(tt);ta=ta or(lambda t:{});tb=tb or(lambda t:{});QA=[s.pa.targets(s.sv(frame_(A,i))) for i in range(N)];QB=[s.tb(frame_(B,i)) for i in range(N)]
        mujoco.mj_resetData(s.m,s.d);s.pa.set(QA[0]);s.pb.set(QB[0]);mujoco.mj_forward(s.m,s.d);dt=s.m.opt.timestep;sub=int(round(1/fps/dt));oa,ob=[],[];W=int(warm*fps)
        for i in range(-W,N*(2 if loop else 1)):
            k=max(i,0)%N;j=(k+1)%N if loop else min(k+1,N-1)
            if i>=(N if loop else 0):
                oa.append(s.pa.pose());ob.append(s.pb.pose())
            if i<0:j=0
            va=(QA[j]['hips'][0]-QA[k]['hips'][0])*fps*(i>=0);vb=(QB[j]['hips'][0]-QB[k]['hips'][0])*fps*(i>=0)
            for u in range(sub):
                t=(k+u/sub)/fps
                if u%3==0:
                    for pl,Q,v,f in((s.pa,QA,va,ta),(s.pb,QB,vb,tb)):
                        n=dict(root=1.,turn=1.);n.update(f(t));pl.drive(Q[j],v,n,root=n['root'],root_rot=n['turn']);s.m.body_gravcomp[pl.bid['hips']]=1-weight
                    s.d.xfrc_applied[:]=0
                    for (w,h,bone,pt,t0,t1,g) in grips:
                        if t0<=t<=t1:
                            pl,ot=(s.pa,s.pb) if w=='a' else (s.pb,s.pa);f=pl.bid['farm_'+'rl'[h]];b=ot.bid[bone];L=np.linalg.norm(pl.b.R[BI['hand_r'],:3,3]-pl.b.R[BI['farm_r'],:3,3])*1.12
                            x=s.d.xpos[f]+s.d.xmat[f].reshape(3,3)@[0,L,0];y=s.d.xpos[b]+s.d.xmat[b].reshape(3,3)@np.array(pt,float);F=np.clip(900*g*(y-x),-260,260)*min(1,(t-t0)/.15)
                            s.d.xfrc_applied[f,:3]+=F;s.d.xfrc_applied[f,3:]+=np.cross(x-s.d.xipos[f],F);s.d.xfrc_applied[b,:3]-=F;s.d.xfrc_applied[b,3:]-=np.cross(y-s.d.xipos[b],F)
                    for (w,bone,pt,J,t0) in blows:
                        if t0<=t<t0+.02:
                            pl=s.pa if w=='a' else s.pb;b=pl.bid[bone];F=TURN@np.array(J,float)/.02;x=s.d.xpos[b]+s.d.xmat[b].reshape(3,3)@np.array(pt,float);s.d.xfrc_applied[b,:3]+=F;s.d.xfrc_applied[b,3:]+=np.cross(x-s.d.xipos[b],F)
                mujoco.mj_step(s.m,s.d)
        st=lambda o:norm({k:np.stack([np.atleast_1d(x[k]) for x in o]) for k in o[0]});a,b=st(oa),st(ob)
        for o in(a,b):
            for k in o:
                if not loop:o[k]=gf(o[k],1.2,axis=0,mode='nearest')
        for x,y in((a,A),(b,B)):
            for k in('toe0','toe1'):x[k]=y[k].copy()
        a,b=norm(a),norm(b)
        if loop:
            u=(tt/tt[-1])[:,None]
            for o in(a,b):
                for k in o:o[k]=o[k]-(u-.5)*(o[k][-1]-o[k][0])
        return tt,a,b
def show(sv,items,file='sheet.jpg',k=9,W=300,H=230,at=(1.6,.35,0),fov=25,T=None,cols=1):
    """strips of both men in the shared frame. cam: (heading, height) heading 0 looks from the +z side, as the game does"""
    from pv import shot,parts,cv2
    R=[]
    for it in items:
        name,tt,a,b,cam=it[:5];r=[];to=TURN@np.array(it[5] if len(it)>5 else at,float);h=np.radians(cam[0]);pos=to+TURN@(np.array([np.sin(h),0,np.cos(h)])*4+[0,cam[1],0])
        for t in (T if T is not None else np.linspace(0,tt[-1],k)):
            i=min(int(round(t*60)),len(tt)-1);im=shot(parts(sv(frame_(a,i)))+parts(sv(other(frame_(b,min(i,len(b['pel'])-1)))),np.array([0,0,D_]),np.pi,1),pos,to,W,H,fov);cv2.putText(im,f'{name} {t:.2f}',(4,14),0,.42,(255,255,255),1);r.append(im)
        R.append(np.hstack(r))
    w=max(r.shape[1] for r in R);R=[np.pad(r,((0,0),(0,w-r.shape[1]),(0,0))) for r in R];n=(len(R)+cols-1)//cols;R+=[R[0]*0]*(n*cols-len(R))
    cv2.imwrite(file,np.hstack([np.vstack(R[c*n:(c+1)*n]) for c in range(cols)]),[1,90])
