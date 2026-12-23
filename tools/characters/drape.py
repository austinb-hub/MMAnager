"""Hangs a T-shirt on every build of the coaches and the referee: python drape.py <blender>. Writes tees.npz, which shirts.py puts into the models.
The shirts export.py makes are the skin of the body blown up a little, so they cling to everything. Here each one becomes a straight tube below the chest,
is hung on the standing body as real cotton in Blender's cloth simulation, and is bent back into the resting pose."""
import json,os,struct,subprocess,sys,tempfile
import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro
from scipy.sparse import coo_matrix,diags
from scipy.sparse.csgraph import dijkstra
from scipy.ndimage import gaussian_filter,gaussian_filter1d,maximum_filter1d
HERE=os.path.dirname(os.path.abspath(__file__));CHAR=os.environ.get('CHAR',HERE+'/../../assets/characters')+'/'
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1));nz=lambda a:a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-12)
class Model:
    def __init__(s,name):
        b=open(CHAR+name+'.glb','rb').read();n=struct.unpack('<I',b[12:16])[0];s.G=json.loads(b[20:20+n]);s.B=b[28+n:];s.BN=[] if 'bulk' not in s.G.get('extras',{}).get('skin',{}) else sys.exit('drape.py needs the models as arms.py leaves them');s.BN=[s.G['nodes'][i]['name'] for i in s.G['skins'][0]['joints']]
        s.IB=s.get(s.G['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);s.HEAD={b:np.linalg.inv(m)[:3,3] for b,m in zip(s.BN,s.IB)}
        s.P={s.G['materials'][p['material']]['name']:(p,m.get('extras',{}).get('targetNames',[])) for m in s.G['meshes'] for p in m['primitives']}
    def get(s,i):
        a=s.G['accessors'][i];t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        if 'bufferView' in a:v=s.G['bufferViews'][a['bufferView']];o=np.frombuffer(s.B,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c).copy()
        else:o=np.zeros((a['count'],c),np.float32)
        if 'sparse' in a:
            q=a['sparse'];f=lambda d,t,n:np.frombuffer(s.B,t,n,s.G['bufferViews'][d['bufferView']].get('byteOffset',0)+d.get('byteOffset',0));o[f(q['indices'],np.uint32,q['count'])]=f(q['values'],np.float32,q['count']*3).reshape(-1,3)
        return o
    def part(s,k,shape=None,by=1.):
        """points, triangles and bone weights of one material, points that lie on each other welded. Also which welded point each one is"""
        p,names=s.P[k];a=p['attributes'];q=s.get(a['POSITION']).astype(float);raw=q
        w=s.get(a['WEIGHTS_0']).astype(float);w/=w.sum(1,keepdims=True);j=s.get(a['JOINTS_0']).astype(int);f=np.zeros((len(q),len(s.BN)));np.add.at(f,(np.arange(len(q))[:,None],j),w)
        if shape in names:q=q+by*s.get(p['targets'][names.index(shape)]['POSITION'])
        _,first,i=np.unique(raw.round(5),axis=0,return_index=True,return_inverse=True);i=i.ravel();t=i[s.get(p['indices']).reshape(-1,3).astype(int)];return q[first],t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])],f[first],i
    def pose(s,clip,at):
        """the move of every bone from rest to that moment of a clip"""
        G=s.G;par={c:i for i,n in enumerate(G['nodes']) for c in n.get('children',[])};an=next(a for a in G['animations'] if a['name']==clip);tr={}
        for c in an['channels']:
            m=an['samplers'][c['sampler']];t,v=s.get(m['input']).ravel(),s.get(m['output']);tr[c['target']['node'],c['target']['path']]=v[min(np.searchsorted(t,at),len(v)-1)]
        def world(i):
            n=G['nodes'][i];M=np.eye(4);M[:3,:3]=Ro.from_quat(tr.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix();M[:3,3]=tr.get((i,'translation'),n.get('translation',[0,0,0]));return world(par[i])@M if i in par else M
        return np.array([world(i)@m for i,m in zip(G['skins'][0]['joints'],s.IB)])
def bent(q,w,B):M=np.tensordot(w,B,1);return np.einsum('nij,nj->ni',M[:,:3,:3],q)+M[:,:3,3],M
def lap(t,n):
    e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]);A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr();A.data[:]=1;return diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
def soft(a,A,k,n):
    for _ in range(n):a=(1-k)*a+k*(A@a)
    return a
def normals(v,t):
    c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]);o=np.zeros_like(v)
    for i in range(3):np.add.at(o,t[:,i],c)
    return nz(o)
