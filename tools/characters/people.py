"""Turns the sculpted body into game meshes: head, body, hair, shorts, gloves, clothes, with shape keys and skin weights."""
import numpy as np,cv2,sys
from sculpt import *
from rigdef import *
from scipy.sparse import vstack,identity,csr_matrix
from skimage.measure import marching_cubes
HU0,HV0,HU,HV=.636,.142,.364,.68
A1=lap(f1,M1.shape[0]);W1=M1@W0;UV1=T1@B.vt
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def cen(ft):return UV1[ft].mean(1)
_c=cen(t1);HEADF=(_c[:,0]>.64)&(_c[:,1]>.145)&(_c[:,1]<.82)&((M1@V0)[f1].mean(1)[:,1]>1.4);MOUTHF=(_c[:,0]>.755)&(_c[:,1]<.14);EYEF=(_c[:,0]<.156)&(_c[:,1]>.54)&(_c[:,1]<.64)
SLIM=dict(FIT)
def dd(d,base):x=dict(base);x['detail']=dict(base['detail'],**d);return x
def faces_for(F):
    RACE=lambda r:dict(F,race={r:1.})
    dd_=lambda d:dd(d,F)
    return {
 'african':RACE('african'),'asian':RACE('asian'),
 'square':dd_({'head/head-square':.55,'chin/chin-width-incr':.6,'chin/chin-bones-incr':.5,'chin/chin-prominent-incr':.3,'mouth/mouth-scale-horiz-incr':.25}),
 'long':dd_({'head/head-rectangular':.5,'chin/chin-height-incr':.55,'nose/nose-scale-vert-incr':.35,'cheek/*-cheek-volume-decr':.6,'head/head-fat-decr':.5}),
 'round':dd_({'head/head-round':.55,'head/head-fat-incr':.45,'cheek/*-cheek-volume-incr':.5,'nose/nose-point-width-incr':.4,'chin/chin-height-decr':.3}),
 'broken':dd_({'nose/nose-compression-compress':.35,'nose/nose-width1-incr':.55,'nose/nose-width2-incr':.6,'nose/nose-hump-incr':.5,'asym/asym-nose-1-l':.8,'asym/asym-nose-3-r':.7,'ears/*-ear-shape-round':.6,'ears/*-ear-flap-incr':.6,'ears/*-ear-wing-incr':.35}),
 'brow':dd_({'eyebrows/eyebrows-trans-down':.55,'eyebrows/eyebrows-trans-forward':.6,'eyes/*-eye-push1-in':.35,'forehead/forehead-trans-backward':.35,'eyes/*-eye-height2-decr':.35}),
 'nose':dd_({'nose/nose-scale-horiz-incr':.5,'nose/nose-scale-depth-incr':.5,'nose/nose-point-down':.35,'nose/nose-hump-incr':.35,'mouth/mouth-upperlip-volume-decr':.3}),
 'lips':dd_({'mouth/mouth-lowerlip-volume-incr':.6,'mouth/mouth-upperlip-volume-incr':.6,'mouth/mouth-scale-horiz-decr':.15,'eyes/*-eye-scale-incr':.25}),
 'old':dict(F,old=.62),
}
FACES=faces_for(FIT)
X='expression/units/caucasian/'
EXPR={'blink':{X+'eye-left-closure':1.,X+'eye-right-closure':1.},'angry':{X+'eyebrows-left-down':.9,X+'eyebrows-right-down':.9,X+'eye-left-slit':.35,X+'eye-right-slit':.35,X+'nose-compression':.4},
 'grit':{X+'mouth-retraction':.7,X+'mouth-parling':.7,X+'mouth-corner-puller':.2,X+'nose-left-elevation':.5,X+'nose-right-elevation':.5,X+'eye-left-slit':.4,X+'eye-right-slit':.4,X+'neck-platysma':.5},'open':{X+'mouth-open':.62,X+'mouth-part-later':.2},
 'swell':{'eyes/l-eye-bag-incr':1.2,'eyes/l-eye-eyefold-down':.9,X+'eye-left-closure':.62,X+'eye-left-slit':.4,'cheek/l-cheek-bones-incr':.6,'cheek/l-cheek-volume-incr':.6}}
