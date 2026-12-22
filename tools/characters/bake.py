"""Skin maps from the sculpt. Two sheets: body (whole layout) and head (the head island, enlarged)."""
import paths
import ctypes,cv2,sys
from sculpt import *
R=ctypes.CDLL(paths.lib('ras'));fp=np.ctypeslib.ndpointer(np.float32,flags='C');up=np.ctypeslib.ndpointer(np.uint8,flags='C')
R.ras.argtypes=[ctypes.c_int,fp,fp,ctypes.c_int,ctypes.c_int,ctypes.c_int,fp,up];R.grow.argtypes=[fp,up,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int]
HU0,HV0,HU,HV=.636,.142,.364,.68 # head island window in the layout
v0=unsharp(V0,.45);v1=M1@v0
A1=lap(f1,len(v1))
def coarse(v1ref):
    d=disp(v1ref);
    for _ in range(2):d=.4*d+.6*(A1@d)
    return d
D1=coarse(v1) # what goes into the real geometry
def head_faces(ft,T):
    c=T[ft].mean(1);return (c[:,0]>.64)&(c[:,1]>.145)&(c[:,1]<.82)
rng=np.random.default_rng(3)
def value_noise(P,s,seed):
    g=np.random.default_rng(seed).random((64,64,64)).astype(np.float32);q=P*s;i=np.floor(q).astype(int);f=(q-i).astype(np.float32);f=f*f*(3-2*f);o=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1):o=o+g[(i[:,0]+a)&63,(i[:,1]+b)&63,(i[:,2]+c)&63]*(f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
    return o
def fbm(P,s,seed,n=4):
    o=0;a=.5
    for k in range(n):o=o+a*value_noise(P,s*2**k,seed+k);a*=.5
    return o/(1-.5**n)
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
gb=lambda P,c,w:np.exp(-(np.linalg.norm(P-c,axis=1)/w)**2)
def hairmasks(P):
    q=P*[1,1,1];x=np.abs(q[:,0]);y=q[:,1];z=q[:,2];n1=(fbm(P,70,11)-.5);n2=(fbm(P,260,17,2)-.5)
    th=np.degrees(np.arctan2(x,z-.045));yh=np.interp(th,[0,20,38,55,67,74,80,86,100,112,126,150,180],[1.737,1.738,1.741,1.722,1.700,1.672,1.650,1.680,1.668,1.632,1.606,1.588,1.582])
    r=np.hypot(x,z-.045);ear=S3(.066,.071,x)*S3(.026,.031,z)*S3(.070,.064,z)*S3(1.608,1.614,y)*S3(1.681,1.677,y);scalp=S3(-.007,.013,y-yh+n1*.012+n2*.008)*(1-ear)
    # beard: cheeks, jaw, moustache, chin
    yt=np.interp(th,[0,12,22,30,45,60,74,82],[1.619,1.618,1.612,1.606,1.612,1.632,1.662,1.675]);yb=np.interp(th,[0,40,70,90],[1.527,1.533,1.550,1.572])
    be=(1-ear)*S3(-.004,.015,yt-y+n1*.014+n2*.006)*S3(-.012,.018,y-yb+n1*.014)*S3(88,78,th)
    lip=S3(1.15,.85,np.hypot(x/.0290,(y-(1.5965+.0-.001*(x/.02)**2))/.0098));be=be*(1-S3(1.16,.98,np.hypot(x/.0290,(y-1.5965)/.0098))*(z>.1))
    be*=1-.75*np.exp(-((x-.014)/.008)**2-((y-1.580)/.006)**2) # bare spots under the lip
    be=np.maximum(be*S3(0,.02,z-.03+.02),0)
    bx=np.clip((x-.0115)/.043,0,1);yc=1.6838+.0062*np.sin(np.clip(bx/.68,0,1)*np.pi/2)-.013*np.clip((bx-.62)/.38,0,1)**1.4;hw=.0050*(1-.62*bx**1.4)*(.75+.25*np.clip(bx*6,0,1))+.0003
    br=.9*S3(1.45,.35,np.abs(y-yc+n2*.0016)/hw)*S3(.0095,.019,x)*S3(.058,.046,x)*(z>.06)
    return scalp,be,br,lip*(z>.1)
def veins(l,seed,n,amp):
    r=np.random.default_rng(seed);o=[]
    for _ in range(n):
        t=r.uniform(-.05,.3);a=r.uniform(-70,110) if l=='farm' else r.uniform(-60,40);p=[(t,a)]
        for _ in range(r.integers(4,8)):t+=r.uniform(.08,.16);a+=r.normal(0,17);p.append((t,a))
        p=[q for q in p if q[0]<1.0]
        if len(p)>2:o.append(p)
    return o
def sheet(faces,win,W,H,head):
    U=T1@(T1*0 if False else B.vt) if False else None
    uv2=(T2@(T1@B.vt));f=f2[faces];t=t2[faces];uv=(uv2[t]-[win[0],win[1]])/[win[2],win[3]];uv=np.stack([uv[...,0]*W,(1-uv[...,1])*H],2)
    p=level2(v0);n=normals(p,f2);v1d=v1+normals(v1,f1)*D1[:,None];n1=normals(v1d,f1)
    # base surface seen by the game: level 1 mesh with coarse relief; carry its normal to the finer mesh linearly
    lin=lambda a:np.concatenate([a,(a[E2[:,0]]+a[E2[:,1]])/2,a[f1].mean(1)])
    att=np.concatenate([p,n,lin(n1)],1).astype(np.float32)
    tri=[[0,1,2],[0,2,3]];ua=np.concatenate([uv[:,k] for k in tri]).astype(np.float32);aa=np.concatenate([att[f[:,k]] for k in tri]).astype(np.float32)
    im=np.zeros((H,W,9),np.float32);m=np.zeros((H,W),np.uint8);R.ras(len(ua),np.ascontiguousarray(ua.reshape(-1,6)),np.ascontiguousarray(aa.reshape(-1,27)),9,W,H,im,m);return im,m
es=np.sort(np.stack([f1,np.roll(f1,-1,1)],2).reshape(-1,2),1);E2=np.unique(es,axis=0)
VE=[]
for l,s,k in(('farm',5,7),('uarm',9,3)):
    for p in veins(l,s,k,1):VE.append(dense(limb(l,p)))
VE.append(dense(UA((.05,8),(.35,12),(.62,-6),(.95,-24))));VE.append(dense(F((.030,1.040),(.045,1.01),(.05,.98))))
def make(name,faces,win,W,H,head):
    im,m=sheet(faces,win,W,H,head);ix=np.nonzero(m.ravel());I=ix[0];a=im.reshape(-1,9)[I];P=a[:,:3].astype(np.float64);N=a[:,3:6].astype(np.float64);N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9;G=a[:,6:9].astype(np.float64);G/=np.linalg.norm(G,axis=1,keepdims=True)+1e-9
    d=disp(P);M=P*[np.sign(P[:,0]).max() if False else 1,1,1];Pm=P.copy();Pm[:,0]=np.abs(Pm[:,0])
    ve=np.zeros(len(P));vt=np.zeros(len(P))
    if not head:
        for p in VE:
            q=cKDTree(p);dd,i=q.query(Pm,distance_upper_bound=.010);g=np.isfinite(dd);tp=np.minimum(1,np.minimum(i[g],len(p)-1-i[g])/25.);ve[g]=np.maximum(ve[g],np.exp(-(dd[g]/.0019)**2)*tp);vt[g]=np.maximum(vt[g],np.exp(-(dd[g]/.0032)**2)*tp)
    nz=fbm(P,42,1)-.5;nf=fbm(P,190,5,3)-.5;nv=fbm(P,900,23,2)-.5
    cre=np.abs(fbm(P,330,31,2)-.5)
    d=d+ve*.0011+nf*.00028+nv*.00014-S3(.05,.0,cre)*.00010
    tone=.5+nz*.16+nf*.10+nv*.06;red=.10+nz*.10;rough=.5+nz*.12+nf*.1;extra=np.zeros(len(P));y=P[:,1];x=Pm[:,0];z=P[:,2]
    if head:
        sc,be,br,lip=hairmasks(P);
        # face relief: brow wrinkles, crow's feet, folds beside the mouth, under eye
        for yy,am in((1.712,.00028),(1.722,.00028),(1.703,.0002)):d-=am*np.exp(-((y-yy-.0035*np.cos(x*70)+nf*.003)/.0013)**2)*S3(.045,.02,x)*(z>.08)
        for s in(-1,1):
            pass
        d-=.0004*np.exp(-((x-.0055-.05*(y-1.692))/.0011)**2)*S3(.012,.004,np.abs(y-1.694))*(z>.1)
        fold=spline([(.021,1.622),(.028,1.612),(.034,1.600),(.036,1.588)]);dd,_=cKDTree(fold).query(np.stack([x,y],1));d-=.0009*np.exp(-(dd/.0022)**2)*(z>.09)
        for k,(a0,a1) in enumerate((((.0475,1.669),(.058,1.675)),((.0475,1.665),(.059,1.665)),((.047,1.661),(.057,1.655)))):
            q=spline([a0,a1]);dd,_=cKDTree(q).query(np.stack([x,y],1));d-=.0004*np.exp(-(dd/.0009)**2)*(z>.06)
        eb=spline([(.014,1.6575),(.028,1.6525),(.043,1.658)]);dd,_=cKDTree(eb).query(np.stack([x,y],1));d-=.0005*np.exp(-(dd/.0018)**2)*(z>.08)
        lw=np.abs(np.sin(P[:,0]*1900+nf*9));d-=lip*.00022*(1-lw)
        red+=lip*.62+.30*np.exp(-((x/.016)**2+((y-1.627)/.016)**2))*(z>.12)+.26*np.exp(-(((x-.043)/.022)**2+((y-1.628)/.018)**2))*(z>.08)
        ear=S3(.070,.078,x)*S3(1.600,1.62,y)*S3(1.69,1.675,y);red+=ear*.28
        lid=np.exp(-(((x-.030)/.021)**2+((y-1.669)/.010)**2))*(z>.09);red+=lid*.20;tone-=lid*.09
        tone-=.10*np.exp(-(((x-.028)/.017)**2+((y-1.655)/.006)**2))*(z>.09) # under the eyes
        tone+=.05*np.exp(-((x/.03)**2+((y-1.715)/.02)**2))*(z>.09)
        rough+=-.20*np.exp(-((x/.018)**2+((y-1.65)/.035)**2))*(z>.11)-.13*np.exp(-((x/.05)**2+((y-1.72)/.025)**2))*(z>.08)-.22*lip+.1*be
        # moles, freckles, small scars
        r=np.random.default_rng(12);c=P[r.integers(0,len(P),46)];dd,i=cKDTree(c).query(P);s=r.uniform(.0006,.0016,46);tone-=.24*np.exp(-(dd/s[i])**2)*(sc<.3)
        d+=-.0010*np.exp(-(cKDTree(spline([(.040,1.694),(.047,1.688),(.052,1.6795)])).query(P[:,:2])[0]/.0010)**2)*(z>.05)
    else:
        nip=np.array([[s*NIP[0],NIP[1],NIP[2]] for s in(-1,1)]);dd=cKDTree(nip).query(P)[0];a=S3(.0135,.0095,dd+nf*.004);red+=a*.42;tone-=a*.13;d+=.0022*np.exp(-(dd/.0032)**2)
        for nm,w,am in(('l-elbow',.050,.30),('l-knee',.062,.16),('l-ankle',.05,.10)):
            c=J(nm);q=np.linalg.norm(Pm-c,axis=1);back=(N[:,2]<0) if nm=='l-elbow' else (N[:,2]>0);red+=am*S3(w,w*.4,q)*back;
            if nm!='l-ankle':wr=np.abs(np.sin((y*(1 if nm!='l-elbow' else .8)+z*.5)*620+nf*7));d-=.00045*(1-wr)**2*S3(w*.9,w*.4,q)*back
        for k in range(2,6):
            for j,w in((1,.011),(2,.009),(3,.007)):
                c=J(f'l-finger-{k}-{j}');q=np.linalg.norm(Pm-c,axis=1);red+=.32*np.exp(-(q/w)**2)
        hc=J('l-hand-3');palm=S3(.12,.09,np.linalg.norm(Pm-hc,axis=1));pd=PALM;inner=S3(-.05,.45,N@(pd) if False else (N*np.stack([np.sign(P[:,0]),np.ones(len(P)),np.ones(len(P))],1))@pd);extra=np.maximum(extra,palm*inner)
        sole=S3(-.4,-.8,N[:,1])*S3(.05,.03,y);extra=np.maximum(extra,sole);red+=.18*extra
        toe=S3(.12,.17,z)*S3(.06,.04,y);red+=.12*toe
        for msk,sg in((NAILF,1),(NAILT,1)):
            u=msk[I];red+=u*.18;tone+=u*.06;rough-=u*.35;d+=u*.0004
        tone-=vt*.055;red-=vt*.10
        # chest, forearm and shin hair is a scatter of short dark strokes
        hz=np.maximum(np.maximum(.55*np.exp(-((x/.07)**2+((y-1.36)/.07)**2))*(N[:,2]>.3),.28*np.exp(-((x/.012)**2))*S3(1.12,1.06,y)*S3(.9,.95,y)*(N[:,2]>.3)),0)
        t,ph,_,_=limbco('farm',Pm);hz=np.maximum(hz,.7*S3(.05,.25,t)*S3(1.05,.95,t)*S3(-.2,.6,np.cos(ph-.7))*(Pm[:,0]>.33));t,ph,_,_=limbco('shin',Pm);hz=np.maximum(hz,.9*S3(.02,.2,t)*S3(1.0,.85,t)*(P[:,1]<.55)*S3(-.9,.2,np.cos(ph)))
        t,ph,_,_=limbco('thigh',Pm);hz=np.maximum(hz,.55*S3(.5,.8,t)*(t<1.05)*(P[:,1]<.75)*S3(-.8,.4,np.cos(ph)))
        HZ[0]=(I,hz)
        r=np.random.default_rng(8);c=P[r.integers(0,len(P),150)];dd,i=cKDTree(c).query(P);s=r.uniform(.0008,.0022,150);tone-=.22*np.exp(-(dd/s[i])**2)
    q=np.zeros((H*W,3),np.float32);hp=P+N*d[:,None];q[I]=hp;q=q.reshape(H,W,3);mm=m.copy();R.grow(q,mm,3,W,H,3)
    du=np.zeros_like(q);dv=np.zeros_like(q);du[:,1:-1]=q[:,2:]-q[:,:-2];dv[1:-1]=q[:-2]-q[2:] # v runs up
    n=np.cross(du,dv).reshape(-1,3)[I].astype(np.float64);l=np.linalg.norm(n,axis=1,keepdims=True);n/=l+1e-12
    p0=np.zeros((H*W,3),np.float32);p0[I]=P;p0=p0.reshape(H,W,3);mm=m.copy();R.grow(p0,mm,3,W,H,3);tu=np.zeros_like(p0);tu[:,1:-1]=p0[:,2:]-p0[:,:-2];T=tu.reshape(-1,3)[I].astype(np.float64)
    fl=np.sign(np.einsum('ij,ij->i',n,N));n*=fl[:,None];bad=~np.isfinite(n).all(1)|(np.einsum('ij,ij->i',n,N)<.2);n[bad]=N[bad];rim=cv2.erode(m,np.ones((5,5),np.uint8)).reshape(-1)[I]==0;n[rim]=N[rim]
    # tangent frame matching what the game gets from the exported mesh (uv based, orthogonal to the coarse normal)
    T-=G*np.einsum('ij,ij->i',T,G)[:,None];T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-12;Bt=np.cross(G,T);print(name,'mirrored uv' if fl.mean()<0 else 'plain uv',fl.mean());Bt*=np.sign(fl)[:,None]
    tn=np.stack([np.einsum('ij,ij->i',n,T),np.einsum('ij,ij->i',n,Bt),np.einsum('ij,ij->i',n,G)],1)
    cav=np.zeros((H*W),np.float32);cav[I]=d*1000;c2=cav.reshape(H,W);w=m.astype(np.float32);bl=cv2.GaussianBlur(c2,(0,0),9 if not head else 12)/np.maximum(cv2.GaussianBlur(w,(0,0),9 if not head else 12),1e-3);cv=np.clip((c2-bl).ravel()[I]*.10,-.16,.08)
    tone+=cv;red+=np.clip(-cv,0,.1)
    def out(cols):
        o=np.zeros((H*W,len(cols)),np.float32);o[I]=np.stack(cols,1);mm=m.copy();o=np.ascontiguousarray(o.reshape(H,W,-1));R.grow(o,mm,len(cols),W,H,10);o[mm==0]=np.stack(cols,1).mean(0);return np.clip(o*255+.5,0,255).astype(np.uint8)
    ao=np.maximum(AO[name].reshape(-1)[I],.22)
    nn=out([tn[:,0]*.5+.5,tn[:,1]*.5+.5,ao]);dd=out([tone,red,rough,extra if not head else lip]);cv2.imwrite(f'tex/{name}_n.png',nn[...,::-1]);cv2.imwrite(f'tex/{name}_d.png',dd[...,[2,1,0,3]])
    if head:h=out([sc,be,br]);cv2.imwrite('tex/head_h.png',h[...,::-1])
    else:
        hz=out([hz]);cv2.imwrite('tex/body_h.png',hz[...,0])
HZ=[0]
