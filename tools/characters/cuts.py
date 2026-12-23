"""Sculpts hair and beards on the resting head. Each cut becomes two maps in the head's own uv, in assets/hair:
 <id>_d.exr  half float: rgb how far the skin is pushed out (metres, in the skin's frame), a distance inside the hairline
 <id>_n.png  normal xy, b depth between locks, a how dark the skin is under it (the fade)
The game draws the head a second time, pushed out by the first map (characters/shaders/mane.gdshader). Same bones, same
face shapes, so it fits everybody. `python cuts.py` makes all of them, `python cuts.py h2,b1` only those.
Hair is h<style>, beards are b<n>, stubble is s<n>. Needs OpenEXR besides the usual."""
import sys,os,numpy as np,OpenEXR
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt,gaussian_filter
from headtex import texels,nz,CHAR
OUT=CHAR+'../hair';ONLY=sys.argv[1].split(',') if len(sys.argv)>1 else None;S=1024;os.makedirs(OUT,exist_ok=True)
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
ok,X,XN,TT,BB=texels(S)
real=(X[:,1]>1.47)&(np.abs(X[:,0])<.115)&(X[:,2]<.20)
x,y,w=X[:,0],X[:,1],X[:,2];ax=np.abs(x);th=np.arctan2(ax,w-.04)
def noise(Q,s,seed):
    r=np.random.default_rng(seed).random((32,)*3);q=Q*s+100;i=np.floor(q).astype(int);g=q-i;g=g*g*(3-2*g);o=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1):o=o+r[(i[:,0]+a)%32,(i[:,1]+b)%32,(i[:,2]+c)%32]*np.where(a,g[:,0],1-g[:,0])*np.where(b,g[:,1],1-g[:,1])*np.where(c,g[:,2],1-g[:,2])
    return o-.5
hl=np.interp(th,[0,.35,.62,.78,.88,.95,1.02,1.08,1.16,1.33,1.60,1.80,2.05,2.25,2.7,3.15],[1.7300,1.7330,1.7315,1.7250,1.7090,1.692,1.674,1.657,1.648,1.645,1.630,1.622,1.612,1.606,1.599,1.597])
ear=(np.hypot((y-1.6475)/.0385,(w-.0475)/.0225)-1)*.026                          # the hair runs round the ear, and in front of it into a sideburn
SC=np.where(real,np.where(ax>.045,np.minimum(y-hl,ear),y-hl)+.0045*noise(X,120,91)+.0050*noise(X,45,92),-.05)      # never a ruler-straight line                                                     # inside the hairline
ck=np.interp(th,[0,.22,.42,.62,.85,1.05,1.14,1.32,1.40],[1.6215,1.6185,1.610,1.607,1.614,1.632,1.656,1.656,1.60])
lipd=np.where(w>.10,(np.hypot(x/.0265,(y-1.5945)/.0088)-1)*.0088,.05)
BD=np.where(real,np.minimum.reduce([ck-y,lipd+.0008,(y+.3*(w-.11)-1.541)*.9,(1.41-th)*.08]),-.05)
CROWN=np.array([0,1.775,.028]);TOP=sm(1.715,1.752,y)
def tangent(v):return nz(v-XN*(v*XN).sum(1,keepdims=True)+1e-9)
def calm(R,mask,s):
    A=np.zeros((S,S));W=np.zeros((S,S));A[ok]=R*mask;W[ok]=mask;return np.where(mask,(gaussian_filter(A,s)/np.maximum(gaussian_filter(W,s),1e-4))[ok],0)
def poisson(mask,r,seed):
    """points at least r apart"""
    rng=np.random.default_rng(seed);i=rng.permutation(np.where(mask)[0])[:60000];kd=cKDTree(X[i]);dead=np.zeros(len(i),bool);keep=[]
    for a in range(len(i)):
        if dead[a]:continue
        keep.append(i[a]);dead[kd.query_ball_point(X[i[a]],r)]=True
    return np.array(keep)