BODIES={'heavy':dict(FIT,weight=.72,muscle=.86),'lean':dict(FIT,weight=.24,muscle=.78)}
class Shapes:
    def __init__(s,base,bodies,faces,expr,k_unsharp=.45,relief=1.):
        s.v=unsharp(build(**base),k_unsharp) if k_unsharp else build(**base);s.R=rest(s.v);s.relief=relief;s.base=base
        neck=lambda v:S3(1.505,1.545,s.v[:,1])[:,None];s.d={};s.body=[];s.face=[]
        for n,k in bodies.items():
            u=unsharp(build(**k),k_unsharp) if k_unsharp else build(**k);u=lbs(u,W0,seg_scale(rest(u),s.R));s.d[n]=(u-s.v)*(1-.8*neck(u)*S3(1.55,1.60,s.v[:,1])[:,None]);s.body.append(n)
        b0=build(**base);j=lambda v:jt(v,'neck03____head')
        for n,k in faces.items():
            u=build(**k);u=u-j(u)+j(b0);s.d[n]=(u-b0)*neck(u);s.face.append(n)
        for n,k in expr.items():
            t=0
            for m,w in k.items():t=t+target(m)*w*.1
            s.d[n]=t;s.face.append(n)
        d=disp((M1@V0));
        for _ in range(2):d=.4*d+.6*(A1@d)
        s.D=d*relief
    def lv1(s,v):
        p=M1@v;return p+normals(p,f1)*s.D[:,None]
def compact(f):
    u,i=np.unique(f,return_inverse=True);return u,i.reshape(f.shape)
def weld_uv(f,ft):
    """split vertices along uv seams: returns vertex ids, uv ids, faces"""
    k=f.astype(np.int64).ravel()*10000000+ft.ravel();u,i=np.unique(k,return_inverse=True);return (u//10000000).astype(int),(u%10000000).astype(int),i.reshape(f.shape)
def clip(f,val,n):
    """cut a tri mesh where val<0. returns faces and a matrix old verts -> new verts"""
    rows=[];cache={};out=[];base=n
    def cut(a,b):
        k=(min(a,b),max(a,b))
        if k not in cache:t=val[k[0]]/(val[k[0]]-val[k[1]]);cache[k]=base+len(rows);rows.append((k[0],k[1],t))
        return cache[k]
    s=val[f]>=0;c=s.sum(1);out=[tuple(x) for x in f[c==3]]
    for q,m in zip(f[(c==1)|(c==2)],s[(c==1)|(c==2)]):
        if m.sum()==1:i=int(np.argmax(m));a,b,d=q[i],q[(i+1)%3],q[(i+2)%3];out.append((a,cut(a,b),cut(a,d)))
        else:i=int(np.argmin(m));a,b,d=q[i],q[(i+1)%3],q[(i+2)%3];x,y=cut(a,b),cut(a,d);out+=[(x,b,d),(x,d,y)]
    r=np.array([(i,p,1-t) for i,(p,q,t) in enumerate(rows)]+[(i,q,t) for i,(p,q,t) in enumerate(rows)]).reshape(-1,3);C=coo_matrix((r[:,2],(r[:,0].astype(int),r[:,1].astype(int))),shape=(len(rows),n))
    return np.array(out,int),vstack([identity(n),C]).tocsr()
tris=lambda f:np.concatenate([f[:,[0,1,2]],f[:,[0,2,3]]])
def tnormals(v,f):
    n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);o=np.zeros_like(v)
    for i in range(3):np.add.at(o,f[:,i],n)
    return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-12)
def boundary(f):
    e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);k=np.sort(e,1);u,i,c=np.unique(k,axis=0,return_inverse=True,return_counts=True);return e[c[i.ravel()]==1]
class Surf:
    """one drawable piece. pos(v_base)->positions so that shape keys come for free"""
    def __init__(s,name,pos,f,W,uv,uv2=None,col=None,nrm=None):s.name,s.pos,s.f,s.W,s.uv,s.uv2,s.col,s.nrm=name,pos,f,W,uv,uv2,col,nrm
def smooth_cloth(p,it):
    for _ in range(it):p=p+.6*(A1@p-p)
    return p
def folds(P,seed,s,stretch=(1,1,1)):
    from bake_noise import fbm
    return fbm(P*np.array(stretch),s,seed,3)-.5
