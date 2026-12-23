"""Wraps the fighter's skin onto a sculpted athletic body, so shoulders, arms, belly and back are one piece of anatomy.
athlete.npz is "Body Male - Realistic" by Dan Ulrich from Blender Studio's Human Base Meshes (CC0), y up, one level of detail.
Our skin is bent into the sculpt's pose with our own bones and weights, drawn onto its surface, and bent back. So with his arms
down he has exactly the sculpted shape. Bones, weights, clips, hands, feet, head and everything under the shorts stay as they were.
COLOR_0 g is how deep a point lies in a crease, b how far it is on top of a muscle.
Run after export.py and before gloves.py. The untouched skin is kept in the model as extras, so it can be run again and again."""
import json,os,struct,sys,numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro
from scipy.sparse import coo_matrix,diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu
from headtex import CHAR,nz
import legs
FILE=CHAR+os.environ.get('MODEL','fighter')+'.glb'      # arms.py opens the coaches and the referee
RELIEF=.50,.20   # how much further than sculpted the muscles stand out: everywhere, and on the belly and flanks
ABS=.0062        # metres the belly muscles stand up between the folds across them. The sculpt has hardly any
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
raw=open(FILE,'rb').read();n_=struct.unpack('<I',raw[12:16])[0];G=json.loads(raw[20:20+n_]);BIN=bytearray(raw[28+n_:])
def view(i):
    a=G['accessors'][i];v=G['bufferViews'][a['bufferView']];t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    return np.frombuffer(BIN,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
def dense(i):
    """an accessor, also one that only stores the rows that are not zero"""
    a=G['accessors'][i];o=view(i).astype(float).copy() if 'bufferView' in a else np.zeros((a['count'],3))
    if 'sparse' in a:
        p=a['sparse'];at=lambda q,t,n:np.frombuffer(BIN,t,n,G['bufferViews'][q['bufferView']].get('byteOffset',0)+q.get('byteOffset',0));o[at(p['indices'],np.uint32,p['count'])]=at(p['values'],np.float32,p['count']*3).reshape(-1,3)
    return o
def store(a,i=None):
    """writes over accessor i if it is a plain one, or adds a new one"""
    a=a.astype(np.float32);c=G['accessors'][i] if i is not None else {};ends=[float(x) for x in a.min(0)],[float(x) for x in a.max(0)]
    if i is None or 'sparse' in c or c['componentType']!=5126:
        while len(BIN)%4:BIN.append(0)
        G['bufferViews'].append(dict(buffer=0,byteOffset=len(BIN),byteLength=a.nbytes));BIN.extend(a.tobytes());G['accessors'].append(dict(bufferView=len(G['bufferViews'])-1,componentType=5126,count=len(a),type='VEC%d'%a.shape[1],min=ends[0],max=ends[1]));return len(G['accessors'])-1
    o=G['bufferViews'][c['bufferView']].get('byteOffset',0)+c.get('byteOffset',0);BIN[o:o+a.nbytes]=a.tobytes()
    if 'min' in c:c['min'],c['max']=ends
    return i
KEPT=G.setdefault('extras',{}).setdefault('skin',{})
def raw_(x,ct,ty,**o):
    while len(BIN)%4:BIN.append(0)
    G['bufferViews'].append(dict(buffer=0,byteOffset=len(BIN),byteLength=x.nbytes));BIN.extend(x.tobytes());G['accessors'].append(dict(bufferView=len(G['bufferViews'])-1,componentType=ct,count=len(x),type=ty,**o));return len(G['accessors'])-1
def hang(a,full):
    """the four strongest bones of every point"""
    j=np.argsort(-full,1)[:,:4];w=np.take_along_axis(full,j,1);w=np.round(w/w.sum(1,keepdims=True)*255);w[:,0]+=255-w.sum(1);j[w==0]=0;a['JOINTS_0'],a['WEIGHTS_0']=raw_(j.astype(np.uint8),5121,'VEC4'),raw_(w.astype(np.uint8),5121,'VEC4',normalized=True)
def finer(p,where,longer=0.):
    """splits every edge whose middle is in that place, and everything that hangs on the points with it"""
    a=p['attributes'];q=dense(a['POSITION']);t=view(p['indices']).reshape(-1,3).astype(int);e=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1);u,k=np.unique(e,axis=0,return_inverse=True);k=k.ravel().reshape(3,-1).T
    cut=where(q[u].mean(1))&(np.linalg.norm(q[u[:,0]]-q[u[:,1]],axis=1)>longer);new=np.full(len(u),-1);new[cut]=len(q)+np.arange(cut.sum());h=u[cut];mid=lambda x:np.concatenate([x,(x[h[:,0]]+x[h[:,1]])/2]);m=new[k];out=[t[(m<0).all(1)]]
    for i in range(3):
        o=[i,(i+1)%3,(i+2)%3];v=t[:,o];w=m[:,o]
        s=(w[:,0]>=0)&(w[:,1]<0)&(w[:,2]<0);out+=[np.c_[v[s,0],w[s,0],v[s,2]],np.c_[w[s,0],v[s,1],v[s,2]]]
        s=(w[:,0]>=0)&(w[:,1]>=0)&(w[:,2]<0);out+=[np.c_[w[s,0],v[s,1],w[s,1]],np.c_[v[s,0],w[s,0],w[s,1]],np.c_[v[s,0],w[s,1],v[s,2]]]
    s=(m>=0).all(1);v,w=t[s],m[s];out+=[np.c_[v[:,0],w[:,0],w[:,2]],np.c_[w[:,0],v[:,1],w[:,1]],np.c_[w[:,2],w[:,1],v[:,2]],w]
    unit={5121:255.,5123:65535.};jo,we=view(a['JOINTS_0']).astype(int),view(a['WEIGHTS_0']).astype(float);we/=we.sum(1,keepdims=True);full=np.zeros((len(q),jo.max()+1));np.add.at(full,(np.arange(len(q))[:,None],jo),we);full=mid(full)
    for n in list(a):
        if n not in('JOINTS_0','WEIGHTS_0'):x=mid(dense(a[n])/unit.get(G['accessors'][a[n]]['componentType'],1.));x[len(q):]=np.c_[nz(x[len(q):,:3]),x[len(q):,3:]] if n in('NORMAL','TANGENT') else x[len(q):];a[n]=store(np.c_[x[:,:3],np.sign(x[:,3:])] if n=='TANGENT' else x)
    for d in p['targets']:
        for n in d:d[n]=store(mid(dense(d[n])))
    hang(a,full);p['indices']=raw_(np.concatenate(out).astype(np.uint32).reshape(-1,1),5125,'SCALAR')