def loops(t):
    """the open edges as closed rings of points"""
    e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]);have={(a,b) for a,b in e};nxt={a:b for a,b in e if (b,a) not in have};out=[]
    while nxt:
        a=next(iter(nxt));r=[]
        while a in nxt:r.append(a);a=nxt.pop(a)
        out.append(np.array(r))
    return [r for r in out if len(r)>20]
def clip(q,t,w,d,snap=.0035):
    """cuts away the part of the cloth where d is under zero. Points close to the cut move onto it, so that no slivers are left"""
    A=lap(t,len(q));g=np.zeros(len(q));near=np.abs(d)<snap;g[near]=d[near];q=q.copy();dirs=normals_of(d,q,t);q-=dirs*g[:,None];d=np.where(near,0,d)
    new={};Q=list(q);W=list(w);out=[]
    def at(i,j):
        k=(min(i,j),max(i,j))
        if k not in new:s=d[i]/(d[i]-d[j]);new[k]=len(Q);Q.append(q[i]+(q[j]-q[i])*s);W.append(w[i]+(w[j]-w[i])*s)
        return new[k]
    for f in t:
        s=np.sign(d[f])
        if (s>=0).all():
            if (s>0).any():out.append(f)
            continue
        if (s<=0).all():continue
        poly=[]
        for i in range(3):
            a,b=f[i],f[(i+1)%3]
            if d[a]>=0:poly.append(a)
            if d[a]*d[b]<0:poly.append(at(a,b))
        out+=[(poly[0],poly[k],poly[k+1]) for k in range(1,len(poly)-1)]
    Q,W,out=np.array(Q),np.array(W),np.array(out);u,j=np.unique(out,return_inverse=True);return Q[u],j.reshape(-1,3),W[u]
def normals_of(d,q,t):
    """which way d grows, for a distance to a plane"""
    x=np.linalg.lstsq(np.c_[q,np.ones(len(q))],d,rcond=None)[0][:3];return np.broadcast_to(x/np.linalg.norm(x),q.shape)
def shirt(c,shape=None,much=1.):
    """the shirt of a model, cut off above the strip that is turned in at the hems"""
    q,t,w,i=c.part('shirt',shape,much);R=sorted(loops(t),key=lambda r:q[r][:,1].mean());q,t,w=clip(q,t,w,q[:,1]-q[R[0]][:,1].max()-.004)
    for g in(1,-1):
        u,e=[c.HEAD[k]*[g,1,1] for k in('uarm_l','farm_l')];ax=nz(e-u);r=min(loops(t),key=lambda r:np.linalg.norm(q[r].mean(0)-(u+(e-u)*.7)));end=((q[r]-u)@ax).min()-.004
        far=(q[:,0]*g>u[0]*g)&(q[:,1]>e[1]-.02);d=end-(q-u)@ax;k=t[(~far)[t].any(1)|(d[t]>.03).all(1)];part=t[~((~far)[t].any(1)|(d[t]>.03).all(1))]
        # only the triangles of this sleeve are cut
        uu,j=np.unique(part,return_inverse=True);n=len(q);q2,t2,w2=clip(q[uu],j.reshape(-1,3),w[uu],d[uu]);tr=cKDTree(q);dd,m=tr.query(q2);ids=np.where(dd<1e-7,m,n+np.arange(len(q2)));q=np.concatenate([q,q2]);w=np.concatenate([w,w2]);t=np.concatenate([k,ids[t2]]);uu,j=np.unique(t,return_inverse=True);q,t,w=q[uu],j.reshape(-1,3),w[uu]
    # and at the neck, along the top of the fold
    r=max(loops(t),key=lambda r:q[r][:,1].mean());e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]);walk=dijkstra(coo_matrix((np.linalg.norm(q[e[:,0]]-q[e[:,1]],axis=1),e.T),shape=(len(q),)*2).tocsr(),False,r,min_only=True);q,t,w=clip(q,t,w,walk-.0185,0)
    # nothing below the chest follows an arm
    w=w.copy();i=[k for k,b in enumerate(c.BN) if b[:4] in ARM];w[:,i]*=S3(1.16,1.24,q[:,1]/c.HEAD['neck'][1]*1.5306)[:,None];w[w.sum(1)<1e-3,c.BN.index('spine')]=1;return q,t,w/w.sum(1,keepdims=True),None
def halves(q,t,w):
    """every edge cut in two. Old points keep their numbers"""
    e=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1);u,k=np.unique(e,axis=0,return_inverse=True);m=len(q)+k.ravel().reshape(3,-1).T
    return u,np.concatenate([np.c_[t[:,0],m[:,0],m[:,2]],np.c_[m[:,0],t[:,1],m[:,1]],np.c_[m[:,2],m[:,1],t[:,2]],m])
