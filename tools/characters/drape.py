"""Sews T-shirts and hangs them on the coaches and the referee: python drape.py. Writes tees.npz, which shirts.py puts into the models.
Made the way a real one is: a flat pattern of front, back and two set-in sleeves, cut to fit an athletic man (or woman) the way
T-shirts fit in GTA VI, sewn together round the body and left to hang. The cloth is points held at the distances they have in the pattern."""
import json,os,struct,sys
import numpy as np
from scipy.spatial import cKDTree,Delaunay
from scipy.spatial.transform import Rotation as Ro
from scipy.sparse import coo_matrix,diags
HERE=os.path.dirname(os.path.abspath(__file__));CHAR=os.environ.get('CHAR',HERE+'/../../assets/characters')+'/'
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1));nz=lambda a:a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-12)
class Model:
    def __init__(s,name):
        b=open(CHAR+name+'.glb','rb').read();n=struct.unpack('<I',b[12:16])[0];s.G=json.loads(b[20:20+n]);s.B=b[28+n:];s.BN=[] if 'skin_body0' not in s.G.get('extras',{}).get('skin',{}) else sys.exit('drape.py needs the models as stand.py leaves them, before shirts.py');s.BN=[s.G['nodes'][i]['name'] for i in s.G['skins'][0]['joints']]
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
ARM=('clav','uarm','farm','hand','thum','inde','midd','ring','pink')
DOWN=15      # how far the arms stand out when the shirt has settled, in degrees
def hanging(m,out):
    """standing straight, arms at the sides, that many degrees out"""
    B=m.pose('stand',1.);c=np.linalg.inv(B[m.BN.index('chest')]);B=np.array([c@b if n[:4] in ARM else np.eye(4) for n,b in zip(m.BN,B)])
    for s,g in(('_l',1),('_r',-1)):
        o=(B[m.BN.index('uarm'+s)]@np.r_[m.HEAD['uarm'+s],1])[:3];e=(B[m.BN.index('farm'+s)]@np.r_[m.HEAD['farm'+s],1])[:3];now=np.degrees(np.arctan2((e-o)[0]*g,-(e-o)[1]));T=np.eye(4);T[:3,:3]=Ro.from_euler('z',g*(out-now),degrees=True).as_matrix();T[:3,3]=o-T[:3,:3]@o
        for i,n in enumerate(m.BN):
            if n.endswith(s) and n[:4] in ARM[1:]:B[i]=T@B[i]
    return B

# ---- the pattern, in metres. Right half; y runs down from the point where the shoulder meets the collar
MAN=dict(neck=(.068,.078,.016),tip=(.182,.046),arm=(.268,.240),waist=(.254,.44),hem=(.250,.655),cap=.120,under=.095,cuff=.186,out=58)
WOMAN=dict(neck=(.066,.082,.018),tip=(.150,.034),arm=(.238,.200),waist=(.204,.37),hem=(.230,.575),cap=.100,under=.075,cuff=.176,out=66)
STEP=.0085
def bez(a,b,c,d,n=200):t=np.linspace(0,1,n)[:,None];return (1-t)**3*np.array(a)+3*(1-t)**2*t*np.array(b)+3*(1-t)*t*t*np.array(c)+t**3*np.array(d)
def even(p,n):
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];t=np.linspace(0,s[-1],n+1);return np.c_[np.interp(t,s,p[:,0]),np.interp(t,s,p[:,1])],s[-1]
def fill(edge):
    """triangles all of one size in half a piece whose middle is x=0. The points on the edge stay where they are"""
    from skimage.measure import points_in_poly
    inside=lambda q:points_in_poly(q,edge);lo,hi=edge.min(0),edge.max(0);g=[(x+(j%2)*STEP/2,y) for j,y in enumerate(np.arange(lo[1],hi[1],STEP*.866)) for x in np.arange(STEP*.5,hi[0],STEP)];g=np.array(g);g=g[inside(g)];g=g[(cKDTree(edge).query(g)[0]>STEP*.62)];p=np.concatenate([edge,g]);n=len(edge)
    for _ in range(40):
        t=Delaunay(p).simplices;t=t[inside(p[t].mean(1))];A=lap(t,len(p));q=A@p;p[n:]+=.6*(q-p)[n:]
    t=Delaunay(p).simplices;t=t[inside(p[t].mean(1))];u,v=p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]];a=u[:,0]*v[:,1]-u[:,1]*v[:,0];t=t[np.abs(a)>1e-9];a=a[np.abs(a)>1e-9];t[a<0]=t[a<0][:,::-1];return p,t