def garment(sh,ext,off,cuts,smooth=26,clear=.005,wit=6,fold=None,thick=.004,soft=0,drape=None):
    """a garment that hangs around the body: ext(p)->bool faces used, off(p)->extra distance, cuts = signed fields kept where positive"""
    p0=M1@sh.v;fs=f1[ext(p0[f1].mean(1),W1[f1].mean(1))];t=tris(fs);n=len(p0);ofs=off(p0);C=identity(n).tocsr();val=[c(p0) for c in cuts]
    for i in range(len(cuts)):
        t,M=clip(t,C@val[i],C.shape[0]);C=(M@C).tocsr()
    u,t=compact(t);C=C[u];bd=boundary(t);fo=fold(p0) if fold else 0
    W=W1.copy()
    for _ in range(wit):W=.4*W+.6*(A1@W)
    def pos(v):
        b=M1@v;b=b+normals(b,f1)*sh.D[:,None]
        if soft:b=smooth_cloth(b,soft)
        s=smooth_cloth(M1@v,smooth);nn=normals(s,f1);gap=np.einsum('ij,ij->i',b-s,nn)+clear
        g=gap.copy()
        for _ in range(5):g=np.maximum(g,(A1@g));
        for _ in range(4):g=np.maximum(gap,.5*g+.5*(A1@g))
        o=np.maximum(g,0)+ofs+fo
        if drape is not None:s,o=drape(s,nn,o)
        
        q=C@(s+nn*o[:,None]);m=C@nn;e=np.unique(bd);r=q[e]-m[e]*thick;up=IN(q[e]);r2=q[e]-m[e]*(thick+.001)+up;return np.concatenate([q,r,r2])
    q0=C@p0;e=np.unique(bd);mean=q0.mean(0)
    # the inside of the hem goes back into the garment
    IN=lambda q:(np.where((q[:,1]>mean[1]),-1,1)[:,None]*np.array([0,1.,0]))*.018
    ix={k:i for i,k in enumerate(e)};N=len(q0);E=len(e);ex=[]
    for a,b in bd:i,j=ix[a],ix[b];ex+=[(b,a,N+i),(b,N+i,N+j),(N+j,N+i,N+E+i),(N+j,N+E+i,N+E+j)]
    F=np.concatenate([t,np.array(ex,int)]);Wc=C@W;Wc=np.concatenate([Wc,Wc[e],Wc[e]]);rp=np.concatenate([q0,q0[e],q0[e]]);return pos,F,Wc,rp
def cyl_uv(rp,c=(0,0)):
    a=np.arctan2(rp[:,0]-c[0],rp[:,2]-c[1]);return np.stack([a*.17,rp[:,1]],1)
def shorts(sh,hem=.69,waist=1.032):
    kn=J2(sh,'thigh_l');
    def ext(c,w):return (c[:,1]<waist+.03)&(c[:,1]>hem-.05)&(w[:,[BI[b] for b in('hips','spine','spine2','thigh_l','thigh_r','thigh2_l','thigh2_r','shin_l','shin_r')]].sum(1)>.6)
    def off(p):
        d=np.clip((.99-p[:,1])/(.99-hem),0,1);x=np.abs(p[:,0]);side=S3(.05,.19,x);return .002+d**1.15*(.010+.022*side)+.006*S3(.0,.12,-p[:,2])*d
    def fold(p):
        d=S3(1.0,.93,p[:,1]);return folds(p,5,11,(1.0,.35,1.0))*.034*d+folds(p,9,34,(1,.35,1))*.014*d+folds(p,2,60,(1,.25,1))*.003*S3(1.005,1.0,p[:,1])
    sl=lambda p:p[:,1]-hem-.018*S3(.13,.20,np.abs(p[:,0]))
    return garment(sh,ext,off,[lambda p:waist+.010*S3(.0,.1,-p[:,2])-p[:,1],sl],smooth=60,fold=fold)