ARM=('clav','uarm','farm','hand','thum','inde','midd','ring','pink')
OUT,DOWN=27,15      # how far the arms stand out when he puts it on, and when it has settled, in degrees
def hanging(m,out=OUT):
    """standing straight, with the arms nearly the way they hang when he just stands: a little out, so that there is room for two layers of cloth"""
    B=m.pose('stand',1.);c=np.linalg.inv(B[m.BN.index('chest')]);B=np.array([c@b if n[:4] in ARM else np.eye(4) for n,b in zip(m.BN,B)])
    for s,g in(('_l',1),('_r',-1)):
        o=(B[m.BN.index('uarm'+s)]@np.r_[m.HEAD['uarm'+s],1])[:3];e=(B[m.BN.index('farm'+s)]@np.r_[m.HEAD['farm'+s],1])[:3];now=np.degrees(np.arctan2((e-o)[0]*g,-(e-o)[1]));T=np.eye(4);T[:3,:3]=Ro.from_euler('z',g*(out-now),degrees=True).as_matrix();T[:3,3]=o-T[:3,:3]@o
        for i,n in enumerate(m.BN):
            if n.endswith(s) and n[:4] in ARM[1:]:B[i]=T@B[i]
    return B
# how each is built and how his shirt is cut: the shape of the body under it, how much wider than him the shirt is (chest, hem), in metres
CUTS={'crew_m':{'':('',.012,.014),'heavy':('heavy',.009,.012),'lean':('lean',.010,.012),'belly':('heavy',.012,.034)},'crew_f':{'':('',.010,.012),'heavy':('heavy',.010,.012),'lean':('lean',.010,.014)}}
MUCH={'crew_m':1.5,'ref':1.5,'crew_f':1.}      # the men are heavier and leaner than fighters: their shapes go this much further
def body(name,shape):
    """what the shirt hangs on: the fighters' body for the men, for the women their own, taken from the inside of the old shirt. Trousers go on top"""
    c=Model(name);out=[];lows=[];much=1. if CASE=='belly' else MUCH[name]
    if name=='crew_m':
        f=Model('fighter');q,t,w,_=f.part('skin_body',shape,much);low=bent(q,w,hanging(f,DOWN))[0];q=bent(q,w,hanging(f))[0]
        # no muscles show through a shirt
        def fat(v):
            s=soft(v,A,.5,120);s=s+(s-soft(s,A,.5,120));return v+(s+soft(normals(v,t),A,.5,60)*.007-v)*(S3(1.14,1.24,v[:,1])*np.maximum(S3(.060,.100,np.abs(v[:,0])),S3(1.47,1.41,v[:,1])))[:,None]
        A=lap(t,len(q));low,q=fat(low),fat(q)
        if CASE=='belly':      # a man of sixty who likes his dinner
            d=np.exp(-((q[:,1]-1.085)/.105)**2-(q[:,0]/.155)**2)*S3(-.02,.10,q[:,2]);q=q+d[:,None]*[0,0,.058]+(np.exp(-((q[:,1]-1.06)/.08)**2)*S3(.05,.13,np.abs(q[:,0]))*(np.abs(q[:,0])<.21)*np.sign(q[:,0])*.016)[:,None]*[1,0,0]
        out.append((q,t));lows.append(low)
    else:
        q,t,w,_=shirt(c,shape,much);A=lap(t,len(q));top=max(loops(t),key=lambda r:q[r][:,1].mean());t=t[(cKDTree(q[top]).query(q)[0]>.035)[t].all(1)];n=normals(q,t);n*=np.sign((n*(q-q.mean(0))).sum());q=soft(q-soft(n,A,.5,8)*.011,A,.5,45);out.append((bent(q,w,hanging(c))[0],t));lows.append(bent(q,w,hanging(c,DOWN))[0]);q,t,w,_=c.part('skin_body',shape,much);out.append((bent(q,w,hanging(c))[0],t));lows.append(bent(q,w,hanging(c,DOWN))[0])
    q,t,w,_=c.part('pants',shape,much);q=bent(q,w,hanging(c))[0]
    if CASE=='belly':q=q+(np.exp(-((q[:,1]-1.085)/.105)**2-(q[:,0]/.155)**2)*S3(-.02,.10,q[:,2]))[:,None]*[0,0,.050]
    out.append((q,t));lows.append(q);k=np.cumsum([0]+[len(q) for q,_ in out]);low=np.concatenate(lows);q,t=np.concatenate([q for q,_ in out]),np.concatenate([t+a for (_,t),a in zip(out,k)])
    hip=c.HEAD['hips'][1];m=q[t].mean(1);el=hanging(c)[c.BN.index('farm_l')]@np.r_[c.HEAD['farm_l'],1];t=t[(m[:,1]>hip-.13)&(m[:,1]<c.HEAD['neck'][1]+.03)&((np.abs(m[:,0])<np.interp(m[:,1],[hip+.05,hip+.2],[.255,.19] if name=='crew_m' else [.250,.150])*1)|(m[:,1]>el[1]+.03))]      # hands, head and legs are in nobody's way
    u,i=np.unique(t,return_inverse=True);q,low,t=q[u],low[u],i.reshape(-1,3)
    # the trunk under the arms and the hips as one smooth barrel: cloth catches in creases and on the waistband
    lo,top=c.HEAD['hips'][1]-.12,(1.255 if name=='crew_m' else 1.130);Y=np.arange(lo,top+.08,.008);zc=.02;trunk=(np.abs(q[:,0])<np.where(q[:,1]<c.HEAD['hips'][1]+.12,.255,.205))&((q[:,1]<el[1]-.0)|(np.abs(q[:,0])<c.HEAD['uarm_l'][0]*.86));p=q[trunk&(q[:,1]>=lo)&(q[:,1]<Y[-1])];far=np.zeros((len(Y),90));a=np.arctan2(p[:,0],p[:,2]-zc)
    np.maximum.at(far,(((p[:,1]-lo)/.008).astype(int).clip(0,len(Y)-1),((a+np.pi)/(2*np.pi)*90).astype(int)%90),np.hypot(p[:,0],p[:,2]-zc));far=np.where(far==0,maximum_filter1d(maximum_filter1d(far,3,0),3,1,mode='wrap'),far);far=gaussian_filter(far,(2.2,2),mode=('nearest','wrap'))-(.009*S3(top-.07,top+.01,Y))[:,None]
    T=(np.arange(90)+.5)/90*2*np.pi-np.pi;use=Y<=top+.02;Y,far=Y[use],far[use];ring=np.stack([np.sin(T)*far,np.repeat(Y[:,None],90,1),zc+np.cos(T)*far],-1).reshape(-1,3);g=np.arange(len(Y)*90).reshape(-1,90);a_,b_,c_,d_=g[:-1],np.roll(g,-1,1)[:-1],g[1:],np.roll(g,-1,1)[1:];tr=np.concatenate([np.stack([a_,b_,d_],-1).reshape(-1,3),np.stack([a_,d_,c_],-1).reshape(-1,3)])
    m=q[t].mean(1);t=t[~((m[:,1]<top)&(np.abs(m[:,0])<np.interp(m[:,1],[el[1]-.04,el[1]+.02,top],[9,.215,.17] if name=='crew_m' else [9,.19,.14])))];t=np.concatenate([t,tr+len(q)]);q,low=np.concatenate([q,ring]),np.concatenate([low,ring]);u,i=np.unique(t,return_inverse=True);return q[u],i.reshape(-1,3),low[u]
