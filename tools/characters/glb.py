import json,struct,numpy as np
from scipy.spatial.transform import Rotation as Ro
class GLB:
    def __init__(s):s.b=bytearray();s.bv=[];s.ac=[]
    def add(s,a,ct,ty,tgt=None,norm=False,mm=False):
        a=np.ascontiguousarray(a)
        while len(s.b)%4:s.b.append(0)
        o=len(s.b);s.b+=a.tobytes();v=dict(buffer=0,byteOffset=o,byteLength=a.nbytes)
        if tgt:v['target']=tgt
        s.bv.append(v);c=dict(bufferView=len(s.bv)-1,componentType=ct,count=len(a),type=ty)
        if norm:c['normalized']=True
        if mm:c['min']=[float(x) for x in np.atleast_1d(a.min(0))];c['max']=[float(x) for x in np.atleast_1d(a.max(0))]
        s.ac.append(c);return len(s.ac)-1
    def sparse(s,a,mm=True):
        """vec3 accessor that only stores the rows that are not zero"""
        i=np.nonzero(np.abs(a).max(1)>2e-6)[0]
        if len(i)==0:i=np.array([0])
        if len(i)>.6*len(a):return s.add(a.astype(np.float32),5126,'VEC3',None,mm=mm)
        def view(x):
            while len(s.b)%4:s.b.append(0)
            o=len(s.b);s.b+=x.tobytes();s.bv.append(dict(buffer=0,byteOffset=o,byteLength=x.nbytes));return len(s.bv)-1
        x=a[i].astype(np.float32);c=dict(componentType=5126,count=len(a),type='VEC3',sparse=dict(count=len(i),indices=dict(bufferView=view(i.astype(np.uint32)),componentType=5125),values=dict(bufferView=view(x))))
        c['min']=[float(q) for q in np.minimum(x.min(0),0)];c['max']=[float(q) for q in np.maximum(x.max(0),0)];s.ac.append(c);return len(s.ac)-1
def tangents(v,n,uv,f):
    e1=v[f[:,1]]-v[f[:,0]];e2=v[f[:,2]]-v[f[:,0]];d1=uv[f[:,1]]-uv[f[:,0]];d2=uv[f[:,2]]-uv[f[:,0]];r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1];r=np.where(np.abs(r)<1e-14,1e-14,r)[:,None]
    T=(e1*d2[:,1:2]-e2*d1[:,1:2])/r;Bi=(e2*d1[:,0:1]-e1*d2[:,0:1])/r;ar=np.linalg.norm(np.cross(e1,e2),axis=1,keepdims=True);nz=lambda x:x/(np.linalg.norm(x,axis=1,keepdims=True)+1e-12);T=nz(T)*ar;Bi=nz(Bi)*ar
    t=np.zeros_like(v);b=np.zeros_like(v)
    for i in range(3):np.add.at(t,f[:,i],T);np.add.at(b,f[:,i],Bi)
    t=nz(t-n*np.einsum('ij,ij->i',t,n)[:,None]);bad=np.linalg.norm(t,axis=1)<.5;t[bad]=nz(np.cross(n[bad],[.3,.9,.2]))
    w=np.where(np.einsum('ij,ij->i',np.cross(n,t),-b)>=0,1.,-1.);return np.concatenate([t,w[:,None]],1)
def tnormals(v,f):
    n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);o=np.zeros_like(v)
    for i in range(3):np.add.at(o,f[:,i],n)
    return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-12)
def weights4(W):
    ix=np.argsort(-W,1)[:,:4];w=np.take_along_axis(W,ix,1);w/=w.sum(1,keepdims=True);w8=np.round(w*255).astype(int);w8[:,0]+=255-w8.sum(1);ix=np.where(w8>0,ix,0);return ix.astype(np.uint8),w8.astype(np.uint8)