def J2(sh,b):return sh.R[BI[b],:3,3]
def glove(sh,s):
    """an MMA glove shaped around the closed hand"""
    R=sh.R;L=fingers(s,.92,.75);M=fk(R,L);A=M@np.linalg.inv(R);v=M1@sh.v;hb=[BI[b] for b in BN if b.endswith('_'+s) and (b[:4] in('hand','thum','inde','midd','ring','pink') or b.startswith('farm2'))];sel=W1[:,hb].sum(1)>.5
    sel[~used1]=False;p=lbs(v,W1,A)[sel];n0=normals(lbs(v,W1,A),f1)[sel];w=W1[sel];h=M[BI['hand_'+s]];q=(p-h[:3,3])@h[:3,:3];nh=n0@h[:3,:3]
    g=lambda k:sum(w[:,BI[f'{f}{k}_{s}']] for f in('index','middle','ring','pinky'));prox=g(1);far=g(2)+g(3);thumb=w[:,BI['thumb1_'+s]]+w[:,BI['thumb2_'+s]]+w[:,BI['thumb3_'+s]]
    back=S3(-.15,.45,nh[:,2]);front=S3(-.1,.5,nh[:,1]);kn=S3(.045,.075,q[:,1])
    t=.0028+.0135*back*S3(.015,.055,q[:,1])*(1-thumb)+.0165*prox*np.maximum(back,front)*(1-.0*far)+.0015*S3(.0,-.02,q[:,1])
    t=np.where(far>.45,-.012,t);t=np.where(w[:,BI['thumb2_'+s]]+w[:,BI['thumb3_'+s]]>.45,-.012,t);t=np.where(q[:,1]<-.075,-.02,t)
    tr=cKDTree(p);lo=p.min(0)-.03;hi=p.max(0)+.03;hh=.0040;gr=np.stack(np.meshgrid(*[np.arange(a,b,hh) for a,b in zip(lo,hi)],indexing='ij'),-1);sp=gr.shape[:3];g_=gr.reshape(-1,3)
    dd_,i=tr.query(g_,k=10);k=np.exp(-(dd_/ (dd_[:,:1]+.004))**2*2);k/=k.sum(1,keepdims=True);sd=np.einsum('nk,nk->n',k,np.einsum('nkj,nkj->nk',g_[:,None]-p[i],n0[i]));T=np.einsum('nk,nk->n',k,t[i])
    F=T-np.where(sd>0,np.maximum(sd,dd_[:,0]*.8),sd);qg=((g_-h[:3,3])@h[:3,:3])[:,1];F=np.minimum(F,(qg+.052)*.8);G=F.reshape(sp).astype(np.float32);G=cv2_blur3(G);va,fa,_,_=marching_cubes(G,0,spacing=(hh,)*3,gradient_direction='ascent');va=va+lo
    # drop loose bits, smooth
    from scipy.sparse.csgraph import connected_components
    e=np.concatenate([fa[:,[0,1]],fa[:,[1,2]],fa[:,[2,0]]]);Aj=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(len(va),)*2).tocsr();Aj.data[:]=1;_,lb=connected_components(Aj);big=np.bincount(lb).argmax();fa=fa[lb[fa[:,0]]==big];u,fa=compact(fa);va=va[u];Aj=Aj[u][:,u];La=diags(1/np.maximum(np.asarray(Aj.sum(1)).ravel(),1))@Aj
    for _ in range(8):va=va+.55*(La@va-va);va=va-.57*(La@va-va)
    d,i=tr.query(va,k=24);k=np.exp(-(d/.010)**2);k/=k.sum(1,keepdims=True);Wg=np.einsum('nk,nkj->nj',k,w[i])
    for f in('thumb','index','middle','ring','pinky'):
        for kk in'23':Wg[:,BI[f'{f}1_{s}']]+=Wg[:,BI[f'{f}{kk}_{s}']];Wg[:,BI[f'{f}{kk}_{s}']]=0
    # the pad is one stiff piece over the knuckles
    fi=[BI[f'{f}1_{s}'] for f in('index','middle','ring','pinky')];tot=Wg[:,fi].sum(1);qv=(va-h[:3,3])@h[:3,:3];mix=np.array([.25]*4);Wg[:,fi]=.45*Wg[:,fi]+.55*tot[:,None]*mix
    for _ in range(4):Wg=.5*Wg+.5*(La@Wg)
    Wg/=Wg.sum(1,keepdims=True);rest_=invlbs(va,Wg,A)
    for _ in range(30):
        av=La@rest_;far_=np.linalg.norm(rest_-av,axis=1)>.0045;
        if not far_.any():break
        rest_[far_]=av[far_]
    for _ in range(3):rest_=.6*rest_+.4*(La@rest_)
    nr=tnormals(va,fa)
    if (np.einsum('ij,ij->i',nr,va-va.mean(0))>0).mean()<.5:fa=fa[:,::-1]
    full=np.zeros(M1.shape[0]);full[np.nonzero(sel)[0]]=(t>.002)*(q[:,1]>-.040);return rest_,fa,Wg,qv*[1 if s=='l' else -1,1,1],full
def cv2_blur3(G):
    from scipy.ndimage import gaussian_filter
    return gaussian_filter(G,.8)
used1=np.zeros(M1.shape[0],bool);used1[f1.ravel()]=True

# ------------------------------------------------------------------ head pieces
HM=None
def hair_at(uv):
    """scalp, beard, brow density at uv positions"""
    global HM
    if HM is None:HM=cv2.imread('tex/head_h.png')[...,::-1].astype(np.float32)/255
    x=np.clip((uv[:,0]-HU0)/HU*2048,0,2047).astype(int);y=np.clip((1-(uv[:,1]-HV0)/HV)*2048,0,2047).astype(int);return HM[y,x]
