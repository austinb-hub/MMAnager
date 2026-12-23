"""Builds the fighter's muscles as big soft shapes on the finished model: athletic, no thin lines.
Moves the skin of fighter.glb out; bones, weights and clips are not touched. The normals are those of a calmer body, so the
light sees big clean shapes and no old cuts. COLOR_0 g is how deep a point lies in a crease, b how far it is on top of a muscle.
The heavy body shape has flatter muscles, the lean one deeper ones.
Run after export.py. The untouched skin is kept in the model as extras, so it can be run again and again."""
import json,struct,numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix,diags
from scipy.sparse.csgraph import connected_components
from headtex import CHAR,nz
FILE=CHAR+'fighter.glb'
S3=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
raw=open(FILE,'rb').read();n_=struct.unpack('<I',raw[12:16])[0];G=json.loads(raw[20:20+n_]);BIN=bytearray(raw[28+n_:])
def view(i):
    a=G['accessors'][i];v=G['bufferViews'][a['bufferView']];t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    return np.frombuffer(BIN,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
PR=next(p for m in G['meshes'] for p in m['primitives'] if G['materials'][p['material']]['name']=='skin_body');AT=PR['attributes']
def dense(i):
    """an accessor, also one that only stores the rows that are not zero"""
    a=G['accessors'][i];o=view(i).astype(float).copy() if 'bufferView' in a else np.zeros((a['count'],3))
    if 'sparse' in a:
        p=a['sparse'];at=lambda q,t,n:np.frombuffer(BIN,t,n,G['bufferViews'][q['bufferView']].get('byteOffset',0)+q.get('byteOffset',0));o[at(p['indices'],np.uint32,p['count'])]=at(p['values'],np.float32,p['count']*3).reshape(-1,3)
    return o
def store(a,i=None):
    """writes over accessor i if it is a plain one, or adds a new one"""
    a=a.astype(np.float32);c=G['accessors'][i] if i is not None else {};ends=[float(x) for x in a.min(0)],[float(x) for x in a.max(0)]
    if i is None or 'sparse' in c:
        while len(BIN)%4:BIN.append(0)
        G['bufferViews'].append(dict(buffer=0,byteOffset=len(BIN),byteLength=a.nbytes));BIN.extend(a.tobytes());G['accessors'].append(dict(bufferView=len(G['bufferViews'])-1,componentType=5126,count=len(a),type='VEC%d'%a.shape[1],min=ends[0],max=ends[1]));return len(G['accessors'])-1
    assert c['componentType']==5126 and c['count']==len(a);o=G['bufferViews'][c['bufferView']].get('byteOffset',0)+c.get('byteOffset',0);BIN[o:o+a.nbytes]=a.tobytes()
    if 'min' in c:c['min'],c['max']=ends
    return i
SKIN=G.setdefault('extras',{}).setdefault('skin',{})
def keep(k,i=None):
    """the skin as export.py made it: stored at the end of the file the first time"""
    if k not in SKIN:SKIN[k]=store(dense(AT[k] if i is None else i))
    return dense(SKIN[k])
P,N,TG=keep('POSITION'),keep('NORMAL'),keep('TANGENT');F=view(PR['indices']).reshape(-1,3).astype(int)
SK=G['skins'][0];BN=[G['nodes'][i]['name'] for i in SK['joints']];IB=view(SK['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);HEAD={b:np.linalg.inv(IB[i])[:3,3] for i,b in enumerate(BN)}
# points that are split along the seams of the texture are one point here. By distance: they are not always exactly alike
_p=cKDTree(P).query_pairs(6e-5,output_type='ndarray');_,inv=connected_components(coo_matrix((np.ones(len(_p)),(_p[:,0],_p[:,1])),shape=(len(P),)*2));_,first=np.unique(inv,return_index=True);V=P[first];VN=nz(np.stack([np.bincount(inv,N[:,i]) for i in range(3)],1))
# ---- where to put things. Everything is given on his left side and mirrored
def spline(p,n=60):
    p=np.asarray(p,float)
    if len(p)==2:t=np.linspace(0,1,n)[:,None];return p[0]*(1-t)+p[1]*t
    from scipy.interpolate import splprep,splev
    tck,_=splprep(p.T,s=0,k=min(3,len(p)-1));return np.stack(splev(np.linspace(0,1,n),tck),1)
def calm(i):
    p,m=V[i].copy(),VN[i].copy()
    for _ in range(90):p[1:-1]=(p[:-2]+2*p[1:-1]+p[2:])/4;m[1:-1]=(m[:-2]+2*m[1:-1]+m[2:])/4
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];q=np.linspace(0,s[-1],max(8,int(s[-1]/.0007)));at=lambda a:np.stack([np.interp(q,s,a[:,i]) for i in range(3)],1);return at(p),nz(at(m))
def proj(q,ax,sg):
    q=spline(q);o=[i for i in range(3) if i!=ax]
    if ax==0:q=q[:,::-1]
    m=np.where((VN[:,ax]*sg>.12)&(V[:,0]>-.02)&(V[:,0]<.24))[0];return calm(m[cKDTree(V[m][:,o]).query(q)[1]])
FR=lambda *q:proj(q,2,1);BK=lambda *q:proj(q,2,-1);SD=lambda *q:proj(q,0,1)      # (x,y) from the front or back, (z,y) from the side
LIMB=dict(ua=('uarm_l','farm_l',(0,0,1),.13,.05),fa=('farm_l','hand_l',(0,1,0),.13,.05),th=('thigh_l','shin_l',(0,0,1),.16,.07),sh=('shin_l','foot_l',(0,0,1),.16,.07))
def limb(l,q):
    """(how far down the limb 0..1, angle: 0 front, 90 outside, 180 back, -90 inside)"""
    a,b,r,far,rr=LIMB[l];a,b=HEAD[a],HEAD[b];ax=b-a;L=np.linalg.norm(ax);ax=ax/L;r=np.array(r,float);r-=ax*(r@ax);r/=np.linalg.norm(r);s=np.cross(ax,r);s*=np.sign(s[0])
    d=V-a;t=d@ax;c=d-t[:,None]*ax;R=np.linalg.norm(c,axis=1);ph=np.arctan2(c@s,c@r);m=np.where((V[:,0]>.02)&(t>-.3*L)&(t<1.2*L)&(R<far))[0];q=spline(q);g=np.radians(q[:,1])
    return calm(m[cKDTree(np.c_[t[m],np.cos(ph[m])*rr,np.sin(ph[m])*rr]).query(np.c_[q[:,0]*L,np.cos(g)*rr,np.sin(g)*rr])[1]])
UA=lambda *q:limb('ua',q);FA=lambda *q:limb('fa',q);TH=lambda *q:limb('th',q);SH=lambda *q:limb('sh',q)
BELLY=[];GROOVE=[]
def belly(at,mm,w,ends=.55,flat=1.75):
    """a muscle: mm high, w mm to each side, narrower toward its ends"""
    p,m=at;s=np.linspace(0,1,len(p));k=np.sin(np.pi*(.08+.84*s))**ends
    for f in(1,-1):BELLY.append((p*[f,1,1],m*[f,1,1],mm*.001*k,w*.00118*(.55+.45*k),flat))
def groove(at,mm,w,middle=False):
    p,m=at;s=np.linspace(0,1,len(p));k=np.minimum(1,np.minimum(s,1-s)*5+.05)
    for f in((1,) if middle else (1,-1)):GROOVE.append((p*[0 if middle else f,1,1],m*[f,1,1],mm*.001*k,w*.001))
# chest: a thick lower edge that rises to the shoulder, fading out under the collar bone
belly(FR((.026,1.300),(.070,1.288),(.118,1.298),(.158,1.335)),10.0,46,.35);belly(FR((.028,1.352),(.080,1.350),(.132,1.362),(.168,1.385)),9.0,56,.35);belly(FR((.040,1.412),(.095,1.418),(.150,1.412)),5.0,44)
groove(FR((.016,1.272),(.050,1.250),(.095,1.246),(.140,1.262),(.172,1.300)),3.6,18);groove(FR((0,1.440),(0,1.350),(0,1.262)),3.6,15,True)
# belly: three rows of blocks and the long lower one
for y,x0,x1,w in((1.226,.026,.042,27),(1.176,.026,.046,29),(1.122,.026,.046,31)):belly(FR((x0,y),((x0+x1)/2,y+.001),(x1,y)),6.6,w,.2)
for y in(1.201,1.149,1.094):groove(FR((.006,y),(.032,y+.002),(.062,y-.001)),2.6,12)
belly(FR((.026,1.076),(.027,1.045),(.023,1.010)),4.4,30);groove(FR((0,1.250),(0,1.160),(0,1.030)),3.4,13,True);groove(FR((.066,1.250),(.072,1.180),(.070,1.100),(.055,1.020)),2.4,17)
# sides: the fingers over the ribs, then the oblique down to the hip
for i,(y,z) in enumerate(((1.285,.050),(1.250,.056),(1.215,.056))):belly(SD((z-.052,y+.020),(z-.022,y+.002),(z+.008,y-.018)),3.8,17,.5)
belly(FR((.100,1.165),(.116,1.110),(.112,1.050)),5.0,36);groove(FR((.132,1.052),(.108,1.018),(.080,.985)),3.0,16)
# back
belly(BK((.020,1.470),(.070,1.474),(.130,1.468)),6.5,32);belly(BK((.026,1.410),(.026,1.330),(.018,1.250)),5.0,27);belly(BK((.092,1.372),(.132,1.368),(.170,1.382)),6.5,31);belly(BK((.112,1.318),(.148,1.314),(.178,1.330)),5.0,24)
belly(BK((.056,1.140),(.088,1.200),(.122,1.250),(.150,1.292)),9.0,44);belly(SD((-.052,1.310),(-.044,1.240),(-.034,1.170)),7.5,40);belly(BK((.034,1.225),(.036,1.130),(.030,1.030)),6.0,30)
groove(BK((0,1.440),(0,1.300),(0,1.160),(0,1.030)),4.5,17,True)
# shoulder: three heads that meet half way down the arm
belly(UA((-.12,-8),(.08,2),(.28,36),(.42,72)),9.0,27,.45);belly(UA((-.14,88),(.06,84),(.26,86),(.44,90)),10.0,28,.45);belly(UA((-.08,172),(.12,160),(.30,130),(.42,104)),8.5,26,.45)
groove(UA((.08,-34),(.28,8),(.42,46),(.46,66)),2.0,17);groove(UA((.10,200),(.30,160),(.44,122),(.46,112)),2.0,17)
# arm
belly(UA((.38,0),(.52,-6),(.68,-7),(.88,-6)),10.5,29,.6);belly(UA((.56,66),(.72,72),(.88,70)),3.0,18);belly(UA((.26,142),(.42,136),(.58,139),(.72,146)),9.5,23,.45);belly(UA((.22,212),(.42,212),(.62,206),(.78,200)),9.5,25,.45)
groove(UA((.46,42),(.64,50),(.84,50)),1.8,16);groove(UA((.46,-54),(.64,-58),(.86,-54)),1.8,16);groove(UA((.50,172),(.66,172),(.80,174)),2.2,16)
belly(FA((-.12,60),(.06,50),(.24,41),(.46,32)),6.5,25);belly(FA((.03,-30),(.20,-32),(.44,-26)),5.5,29);belly(FA((.03,118),(.20,113),(.44,100)),5.5,25)
# leg
belly(TH((.25,68),(.50,60),(.70,54),(.85,46)),9.5,31);belly(TH((.62,-50),(.77,-53),(.90,-44)),10.5,23,.4);belly(TH((.20,-4),(.50,-2),(.72,0),(.86,0)),8.0,26);belly(TH((.35,152),(.60,150),(.85,142)),8.0,29);belly(TH((.35,203),(.60,205),(.85,214)),8.0,29)
groove(TH((.48,32),(.68,30),(.84,30)),1.8,18);groove(TH((.50,-28),(.68,-28),(.82,-24)),1.8,18);groove(TH((.40,178),(.64,178),(.88,180)),2.0,18)
belly(SH((.04,-142),(.20,-131),(.35,-128),(.47,-130)),11.5,31,.4);belly(SH((.04,142),(.18,138),(.33,137),(.43,138)),9.0,28,.4);belly(SH((.12,24),(.30,20),(.56,12)),4.0,22);groove(SH((.08,182),(.26,182),(.46,182)),2.2,17)
KD=[cKDTree(b[0]) for b in BELLY];KG=[cKDTree(g[0]) for g in GROOVE]
def room(p):
    """nothing grows under the shorts, the gloves, on the feet or up the neck"""
    x=np.abs(p[:,0]);arm=x>.24;hand=np.linalg.norm(np.c_[x,p[:,1:]]-HEAD['hand_l'],axis=1);torso=S3(.990,1.030,p[:,1]);leg=S3(.715,.680,p[:,1])*S3(.10,.16,p[:,1]);neck=S3(1.515,1.480,p[:,1])
    return np.where(arm,S3(.045,.095,hand),np.maximum(torso,leg)*neck)
def height(p,n):
    """how far a point of the resting skin moves out, in metres"""
    o=np.zeros(len(p));g=np.zeros(len(p))
    for (c,m,h,w,fl),k in zip(BELLY,KD):
        r=w.max();i=np.nonzero(((p>c.min(0)-r)&(p<c.max(0)+r)).all(1))[0]
        if not len(i):continue
        d,j=k.query(p[i],distance_upper_bound=r);q=np.isfinite(d);i,d,j=i[q],d[q],j[q];o[i]+=(h[j]*np.clip(1-(d/w[j])**2,0,1)**fl*S3(-.1,.45,(n[i]*m[j]).sum(1)))**3
    for (c,m,h,w),k in zip(GROOVE,KG):
        i=np.nonzero(((p>c.min(0)-3*w)&(p<c.max(0)+3*w)).all(1))[0]
        if not len(i):continue
        d,j=k.query(p[i],distance_upper_bound=3*w);q=np.isfinite(d);i,d,j=i[q],d[q],j[q];g[i]=np.maximum(g[i],h[j]*np.exp(-(d/w)**2)*S3(-.1,.45,(n[i]*m[j]).sum(1)))
    return (np.cbrt(o)-g)*room(p)
if __name__=='__main__':
    e=np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]);e=inv[e];A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(len(V),)*2).tocsr();A.data[:]=1;A=diags(1/np.asarray(A.sum(1)).ravel())@A
    H=height(V,VN)
    H=.6*H+.4*(A@H);f=inv[F]
    def soft(a,k,n):
        for _ in range(n):a=(1-k)*a+k*(A@a)
        return a
    def light(more):
        """normals of a calmer body with the new shapes on it. Hands, feet and neck stay as they are"""
        q=soft(V,.6,3)+VN*(H*1.45*more)[:,None];c=np.cross(q[f[:,1]]-q[f[:,0]],q[f[:,2]]-q[f[:,0]]);L=np.zeros_like(V)
        for i in range(3):np.add.at(L,f[:,i],c)
        L=nz(soft(nz(L)*np.sign((nz(L)*VN).sum(1).mean()),.5,1));hand=np.linalg.norm(np.abs(V*[1,0,0])+V*[0,1,1]-HEAD['hand_l'],axis=1);k=(S3(.10,.17,V[:,1])*S3(.03,.08,hand)*S3(1.52,1.47,V[:,1]))[:,None]
        return np.where((k>0)[inv],nz(L*k+VN*(1-k))[inv],N)
    M=light(1.);store(P+N*H[inv][:,None],AT['POSITION']);store(M,AT['NORMAL']);store(np.c_[nz(TG[:,:3]-M*(TG[:,:3]*M).sum(1,keepdims=True)),TG[:,3]],AT['TANGENT'])
    # height against the surroundings, about 25 mm round
    rise=((H-soft(H,.65,26))/.006)[inv];i=AT['COLOR_0'];c=dense(i);k={5121:255.,5123:65535.}.get(G['accessors'][i]['componentType'],1.);c/=k;c[:,1],c[:,2]=np.clip(-rise,0,1),np.clip(rise,0,1);AT['COLOR_0']=store(c,i if k==1 else None)
    names=next(m for m in G['meshes'] if PR in m['primitives'])['extras']['targetNames']
    for k,more in(('heavy',.35),('lean',1.4)):
        t=PR['targets'][names.index(k)];p=keep(k+'_p',t['POSITION'])+N*(H*(more-1))[inv][:,None];n=keep(k+'_n',t['NORMAL'])+light(more)-M;t['POSITION'],t['NORMAL']=store(p,t['POSITION']),store(n,t['NORMAL'])
    G['buffers'][0]['byteLength']=len(BIN)
    while len(BIN)%4:BIN.append(0)
    j=json.dumps(G,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(FILE,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(BIN))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(BIN),0x004E4942)+bytes(BIN))
    print('moved out by up to %.1f mm, in by %.1f mm'%(H.max()*1000,-H.min()*1000))
