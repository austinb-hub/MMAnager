import paths
import numpy as np,glob
from scipy.spatial.transform import Rotation as Ro
OFF={}
def load(name):
    acc=name[0].isalpha()
    if acc:p=glob.glob(paths.ACCAD+f'**/{name}.bvh',recursive=True)[0]
    else:a,b=name.split('_');p=glob.glob(paths.CMU+f'{int(a):03d}/{name}.bvh')[0]
    L=open(p).read().split('\n');names=[];par=[];off=[];ch=[];st=[];i=0
    while not L[i].startswith('MOTION'):
        w=L[i].split()
        if w and w[0] in('ROOT','JOINT','End'):
            names.append(w[1] if w[0]!='End' else names[-1]+'_end');par.append(st[-1] if st else -1);ch.append([]);off.append(None);cur=len(names)-1
        elif w and w[0]=='{':st.append(cur)
        elif w and w[0]=='}':st.pop()
        elif w and w[0]=='OFFSET':off[cur]=[float(x) for x in w[1:4]]
        elif w and w[0]=='CHANNELS':ch[cur]=w[2:]
        i+=1
    n=int(L[i+1].split()[1]);dt=float(L[i+2].split()[2]);D=np.array([[float(x) for x in l.split()] for l in L[i+3:i+3+n] if l.strip()]);n=len(D);P=np.zeros((n,len(names),3));R=np.zeros((n,len(names),3,3));k=0
    for j in range(len(names)):
        c=ch[j];r=np.tile(np.eye(3),(n,1,1));t=np.tile(np.array(off[j]),(n,1))
        if c:
            d=D[:,k:k+len(c)];k+=len(c)
            if len(c)==6:t=t*0+d[:,:3];d=d[:,3:];c=c[3:]
            r=Ro.from_euler(''.join(x[0] for x in c),d,degrees=True).as_matrix()
        if par[j]<0:P[:,j]=t;R[:,j]=r
        else:P[:,j]=P[:,par[j]]+np.einsum('nij,nj->ni',R[:,par[j]],t);R[:,j]=R[:,par[j]]@r
    k=.01 if acc else .056444;OFF[name]=(names,np.array(off,float)*k);return names,par,P*k,R,1/dt # to metres