def huv(uv):return np.stack([(uv[:,0]-HU0)/HU,1-(uv[:,1]-HV0)/HV],1)
def buv(uv):return np.stack([uv[:,0],1-uv[:,1]],1)
def skin_surf(sh,name,fsel,uvf,tuck=None):
    f=tris(f1[fsel]);ft=tris(t1[fsel]);vi,ti,F=weld_uv(f,ft)
    def pos(v,both=False):
        p=M1@v;n=normals(p,f1);q=p+n*sh.D[:,None];m=normals(q,f1);q=q if tuck is None else q-n*tuck[:,None];return (q[vi],m[vi])
    s=Surf(name,pos,F,W1[vi],uvf(UV1[ti]));s.rp=(M1@sh.v)[vi];return s
def hair_surf(sh,layers=16):
    """thin shells over scalp, brows and beard. colour.r = layer, uv = head sheet"""
    m=HEADF[:len(BF)] if False else None
    hf=np.nonzero(cenb())[0];d=hair_at(B.vt[BT[hf]].reshape(-1,2)).reshape(-1,4,3).max((1,2));hf=hf[d>.02];f=tris(BF[hf]);ft=tris(BT[hf]);vi,ti,F=weld_uv(f,ft);n=len(vi);mk=hair_at(B.vt[ti])
    def pos(v):
        p=M1@v;nn=normals(p,f1);q=(p+nn*sh.D[:,None])[vi];m=nn[vi];return np.concatenate([q]*layers),np.concatenate([m]*layers)
    FF=np.concatenate([F+k*n for k in range(layers)]);s=Surf('hair',pos,FF,np.concatenate([W0[vi]]*layers),np.concatenate([huv(B.vt[ti])]*layers));s.rp=np.concatenate([sh.v[vi]]*layers);s.layer=np.repeat(np.arange(layers)/max(layers-1,1),n);return s
def cenb():
    c=B.vt[BT].mean(1);return (c[:,0]>.64)&(c[:,1]>.145)&(c[:,1]<.82)
def helper(sh,name,groups,sub=1,uvmode='own'):
    F=B.f[B.faces(*groups)];T=B.ft[B.faces(*groups)]
    fa,ta,M,Tm=subdiv(F,T,len(B.v),len(B.vt)) if sub else (F,T,identity(len(B.v)).tocsr(),identity(len(B.vt)).tocsr())
    vi,ti,G=weld_uv(tris(fa),tris(ta))
    def pos(v):p=M@v;return p[vi],normals(p,fa)[vi]
    s=Surf(name,pos,G,(M@W0)[vi],buv((Tm@B.vt)[ti]));s.rp=(M@sh.v)[vi];return s
def eyes(sh):
    s=helper(sh,'eyes',['helper-l-eye','helper-r-eye'],1);p=s.rp;uv=np.zeros((len(p),2))
    for g,sg in(('helper-l-eye',1),('helper-r-eye',-1)):
        c=sh.v[np.unique(B.f[B.faces(g)])];mid=(c.max(0)+c.min(0))/2;r=(c.max(0)-c.min(0)).max()/2;m=np.sign(p[:,0])==sg;d=(p[m]-mid)/r;uv[m]=np.stack([d[:,0],d[:,1]],1);s.back=None
        if sg==1:s.info=(mid,r)
    s.uv=uv;return s
def lashes(sh):
    o=[]
    for sd in'lr':
        for k in'12':o.append(helper(sh,'lashes',[f'helper-{sd}-eyelashes-{k}'],1))
    P=[];F=[];W=[];U=[];RP=[];n=0;fs=[]
    for s in o:
        uv=s.uv;a,b=uv.min(0),uv.max(0);uv=(uv-a)/(b-a);z=s.rp[:,2]
        if z[uv[:,1]>.8].mean()<z[uv[:,1]<.2].mean():uv[:,1]=1-uv[:,1]
        F.append(s.f+n);n+=len(uv);W.append(s.W);U.append(uv);RP.append(s.rp);fs.append(s.pos)
    pos=lambda v:tuple(np.concatenate(x) for x in zip(*[p(v) for p in fs]))
    s=Surf('lashes',pos,np.concatenate(F),np.concatenate(W),np.concatenate(U));s.rp=np.concatenate(RP);return s
def simple(name,pos,F,W,rp,uv,col=None):s=Surf(name,pos,F,W,uv,None,col);s.rp=rp;return s
def head_node(sh,hair=True,guard=True):
    s=[skin_surf(sh,'skin_head',HEADF,huv),eyes(sh),lashes(sh),helper(sh,'guard',['helper-upper-teeth'],1),helper(sh,'teeth',['helper-lower-teeth'],1)]
    if hair:s.append(hair_surf(sh,1))
    return s,sh.body+sh.face
