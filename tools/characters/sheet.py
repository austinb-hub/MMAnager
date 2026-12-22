import sys,subprocess,numpy as np,cv2
from concurrent.futures import ThreadPoolExecutor
from moves import *
def shot(i,ps,cam,W=240,H=240):
    f=f'/tmp/s{i}'
    with open(f+'.txt','w') as o:
        o.write(f"{len(ps)}\n{' '.join(map(str,cam))}\n");[o.write(f"{w} "+' '.join('%.5f'%x for x in vec(p))+'\n') for w,p in ps]
    subprocess.check_call(['./r','f:'+f+'.txt',str(W),str(H),'1',f+'.f']);subprocess.check_call(['python3','../r3d/post.py',f+'.f',str(W),str(H),f+'.png']);return cv2.imread(f+'.png')
def solo(names,n=6,cam=(.3,1.25,3.3,.15,.92,0,40)):
    rows=[]
    for nm in names:
        T=A[nm]['keys'][-1][0];h=A[nm]['hit'];ts=np.linspace(0,T,n) if not h else [h*.3,h*.65,h,h+(T-h)*.35,h+(T-h)*.7,T]
        r=np.hstack([shot(0,[(0,at(nm,t))],cam) for t in ts[:n]]);cv2.putText(r,nm,(6,20),0,.6,(255,255,255),2);rows.append(r)
    return np.vstack(rows)
def pair(na,nb,ts,d=1.05,cam=(.6,1.5,4.2,.6,.6,0,40)):
    r=np.hstack([shot(0,[(0,at(na,t)),(1,turn(at(nb,t),d))],cam) for t in ts]);cv2.putText(r,na+' / '+nb,(6,20),0,.6,(255,255,255),2);return r
if __name__=='__main__':
    o=eval(sys.argv[1]);cv2.imwrite('sheet.jpg',o,[1,88]);print(o.shape)
