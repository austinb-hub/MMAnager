"""The resting head of fighter.glb, texel by texel. cuts.py and brows.py paint on it."""
import json,struct,os,numpy as np
CHAR=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/characters/')
nz=lambda a:a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-12)
def surface(name,file='fighter.glb'):
    """positions, normals, uv, tangents and triangles of one material"""
    b=open(CHAR+file,'rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);B=b[28+n:]
    def acc(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];t={5126:np.float32,5125:np.uint32,5123:np.uint16}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.frombuffer(B,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    p=next(p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name']==name);a=p['attributes']
    k=j.get('extras',{}).get('skin',{})      # the untouched head, as muscle.py kept it
    return [acc(i).astype(float) for i in(k.get(name+'P',a['POSITION']),k.get(name+'N',a['NORMAL']),a['TEXCOORD_0'],k.get(name+'T',a['TANGENT']))]+[acc(p['indices']).reshape(-1,3).astype(int)]
def raster(T,F,size):
    """texel -> triangle and barycentrics, with a small margin round every uv island"""
    tri=np.full((size,size),-1,int);bc=np.zeros((size,size,3));t=T[F]*size-.5
    for i,q in enumerate(t):
        lo=np.floor(q.min(0)-1.5).astype(int).clip(0,size-1);hi=np.ceil(q.max(0)+1.5).astype(int).clip(0,size-1);x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1))
        a,b,c=q;d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-9:continue
        l0=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/d;l1=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/d;l=np.stack([l0,l1,1-l0-l1],-1);m=l.min(-1);k=(m>-1e-6)|((m>-.6)&(tri[y,x]<0))
        tri[y[k],x[k]]=i;bc[y[k],x[k]]=l[k]
    return tri,bc
def texels(size):
    """which texels are head, and for those: place, normal, tangent, bitangent"""
    P,N,T,t,F=surface('skin_head');tri,bc=raster(T,F,size);ok=tri>=0;f=F[tri[ok]];z=bc[ok][:,:,None];X=(P[f]*z).sum(1);XN=nz((N[f]*z).sum(1));XT=(t[f]*z).sum(1)
    TT=nz(XT[:,:3]-XN*(XT[:,:3]*XN).sum(1,keepdims=True));return ok,X,XN,TT,np.cross(XN,TT)*np.sign(XT[:,3:])
