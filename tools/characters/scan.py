import sys;from bvh import *
from scipy.signal import find_peaks
from scipy.ndimage import gaussian_filter1d as gf
def feats(c):
    n,p,P,R,f=load(c);I={a:i for i,a in enumerate(n)};X=lambda k:P[:,I[k]]
    side=X('LeftArm')-X('RightArm')+X('LeftUpLeg')-X('RightUpLeg');fw=np.cross(side,[0,1,0])*[1,0,1];fw/=np.linalg.norm(fw,axis=1,keepdims=True);fw=np.stack([gf(fw[:,i],20) for i in range(3)],1);fw/=np.linalg.norm(fw,axis=1,keepdims=True);return n,p,P,R,f,I,fw
if __name__=='__main__':
    for c in sys.argv[1:]:
        n,p,P,R,f,I,fw=feats(c);X=lambda k:P[:,I[k]];o=[]
        lead='L' if np.median(np.einsum('ij,ij->i',X('LeftFoot')-X('RightFoot'),fw))>0 else 'R'
        for s in('Left','Right'):
            d=X(s+'Hand')-X(s+'Arm');L=np.linalg.norm(d,axis=1);v=np.linalg.norm(np.gradient(X(s+'Hand'),axis=0),axis=1)*f;v=gf(v,2);pk,_=find_peaks(v,height=4.0,distance=24)
            for i in pk:
                j=i+np.argmax(L[i:i+18]);o.append((j/f,s[0]+' v%.1f ext%.2f dy%+.2f fwd%.2f'%(v[i],L[j],d[j,1],np.einsum('j,j',d[j],fw[j]))))
        for s in('Left','Right'):
            z=X(s+'Foot')[:,1];pk,_=find_peaks(z,height=z.min()+.35,distance=40)
            for j in pk:o.append((j/f,s[0]+' KICK foot %.2f'%z[j]))
        o.sort();print('==',c,'lead',lead,'dur %.1f'%(len(P)/f));print(' | '.join('%.2f %s'%x for x in o))
