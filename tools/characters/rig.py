import numpy as np,subprocess,json,struct,sys
from skimage.measure import marching_cubes
from scipy.sparse import coo_matrix,diags
from scipy.spatial.transform import Rotation as Ro,Slerp
from moves import *
nm=lambda a:a/(np.linalg.norm(a)+1e-9)
def frame(o,f,u):
    u=nm(u);r=nm(np.cross(f,u));f=np.cross(u,r);return np.array(o,float),np.stack([-r,u,f],1) # columns left,up,forward (right handed)
def tw(F,p):return F[0]+F[1]@(np.array(p,float)*[-1,1,1])
def ik(a,b,l1,l2,pole):
    d=b-a;L=np.linalg.norm(d);mx=(l1+l2)*.995
    if L>mx:b=a+d*(mx/L);L=mx;d=b-a
    n=d/L;x=(l1*l1-l2*l2+L*L)/(2*L);h=np.sqrt(max(l1*l1-x*x,0));q=nm(pole-n*np.dot(pole,n));return a+n*x+q*h,b,q
BN=['hips','spine','chest','neck','head','uarm_r','farm_r','hand_r','uarm_l','farm_l','hand_l','thigh_r','shin_r','foot_r','thigh_l','shin_l','foot_l']
PA=[-1,0,1,2,3,2,5,6,2,8,9,0,11,12,0,14,15]
def mid(A,B,t):return Slerp([0,1],Ro.from_matrix([A,B]))(t).as_matrix()
def frames(p):
    p={k:(float(np.ravel(v)[0]) if k.startswith('toe') else np.array(v,float)) for k,v in p.items()}
    pel=frame(p['pel'],p['pf'],p['pu']);m=tw(pel,(0,.10,0));cu=nm(p['cu']);ch=frame(m+cu*.27,p['cf'],cu);R={}
    R['hips']=pel;R['spine']=(m,mid(pel[1],ch[1],.5));R['chest']=(m,ch[1]);hr=frame((0,0,0),p['hf'],p['hu'])[1]
    R['neck']=(tw(ch,(0,.19,-.02)),mid(ch[1],hr,.5));R['head']=(tw(ch,(0,.275,-.002)),hr)
    for i,s,n in((0,1,'r'),(1,-1,'l')):
        sh=tw(ch,(.2*s,.135,-.012));h=p[f'h{i}'];sh=sh+nm(h-sh)*.022;e,h,q=ik(sh,h,.285,.265,p[f'hp{i}']);ua=nm(e-sh);fa=nm(h-e)
        R['uarm_'+n]=frame(sh,-q,ua);R['farm_'+n]=frame(e,-q,fa);R['hand_'+n]=frame(h,fa,p[f'hup{i}'])
        hp=tw(pel,(.092*s,-.04,0));a=p[f'ft{i}'];k,a,q=ik(hp,a,.435,.42,p[f'kp{i}']);R['thigh_'+n]=frame(hp,q,nm(k-hp));R['shin_'+n]=frame(k,q,nm(a-k))
        up=nm(p[f'fu{i}']);t=p[f'toe{i}'];fd=nm(p[f'fd{i}']);dn=nm(fd-up*t);R['foot_'+n]=frame(a,dn,up+fd*t)
    return R
TURN=np.array([[0,0,-1],[0,1,0],[1,0,0]],float) # face +x -> +z
def mats(p):
    R=frames(p);M=np.zeros((len(BN),4,4));M[:,3,3]=1
    for i,b in enumerate(BN):M[i,:3,:3]=TURN@R[b][1];M[i,:3,3]=TURN@R[b][0]
    return M
