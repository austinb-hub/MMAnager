from sheet2 import *
u=np.unique(BF);G={'head':['head','jaw'],'chest':['chest','spine2'],'hips':['hips','spine'],'armR':['uarm_r','uarm2_r','farm_r','farm2_r'],'armL':['uarm_l','uarm2_l','farm_l','farm2_l'],'handR':['hand_r'],'handL':['hand_l'],'legR':['thigh_r','thigh2_r','shin_r'],'legL':['thigh_l','thigh2_l','shin_l'],'footR':['foot_r','toes_r'],'footL':['foot_l','toes_l']}
S_ix={k:u[W0[u][:,[BI[b] for b in v]].sum(1)>.5] for k,v in G.items()}
def lows(n,t):
    tt,p,m=D[n];i=min(int(round(t*(len(tt)-1)/tt[-1])),len(tt)-1);v=lbs(SH.v,W0,SV(frame_(p,i))@IB)[:,1];return {k:round(float(v[i].min())*100,1) for k,i in S_ix.items()}
if __name__=='__main__':
    for n,t in(('ko_back',1.4),('ko_front',1.5),('rest',0),('mount_bottom_idle',0),('mount_top_idle',0),('choke_bottom',1.),('idle',0),('sit',0),('stand',1)):print(n,lows(n,t))
    print('worst per clip');
    for n in D:
        tt=D[n][0];w=min(((min(l.values()),min(l,key=l.get),t) for t in np.linspace(0,tt[-1],12) for l in[lows(n,t)]));print(' ',n,w[0],w[1],round(w[2],2),end=';')