def whole(p,t):
    """a half piece and its mirror image. Also which point each one mirrors"""
    mid=np.abs(p[:,0])<1e-7;n=len(p);o=np.full(n,-1);o[~mid]=n+np.arange((~mid).sum());o[mid]=np.nonzero(mid)[0];q=np.concatenate([p,p[~mid]*[-1,1]]);m=np.r_[o,np.nonzero(~mid)[0]];return q,np.concatenate([t,o[t][:,::-1]]),m
def pattern(C):
    """returns flat places, piece of every triangle corner, triangles with the seams sewn, and marks"""
    n_=C['neck'];N=(n_[0],0.);T=C['tip'];U=C['arm'];count=lambda p:max(2,int(round(even(p,1)[1]/STEP)));edges={}
    hole=bez(T,(T[0]-.006,T[1]+(U[1]-T[1])*.50),(T[0]+.002,U[1]-.004),U);side=np.concatenate([bez(U,(U[0]-.004,U[1]+.07),(C['waist'][0],C['waist'][1]-.07),C['waist'])[:-1],bez(C['waist'],(C['waist'][0],C['waist'][1]+.07),(C['hem'][0]-.003,C['hem'][1]-.07),C['hem'])])
    kh,ks,kt=count(hole),count(side),count(np.array([N,T]));H,Hl=even(hole,kh);D,_=even(side,ks);Tp,_=even(np.array([N,T],float),kt);w=C['hem'][0];kb=count(np.array([[0,0],[w,0]]));B,_=even(np.array([[w,C['hem'][1]],[0,C['hem'][1]+.004]]),kb);pieces=[]
    kn=int(round(even(bez((0,n_[1]),(n_[0]*.62,n_[1]),(n_[0]*.98,n_[1]*.60),N),1)[1]/STEP))
    for deep in(n_[1],n_[2]):
        ne=bez((0,deep),(n_[0]*(.62 if deep>.05 else .75),deep),(n_[0]*.98,deep*(.60 if deep>.05 else .55)),N);L,_=even(ne,kn if deep>.05 else max(4,count(ne)));mid,_=even(np.array([[0,C['hem'][1]+.004],[0,deep]]),count(np.array([[0,C['hem'][1]],[0,deep]])));edge=np.concatenate([L[:-1],Tp[:-1],H[:-1],D[:-1],B[:-1],mid[:-1]]);p,t=fill(edge);k=np.cumsum([0,len(L)-1,len(Tp)-1,len(H)-1,len(D)-1,len(B)-1]);pieces.append(dict(p=p,t=t,neck=np.arange(k[0],k[1]+1),top=np.arange(k[1],k[2]+1),hole=np.arange(k[2],k[3]+1),side=np.arange(k[3],k[4]+1),hem=np.arange(k[4],k[5]+1)))
    # half a sleeve: its cap is as long as the hole it is sewn into
    b=.18
    for _ in range(60):cap=bez((0,0),(b*.42,0),(b*.50,C['cap']),(b,C['cap']));b+=(Hl*1.0-even(cap,1)[1])*.6
    K,_=even(cap,kh);un=np.array([[b,C['cap']],[C['cuff'],C['cap']+C['under']]]);Un,_=even(un,count(un));cu=np.array([[C['cuff'],C['cap']+C['under']],[0,C['cap']+C['under']+.004]]);Cu,_=even(cu,count(cu));mi=np.array([[0,C['cap']+C['under']+.004],[0,0]]);Mi,_=even(mi,count(mi));p,t=fill(np.concatenate([K[:-1],Un[:-1],Cu[:-1],Mi[:-1]]));k=np.cumsum([0,len(K)-1,len(Un)-1,len(Cu)-1]);sl=dict(p=p,t=t,cap=np.arange(k[0],k[1]+1),under=np.arange(k[1],k[2]+1),cuff=np.arange(k[2],k[3]+1));sl['cuff']=sl['cuff']
    # every piece whole, then sewn: equal numbers are one point
    flat,tri,piece,marks,mir,base=[],[],[],{},[],0;ids=[];at=[]
    for name,d in(('front',pieces[0]),('back',pieces[1]),('left',sl),('right',sl)):
        q,t,m=whole(d['p'],d['t']);t=t[:,::-1] if name in('front','right') else t;flat.append(q);tri.append(t+base);piece.append(np.full(len(q),len(at)));at.append((base,m,d));base+=len(q)
    glue=[];other=lambda i,which:at[i][0]+at[i][1][at[i][2][which]];same=lambda i,which:at[i][0]+at[i][2][which]
    for f in(same,other):glue+=[np.c_[f(0,'top'),f(1,'top')],np.c_[f(0,'side'),f(1,'side')]]
    # the left sleeve (x>0) has its front half at x>0 of the piece, and so has the right one; seen from the shoulder
    for i,f in((2,same),(3,other)):glue+=[np.c_[f(0,'hole'),same(i,'cap')],np.c_[f(1,'hole'),other(i,'cap')],np.c_[same(i,'under'),other(i,'under')]]
    from scipy.sparse.csgraph import connected_components
    g=np.concatenate(glue);_,lab=connected_components(coo_matrix((np.ones(len(g)),(g[:,0],g[:,1])),shape=(base,)*2));flat,tri,piece=np.concatenate(flat),np.concatenate(tri),np.concatenate(piece)
    M=np.concatenate([a+m for a,m,_ in at]);l,r=at[2][0],at[3][0];n=r-l;M[l:l+n]=np.arange(r,r+n);M[r:]=np.arange(l,l+n)      # one sleeve mirrors the other
    ring=lambda *w:np.unique(lab[np.concatenate(w)]);marks=dict(neck=ring(same(0,'neck'),other(0,'neck'),same(1,'neck'),other(1,'neck')),hem=ring(same(0,'hem'),other(0,'hem'),same(1,'hem'),other(1,'hem')),cuffs=ring(*[f(i,'cuff') for i in(2,3) for f in(same,other)]),holes=ring(*[f(0,'hole') for f in(same,other)]),line=ring(same(0,'top'),other(0,'top'),same(0,'side'),other(0,'side')))
    mirror=np.zeros(lab.max()+1,int);mirror[lab]=lab[M];return flat,tri,piece,lab,marks,mirror