def fighter(sh):
    body=[];cov=np.zeros(M1.shape[0]);gl=[]
    for s in'rl':
        g,F,W,q,full=glove(sh,s);cov=np.maximum(cov,full);gl.append((g,F,W,q))
    p=M1@sh.v;pos,F,W,rp=shorts(sh);hide=(p[:,1]<1.005)&(p[:,1]>.735)&(W1[:,[BI[b] for b in BN if b[:4] in('hand','farm','uarm')]].sum(1)<.2)
    vis=~((cov[f1]>.5).all(1)|hide[f1].all(1))&~HEADF
    tk=.012*S3(.682,.712,p[:,1])*S3(1.03,1.012,p[:,1])*(W1[:,[BI[b] for b in BN if b[:4] in('hand','farm','uarm')]].sum(1)<.2);body.append(skin_surf(sh,'skin_body',vis,buv,tk));body.append(simple('shorts',pos,F,W,rp,cyl_uv(rp)))
    n=len(gl[0][0]);G=np.concatenate([a[0] for a in gl]);q=np.concatenate([a[3] for a in gl]);
    def gp(v):return G
    body.append(simple('gloves',gp,np.concatenate([gl[0][1],gl[1][1]+n]),np.concatenate([a[2] for a in gl]),G,q[:,:2],np.clip((q[:,2:3]+.1)/.2,0,1)))
    return {'body_mesh':(body,sh.body),'head_mesh':head_node(sh)}

# ------------------------------------------------------------------ people in clothes
CM=dict(muscle=.62,weight=.60,height=.52,prop=.6,race=dict(caucasian=1),detail={'neck/neck-scale-horiz-incr':.3,'head/head-scale-horiz-incr':.1,'head/head-scale-vert-incr':.08})
CF=dict(g='female',muscle=.62,weight=.38,height=.50,prop=.75,race=dict(caucasian=1),detail={'head/head-scale-vert-incr':.05})
def limbt(sh,p,a,b):
    o,e=J2(sh,a),J2(sh,b);ax=e-o;L=np.linalg.norm(ax);ax/=L;q=p*[1 if a.endswith('_l') else 1,1,1]-o;return q@ax/L
def shirt(sh,sleeve=.60,hem=.93,loose=False):
    H=sh.R[BI['hips'],1,3]/.955;ny=sh.R[BI['neck'],1,3];sg=lambda p:np.where(p[:,0]>0,1,-1)
    arm=[BI[b] for b in BN if b[:4] in('hand','farm','thum','inde','midd','ring','pink')];T=lambda p:np.where(p[:,0]>0,limbt(sh,p,'uarm_l','farm_l'),limbt(sh,p,'uarm_r','farm_r'))
    armw=W1[:,[BI[b] for b in('uarm_l','uarm_r','uarm2_l','uarm2_r')]].sum(1)+W1[:,arm].sum(1)
    def ext(c,w):t=np.where(w[:,[BI[b] for b in BN if b[:4] in('uarm','farm')]].sum(1)>.5,T(c),0);return (c[:,1]>hem*H-.05)&(c[:,1]<ny+.03)&(t<sleeve+.18)&(w[:,arm].sum(1)<.5)
    def off(p):t=np.clip(T(p),0,1)*(armw>.5);tor=armw<.5;return .004+.014*t*S3(.1,.6,t)+tor*(.004+.016*S3(1.28*H,1.02*H,p[:,1]))
    def fold(p):a=S3(.1,.5,armw);low=S3(1.36*H,1.1*H,p[:,1]);return folds(p,21,9,(1,.6,1))*(.006+.013*low)*(1-.4*a)+folds(p,22,26,(.8,.8,.8))*.005
    def hang(q,nn,o):
        # cloth falls straight from the chest instead of following it in, and bridges across the front
        p=q+nn*o[:,None];tor=(armw<.35)&used1;fr=tor&(p[:,2]>.0)&(p[:,1]>1.0*H)&(p[:,1]<ny-.05);x=np.abs(p[:,0]);out=p[:,2].copy()
        for y0 in np.arange(1.0*H,ny-.04,.012):
            band=fr&(np.abs(p[:,1]-y0)<.016)
            if band.sum()<4:continue
            m=np.percentile(p[band&(x<.10),2],92) if (band&(x<.10)).any() else p[band,2].max();sel=fr&(np.abs(p[:,1]-y0)<=.006);k=S3(.135,.075,x[sel]);out[sel]=np.maximum(p[sel,2],p[sel,2]*(1-k)+(m-.004)*k)
        ch=fr&(p[:,1]>1.16*H);top=np.percentile(out[ch],97) if ch.any() else 0
        fall=fr&(p[:,1]<1.24*H);k=S3(.15,.06,x)*np.clip((p[:,1]-.98*H)/(.26*H),0,1)*.75;out=np.where(fall,np.maximum(out,out*(1-k)+(top-.006)*k),out);d=out-p[:,2]
        for _ in range(14):d=np.where(tor,.45*d+.55*(A1@d),0)
        z=p.copy();z[:,2]+=d;sm=z.copy()
        for _ in range(10):sm=sm+.6*(A1@sm-sm)
        z=np.where((tor&(z[:,2]>0))[:,None],sm+nn*.002,z);return z,o*0
    nl=lambda p:(ny-.012+.030*S3(.05,-.06,p[:,2])-.050*S3(.02,.10,p[:,2]))-p[:,1]+.6*np.clip(np.abs(p[:,0])-.075,0,.5)*0-0*p[:,0]
    neck=lambda p:np.maximum(nl(p),(np.abs(p[:,0])-.082)*.8)
    return garment(sh,ext,off,[neck,lambda p:p[:,1]-hem*H,lambda p:np.where(armw>.5,(sleeve-T(p))*.25,.05)],smooth=34 if not loose else 60,fold=fold,clear=.007 if not loose else .010,soft=0 if not loose else 16,drape=hang if loose else None)