REST=P(std,h0=(-.02,1.06,.60),h1=(-.02,1.06,-.60),hp0=(-1,-.2,.2),hp1=(-1,-.2,-.2),hup0=(0,.8,.7),hup1=(0,.8,-.7),ft0=(0,.072,.20),ft1=(0,.072,-.20),kp0=(1,0,.1),kp1=(1,0,-.1),fd0=(1,0,.15),fd1=(1,0,-.15),cu=(0.02,1,0),cf=(1,0,0),hf=(1,0,0),hu=(0,1,0),pel=(0,.945,0))
def mesh(who):
    with open('/tmp/rest.txt','w') as o:o.write('1\n0 0 0 0 0 0 -1\n%d '%who+' '.join('%.5f'%x for x in vec(REST)))
    out=[]
    for h,y0,y1 in((.0064,-9,1.505),(.0034,1.497,9)):
        subprocess.check_call(['./m','g','/tmp/rest.txt',str(h),str(y0),str(y1),'/tmp/g.bin']);d=np.fromfile('/tmp/g.bin',np.float32);nx,ny,nz=map(int,d[:3]);lo=d[3:6];hh=d[6]
        v,f,_,_=marching_cubes(d[7:].reshape(nx,ny,nz),0,spacing=(hh,)*3,gradient_direction='ascent');v=(v+lo).astype(np.float32);v.tofile('/tmp/v.bin')
        subprocess.check_call(['./m','c','/tmp/rest.txt','/tmp/v.bin','/tmp/c.bin']);c=np.fromfile('/tmp/c.bin',np.float32).reshape(-1,10);out.append((v,f,c));print(who,h,v.shape)
    return out
R0=frames(REST)
def seg(b,a,c,r):return b,np.array(a,float),np.array(c,float),r
def segs():
    F=R0;S=[];h=F['hips'];m=F['chest'][0];cu=F['chest'][1][:,1];hd=F['head']
    S+=[seg('hips',tw(h,(-.07,-.04,0)),tw(h,(.07,-.04,0)),.13),seg('spine',m+cu*.0,m+cu*.10,.125),seg('chest',m+cu*.20,m+cu*.40,.165),seg('neck',F['neck'][0]+cu*.03,F['neck'][0]+cu*.07,.066),seg('head',tw(hd,(0,.09,.02)),tw(hd,(0,.14,.02)),.095)]
    for s in'rl':
        S+=[seg('uarm_'+s,F['uarm_'+s][0]+F['uarm_'+s][1][:,1]*.03,F['farm_'+s][0],.055),seg('farm_'+s,F['farm_'+s][0],F['hand_'+s][0]-F['farm_'+s][1][:,1]*.03,.042),seg('hand_'+s,F['hand_'+s][0]+F['hand_'+s][1][:,2]*.02,F['hand_'+s][0]+F['hand_'+s][1][:,2]*.10,.045),
            seg('thigh_'+s,F['thigh_'+s][0]+F['thigh_'+s][1][:,1]*.10,F['shin_'+s][0],.085),seg('shin_'+s,F['shin_'+s][0],F['foot_'+s][0]-np.array([0,-.03,0]),.05),seg('foot_'+s,F['foot_'+s][0]+np.array([0,-.03,0]),F['foot_'+s][0]+F['foot_'+s][1][:,2]*.13+np.array([0,-.04,0]),.04)]
    return S
def weights(v,f):
    D=np.zeros((len(v),len(BN)))+9
    for b,a,c,r in segs():
        ba=c-a;t=np.clip(((v-a)@ba)/(ba@ba+1e-9),0,1);D[:,BN.index(b)]=np.linalg.norm(v-a-t[:,None]*ba,axis=1)-r
    m=D.argmin(1);adj=np.eye(len(BN),dtype=bool)
    for i,p in enumerate(PA):
        if p>=0:adj[i,p]=adj[p,i]=True
    W=np.exp(-(D-D.min(1,keepdims=True))/.014)*adj[m]
    # nothing crosses the body: right side bones never move the left side
    for i,b in enumerate(BN):
        if b.endswith('_r'):W[v[:,2]<0,i]=0
        if b.endswith('_l'):W[v[:,2]>0,i]=0
    W/=W.sum(1,keepdims=True)
    e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);e=np.concatenate([e,e[:,::-1]]);Aj=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(v),)*2).tocsr();Aj.data[:]=1;L=diags(1/np.maximum(np.asarray(Aj.sum(1)).ravel(),1))@Aj
    for _ in range(14):W=.35*W+.65*(L@W)
    ix=np.argsort(-W,1)[:,:4];w=np.take_along_axis(W,ix,1);w/=w.sum(1,keepdims=True);return ix.astype(np.uint8),w.astype(np.float32)