def close_thighs(p):
    """the legs end under the shorts as open tubes. A cap on each, or one sees through them when he sits or lies"""
    a=p['attributes'];q=dense(a['POSITION']);t=view(p['indices']).reshape(-1,3).astype(int);_,i=np.unique(q.round(5),axis=0,return_inverse=True);i=i.ravel();e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]);have={(x,y) for x,y in i[e]}
    e=np.array([x for x,(y,z) in zip(e,i[e]) if (z,y) not in have]);m=q[e].mean(1);e=e[(np.abs(m[:,0])<.3)&(m[:,1]>.66)&(m[:,1]<.82)];b=np.unique(e);n=len(b);at=np.full(len(q),-1);at[b]=np.arange(n);new=len(q);out=[t]
    rings=((.02,.97),(.045,.86),(.062,.6),(.070,.01));take=np.concatenate([np.arange(len(q))]+[b]*len(rings));x=q[b].copy();side=x[:,0]>0;c=np.where(side[:,None],x[side].mean(0),x[~side].mean(0));up=np.array([0,1,0])
    for k in range(len(rings)):
        lo=lambda j:e[:,j] if k==0 else new+(k-1)*n+at[e[:,j]];hi=lambda j:new+k*n+at[e[:,j]];out+=[np.c_[lo(1),lo(0),hi(0)],np.c_[lo(1),hi(0),hi(1)]]
    pos=np.concatenate([q]+[np.c_[c[:,0],np.maximum(c[:,1]+h,x[:,1]+h*.7),c[:,2]]+(x-c)*[s,0,s] for h,s in rings]);jo,we=view(a['JOINTS_0']).astype(int),view(a['WEIGHTS_0']).astype(float);full=np.zeros((len(q),len(BN)));np.add.at(full,(np.arange(len(q))[:,None],jo),we/we.sum(1,keepdims=True))
    for k in list(a):
        if k not in('JOINTS_0','WEIGHTS_0','POSITION'):a[k]=store(dense(a[k])[take]/{5121:255.,5123:65535.}.get(G['accessors'][a[k]]['componentType'],1.))
    a['POSITION']=store(pos);hang(a,full[take]);p['indices']=raw_(np.concatenate(out).astype(np.uint32).reshape(-1,1),5125,'SCALAR')
    for d in p['targets']:
        for k in d:d[k]=store(dense(d[k])[take])
def keep(k,i):
    """as export.py made it: stored at the end of the file the first time"""
    if k not in KEPT:KEPT[k]=store(dense(i))
    return dense(KEPT[k])