def pants(sh,ankle=.075,waist=1.045):
    H=sh.R[BI['hips'],1,3]/.955;bad=[BI[b] for b in BN if b[:4] in('hand','farm','uarm','thum','inde','midd','ring','pink')]
    def ext(c,w):return (c[:,1]<waist*H+.03)&(c[:,1]>ankle-.03)&(w[:,bad].sum(1)<.3)&(w[:,[BI['toes_l'],BI['toes_r']]].sum(1)<.2)
    def off(p):d=S3(.95*H,.5*H,p[:,1]);return .003+.012*d+.012*S3(.45,.1,p[:,1])
    def fold(p):k=S3(.24,.10,p[:,1]);kn=np.exp(-((p[:,1]-.52*H)/.09)**2);return folds(p,31,12,(1,.4,1))*.022*S3(1.0*H,.85*H,p[:,1])+folds(p,32,34,(.5,1.7,.5))*(.004+.020*k+.010*kn)
    return garment(sh,ext,off,[lambda p:waist*H-p[:,1],lambda p:p[:,1]-ankle],smooth=30,fold=fold,clear=.007)
def shoes(sh):
    O=[];n=0
    for s in'rl':
        v=M1@sh.v;hb=[BI[f'foot_{s}'],BI[f'toes_{s}'],BI[f'shin2_{s}']];sel=(W1[:,hb].sum(1)>.6)&used1&(v[:,1]<.17);p=v[sel];nn=normals(v,f1)[sel];w=W1[sel];tr=cKDTree(p);lo=p.min(0)-.03;hi=p.max(0)+.03;hh=.0058
        gr=np.stack(np.meshgrid(*[np.arange(a,b,hh) for a,b in zip(lo,hi)],indexing='ij'),-1);sp=gr.shape[:3];g=gr.reshape(-1,3);d,i=tr.query(g,k=24);k=np.exp(-(d/(d[:,:1]+.012))**2*1.5);k/=k.sum(1,keepdims=True)
        sd=np.einsum('nk,nk->n',k,np.einsum('nkj,nkj->nk',g[:,None]-p[i],nn[i]));sd=np.where(sd>0,np.maximum(sd,d[:,0]*.7),sd);up=.0105-sd;toebox=0
        low=p[p[:,1]<.045];d2,_=cKDTree(low[:,[0,2]]).query(g[:,[0,2]]);fw=np.minimum(np.minimum(.0125-d2,g[:,1]+.017),.012-g[:,1]);F=np.maximum(up,fw);F=np.minimum(F,.128-g[:,1]);F=np.minimum(F,g[:,1]+.018)
        G=cv2_blur3(F.reshape(sp).astype(np.float32));va,fa,_,_=marching_cubes(G,0,spacing=(hh,)*3,gradient_direction='ascent');va+=lo
        e=np.concatenate([fa[:,[0,1]],fa[:,[1,2]],fa[:,[2,0]]]);Aj=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(len(va),)*2).tocsr();Aj.data[:]=1
        from scipy.sparse.csgraph import connected_components
        _,lb=connected_components(Aj);b=np.bincount(lb).argmax();fa=fa[lb[fa[:,0]]==b];u,fa=compact(fa);va=va[u];La=diags(1/np.maximum(np.asarray(Aj[u][:,u].sum(1)).ravel(),1))@Aj[u][:,u]
        for _ in range(6):va=va+.55*(La@va-va);va=va-.57*(La@va-va)
        d,i=tr.query(va,k=16);k=np.exp(-(d/.012)**2);k/=k.sum(1,keepdims=True)+1e-9;W=np.einsum('nk,nkj->nj',k,w[i]);W/=W.sum(1,keepdims=True)
        if (np.einsum('ij,ij->i',tnormals(va,fa),va-va.mean(0))>0).mean()<.5:fa=fa[:,::-1]
        O.append((va,fa+n,W));n+=len(va)
    G=np.concatenate([o[0] for o in O]);F=np.concatenate([o[1] for o in O]);W=np.concatenate([o[2] for o in O]);return simple('shoes',lambda v:G,F,W,G,np.stack([G[:,0],G[:,2]],1),S3(.013,.009,G[:,1])[:,None])