class GLB:
    def __init__(s):s.b=bytearray();s.bv=[];s.ac=[]
    def add(s,a,ct,ty,tgt=None,norm=False,mm=False):
        while len(s.b)%4:s.b.append(0)
        o=len(s.b);s.b+=a.tobytes();v=dict(buffer=0,byteOffset=o,byteLength=a.nbytes)
        if tgt:v['target']=tgt
        s.bv.append(v);c=dict(bufferView=len(s.bv)-1,componentType=ct,count=len(a),type=ty)
        if norm:c['normalized']=True
        if mm:c['min']=[float(x) for x in np.atleast_1d(a.min(0))];c['max']=[float(x) for x in np.atleast_1d(a.max(0))]
        s.ac.append(c);return len(s.ac)-1
SURF={'fighter':[('skin',(0,7)),('shorts',(2,)),('gloves',(1,5)),('eyes',(6,))],'crew':[('skin',(0,7)),('shirt',(4,)),('pants',(11,)),('shoes',(12,)),('eyes',(6,))]}
def build(kind,who,anims,path):
    g=GLB();prims=[];mats_=[];parts=mesh(who);buf={n:[] for n,_ in SURF[kind]}
    for v,f,c in parts:
        ix,w=weights(v,f);mid_=np.round(c[:,6]).astype(int);mid_[mid_<0]=0
        tri=mid_[f];maj=np.where(tri[:,0]==tri[:,1],tri[:,0],np.where(tri[:,1]==tri[:,2],tri[:,1],np.where(tri[:,0]==tri[:,2],tri[:,0],tri.max(1))))
        for n,ids in SURF[kind]:
            sel=np.isin(maj,ids);t=f[sel]
            if not len(t):continue
            u,inv=np.unique(t,return_inverse=True);t=inv.reshape(-1,3)
            col=np.stack([np.clip(c[u,3]*.5,0,1),np.clip(c[u,4],0,1),np.clip(c[u,5],0,1),(mid_[u]==(7 if n=='skin' else 5))*1.],1)
            buf[n].append((v[u],c[u,:3],col,ix[u],w[u],t))
    for n,_ in SURF[kind]:
        if not buf[n]:continue
        off=0;T=[];Q=[[] for _ in range(5)]
        for b in buf[n]:
            for k in range(5):Q[k].append(b[k])
            T.append(b[5]+off);off+=len(b[0])
        v,no,col,ix,w=[np.concatenate(q) for q in Q];t=np.concatenate(T).astype(np.uint32);vt=(v@TURN.T).astype(np.float32);nt=no@TURN.T;nt=(nt/np.maximum(np.linalg.norm(nt,axis=1,keepdims=True),1e-6)).astype(np.float32)
        det=np.linalg.det(TURN);
        a=vt[t[:,0]];fn=np.cross(vt[t[:,1]]-a,vt[t[:,2]]-a)
        if (np.einsum('ij,ij->i',fn,nt[t[:,0]])>0).mean()<.5:t=t[:,::-1]
        t=np.ascontiguousarray(t)
        w8=np.round(w*255).astype(int);w8[:,0]+=255-w8.sum(1)
        prims.append(dict(attributes=dict(POSITION=g.add(vt,5126,'VEC3',34962,mm=True),NORMAL=g.add(nt,5126,'VEC3',34962),COLOR_0=g.add(np.round(col*255).astype(np.uint8),5121,'VEC4',34962,norm=True),TEXCOORD_0=g.add(np.ascontiguousarray(vt[:,:2]),5126,'VEC2',34962),TEXCOORD_1=g.add(np.stack([vt[:,2],vt[:,2]*0],1).astype(np.float32),5126,'VEC2',34962),JOINTS_0=g.add(np.ascontiguousarray(ix),5121,'VEC4',34962),WEIGHTS_0=g.add(w8.astype(np.uint8),5121,'VEC4',34962,norm=True)),indices=g.add(t.reshape(-1),5125,'SCALAR',34963),material=len(mats_)))
        mats_.append(dict(name=n,pbrMetallicRoughness=dict(baseColorFactor=[.6,.6,.6,1],metallicFactor=0,roughnessFactor=.6)))
        print(kind,n,len(vt),len(t))
    M0=mats(REST);ibm=np.linalg.inv(M0).transpose(0,2,1).astype(np.float32)
    def local(M):
        L=M.copy()
        for i,p in enumerate(PA):
            if p>=0:L[i]=np.linalg.inv(M[p])@M[i]
        return L
    L0=local(M0);nodes=[]
    for i,b in enumerate(BN):
        n=dict(name=b,translation=L0[i,:3,3].tolist(),rotation=Ro.from_matrix(L0[i,:3,:3]).as_quat().tolist());ch=[j for j,p in enumerate(PA) if p==i]
        if ch:n['children']=ch
        nodes.append(n)
    nodes.append(dict(name='body',mesh=0,skin=0));nodes.append(dict(name='rig',children=[0,len(BN)]))
    AN=[];meta={}
    for a in anims:
        tt,o=sample(a,30);n=len(tt);Tr=np.zeros((n,len(BN),3));Q=np.zeros((n,len(BN),4))
        for i in range(n):
            L=local(mats({k:o[k][i] for k in K}));Tr[i]=L[:,:3,3];Q[i]=Ro.from_matrix(L[:,:3,:3]).as_quat()
        for i in range(1,n):
            s=np.einsum('ij,ij->i',Q[i],Q[i-1])<0;Q[i][s]*=-1
        ti=g.add(tt.astype(np.float32),5126,'SCALAR',mm=True);sm=[];cn=[]
        for j in range(len(BN)):
            for arr,pth,ty in((Tr[:,j],'translation','VEC3'),(Q[:,j],'rotation','VEC4')):
                if pth=='translation' and np.ptp(arr,axis=0).max()<1e-4 and np.abs(arr[0]-L0[j,:3,3]).max()<1e-4:continue
                sm.append(dict(input=ti,output=g.add(arr.astype(np.float32),5126,ty),interpolation='LINEAR'));cn.append(dict(sampler=len(sm)-1,target=dict(node=j,path=pth)))
        AN.append(dict(name=a,samplers=sm,channels=cn));meta[a]=dict(len=round(float(tt[-1]),3),loop=bool(A[a]['loop']),hit=A[a]['hit'],root=A[a].get('root'))
    J=dict(asset=dict(version='2.0',generator='MMAnager rig'),scene=0,scenes=[dict(nodes=[len(BN)+1])],nodes=nodes,meshes=[dict(name=kind,primitives=prims)],materials=mats_,skins=[dict(joints=list(range(len(BN))),inverseBindMatrices=g.add(ibm,5126,'MAT4'),skeleton=0)],animations=AN,accessors=g.ac,bufferViews=g.bv,buffers=[dict(byteLength=0)])
    while len(g.b)%4:g.b.append(0)
    J['buffers'][0]['byteLength']=len(g.b);j=json.dumps(J,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(j)+8+len(g.b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(g.b),0x004E4942)+bytes(g.b));print(path,len(g.b)//1024,'KB');return meta
if __name__=='__main__':
    o='/home/claude/mmanager/assets/characters/';import os;os.makedirs(o,exist_ok=True)
    crew=['kneel_talk','kneel_treat','stand','ref_idle','ref_stop','celebrate','dejected'];fi=[a for a in A if a not in('kneel_talk','kneel_treat','ref_idle','ref_stop')]
    m=build('fighter',0,fi,o+'fighter.glb');m.update(build('crew',2,crew,o+'crew.glb'));json.dump(m,open(o+'moves.json','w'),indent=1,sort_keys=True)
    h=R0['head'];print('head origin',TURN@tw(h,(0,.078,.03)))