# ---- who wears it
def person(name):
    """what the cloth touches, for any angle of the arms: a list of (points, triangles, only for the sleeves or not)"""
    c=Model(name);k=c.HEAD['neck'][1]/1.5306;u,e=c.HEAD['uarm_l'],c.HEAD['farm_l']
    pq,pt,_,_=c.part('pants');m=pq[pt].mean(1)[:,1]>c.HEAD['hips'][1]-.16;pt=pt[m];hip=(pq,pt)
    if name=='crew_m':
        f=Model('fighter');q,t,w,_=f.part('skin_body');t=t[(q[t].mean(1)[:,1]>.96)|(np.abs(q[t].mean(1)[:,0])>.24)];w=w@np.eye(len(f.BN))[:,[f.BN.index(b) for b in c.BN]]
        pose=lambda out:bent(q,w,hanging(c,out))[0];limb=w[:,[i for i,b in enumerate(c.BN) if b[:4] in ARM[1:]]].sum(1)
    else:
        R=np.load(HERE+'/athlete_f.npz');v=R['v'].astype(float)/20000.;t=R['f'].astype(int);q=v*[u[0]/.158,.942,.960]+[0,.046,.004]      # shoulders on shoulders, hips on hips
        J=np.array([u[0],u[1],q[(np.abs(np.abs(q[:,0])-u[0])<.02)&(np.abs(q[:,1]-u[1])<.03),2].mean()]);g=np.where(q[:,0]>0,1,-1);p=q*np.c_[g,g*0+1,g*0+1];d=nz(np.array([.42,-.95,.05]));al=(p-J)@d;A=lap(t,len(q));from_=int(np.argmax(p[:,0]))
        from scipy.sparse.csgraph import connected_components
        for cut in np.arange(.04,.16,.004):      # the arm is what hangs on the hand once the shoulder is cut through, below the armpit
            on=al>cut;m=on[t].all(1);_,l=connected_components(coo_matrix((np.ones(3*m.sum()),(np.r_[t[m][:,0],t[m][:,1],t[m][:,2]],np.r_[t[m][:,1],t[m][:,2],t[m][:,0]])),shape=(len(q),)*2),False);one=l==l[from_]
            if one[(np.abs(q[:,0])<.03)].sum()==0 and p[one&(al<cut+.02),0].min()>.10:break
        one=one|(l==l[int(np.argmin(np.where(q[:,0]*q[from_,0]<0,-p[:,0],9)))]);arm=np.where(one,1.,0.);arm=soft(arm[:,None],A,.5,90)[:,0];q=q+normals(q,t)*(.006*arm)[:,None];p=q*np.c_[g,g*0+1,g*0+1];t=t[q[t].mean(1)[:,1]>.80*k]
        limb=arm
        own,ot,ow,_=c.part('skin_body');lw=ow[:,[i for i,b in enumerate(c.BN) if b[:4] in ARM[1:]]].sum(1);ot=ot[(lw[ot].min(1)>.6)&(np.abs(own[ot].mean(1)[:,0])>u[0]+.02)]      # her own arms, for the sleeves
        def pose(out):
            a=np.radians(out-24)*arm;x,y=p[:,0]-J[0],p[:,1]-J[1];return np.c_[(x*np.cos(a)-y*np.sin(a)+J[0])*g,x*np.sin(a)+y*np.cos(a)+J[1],q[:,2]]
    # hips and trousers as one smooth barrel, or the cloth catches on the waistband. Trousers are taken in at the top where they stand off his waist
    from scipy.ndimage import gaussian_filter,maximum_filter
    zc=.02;hy=c.HEAD['hips'][1];lo,hi=hy-.15,hy+.16;Y=np.arange(lo,hi+.03,.007);x0=pose(DOWN);u0=np.unique(t);body_=x0[u0];body_=body_[np.abs(body_[:,0])<np.interp(body_[:,1],[hy-.05,hy+.02],[.21,.18])]
    def radius(v):
        v=v[(v[:,1]>lo-.02)&(v[:,1]<Y[-1]+.02)];g=np.zeros((len(Y),96));np.maximum.at(g,(((v[:,1]-lo)/.007).round().astype(int).clip(0,len(Y)-1),((np.arctan2(v[:,0],v[:,2]-zc)+np.pi)/(2*np.pi)*96).astype(int)%96),np.hypot(v[:,0],v[:,2]-zc))
        for _ in range(4):g=np.where(g==0,maximum_filter(g,(3,5),mode=('nearest','wrap')),g)
        return g
    skin,cloth=radius(body_),radius(pq);far=np.maximum(skin,np.where(Y[:,None]>hy+.055,np.minimum(cloth,skin+.002+.03*S3(hy+.10,hy+.055,Y)[:,None]),cloth) if name=='crew_m' else np.minimum(cloth,skin+.006+.08*S3(hy+.04,hy-.06,Y)[:,None]));far=gaussian_filter(far,(4,3),mode=('nearest','wrap'))
    th=(np.arange(96)+.5)/96*2*np.pi-np.pi;ring=np.stack([np.sin(th)*far,np.repeat(Y[:,None],96,1),zc+np.cos(th)*far],-1).reshape(-1,3);g_=np.arange(len(Y)*96).reshape(-1,96);A_,B_,C_,D_=g_[:-1],np.roll(g_,-1,1)[:-1],g_[1:],np.roll(g_,-1,1)[1:];hip=(ring,np.concatenate([np.stack([A_,B_,D_],-1).reshape(-1,3),np.stack([A_,D_,C_],-1).reshape(-1,3)]))
    m=x0[t].mean(1);t=t[(m[:,1]>hi-.05)|(np.abs(m[:,0])>np.interp(m[:,1],[hy-.05,hy+.02],[.21,.18]))]
    def at(out):
        x=pose(out);B=hanging(c,out);a=(B[c.BN.index('uarm_l')]@np.r_[u,1])[:3];b=(B[c.BN.index('farm_l')]@np.r_[e,1])[:3];ax=nz(b-a);p=np.c_[np.abs(x[:,0]),x[:,1:]];far=((p-a)@ax>.085)&(limb>.6);torso=t[~far[t].all(1)];return [(x,torso,False),(x,t,True),(hip[0],hip[1],None)]+([(bent(own,ow,B)[0],ot,'arm')] if name=='crew_f' else []),a,ax
    return c,k,at