def cut(name,shape,ease):
    """the shirt before it hangs: a tube from the chest down, straight sleeves, a round neck, level hems. In the hanging pose"""
    c=Model(name);much=1. if CASE=='belly' else MUCH[name];q,t,w,_=shirt(c);B=hanging(c);k=c.HEAD['neck'][1]/1.5306;A=lap(t,len(q));R=loops(t);R.sort(key=lambda r:q[r][:,1].mean());hem=R[0];neck=R[-1];cuffs=R[1:3]
    arm=w[:,[i for i,b in enumerate(c.BN) if b[:4] in ARM[1:]]].sum(1);arm=soft(arm[:,None],A,.5,4)[:,0]
    # hems level, the neckline close round the neck. The points near them come along
    pull=np.zeros_like(q);mark=np.zeros(len(q));h=q[hem];pull[hem,1]=(.938 if name=='crew_m' else .838)-h[:,1];mark[hem]=1
    # the neckline: an oval seen from above, that lies on his skin
    n=q[neck];zm=(.016 if name=='crew_m' else .020)*k;a=np.arctan2(n[:,0],n[:,2]-zm);a=np.unwrap(a);e=np.sign(a[-1]-a[0])*2*np.pi*np.arange(len(a))/len(a);a=.5*a+.5*(e+(a-e).mean());a=(a+np.pi)%(2*np.pi)-np.pi;s_=(Model('fighter') if name=='crew_m' else c).part('skin_body',shape,much)[0];s_=s_[(np.abs(s_[:,0])<.12)&(s_[:,1]>1.42*k)&(s_[:,1]<1.545*k)]
    goal=np.c_[np.sin(a)*.077*k,0*a,zm+np.cos(a)*np.where(np.cos(a)>0,.071,.064)*k];lie=np.array([s_[np.hypot(s_[:,0]-x,s_[:,2]-z)<.009,1].max(initial=0) for x,_,z in goal]);line=np.interp(np.degrees(np.abs(a)),[0,30,60,90,130,180],[1.484,1.489,1.507,1.528,1.531,1.523])*k
    lie=np.where(lie>0,np.clip(lie+.004,line-.007*k,line+.010*k),line);lie=gaussian_filter1d(lie,12,mode='wrap');goal[:,1]=lie;pull[neck]=goal-n;mark[neck]=1
    for r in cuffs:
        g=np.sign(q[r][:,0].mean());ax=nz((c.HEAD['farm_l']-c.HEAD['uarm_l'])*[g,1,1]);d=(q[r]-c.HEAD['uarm_l']*[g,1,1])@ax;pull[r]=np.outer(np.median(d)+.034*k-d,ax);mark[r]=1
    S=np.nonzero(mark)[0];x=pull.copy();on=S3(.10,.0,cKDTree(q[S]).query(q)[0])[:,None]
    for _ in range(400):x=(.05*x+.95*(A@x))*on;x[S]=pull[S]
    q=q+x;q=soft(q,A,.5,10)*(1-(mark>0))[:,None]+q*(mark>0)[:,None]
    q,M=bent(q,w,B);b,bt,low=body(name,shape);y0=(1.300 if name=='crew_m' else 1.175);yh=q[hem][:,1].mean()
    # below the chest: for every direction the furthest the body reaches at that height or above, a little wider than that
    T=np.linspace(-np.pi,np.pi,121);Y=np.arange(yh-.02,y0+.10,.005);tor=np.abs(b[:,0])<np.where(b[:,1]>1.0*k,.200*(1 if name=='crew_m' else .86),.255);far=np.zeros((len(Y),120));zc=.025
    p=b[tor&(b[:,1]>Y[0])&(b[:,1]<Y[-1])];u=np.arctan2(p[:,0],p[:,2]-zc);r=np.hypot(p[:,0],p[:,2]-zc);np.maximum.at(far,(((p[:,1]-Y[0])/.005).astype(int).clip(0,len(Y)-1),((u+np.pi)/(2*np.pi)*120).astype(int)%120),r)
    far=maximum_filter1d(maximum_filter1d(far,3,0),3,1,mode='wrap')
    hang_=np.maximum.accumulate(far[::-1]*1.,0)[::-1] if name=='crew_m' else np.maximum(far,.80*np.maximum.accumulate(far[::-1],0)[::-1]);hang_=gaussian_filter(hang_,(2.5,3),mode=('nearest','wrap'))
    u=np.arctan2(q[:,0],q[:,2]-zc);r=np.hypot(q[:,0],q[:,2]-zc);yy=((q[:,1]-Y[0])/.005).clip(0,len(Y)-1.001);uu=((u+np.pi)/(2*np.pi)*120-.5)%120;i,j=yy.astype(int),uu.astype(int);f,g=yy-i,uu-j;at=lambda H:(H[i,j%120]*(1-g)+H[i,(j+1)%120]*g)*(1-f)+(H[i+1,j%120]*(1-g)+H[i+1,(j+1)%120]*g)*f
    hold=far[:int(.10/.005)].max(0)[j%120]+ease[1];want=at(hang_)+ease[0];want=want+(np.minimum(hold,want)-want)*S3(y0+.02,yh+.14 if CASE!='belly' else yh,q[:,1]);kk=S3(y0+.055,y0-.035,q[:,1])*(1-S3(.02,.30,arm));s=1+(want/np.maximum(r,1e-6)-1)*kk;q=np.c_[q[:,0]*s,q[:,1],zc+(q[:,2]-zc)*s]
    # sleeves: round, and as wide at the hem as further up
    for g_ in(1,-1):
        O,E=[(B[c.BN.index(b+('_l' if g_>0 else '_r'))]@np.r_[c.HEAD[b+('_l' if g_>0 else '_r')],1])[:3] for b in('uarm','farm')];ax=nz(E-O);on=(q[:,0]*g_>0)*S3(.55,.95,arm);d=q-O;tt=d@ax;v=d-np.outer(tt,ax);R_=np.linalg.norm(v,axis=1);wide=(.064 if name=='crew_m' else .050)+ease[0]*.55
        kk=on*S3(.02,.09,tt)*.85;q=q+v*((wide/np.maximum(R_,1e-6)-1)*kk)[:,None]
    q=soft(q,A,.5,6)*(1-(mark>0))[:,None]+q*(mark>0)[:,None]
    q=calm(q,q,k)
    # nowhere inside him
    bn=normals(b,bt);tree=cKDTree(b)
    for n_ in range(40):
        d,i=tree.query(q,k=4);h=((q[:,None]-b[i])*bn[i]).sum(2).min(1);push=np.where((d[:,0]<.06)&(h<.007),.007-h,0);go=nz(bn[i].mean(1))*(push*S3(.012,.05,cKDTree(q[neck]).query(q)[0]))[:,None]
        q=q+go*.7
        if n_<34:q=q+(A@q-q)*(.35*S3(y0-.03,y0+.02,q[:,1])*(1-(mark>0)))[:,None]
    return c,q,t,w,M,b,bt,low,dict(hem=hem,neck=neck,cuffs=np.concatenate(cuffs),sleeves=cuffs),A
