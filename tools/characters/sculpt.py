"""Muscle definition painted as strokes on the reference body, evaluated anywhere on the surface."""
import numpy as np
from scipy.sparse import coo_matrix,diags
from scipy.spatial import cKDTree
from mh import *
FIT=dict(muscle=.88,weight=.40,height=.52,prop=.65,race=dict(caucasian=1),detail={'torso/torso-vshape-incr':.15,'torso/torso-muscle-dorsi-incr':.4,'torso/torso-muscle-pectoral-incr':.3,'armslegs/*-upperarm-shoulder-muscle-incr':.1,'neck/neck-scale-horiz-incr':.55,'neck/neck-scale-depth-incr':.35,'neck/neck-back-scale-depth-incr':.5,'head/head-scale-horiz-incr':.12,'head/head-scale-vert-incr':.1,'head/head-scale-depth-incr':.1,'armslegs/*-lowerarm-muscle-incr':.3})
def subdiv(f,ft,n,nt):
    """Catmull-Clark. returns new faces, new uv faces, vertex matrix, uv matrix (uv is split along seams, linear)"""
    m=len(f);e=np.stack([f,np.roll(f,-1,1)],2).reshape(-1,2);es=np.sort(e,1);u,inv,cnt=np.unique(es,axis=0,return_inverse=True,return_counts=True);inv=inv.ravel();ne=len(u);fi=np.repeat(np.arange(m),4)
    F=coo_matrix((np.full(m*4,.25),(fi,f.ravel())),shape=(m,n)).tocsr()
    bd=cnt!=2;E0=coo_matrix((np.full(ne*2,.5),(np.repeat(np.arange(ne),2),u.ravel())),shape=(ne,n)).tocsr()
    EF=coo_matrix((np.ones(m*4),(inv,fi)),shape=(ne,m)).tocsr();EF=diags(1/np.maximum(cnt,1))@EF
    E=diags(np.where(bd,1.,.5))@E0+diags(np.where(bd,0.,.5))@(EF@F)
    val=np.zeros(n);np.add.at(val,u.ravel(),1);VE=coo_matrix((np.ones(ne*2),(u.ravel(),np.repeat(np.arange(ne),2))),shape=(n,ne)).tocsr();VF=coo_matrix((np.ones(m*4),(f.ravel(),fi)),shape=(n,m)).tocsr()
    fc=np.asarray(VF.sum(1)).ravel();bv=np.zeros(n,bool);bv[u[bd].ravel()]=True;k=np.maximum(val,1)
    I=diags(np.ones(n));inner=diags((k-3)/k)@I+diags(2/k)@(diags(1/k)@VE@E0)+diags(1/k)@(diags(1/np.maximum(fc,1))@VF@F)
    VB=VE@diags(bd*1.)@E0;bc=np.asarray((VE@diags(bd*1.)).sum(1)).ravel();outer=.5*I+.5*diags(1/np.maximum(bc,1))@VB
    V=diags(np.where(bv|(val==0),0.,1.))@inner+diags(np.where(bv,1.,0.))@outer+diags((val==0)*1.)@I
    from scipy.sparse import vstack
    M=vstack([V,E,F]).tocsr();ei=inv.reshape(m,4);ff=n+ne+np.arange(m)
    nf=np.stack([np.stack([f[:,i],n+ei[:,i],ff,n+ei[:,(i-1)%4]],1) for i in range(4)],1).reshape(-1,4)
    et=np.sort(np.stack([ft,np.roll(ft,-1,1)],2).reshape(-1,2),1);ut,it=np.unique(et,axis=0,return_inverse=True);it=it.ravel().reshape(m,4);nn=len(ut)
    T=vstack([diags(np.ones(nt)),coo_matrix((np.full(nn*2,.5),(np.repeat(np.arange(nn),2),ut.ravel())),shape=(nn,nt)),coo_matrix((np.full(m*4,.25),(fi,ft.ravel())),shape=(m,nt))]).tocsr();tf=nt+nn+np.arange(m)
    nft=np.stack([np.stack([ft[:,i],nt+it[:,i],tf,nt+it[:,(i-1)%4]],1) for i in range(4)],1).reshape(-1,4)
    return nf,nft,M,T