def colours(c,n):
    """sorts constraints into groups that share no point, so that each group can be solved at once"""
    used=[set() for _ in range(n)];o=np.zeros(len(c),int)
    for i,row in enumerate(c.tolist()):
        k=0;s=[used[p] for p in row]
        while any(k in u for u in s):k+=1
        o[i]=k
        for u in s:u.add(k)
    return [np.nonzero(o==k)[0] for k in range(o.max()+1)]
def springs(flat,tri,T):
    """how far apart points are in the pattern: along the edges, and across them, which keeps the cloth from creasing"""
    from collections import defaultdict
    L=defaultdict(list);O=defaultdict(list)
    for a,b in zip(tri.tolist(),T.tolist()):
        for i in range(3):
            k=(b[i],b[(i+1)%3]);k=k if k[0]<k[1] else k[::-1];L[k].append(np.hypot(*(flat[a[i]]-flat[a[(i+1)%3]])));O[k].append(b[(i+2)%3])
    e=np.array(list(L));l=np.array([np.mean(x) for x in L.values()]);len_=dict(zip(L,l));get=lambda a,b:len_[(a,b) if a<b else (b,a)];B,R=[],[]
    for (a,b),o in O.items():
        if len(o)<2 or o[0]==o[1]:continue
        d=get(a,b);p=[]
        for s,c in zip((1,-1),o):x=(get(a,c)**2-get(b,c)**2+d*d)/(2*d);p.append((x,s*np.sqrt(max(get(a,c)**2-x*x,0))))
        B.append(o);R.append(np.hypot(p[0][0]-p[1][0],p[0][1]-p[1][1]))
    return e,l,np.array(B),np.array(R)