def locks(mask,flow,L,W,seed,jitter=.25):
    """relief 0..1 of soft tapering locks that lie along the flow, each one over the roots of the next"""
    c=poisson(mask,W*.62,seed);rng=np.random.default_rng(seed+1);n=len(c);C=X[c];CN=XN[c];d=flow[c];e=np.cross(CN,d);a=rng.normal(size=n)*jitter+noise(C,28,seed+2)*1.1;d=d*np.cos(a)[:,None]+e*np.sin(a)[:,None];e=np.cross(CN,d)
    l=L*rng.uniform(.75,1.3,n);wd=W*rng.uniform(.75,1.3,n);top=rng.uniform(.72,1,n);R=np.zeros(len(X));q=np.where(mask)[0];kd=cKDTree(C);k=min(30,n);bend=rng.normal(size=n)*.22
    for s in range(0,len(q),100000):
        j=q[s:s+100000];_,ii=kd.query(X[j],k=k,workers=-1);dv=X[j][:,None]-C[ii];p=(dv*d[ii]).sum(2)/l[ii]+.35;r=(dv*e[ii]).sum(2)/wd[ii]*2-bend[ii]*p*p*3
        width=np.where(p<.45,1,1-((p-.45)/.55).clip(0,1)**1.6*.88);h=(1-(r/width)**2).clip(0,1)**.75*sm(-.02,.30,p)*(1-sm(.80,1.0,p)*.8)*(p<1)*top[ii]*(.70+.30*p.clip(0,1))
        R[j]=np.log(np.exp(h*14).sum(1)).__truediv__(14)-np.log(k)/14
    R=calm(R,mask,2.3);lo,hi=np.percentile(R[mask],[3,98]);return np.where(mask,((R-lo)/(hi-lo)).clip(0,1.05),0)
def curls(mask,r,seed):
    c=poisson(mask,r*1.25,seed);rng=np.random.default_rng(seed);k=min(8,len(c));dd,ii=cKDTree(X[c]).query(X,k=k,workers=-1);rr=r*rng.uniform(.85,1.35,len(c))[ii];h=(1-(dd/(rr*1.25))**2).clip(0,1)**.6;R=np.log(np.exp(h*9).sum(1))/9-np.log(k)/9;R=calm(np.where(mask,R,0),mask,2.0);lo,hi=np.percentile(R[mask],[3,98]);return np.where(mask,((R-lo)/(hi-lo)).clip(0,1.05),0)
