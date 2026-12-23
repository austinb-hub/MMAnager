"""Hands and gloves of the fighter. Run after muscle.py; it can be run again and again.
The hands come from crew_m.glb, which has whole ones on the same bones, and are made thicker. The glove is built round the closed
fist: a shell that follows the hand, a pad on its back, a pad on every finger that rolls over the knuckle, loops for the fingers
and the thumb, and a wrapped cuff with a strap. Then hand and glove are opened back into the resting pose.
In the glove UV is the place on the fist in metres (across, along), UV2 the height off the back of the hand and how deep a point lies between the pads.
On bare hands, here and in arms.py, the third UV is how far a point lies from the nearest finger joint in metres and which side of the finger it is on (1 back, -1 palm), the fourth the nails and where the hand begins (1), and COLOR_0 g the creases."""
import json,struct,sys,numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro
from scipy.sparse import coo_matrix,diags
from scipy.sparse.csgraph import connected_components
from skimage.measure import marching_cubes
import muscle as M
from headtex import CHAR,nz
GRID=.0018
S3=M.S3;G=M.G;BN=M.BN;FINGERS=('index','middle','ring','pinky')
def crew():
    """the skin of a coach, with the weights of every point"""
    raw=open(CHAR+'crew_m.glb','rb').read();n=struct.unpack('<I',raw[12:16])[0];g=json.loads(raw[20:20+n]);b=raw[28+n:]
    def get(i):
        a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.frombuffer(b,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    p=next(p for m in g['meshes'] for p in m['primitives'] if g['materials'][p['material']]['name']=='skin_body');a=p['attributes'];s=g['skins'][0];assert [g['nodes'][i]['name'] for i in s['joints']]==BN
    q=get(a['POSITION']).astype(float);w=get(a['WEIGHTS_0']).astype(float);W=np.zeros((len(q),len(BN)));np.add.at(W,(np.arange(len(q))[:,None],get(a['JOINTS_0']).astype(int)),w/w.sum(1,keepdims=True))
    q=get(g['extras']['skin']['skin_bodyP']).astype(float) if 'extras' in g else q      # before arms.py
    return q,W,get(a['TEXCOORD_0']).astype(float),get(p['indices']).reshape(-1,3).astype(int),get(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
REST=np.linalg.inv(M.IB);PAR={c:i for i,x in enumerate(G['nodes']) for c in x.get('children',[])};NODE={x['name']:i for i,x in enumerate(G['nodes'])}
SWAP=np.array([BN.index({'_l':b[:-1]+'r','_r':b[:-1]+'l'}.get(b[-2:],b)) for b in BN]);FLIP=np.array([-1.,1,1])       # the other side
def fist():
    """every bone with the left hand closed, the way the clips close it, in the frame of the hand"""
    an=next(a for a in G['animations'] if a['name']=='idle');R=REST.copy()
    for b in [f+k+'_l' for f in('thumb',)+FINGERS for k in '123']:
        i=NODE[b];q=next(M.view(an['samplers'][c['sampler']]['output'])[0] for c in an['channels'] if c['target']==dict(node=i,path='rotation'));L=np.eye(4);L[:3,:3]=Ro.from_quat(q).as_matrix();L[:3,3]=G['nodes'][i]['translation'];R[BN.index(b)]=R[BN.index(G['nodes'][PAR[i]]['name'])]@L
    return np.linalg.inv(REST[BN.index('hand_l')])@R
def lock_thumbs():
    """in every clip, a closed fist gets its thumb across the fingers instead of beside them. Once"""
    from scipy.optimize import least_squares
    if 'thumb' in M.KEPT:return
    P=fist();T=['thumb1_l','thumb2_l','thumb3_l'];I=[BN.index(b) for b in T];L=[P[I[0]]]+[np.linalg.inv(P[i])@P[j] for i,j in zip(I,I[1:])]
    def go(x):
        a=L[0].copy();a[:3,:3]=a[:3,:3]@Ro.from_rotvec(x[:3]).as_matrix();b=a@L[1];b[:3,:3]=b[:3,:3]@Ro.from_rotvec([x[3],0,x[4]]).as_matrix();c=b@L[2];c[:3,:3]=c[:3,:3]@Ro.from_rotvec([x[5],0,x[6]]).as_matrix();return a,b,c
    k=P[BN.index('index2_l')][:3,3];m=P[BN.index('index3_l')][:3,3];mid=(k+m)/2;joint=mid+[.010,-.024,-.0165];tip=np.array([.0135-.0215,mid[1]-.0125,mid[2]-.0175])+[.012,0,0]
    def off(x):a,b,c=go(x);e=c[:3,3]+c[:3,1]*.030;return np.r_[(c[:3,3]-joint)*60,(e-tip)*60,np.array(x)*[.04,.04,.04,.04,.30,.04,.30],max(0,x[5]+.2)*.5]
    x=least_squares(off,np.zeros(7)).x;new=go(x);print('thumb joint off by %.0f mm, tip by %.0f mm'%(np.linalg.norm(new[2][:3,3]-joint)*1000,np.linalg.norm(new[2][:3,3]+new[2][:3,1]*.030-tip)*1000))
    by=dict(zip(('thumb1','thumb2','thumb3'),([x[0],x[1],x[2]],[x[3],0,x[4]],[x[5],0,x[6]])))
    for an in G['animations']:
        ch={(G['nodes'][c['target']['node']]['name'],c['target']['path']):an['samplers'][c['sampler']] for c in an['channels']};todo=[]
        for s_ in 'lr':
            q0=Ro.from_quat(G['nodes'][NODE['index2_'+s_]].get('rotation',[0,0,0,1]));i2=ch.get(('index2_'+s_,'rotation'))
            if i2 is None:continue
            ti=M.view(i2['input']).ravel().copy();cu=(q0.inv()*Ro.from_quat(M.view(i2['output']).copy())).magnitude()/np.radians(77)
            for b,v in by.items():
                c=ch.get((f'{b}_{s_}','rotation'));t=M.view(c['input']).ravel().copy();q=Ro.from_quat(M.view(c['output']).copy());w=S3(.62,.98,np.interp(t,ti,cu));v=np.array(v)*([1,1,1] if s_=='l' else [1,-1,-1]);todo.append((c,(q*Ro.from_rotvec(w[:,None]*v)).as_quat()))
        for c,q in todo:c['output']=M.raw_(q.astype(np.float32),5126,'VEC4')
    M.KEPT['thumb']=1
def bend(p,W,A):return np.einsum('nb,bij,nj->ni',W,A,np.c_[p,np.ones(len(p))])[:,:3]
def unbend(p,W,A):T=np.linalg.inv(np.einsum('nb,bij->nij',W,A));return np.einsum('nij,nj->ni',T,np.c_[p,np.ones(len(p))])[:,:3]
def hand():
    """the left hand: resting points, weights, uv, triangles"""
    q,W,uv,f,ib=crew();keys=('hand','thum','inde','midd','ring','pink');on=[i for i,b in enumerate(BN) if b.endswith('_l') and (b[:4] in keys or b.startswith('farm'))];m=W[:,on].sum(1)>.99;q=bend(q,W,REST@ib);h=REST[BN.index('hand_l')];y=((q-h[:3,3])@h[:3,:3])[:,1];m&=y>-.050
    f=f[m[f].all(1)];u,f=np.unique(f,return_inverse=True);q,W,uv,f=q[u],W[u],uv[u],f.reshape(-1,3)
    return q+thicker(q,W),W,uv,f
def thicker(q,W):
    """a fighter's hand: thicker round every bone, most at the knuckles"""
    d=np.zeros_like(q)
    for b,k in [(f_+n+'_l',s) for f_ in FINGERS for n,s in(('1',.17),('2',.15),('3',.12))]+[('thumb1_l',.10),('thumb2_l',.16),('thumb3_l',.12),('hand_l',.05)]:
        i=BN.index(b);R=REST[i];l=(q-R[:3,3])@R[:3,:3];l[:,1]=0;d+=(W[:,i]*k)[:,None]*(l@R[:3,:3].T)
    return d
def fingers(q,W):
    """for the skin: distance to the nearest joint, side of the finger, nail"""
    d=np.full(len(q),.05);side=np.zeros(len(q));nail=np.zeros(len(q));near=np.full(len(q),9.)
    for b in FINGERS+('thumb',):
        w=W[:,[BN.index(b+i+'_l') for i in '123']].sum(1);on=w>.5
        for i in '23':
            R=REST[BN.index(b+i+'_l')];l=(q-R[:3,3])@R[:3,:3];r=np.abs(l[:,1]);m=on&(r<near);near[m]=r[m];d[m]=(.05+(r-.05)*S3(.5,.85,w))[m];side[m]=(l[:,2]/(np.hypot(l[:,0],l[:,2])+1e-6))[m]
        k=1.25 if b=='thumb' else .85 if b=='pinky' else 1.;y=l[:,1];tip=l[on&(y>0)][:,1].max();e=np.hypot(l[:,0]/(.0062*k),(y-(tip-.0085*k))/(.0075*k));nail=np.maximum(nail,on*S3(1.12,.88,e)*S3(.25,.55,l[:,2]/(np.hypot(l[:,0],l[:,2])+1e-6))*(y>0))
    return np.c_[d,side],nail
def smin(a,b,k):h=np.clip(.5+.5*(b-a)/k,0,1);return b*(1-h)+a*h-k*h*(1-h)
def smax(a,b,k):return -smin(-a,-b,k)
def rbox(p,half,r):q=np.abs(p)-(np.asarray(half)-r);return np.linalg.norm(np.maximum(q,0),axis=1)+np.minimum(q.max(1),0)-r
class Glove:
    """the solid of the glove, in the frame of the closed left hand: x to the thumb, y to the knuckles, z out of the back"""
    def __init__(s,p,W,f,P):
        n=M.normals(p,f);n*=np.sign((n*(p-p.mean(0))).sum(1).mean());s.P=P;w=lambda *b:W[:,[BN.index(x+'_l') for x in b]].sum(1);s.tree=cKDTree(p);s.p=p
        # the leather only knows the part of the hand it covers, so curled fingertips do not tear the palm
        covered=(w(*[k+i for k in FINGERS for i in '23'],'thumb3')<.45)[f].all(1);t=f[covered];a=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1);r=np.random.default_rng(1);k=r.choice(len(t),90000,p=a/a.sum());b=r.dirichlet([1,1,1],len(k))[:,:,None];s.q=(p[t[k]]*b).sum(1);s.n=nz((n[t[k]]*b).sum(1));s.cover=cKDTree(s.q);W1=(W[t[k]]*b).sum(1)
        s.own=np.full(len(k),-1);s.end=[]
        for m,k_ in enumerate(FINGERS+('thumb',)):
            a,b=('2','3') if k_=='thumb' else ('1','2');A=P[BN.index(k_+a+'_l')];L=np.linalg.norm(P[BN.index(k_+b+'_l')][:3,3]-A[:3,3]);s.end.append((A,L*(.42 if k_=='thumb' else .66),L));s.own[W1[:,[BN.index(k_+i+'_l') for i in((a,b) if k_=='thumb' else (a,b))]].sum(1)>.5]=m
        s.t=.0028+.0030*S3(-.1,.5,s.n[:,2])*(s.own<0)
    def strap(s,q):
        """the wrap round the wrist, and the strap over it"""
        x,z=q[:,0]-.002,q[:,2]+.001;r=np.hypot(x/.0370,z/.0312);a=np.degrees(np.arctan2(z,x));sleeve=smax((r-1)*.034,np.abs(q[:,1]+.034)-.044,.005)
        on=np.abs(q[:,1]+.040)-.0165;lift=.0020+.0016*S3(-14,-8,a)*S3(152,146,a);band=smax((r-1)*.034-lift,on,.0016);return sleeve,band
    def __call__(s,q):
        d,i=s.cover.query(q,k=24,workers=-1);k=np.exp(-(d/(d[:,:1]+.0030))**2*1.5);k/=k.sum(1,keepdims=True);sd=np.einsum('nk,nk->n',k,np.einsum('nkj,nkj->nk',q[:,None]-s.q[i],s.n[i]));sd=np.where(sd>0,np.maximum(sd,d[:,0]*.9),sd);o=sd-(k*s.t[i]).sum(1)
        for m,(A,e,L) in enumerate(s.end):          # the loops end half way down the first joint, the one of the thumb on its second
            mine=(k*(s.own[i]==m)).sum(1);y=(q-A[:3,3])@A[:3,1];o=np.where(mine>.5,smax(o,y-e,.0015),o)
        o=smax(o,-q[:,1]-.030,.004);sleeve,band=s.strap(q)
        # the pad on the back: as thick everywhere, with a round edge, wider at the knuckles
        x,y=q[:,0]-.001,q[:,1];wide=np.interp(y,[.0,.03,.08,.12],[.029,.034,.043,.045]);edge=smax(np.abs(x)-wide,np.abs(y-.062)-.050,.014);pad=smax(smax(sd-.0125,edge,.005),-q[:,2]-.004,.006);o=smin(o,pad,.002);pads=np.full(len(q),.05)
        for m,b in enumerate(FINGERS):
            A,e,L=s.end[m];l=(q-A[:3,3])@A[:3,:3];w=.0112 if m<3 else .0098;pads=np.minimum(pads,rbox(l-[0,L*.33,.0098 if m<3 else .0088],(w,L*.47+.007,.0085),.0072))
        o=smin(smin(o,pads,.0100),sleeve,.010);return np.minimum(o,band)
def build(p,W,f,P):
    g=Glove(p,W,f,P);lo,hi=np.array([-.075,-.090,-.085]),np.array([.080,.150,.060]);ax=[np.arange(a,b,GRID) for a,b in zip(lo,hi)];q=np.stack(np.meshgrid(*ax,indexing='ij'),-1);sh=q.shape[:3];q=q.reshape(-1,3);d=np.full(len(q),.05);near=g.tree.query(q,distance_upper_bound=.03,workers=-1)[0]<.03;near|=(q[:,1]<.02)&(np.hypot(q[:,0],q[:,2])<.055);d[near]=g(q[near])
    v,t,_,_=marching_cubes(d.reshape(sh).astype(np.float32),0,spacing=(GRID,)*3);v=v+lo;e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]);_,c=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(v),)*2));big=np.bincount(c).argmax();t=t[c[t[:,0]]==big];u,t=np.unique(t,return_inverse=True);v,t=v[u],t.reshape(-1,3);_,A=M.lap(t,len(v))
    for _ in range(5):v=v+.5*(A@v-v);v=v-.52*(A@v-v)
    n=M.normals(v,t)
    if (n*(v-g.p[g.tree.query(v)[1]])).sum(1).mean()<0:t=t[:,::-1];n=-n
    # weights of the skin underneath; what sits on a finger goes with its first bone
    d_,i=g.tree.query(v,k=20);k=np.exp(-(d_/(d_[:,:1]+.006))**2);k/=k.sum(1,keepdims=True);w=np.einsum('nk,nkb->nb',k,W[i])
    for b in FINGERS:
        for j in '23':w[:,BN.index(b+'1_l')]+=w[:,BN.index(b+j+'_l')];w[:,BN.index(b+j+'_l')]=0
    w[:,BN.index('thumb2_l')]+=w[:,BN.index('thumb3_l')];w[:,BN.index('thumb3_l')]=0
    for _ in range(6):w=.5*w+.5*(A@w)
    low=v.copy()
    for _ in range(30):low=.4*low+.6*(A@low)
    dent=np.clip(-((v-low)*n).sum(1)/.0022,0,1)
    for _ in range(2):dent=.5*dent+.5*(A@dent)
    return g,v,n,t,w/w.sum(1,keepdims=True),dent