def outside(q,b,bt,gap):
    """moves the points that lie inside him, or nearly, out of him"""
    n=normals(b,bt);d,i=cKDTree(b).query(q,k=4);h=((q[:,None]-b[i])*n[i]).sum(2).min(1);return nz(n[i].mean(1))*np.where((d[:,0]<.06)&(h<gap),gap-h,0)[:,None]
def calm(q,flat,k):
    """the model has knots of tiny triangles, on each side of the chest and at the navel, and cloth crumples there. Those patches are drawn anew from what lies round them.
    flat: the shirt before it hung, to know which point belongs where"""
    q=q.copy();s=np.nonzero((flat[:,2]>.05)&(np.abs(flat[:,0])<.15)&(flat[:,1]>1.05*k)&(flat[:,1]<1.36*k))[0];many=np.array([len(x) for x in cKDTree(flat).query_ball_point(flat[s],.008)]);at=[]
    while many.max()>18:c=flat[s[many.argmax()]];many[np.linalg.norm(flat[s]-c,axis=1)<.06]=0;at.append(c)
    if k<.95:at=[c for c in at if abs(c[0])<.03]
    for c in at:
        u=(flat[:,:2]-c[:2])/.05;r=np.hypot(*u.T)*.05;near=flat[:,2]>.03;P=lambda v:np.stack([v[:,0]**i*v[:,1]**j for i in range(3) for j in range(3-i)],1)
        ring=near&(r>.028)&(r<.060);fit=np.linalg.lstsq(P(u[ring]),q[ring],rcond=None)[0];m=near&(r<.046);q[m]+=(P(u[m])@fit-q[m])*S3(.046,.024,r[m])[:,None]
    return q
