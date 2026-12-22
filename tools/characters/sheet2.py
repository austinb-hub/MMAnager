"""Strips of any clips, drawn quickly. one man: python3 sheet2.py jab hit_cross:front   two men: python3 sheet2.py armbar_top+armbar_bottom
The worked-out moves are kept in moves.pkl. Delete it, or add --fresh, after changing a script."""
import sys,os,pickle
from pv import *;from full import *
def moves_(fresh=False):
    if fresh or not os.path.exists('moves.pkl'):
        C=Full(SV);C.build();pickle.dump((C.S,C.done),open('moves.pkl','wb'))
    return pickle.load(open('moves.pkl','rb'))
def strip(D,n,cam='side',k=11):
    tt,p,m=D[n];r=[];ts=np.linspace(0,tt[-1],k)
    if m['hit']:ts[np.argmin(np.abs(ts-m['hit']))]=m['hit']
    for t in ts:
        i=min(int(round(t*(len(tt)-1)/tt[-1])),len(tt)-1);im=view(parts(SV(frame_(p,i))),cam,225,240,33,at=[0,.92,.1]);cv2.putText(im,f'{n} {t:.2f}',(3,12),0,.38,(90,255,255) if m['hit'] and abs(t-m['hit'])<1e-6 else (255,255,255),1);r.append(im)
    return np.hstack(r)
if __name__=='__main__':
    A=[a for a in sys.argv[1:] if a!='--fresh'];S,D=moves_('--fresh' in sys.argv);R=[]
    for a in A:
        q=a.split(':')
        if '+' in q[0]:
            x,y=q[0].split('+');show(SV,[(x,D[x][0],D[x][1],other(D[y][1]),(-15,1.),(1.3,.6,0))],k=10,W=300,H=230);R.append(cv2.imread('sheet.jpg'))
        else:R.append(strip(D,q[0],q[1] if len(q)>1 else 'side'))
    w=max(r.shape[1] for r in R);cv2.imwrite('sheet.jpg',np.vstack([np.pad(r,((0,0),(0,w-r.shape[1]),(0,0))) for r in R]),[1,88])
