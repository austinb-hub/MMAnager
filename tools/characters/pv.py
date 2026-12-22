"""quick shaded previews of poses, many frames per sheet"""
import paths
import ctypes,cv2,numpy as np
from people import *
from solve import *
Z=ctypes.CDLL(paths.lib('zr'));ip=np.ctypeslib.ndpointer(np.int32,flags='C');fp=np.ctypeslib.ndpointer(np.float32,flags='C');up=np.ctypeslib.ndpointer(np.uint8,flags='C')
Z.draw.argtypes=[ctypes.c_int,ip,fp,fp,ctypes.c_float,ctypes.c_int,ctypes.c_int,fp,up]
SH=Shapes(FIT,{},{},{});SV=Solver(SH.R);IB=np.linalg.inv(SH.R)
_sp,_sf,_sw,_srp=shorts(SH);_gl=[glove(SH,s) for s in'rl'];_ps=_sp(SH.v)
_bf=tris(BF[~cenb()]);_hf=tris(BF[cenb()])
def parts(M,shift=np.zeros(3),yaw=0.,col=0):
    A=M@IB;c,s=np.cos(yaw),np.sin(yaw);Y=np.array([[c,0,s],[0,1,0],[-s,0,c]]);o=[]
    b=lbs(SH.v,W0,A)@Y.T+shift;o.append((b,tris(BF),(118,150,200) if col==0 else (70,92,140)));o.append((lbs(_ps,_sw,A)@Y.T+shift,_sf,(40,40,190) if col==0 else (170,80,30)))
    for g in _gl:o.append((lbs(g[0],g[2],A)@Y.T+shift,g[1],(48,44,44)))
    return o
def shot(P,cam,to,W=300,H=300,fov=30):
    cam,to=np.array(cam,float),np.array(to,float);z=nm(to-cam);x=nm(np.cross(z,[0,1,0]));y=np.cross(x,z);fl=H/2/np.tan(np.radians(fov/2));im=np.zeros((H,W,3),np.uint8)+34;zb=np.full((H,W),1e9,np.float32)
    g=np.array([[-3,0,-3],[3,0,-3],[3,0,3],[-3,0,3]],float);P=[(g,np.array([[0,1,2],[0,2,3]]),(62,60,58))]+P;l1,l2=nm(np.array([-.5,.8,.6])@np.stack([x,y,-z])*1.),nm(np.array([.8,.3,-.5])@np.stack([x,y,-z]))
    for v,f,c in P:
        n=tnormals(v,f);q=(v-cam)@np.stack([x,y,z],1);nc=n@np.stack([x,y,-z],1)
        d=.28+.75*np.clip(nc@nm(np.array([-.5,.6,.6])),0,1)+.35*np.clip(nc@nm(np.array([.9,.3,-.2])),0,1);
        if len(v)==4:d[:]=1
        Z.draw(len(f),np.ascontiguousarray(f.astype(np.int32)),np.ascontiguousarray(q.astype(np.float32)),np.ascontiguousarray((np.array(c)[None]*d[:,None]).astype(np.float32)),fl,W,H,zb,im)
    return im
CAMS={'side':((.1,1.1,0),4.0,90),'front':((0,1.,0),4.0,25),'three':((0,1.,0),4.0,50),'back':((0,1.,0),4.0,205)}
def view(P,cam='side',W=300,H=300,fov=30,at=None):
    to,d,a=CAMS[cam];to=np.array(at if at is not None else [0,.95,.15]);a=np.radians(a);return shot(P,to+np.array([np.sin(a)*d,.35,np.cos(a)*d]),to,W,H,fov)