def sleeves(q,A,c,arm):
    """a sleeve hangs straight down from the shoulder, it does not follow the arm in again below it"""
    B=hanging(c,DOWN)
    for s,g in(('_l',1),('_r',-1)):
        O,E=[(B[c.BN.index(b+s)]@np.r_[c.HEAD[b+s],1])[:3] for b in('uarm','farm')];ax=nz(E-O);x=nz(np.cross(ax,[0,0,1.]));y=np.cross(ax,x);d=q-O;tt=d@ax;a,b=d@x,d@y;r=np.hypot(a,b);m=np.nonzero((q[:,0]*g>0)&(arm>.5)&(tt>.0)&(r<.13))[0]
        N,W=30,36;iy,iu=(tt[m]/.006).clip(0,N-1.001),(np.arctan2(b[m],a[m])/(2*np.pi)*W)%W;h=np.zeros((N,W));n=h.copy();np.add.at(h,(iy.astype(int),iu.astype(int)%W),r[m]);np.add.at(n,(iy.astype(int),iu.astype(int)%W),1);bl=lambda v,z:gaussian_filter(v,z,mode=('nearest','wrap'));h=bl(h,1)/np.maximum(bl(n,1),1e-6);last=int(iy.max());h[last:]=h[last-1]
        f=np.maximum.accumulate(h,0);f=bl(h+(f-h)*.8,(2,1.5));i,j,u,v=iy.astype(int),np.floor(iu-.5).astype(int),iy%1,(iu-.5)%1;want=(f[i,j%W]*(1-v)+f[i,(j+1)%W]*v)*(1-u)+(f[i+1,j%W]*(1-v)+f[i+1,(j+1)%W]*v)*u
        k=S3(.5,.9,arm[m])*S3(.0,.035,tt[m]);q=q.copy();q[m]+=(np.outer(a[m],x)+np.outer(b[m],y))*((np.maximum(want,r[m])/np.maximum(r[m],1e-6)-1)*k)[:,None]
    return q