PRIM={G['materials'][p['material']]['name']:p for m in G['meshes'] for p in m['primitives']};NAMES={G['materials'][p['material']]['name']:m['extras']['targetNames'] for m in G['meshes'] for p in m['primitives']}
SK=G['skins'][0];BN=[G['nodes'][i]['name'] for i in SK['joints']];IB=view(SK['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);HEAD={b:np.linalg.inv(IB[i])[:3,3] for i,b in enumerate(BN)}
# folds on the belly need points closer together than the model has
if 'finer' not in KEPT:
    for y0,y1,x0 in((1.035,1.275,.115),(1.045,1.262,.078)):finer(PRIM['skin_body'],lambda c:(c[:,1]>y0)&(c[:,1]<y1)&(np.abs(c[:,0])<x0)&(c[:,2]>.04))
    _e,_h=HEAD['farm_l'],HEAD['hand_l']
    for _ in range(2):finer(PRIM['skin_body'],lambda c:(np.abs(c[:,0])>_e[0]-.073)&(c[:,1]>_h[1])&(c[:,1]<_e[1]+.11),.0075)
    if 'shorts' in PRIM:      # a fighter: legs, feet and shorts
        for y0,y1,far in((.075,.76,.012),(.075,.76,.009),(.075,.70,.0065),(.012,.13,.0055)):finer(PRIM['skin_body'],lambda c:(c[:,1]>y0)&(c[:,1]<y1)&(np.abs(c[:,0])<.4),far)
        close_thighs(PRIM['skin_body'])
        for far in(.012,.009):finer(PRIM['shorts'],lambda c:c[:,1]>.69,far)
    # the point of the elbow goes with the forearm, so that it stays a point when the arm bends
    a=PRIM['skin_body']['attributes'];q,j,w=dense(a['POSITION']),view(a['JOINTS_0']).astype(int),view(a['WEIGHTS_0']).astype(float);full=np.zeros((len(q),len(BN)));np.add.at(full,(np.arange(len(q))[:,None],j),w/w.sum(1,keepdims=True))
    for s_ in 'lr':
        e,h,u=[HEAD[k+'_'+s_] for k in('farm','hand','uarm')];d=nz(h-e);v=d-nz(e-u);k=S3(.036,.014,np.linalg.norm(q-(e-nz(v-d*(v@d))*.045+d*.004),axis=1))[:,None]*.9;o=np.zeros(len(BN));o[BN.index('farm_'+s_)]=1;full=full*(1-k)+o*k
        # the knee bends at the knee, not over a hand's breadth like a hose
        up,lo=[[BN.index(b+s_) for b in c] for c in(('thigh_','thigh2_'),('shin_','shin2_'))];a_,b_=full[:,up].sum(1),full[:,lo].sum(1);r=b_/np.maximum(a_+b_,1e-9);on=(a_>.01)&(b_>.01)&(q[:,1]<.68)&(q[:,1]>.38);r2=S3(.16,.84,r)
        full[np.ix_(on,up)]*=((1-r2)/np.maximum(1-r,1e-6))[on][:,None];full[np.ix_(on,lo)]*=(r2/np.maximum(r,1e-6))[on][:,None]
    hang(a,full);KEPT['finer']=0
# body and head as one skin
PARTS=['skin_body','skin_head'];P,N,W,F,at=[],[],[],[],[0]
for k in PARTS:
    p=PRIM[k];a=p['attributes'];q=keep(k+'P',a['POSITION']);w=view(a['WEIGHTS_0']).astype(float);w/=w.sum(1,keepdims=True);j=view(a['JOINTS_0']).astype(int);f=np.zeros((len(q),len(BN)));np.add.at(f,(np.arange(len(q))[:,None],j),w)
    P.append(q);N.append(keep(k+'N',a['NORMAL']));W.append(f);F.append(view(p['indices']).reshape(-1,3).astype(int)+at[-1]);at.append(at[-1]+len(q))
P,N,W,F=[np.concatenate(x) for x in(P,N,W,F)]
# points split along the seams of the texture, or between head and body, are one point here
_p=cKDTree(P).query_pairs(1.2e-4,output_type='ndarray');_,inv=connected_components(coo_matrix((np.ones(len(_p)),(_p[:,0],_p[:,1])),shape=(len(P),)*2));_,first=np.unique(inv,return_index=True);V=P[first];VW=W[first];f=inv[F];f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
def lap(f,n):
    e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr();A.data[:]=1;return A,diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
def soft(a,A,k,n):
    for _ in range(n):a=(1-k)*a+k*(A@a)
    return a
def normals(v,f):
    c=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);o=np.zeros_like(v)
    for i in range(3):np.add.at(o,f[:,i],c)
    return nz(o)
RAWA,A=lap(f,len(V));SIGN=np.sign((normals(V,f)*nz(np.stack([np.bincount(inv,N[:,i],len(V)) for i in range(3)],1))).sum(1).mean())
# ---- the sculpt. Its joints, read off a grid
R0=np.load(os.path.dirname(os.path.abspath(__file__))+'/athlete.npz');RV,RF=R0['v'].astype(float),R0['f'].astype(int);_,RA=lap(RF,len(RV))
JOINT=dict(hips=(0,.860,-.012),neck=(0,1.435,.003),clav_l=(.023,1.362,.012),uarm_l=(.192,1.328,-.022),farm_l=(.292,1.080,.000),hand_l=(.372,.868,.060),thigh_l=(.100,.860,-.015),shin_l=(.145,.462,-.014),foot_l=(.165,.072,-.055),toes_l=(.234,.026,.070))
RN=normals(RV,RF);RN*=np.sign((RN*(RV-soft(RV,RA,.7,60))).sum(1).mean());_s=soft(RV,RA,.65,26);_d=((RV-_s)*RN).sum(1);_h=np.linalg.norm(np.abs(RV*[1,0,0])+RV*[0,1,1]-JOINT['hand_l'],axis=1)
_k=S3(1.44,1.38,RV[:,1])*S3(.03,.09,_h)*S3(.10,.18,RV[:,1]);RV=RV+RN*(.0055*np.tanh(_d/.0055)*(RELIEF[0]+(RELIEF[1]-RELIEF[0])*S3(1.215,1.165,RV[:,1])*S3(.02,.07,RV[:,2]))*_k)[:,None];RN=normals(RV,RF)*np.sign((normals(RV,RF)*RN).sum(1).mean())
def belly(p):
    """the straight belly muscle, in the space of the sculpt: wide blocks with soft folds between them. The folds bow and tilt, are not level left and right, and die out to the sides"""
    x=np.abs(p[:,0]);left=p[:,0]>0;y=p[:,1]-.17*x+1.1*x*x+np.where(left,.005,-.003);rows=[1.163,1.114,1.062,1.006,.880];wide=np.interp(y,[.88,.95,1.01,1.08,1.16],[.040,.058,.072,.078,.066]);o=np.zeros(len(p))
    for a,b in zip(rows,rows[1:]):o+=np.clip(1-np.abs((y-(a+b)/2)/(a-b)*2)**(2.1 if a>1.01 else 5),0,1)*np.interp(a,[1.0,1.06,1.11,1.16],[.45,1.,.85,.6])
    side=S3(1.25,.45,x/wide);dent=.0055*np.exp(-(np.hypot(p[:,0],(p[:,1]-1.008)*.8)/.0065)**2)
    return (ABS*(o*side-.30*np.exp(-(x/.0095)**2)*S3(.95,1.01,y)*S3(1.18,1.13,y))-dent)*(p[:,2]>.03)
def swing(a,b):
    a,b=nz(np.asarray(a,float)),nz(np.asarray(b,float));c=np.cross(a,b);s=np.linalg.norm(c);return np.eye(3) if s<1e-9 else Ro.from_rotvec(c/s*np.arctan2(s,a@b)).as_matrix()
def bend():
    """for every bone the move from our resting pose to the pose of the sculpt"""
    B=np.zeros((len(BN),4,4));B[:,3,3]=1;h,n=HEAD['hips'],HEAD['neck'];jh,jn=[np.array(JOINT[k]) for k in('hips','neck')]
    up=lambda y:np.interp(y,[h[1],n[1]],[0,1]);navel=lambda y:np.array([0,np.interp(y,[h[1],1.05,1.12,1.25],[0,.0115,.0115,0]),0])      # the navel of our skin meets the sculpted one
    def put(b,M,o,t):B[BN.index(b),:3,:3]=M;B[BN.index(b),:3,3]=np.asarray(t)-M@o
    for b in BN:
        s=b[-1] if b[-2:] in('_l','_r') else '';k=b.split('_')[0]
        if s=='' or k in('eye',):o=HEAD[b];t=o+(jh-h)*(1-up(o[1]))+(jn-n)*up(o[1])+navel(o[1]);put(b,np.eye(3),o,t)
    for s,g in(('l',1),('r',-1)):
        m=np.array([g,1,1]);J=lambda k:np.array(JOINT[k+'_l'])*m;H=lambda k:HEAD[k+'_'+s]
        for chain in((('clav','uarm'),('uarm','farm'),('farm','hand')),(('thigh','shin'),('shin','foot'))):
            M=np.eye(3)
            for a,b in chain:
                d,e=H(b)-H(a),J(b)-J(a);M=swing(M@d,e)@M;u=nz(e);K=(np.eye(3)+(np.linalg.norm(e)/np.linalg.norm(d)-1)*np.outer(u,u))@M
                for q in(a,a+'2'):
                    if q+'_'+s in BN:put(q+'_'+s,K,H(a),J(a))
            end=chain[-1][1];M=swing(M@(H('toes')-H('foot')),J('toes')-J('foot'))@M if end=='foot' else M
            for q in BN:
                if q.endswith('_'+s) and (q.startswith(end) or (end=='hand' and q[:4] in('thum','inde','midd','ring','pink')) or (end=='foot' and q.startswith('toes'))):put(q,M,H(end),J(end))
    return B
B=bend();MIX=np.tensordot(VW,B,1);posed=np.einsum('nij,nj->ni',MIX[:,:3,:3],V)+MIX[:,:3,3]
def back(x):return np.einsum('nij,nj->ni',np.linalg.inv(MIX[:,:3,:3]),x-MIX[:,:3,3])
_x=np.abs(V[:,0]);_hand=(np.c_[_x,V[:,1:]]-HEAD['hand_l'])@nz(HEAD['farm_l']-HEAD['hand_l']);ARM=(_x>HEAD['farm_l'][0]-.133)&(V[:,1]>HEAD['hand_l'][1]-.1)
# _hand: metres from the wrist toward the elbow
# where the sculpt counts: not on the head, hands and feet, nor where the skin is tucked under the shorts
SEEN=np.where(ARM,_hand>.055,(V[:,1]<1.515)&(V[:,1]>.12)&((V[:,1]>1.045)|(V[:,1]<.675)))
FADE=np.where(ARM,S3(.050,.100,_hand),np.maximum(S3(1.032,1.080,V[:,1]),S3(.690,.640,V[:,1])*S3(.10,.17,V[:,1]))*S3(1.560,1.500,V[:,1]))
def under():
    """the skin on the legs of the finest level of the sculpt, a little stouter. The toes stay ours"""
    R=np.load(os.path.dirname(os.path.abspath(__file__))+'/athlete_legs.npz');v,t=R['v']/20000.,R['f'].astype(int);n=normals(v,t);n*=np.sign((n*(v-v.mean(0)*[0,1,1]-np.sign(v[:,:1])*[.13,0,0])).sum(1).mean());y=v[:,1]
    low=soft(v,lap(t,len(v))[1],.65,220);v=v+n*(((v-low)*n).sum(1)*np.interp(y,[.05,.10,.42,.50],[0,.9,.9,.5]))[:,None]      # knee, shin and calf a little clearer than sculpted
    # standing on it, the calf shows its two heads: the inner one ends lower. Broad and shallow, or they look stuck on
    m=np.abs(v[:,0])-np.interp(y,[.07,.46],[.165,.140]);rear=S3(.25,-.35,n[:,2]);head=lambda at,low:np.exp(-((m-at)/.026)**2)*S3(low-.022,low+.040,y)*S3(.435,.350,y)
    v=v+n*(rear*(.0078*head(-.022,.262)+.0068*head(.024,.284)-.0022*np.exp(-((m-.002)/.008)**2)*S3(.25,.30,y)*S3(.42,.36,y)))[:,None]
    v=v+n*np.interp(y,[.03,.08,.16,.29,.40,.46,.56,.84],[0,.0005,.0015,.0045,.003,.002,.0045,.0055])[:,None];s=V@legs.FOOT;low=np.abs(V[:,0])<.4;fade=low*S3(.755,.715,V[:,1])*np.maximum(S3(.168,.140,np.c_[np.abs(V[:,0]),V[:,1:]]@legs.FOOT),S3(.05,.08,V[:,1]))
    x=wrap(v,n,(fade>0)&(V[:,1]<.74));on=np.nonzero(fade>0)[0];nx=np.zeros_like(V);tree=cKDTree(v);nx[on]=(normals(x,f)*SIGN)[on]
    for _ in range(3):      # onto the surface between the points of the sculpt, not onto the nearest one
        d,i=tree.query(x[on],k=16,workers=-1);w=np.exp(-(d/.0045)**2)*np.clip((n[i]*nx[on][:,None]).sum(2),0,1)+1e-9;w/=w.sum(1,keepdims=True);nx[on]=nz((n[i]*w[...,None]).sum(1));near=d[:,0]<.012;x[on]-=nx[on]*(((x[on]-(v[i]*w[...,None]).sum(1))*nx[on]).sum(1)*near)[:,None]
    return x,fade,nx
def torso(p,n):
    """what in-game pictures of Jason from the side have and the sculpt does not: a chest that is full up to the collarbone instead of hanging, a thicker upper back and upper arms"""
    p=p.copy();y,a=p[:,1],np.abs(p[:,0]);curve=lambda *z:sum(np.interp(y+o,*zip(*z)) for o in(-.012,0,.012))/3
    p[:,2]+=.001*curve((1.19,0),(1.23,2),(1.26,8),(1.29,1),(1.32,2),(1.35,7),(1.38,11),(1.41,11),(1.44,7),(1.48,0))*S3(.175,.125,a)*(.55+.45*S3(.0,.035,a))*S3(.1,.6,n[:,2])
    p[:,2]-=.001*curve((1.30,0),(1.38,4),(1.43,8),(1.47,6),(1.51,0))*S3(.19,.12,a)*S3(-.1,-.6,n[:,2])
    e,u=HEAD['farm_l'],HEAD['uarm_l'];ax=nz(e-u);L=np.linalg.norm(e-u)
    for g in(1,-1):
        m=np.array([g,1,1]);d=p*m-u;t=d@ax/L;r=d-np.outer(d@ax,ax);far=np.linalg.norm(r,axis=1);p+=r*m*(.09*S3(.22,.50,t)*S3(1.25,.95,t)*(far<.09)*S3(.225,.26,p[:,0]*g))[:,None]
    return p
def forearm(p,girth=1.,cut=1.):
    """gives the forearms their shape, in the resting pose: widest just under the elbow, a quick taper, a flat wrist that lies the way the hand does, three groups of muscle that wind round the bone, and a bony elbow.
    t runs from the elbow, 0, to the wrist, 1. Angles go round the arm: 0 the crease of the elbow, 90 outside, 180 the point of the elbow, 270 inside.
    girth: how thick next to the fighter's, cut: how far the muscles stand out"""
    p=p.copy();bow=lambda a,b:(a-b+180)%360-180;e,h,u=[HEAD[k+'_l'] for k in('farm','hand','uarm')];ax=nz(h-e);L=np.linalg.norm(h-e);v=ax-nz(e-u);front=nz(v-ax*(v@ax));lat=np.cross(ax,front);lat=lat*np.sign(lat[0])
    for g in(1,-1):
        m=np.array([g,1,1]);q=p*m;d=q-e;t=d@ax/L;x,y=d@front,d@lat;k=np.nonzero((q[:,0]>e[0]-.133)&(t>-.45)&(t<1.05)&(np.hypot(x,y)<.085))[0];T,x,y=t[k],x[k],y[k]
        s_=np.linspace(-.3,1,27);mid=[]
        for c in s_:
            n=np.abs(T-c)<.05;a=np.degrees(np.arctan2(y[n],x[n]))//30;mid.append(np.mean([[x[n][a==b].mean(),y[n][a==b].mean()] for b in np.unique(a)],0) if n.any() else mid[-1])
        mid=np.array(mid)
        for _ in range(6):mid[1:-1]=(mid[:-2]+2*mid[1:-1]+mid[2:])/4
        cx,cy=[np.interp(T,s_,mid[:,i]) for i in(0,1)];X,Y=x-cx,y-cy;R=np.hypot(X,Y);A=np.degrees(np.arctan2(Y,X));I=lambda *z:np.interp(T,*zip(*z))
        wide=I((-.15,50),(-.03,47),(.06,47.5),(.17,50.5),(.27,48.5),(.38,42.5),(.50,37),(.64,33),(.80,31),(.88,30),(1,30));thin=I((-.15,50),(-.03,45.5),(.06,44.5),(.17,46.5),(.27,44.5),(.38,38.5),(.50,33),(.64,28),(.80,24.5),(.88,23.5),(1,23.5));w=np.radians(A-I((.1,80),(.8,0)))
        r_=1/np.sqrt((np.cos(w)/wide)**2+(np.sin(w)/thin)**2)
        def lobe(at,half,high):return cut*I(*high)*np.clip(1-(bow(A,I(*at))/half)**2,0,1)**1.3
        r_+=lobe([(-.3,62),(.1,52),(.5,18),(.9,0)],34,[(-.12,0),(-.02,3.5),(.13,7.5),(.33,4.6),(.6,0)])+lobe([(0,128),(.3,112),(.8,88)],36,[(-.02,0),(.19,7.0),(.36,5.2),(.66,0)])+lobe([(0,285),(.4,275),(.9,268)],48,[(.0,0),(.17,6.4),(.35,4.8),(.7,0)])
        r_-=lobe([(0,90),(.3,68),(.7,45)],13,[(0,0),(.12,2.6),(.45,2.2),(.7,0)])+lobe([(0,196),(.8,190)],15,[(.02,0),(.15,3.4),(.5,2.6),(.8,0)])+lobe([(0,8),(.2,0)],24,[(-.05,0),(.05,2.4),(.16,1.4),(.26,0)])
        r_+=lobe([(0,262)],13,[(.66,0),(.78,1.3),(1,1.6)])+lobe([(0,150)],16,[(.80,0),(.90,2.4),(.98,2.0)])      # tendons on the inside of the wrist, the knob of the ulna outside
        r_*=girth;R1=R+(r_/1000-R)*.9*S3(-.13,.07,T)*S3(1.04,.97,T)
        bone=lambda at,a0,mm,size:girth*mm*.001*np.exp(-(((T-at)*L)**2+(np.radians(bow(A,a0))*.042)**2)/(size*.001)**2);R1=R1+bone(-.015,186,4.5,15)+bone(-.045,96,2,12)+bone(-.045,276,3,12)-bone(-.03,142,2.5,10)-bone(-.03,230,2.5,10)
        f_=np.where(R>1e-5,R1/np.maximum(R,1e-5),1);q[k]=e+np.outer(T*L,ax)+np.outer(cx+X*f_,front)+np.outer(cy+Y*f_,lat);p=q*m
    return p
def wrap(RV,RN,SEEN):
    """draws the bent skin onto a sculpt, loosely at first"""
    tree=cKDTree(RV);d=np.zeros_like(V);K=diags(np.asarray(RAWA.sum(1)).ravel())-RAWA
    for stiff in(60,60,30,30,15,15,8,8,4,4,2,2,1,1,.5,.5,.2,.2,.1,.1):
        x=posed+d;n=normals(x,f)*SIGN;dd,i=tree.query(x,k=6,workers=-1);ok=(RN[i]*n[:,None]).sum(2);score=dd+.03*(1-ok);b=score.argmin(1);r=np.arange(len(x));i=i[r,b];hit=RV[i];m=RN[i];q=x-m*((x-hit)*m).sum(1,keepdims=True)
        w=SEEN*(ok[r,b]>.45)*(dd[r,b]<.055)*1.;S=splu((diags(w+1e-4)+stiff*K).tocsc());d=S.solve((w[:,None]*(q-posed)))
    x=posed+d;dd,i=tree.query(x);print('left between skin and sculpt: %.1f mm at most places, %.1f mm worst'%(np.percentile(np.abs(((x-RV[i])*RN[i]).sum(1))[SEEN],90)*1000,np.abs(((x-RV[i])*RN[i]).sum(1))[SEEN].max()*1000));return x
MEN=dict(square=.50,brow=.22)
def face(mix,fresh=()):
    """builds some of the face shapes into everybody, eyes and teeth with them. The plain face has a soft jaw and a flat brow. fresh: what was put back to its raw shape in this run"""
    for m in G['meshes']:
        for p in m['primitives']:
            k=G['materials'][p['material']]['name'];a=p['attributes']
            if 'square' not in NAMES.get(k,[]):continue
            q,n=[dense(a[i]) if k in fresh else keep(k+i[0],a[i]) for i in('POSITION','NORMAL')]
            for key,w in mix.items():
                t=p['targets'][NAMES[k].index(key)];q=q+dense(t['POSITION'])*w;n=n+(dense(t['NORMAL'])*w if 'NORMAL' in t else 0)
            store(q,a['POSITION']);store(nz(n),a['NORMAL'])
def neck(p,n):
    """thicker, and with more muscle from the neck to the shoulder. Returns that and where it did something"""
    p=p.copy();x,y,z=p.T;a=np.abs(x);k=S3(1.455,1.505,y)*S3(1.620,1.565,y)*np.where(y>1.54,S3(.080,.060,z),1)*S3(.13,.09,a);p[:,0]*=1+.13*k;p[:,2]-=.006*k*S3(.02,-.02,z)
    slope=S3(.035,.065,a)*S3(.165,.10,a)*S3(1.42,1.455,y)*S3(1.545,1.50,y)*S3(.0,.4,n[:,1])*S3(.075,.04,z);p[:,1]+=.009*slope
    return p,np.maximum(k,slope)
def trousers():
    """the shorts: new folds, and room for the legs"""
    p=PRIM['shorts'];a=p['attributes'];P,N=keep('shortsP',a['POSITION']),keep('shortsN',a['NORMAL']);j=cKDTree(P).query_pairs(1.2e-4,output_type='ndarray');_,i=connected_components(coo_matrix((np.ones(len(j)),(j[:,0],j[:,1])),shape=(len(P),)*2));_,k=np.unique(i,return_index=True);v=P[k];t=i[view(p['indices']).reshape(-1,3).astype(int)];t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])];_,A=lap(t,len(v))
    sg=np.sign((normals(v,t)*N[k]).sum(1).mean())
    def smooth(x,times,where):
        for _ in range(times):x=x+(A@x-x)*.5*where[:,None]
        return x
    q,inside=legs.shorts(v,N[k],smooth);up=S3(.78,.74,v[:,1])[:,None];n=smooth(normals(q,t)*sg,4,np.ones(len(v)));q=q+nz(legs.out(v)*up+n*(1-up))*legs.folds(v)[:,None];n=nz(normals(q,t)*sg);Q,M_=q[i],n[i];tg=dense(a['TANGENT'])
    store(Q,a['POSITION']);store(M_,a['NORMAL']);store(np.c_[nz(tg[:,:3]-M_*(tg[:,:3]*M_).sum(1,keepdims=True)),tg[:,3]],a['TANGENT'])
    # the pattern is drawn by the place on the cloth: that must run as smoothly as the cloth does
    c=keep('shortsC',a['COLOR_0']);c=c/(255. if c.max()>1.5 else 1.);r=np.c_[keep('shortsU',a['TEXCOORD_1'])[:,:2],c[:,0]*.9-.3][k];r=smooth(r,25,S3(.003,.03,v[:,1]-legs.hem(v))*~inside*S3(.985,.96,v[:,1]))[i];c[:,0]=(r[:,2]+.3)/.9;c[:,1]=inside[i];a['TEXCOORD_1'],a['COLOR_0']=store(r[:,:2]),store(c)