def flat(n,uv,v,t):
    """tangents"""
    e1,e2=v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]];d1,d2=uv[t[:,1]]-uv[t[:,0]],uv[t[:,2]]-uv[t[:,0]];r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1];r=np.where(np.abs(r)<1e-12,1e-12,r)[:,None];T=nz((e1*d2[:,1:]-e2*d1[:,1:])/r);o=np.zeros_like(v)
    for i in range(3):np.add.at(o,t[:,i],T)
    o=o-n*(o*n).sum(1,keepdims=True);bad=np.linalg.norm(o,axis=1)<1e-6;o[bad]=np.cross(n[bad],[.3,.9,.2]);return np.c_[nz(o),np.ones(len(v))]
def primitive(name,v,n,uv,uv2,col,W,t,**more):
    if name not in M.PRIM:
        G['materials'].append(dict(name=name,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=[.6,.6,.6,1],metallicFactor=0,roughnessFactor=.6)));p=dict(attributes={},targets=[{} for _ in M.NAMES['skin_body']],material=len(G['materials'])-1);next(m for m in G['meshes'] if M.PRIM['skin_body'] in m['primitives'])['primitives'].append(p);M.PRIM[name]=p
    p=M.PRIM[name];a=p['attributes']={};p['targets']=[{} for _ in M.NAMES['skin_body']];a['POSITION'],a['NORMAL'],a['TANGENT']=M.store(v),M.store(n),M.store(flat(n,uv,v,t));a['TEXCOORD_0'],a['TEXCOORD_1'],a['COLOR_0']=M.store(uv),M.store(uv2),M.store(col);a.update({k:M.store(x) for k,x in more.items()});M.hang(a,W);p['indices']=M.raw_(t.astype(np.uint32).reshape(-1,1),5125,'SCALAR')
    z=M.raw_(np.zeros((1,1),np.uint32),5125,'SCALAR');z3=M.raw_(np.zeros((1,3),np.float32),5126,'VEC3')
    for x in p['targets']:
        for k in('POSITION','NORMAL'):G['accessors'].append(dict(componentType=5126,count=len(v),type='VEC3',min=[0.]*3,max=[0.]*3,sparse=dict(count=1,indices=dict(bufferView=G['accessors'][z]['bufferView'],componentType=5125),values=dict(bufferView=G['accessors'][z3]['bufferView']))));x[k]=len(G['accessors'])-1