def settle(q,t,A,k,rings,b,bt,edge,tube,c,arm):
    """what the simulation leaves to do: small creases go, the long folds lean over instead of falling straight down, hems lie flat"""
    q=soft(q,A,.5,3)
    # it does not puff out further than the straight tube it was
    zc=.02;ang=lambda p:np.arctan2(p[:,0],p[:,2]-zc);low_=(tube[:,1]<1.29*k)&(np.hypot(tube[:,0],tube[:,2]-zc)<.235);p=tube[low_];tree=cKDTree(np.c_[ang(p)*.15,p[:,1]]);d,i=tree.query(np.c_[ang(q)*.15,q[:,1]],k=4);most=np.hypot(p[i][...,0],p[i][...,2]-zc).mean(1)+.002;r=np.hypot(q[:,0],q[:,2]-zc);on=(q[:,1]<1.25*k)&(r<.26);f=np.where(on&(r>most),(most+(r-most)*.15)/np.maximum(r,1e-6),1);q=np.c_[q[:,0]*f,q[:,1],zc+(q[:,2]-zc)*f];q=soft(q,A,.5,3)
    near=(np.maximum(np.maximum(S3(.075,.03,edge),S3(1.35*k if k>.95 else 1.27*k,1.42*k,q[:,1])*.9),S3(.165*k,.21*k,np.abs(q[:,0]))*.95*(q[:,1]>1.2*k))*S3(.0,.012,edge))[:,None]
    q=q+(soft(q,A,.5,70)-q)*near      # the shoulders are smooth
    q=sleeves(q,A,c,arm)
    # the depth of the folds, for every direction and height, moved round him the more the lower it is
    zc=.02;low,top=q[:,1].min(),1.27*k;m=(q[:,1]<top+.03)&(np.hypot(q[:,0],q[:,2]-zc)<.235);p=q[m];u=np.arctan2(p[:,0],p[:,2]-zc);r=np.hypot(p[:,0],p[:,2]-zc);Y=np.arange(low-.01,top+.05,.008);g=np.zeros((len(Y),120));n=g.copy()
    iy,iu=((p[:,1]-Y[0])/.008).clip(0,len(Y)-1.001),((u+np.pi)/(2*np.pi)*120)%120
    np.add.at(g,(iy.astype(int),iu.astype(int)%120),r);np.add.at(n,(iy.astype(int),iu.astype(int)%120),1);bl=lambda x,s:gaussian_filter(x,s,mode=('nearest','wrap'));g=bl(g,.8)/np.maximum(bl(n,.8),1e-6);base=bl(g,(3,9));o=(g-base)*DEEP
    def at(H,uu):
        i,j,a,b=iy.astype(int),np.floor(uu).astype(int),iy%1,uu%1;return (H[i,j%120]*(1-b)+H[i,(j+1)%120]*b)*(1-a)+(H[i+1,j%120]*(1-b)+H[i+1,(j+1)%120]*b)*a
    turn=LEAN*S3(top,low,p[:,1])**.8;d=(at(o,(iu-.5-turn/360*120)%120)-at(o/DEEP,(iu-.5)%120))*S3(top,top-.05,p[:,1]);q[m]=p+np.c_[np.sin(u),0*u,np.cos(u)]*d[:,None];q=soft(q,A,.5,1)
    away=(S3(.012,.05,edge)*(1 if k>.95 else S3(1.38*k,1.30*k,q[:,1])))[:,None]      # the body of the women has a step at the neckline of the old shirt
    for _ in range(6):q=q+outside(q,b,bt,.005)*away
    for r in rings:      # the hem of the shirt level, those of the sleeves in one plane
        p=q[r];g_=lambda y:gaussian_filter1d(y,6,axis=0,mode='wrap');x=g_(p);x=x+.8*(x-g_(x));o=outside(x,b,bt,.006);x=x+g_(o)*1.6;m=x.mean(0);ax=np.linalg.svd(x-m,full_matrices=False)[2][2];x=x-np.outer((x-m)@ax*.75,ax);d,i=cKDTree(p).query(q);q=q+(x-p)[i]*S3(.07,.0,d)[:,None]
        near=S3(.03,.0,d)[:,None]
        for _ in range(6):q=q+(A@q-q)*.5*near*(d>0)[:,None]
    for _ in range(3):
        o=outside(q,b,bt,.0035)*away;q=q+.5*o+.5*(A@o)
    # the shoulders and the sleeves are calm
    x,y=np.abs(q[:,0]),q[:,1];hem=np.min([cKDTree(q[r]).query(q)[0] for r in rings],0);m=np.maximum(S3(1.38*k,1.43*k,y)*S3(.004,.02,edge),S3(.3,.7,arm)*S3(.004,.03,hem));q=q+(soft(q,A,.5,60)-q)*m[:,None]
    # so is the front. How far it stands out is smoothed over a grid, as the size of the triangles differs too much. The folds are at the sides and behind
    q=calm(q,tube,k);r=np.hypot(q[:,0],q[:,2]-zc);u=np.arctan2(q[:,0],q[:,2]-zc);m=np.nonzero((np.abs(u)<1.9)&(r<.26)&(q[:,1]<1.46*k)&(arm<.5))[0];Y=np.arange(low-.03,1.50*k,.006);g=np.zeros((len(Y),180));n=g.copy();iy,iu=((q[m,1]-Y[0])/.006).clip(0,len(Y)-1.001),(u[m]+np.pi)/(2*np.pi)*180;c_=(np.round(iy).astype(int),np.round(iu).astype(int)%180);np.add.at(g,c_,r[m]);np.add.at(n,c_,1)
    have=n>0;g=np.where(have,g/np.maximum(n,1),0);g=bl(g,(2.6,3.2))/np.maximum(bl(have*1.,(2.6,3.2)),1e-6);i,j,a,b_=iy.astype(int),np.floor(iu).astype(int),iy%1,iu%1;want=(g[i,j%180]*(1-b_)+g[i,(j+1)%180]*b_)*(1-a)+(g[i+1,j%180]*(1-b_)+g[i+1,(j+1)%180]*b_)*a
    m2=S3(1.55,.95,np.abs(u[m]))*S3(low+.004,low+.04,q[m,1])*S3(1.44*k,1.36*k,q[m,1])*S3(.012,.03,edge[m])*S3(.5,.1,arm[m]);q[m]+=np.c_[np.sin(u[m]),0*m,np.cos(u[m])]*((want-r[m])*m2)[:,None]
    return q