def normals(v,f):
    n=np.cross(v[f[:,2]]-v[f[:,0]],v[f[:,3]]-v[f[:,1]]);o=np.zeros_like(v)
    for i in range(4):np.add.at(o,f[:,i],n)
    return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-12)
BF=B.f[B.faces('body')];BT=B.ft[B.faces('body')]
V0=build(**FIT)
f1,t1,M1,T1=subdiv(BF,BT,len(B.v),len(B.vt))
f2,t2,M2,T2=subdiv(f1,t1,M1.shape[0],T1.shape[0])
def level2(v):return M2@(M1@v)
used=np.zeros(M2.shape[0],bool);used[f2.ravel()]=True
S2=level2(V0);N2=normals(S2,f2);Su=S2[used];Nu=N2[used]
J=lambda n:B.joint(V0,n)
def spline(p,n=60):
    p=np.asarray(p,float)
    if len(p)==2:t=np.linspace(0,1,n)[:,None];return p[0]*(1-t)+p[1]*t
    from scipy.interpolate import splprep,splev
    tck,_=splprep(p.T,s=0,k=min(3,len(p)-1));return np.stack(splev(np.linspace(0,1,n),tck),1)
def proj(q,side):
    """x,y points (left half) -> surface, seen from the front/back/side"""
    q=spline(q);ax,sg=dict(front=(2,1),back=(2,-1),side=(0,1))[side];o=[i for i in range(3) if i!=ax]
    if side=='side':q=q[:,::-1] # given as (z,y) -> (y,z)
    m=(Nu[:,ax]*sg>.12)&(Su[:,0]>-.03)
    if side=='side':m&=Su[:,0]<.26
    d,i=cKDTree(Su[m][:,o]).query(q);p=Su[m][i];return smooth(p)
def smooth(p):
    for _ in range(40):p[1:-1]=(p[:-2]+2*p[1:-1]+p[2:])/4
    return p
LIMB=dict(uarm=('l-shoulder','l-elbow',(0,0,1)),farm=('l-elbow','l-hand',(0,1,0)),thigh=('l-upper-leg','l-knee',(0,0,1)),shin=('l-knee','l-ankle',(0,0,1)))
def limbco(l,P):
    a,b,r=LIMB[l];a,b=J(a),J(b);ax=b-a;L=np.linalg.norm(ax);ax/=L;r=np.array(r,float);r-=ax*(r@ax);r/=np.linalg.norm(r);s=np.cross(ax,r);s*=np.sign(s[0]);d=P-a;t=d@ax;q=d-t[:,None]*ax;return t/L,np.arctan2(q@s,q@r),np.linalg.norm(q,axis=1),L
LC={l:limbco(l,Su) for l in LIMB}
def limb(l,q):
    """points (t along the limb, angle in degrees: 0 front, 90 outside, 180 back, 270 inside)"""
    q=spline(q);t,ph,r,L=LC[l];m=(Su[:,0]>.02)&(t>-.25)&(t<1.2)&(r<(.13 if l!='thigh' else .16));rr=.05 if l in('uarm','farm') else .07
    a=np.stack([t[m]*L,np.cos(ph[m])*rr,np.sin(ph[m])*rr],1);g=np.radians(q[:,1]);b=np.stack([q[:,0]*L,np.cos(g)*rr,np.sin(g)*rr],1);d,i=cKDTree(a).query(b);return smooth(Su[m][i])
OPS=[] # (points, amount in mm, width in mm, power)
def dense(p):
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];m=max(4,int(s[-1]/.0015));q=np.linspace(0,s[-1],m);return np.stack([np.interp(q,s,p[:,i]) for i in range(3)],1)
def line(p,mm,w,mirror=True):
    p=dense(p);n=len(p);tp=np.minimum(1,np.minimum(np.linspace(0,5,n),np.linspace(5,0,n)));OPS.append((p,mm*tp*.001,w*.001))
    if mirror:OPS.append((p*[-1,1,1],mm*tp*.001,w*.001))