if __name__=='__main__':
    lock_thumbs();P=fist();q,W,uv,f=hand();A=P@M.IB;closed=bend(q,W,A);g,v,n,t,GW,dent=build(closed,W,f,P);print('glove',len(v),'points')
    # no skin where the glove hides it, but fingers that open must be whole
    deep=g(closed);moves=W[:,[BN.index(b+i+'_l') for b in FINGERS for i in '23']+[BN.index('thumb3_l')]].sum(1)>.05;keep=~((deep<-.0022)&~moves)[f].all(1);u,f2=np.unique(f[keep],return_inverse=True);f2=f2.reshape(-1,3);hn=M.normals(q,f);hn*=np.sign((hn*(q-q.mean(0))).sum(1).mean());open_=unbend(v,GW,A);
    turn=np.einsum('nb,bij->nij',GW,A)[:,:3,:3];gn=nz(np.einsum('nji,nj->ni',turn,n))
    ends,nail=fingers(q,W);_,Ah=M.lap(f,len(q));low=closed.copy()
    for _ in range(12):low=.4*low+.6*(Ah@low)
    cn=M.normals(closed,f);cn*=np.sign((cn*hn).sum(1).mean()) or 1;crease=np.clip(-((closed-low)*cn).sum(1)/.0012,0,1)
    # which way round the triangles go: as in the skin of the body
    b=M.PRIM['skin_body'];bv,bn,bt=M.dense(b['attributes']['POSITION']),M.dense(b['attributes']['NORMAL']),M.view(b['indices']).reshape(-1,3).astype(int);way=np.sign((np.cross(bv[bt[:,1]]-bv[bt[:,0]],bv[bt[:,2]]-bv[bt[:,0]])*bn[bt[:,0]]).sum(1).mean())
    def both(v,n,uv,w,t,extra):
        s=np.sign((np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])*n[t[:,0]]).sum(1).mean());t=t if s==way else t[:,::-1];return np.r_[v,v*FLIP],np.r_[n,n*FLIP],np.r_[uv[0],uv[1]],np.r_[w,w[:,SWAP]],np.r_[t,t[:,::-1]+len(v)],np.r_[extra,extra]
    V,N,U,WW,T,X=both(q[u],hn[u],(uv[u],uv[u]),W[u],f2,np.c_[ends,crease,nail][u]);o=np.ones(len(V));C=np.c_[np.clip((V[:,2]+.3)/.9,0,1),X[:,2],0*o,o];primitive('skin_hands',V,N,U,V[:,:2],C,WW,T,TEXCOORD_2=X[:,:2],TEXCOORD_3=np.c_[X[:,3],o])
    V,N,U,WW,T,X=both(open_,gn,(v[:,:2],v[:,:2]),GW,t,np.c_[v[:,2],dent]);C=np.c_[np.clip((V[:,2]+.3)/.9,0,1),np.zeros((len(V),2)),np.ones(len(V))];primitive('gloves',V,N,U,X,C,WW,T)
    # the arm ends inside the cuff
    a=b['attributes'];w=np.zeros((len(bv),len(BN)));np.add.at(w,(np.arange(len(bv))[:,None],M.view(a['JOINTS_0']).astype(int)),M.view(a['WEIGHTS_0'])/255.);out=np.zeros(len(bv),bool)
    for s in 'lr':h=REST[BN.index('hand_'+s)];l=(bv-h[:3,3])@h[:3,:3];out|=(l[:,1]>-.026)&(np.linalg.norm(l,axis=1)<.25)&(w[:,[i for i,x in enumerate(BN) if x.endswith('_'+s) and x[:4] in('hand','thum','inde','midd','ring','pink','farm')]].sum(1)>.5)
    b['indices']=M.raw_(bt[~out[bt].any(1)].astype(np.uint32).reshape(-1,1),5125,'SCALAR');M.save();np.savez(sys.argv[1]+'/glove.npz',v=np.r_[closed[u],v],f=np.r_[f2,t+len(u)],c=np.r_[np.zeros(len(f2),int),np.where(np.abs(v[t].mean(1)[:,1]+.040)<.0165,2,1)]) if len(sys.argv)>1 else None