def still_neck():
    """shapes of the face die out before the neck, which does not follow them"""
    if 'neck' in KEPT:return
    p=PRIM['skin_head'];h=P[at[1]:at[2]];b=h[cKDTree(P[:at[1]]).query(h)[0]<1.2e-4];b=b[~((np.abs(b[:,0])<.045)&(b[:,1]>HEAD['neck'][1]+.041)&(b[:,2]>.10))];d=S3(.001,.018,cKDTree(b).query(h)[0])[:,None]
    for t,k in zip(p['targets'],NAMES['skin_head']):
        if k not in('heavy','lean'):
            for i in t:t[i]=store(dense(t[i])*d)
    KEPT['neck']=1
def save():
    """writes the model with only the data that something still uses"""
    use=[];ref=lambda i:use.index(i) if i in use else (use.append(i),len(use)-1)[1]
    for m in G['meshes']:
        for p in m['primitives']:
            p['indices']=ref(p['indices']);p['attributes']={k:ref(v) for k,v in p['attributes'].items()}
            for t in p.get('targets',[]):
                for k in t:t[k]=ref(t[k])
    for k in KEPT:
        if k not in('finer','thumb','neck','tall','bulk'):KEPT[k]=ref(KEPT[k])
    SK['inverseBindMatrices']=ref(SK['inverseBindMatrices'])
    for a in G.get('animations',[]):
        for c in a['samplers']:c['input'],c['output']=ref(c['input']),ref(c['output'])
    # shapes that leave most of the skin alone store only the points they move
    for i in {i for m in G['meshes'] for p in m['primitives'] for t in p.get('targets',[]) for i in t.values()}:
        a=G['accessors'][use[i]]
        if 'sparse' in a:continue
        x=view(use[i]).copy();r=np.nonzero((x!=0).any(1))[0]
        if len(r)>.7*len(x):continue
        r=r if len(r) else np.zeros(1,int);j,v=[G['accessors'][raw_(b,c,t)]['bufferView'] for b,c,t in((r.astype(np.uint32).reshape(-1,1),5125,'SCALAR'),(x[r].astype(np.float32),5126,'VEC3'))]
        G['accessors'][use[i]]=dict(componentType=5126,count=len(x),type='VEC3',min=[float(q) for q in x.min(0)],max=[float(q) for q in x.max(0)],sparse=dict(count=len(r),indices=dict(bufferView=j,componentType=5125),values=dict(bufferView=v)))
    out=bytearray();views=[];moved={};acc=[]
    def bring(i):
        if i not in moved:
            while len(out)%4:out.append(0)
            v=dict(G['bufferViews'][i]);o=v.get('byteOffset',0);v['byteOffset']=len(out);out.extend(BIN[o:o+v['byteLength']]);views.append(v);moved[i]=len(views)-1
        return moved[i]
    for i in use:
        a=json.loads(json.dumps(G['accessors'][i]))
        for h in [a]+([a['sparse']['indices'],a['sparse']['values']] if 'sparse' in a else []):
            if 'bufferView' in h:h['bufferView']=bring(h['bufferView'])
        acc.append(a)
    while len(out)%4:out.append(0)
    G['accessors'],G['bufferViews'],G['buffers']=acc,views,[dict(byteLength=len(out))];j=json.dumps(G,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    open(FILE,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(out))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(out),0x004E4942)+bytes(out))
