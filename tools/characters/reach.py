import paths
import json
from sheet2 import *
from scipy.spatial import cKDTree
fm=json.load(open(paths.REPO+'data/fight_moves.json'))
LB=dict(jab='hand_l',cross='hand_r',hook='hand_l',uppercut='hand_r',body_cross='hand_r',elbow='farm_r',low_kick='shin2_r foot_r',body_kick='shin2_r foot_r',head_kick='shin2_r foot_r',front_kick='foot_r toes_r',knee='shin_r thigh2_r')
gv=lambda M,k:lbs(_gl[k][0],_gl[k][2],M@IB)
from pv import _gl
R=[];new={}
tm=SV(frame_(D['idle'][1],0))
tv=lbs(SH.v,W0,tm@IB)[np.unique(BF)]@np.array([[-1,0,0],[0,1,0],[0,0,-1.]]).T
for n,l in LB.items():
    tt,p,m=D[n];i=int(round(m['hit']*60)) if len(tt)/tt[-1]>45 else int(round(m['hit']*30));M=SV(frame_(p,min(i,len(tt)-1)))
    if 'hand' in l:q=gv(M,0 if l.endswith('r') else 1)
    else:
        b=[BI[x] for x in l.split()];s=(W0[:,b].sum(1)>.5);s[np.setdiff1d(np.arange(len(W0)),np.unique(BF))]=False;q=lbs(SH.v,W0,M@IB)[s]
    tgt=fm[n]['target'];lo,hi=dict(head=(1.44,1.72),body=(1.0,1.38),legs=(.30,.80))[tgt]
    sel=(tv[:,1]>lo)&(tv[:,1]<hi);
    if tgt!='legs':hw=[BI[b] for b in BN if b[:4] in('hand','farm','uarm','thum','inde','midd','ring','pink')];sel&=W0[np.unique(BF)][:,hw].sum(1)<.2
    best=None
    for d in np.arange(1.7,.35,-.01):
        t=tv[sel]+[0,0,d];dd,j=cKDTree(t).query(q);k=dd.argmin()
        if dd[k]<.022:best=(round(d-.02,2),t[j[k]].round(2));break
    new[n]=best[0];print(n,'was',fm[n]['range'],'now',best)
    im=[view(parts(M)+parts(tm,np.array([0,0,best[0]]),np.pi,1),c,420,360,34,at=[0,.95,best[0]/2]) for c in('side','three','back')]
    [cv2.putText(a,f'{n} {best[0]}',(4,16),0,.5,(255,255,255),1) for a in im];R.append(np.hstack(im))
json.dump(new,open('reach.json','w'));h=(len(R)+1)//2;R+= [R[0]*0]*(2*h-len(R))
cv2.imwrite('sheet.jpg',np.vstack([np.hstack([R[2*i],R[2*i+1]]) for i in range(h)]),[1,88])