def blob(p,mm,w):
    p=np.atleast_2d(p);OPS.append((p,np.full(len(p),mm*.001),w*.001));OPS.append((p*[-1,1,1],np.full(len(p),mm*.001),w*.001))
F=lambda *q:proj(q,'front');K=lambda *q:proj(q,'back');Z=lambda *q:proj(q,'side')
UA=lambda *q:limb('uarm',q);FA=lambda *q:limb('farm',q);TH=lambda *q:limb('thigh',q);SH=lambda *q:limb('shin',q)
# --- neck and collar
line(Z((.012,1.578),(.034,1.535),(.052,1.50),(.066,1.478)),3.0,9);line(Z((-.010,1.565),(.008,1.525),(.026,1.492)),-2.4,10);line(Z((.040,1.570),(.058,1.530),(.070,1.50)),-2.0,8)
line(F((.022,1.468),(.07,1.478),(.12,1.488),(.175,1.497)),4.0,6.5);line(F((.03,1.450),(.08,1.460),(.13,1.468)),-2.6,9);line(F((.04,1.492),(.08,1.500),(.13,1.512)),-3.4,10)
blob(F((0,1.478),(0,1.4781)),-3,10)
# --- chest
line(F((0,1.445),(0,1.36),(0,1.275)),-4.2,8,False)
line(F((.012,1.292),(.04,1.268),(.085,1.258),(.13,1.270),(.165,1.305)),-4.8,11.5)
line(F((.165,1.305),(.185,1.345),(.198,1.39)),-3.5,9)
line(F((.03,1.325),(.07,1.305),(.115,1.302),(.15,1.325)),4.5,26);line(F((.03,1.39),(.09,1.40),(.14,1.395)),2.6,28)
line(F((.095,1.462),(.135,1.435),(.170,1.402),(.195,1.36)),-3.6,8)
line(F((.012,1.43),(.015,1.36),(.02,1.30)),1.5,7)
for a in(0,1,2,3):line(F((.03+.004*a,1.335+.026*a),(.08,1.345+.026*a),(.135+.006*a,1.372+.018*a)),-.7,5)
# --- belly
line(F((0,1.262),(0,1.17),(0,1.105),(0,1.0)),-3.2,8.5,False)
line(F((.048,1.258),(.060,1.215),(.064,1.15),(.062,1.09),(.052,1.03),(.035,.975)),-3.4,11)
for y,b,w in((1.226,.006,.050),(1.168,.004,.056),(1.108,.002,.056)):line(F((.004,y),(.028,y+b),(w,y-b)),-2.7,8.5)
for y in(1.247,1.198,1.139):line(F((.018,y),(.044,y)),3.6,19)
line(F((.024,1.078),(.026,1.04),(.02,1.0)),3.0,17)
blob(F((0,1.088),(0,1.0881)),-2.5,6)
line(F((.052,1.250),(.09,1.222),(.125,1.172),(.140,1.13)),-3.6,8);line(F((.06,1.262),(.10,1.236),(.138,1.180)),2.2,10)
line(F((.128,1.050),(.108,1.012),(.080,.975),(.055,.94)),-4.0,11);line(F((.118,1.060),(.092,1.02),(.068,.985)),2.4,14)
# --- ribs: serratus and obliques, seen from the side (z, y)
for i,(y,z) in enumerate(((1.292,.052),(1.258,.060),(1.224,.062),(1.190,.058))):
    line(Z((z-.052,y+.030),(z-.020,y+.010),(z+.012,y-.012)),-3.4,5.5);line(Z((z-.050,y+.013),(z-.018,y-.007),(z+.008,y-.024)),3.4,9)
