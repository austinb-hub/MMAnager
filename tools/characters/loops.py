from motion import *;from scan import feats
from scipy.ndimage import uniform_filter1d
J_=['LeftArm','RightArm','LeftForeArm','RightForeArm','LeftHand','RightHand','LeftUpLeg','RightUpLeg','LeftLeg','RightLeg','LeftFoot','RightFoot','Head','Neck']
def search(c,dmin,dmax,ok,trav=None,top=4,step=3):
    n,p,P,R,f,I,fw=feats(c);F=[];S=np.cross(fw,[0,1,0]);q=P[:,[I[k] for k in J_]]-P[:,I['Hips']][:,None]*[1,0,1];x=np.einsum('nki,ni->nk',q,fw);z=np.einsum('nki,ni->nk',q,S);A=np.stack([x,q[...,1],z],2);Ve=gf(np.gradient(A,axis=0)*f,3,axis=0);h=P[:,I['Hips']];m=ok(A,Ve,I);r=[]
    good=uniform_filter1d(m.astype(float),1)
    cs=np.r_[0,np.cumsum(m)]
    for i in range(0,len(P)-int(dmin*f),step):
        if not m[i]:continue
        for j in range(i+int(dmin*f),min(len(P)-1,i+int(dmax*f)),step):
            if cs[j+1]-cs[i]<(j-i)*.985:continue
            d=h[j]-h[i];dx,dz=d@fw[i],d@S[i];tw=np.degrees(np.arccos(np.clip(fw[i]@fw[j],-1,1)))
            if tw>14:continue
            if trav is None:
                if np.hypot(dx,dz)>.16:continue
            elif not trav(dx,dz,(j-i)/f):continue
            e=np.linalg.norm(A[i]-A[j],axis=1).mean()+.05*np.linalg.norm(Ve[i]-Ve[j],axis=1).mean();r.append((e,c,i/f,j/f,dx,dz,tw))
    r.sort();o=[]
    for a in r:
        if all(abs(a[2]-b[2])>.4 for b in o):o.append(a)
        if len(o)>=top:break
    return o
def guard(A,Ve,I):
    a=lambda k:A[:,J_.index(k)];lead=a('LeftFoot')[:,0]-a('RightFoot')[:,0];hy=np.minimum(a('LeftHand')[:,1]-a('LeftArm')[:,1],a('RightHand')[:,1]-a('RightArm')[:,1]);ex=np.maximum(np.linalg.norm(a('LeftHand')-a('LeftArm'),axis=1),np.linalg.norm(a('RightHand')-a('RightArm'),axis=1));return (np.abs(lead)>.12)&(hy>-.22)&(ex<.40)
if __name__=='__main__':
    R=[]
    for c in ['13_17','13_18','14_01','14_02','14_03','15_13','17_10']:
        for nm_,tr,a,b in(('still',None,1.0,2.4),('fwd',lambda dx,dz,t:.35<dx/t<1.1 and abs(dz/t)<.25,.4,1.2),('back',lambda dx,dz,t:-1.1<dx/t<-.35 and abs(dz/t)<.25,.4,1.2),('right',lambda dx,dz,t:.3<dz/t<1.1 and abs(dx/t)<.25,.4,1.2),('left',lambda dx,dz,t:-1.1<dz/t<-.3 and abs(dx/t)<.25,.4,1.2)):
            for e in search(c,a,b,guard,tr,3):R.append((nm_,)+e)
    for k in('still','fwd','back','right','left'):
        print('==',k)
        for e in sorted([r for r in R if r[0]==k],key=lambda r:r[1])[:7]:print('  err %.3f %s %.2f-%.2f dx %.2f dz %.2f turn %.0f'%e[1:])