LEAN,DEEP=38,1.5      # degrees, and how much deeper the folds get
if __name__=='__main__':
    only=sys.argv[2:];store={}
    for name,cases in CUTS.items():
        for CASE,(shape,*ease) in cases.items():
            if only and name not in only:continue
            c,q,t,w,M,b,bt,low,R,A=cut(name,shape,ease);k=c.HEAD['neck'][1]/1.5306;d=os.environ.get('TMPD') or tempfile.mkdtemp();f=d+'/%s%s'%(name,CASE)
            pin=S3(.030,.008,cKDTree(q[R['neck']]).query(q)[0]);np.savez(f+'_in.npz',q=q,t=t,b=b,bt=bt,low=low,pin=pin,k=k)
            if not (os.environ.get('KEEP') and os.path.exists(f+'_out.npz')):
                r=subprocess.run([sys.argv[1],'-b','--factory-startup','-P',HERE+'/drape_blender.py','--',f+'_in.npz',f+'_out.npz'],capture_output=True,text=True)
                if 'took' not in r.stdout:raise SystemExit(r.stdout[-800:]+r.stderr[-800:])
            q0=shirt(c)[0];dist=lambda x:cKDTree(q0[x]).query(q0)[0];hems=np.concatenate([R['hem'],R['cuffs']]);x=settle(np.load(f+'_out.npz')['q'],t,A,k,[R['hem']]+R['sleeves'],low,bt,cKDTree(q[R['neck']]).query(q)[0],q,c,soft(w[:,[i for i,b_ in enumerate(c.BN) if b_[:4] in ARM[1:]]].sum(1)[:,None],A,.5,4)[:,0]);np.savez(f+'_done.npz',q=x)
            MM=np.tensordot(w,hanging(c,DOWN),1);rest=np.einsum('nij,nj->ni',np.linalg.inv(MM[:,:3,:3]),x-MM[:,:3,3]);print(name,CASE,len(q),'hung',flush=True)
            if CASE=='':store[name+'_p'],store[name+'_joints'],store[name+'_bones'],store[name+'_t'],store[name+'_w'],store[name+'_neck'],store[name+'_hems']=np.einsum('nij,nj->ni',np.linalg.inv(M[:,:3,:3]),q-M[:,:3,3]).astype(np.float32),np.array([c.HEAD[b] for b in c.BN]),np.array(c.BN),t.astype(np.uint16),np.round(w*255).astype(np.uint8),dist(R['neck']).astype(np.float16),dist(hems).astype(np.float16)
            store[name+'_q'+CASE]=np.round(rest*20000).astype(np.int16)
    np.savez_compressed(HERE+('/tees_%s.npz'%only[0] if only else '/tees.npz'),**store)