line(Z((-.045,1.36),(-.030,1.27),(-.028,1.19),(-.042,1.11)),-3.8,10);line(Z((-.075,1.33),(-.060,1.26),(-.056,1.19)),2.6,20)
for y in(1.16,1.125,1.09):line(Z((-.010,y+.02),(.03,y),(.062,y-.028)),-1.1,7)

# --- back
line(K((0,1.47),(0,1.36),(0,1.20),(0,1.02)),-6.5,9,False);line(K((.032,1.30),(.036,1.20),(.036,1.10),(.028,1.01)),5.0,17);line(K((.066,1.20),(.068,1.12),(.056,1.03)),-3.4,12)
line(K((.004,1.215),(.035,1.275),(.068,1.345),(.095,1.408)),-3.8,8);line(K((.095,1.408),(.135,1.442),(.175,1.470)),-3.0,8)
line(K((.018,1.29),(.040,1.345),(.055,1.40)),3.2,20);line(K((.03,1.45),(.08,1.475),(.12,1.487)),3.0,20)
line(K((.075,1.40),(.080,1.35),(.098,1.30),(.120,1.278)),-3.6,9);line(K((.105,1.375),(.14,1.375),(.172,1.385)),4.2,20)
line(K((.110,1.340),(.150,1.338),(.180,1.352)),-3.4,8);line(K((.115,1.312),(.15,1.312),(.178,1.325)),3.4,13)
line(K((.108,1.418),(.15,1.420),(.19,1.415)),-2.8,8)
line(K((.030,1.10),(.075,1.135),(.110,1.175),(.140,1.235)),-2.6,11);line(K((.075,1.215),(.115,1.25),(.145,1.29)),3.4,28)
line(K((.030,1.045),(.045,1.035)),-3.5,11)
# --- arms
line(UA((-.05,-35),(.18,-22),(.36,18),(.47,62),(.485,90)),-4.6,8);line(UA((-.02,200),(.16,185),(.34,150),(.46,110),(.485,90)),-4.6,8)
line(UA((-.10,35),(.12,38),(.32,62)),-1.6,8);line(UA((-.10,125),(.12,128),(.32,110)),-1.8,8)
line(UA((.05,0),(.22,30)),3.0,20);line(UA((-.02,80),(.20,84)),3.4,22);line(UA((.05,165),(.20,145)),3.0,20)
line(UA((.46,0),(.62,-4),(.78,-6)),6.0,22);line(UA((.40,42),(.60,52),(.80,58),(.93,50)),-4.2,8);line(UA((.44,-52),(.64,-58),(.84,-55)),-4.0,9)
line(UA((.88,-30),(.925,-5),(.93,20)),-3.0,8);line(UA((.55,64),(.72,72),(.86,72)),2.6,11)
line(UA((.36,140),(.52,136),(.66,140)),5.0,16);line(UA((.30,205),(.50,208),(.66,205)),4.6,18);line(UA((.52,160),(.68,162),(.80,172)),-4.6,10);line(UA((.78,150),(.86,178),(.80,205)),-2.6,10);line(UA((.50,96),(.68,98),(.86,104)),-3.6,8)
blob(UA((.99,180),(.99,180.1)),3.5,13)
# forearms
line(FA((-.06,62),(.14,48),(.34,38),(.52,30)),4.6,14);line(FA((.00,28),(.18,22),(.40,14)),-3.6,8);line(FA((.02,92),(.24,82),(.46,66),(.62,55)),-3.6,7.5);line(FA((.05,120),(.26,112),(.46,98)),3.6,13);line(FA((.05,150),(.30,140),(.55,122),(.72,108)),-3.0,7.5)
line(FA((.06,-30),(.24,-32),(.42,-28)),4.0,18);line(FA((.10,-75),(.34,-68),(.60,-50)),-2.4,8);line(FA((.70,-22),(.86,-18),(.98,-14)),2.2,4.5);line(FA((.74,-2),(.88,-2),(.98,-3)),1.6,4.5);line(FA((.02,176),(.35,168),(.70,156),(.93,140)),2.0,6)
# --- legs
line(TH((.10,-8),(.40,-2),(.66,-2),(.84,0)),4.0,24);line(TH((.30,40),(.55,34),(.76,30),(.88,34)),-3.8,10);line(TH((.35,64),(.58,58),(.78,54)),5.0,24)
line(TH((.45,-34),(.64,-32),(.82,-26)),-4.0,9);line(TH((.68,-56),(.80,-54),(.90,-48)),6.8,17);line(TH((.12,-62),(.40,-78),(.70,-88),(.92,-96)),-3.6,11)
line(TH((.20,98),(.50,100),(.80,104)),-4.6,10);line(TH((.35,150),(.60,150),(.85,140)),4.0,20);line(TH((.35,200),(.60,204),(.85,215)),4.0,20);line(TH((.40,178),(.66,178),(.90,180)),-3.4,11)
blob(TH((.985,2),(.985,2.1)),4.2,18);line(TH((.93,-24),(.90,0),(.93,26)),-3.4,8);line(SH((.07,-26),(.06,-34),(.0,-36)),-3.0,8);line(SH((.07,26),(.06,34),(.0,36)),-3.0,8);blob(SH((.125,0),(.125,.1)),3.0,10);line(SH((.05,0),(.10,0)),2.2,9)
line(SH((.16,-6),(.40,-10),(.70,-12),(.92,-14)),2.4,7);line(SH((.18,14),(.38,14),(.62,8)),3.2,14);line(SH((.14,42),(.40,42),(.70,34)),-2.4,8);line(SH((.18,68),(.42,68),(.64,64)),2.6,13);line(SH((.12,-28),(.36,-30),(.62,-30)),-2.8,8)
line(SH((.12,-128),(.26,-126),(.40,-126)),6.4,23);line(SH((.12,138),(.24,136),(.36,136)),5.2,21);line(SH((.08,184),(.28,182),(.46,182)),-3.8,8);line(SH((.52,-140),(.50,-172),(.46,-184)),-3.6,8);line(SH((.46,-184),(.44,-206),(.40,-228)),-3.4,8);line(SH((.14,-92),(.36,-92),(.56,-96)),-3.4,9);line(SH((.12,104),(.36,102),(.60,104)),-3.4,9)
line(SH((.66,180),(.82,180),(.98,180)),3.0,8);line(SH((.72,150),(.86,150),(.98,146)),-3.0,8);line(SH((.72,-150),(.86,-150),(.98,-146)),-3.0,8)
def disp(P,k=1.,ops=None):
    """height in metres added along the normal"""
    o=np.zeros(len(P))
    for p,a,w in(ops or OPS):
        lo=p.min(0)-3*w;hi=p.max(0)+3*w;m=np.nonzero(((P>lo)&(P<hi)).all(1))[0]
        if not len(m):continue
        q=p if len(p)<3 else p;d,i=cKDTree(q).query(P[m],distance_upper_bound=3*w);g=np.isfinite(d);o[m[g]]+=a[i[g]]*np.exp(-(d[g]/w)**2)
    return o*k
def lap(f,n):
    e=np.concatenate([np.stack([f[:,i],f[:,(i+1)%4]],1) for i in range(4)]);e=np.concatenate([e,e[:,::-1]]);A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)).tocsr();A.data[:]=1;return diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
L0=lap(BF,len(B.v))
def unsharp(v,k=.5,it=14):
    """bring out the anatomy that is already in the body; face, hands and feet are left alone"""
    s=v.copy()
    for _ in range(it):s=s+.6*(L0@s-s)
    w=np.clip((1.50-v[:,1])/.06,0,1)*np.clip((v[:,1]-.12)/.08,0,1);h=J('l-hand');d=np.linalg.norm(np.abs(v*[1,0,0])+v*[0,1,1]-h,axis=1);w*=np.clip((d-.05)/.05,0,1)*np.clip((h[2]+.02-v[:,2])/.05,0,1)
    n=normals(v,BF);a=np.einsum('ij,ij->i',v-s,n);return v+n*(np.clip(a,-.012,.012)*k*w)[:,None]