def dress(name,C,log=print):
    """puts the pieces round him, sews them, and lets the shirt hang"""
    c,k,at=person(name);flat,tri,piece,lab,marks,mirror=pattern(C);T=lab[tri];n=lab.max()+1;e,l,b,r=springs(flat,tri,T);top=c.HEAD['neck'][1]+C.get('up',.004)
    # where the pieces start
    OUT=C['out'];world,J,ax=at(OUT);X=np.zeros((len(flat),3));x,y=flat.T
    f=piece<2;half=C['arm'][0];ang=np.clip(x/half,-1.05,1.05)*np.pi/2;line=np.interp(np.abs(x),[0,C['neck'][0],C['tip'][0]],[-.0,0,C['tip'][1]]);open_=np.sqrt(np.clip((y-line)/.13,0,1));wide=1+S3(.20,.42,y)*.22;X[f]=np.c_[np.sin(ang)*half*.98*wide,top-y,np.cos(ang)*.215*wide*open_*np.where(piece==0,1,-1)+.03][f]
    for p,g in((2,1),(3,-1)):
        m=piece==p;s=np.array([g,1,1]);up=nz(np.array([ax[1],-ax[0],0])*-1);up*=np.sign(up[1]);b_=np.abs(x[m]).max();a=x[m]/b_*np.pi;R=.100;X[m]=((J+up*.0)+np.outer(y[m]-.02,ax)+np.outer(np.cos(a)*R,up)+np.outer(np.sin(a)*R,[0,0,1.]))*s
    q=np.stack([np.bincount(lab,X[:,i],n) for i in range(3)],1)/np.bincount(lab,minlength=n)[:,None];sleeve=np.zeros(n,bool);sleeve[lab[piece>1]]=True;hole=np.zeros(n,bool);hole[marks['holes']]=True
    # the collar is a band that is a little short, so it lies close
    nk=np.zeros(n,bool);nk[marks['neck']]=True;both=nk[e].all(1);l=np.where(both,l*C.get('snug',.86),l)
    ge,gb=colours(e,n),colours(b,n);ei=[(e[g][:,0],e[g][:,1],l[g][:,None]) for g in ge];bi=[(b[g][:,0],b[g][:,1],r[g][:,None]) for g in gb]
    def solid(w):
        o=[]
        for v,t,who in w:u,i=np.unique(t,return_inverse=True);v=v[u];t=i.reshape(-1,3);rim=np.zeros(len(v),bool);rim[np.concatenate([[0]]+loops(t)).astype(int)]=who=='arm';o.append((cKDTree(v),v,normals(v,t),rim,np.ones(n,bool) if who is None else sleeve&~hole if who=='arm' else sleeve if who else ~sleeve|hole))
        return o
    smooth=np.where(sleeve,.5,1.);smooth[q[:,1]>top-.10]=.35;smooth[hole]=.35;body=solid(world);dt=1/240.;v=np.zeros_like(q);S_=1100;GAP=.0035
    for s in range(S_):
        z=s/S_
        if .22<z<.60 and s%5==0:body=solid(at(OUT+(DOWN-OUT)*S3(.22,.58,z))[0])
        old=q;v[:,1]-=9.8*dt*np.interp(z,[0,.12,.2],[.0,.1,1]);v*=np.interp(z,[0,.2,.6,1],[.90,.97,.985,.95]);far=np.linalg.norm(v,axis=1,keepdims=True);v*=np.minimum(1,2.5/np.maximum(far,1e-9));q=q+v*dt
        for it in range(7):
            for i,j,L in ei:
                d=q[j]-q[i];m=np.linalg.norm(d,axis=1,keepdims=True);d*=.5*(1-L/np.maximum(m,1e-9))*.95;q[i]+=d;q[j]-=d
            if it%2==0:
                for i,j,L in bi:
                    d=q[j]-q[i];m=np.linalg.norm(d,axis=1,keepdims=True);d*=.5*np.minimum(1-L/np.maximum(m,1e-9),0)*BEND;q[i]+=d;q[j]-=d
            if it in(3,6):
                for tree,p,pn,rim,who in body:
                    w=np.nonzero(who)[0];d,i=tree.query(q[w],k=3,distance_upper_bound=.07,workers=-1);ok=np.isfinite(d[:,2]);w=w[ok];i=i[ok];ok=~rim[i].any(1);w=w[ok];i=i[ok];nn=nz(pn[i].mean(1));h=((q[w]-p[i].mean(1))*nn).sum(1);u=h<GAP;w,nn,h=w[u],nn[u],GAP-h[u];q[w]+=nn*h[:,None]
                    mv=q[w]-old[w];mu=FRICTION*smooth[w];tn=mv-nn*(mv*nn).sum(1,keepdims=True);m=np.linalg.norm(tn,axis=1);q[w]-=tn*np.minimum(1,(mu*h+2e-5)/np.maximum(m,1e-9))[:,None]
        v=(q-old)/dt
        if s%200==199:m=np.linalg.norm(q[e[:,0]]-q[e[:,1]],axis=1)/l;log(name,s+1,'speed %.3f'%np.linalg.norm(v,axis=1).mean(),'stretch',np.percentile(m,[5,50,95,99]).round(3),flush=True)
    return dict(q=q,T=T,flat=flat,piece=piece,lab=lab,marks=marks,mirror=mirror,c=c,at=at,e=e,l=l)