def save(id_,sd,H,slide,tint,rel):
    """H how far out, slide a vector along the head on top of that"""
    H=np.where(sd>-.004,H,0);disp=XN*H[:,None]+slide;disp[sd<-.004]=0
    G=np.full((S,S,3),np.nan);G[ok]=X+disp
    def diff(a,ax_):
        f_=np.roll(a,-1,ax_)-a;b_=a-np.roll(a,1,ax_);o=np.where(np.isnan(f_),b_,np.where(np.isnan(b_),f_,(np.nan_to_num(f_)+np.nan_to_num(b_))/2));return np.nan_to_num(o)
    n=np.cross(diff(G,1),diff(G,0))[ok];n=nz(n);s=np.sign((n*XN).sum(1,keepdims=True));n=n*np.where(s==0,1,s);bad=~np.isfinite(n).all(1)|(np.linalg.norm(n,axis=1)<.5);n[bad]=XN[bad]
    M=np.zeros((S,S,3));M[ok]=n;wt=ok.astype(float);M=np.stack([gaussian_filter(M[...,i],1.8) for i in range(3)],-1);n=nz(M[ok]);n=np.where(((n*XN).sum(1)<.12)[:,None],nz(n+XN*.6),n)
    d=np.zeros((S,S,4));d[...,3]=-.05;d[ok]=np.c_[(disp*TT).sum(1),(disp*BB).sum(1),(disp*XN).sum(1),sd];c=np.zeros((S,S,4));c[ok]=np.c_[(n*TT).sum(1)*.5+.5,(n*BB).sum(1)*.5+.5,rel,tint]
    i=distance_transform_edt(~ok,return_distances=False,return_indices=True);d=d[i[0],i[1]];c=c[i[0],i[1]]
    d[...,3]=d[...,3].clip(-.02,.03);d=d.reshape(S//2,2,S//2,2,4).mean((1,3)).astype(np.float16)      # smooth enough for half the size
    OpenEXR.File({'compression':OpenEXR.ZIP_COMPRESSION,'type':OpenEXR.scanlineimage},{'RGBA':np.ascontiguousarray(d)}).write(f'{OUT}/{id_}_d.exr')
    Image.fromarray((c.clip(0,1)*255).astype(np.uint8),'RGBA').save(f'{OUT}/{id_}_n.png',optimize=True);print(id_,'max mm',round(float(np.linalg.norm(disp,axis=1).max()*1000),1),flush=True)
def want(i):return ONLY is None or i in ONLY
side=1-TOP
fade=np.where(w<.03,sm(1.600,1.715,y),sm(1.645,1.715,y))                                                           # skin at the ears to full at the temples
soft=lambda sd,a=-.007,b=.007:sm(a,b,sd)
back=tangent(np.tile([0,0,-1.],(len(X),1)));down=tangent(np.tile([0,-1.,0],(len(X),1)))
out=tangent(X-CROWN);fwd=tangent(np.tile([0,-.15,1.],(len(X),1)))
def grow(sd,a):return sm(0,a,sd)
long_=sm(.085,.115,w)*sm(1.715,1.730,y)                                          # where hair hangs over its own edge: dark right up to it, or the fringe has a pale underside
hem=lambda sd:soft(sd,-.008,.010)*(1-long_)+soft(sd,-.010,-.002)*long_
if want('h1'):      # buzz: short, even, a soft nap, soft at every edge
    m=SC>-.004;R=.55*curls(m,.0042,12)+.45*(noise(X,55,13)+.5);save('h1',SC,.0034*grow(SC,.014)*(.35+.65*fade)*(.72+.28*R),0*X,soft(SC,-.006,.012)*(.46+.46*fade),.45+.5*R)
if want('h2'):      # textured crop: forward from the crown, fringe over the forehead, faded sides
    m=SC>-.004;fl=tangent(out*.55+fwd*(.9*TOP+.1)[:,None]);R=locks(m&(y>1.70),fl,.046,.0230,11);front=sm(.10,.135,w)*TOP
    h=(.0030+.0135*TOP+.0035*front)*(.64+.36*R*sm(1.70,1.74,y))*grow(SC,.008);h=.0016*grow(SC,.012)*fade+(h-.0016)*sm(1.690,1.745,y)
    e=SC+.0065*(R-.5)*front;save('h2',e,h,fwd*(.0075*front*(.55+.45*R))[:,None]+np.c_[0*x,-.0035*front*R,0*x],hem(SC)*(.40+.55*fade),.7+(R-.7)*sm(1.70,1.74,y))
if want('h3'):      # tight curls on top, faded sides, clean line
    m=SC>-.004;R=curls(m,.0066,21);h=(.0016+.0190*sm(1.712,1.758,y))*(1-.24*(1-R)*sm(1.70,1.745,y))*grow(SC,.009);save('h3',SC,h,0*X,hem(SC)*(.40+.55*fade),R)
if want('h4'):      # mohawk that leans back, shaved sides
    st=.030-ax+.004*noise(X,60,3);sd=np.minimum(SC,st);m=sd>-.004;R=locks(m,tangent(back+out*.2),.052,.0200,31);h=(.026+.008*sm(.02,.12,w))*(.82+.18*R)*sm(0,.014,sd)
    save('h4',sd,h,back*(.010*sm(0,.012,sd))[:,None],np.maximum(soft(sd,-.003,.004)*.95,soft(SC,-.006,.012)*.34*fade),R)
if want('h5'):      # swept back, longer
    m=SC>-.004;fl=tangent(back*1.0+down*(.55*side)[:,None]+np.c_[np.sign(x)*.10,0*x,0*x]);R=locks(m,fl,.085,.0270,41,.10);front=sm(.085,.13,w)*TOP
    h=(.0055+.0100*TOP+.0060*front)*(.72+.28*R)*grow(SC,.013);nape=sm(1.665,1.61,y)*sm(.03,-.02,w);save('h5',SC+.004*(R-.5)*sm(.10,.05,w),h,down*(.010*nape)[:,None],hem(SC)*.92,R)
if want('h6'):      # tied back in a knot
    KN=np.array([0,1.722,-.043]);m=SC>-.004;R=locks(m,tangent(KN-X),.095,.0230,51,.05);h=(.0075+.0040*TOP)*(.82+.18*R)*grow(SC,.014);dk=np.linalg.norm(X-KN,axis=1);b=sm(.021,.006,dk);dome=np.sqrt((1-(dk/.022)**2).clip(0,1))
    s=np.array([0,.25,-1.]);s/=np.linalg.norm(s);save('h6',SC,h*(1-b),s*(.030*dome**.55)[:,None]+(X-KN)*(.55*np.sin(np.pi*dome**.55)*(dk<.022))[:,None],hem(SC)*.90,np.where(dk<.022,.55+.4*np.abs(np.sin(np.arctan2(x,y-KN[1])*1.5+dk*160)),R))
if want('h7'):      # cornrows, front to back
    k=sm(.045,-.050,w);yc=1.690-.135*k;a=np.arctan2(x,y-yc);sp=.235*.088/np.hypot(.02,1.778-yc);u=a/sp;r=(u-np.round(u))*2;edge=np.abs(np.round(u))<=5;row=(1-(np.abs(r)/.80)**2).clip(0,1)**.6;s_=np.where(w>0,w,w)+(1.775-y)*np.sign(.03-w)*-.6
    plait=.5+.5*np.cos((s_*2*np.pi/.0125)+np.abs(r)*2.4);R=row*(.72+.28*plait);h=.0072*R*grow(SC,.010);save('h7',SC,h,0*X,soft(SC,-.004,.006)*(.42+.50*sm(.05,.5,row)),R)
if want('h8'):      # short afro, round, sharp line-up
    m=SC>-.004;R=curls(m,.0058,61);h=(.0060+.0220*sm(1.670,1.750,y))*(.90+.10*R)*np.sqrt(grow(SC,.030));save('h8',SC,h,0*X,hem(SC)*.95,R)      # round at the edge: a steep one tears
if want('h9'):      # longer on top, pushed up and to one side
    m=SC>-.004;fl=tangent(back*.75+np.tile([.75,0,0],(len(X),1))+out*.15);R=locks(m&(y>1.70),fl,.070,.0270,71,.13);front=sm(.06,.135,w)*TOP
    h=(.0030+.0150*TOP+.0150*front)*(.68+.32*R*sm(1.70,1.74,y))*grow(SC,.012);h=.0016*grow(SC,.012)*fade+(h-.0016)*sm(1.690,1.748,y);save('h9',SC+.004*(R-.5)*TOP,h,fl*(.0090*front)[:,None],hem(SC)*(.42+.52*fade),.7+(R-.7)*sm(1.70,1.74,y))
if want('h10'):     # a high knot, for longer hair: it shows from the front
    KN=np.array([0,1.768,-.004]);m=SC>-.004;R=locks(m,tangent(KN-X),.095,.0230,101,.05);dk=np.linalg.norm(X-KN,axis=1);b=sm(.036,.012,dk);dome=np.sqrt((1-(dk/.038)**2).clip(0,1));h=(.0085+.0045*TOP)*(.80+.20*R)*grow(SC,.020)
    s=nz(np.array([0,1.,-.35]));save('h10',SC,h*(1-b),s*(.062*dome**.7)[:,None]+(X-KN)*(.38*np.sin(np.pi*dome**.7)*(dk<.038))[:,None],hem(SC)*.90,np.where(dk<.038,.60+.35*np.sin(np.arctan2(x,w-KN[2])*2+dk*210),R))
# ---- beards
chin=sm(1.592,1.560,y)*sm(.030,.085,w);mw=sm(.046,.030,ax)*sm(1.578,1.596,y)*sm(.100,.118,w);mous=mw>.5;jaw=sm(1.620,1.575,y)
bf=tangent(np.c_[-x*4,-np.ones(len(x)),.25+0*x]);mf=tangent(np.c_[np.sign(x)*1.0,-.75+0*x,0*x]);bf=tangent(bf*(1-mw[:,None])+mf*mw[:,None])
def beard(id_,sd,base,tip,L,W,seed,edge=.013,drop=0.,dens=.92):
    m=sd>-.004;R=locks(m,bf,L,W,seed,.16);g=sm(0,1,sd/(edge+(.0035-edge)*mw));h=(base*(.45+.55*jaw)+tip*chin)*(.70+.30*R)*g
    h=h*(1-mw)+np.minimum(np.maximum(h,.0040*g),.0060)*(.75+.25*R)*mw;sl=np.array([0,-1.,.12])*(drop*chin**1.3*g*(.82+.18*R))[:,None]
    save(id_,sd+.0018*(R-.5)*(~mous),h,sl,(soft(sd,-.0015,.003)*mw+soft(sd,-.009,.007)*(1-mw))*dens,R)
gz=(.031-ax+.10*(1.60-y).clip(0,.05));goat=np.minimum(BD,np.where(w>.08,gz,-.05))
qx,qy=.040-ax,y-1.583
lipzone=np.where((w>.09)&(qx<0)&(qy<0),np.hypot(qx,qy),np.where(w>.09,np.maximum(-qx,-qy),.05))
if want('b1'):beard('b1',BD,.0030,.0022,.024,.0135,81,.016,0,.86)                # short, close to the jaw
if want('b2'):beard('b2',BD,.0070,.0070,.036,.0170,82,.017,.007)                  # full
if want('b3'):beard('b3',BD,.0090,.0110,.052,.0200,83,.020,.034)                  # long
if want('b4'):beard('b4',goat,.0045,.0060,.030,.0140,84,.007,.007)                # goatee with moustache
if want('b5'):beard('b5',np.where(mous,np.minimum(BD,.036-ax),-.02),.0062,0,.026,.0110,85,.005)          # moustache
if want('b6'):beard('b6',np.minimum(BD,lipzone),.0065,.0090,.036,.0170,86,.014,.010)       # no moustache
neck=sm(.002,.030,y-np.interp(w,[.0,.031,.056,.076,.095,.113,.13],[1.575,1.575,1.584,1.566,1.555,1.545,1.535]))      # gone before the head ends and the body begins
if want('s0'):save('s0',BD,0*x,0*X,soft(BD,-.017,.013)*neck*.62,np.ones(len(x)))          # stubble, full
if want('s1'):save('s1',goat,0*x,0*X,np.maximum(soft(goat,-.005,.005)*.62,soft(BD,-.010,.009)*neck*.22),np.ones(len(x)))