def write(path,sh,meshes,BN,PA,clips,sample):
    """meshes: {node name: (surfaces, shape key names)}; clips: name -> (times, list of world matrices per frame)"""
    g=GLB();mats=[];M_=[]
    for node,(surfs,keys) in meshes.items():
        prims=[]
        for s in surfs:
            r=s.pos(sh.v);p,n=r if isinstance(r,tuple) else (r,tnormals(r,s.f));f=s.f
            t=tangents(p,n,s.uv,f);ix,w=weights4(s.W);rp=s.rp;c=np.zeros((len(p),4));c[:,0]=np.clip((rp[:,2]+.3)/.9,0,1);c[:,3]=1
            if s.col is not None:c[:,1:1+s.col.shape[1]]=s.col
            tg=[]
            for k in keys:
                r=s.pos(sh.v+sh.d[k]);a,b=r if isinstance(r,tuple) else (r,tnormals(r,f));tg.append(dict(POSITION=g.sparse(a-p),NORMAL=g.sparse(np.where(np.abs(b-n)<.002,0,b-n))))
            F=f.reshape(-1).astype(np.uint32)
            pr=dict(attributes=dict(POSITION=g.add(p.astype(np.float32),5126,'VEC3',34962,mm=True),NORMAL=g.add(n.astype(np.float32),5126,'VEC3',34962),TANGENT=g.add(t.astype(np.float32),5126,'VEC4',34962),TEXCOORD_0=g.add(s.uv.astype(np.float32),5126,'VEC2',34962),TEXCOORD_1=g.add(rp[:,:2].astype(np.float32),5126,'VEC2',34962),COLOR_0=g.add(np.round(np.clip(c,0,1)*255).astype(np.uint8),5121,'VEC4',34962,norm=True),JOINTS_0=g.add(ix,5121,'VEC4',34962),WEIGHTS_0=g.add(w,5121,'VEC4',34962,norm=True)),indices=g.add(F,5125,'SCALAR',34963),material=len(mats))
            if tg:pr['targets']=tg
            prims.append(pr);mats.append(dict(name=s.name,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=[.6,.6,.6,1],metallicFactor=0,roughnessFactor=.6)));print(' ',node,s.name,len(p),'verts',len(f),'tris')
        m=dict(name=node,primitives=prims)
        if keys:m['weights']=[0.]*len(keys);m['extras']=dict(targetNames=list(keys))
        M_.append(m)
    M0=sh.R;ibm=np.linalg.inv(M0).transpose(0,2,1).astype(np.float32)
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
    base=len(nodes)
    for i,m in enumerate(M_):nodes.append(dict(name=m['name'],mesh=i,skin=0))
    nodes.append(dict(name='rig',children=[0]+list(range(base,base+len(M_)))));AN=[]
    q0=Ro.from_matrix(L0[:,:3,:3]).as_quat()
    for name in clips:
        tt,Ms=sample(name);n=len(tt);Ls=np.stack([local(M) for M in Ms]);Tr=Ls[:,:,:3,3];Q=Ro.from_matrix(Ls[:,:,:3,:3].reshape(-1,3,3)).as_quat().reshape(n,-1,4)
        for i in range(n):s=np.einsum('ij,ij->i',Q[i],Q[i-1] if i else q0)<0;Q[i][s]*=-1
        ti=g.add(tt.astype(np.float32),5126,'SCALAR',mm=True);sm=[];cn=[]
        for j in range(len(BN)):
            for arr,pth,ty in((Tr[:,j],'translation','VEC3'),(Q[:,j],'rotation','VEC4')):
                if pth=='translation' and j>0:continue
                if np.ptp(arr,axis=0).max()<1e-4:
                    if pth=='rotation' and np.abs(arr[0]-q0[j]).max()<1e-4:continue
                    arr=arr[:1];tj=g.add(np.zeros(1,np.float32),5126,'SCALAR',mm=True)
                else:tj=ti
                sm.append(dict(input=tj,output=g.add(arr.astype(np.float32),5126,ty),interpolation='LINEAR'));cn.append(dict(sampler=len(sm)-1,target=dict(node=j,path=pth)))
        AN.append(dict(name=name,samplers=sm,channels=cn))
    J=dict(asset=dict(version='2.0',generator='MMAnager people'),scene=0,scenes=[dict(nodes=[len(nodes)-1])],nodes=nodes,meshes=M_,materials=mats,skins=[dict(joints=list(range(len(BN))),inverseBindMatrices=g.add(ibm,5126,'MAT4'),skeleton=0)],accessors=g.ac,bufferViews=g.bv,buffers=[dict(byteLength=0)])
    if AN:J['animations']=AN
    while len(g.b)%4:g.b.append(0)
    J['buffers'][0]['byteLength']=len(g.b);j=json.dumps(J,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(j)+8+len(g.b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(g.b),0x004E4942)+bytes(g.b));print(path,len(g.b)//1024,'KB')