BEND,FRICTION=.10,.90      # how stiff the cloth is, and how much it clings
def finish(D,name):
    """the hanging shirt back in the resting pose, with bones, the shapes of heavier and leaner people, and what the shader needs to know"""
    from scipy.sparse.csgraph import dijkstra
    c,q,T,lab,piece,flat,marks=D['c'],D['q'],D['T'],D['lab'],D['piece'],D['flat'],D['marks'];n=len(q);A=lap(T,n);k=c.HEAD['neck'][1]/1.5306
    # puckers along the seams of the sleeves go, folds stay
    e,l=D['e'],D['l'];W=coo_matrix((l,(e[:,0],e[:,1])),shape=(n,n)).tocsr();far=lambda s:dijkstra(W,False,s,min_only=True);hole=far(marks['holes']);near=S3(.035,.0,hole)[:,None]*S3(1.36*k,1.42*k,q[:,1])[:,None]
    for _ in range(25):q=q+(A@q-q)*.5*near
    tip=q[marks['holes']][:,1];tips=q[marks['holes']][tip>tip.max()-.004];d=cKDTree(np.concatenate([tips,tips*[-1,1,1]])).query(q)[0];near=S3(.075,.015,d)[:,None]*(far(marks['neck'])>.022)[:,None]      # the corner of the shoulder is round
    for _ in range(60):q=q+(A@q-q)*.5*near
    from scipy.ndimage import gaussian_filter1d
    for r in loops(T):      # even hems
        x=gaussian_filter1d(q[r],5 if q[r][:,1].mean()>1.1*k else 3,axis=0,mode='wrap');d,i=cKDTree(q[r]).query(q);q=q+(x-q[r])[i]*S3(.05,.0,d)[:,None]
        if q[r][:,1].mean()<1.1*k:y=q[r][:,1];d,i=cKDTree(q[r]).query(q);q[:,1]+=((y.mean()-y)*.65)[i]*S3(.12,.0,d)
    q=soft(q,A,.5,2);fx=np.full(n,9.);np.minimum.at(fx,lab,np.where(piece<2,np.abs(flat[:,0]),9));mm=(S3(.03,.0,fx)*S3(.01,.05,far(marks['neck']))*S3(.01,.05,far(marks['hem'])))[:,None]
    for _ in range(14):q=q+(A@q-q)*.5*mm      # no crease where the halves of the pattern meet
    for v,t,who in D['at'](DOWN)[0]:
        for _ in range(4):u,i=np.unique(t,return_inverse=True);x=v[u];nn=normals(x,i.reshape(-1,3));d,i=cKDTree(x).query(q,k=3);m=nz(nn[i].mean(1));h=((q-x[i].mean(1))*m).sum(1);q=q+m*(np.clip(.003-h,0,.02)*(d[:,0]<.04)*(np.ones(n) if who is None else (np.isin(np.arange(n),lab[piece>1]) if who else ~np.isin(np.arange(n),lab[piece>1]))))[:,None]*.6
    B=hanging(c,DOWN)
    # the collar lies on the skin of the neck that the player sees, which is not quite that of the sculpt
    v,t,w,_=c.part('skin_body');v=bent(v,w,B)[0];m=v[t].mean(1);t=t[(np.abs(m[:,0])<.14*k)&(m[:,1]>1.40*k)&(m[:,1]<1.57*k)];rim=np.zeros(len(v),bool);rim[np.concatenate([[0]]+loops(t)).astype(int)]=True;u,i=np.unique(t,return_inverse=True);x,nn,rim=v[u],normals(v[u],i.reshape(-1,3)),rim[u];by=S3(.026,.008,far(marks['neck']))
    for _ in range(12):d,i=cKDTree(x).query(q,k=3);m=nz(nn[i].mean(1));h=((q-x[i].mean(1))*m).sum(1);o=m*(np.clip(.0035-h,0,.02)*(d[:,0]<.03)*~rim[i].any(1)*by)[:,None];q=q+.4*o+.8*soft(o,A,.5,6)
    # bones: those of the body next to it. Sleeves follow the arm, the rest does not
    m,part=(Model('fighter'),'skin_body') if name=='crew_m' else (c,'shirt');v,t,w,_=m.part(part);own=c.part('skin_body');grown=lambda s:m.part(part,s)[0]-v
    if name=='crew_f':      # the old shirt knows how her body moves, her skin how the arms do
        v0,n0=v,len(v);grown=lambda s:np.concatenate([m.part(part,s)[0]-v0,c.part('skin_body',s)[0]-own[0]]);v,w=np.concatenate([v,own[0]]),np.concatenate([w,own[2]])
    w=w@np.eye(len(m.BN))[:,[m.BN.index(b) for b in c.BN]];p=bent(v,w,hanging(m,DOWN))[0];arm=w[:,[i for i,b in enumerate(c.BN) if b[:4] in ARM[1:]]].sum(1);sleeve=np.zeros(n,bool);sleeve[lab[piece>1]]=True;full=np.zeros((n,len(c.BN)));heavy=dict(heavy=np.zeros((n,3)),lean=np.zeros((n,3)))
    for who,use in((sleeve,np.ones(len(p),bool)),(~sleeve,arm<.5)):
        i0=np.nonzero(use)[0];d,i=cKDTree(p[use]).query(q[who],k=12);g=1/(d+.004)**2;g/=g.sum(1,keepdims=True);full[who]=(w[i0[i]]*g[...,None]).sum(1)
        for s in heavy:heavy[s][who]=(grown(s)[i0[i]]*g[...,None]).sum(1)
    full=soft(full,A,.5,14);v,_,pw,_=c.part('pants');d,i=cKDTree(v).query(q,k=12);g=1/(d+.004)**2;g/=g.sum(1,keepdims=True);hy=c.HEAD['hips'][1]
    k_=S3(.05,-.05,q[:,1]-hy)[:,None];legs=soft(full+((pw[i]*g[...,None]).sum(1)-full)*k_,A,.5,40);full=full+(legs-full)*S3(.10,.03,q[:,1]-hy)[:,None]      # over the hips the hem goes with the trousers, or a lifted thigh comes through it
    full/=full.sum(1,keepdims=True);M=np.tensordot(full,B,1);rest=np.einsum('nij,nj->ni',np.linalg.inv(M[:,:3,:3]),q-M[:,:3,3])
    mean=lambda x:np.bincount(lab,x,n)/np.bincount(lab,minlength=n);side=np.where(piece==0,1,np.where(piece==1,-1,np.clip(flat[:,0]/.05,-1,1)));top=c.HEAD['neck'][1];mid=np.unique(lab[(piece>1)&(np.abs(flat[:,0])<1e-7)]);out={}
    out['joints'],out['bones'],out['t'],out['w']=np.array([c.HEAD[b] for b in c.BN]),np.array(c.BN),T.astype(np.uint16),np.round(full*255).astype(np.uint8);out['q'],out['mirror']=np.round(rest*20000).astype(np.int16),D['mirror'].astype(np.uint16)
    for s in heavy:out[s]=np.round(soft(heavy[s],A,.5,30)*20000).astype(np.int16)
    # far from the collar, from a hem, from the seam of a sleeve, from the line over the shoulder and down the side; where on the pattern; the way round the neck
    for a,s in(('neck',marks['neck']),('hems',np.concatenate([marks['hem'],marks['cuffs']])),('hole',marks['holes']),('line',np.concatenate([marks['line'],mid]))):out[a]=soft(far(s)[:,None],A,.5,3 if a=='neck' else 0)[:,0].astype(np.float16)
    out['flat']=np.c_[np.where(sleeve,rest[:,0],mean(flat[:,0])),np.where(sleeve,rest[:,1],top-mean(flat[:,1])),mean(side.astype(float))*.1].astype(np.float16);out['round']=np.abs(np.arctan2(q[:,0],q[:,2]-.02*k)).astype(np.float16);return {name+'_'+a:b for a,b in out.items()}
if __name__=='__main__':
    out={}
    for name,C in(('crew_m',MAN),('crew_f',WOMAN)):out.update(finish(dress(name,C),name))
    np.savez_compressed(HERE+'/tees.npz',**out)