def bun(sh):
    h=sh.R[BI['head'],:3,3];sc=sh.v[np.unique(BF[cenb()])];bk=sc[np.argmin(sc[:,2]+np.abs(sc[:,0])*2+np.abs(sc[:,1]-(sc[:,1].max()-.030))*.9)];c=bk+[0,.020,-.012];a=np.linspace(0,np.pi,17);b=np.linspace(0,2*np.pi,29);A,B_=np.meshgrid(a,b,indexing='ij')
    d=np.stack([np.sin(A)*np.cos(B_),np.cos(A),np.sin(A)*np.sin(B_)],-1).reshape(-1,3);r=np.array([.038,.036,.036])*(1+.07*np.sin(A*5+B_*2)).reshape(-1,1);v=c+d*r;i=np.arange(16*28).reshape(16,28);I=lambda y,x:y*29+x
    f=np.array([q for y in range(16) for x in range(28) for q in((I(y,x),I(y,x+1),I(y+1,x+1)),(I(y,x),I(y+1,x+1),I(y+1,x)))]);W=np.zeros((len(v),NB));W[:,BI['head']]=1
    if (np.einsum('ij,ij->i',tnormals(v,f),d)>0).mean()<.5:f=f[:,::-1]
    uv=np.stack([.10+.10*A.ravel()/np.pi,.45+.18*B_.ravel()/6.28],1);return simple('bun',lambda q:(v,d),f,W,v,uv)
CR=dict(muscle=.74,weight=.66,height=.55,prop=.7,race=dict(caucasian=1),detail=dict(CM['detail']))
def latex(sh):
    """thin black gloves"""
    p=M1@sh.v;T=np.where(p[:,0]>0,limbt(sh,p,'farm_l','hand_l'),limbt(sh,p,'farm_r','hand_r'));h=W1[:,[BI[b] for b in BN if b[:4] in('hand','thum','inde','midd','ring','pink')]].sum(1);f=W1[:,[BI[b] for b in BN if b[:4]=='farm']].sum(1)
    return skin_surf(sh,'latex',((h>.3)|((f>.5)&(T>.90)))[f1].all(1),buv,tuck=np.full(len(p),-.0016))
def crew(base,female=False,ref=False):
    e=dict(EXPR);bod={'heavy':dict(base,weight=.95),'lean':dict(base,weight=.28)};sh=Shapes(base,bod,faces_for(base),e,k_unsharp=0,relief=.25)
    p=M1@sh.v;H=sh.R[BI['hips'],1,3]/.955;body=[];spos,F,W,rp=shirt(sh,loose=True,**(dict(sleeve=.66,hem=.95) if ref else {}));sh_=simple('shirt',spos,F,W,rp,cyl_uv(rp));qpos,F2,W2,rp2=pants(sh);pn=simple('pants',qpos,F2,W2,rp2,cyl_uv(rp2))
    T=np.where(p[:,0]>0,limbt(sh,p,'uarm_l','farm_l'),limbt(sh,p,'uarm_r','farm_r'));armw=W1[:,[BI[b] for b in BN if b[:4] in('hand','farm','uarm','thum','inde','midd','ring','pink')]].sum(1)
    hid=np.where(armw>.5,T<.44,(p[:,1]<sh.R[BI['neck'],1,3]-.075));vis=~hid[f1].all(1)&~HEADF
    body=[skin_surf(sh,'skin_body',vis,buv),sh_,pn,shoes(sh)]+([latex(sh)] if ref else []);hd,keys=head_node(sh)
    if female:hd.append(bun(sh))
    return sh,{'body_mesh':(body,sh.body),'head_mesh':(hd,keys)}
