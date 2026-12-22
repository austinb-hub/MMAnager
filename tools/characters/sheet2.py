import sys
from pv import *;from clips import *
C=Clips(SV);D=C.build();u_=np.unique(BF);G_=lambda *b:u_[W0[u_][:,[BI[x] for x in b]].sum(1)>.5]
C.ground(SH.v,W0,{'f0':(G_('foot_r','toes_r'),'ft0'),'f1':(G_('foot_l','toes_l'),'ft1'),'h0':(G_('hand_r'),'h0'),'h1':(G_('hand_l'),'h1'),'l':(G_('thigh_l','thigh2_l','shin_l','thigh_r','thigh2_r','shin_r','hips'),'pel')},IB)
def cells(n,k=9,cam='side',W=230,H=270):
    tt,p,m=D[n];r=[];ts=np.linspace(0,tt[-1],k)
    if m['hit'] and not m['loop']:ts[np.argmin(np.abs(ts-m['hit']))]=m['hit']
    for t in ts:
        i=int(round(t*(len(tt)-1)/tt[-1]));a=view(parts(SV(frame_(p,i))),cam,W,H,31,at=[0,.92,.15]);h=m['hit'] and abs(t-m['hit'])<1e-6;cv2.putText(a,f'{n} {t:.2f}'+(' HIT' if h else ''),(4,14),0,.4,(90,255,255) if h else (255,255,255),1);r.append(a)
    return np.hstack(r)
def pcells(a,b,k=9,cam='side',W=300,H=230,at=(0,.7,.52)):
    ta,pa,m=D[a];tb,pb,_=D[b];r=[]
    for t in np.linspace(0,ta[-1],k):
        i=int(round(t*(len(ta)-1)/ta[-1]));j=min(int(round(t*(len(tb)-1)/tb[-1])),len(tb)-1);im=view(parts(SV(frame_(pa,i)))+parts(SV(frame_(pb,j)),np.array([0,0,1.05]),np.pi,1),cam,W,H,34,at=list(at));cv2.putText(im,f'{a} {t:.2f}',(4,14),0,.4,(255,255,255),1);r.append(im)
    return np.hstack(r)
if __name__=='__main__':
    R=[]
    for a in sys.argv[1:]:
        q=a.split(':');R.append(pcells(*q[0].split('+'),cam=q[1] if len(q)>1 else 'side') if '+' in q[0] else cells(q[0],cam=q[1] if len(q)>1 else 'side'))
    w=max(r.shape[1] for r in R);R=[np.pad(r,((0,0),(0,w-r.shape[1]),(0,0))) for r in R];cv2.imwrite('sheet.jpg',np.vstack(R),[1,88])