if __name__=='__main__':
    x=wrap(RV,RN,SEEN)
    # a calm belly first: the old navel and the facets of the sculpt go. More so in the hollows above the hip bones, which read as hooks in this light
    a=np.abs(x[:,0]);front=S3(.905,.95,x[:,1])*S3(1.185,1.15,x[:,1])*S3(.03,.07,x[:,2])*S3(.150,.115,a);hip=front*np.exp(-((a-.095)/.036)**2-((x[:,1]-.995)/.052)**2)
    x=x+(soft(x,A,.6,60)-x)*front[:,None];x=x+(soft(x,A,.6,260)-x)*hip[:,None];n=soft(normals(x,f)*SIGN,A,.6,20);x=x+nz(n)*(soft(belly(x)[:,None],A,.5,5)+.004*hip[:,None]);q=forearm(torso(V+(back(x)-V)*FADE[:,None],n));q,thick=neck(q,normals(q,f)*SIGN);FADE=np.maximum(FADE,S3(0,.15,thick))
    near=(np.abs(V[:,0])>.24)&(V[:,1]>1.0)&(_hand>.012);q=q+(soft(q,A,.5,3)-q)*(near*S3(.345,.290,_hand))[:,None]
    FADE=np.where(near,np.maximum(FADE,S3(.012,.03,_hand)),FADE)
    # legs and feet, both as left ones
    low_=(np.abs(V[:,0])<.4)*S3(.79,.74,V[:,1]);side=np.where(V[:,:1]>0,1,-1)*[1,0,0]+[0,1,1];z_,on_,zn=under();zn=nz(np.einsum('nji,nj->ni',MIX[:,:3,:3],zn));z_=back(z_)
    # seen from the side the shin stands under the knee, and the calf swells only a little behind it. Ours stepped back below the knee, as if the leg bent the wrong way
    ys,by=[.10,.15,.20,.25,.30,.35,.40,.45,.50,.55,.60,.66],[0,.005,.011,.013,.013,.014,.014,.009,-.002,-.006,-.003,0];line=lambda y:sum(np.interp(y+o,ys,by) for o in(-.03,-.015,0,.015,.03))/5
    z_[:,2]+=line(V[:,1]);zn[:,1]-=(line(V[:,1]+.004)-line(V[:,1]-.004))/.008*zn[:,2];zn=nz(zn);q=np.where(low_[:,None]>0,V+(z_-V)*on_[:,None],q)
    q_,d_,up_,nail_,foot_=legs.foot(q*side,normals(q,f)*SIGN*side);feet=(low_>0)*foot_;q=np.where(feet[:,None]>0,q_*side,q);FADE=np.maximum(FADE,low_);n=normals(q,f)*SIGN
    still=FADE[inv]<1e-6;L=nz(soft(n,A,.5,1));L=nz(np.where((FADE>0)[:,None],L,n));_l=(on_*S3(.075,.12,V[:,1]))[:,None];L=nz(L*(1-_l)+zn*_l);Q=q[inv];Q[still]=P[still];M=nz(L[inv]*FADE[inv][:,None]+N*(1-FADE[inv][:,None]));M[still]=N[still]
    low=soft(q,A,.65,26);rise=(((q-low)*L).sum(1)*FADE)[inv];_b=S3(1.27,1.24,Q[:,1])*S3(.03,.08,Q[:,2])*(Q[:,1]>1.0);_a=np.abs(Q[:,0]);front=.45+_b*(1.5*S3(.080,.055,_a)-.45*S3(.055,.080,_a))+1.5*S3(.74,.68,Q[:,1])*S3(.10,.16,Q[:,1])*(_a<.4)      # belly creases are shallow, so they count for more; hollows in the flanks are not creases
    for k,a,b in zip(PARTS,at,at[1:]):
        p=PRIM[k];at_=p['attributes'];tg=keep(k+'T',at_['TANGENT']);store(Q[a:b],at_['POSITION']);store(M[a:b],at_['NORMAL']);store(np.c_[nz(tg[:,:3]-M[a:b]*(tg[:,:3]*M[a:b]).sum(1,keepdims=True)),tg[:,3]],at_['TANGENT'])
        if k=='skin_body':
            i=KEPT.get('colour');c=dense(i if i is not None else at_['COLOR_0']);u={5121:255.,5123:65535.}.get(G['accessors'][at_['COLOR_0']]['componentType'],1.);c=c/u if i is None else c;KEPT.setdefault('colour',store(c));c=c.copy();c[:,1],c[:,2]=np.clip(-rise[a:b]*front[a:b]/.0045,0,1),np.clip(rise[a:b]*front[a:b]/.006,0,1);at_['COLOR_0']=store(c,at_['COLOR_0'])
            at_['TEXCOORD_2'],at_['TEXCOORD_3']=store(np.c_[d_,up_][inv][a:b]),store(np.c_[nail_,feet][inv][a:b])      # as on the hands, see gloves.py
        # head and body alike, or a gap opens at the neck
        for t_,more in(('heavy',-.55),('lean',.35)):
            t=p['targets'][NAMES[k].index(t_)];v=(rise[a:b,None]*more)*M[a:b];t['POSITION']=store(keep(t_+k,t['POSITION'])+v,t['POSITION'])
    trousers()
    still_neck();face(MEN,['skin_head'])
    save()
    print('skin moved by up to %.0f mm'%(np.linalg.norm(q-V,axis=1).max()*1000),len(F),'triangles')
