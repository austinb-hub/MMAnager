"""how far apart the two men stand when each strike lands: from the finished clips"""
import json,paths
from pv import *;from sheet2 import moves_
from full import *
from scipy.spatial import cKDTree
from pv import _gl
S,D=moves_()
fm=json.load(open(paths.REPO+'data/fight_moves.json'));
LB=dict(jab='hand_l',cross='hand_r',hook='hand_l',uppercut='hand_r',body_cross='hand_r',body_hook='hand_l',elbow='farm_r',low_kick='shin2_r foot_r',body_kick='shin2_r foot_r',head_kick='shin2_r foot_r',front_kick='foot_r toes_r'.replace('_r','_l'),knee='shin_r thigh2_r')
gv=lambda M,k:lbs(_gl[k][0],_gl[k][2],M@IB);R=[]
tm=SV(frame_(D['idle'][1],0));tv=lbs(SH.v,W0,tm@IB)[np.unique(BF)]@np.array([[-1,0,0],[0,1,0],[0,0,-1.]]).T;hw=[BI[b] for b in BN if b[:4] in('hand','farm','uarm','thum','inde','midd','ring','pink')];arms=W0[np.unique(BF)][:,hw].sum(1)>=.2
for n,l in LB.items():
    tt,p,m=D[n];M=SV(frame_(p,int(round(m['hit']*60))))
    if 'hand' in l:q=gv(M,0 if l.endswith('r') else 1)
    else:
        b=[BI[x] for x in l.split()];s=(W0[:,b].sum(1)>.5);s[np.setdiff1d(np.arange(len(W0)),np.unique(BF))]=False;q=lbs(SH.v,W0,M@IB)[s]
    lo,hi=dict(head=(1.44,1.74),body=(1.0,1.38),legs=(.30,.80))[fm[n]['target']];sel=(tv[:,1]>lo)&(tv[:,1]<hi)&(~arms);best=None
    for d in np.arange(1.7,.35,-.01):
        dd,j=cKDTree(tv[sel]+[0,0,d]).query(q);k=dd.argmin()
        if dd[k]<.022:best=(round(d-.03,2),(tv[sel]+[0,0,d])[j[k]].round(2));break
    print(n,'was',fm[n]['range'],'now',best,'hit',m['hit'],'len',round(tt[-1],2))
    if best:
        fm[n]['range']=best[0];im=[shot(parts(M)+parts(tm,np.array([0,0,best[0]]),np.pi,1),np.array(c),[0,1.0,best[0]/2],320,300,26) for c in((-4,1.3,best[0]/2),(-2.6,1.6,3.2+best[0]/2))];cv2.putText(im[0],f'{n} {best[0]}',(4,16),0,.5,(255,255,255),1);R.append(np.hstack(im))
json.dump({k:v['range'] for k,v in fm.items() if 'range' in v},open('reach.json','w'));c=3
while len(R)%c:R.append(R[0]*0)
cv2.imwrite('sheet.jpg',np.vstack([np.hstack(R[i:i+c]) for i in range(0,len(R),c)]),[1,88])
